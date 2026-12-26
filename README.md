# SL-3000 · ImmortalWrt 25.12 GitHub Actions 云编译

为司络 **SL-3000**（MT7981B + MT7976CN，1G RAM + 32M SPI-NOR + 128G eMMC，已刷 U-Boot + eMMC GPT）
云编译 **ImmortalWrt 25.12**（`openwrt-25.12` 分支，内核 6.12）固件。

## 固件内容

- 设备：`sl_3000-emmc`（eMMC，GPT 三分区 `kernel` 32M / `rootfs` 2G / `storage` 113G）
- 无线：`kmod-mt7915e` + `kmod-mt7981-firmware` + `mt7981-wo-firmware`；
  WiFi 校准（EEPROM）和 MAC 取自**本机 SPI-NOR 的 Factory 分区**（`nvmem`），镜像里不含任何人的校准文件
- 软件包：`luci-theme-argon`（Argon 主题）、`luci-app-wol`（网络唤醒，自动带 `etherwake`）
- 默认配置：`network.lan.ip6ifaceid=eui64`（LAN IPv6 后缀按 br-lan 的 MAC 生成固定后缀），
  由 `diy/files/etc/uci-defaults/99-lan-ip6ifaceid` 在首次启动时写入

## 目录结构

```
.github/workflows/build.yml          # 云编译 workflow
configs/sl3000-emmc.config           # 编译配置（目标设备 + 软件包）
diy/files/etc/uci-defaults/          # 首次启动执行的默认配置脚本
patch/apply-sl3000.sh                # 给 immortalwrt 源码注入 SL-3000 设备支持
patch/dts/mt7981b-sl-3000-emmc.dts   # eMMC 设备树
patch/dts/mt7981b-sl-3000.dts        # NOR 设备树（备用）
```

## 使用方法

1. 在 GitHub 新建一个**公开**仓库（公开仓库的 runner 是 4 vCPU，私有仓库只有 2 vCPU，会慢很多），
   把本目录所有文件推上去（注意 `.github/workflows/build.yml` 是隐藏目录，别漏）。
2. 仓库 **Actions** 页 → 选择 `Build SL-3000 ImmortalWrt 25.12` → **Run workflow**。
   （push 到 `main` 也会自动触发）
3. 等待约 1～2 小时，完成后：
   - Actions 运行页 → **Artifacts** 下载 `sl3000-immortalwrt-25.12`
   - 或者直接到 **Releases** 下载（会自动打 tag 发布）
4. 得到 `immortalwrt-25.12.x-mediatek-filogic-sl_3000-emmc-squashfs-sysupgrade.bin`，
   用 U-Boot WebUI 刷入（不保留旧配置），或当前系统里 `sysupgrade -n`。

> 如果"发布 Release"步骤报权限错误：仓库 Settings → Actions → General →
> Workflow permissions 选 **Read and write permissions**（workflow 里已声明 `contents: write`）。

## 带在固件里的默认设置

首次启动时 `99-lan-ip6ifaceid` 会把 `network.lan.ip6ifaceid` 设为 `eui64`（若未设置），随后脚本自动删除；
刷完开机在 LuCI「网络 → 接口 → LAN → 编辑 → 高级设置 → IPv6 后缀」即为 `eui64`。

## 关于自制代码来源

设备补丁基于社区资料（wuhanhao456/sl3000-openwrt、shenzt68 PR、hanwckf/immortalwrt-mt798x 的 dailook DTS）
适配 ImmortalWrt 25.12，可与 `sl3000-immortalwrt25.12/` 本地补丁目录对照。
