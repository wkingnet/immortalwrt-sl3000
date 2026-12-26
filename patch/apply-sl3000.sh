#!/usr/bin/env bash
# =============================================================
# 给 ImmortalWrt / OpenWrt 25.12 添加 SL-3000 设备支持
# 用法（任意位置执行）：
#   bash apply-sl3000.sh /path/to/immortalwrt
# 环境变量：
#   WITH_NOR=0  只注册 eMMC 机型（默认同时注册 NOR 机型）
# =============================================================
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOP="${1:-./openwrt}"
WITH_NOR="${WITH_NOR:-1}"

FILOGIC_MK="$TOP/target/linux/mediatek/image/filogic.mk"
NETWORK_SCRIPT="$TOP/target/linux/mediatek/filogic/base-files/etc/board.d/02_network"
PLATFORM_SH="$TOP/target/linux/mediatek/filogic/base-files/lib/upgrade/platform.sh"
DTS_DIR="$TOP/target/linux/mediatek/dts"

for f in "$FILOGIC_MK" "$NETWORK_SCRIPT" "$PLATFORM_SH"; do
	[ -f "$f" ] || { echo "找不到 $f，请确认参数是 ImmortalWrt 25.12 源码根目录"; exit 1; }
done

echo "==> 1/4 复制 DTS 到 target/linux/mediatek/dts/"
mkdir -p "$DTS_DIR"
cp "$SRC/dts/mt7981b-sl-3000-emmc.dts" "$DTS_DIR/"
[ "$WITH_NOR" = "0" ] || cp "$SRC/dts/mt7981b-sl-3000.dts" "$DTS_DIR/"
echo "    [OK] mt7981b-sl-3000-emmc.dts" $( [ "$WITH_NOR" = "0" ] || echo "+ mt7981b-sl-3000.dts" )

echo "==> 2/4 在 filogic.mk 注册设备"
if grep -q 'Device/sl_3000-emmc' "$FILOGIC_MK"; then
	echo "    [SKIP] 已存在 sl_3000-emmc 设备定义"
else
	{
		if [ "$WITH_NOR" != "0" ]; then
			cat <<'EOF'

define Device/sl_3000
  DEVICE_VENDOR := SL
  DEVICE_MODEL := 3000
  DEVICE_DTS := mt7981b-sl-3000
  DEVICE_DTS_DIR := ../dts
  SUPPORTED_DEVICES := sl,3000
  DEVICE_PACKAGES := kmod-mt7915e kmod-mt7981-firmware mt7981-wo-firmware f2fsck losetup mkf2fs kmod-fs-f2fs kmod-mmc
  IMAGE/sysupgrade.bin := sysupgrade-tar | append-metadata
endef
TARGET_DEVICES += sl_3000
EOF
		fi
		cat <<'EOF'

define Device/sl_3000-emmc
  DEVICE_VENDOR := SL
  DEVICE_MODEL := 3000 eMMC
  DEVICE_DTS := mt7981b-sl-3000-emmc
  DEVICE_DTS_DIR := ../dts
  SUPPORTED_DEVICES := sl,3000-emmc
  DEVICE_PACKAGES := kmod-mt7915e kmod-mt7981-firmware mt7981-wo-firmware f2fsck losetup mkf2fs kmod-fs-f2fs kmod-mmc
  IMAGE/sysupgrade.bin := sysupgrade-tar | append-metadata
endef
TARGET_DEVICES += sl_3000-emmc
EOF
	} >> "$FILOGIC_MK"
	echo "    [OK] 已追加到 filogic.mk"
fi

echo "==> 3/4 在 02_network 配置接口和 MAC 来源"
python3 - "$NETWORK_SCRIPT" <<'PYEOF'
import sys

path = sys.argv[1]
with open(path, encoding="utf-8") as f:
    content = f.read()
orig = content

# 3a. 接口布局：3 个 LAN 口 + 1 个 WAN 口（都在 MT7531 交换芯片上）
anchor_if = "\trouterich,ax3000-ubootmod|\\\n"
if "sl,3000" not in content.split("mediatek_setup_macs")[0]:
    if anchor_if in content:
        content = content.replace(
            anchor_if, anchor_if + "\tsl,3000*|\\\n", 1)
        print("    [OK] 接口布局分组已加入 sl,3000*")
    else:
        print("    [WARN] 未找到接口布局锚点，请手工把 sl,3000* 加到 lan1..lan3/wan 的分组里")

# 3b. MAC 配置：在 mediatek_setup_macs 的 case $board in 后面插入
mac_block = (
    "\tsl,3000)\n"
    "\t\tlan_mac=$(mtd_get_mac_binary Factory 0x04)\n"
    "\t\twan_mac=$(macaddr_add \"$lan_mac\" -2)\n"
    "\t\tlabel_mac=$lan_mac\n"
    "\t\t;;\n"
    "\tsl,3000-emmc)\n"
    "\t\tlan_mac=$(mtd_get_mac_binary Factory 0x04)\n"
    "\t\twan_mac=$(macaddr_add \"$lan_mac\" -2)\n"
    "\t\tlabel_mac=$lan_mac\n"
    "\t\t;;\n"
)
if "sl,3000)" not in content:
    idx = content.find("mediatek_setup_macs()")
    case_idx = content.find("\tcase $board in\n", idx) if idx >= 0 else -1
    if case_idx >= 0:
        pos = case_idx + len("\tcase $board in\n")
        content = content[:pos] + mac_block + content[pos:]
        print("    [OK] MAC 配置 case 已插入 mediatek_setup_macs")
    else:
        print("    [WARN] 未找到 mediatek_setup_macs 的 case 锚点，请手工添加 MAC 配置")
else:
    print("    [SKIP] MAC 配置已存在")

if content != orig:
    with open(path, "w", encoding="utf-8") as f:
        f.write(content)
PYEOF

echo "==> 4/4 在 platform.sh 让 sysupgrade 支持 eMMC（kernel/rootfs 分区）"
python3 - "$PLATFORM_SH" <<'PYEOF'
import sys

path = sys.argv[1]
with open(path, encoding="utf-8") as f:
    content = f.read()
orig = content

# 4a. platform_do_upgrade：加入 emmc_do_upgrade 分支（CI_KERNPART=kernel / CI_ROOTPART=rootfs）
a1 = "\tsmartrg,sdg-8734)\n\t\tCI_KERNPART=\"kernel\"\n"
n1 = "\tsl,3000*|\\\n\tsmartrg,sdg-8734)\n\t\tCI_KERNPART=\"kernel\"\n"
if "sl,3000" not in content.split("platform_copy_config")[0]:
    if a1 in content:
        content = content.replace(a1, n1, 1)
        print("    [OK] platform_do_upgrade 已加入 sl,3000*")
    else:
        print("    [WARN] 未找到 platform_do_upgrade 锚点，请手工把 sl,3000* 加进 emmc_do_upgrade 分组")

# 4b. platform_copy_config：sysupgrade 时保留配置
a2 = "\tubnt,unifi-6-plus)\n\t\temmc_copy_config\n"
n2 = "\tsl,3000*|\\\n\tubnt,unifi-6-plus)\n\t\temmc_copy_config\n"
if "sl,3000" not in content.split("platform_copy_config", 1)[-1]:
    if a2 in content:
        content = content.replace(a2, n2, 1)
        print("    [OK] platform_copy_config 已加入 sl,3000*")
    else:
        print("    [WARN] 未找到 platform_copy_config 锚点，请手工添加")

if content != orig:
    with open(path, "w", encoding="utf-8") as f:
        f.write(content)
PYEOF

echo
echo "===== 验证 ====="
grep -n 'sl_3000\|sl,3000' "$FILOGIC_MK" "$PLATFORM_SH" "$NETWORK_SCRIPT" || true
echo
CFG_HINT="$SRC/sl3000-emmc.config"
[ -f "$SRC/configs/sl3000-emmc.config" ] && CFG_HINT="$SRC/configs/sl3000-emmc.config"

echo "完成。下一步："
echo "  cd $TOP"
echo "  cp $CFG_HINT .config   # 或自己 make menuconfig 选 SL 3000 eMMC"
echo "  make defconfig && make download -j\$(nproc) && make -j\$(nproc) V=s"
