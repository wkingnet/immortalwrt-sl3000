# SL-3000 · ImmortalWrt 固件文档

为司络 **SL-3000**（MT7981B + MT7976CN，1G RAM + 32M SPI-NOR + 128G eMMC）构建 **ImmortalWrt 25.12** 固件：基于上游**最新正式版 tag**（任意版本线，当前为 `v25.12.2`，内核 6.12），每天定时检查，上游发布新正式 tag（包括新的 26.x 大版本）就自动构建。

支持两种构建方式：**GitHub Actions 云编译**（推荐，零环境依赖）和 **本地构建**（Linux / WSL2 / Docker）。

## 目录

| 文档章节 | 内容 |
| --- | --- |
| [固件特性](#固件特性) | 目标设备、系统版本、无线驱动与校准、默认配置、[额外加入的软件包](#额外加入的软件包) |
| [目录结构](#目录结构) | 仓库各目录/文件的作用，`patch/apply-sl3000.sh` 改了哪些源码文件 |
| [刷机前提](#刷机前提) | 硬件前提、eMMC GPT 分区（bydd 布局）、NOR 与无线校准的关系、还没刷 U-Boot/GPT 时的流程概览 |
| [刷机步骤](#刷机步骤) | 方式 0 从原厂固件开始、方式 A U-Boot WebUI、方式 B 系统内 sysupgrade |
| [刷后验证](#刷后验证) | 刷完后的核对命令与 LuCI 对应位置 |
| [固件升级](#固件升级) | 小版本升级、跨大版本升级、升级通用原则 |
| [GitHub Actions 云编译](#github-actions-云编译) | 使用步骤、workflow 每一步做了什么、如何修改构建内容 |
| [本地构建](#本地构建) | 通用准备、Linux、WSL2（Windows）、Docker |
| [定制固件](#定制固件增删软件包默认配置) | 增删软件包、修改默认配置、`diy/files` 用法 |
| [技术细节](#技术细节) | 设备树、02_network / platform.sh 改动、无线 EEPROM 读取、构建细节 |
| [排错 FAQ](#排错-faq) | 常见问题与排查方法 |

## 固件特性

| 项目 | 说明 |
| --- | --- |
| 目标设备 | `sl_3000-emmc`（SL-3000 eMMC，U-Boot + GPT 布局） |
| 系统 | ImmortalWrt 最新正式版（当前 `25.12.2`，内核 6.12；自动跟踪上游任意版本线最新的正式 tag 并构建，含 26.x 大版本） |
| 存储布局 | eMMC GPT（`原厂固件刷机/mmcblk0_GPT_bydd.bin`）：`kernel` 32 MiB @扇区 8192、`rootfs` 2000 MiB @扇区 73728、`storage` @扇区 4169728（~113.5 GiB），见[刷机前提 第 2 节](#2-emmc-gpt-分区固件按分区名-kernel--rootfs-定位) |
| 无线驱动 | `kmod-mt7915e` + `kmod-mt7981-firmware` + `mt7981-wo-firmware`（MT7981B + MT7976CN，2.4G/5G） |
| 无线校准（EEPROM） | 读取**本机 SPI-NOR 的 Factory 分区**（`0x180000` 起 `0x1000` 字节，`nvmem` cell `eeprom_factory_0`），**镜像里不含任何人的校准文件** |
| MAC 地址 | 取自 NOR Factory `0x04`：2.4G=`0x04`、5G=`0x04+1`、LAN(gmac0)=`0x04-1`、WAN=`0x04-2` |
| 预装软件包 | 详见[额外加入的软件包](#额外加入的软件包)：`luci-theme-argon`、`luci-app-wol`（自动带 `etherwake`）及设备内置的无线/eMMC 包 |
| 默认配置 | `network.lan.ip6ifaceid='eui64'`：LAN 口 IPv6 后缀按 br-lan 的 MAC 生成（固定不变），由 `diy/files/etc/uci-defaults/99-lan-ip6ifaceid` 在首次启动时写入 |
| 镜像格式 | `sysupgrade-tar`（tar 内含 FIT kernel + SquashFS rootfs + CONTROL） |

### 额外加入的软件包

指相对 ImmortalWrt 默认配置/默认设备包**额外显式加入**的包，分两部分：

**1. `configs/sl3000-emmc.config` 中额外勾选**

| 软件包 | 作用 | 顺带引入的依赖 |
| --- | --- | --- |
| `luci-theme-argon` | Argon LuCI 主题（3.1.4），登录页/后台界面主题 | `luci-i18n-argon-config-zh-cn`（argon-config 中文翻译）；默认 `luci-theme-bootstrap` 仍保留，可在 系统 → 语言和界面 → 设计 里切换 |
| `luci-app-wol` | LuCI「网络唤醒」页面（网络 → 网络唤醒） | `etherwake`（实际发送魔术包的命令行工具）、`luci-i18n-wol-zh-cn`（中文翻译） |

**2. 设备定义 `DEVICE_PACKAGES` 内置**（由 `patch/apply-sl3000.sh` 写入 `filogic.mk`，`sl_3000` / `sl_3000-emmc` 构建自动包含）

| 软件包 | 作用 |
| --- | --- |
| `kmod-mt7915e` | MT7981/MT7976 无线驱动（mac80211/mt76） |
| `kmod-mt7981-firmware` | MT7981 无线固件 |
| `mt7981-wo-firmware` | MT7981 配套 WO 固件（缺了它无线起不来） |
| `kmod-mmc` | eMMC（`mmcblk0`）存储驱动 |
| `kmod-fs-f2fs` | 内核 F2FS 文件系统驱动 |
| `f2fsck` | F2FS 文件系统检查/修复工具 |
| `mkf2fs` | 创建 F2FS 文件系统工具 |
| `losetup` | 回环设备（loop）工具 |

其余均为 ImmortalWrt 默认配置自带（如 `fitblk`、`wpad-openssl`、`uboot-envtools`、`bridger`、LuCI 及中文语言包等），本仓库未额外改动；也没有加入 OpenClash 等代理插件。

查看某次构建实际包含的全部包：构建产物旁的 `immortalwrt-mediatek-filogic-sl_3000-emmc.manifest`（Actions 的 Artifacts 里也有），或刷机后在系统里执行 `apk list --installed`。要自己增删包见[定制固件](#定制固件增删软件包默认配置)。

---

## 目录结构

```
.
├── 原厂固件刷机/                         # 从原厂固件首次刷机用（社区方案文件）
│   ├── nl_wr8103-sysbackup-ssh.bin       # 原厂配置备份：导入后开启 SSH
│   ├── spinor_fip_by.bin                 # U-Boot（写入 NOR 的 FIP 分区）
│   └── mmcblk0_GPT_bydd.bin                 # eMMC GPT（kernel / rootfs / storage，bydd 布局）
├── .github/workflows/build.yml          # GitHub Actions 云编译 workflow
├── configs/sl3000-emmc.config           # 编译配置种子（目标设备 + 软件包）
├── diy/
│   └── files/                           # 会原样并进固件 rootfs 的自定义文件
│       └── etc/uci-defaults/
│           └── 99-lan-ip6ifaceid        # 首次启动：LAN IPv6 后缀设为 eui64
├── patch/
│   ├── apply-sl3000.sh                  # 给 immortalwrt 源码注入 SL-3000 设备支持
│   └── dts/
│       ├── mt7981b-sl-3000-emmc.dts     # SL-3000 eMMC 设备树（主用）
│       └── mt7981b-sl-3000.dts          # SL-3000 NOR 设备树（备用）
└── README.md
```

`patch/apply-sl3000.sh` 会修改 immortalwrt 源码中的 3 个文件并复制 2 个 DTS：

| 文件 | 改动 |
| --- | --- |
| `target/linux/mediatek/dts/mt7981b-sl-3000-emmc.dts` | 新增：eMMC 设备树 |
| `target/linux/mediatek/dts/mt7981b-sl-3000.dts` | 新增：NOR 设备树（`WITH_NOR=0` 可跳过） |
| `target/linux/mediatek/image/filogic.mk` | 追加 `Device/sl_3000`、`Device/sl_3000-emmc` 设备定义（含无线依赖包） |
| `target/linux/mediatek/filogic/base-files/etc/board.d/02_network` | 接口分组 `lan1 lan2 lan3` + `wan`；MAC 来源 |
| `target/linux/mediatek/filogic/base-files/lib/upgrade/platform.sh` | `sl,3000*` 走 `emmc_do_upgrade`（kernel/rootfs 分区）与 `emmc_copy_config` |

---

## 刷机前提

> 本固件仅适用于 **SL-3000 eMMC**（设备标识 `sl,3000-emmc`）。硬件必须满足下面表格；eMMC GPT 必须包含名为 `kernel`、`rootfs` 的分区，NOR 必须有原厂 `Factory` 校准分区（`0x180000`、`0x200000`）。
> 原因：无线驱动靠本机 SPI-NOR 的 `Factory` 校准区工作，系统启动/升级靠 eMMC GPT 的分区名工作——
> 分区对不上，轻则刷完**没有无线**（读不到校准 EEPROM），重则起不来或 sysupgrade 失败。
>
> 本节的硬件与分区条件部分整理自 Kwrt 的 SL-3000 eMMC 说明
> （[qingmuhy744/Kwrt · devices/sl3000_emmc/README.md](https://github.com/qingmuhy744/Kwrt/blob/25.12/devices/sl3000_emmc/README.md)），
> 适用于所有基于同一布局的 SL-3000 eMMC 主线固件（包括本仓库）。
>
> 本固件针对的是**已经刷好 U-Boot 和 eMMC GPT** 的 SL-3000（"玩数码的阿三"方案）。
> 如果你的机器还是原厂系统，请先完成 U-Boot 和 GPT 的刷入：本仓库 `原厂固件刷机/` 已随附所需文件，见第 4 节概览和 [刷机步骤 → 方式 0](#方式-0从原厂固件开始首次刷机先刷-u-boot--emmc-gpt) 的详细步骤。

### 1. 硬件前提（逐项核对）

| 项目 | 要求 | 核对方法 |
| --- | --- | --- |
| 设备标识 | `sl,3000-emmc`（DTS `compatible` 首项） | `cat /tmp/sysinfo/board_name`；或 `cat /proc/device-tree/compatible` |
| 内存 | 1 GiB RAM | `free -m`（约 1000 MB total） |
| SoC / 交换芯片 | MT7981（B）+ MT7531 | `cat /proc/cpuinfo`；`dmesg \| grep -i mt7531` |
| SPI-NOR 无线校准区 | 板载 32 MiB SPI-NOR（`spi2`），偏移 **`0x180000`**、长度 **`0x200000`** 的原厂 **`Factory`** 校准区（MT7981 / MT7976C A-die v1，即原厂 `MT7981_iPAiLNA_EEPROM.bin` 所在） | `cat /proc/mtd`：必须有 `Factory` 且 erasesize/size 对应 `00200000`；**绝对不要覆盖/擦除** |
| U-Boot | NOR `FIP` 分区已刷 U-Boot，可进 WebUI（`192.168.1.1`） | 按住 RESET 通电 10–15 秒，电脑设 `192.168.1.100` 能打开页面 |
| 其他 | 不要重刷分区表（GPT）；不要动 NOR 的 `BL2` / `FIP` / `Factory` 分区 | — |

### 2. eMMC GPT 分区（固件按分区名 `kernel` / `rootfs` 定位）

本仓库随附 `原厂固件刷机/mmcblk0_GPT_bydd.bin`（社区 bydd GPT，17408 字节），首次从原厂刷机时写入，布局如下：

| 分区 | GPT 分区名（PARTLABEL） | 起始扇区 | 扇区数 | 大小 | 起始偏移 | 结束扇区 |
| --- | --- | --- | --- | --- | --- | --- |
| `mmcblk0p1` | `kernel` | `8192` | `65536` | 32 MiB | 4 MiB | `73727` |
| `mmcblk0p2` | `rootfs` | `73728` | `4096000` | 2000 MiB | 36 MiB | `4169727` |
| `mmcblk0p3` | `storage` | `4169728` | `238018527` | ~113.5 GiB | 2036 MiB | `242188254` |

GPT 文件头信息：当前 GPT 在 LBA 1，备份 GPT 在 LBA `244285439`，对应磁盘总容量 `244285440` 扇区（~116.48 GiB）；可用 LBA `34` ~ `244285406`。`storage` 结束于 `242188254`，到 last usable 之间留有 1 GiB（`2097152` 扇区）未分配，属正常。

判断标准：

- **分区名必须一致**：必须存在名为 `kernel` 和 `rootfs` 的分区（小写，区分大小写）。固件用 `find_mmc_part` 按名字查找，设备树启动参数也是 `root=PARTLABEL=rootfs`
- **容量足够**：`kernel` 至少能放下内核 FIT（随附 32 MiB）；`rootfs` 至少能放下 rootfs 镜像并留出 overlay 空间（随附 2000 MiB）
- **起始扇区没有硬性要求**：只要 `kernel`/`rootfs` 名字和容量满足即可（例如社区另一种带 `u-boot-env`/`factory`/`fip` 小分区的 GPT，`kernel` 17408、`rootfs` 82944 同样可用）；随附的就是社区常用的 bydd 布局
- `storage` 分区固件不使用也不格式化，里面原有的数据保持不动

核对命令（刷好后在当前系统 SSH 里执行）：

```bash
ls -l /dev/disk/by-partlabel/     # 应为 kernel  rootfs  storage
for n in kernel rootfs storage; do
  b=$(basename "$(readlink -f /dev/disk/by-partlabel/$n)")
  echo "$n -> $b start=$(cat /sys/block/mmcblk0/$b/start) size=$(cat /sys/block/mmcblk0/$b/size)"
done
# 随附 GPT 期望：
#   kernel  -> mmcblk0p1 start=8192    size=65536
#   rootfs  -> mmcblk0p2 start=73728   size=4096000
#   storage -> mmcblk0p3 start=4169728 size=238018527
cat /proc/cmdline                 # 应包含 root=PARTLABEL=rootfs rootwait
```

注意事项：

- **系统升级只定位并更新 `kernel`、`rootfs` 两个分区**；不格式化、不挂载 `storage`，也不改动其中的旧数据
- 本仓库固件**不写入** NOR 的 `BL2` / `FIP` / `Factory`，也不写 GPT：GPT 只在从原厂首次刷机时用随附 GPT 文件写一次，之后升级**不要重刷**
- 分区名必须就叫 `kernel` / `rootfs`：`platform.sh` 的 `CI_KERNPART="kernel"`、`CI_ROOTPART="rootfs"` 与 `emmc_do_upgrade` 都按 GPT 分区名查找设备

### 3. 为什么分区名和 NOR 分区布局很重要（和无线驱动的关系）

- **无线校准（EEPROM）**：`mt7915e` 驱动在设备树 `&wifi` 上找 `nvmem-cell` 名为 `eeprom` 的单元。本固件设备树把 SPI-NOR 分区 `Factory`（`0x180000`、`0x200000`）的 `nvmem-layout` 里 `eeprom@0`（偏移 `0x0`、长度 `0x1000` 字节）绑定给它。
  如果实际 NOR 分区布局不在这个位置/大小（比如被其它固件改过分区表），MTD 里就没有正确的 `Factory` → 驱动读不到本机校准 → 回退去请求默认文件 `mediatek/mt7981_eeprom_mt7976_dbdc.bin`，日志打印 `eeprom load fail`，结果就是**没有无线**。
- **启动与升级**：内核命令行 `root=PARTLABEL=rootfs rootwait` 要求 GPT 里存在名为 `rootfs` 的分区；`sysupgrade` 的 `emmc_do_upgrade` 按 `kernel`、`rootfs` 分区名写入。起始扇区不是写死的，GPT 布局只要保证这两个名字存在、容量足够就可启动和升级。
- **设备匹配**：镜像 `CONTROL` 中 `BOARD=sl_3000-emmc`，须与设备 `/tmp/sysinfo/board_name`（来自 DTS `compatible` = `sl,3000-emmc`）一致才能通过升级校验。
- 内核配置层面：本固件已启用 `CONFIG_NVMEM=y`、`CONFIG_NVMEM_LAYOUTS=y`（nvmem 读取 `Factory` 所需）。
  Kwrt 还固定启用了 `CONFIG_MTD_SPI_NOR_SWP_KEEP=y`（保持 NOR 写保护状态不被改动）；本仓库当前构建为内核默认（未启用）——不影响只读读取 `Factory`，如需严格对齐可自行在内核配置中加入。
- Kwrt 版固件在相同分区要求之外还有自己的一套策略（例如用 eMMC CID 哈希派生有线 MAC、默认 LAN `192.168.21.1`、内置 PassWall/OpenClash/Tailscale 等）；本仓库固件**只沿用它的硬件与分区前提**，默认 LAN 仍是 `192.168.1.1`，有线/无线 MAC 取自 NOR `Factory 0x04`。

### 4. 还没刷 U-Boot / GPT 的话（从原厂开始）

本仓库 `原厂固件刷机/` 已随附所需文件（社区方案，按原样使用）：

| 文件 | 作用 |
| --- | --- |
| `原厂固件刷机/nl_wr8103-sysbackup-ssh.bin` | 原厂配置备份：在原厂后台「恢复配置」导入，重启后开启 Dropbear SSH |
| `原厂固件刷机/spinor_fip_by.bin` | U-Boot：写入 SPI-NOR 的 `FIP` 分区 |
| `原厂固件刷机/mmcblk0_GPT_bydd.bin` | eMMC GPT：`kernel` / `rootfs` / `storage` 布局（见上表，bydd GPT） |

大致流程（详细步骤、校验和注意事项见 [刷机步骤 → 方式 0](#方式-0从原厂固件开始首次刷机先刷-u-boot--emmc-gpt)，风险自负）：

1. **开 SSH**：在原厂后台「管理 → 备份/升级」恢复 `nl_wr8103-sysbackup-ssh.bin` 配置，重启后 SSH 可登录。
2. **刷 U-Boot（FIP）**：把 `spinor_fip_by.bin` 传到 `/tmp`，SSH 执行
   ```bash
   mtd write /tmp/spinor_fip_by.bin FIP
   ```
3. **进 U-Boot WebUI**：按住 RESET 通电 10–15 秒进入，电脑设固定 IP `192.168.1.100`，浏览器打开 `http://192.168.1.1`：
   - 先刷 **eMMC GPT**（`mmcblk0_GPT_bydd.bin`）
   - 再刷 **固件**（本仓库构建出的 `…sl_3000-emmc-squashfs-sysupgrade.bin`）
4. 自动重启进入 ImmortalWrt（默认 `192.168.1.1`）。

> ⚠️ **刷机前务必备份**：整片 32MB SPI-NOR（至少备份 `Factory`、`FIP`、`BL2`、`Product`、`Custom`）和 eMMC 关键区域。
> 刷 U-Boot / GPT 有变砖风险，需 TTL 串口（115200 8N1，出厂已焊针脚）救砖。
> `原厂固件刷机/` 下的文件来自社区教程分享，仅适用于 SL-3000（硬件一致时使用），刷前建议核对「方式 0」里的 SHA-256。
> 首次从其他固件（23.05、24.10 或其他第三方固件）切入时，请先按上表核对 eMMC GPT 与 SPI-NOR 布局，正式刷入时**不要保留旧系统配置**。

---

## 刷机步骤

产物文件名：`immortalwrt-<版本号>-mediatek-filogic-sl_3000-emmc-squashfs-sysupgrade.bin`

> GitHub Actions 构建在「收集固件」时会自动把 ImmortalWrt 版本号插入文件名前缀：
> workflow 基于上游**最新的正式 tag**（任意版本线）构建（`.github/workflows/build.yml` 的 `env.IMMORTALWRT_REF: v25.12.2` 只在查询上游失败时作兜底，也可用来手动固定版本）。
> 下面命令里的文件名只是示例，请以实际下载到的为准。

### 方式 0：从原厂固件开始（首次刷机：先刷 U-Boot + eMMC GPT）

适用：机器还是**原厂固件**，没有刷过 U-Boot 和 eMMC GPT。已经刷好 U-Boot + GPT 的机器跳过本节，直接看方式 A。

> ⚠️ 刷机所需文件已放在本仓库 **`原厂固件刷机/`** 目录（来自社区教程分享，"玩数码的阿三" 方案 / bydd GPT 流程），按原样使用。仅适用于硬件一致的 SL-3000。
> 刷 U-Boot / GPT 有变砖风险，请自备 **USB-TTL 串口**（115200 8N1，出厂已焊针脚）以便救砖，风险自负。

**需要准备的文件**（`原厂固件刷机/` 下的 3 个文件 + 本仓库构建的固件）

| 文件 | 大小 | SHA-256 | 作用 |
| --- | --- | --- | --- |
| `原厂固件刷机/nl_wr8103-sysbackup-ssh.bin` | 1104 B | `ba3aa99c2b15c141afff40e2164ce418e26913ce18dccfa6f7f43364d9333817` | 原厂配置备份：在原厂后台「恢复配置」导入，重启后开启 SSH（Dropbear） |
| `原厂固件刷机/spinor_fip_by.bin` | 672345 B | `76a8e68a4e6f1240fdb813dfa7ed5f80ee3e9f22bfa1a3ae2cf043b612613c51` | U-Boot，写入 SPI-NOR 的 `FIP` 分区 |
| `原厂固件刷机/mmcblk0_GPT_bydd.bin` | 17408 B | `0166e91af57bf8b602a219125d798b766dba09ec37a3fc953fd049c3dc31b` | eMMC GPT 分区表（`kernel`/`rootfs`/`storage`，bydd 布局，见[刷机前提 第 2 节](#2-emmc-gpt-分区固件按分区名-kernel--rootfs-定位)） |
| `immortalwrt-<版本号>-mediatek-filogic-sl_3000-emmc-squashfs-sysupgrade.bin` | — | 见 Actions 产物里的 `sha256sums.txt` | 本仓库构建的固件 |

上传前可在电脑上核对文件完整性：

```bash
cd 原厂固件刷机
sha256sum nl_wr8103-sysbackup-ssh.bin spinor_fip_by.bin mmcblk0_GPT_bydd.bin
```

**步骤**

1. **原厂下开启 SSH**：进原厂后台（地址以机身标签/实际为准，常见 `192.168.211.1` 或 `192.168.1.1`）→「管理 → 备份/升级」→ 恢复配置 → 上传 `原厂固件刷机/nl_wr8103-sysbackup-ssh.bin`，设备自动重启。之后即可 `ssh root@<原厂IP>` 登录（口令/密钥按原厂固件默认或刷机包说明；原厂内核 5.4 左右）。
2. **先备份**（拿到 SSH 后立刻做）：记下 `cat /proc/mtd`、`cat /proc/partitions`、`fdisk -l /dev/mmcblk0`，并把 NOR 各分区（至少 `BL2`、`Factory`、`FIP`、`Product`、`Custom`）以及 eMMC 关键区域（`boot0`、`boot1`、首尾各 1 MiB 的 GPT）回传到电脑保存。
   ```bash
   cat /proc/mtd                    # 确认 BL2 / Factory / FIP / firmware / Product / Custom 的实际编号
   dd if=/dev/mtdX of=/tmp/Factory.bin   # X 按上面的输出填写；每个保护分区都备份一份
   ```
3. **写 U-Boot 到 NOR 的 `FIP` 分区**：
   ```bash
   scp 原厂固件刷机/spinor_fip_by.bin root@<原厂IP>:/tmp/
   ssh root@<原厂IP>
   mtd write /tmp/spinor_fip_by.bin FIP      # 分区名必须是大写 FIP，写错小写会变砖
   md5sum /dev/mtd3                          # 核对写入后的MD5值。和【3629c20ee8b16530bcd4b8502101bb55】比较
   ```
   只写 `FIP`，**不要动** `BL2`、`Factory`、`Product`、`Custom`。
4. **进入 U-Boot WebUI**：路由器断电，网线插 **LAN 口**；电脑网卡设固定 IP `192.168.1.100` / 掩码 `255.255.255.0`；**按住 RESET 键不放、通电，保持约 10–15 秒后松开**；浏览器打开 `http://192.168.1.1`。
5. **刷 eMMC GPT**：在 U-Boot WebUI 里点击“GPT UPDATE”页，选择 `原厂固件刷机/mmcblk0_GPT_bydd.bin` 写入分区表，按页面提示等待完成。刷完后分区布局为：`kernel` 起始 `8192` / `65536` 扇区，`rootfs` 起始 `73728` / `4096000` 扇区，`storage` 起始 `4169728` / `238018527` 扇区（~113.5 GiB）。
6. **刷本仓库固件**：GPT 刷好后重新按第 4 步进入 U-Boot WebUI，点击“FIRMWARE UPDATE”页，上传 `immortalwrt-<版本号>-mediatek-filogic-sl_3000-emmc-squashfs-sysupgrade.bin` 开始刷机。
7. **进入系统**：等待约 1–2 分钟自动重启；把电脑网卡改回自动获取 IP，浏览器打开 `http://192.168.1.1` 进入 LuCI 设置密码，再按「[刷后验证](#刷后验证)」核对无线、分区和 IPv6 后缀。

**注意**

- 顺序是**先 GPT、后固件**；GPT 只需刷一次，之后升级固件**不要再刷 GPT**（直接看方式 A / B）
- 原厂固件下 eMMC 通常只有单个大分区，写入随附 GPT 会重新分区，原厂 eMMC 上的数据不保留
- 刷 U-Boot / GPT 期间**不能断电**；失败用 USB-TTL 串口（115200 8N1）救砖
- `spinor_fip_by.bin` 写入的是 NOR 的 `FIP`（`mtd write … FIP`，大写）；不要写到 NOR 的 `firmware` 或 eMMC 分区
- 随附 GPT 只有 `kernel`、`rootfs`、`storage` 三个分区；NOR 的 `Factory` 校准区仍是无线 EEPROM 的唯一来源，不要擦除
- 另有一种保留原厂引导、把 ImmortalWrt 写入 NOR `firmware` 分区的社区玩法（见参考里的 Sonui 笔记），与本仓库的 eMMC + U-Boot 方案不同，不要混用

### 方式 A：U-Boot WebUI（推荐，跨版本切换最稳）

1. 路由器断电，网线插 **LAN 口**；电脑网卡设固定 IP `192.168.1.100` / 掩码 `255.255.255.0`
2. **按住 RESET 键不放，通电，保持约 10–15 秒后松开**，进入 U-Boot WebUI
3. 浏览器打开 `http://192.168.1.1`，选择固件文件上传 → 开始刷机（**不要重新刷 GPT**，GPT 已经刷过就只刷固件）
4. 等待自动重启（约 1–2 分钟），把电脑改回自动获取 IP
5. 新系统地址 `192.168.1.1`，SSH 用户名 `root`（首次登录在 LuCI 设置密码）

U-Boot 直接写 `kernel` + `rootfs` 分区，旧系统的配置不会带过去。

### 方式 B：系统内 sysupgrade（不保留配置）

仅当**当前正在运行的固件**的 `/lib/upgrade/platform.sh` 已包含 `sl,3000` 支持时才可用：

```bash
grep -q 'sl,3000' /lib/upgrade/platform.sh && echo OK || echo "请用 U-Boot WebUI 刷"
```

输出 `OK` 时：

```bash
scp immortalwrt-25.12.2-mediatek-filogic-sl_3000-emmc-squashfs-sysupgrade.bin root@192.168.1.1:/tmp/
ssh root@192.168.1.1
sysupgrade -n /tmp/immortalwrt-25.12.2-mediatek-filogic-sl_3000-emmc-squashfs-sysupgrade.bin
```

- `-n` = 不保留配置（跨版本推荐；同版本小升级可去掉 `-n` 保留配置）
- 刷写过程中 SSH 断开属正常，等设备自动重启完成

### 从 24.10 或其他旧固件切到 25.12

- 建议用**方式 A**（U-Boot WebUI）直接刷，不保留旧配置
- 旧 24.10 若也是带 `sl,3000` 支持的社区编译版，方式 B 的 `sysupgrade -n` 同样可用

---

## 刷后验证

```bash
cat /proc/mtd                              # 应能看到 Factory（来自 SPI-NOR）
iwinfo                                     # 应看到 2.4G / 5G 无线接口
dmesg | grep -iE 'mt7915|eeprom|7981'      # 不应出现 eeprom load fail / Invalid MAC
ls /lib/firmware/mediatek/                 # mt7981_wo.bin、mt7981_wm.bin 等
ip link                                    # lan1 lan2 lan3 wan
ip -6 addr show dev br-lan                 # 后缀应为 xx:xx:xx:ff:fe:xx:xx:xx（eui64）
uci get network.lan.ip6ifaceid             # eui64
ls /etc/uci-defaults/99-lan-ip6ifaceid     # 首次启动执行后已被删除（正常）
```

LuCI 里对应位置：

- 主题：系统 → 系统 → 语言和界面 → 设计 → `Argon`
- IPv6 后缀：网络 → 接口 → LAN → 编辑 → 高级设置 → IPv6 后缀 → `eui64`
- WOL：网络 → 网络唤醒

---

## 固件升级

固件升级分两步：**先重新构建一次新固件，再在路由器上用 `sysupgrade` 刷入**。无论小版本还是跨大版本，GPT 分区表、U-Boot、NOR 的 `BL2`/`FIP`/`Factory` 以及 eMMC 数据区都**不需要动**（升级只写 `kernel`、`rootfs` 分区）。

| 场景 | 构建侧改动 | 路由器侧刷法 | 是否保留配置 |
| --- | --- | --- | --- |
| 同一版本线内（新正式 tag 如 `v25.12.2 → v25.12.3`，或加包） | **自动**：每天定时检查上游任意版本线最新正式 tag，发布后自动构建（也可手动 Run workflow） | `sysupgrade`（常规方式） | **保留**（推荐） |
| 跨大版本（25.x → 26.x） | **自动**：上游发布 `v26.x.y` 正式 tag 后定时任务会自动用新版本构建（前提：补丁锚点/包名仍适配 26.x，见[大版本升级](#2-大版本升级25x--26x)）；不适配时需先更新 `patch/` | U-Boot WebUI 刷，或 `sysupgrade -n` | **不保留** |

### 1. 小版本升级（同版本线内）

#### 1.1 得到新固件

workflow 始终基于上游**最新正式 tag**（任意版本线中版本号最大的 `vX.Y.Z`，同一个 tag 的构建结果可复现），并每天 **UTC 02:00（北京时间 10:00）** 定时检查上游 `immortalwrt/immortalwrt` 是否发布了新的正式 tag（不含 `rc`/`beta`）：

- 有新 tag 且本仓库还没发布过对应 Release → **自动**用新 tag 构建并发布 Release
- 上游最新 tag 已经构建发布过 → 跳过，不会重复构建
- 想立刻构建，不必等定时任务：**Actions → Run workflow**（可选填 `ref` 指定 tag，留空即用上游最新正式 tag）

> 注意：`sort -V` 下新大版本（如 `v26.1.0`）会排在旧线（`v25.12.x`）之后被自动选中。如果新大版本需要调整补丁或包名，自动构建可能失败（不会发布 Release，第二天继续重试），处理见[大版本升级](#2-大版本升级25x--26x)。

新版本发布后的流程：

1. 等 Actions 的定时运行完成（约 1–2 小时），或手动 Run workflow
2. 在 **Releases**（`v25.12.3-日期-时间`）或 Actions 的 **Artifacts** 下载 `immortalwrt-25.12.3-mediatek-filogic-sl_3000-emmc-squashfs-sysupgrade.bin`
3. 按下面 1.2 的步骤在路由器上升级（保留配置）

> 补充：push 任意非 README 改动（如改包、改配置）时，也会用上游当时最新的正式 tag 构建。
> 若临时想固定某个版本：改 `IMMORTALWRT_REF`（查询上游失败时的兜底）或在 Run workflow 时填 `ref`；
> 若想跟踪分支最新提交（版本号显示 `25.12-SNAPSHOT`），把 `IMMORTALWRT_REF` 改成 `openwrt-25.12` 并让上游 tag 查询失败即可，不推荐日常使用。

其他：
- 下载后校验：`sha256sum -c sha256sums`
- 如果这次升级要增删软件包/默认配置：改 `configs/sl3000-emmc.config` 或 `diy/files/` 后 push，再构建

#### 1.2 路由器上升级（保留配置）

**方式 1：LuCI**

系统 → 备份/升级 → 上传新的 `…sysupgrade.bin` → 勾选**保留配置** → 刷写。

**方式 2：SSH**

```bash
scp immortalwrt-25.12.2-mediatek-filogic-sl_3000-emmc-squashfs-sysupgrade.bin root@192.168.1.1:/tmp/
ssh root@192.168.1.1
sysupgrade /tmp/immortalwrt-25.12.2-mediatek-filogic-sl_3000-emmc-squashfs-sysupgrade.bin
```

刷写期间 SSH 会断开，等设备自动重启（1–2 分钟）后重新连接即可。

#### 1.3 升级注意

- **升级前先备份**：LuCI「系统 → 备份/升级」下载配置备份，或 `sysupgrade -b /tmp/backup.tar.gz` 传到电脑；同时把当前能用的那版 `.bin` 留在本地，方便回退。
- **保留配置不会保留**：手动 `apk add` 装的包（含 kmod）不会自动重装；内置的 argon、wol、etherwake、无线驱动等编在镜像里，会随新固件一起更新。在线装过的额外包升级后再装一次，或直接写进 `configs/sl3000-emmc.config` 编进固件。
- **kmod ABI**：第三方 kmod 必须与内核版本/配置严格一致；自编固件里集成的 kmod 会随固件一起更新，无需处理。
- **升级后验证**：`iwinfo`（无线在）、`uci get network.lan.ip6ifaceid`（应为 `eui64`）、`dmesg | grep -iE 'mt7915|eeprom'`。
- 若升级后异常：先用 `sysupgrade -n`（不保留配置）重刷一次；仍不行用保留的旧固件刷回（或 U-Boot WebUI 兜底）。

### 2. 大版本升级（25.x → 26.x）

大版本升级比小版本多一层：**要先让仓库适配新分支**，然后按"跨大版本"的方式刷机（不保留配置）。

#### 2.1 仓库适配新分支

ImmortalWrt 出大版本会新开分支（如 `openwrt-26.xx`，以官方分支列表为准；可用 `git ls-remote --heads https://github.com/immortalwrt/immortalwrt | grep openwrt-26` 查看）。workflow 的定时检测**已经自动追任意版本线的最新正式 tag**（`vX.Y.Z`，包括 `26.x.y`），不需要改 workflow 去“切版本线”；需要做的是确认补丁与包能适配新大版本：

1. **核对补丁锚点**：`patch/apply-sl3000.sh` 改的 3 个文件（`filogic.mk`、`02_network`、`platform.sh`）每个大版本都可能重构（24.10→25.12 时 `platform.sh` 的 eMMC 分组就变过）。大版本正式 tag 出现后定时任务会自动尝试构建，失败时看日志：
   - 脚本打印 `[WARN] ... 请手工添加` → 锚点失效，需对照新分支对应函数调整脚本；
   - workflow「生成 .config」一步有断言（设备、`luci-theme-argon`、`luci-app-wol`、`etherwake` 必须为 y），不满足会直接失败，不会带病往下编；
   - 验证锚点的办法：apply 脚本末尾会 `grep -n 'sl_3000\|sl,3000'` 打印 3 个文件里的命中行，再 `grep -q '^CONFIG_TARGET_mediatek_filogic_DEVICE_sl_3000-emmc=y' .config`。
2. **核对软件包名**：新分支里包名/依赖可能变化，`./scripts/feeds update -a && ./scripts/feeds install -a` 之后用 `./scripts/feeds search <名字>` 确认，再改 `configs/sl3000-emmc.config`。
3. **核对内核/DTS 写法**：新版内核（如 6.12 → 6.18+）的 `mt7981b.dtsi`、`&wifi` nvmem、`&mdio_bus`/`mt7531`、SPI-NOR 分区写法可能调整；MT7981 的驱动归属（目前是 `kmod-mt7915e`）也可能变化。做法：参照新分支自带的同类机型（如 `mt7981b-huasifei-wh3000-emmc.dts`）对比修改 `patch/dts/mt7981b-sl-3000-emmc.dts` 和 `DEVICE_PACKAGES`。
4. 改完 push（此时会自动用上游最新正式 tag 重编）/ 手动 Run workflow；若 apply 脚本报 WARN 或编译报 DTS/依赖错误，按日志修正后再试。
5. 只想验证某个具体版本，可用 Run workflow 填 `ref`（如 `v26.1.0`）或临时改 `IMMORTALWRT_REF`；若新大版本尚无正式 tag，暂时把 `IMMORTALWRT_REF` 写成分支名（如 `openwrt-26.xx`，仅作兜底，不推荐长期使用）。

#### 2.2 路由器上升级（不保留配置）

跨大版本内核、网络脚本和 uci 结构都可能变，**不要保留旧版本配置**。

1. **先备份**（留作手工重设的对照，不要整体回灌）：
   ```bash
   sysupgrade -b /tmp/cfg-backup.tar.gz     # 传回电脑留存
   uci export > /tmp/uci-all.txt            # 纯文本配置，便于逐项对照
   ```
   记下 Wi-Fi SSID/密码、静态 IP、端口转发、DHCP 静态租约、DDNS、防火墙规则等。
2. **保留旧固件**：当前能用的 25.x 那版 `…sysupgrade.bin` 留在电脑上，便于回退。
3. **刷入 26.x**（与 24.10 → 25.12 相同）：
   - **推荐 U-Boot WebUI**：按住 RESET 通电 10–15 秒进入，电脑设 `192.168.1.100`，访问 `http://192.168.1.1`，上传 26.x 的 `…sl_3000-emmc-squashfs-sysupgrade.bin`（**不要重刷 GPT**）
   - 或系统内不保留配置刷：`sysupgrade -n /tmp/…26.x…sysupgrade.bin`
4. **刷完是全新系统**：按备份清单手工重设配置（`network.lan.ip6ifaceid=eui64` 由 uci-defaults 自动设好，不用管）。
5. **验证**：同「[刷后验证](#刷后验证)」一节。
6. **回退**：升级不顺利时，用 U-Boot WebUI 刷回保留的 25.x 固件（不保留配置）即可恢复。

### 3. 升级通用原则

- 升级全程只写 eMMC 的 `kernel`、`rootfs` 分区；**不动** GPT 分区表、U-Boot、NOR `BL2`/`FIP`/`Factory`、eMMC 数据区。
- 任何时候都先备份配置 + 留一份旧固件。
- 跨大版本/跨来源切换：**不保留配置**（`-n` 或 U-Boot WebUI）。
- 同版本线小升级（`v25.12.x → v25.12.y`）：保留配置即可；有异常再 `-n` 重刷。

---

## GitHub Actions 云编译

### 使用步骤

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

### workflow 做了什么（`.github/workflows/build.yml`）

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

### 修改构建内容

- 改软件包 / 目标：编辑 `configs/sl3000-emmc.config` 后 push
- 改设备树 / 补丁：编辑 `patch/` 下文件后 push
- 调整定时检查时间：改 workflow 的 `schedule.cron`（UTC 时间）
- 注意 workflow 的 `paths-ignore` 只忽略 `README.md`，其他任何文件变更都会触发

---

## 本地构建

### 通用准备

- x86_64 Linux（Ubuntu 22.04 / 24.04 或 WSL2），**非 root 用户**最省事
- 磁盘：源码 + 编译产物约 15–25 GB，建议源目录所在分区 ≥ 30 GB 空闲
- 内存：≥ 8 GB，建议 16 GB 以上。核数多时 `-j$(nproc)` 很容易 OOM（尤其 host 的 LLVM 阶段，`cc1plus` 会被 OOM 杀掉），建议并行数取 **CPU 核心数的一半**（如 `JOBS=$(( $(nproc) / 2 ))` 后 `make -j$JOBS V=s`，24 核用 12）；WSL 默认只给约一半物理内存，可在 `.wslconfig` 里加 `memory=24GB`、`swap=8GB`
- 网络：需能访问 GitHub 及各类源码镜像；国内网络建议配置代理（见 WSL 一节）

### Linux

>目录约定：本仓库根目录是 `~/sl3000`，ImmortalWrt 源码放在其下的 `openwrt/` 子目录，所以命令里用 `../patch`、`../diy`、`../configs` 回到仓库根目录。
> 如果仓库放在了别的位置（例如 `~/sl3000/repo`），把命令里的 `../patch` 等改成 `../repo/patch` 即可；没克隆本仓库直接执行第 4 步会报 `../patch/apply-sl3000.sh: No such file or directory`。

> 第 3 步会取上游**所有 `vX.Y.Z` 正式版 tag 中最新的一个**（例如 `v26.1.0` 比 `v25.12.6` 新）。如果自动取到的是新的大版本（如 26.x），`patch/apply-sl3000.sh` 的补丁锚点可能失效（脚本会打印 `[WARN]`），需先按「[固件升级 → 大版本升级](#2-大版本升级25x--26x)」核对；想固定某条版本线则手动指定 `git clone -b v25.12.6 …`。

```bash
# 1. 安装编译依赖
sudo apt-get update
sudo apt-get install -y build-essential clang flex bison g++ gawk \
  gcc-multilib g++-multilib gettext git libncurses-dev libssl-dev python3-setuptools \
  rsync swig unzip zlib1g-dev file wget curl qemu-utils upx-ucl libelf-dev

# 2. 克隆本仓库到 ~/sl3000（patch/、diy/、configs/ 都来自它）
mkdir -p ~/sl3000 && cd ~/sl3000
git clone https://github.com/wkingnet/immortalwrt-sl3000.git .

# 3. 克隆 ImmortalWrt 最新正式版 tag 的源码到 ~/sl3000/openwrt
#    自动取上游任何 vX.Y.Z 正式版里的最新一个（如 v25.12.6、v26.1.0；不含 rc/beta）
TAG=$(git ls-remote --tags --refs https://github.com/immortalwrt/immortalwrt.git \
  | sed -nE 's#.*refs/tags/(v[0-9]+\.[0-9]+\.[0-9]+)$#\1#p' | sort -V | tail -n1)
[ -n "$TAG" ] || { echo "未找到 vX.Y.Z 正式版 tag"; exit 1; }
echo "使用 ImmortalWrt tag: $TAG"
git clone -b "$TAG" --depth 1 https://github.com/immortalwrt/immortalwrt.git openwrt

# 4. 应用 SL-3000 设备支持 + 自定义文件
cd openwrt
bash ../patch/apply-sl3000.sh .
mkdir -p files && cp -r ../diy/files/. files/
chmod 0755 files/etc/uci-defaults/*

# 5. 更新 feeds，生成配置
./scripts/feeds update -a
./scripts/feeds install -a
cp ../configs/sl3000-emmc.config .config
make defconfig

# 6. 核对关键配置（应都出现）
grep -E 'DEVICE_sl_3000-emmc|luci-theme-argon|luci-app-wol|etherwake' .config

# 7. 下载 + 编译（可多轮重试下载）
JOBS=$(( $(nproc) / 2 ))        # 并行数 = CPU 核心数的一半，避免 OOM；核很多、内存偏小时可再降低
make download -j$(nproc) V=s
make -j$JOBS V=s
```

产物：

```
bin/targets/mediatek/filogic/immortalwrt-mediatek-filogic-sl_3000-emmc-squashfs-sysupgrade.bin
bin/targets/mediatek/filogic/immortalwrt-mediatek-filogic-sl_3000-emmc-initramfs-kernel.bin
```

> 本地编译产物保持 OpenWrt 默认命名（不含版本号前缀）；GitHub Actions 的「收集固件」步骤才会在文件名中插入版本号（`immortalwrt-<版本号>-mediatek-filogic-sl_3000-emmc-…`）。
> 本地想统一命名的话，自己 `cp` 改名即可，例如：
> ```bash
> VER=$(sed -nE 's/^VERSION_NUMBER:=.*,([^,)]+)\)$/\1/p' include/version.mk | head -1)
> cp bin/targets/mediatek/filogic/immortalwrt-mediatek-filogic-sl_3000-emmc-squashfs-sysupgrade.bin \
>    bin/targets/mediatek/filogic/immortalwrt-${VER}-mediatek-filogic-sl_3000-emmc-squashfs-sysupgrade.bin
> ```

> 编译中断（断电、被关终端、某包失败/OOM 后）用 `make -j$(( $(nproc) / 2 )) V=s`（核心数的一半）重新执行即可从断点续编，已完成的包不会重编。

### WSL2（Windows）

前提：`wsl -l -v` 显示版本为 **2**（WSL1 不支持 OpenWrt 编译）。

```bash
# 在 WSL 终端里执行（步骤同 Linux，但有几点 WSL 特别注意）
mkdir -p ~/sl3000 && cd ~/sl3000
# 把本仓库放到 ~/sl3000 下（仓库根目录能看到 patch/ diy/ configs/）：
git clone https://github.com/wkingnet/immortalwrt-sl3000.git .
# 或从 Windows 侧把整个仓库 cp 到 ~/sl3000

# 注意 1：不要在 /mnt/c 下编译（9P 文件系统慢且易出权限问题），一定放在 ~/ 等 ext4 路径
# 注意 2：如果你以 root 身份编译，必须加 FORCE_UNSAFE_CONFIGURE=1（GNU tar 的 configure 会拒绝 root）
export FORCE_UNSAFE_CONFIGURE=1
# 注意 3：清理掉从 Windows 继承来的 PATH，避免 GNU find 4.10 报 "relative path 'files/dotnet'"（见 FAQ）
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# 问题 4：国内网络慢/超时——让 WSL 走 Windows 代理（把端口换成你代理软件的混合端口）
#   若代理监听 127.0.0.1:1080（镜像网络模式）或网关 IP:1080（NAT 模式）：
HOST_IP=$(ip route show default | awk '{print $3}')
export http_proxy=http://$HOST_IP:1080 https_proxy=http://$HOST_IP:1080
export all_proxy=socks5h://$HOST_IP:1080
#   （也可以在 ~/.bashrc 里写 proxy_on() 函数并 source，按需开关）

# 然后同 Linux 步骤 3~7（克隆 openwrt 到 ~/sl3000/openwrt 起）
```

取回 Windows：

```bash
cp bin/targets/mediatek/filogic/*sl_3000-emmc*sysupgrade.bin /mnt/c/Users/<你的用户名>/Desktop/
# 或在 Windows 资源管理器访问：\\wsl$\Ubuntu\home\<用户名>\sl3000\openwrt\bin\targets\mediatek\filogic\
```

WSL 内存限制：默认约为主机内存一半。可在 Windows 用户目录建 `.wslconfig`：

```ini
[wsl2]
memory=12GB
processors=16
```

然后 `wsl --shutdown` 重启 WSL 生效。

### Docker

```bash
# 在仓库根目录（本 README 所在目录）执行
docker run --rm -it -v "$PWD":/repo -w /repo ubuntu:24.04 bash

# 容器内：
apt-get update && apt-get install -y build-essential clang flex bison g++ gawk \
  gcc-multilib g++-multilib gettext git libncurses-dev libssl-dev python3-setuptools \
  rsync swig unzip zlib1g-dev file wget curl qemu-utils upx-ucl libelf-dev

mkdir -p ~/sl3000 && cd ~/sl3000
# 取上游最新正式版 tag（任何 vX.Y.Z，如 v25.12.6 / v26.1.0，不含 rc/beta）
TAG=$(git ls-remote --tags --refs https://github.com/immortalwrt/immortalwrt.git \
  | sed -nE 's#.*refs/tags/(v[0-9]+\.[0-9]+\.[0-9]+)$#\1#p' | sort -V | tail -n1)
[ -n "$TAG" ] || { echo "未找到 vX.Y.Z 正式版 tag"; exit 1; }
git clone -b "$TAG" --depth 1 https://github.com/immortalwrt/immortalwrt.git openwrt
cd openwrt
bash /repo/patch/apply-sl3000.sh .
mkdir -p files && cp -r /repo/diy/files/. files/ && chmod 0755 files/etc/uci-defaults/*
./scripts/feeds update -a && ./scripts/feeds install -a
cp /repo/configs/sl3000-emmc.config .config
make defconfig
make download -j$(nproc) V=s && make -j$(( $(nproc) / 2 )) V=s
```

产物留在容器内 `~/sl3000/openwrt/bin/...`，需要在退出前 `cp` 到 `/repo/out/` 以便从宿主机取走。

---

## 定制固件：增删软件包、默认配置

### 增加软件包

1. **官方 feed 里有的包**（ImmortalWrt 25.12 自带 `packages`、`luci`、`routing`、`telephony`、`video` 五个 feed）：
   - 在 `configs/sl3000-emmc.config` 追加 `CONFIG_PACKAGE_<包名>=y`，例如
     ```
     CONFIG_PACKAGE_luci-app-sqm=y
     CONFIG_PACKAGE_luci-app-ttyd=y
     CONFIG_PACKAGE_kmod-usb3=y
     ```
   - 或者本地 `make menuconfig` → 按 `/` 搜索包名 → 选中 → 保存到 `.config`（然后把需要的行抄回 `configs/sl3000-emmc.config` 以固化）
   - 查包名：`./scripts/feeds search <关键字>` / `./scripts/feeds list | grep xxx`
   - 注意：`luci-app-xxx` 若要中文界面，可同时加 `luci-i18n-xxx-zh-cn=y`（部分包会自动带出）
2. **第三方插件（不在 feed 里）**：把包源码克隆进 `openwrt/package/` 目录（目录里须有 `Makefile`），再在 `.config` 里选 `CONFIG_PACKAGE_<名字>=y`
   ```bash
   git clone https://github.com/作者/插件仓库 /tmp/plugin
   cp -r /tmp/plugin/luci-app-xxx package/luci-app-xxx
   ```
   或者往 `feeds.conf.default` 追加 `src-git myfeed https://...;分支`，再 `./scripts/feeds update myfeed && ./scripts/feeds install -a -p myfeed`。
3. 改完 `.config` 后：
   ```bash
   make defconfig      # 自动补齐依赖
   make -j$(( $(nproc) / 2 )) V=s # 增量编译（并行数取核心数一半）
   ```
4. 注意：`kmod-*` 内核模块建议一律编进固件；刷完后在线装（ImmortalWrt 25.12 是 `apk`：`apk update && apk add <包>`）虽然也能装普通包，但自编译固件不一定有匹配 ABI 的在线 kmod。

### 增加默认配置（uci-defaults）

`diy/files/` 下的内容会在打包时并进 rootfs（相当于源码树里的 `files/` 目录）：

- `diy/files/etc/uci-defaults/<名字>`：**首次启动**执行一次，退出码 0 后自动删除。适合做一次性默认值设置。
- 例：本仓库的 `99-lan-ip6ifaceid`：
  ```sh
  #!/bin/sh
  # 默认设置 LAN 的 IPv6 后缀为 eui64（根据 br-lan 的 MAC 生成固定后缀）
  if [ -z "$(uci -q get network.lan.ip6ifaceid)" ]; then
      uci set network.lan.ip6ifaceid="eui64"
      uci commit network
  fi
  exit 0
  ```
- 也可以直接覆盖配置文件：`diy/files/etc/config/xxx`（整个文件替换，升级保留配置时会被保留）。

---

## 技术细节

### 1. 设备树（`patch/dts/mt7981b-sl-3000-emmc.dts`）

- `#include "mt7981b.dtsi"`：ImmortalWrt 25.12（内核 6.12）上游写法（24.10 时代是 `mt7981.dtsi`）
- **eMMC**：`&mmc0` 8-bit eMMC（`cap-mmc-highspeed`，52 MHz），`root=PARTLABEL=rootfs rootwait`（由 U-Boot 的 GPT 分区承载）
- **SPI-NOR**：`&spi2`（引脚 `spi2`/`spi2_wp_hold`）挂 `jedec,spi-nor`，分区表：
  `BL2`(1M) / `u-boot-env`(512K) / `Factory`(2M @0x180000) / `FIP`(2M @0x380000)
- **无线校准**：`Factory` 分区内 `nvmem-layout` 定义了两个 cell：
  - `eeprom_factory_0: eeprom@0`（`0x0`，`0x1000` 字节）—— 原厂 `MT7981_iPAiLNA_EEPROM.bin` 同内容
  - `macaddr_factory_4: macaddr@4`（`mac-base`，`0x4` 起 6 字节）
  - `&wifi { nvmem-cells = <&eeprom_factory_0>, <&macaddr_factory_4 0>; nvmem-cell-names = "eeprom", "mac-address"; }`
    驱动（mt7915e）通过 `nvmem` 取 eeprom；**若取不到**才会回退请求固件文件
    `mediatek/mt7981_eeprom_mt7976_dbdc.bin`（这就是"自编译固件没无线"的根因）。
  - `band@1`（5G）：`macaddr_factory_4 1`（即 `0x04+1`）
- **有线**：`&eth` + `&mdio_bus` 上 `mediatek,mt7531` 交换芯片，端口 `port@0..2` = `lan1..lan3`，`port@3` = `wan`，`port@6` = CPU → `gmac0`（2500base-x）
  - `gmac0` MAC = `macaddr_factory_4 (-1)`；`wan` 口 MAC = `macaddr_factory_4 (-2)`
- LED（GPIO 10/11/12 = 红/绿/蓝）、按键（GPIO 1 reset、GPIO 0 mesh）、USB（`&usb_phy`/`&xhci`）沿用社区 DTS

> 与 24.10 适配版的主要区别：用 `mt7981b.dtsi`；EEPROM 由 `mediatek,mtd-eeprom` 改为 `nvmem` cell（25.12 上游惯例）；`&wifi` 加 `#address-cells/#size-cells` 以容纳 `band@1`。

### 2. 设备定义（`filogic.mk`，由 apply 脚本追加）

```
define Device/sl_3000-emmc
  DEVICE_VENDOR := SL
  DEVICE_MODEL := 3000 eMMC
  DEVICE_DTS := mt7981b-sl-3000-emmc
  DEVICE_DTS_DIR := ../dts
  SUPPORTED_DEVICES := sl,3000-emmc
  DEVICE_PACKAGES := kmod-mt7915e kmod-mt7981-firmware mt7981-wo-firmware \
	f2fsck losetup mkf2fs kmod-fs-f2fs kmod-mmc
  IMAGE/sysupgrade.bin := sysupgrade-tar | append-metadata
endef
```

- 三个无线包缺一不可：`kmod-mt7915e`（MT7981/MT7915 系列驱动，24.10/25.12 中 MT7981 走该驱动）、
  `kmod-mt7981-firmware`（wm/wa/rom_patch 固件）、`mt7981-wo-firmware`（`mt7981_wo.bin`，外置包，不选中就没有无线）
- 默认 `KERNEL` 规则已是 `lzma | fit lzma <dtb>`，无需在设备定义里重复
- 镜像为 `sysupgrade-tar`：tar 包含 `sysupgrade-sl_3000-emmc/{CONTROL,kernel,root}`

### 3. `02_network`

- 接口布局：加入 `ucidef_set_interfaces_lan_wan "lan1 lan2 lan3" wan` 分组（交换机 3 个 LAN + 1 个 WAN）
- MAC：`mediatek_setup_macs` 里新增 `sl,3000` / `sl,3000-emmc` 分支（`Factory 0x04`）

### 4. `platform.sh`

- `platform_do_upgrade`：`sl,3000*` 进入 eMMC 组：`CI_KERNPART="kernel"`、`CI_ROOTPART="rootfs"`、`emmc_do_upgrade "$1"`
- `platform_copy_config`：`sl,3000*` 进入 `emmc_copy_config` 组（sysupgrade 保留配置时把备份写到 rootfs）

### 5. 镜像校验参考（已构建验证）

- `sha256sum -c sha256sums` 全部 OK
- manifest 含：`luci-theme-argon 3.1.4-r20261113`、`luci-app-wol`、`etherwake 1.09-r5`、`kmod-mt7915e`、`kmod-mt7981-firmware`、`mt7981-wo-firmware 20261019-r3`
- rootfs 内确认含：`etc/uci-defaults/99-lan-ip6ifaceid`(0755)、`www/luci-static/argon/...`、`www/luci-static/resources/view/wol.js`、`/usr/bin/etherwake`、`/lib/firmware/mediatek/mt7981_wm.bin`、`mt7981_wo.bin`
- kernel FIT 的 DTB 含：`sl,3000-emmc`、`SL-3000 eMMC`、`mediatek,mt7981-wmac`、`eeprom_factory_0`

---

## 排错 FAQ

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

## 仓库与固件

- 仓库地址：<https://github.com/wkingnet/immortalwrt-sl3000>
- 获取固件：仓库 **Releases**（自动发布的 `v<版本号>-日期-时间`，含固件与 `sha256sums.txt`）或 **Actions** 最新运行记录的 **Artifacts**（`sl3000-immortalwrt-<版本号>`）

## 其他

- [参考与致谢](README.md#参考与致谢)
- [免责声明](README.md#免责声明)

