# SL-3000 · ImmortalWrt 固件构建仓库

为司络 **SL-3000**（MT7981B + MT7976CN，1G RAM + 32M SPI-NOR + 128G eMMC）构建 **ImmortalWrt** 固件（eMMC + U-Boot 布局，`sl_3000-emmc`）：基于上游**最新正式版 tag**（当前 `v25.12.2`，内核 6.12），每天定时检查，上游发布新正式 tag 就自动构建；也支持本地构建（Linux / WSL2 / Docker）。

## 完整说明文档已迁移到 Wiki

👉 **[SL-3000 固件文档（Wiki 首页）](https://github.com/wkingnet/immortalwrt-sl3000/wiki)**

| 文档章节 | 直达链接 |
| --- | --- |
| 固件特性、额外加入的软件包 | [固件特性](https://github.com/wkingnet/immortalwrt-sl3000/wiki#固件特性) · [额外加入的软件包](https://github.com/wkingnet/immortalwrt-sl3000/wiki#额外加入的软件包) |
| 刷机前提（硬件、eMMC GPT 分区、无线校准） | [刷机前提](https://github.com/wkingnet/immortalwrt-sl3000/wiki#刷机前提) |
| 刷机步骤（从原厂固件开始 / U-Boot WebUI / sysupgrade） | [刷机步骤](https://github.com/wkingnet/immortalwrt-sl3000/wiki#刷机步骤) |
| 刷后验证 | [刷后验证](https://github.com/wkingnet/immortalwrt-sl3000/wiki#刷后验证) |
| 固件升级（小版本 / 跨大版本） | [固件升级](https://github.com/wkingnet/immortalwrt-sl3000/wiki#固件升级) |
| GitHub Actions 云编译 | [GitHub Actions 云编译](https://github.com/wkingnet/immortalwrt-sl3000/wiki#github-actions-云编译) |
| 本地构建（Linux / WSL2 / Docker） | [本地构建](https://github.com/wkingnet/immortalwrt-sl3000/wiki#本地构建) |
| 定制固件、技术细节、排错 FAQ | [定制固件](https://github.com/wkingnet/immortalwrt-sl3000/wiki#定制固件增删软件包默认配置) · [技术细节](https://github.com/wkingnet/immortalwrt-sl3000/wiki#技术细节) · [排错 FAQ](https://github.com/wkingnet/immortalwrt-sl3000/wiki#排错-faq) |

## 仓库内容

```
.
├── 原厂固件刷机/        # 从原厂固件首次刷机用（开 SSH 配置备份、U-Boot、eMMC GPT）
├── .github/workflows/   # GitHub Actions 云编译 workflow（定时检测上游新正式 tag）
├── configs/             # 编译配置（目标设备 + 额外软件包）
├── diy/files/           # 并入固件 rootfs 的默认配置（LAN IPv6 后缀 eui64）
├── patch/               # SL-3000 设备支持补丁与 DTS
└── README.md
```

## 获取固件

- 仓库 **Releases**：自动发布的 `v<版本号>-日期-时间`（含 `*sysupgrade.bin` 与 `sha256sums.txt`）
- 仓库 **Actions** → 最新运行记录 → **Artifacts**：`sl3000-immortalwrt-<版本号>`
