# GitHub Actions 云编译

## 使用步骤

1. 仓库保持 **Public**（公开仓库 runner 是 4 vCPU / 16 GB 内存；私有仓库只有 2 vCPU，会慢很多，且接近 6 小时的 job 上限）
2. 触发构建（任一种）：
   - **定时**：每天 UTC 02:00（北京时间 10:00）自动检查上游任意版本线（`vX.Y.Z`，如 25.12.x、26.x.y）的新正式 tag，发现未发布过的就自动构建
   - **push** 到 `main` 分支自动触发（只改 `README.md` 不触发）
   - 仓库 **Actions** 页 → `Build SL-3000 ImmortalWrt 25.12` → **Run workflow**（可选填 `ref` 指定 tag，留空 = 上游最新正式 tag）
3. 等待约 **1–2 小时**（首次需下载全部源码包）
4. 获取固件，二选一：
   - Actions 运行页底部 **Artifacts** → 下载 `sl3000-immortalwrt-25.12.2`（版本号随实际构建的 tag 变化，保留 90 天）
   - 仓库 **Releases** 页 → 自动发布的 `v25.12.2-日期-时间`（含 `*sysupgrade.bin` 与 `sha256sums.txt`）

> 如果「发布 Release」步骤报权限错误：仓库 **Settings → Actions → General → Workflow permissions** 选
> **Read and write permissions**（workflow 里已声明 `permissions: contents: write`）。不需要 Release 可删掉 workflow 最后一步。

## workflow 做了什么（`.github/workflows/build.yml`）

| # | 步骤 | 说明 |
| --- | --- | --- |
| 0 | 解析源码 tag（`resolve` job） | 查上游所有 `vX.Y.Z` 正式 tag 中版本号最大的一个（`git ls-remote` + `sort -V`，不限版本线，不含 rc/beta）并决定是否构建：定时触发时若已有对应 Release 则跳过；push / 手动触发总是构建；手动输入 `ref` 优先；查询失败时回退到 `env.IMMORTALWRT_REF` |
| 1 | 检出本仓库 | `actions/checkout@v4` |
| 2 | 释放磁盘空间 | 删除 dotnet/android/ghc/CodeQL 等，给编译腾出磁盘 |
| 3 | 安装编译依赖 | apt 安装 build-essential、flex、bison、swig 等 |
| 4 | 克隆源码 | `immortalwrt/immortalwrt` 的解析结果 tag（上游最新正式 tag，可以是任意版本线，`--depth 1`；`env.IMMORTALWRT_REF` 仅作查询失败兜底/手动固定版本） |
| 5 | 应用 SL-3000 设备支持 | 跑 `patch/apply-sl3000.sh`；把 `diy/files` 并进 `files/` 并 `chmod 0755` uci-defaults |
| 6 | 更新 feeds | `./scripts/feeds update -a && ./scripts/feeds install -a` |
| 7 | 生成 `.config` | 拷 `configs/sl3000-emmc.config` → `make defconfig`，并校验设备和软件包已选中（不满足直接失败） |
| 8 | 缓存 `dl/` | `actions/cache@v4`，缓存键含实际 tag，换 tag 会自动重新下载，同 tag 复用缓存 |
| 9 | 下载源码包 | `make download`，失败自动降级单线程重试最多 3 轮 |
| 10 | 编译固件 | `make -j$(nproc) V=s`，失败降级 `-j1` 续编 |
| 11 | 收集固件 | 从源码 `include/version.mk` 读取版本号（tag 构建即该正式版号），取 `*sl_3000-emmc*squashfs-sysupgrade.bin` 与 `*initramfs-kernel.bin`，在文件名中插入版本号（如 `immortalwrt-25.12.2-mediatek-filogic-…`），生成 `sha256sums.txt` 到 `out/` |
| 12 | 上传 Artifact | `actions/upload-artifact@v4`，名字 `sl3000-immortalwrt-<版本号>`（当前 `sl3000-immortalwrt-25.12.2`） |
| 13 | 发布 Release | `gh release create v<版本号>-<日期时间> … --latest`（当前 `v25.12.2-…`） |

- runner：`ubuntu-24.04`，job 超时 350 分钟；`concurrency` 保证同仓库同时只有一个构建
- GitHub runner 在海外，下载 GitHub / 各路镜像都很快，**不需要代理**
- 定时触发需要 workflow 在默认分支（`main`），已在仓库里，无需额外设置
- 定时运行是否构建看 `resolve` 步骤日志；跳过时 `build` job 显示 skipped，属正常

## 修改构建内容

- 改软件包 / 目标：编辑 `configs/sl3000-emmc.config` 后 push
- 改设备树 / 补丁：编辑 `patch/` 下文件后 push
- 调整定时检查时间：改 workflow 的 `schedule.cron`（UTC 时间）
- 注意 workflow 的 `paths-ignore` 只忽略 `README.md`，其他任何文件变更都会触发

---