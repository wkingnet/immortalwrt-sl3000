# SL-3000 · ImmortalWrt 固件文档

为司络 **SL-3000**（MT7981B + MT7976CN，1G RAM + 32M SPI-NOR + 128G eMMC）构建 **ImmortalWrt 25.12** 固件：基于上游**最新正式版 tag**（任意版本线，当前为 `v25.12.2`，内核 6.12），每天定时检查，上游发布新正式 tag（包括新的 26.x 大版本）就自动构建。

支持两种构建方式：**GitHub Actions 云编译**（推荐，零环境依赖）和 **本地构建**（Linux / WSL2 / Docker）。

## 章节导航

| 章节 | 内容 |
| --- | --- |
| [固件特性](固件特性.md) | 目标设备、系统版本、无线驱动与校准、默认配置、[额外加入的软件包](固件特性.md#额外加入的软件包) |
| [目录结构](目录结构.md) | 仓库各目录/文件的作用，`patch/apply-sl3000.sh` 改了哪些源码文件 |
| [刷机前提](刷机前提.md) | 硬件前提、eMMC GPT 分区（bydd 布局）、NOR 与无线校准的关系、还没刷 U-Boot/GPT 时的流程概览 |
| [刷机步骤](刷机步骤.md) | 方式 0 从原厂固件开始、方式 A U-Boot WebUI、方式 B 系统内 sysupgrade |
| [刷后验证](刷后验证.md) | 刷完后的核对命令与 LuCI 对应位置 |
| [固件升级](固件升级.md) | 小版本升级、跨大版本升级、升级通用原则 |
| [GitHub Actions 云编译](GitHub-Actions-云编译.md) | 使用步骤、workflow 每一步做了什么、如何修改构建内容 |
| [本地构建](本地构建.md) | 通用准备、Linux、WSL2（Windows）、Docker |
| [定制固件](定制固件.md) | 增删软件包、修改默认配置、`diy/files` 用法 |
| [技术细节](技术细节.md) | 设备树、02_network / platform.sh 改动、无线 EEPROM 读取、构建细节 |
| [排错 FAQ](排错-FAQ.md) | 常见问题与排查方法 |

## 仓库与固件

- 仓库地址：<https://github.com/wkingnet/immortalwrt-sl3000>
- 获取固件：仓库 **Releases**（自动发布的 `v<版本号>-日期-时间`，含固件与 `sha256sums.txt`）或 **Actions** 最新运行记录的 **Artifacts**（`sl3000-immortalwrt-<版本号>`）

## 其他

- [参考与致谢](../README.md#参考与致谢)
- [免责声明](../README.md#免责声明)
