# SL-3000 · ImmortalWrt 固件构建仓库

为司络 **SL-3000**（MT7981B + MT7976CN，1G RAM + 32M SPI-NOR + 128G eMMC）构建 **ImmortalWrt** 固件（eMMC + U-Boot 布局，`sl_3000-emmc`）：基于 **[上游最新正式版 tag](https://github.com/immortalwrt/immortalwrt/tags)**，每天定时检查，上游发布新正式 tag 就自动构建；也支持本地构建（Linux / WSL2 / Docker）。

## 完整说明文档（GitHub Wiki）

👉 **[SL-3000 固件文档 · Wiki 首页](https://github.com/wkingnet/immortalwrt-sl3000/wiki)**

| 文档章节 | 直达链接 |
| --- | --- |
| 固件特性、额外加入的软件包 | [固件特性](https://github.com/wkingnet/immortalwrt-sl3000/wiki/固件特性) · [额外加入的软件包](https://github.com/wkingnet/immortalwrt-sl3000/wiki/固件特性#额外加入的软件包) |
| 目录结构 | [目录结构](https://github.com/wkingnet/immortalwrt-sl3000/wiki/目录结构) |
| 刷机前提（硬件、eMMC GPT 分区、无线校准） | [刷机前提](https://github.com/wkingnet/immortalwrt-sl3000/wiki/刷机前提) |
| 刷机步骤（从原厂固件开始 / U-Boot WebUI / sysupgrade） | [刷机步骤](https://github.com/wkingnet/immortalwrt-sl3000/wiki/刷机步骤) |
| 刷后验证 | [刷后验证](https://github.com/wkingnet/immortalwrt-sl3000/wiki/刷后验证) |
| 固件升级（小版本 / 跨大版本） | [固件升级](https://github.com/wkingnet/immortalwrt-sl3000/wiki/固件升级) |
| GitHub Actions 云编译 | [GitHub Actions 云编译](https://github.com/wkingnet/immortalwrt-sl3000/wiki/GitHub-Actions-云编译) |
| 本地构建（Linux / WSL2 / Docker） | [本地构建](https://github.com/wkingnet/immortalwrt-sl3000/wiki/本地构建) |
| 定制固件 | [定制固件](https://github.com/wkingnet/immortalwrt-sl3000/wiki/定制固件) |
| 技术细节 | [技术细节](https://github.com/wkingnet/immortalwrt-sl3000/wiki/技术细节) |
| 排错 FAQ | [排错 FAQ](https://github.com/wkingnet/immortalwrt-sl3000/wiki/排错-FAQ) |

## 仓库内容

```
.
├── 原厂固件刷机/        # 从原厂固件首次刷机用（开 SSH 配置备份、U-Boot、eMMC GPT）
├── .github/workflows/   # GitHub Actions 云编译 workflow（定时检测上游新正式 tag）
├── .cnb.yml             # cnb.cool 的云原生构建配置（按 CNB 语法编写，功能等价于 GitHub Actions workflow）
├── configs/             # 编译配置（目标设备 + 额外软件包）
├── diy/files/           # 并入固件 rootfs 的默认配置（LAN IPv6 后缀 eui64、apk 软件源镜像）
├── patch/               # SL-3000 设备支持补丁与 DTS
└── README.md
```

## 获取固件

- 仓库 **Releases**：自动发布的 `v<版本号>-日期-时间`（含 `*sysupgrade.bin` 与 `sha256sums.txt`）
- 仓库 **Actions** → 最新运行记录 → **Artifacts**：`sl3000-immortalwrt-<版本号>`

## 参考与致谢

- 恩山蓝莲花（blue_lotus）：《首发司络sl-3000自己编译的immortalwrt24.10固件》（[thread-8418797](https://www.right.com.cn/forum/thread-8418797-1-1.html)）、《司络sl-3000最新内核没有wifi的临时解决方法》（[thread-8418367](https://www.right.com.cn/forum/thread-8418367-1-1.html)）
- dailook：hanwckf/immortalwrt-mt798x [PR #352](https://github.com/hanwckf/immortalwrt-mt798x/pull/352)（SL-3000 DTS、02_network、caldata）
- [wuhanhao456/sl3000-openwrt](https://github.com/wuhanhao456/sl3000-openwrt)、shenzt68/Actions-OpenWrt-Nginx PR #12（24.10 主线 DTS / 云编译）
- [Sonui 的手账：给 SL3000 刷 ImmortalWrt](https://blog.sonui.cn/notes/sl3000-immortalwrt/)
- [qingmuhy744/Kwrt · devices/sl3000_emmc/README.md](https://github.com/qingmuhy744/Kwrt/blob/25.12/devices/sl3000_emmc/README.md)：SL-3000 eMMC 的硬件与 eMMC GPT / SPI-NOR 分区前提（Wiki「刷机前提」一节据此整理）
- OpenWrt / ImmortalWrt / mt76 上游项目

## 免责声明

本仓库为个人自用固件构建脚本，按现状提供。刷机有风险（变砖、数据丢失），请自行先备份原厂 SPI-NOR / Factory 分区并确认自己的硬件版本；因使用本仓库造成的一切后果由使用者自行承担。

## 许可证

- 本仓库的脚本、补丁、配置与文档采用 **GNU General Public License v2.0（GPL-2.0）**，全文见 [LICENSE](LICENSE)，与上游 OpenWrt / ImmortalWrt（GPL-2.0）保持一致。
- 构建出的固件包含 Linux 内核、U-Boot、ImmortalWrt 等开源组件，各组件遵循其各自的许可证；构建来源为公开的 ImmortalWrt 源码 tag 加本仓库的脚本与补丁。
- `原厂固件刷机/` 下的二进制文件（`nl_wr8103-sysbackup-ssh.bin`、`spinor_fip_by.bin`、`mmcblk0_GPT_bydd.bin`）来自社区分享，仅用于 SL-3000 硬件刷机/恢复，不属于本仓库原创代码，版权归原权利人，不在上述 GPL-2.0 授权范围内。
