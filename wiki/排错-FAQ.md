# 排错 FAQ

**Q1：刷完没有无线**
- `dmesg | grep -iE 'mt7915|eeprom'` 看是什么问题
  - `eeprom load fail` / 找不到 eeprom：确认 DTS 已把 NOR `Factory` 暴露出来（`cat /proc/mtd` 有 `Factory`）且 nvmem 生效；也可能是 NOR 分区被改动
  - 固件文件缺失：确认 `/lib/firmware/mediatek/` 下有 `mt7981_wm.bin`、`mt7981_wa.bin`、`mt7981_rom_patch.bin`、`mt7981_wo.bin`
- 切记：**不要使用别人提取的 EEPROM 文件**，每台机器的校准数据不同

**Q2：WAN 口没网 / LAN、WAN 口对不上**
- 确认 `02_network` 里 `sl,3000*` 位于 `ucidef_set_interfaces_lan_wan "lan1 lan2 lan3" wan` 分组；DTS 里 `port@3` label 为 `wan`
- 检查 `ip link` 是否有 `lan1 lan2 lan3 wan` 四个口

**Q3：WSL 编译报 `configure: error: you should not run configure as root (set FORCE_UNSAFE_CONFIGURE=1 ...)`**
- 以 root 编译时设置 `export FORCE_UNSAFE_CONFIGURE=1` 后再跑；或切换到普通用户编译

**Q4：WSL 编译最后阶段报 `find: The relative path 'files/dotnet' is included in the PATH ... insecure in combination with -execdir`**
- Ubuntu 24.04+/26.04 的 GNU find 4.10 拒绝 `PATH` 里含相对路径（从 Windows 继承的 `C:\Program Files\dotnet` 转成 WSL PATH 时被空格拆坏成 `files/dotnet`）
- 编译前清理 PATH：
  ```bash
  export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
  ```
  然后重跑 `make -j$(( $(nproc) / 2 )) V=s`（前面的包都编好了，会直接续到镜像生成）

**Q5：`make download` 大量 `curl: (28) timeout` / `404` / `Download failed.`**
- 单个镜像失败是正常的（download.pl 按镜像列表逐个重试，自动回退到下一个）。只有某个文件所有镜像都失败时 `make download` 才会失败退出
- 失败就重跑 `make download -j$(nproc) V=s`；国内网络优先检查代理是否生效；GitHub runner 上不存在此问题

**Q6：GitHub Actions「发布 Release」步骤 403**
- Settings → Actions → General → Workflow permissions → Read and write permissions；或者删掉 workflow 最后一步，只用 Artifact

**Q7：GitHub Actions 编译时间过长 / 超时**
- 确认仓库为 Public（4 vCPU）；私有仓库只有 2 vCPU，会接近 6 小时 job 上限
- 第二次起 `dl/` 缓存命中会快很多

**Q8：跨版本 sysupgrade 保留配置失败/异常**
- 用 `sysupgrade -n` 不保留配置刷一次即可；或直接用 U-Boot WebUI

**Q9：进不去 U-Boot WebUI**
- 按住 RESET 后通电保持 10–15 秒再松开；电脑固定 IP `192.168.1.100`；换浏览器隐身窗口访问 `192.168.1.1`
- 仍不行用 TTL 串口（115200 8N1）中断进命令行，用 `mtkupgrade` 刷

**Q10：编译一次后想改点东西重新出固件**
- 只改 `.config` / 包：`make defconfig && make -j$(( $(nproc) / 2 )) V=s`（增量）
- 改了 DTS：apply 脚本是幂等的（重复执行会 SKIP 已有补丁），直接把新 DTS 覆盖到 `openwrt/target/linux/mediatek/dts/` 后重新 `make -j$(( $(nproc) / 2 )) V=s`
- 改了 `diy/files/`：直接同步到 `openwrt/files/` 后 `make -j$(( $(nproc) / 2 )) V=s`（或 `rm -rf build_dir/target-*/root-mediatek` 触发 rootfs 重建）

---