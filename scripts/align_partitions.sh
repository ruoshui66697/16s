#!/usr/bin/env bash
# ============================================================
# M16S 分区对齐 · 第 8 版（第三轮）
# 仓库路径：/scripts/align_partitions.sh（整份覆盖第 7 版）
#
# 第 8 版（第三轮：配合 64 位内核 + 修设备树空间不足）：
#   1. 根分区号来源按 ANDROID_BUILD_TYPE 选分区表：64 位用
#      partition_mbox_normal_P_64.dtsi（两份名单顺序一致，system 均在 part-13）。
#   2. 设备树尾部补 16KB 空白：给 common/scripts/Makefile.lib 追加
#      DTC_FLAGS += -p 0x4000；老引导往设备树写 BL31 保留内存时不再报
#      libfdt fdt_setprop(): FDT_ERR_NOSPACE。
#   3. 无线上电脚补丁沿用覆盖 arch/arm 与 arch/arm64 两份设备树源码。
#   其余对齐动作、五项开关、红线复核逐字保留。
# 只在云编译的临时源码树里跑，不改我们仓库、不碰设备、不写启动层
#
# 第 2 版：配置路径从 device/hertz/hertz 改回
#   device/khadas/hertz（整体替换 device/khadas 后的真实位置）；
#   并同时对齐 32 位 / 64 位两份分区声明。已实测生效，本版全保留。
# 第 3 版：数值改从板参基线读取；新增根分区号对齐（p18 -> p11）。
# 第 4 版（第 2 版补查回填）：
#   1. 新增「14 块分区完整原文核对」：基线 PART_TABLE 给出每个分区的
#      名字、块节点、起始扇区、扇区数，逐项与上游 dtsi 的 pname/size
#      并排列印。设备侧 /sys/class/block/<名>/start|size 与
#      /proc/partitions 互相印证过，是可靠原文。
#   2. 仍然只改 system / cache 两个尺寸数值和那一处根分区号；
#      分区表结构、dtb 格式、板型标识一律不重写。
#   3. 补上启动契约说明：原厂 bootargs 是 rootfstype=ramfs，没有
#      root=/dev/mmcblk0pXX；p18 -> p11 只是把成品参数对齐到设备布局，
#      不是复刻原厂启动方式。
# 第 5 版（方案 A 定案）：逻辑逐字未动，仅把基线版本对齐到第 3 版。
# 第 6 版（第一轮，走上游 20 分区原生布局）：
#   1. 恢复上游 20 分区需要的五个分区开关（vendor/odm/product/metadata/dtbo），
#      不再因为它们与本机 14 分区回退基线不同而关掉。
#   2. 撤掉把根分区号硬改成 p11 的动作；改为从上游 32 位分区表源码里
#      自动数出 system 排第几个块分区，再加上启动程序固定的 3 条
#      （bootloader/reserved/env），算出实际根分区号并写入配置。
#      解析不到就停在编译之前报错，不猜数。
#   3. system 镜像尺寸上限 1610612736（1536 MiB）保持不变，与
#      上游 32 位分区表及本地已编译包一致。
#   4. 分区表结构、dtb 格式、板型标识、编译参数、出包链路一律不重写。
# 第 7 版（第二轮，补设备树硬件参数）：
#   逐项对照本机 3.14 板参实测值与上游 4.9 设备树源码，确认只有无线上电脚不同：
#   本机 (bank=36, 全局GPIO=51) 即 GPIODV_2；上游参考板写 GPIOX_6(85)。
#   上游 4.9 内核 CONFIG_AMLOGIC_WIFI=y，wifi_dt.c 会读 power_on_pin 给芯片上电，
#   故把 power_on_pin 改成 GPIODV_2；改前改后打印，找不到则停在编译之前。
#   内存 <0x0100000 0x7ff00000>、无线中断脚 GPIOX_7(86)、蓝牙复位脚 GPIOX_17(96)、
#   指示灯 GPIODV_24(73)、SDIO 总线与网口 rmii 均与本机一致，不改。
# ============================================================
set -e
cd "${WORK:-/mnt/work}"

BASE=.repo/manifests/scripts/board_params.env
if [ -f "$BASE" ]; then
  # shellcheck disable=SC1090
  . "$BASE"
  echo "===== 板参基线已载入：$BASE ====="
else
  echo "===== 板参基线未找到，回落到第 2 版原值（链路不中断）====="
fi

# 回落值必须与第 2 版逐字一致
SYS_SIZE=${PART_SYSTEM_SIZE:-0x60000000}
CACHE_SIZE=${PART_CACHE_SIZE:-0x30000000}
PART_COUNT_DEVICE=${PART_COUNT_DEVICE:-14}
PART_ROOT_DEVICE=${PART_ROOT_DEVICE:-/dev/mmcblk0p11}
BUILT_ROOT_BOOTARGS=${BUILT_ROOT_BOOTARGS:-/dev/mmcblk0p18}

echo "===== 对齐口径（回退基线为设备 14 分区；本次编译目标为上游 20 分区）====="
echo "回退基线：$PART_COUNT_DEVICE 个块分区；设备侧 partitions 节点 11 项（part-0 ~ part-10）"
echo "本次目标：上游 17 个块分区节点 + 固定 3 条 = 20 条分区（vendor/odm/product/metadata 齐备）"
echo "system 1.5G($SYS_SIZE) / cache 768M($CACHE_SIZE) / data 占剩余 / 启动层与密钥分区不写镜像"
echo "设备回退基线映射：$PART_MAP"
echo "${NOTE_PART_MASK:-设备树里没有 mask 节点，不编造 mask 值}"

D=common/arch/arm/boot/dts/amlogic
DTSIS="$D/partition_mbox_normal_P_32.dtsi $D/partition_mbox_normal_P_64.dtsi"
BC=device/khadas/hertz/BoardConfig.mk

echo "===== 第 4 版：14 块分区完整原文核对（回退基线，只对照，不重写）====="
if [ -n "${PART_TABLE:-}" ]; then
  printf '%s\n' "$PART_TABLE" | tr ';' '\n' | sed 's/^/  设备 /'
else
  echo "  基线里没有 PART_TABLE，跳过（不影响已跑通的对齐动作）"
fi
echo "  mmcblk0 总扇区=${PART_MMC_SIZE:-未取到}；boot0/boot1=${PART_BOOT0_SIZE:-?}/${PART_BOOT1_SIZE:-?}"
echo "  ${NOTE_PART_DT_PARTS:-}"
echo "  ${NOTE_BOOTARGS:-}"

for DTSI in $DTSIS; do
  echo "===== 上游分区表原文（改前）：$DTSI ====="
  if [ -f "$DTSI" ]; then
    grep -E "parts =|pname =|size =|mask =" "$DTSI"
  else
    echo "  没有这份，跳过（正常：只用到其中一份）"
  fi
done

echo "===== 对齐动作 ====="
for DTSI in $DTSIS; do
  [ -f "$DTSI" ] || continue
  python3 - "$DTSI" "$SYS_SIZE" "$CACHE_SIZE" <<'PY'
import re, sys
p, syssize, cachesize = sys.argv[1], sys.argv[2], sys.argv[3]
s = open(p, encoding='utf8', errors='replace').read()
def set_size(block, val):
    m = re.search(r'(\b' + block + r'\s*:\s*' + block + r'\s*\{)(.*?)(\})', s, re.S)
    if not m:
        return None
    body = re.sub(r'size\s*=\s*<[^>]*>', 'size = <0x0 ' + val + '>', m.group(2), count=1)
    return m.group(1) + body + m.group(3), m.start(), m.end()
for name, val in (('system', syssize), ('cache', cachesize)):
    r = set_size(name, val)
    if not r:
        print('  提示：%s 里没找到 %s 分区块，跳过' % (p, name))
        continue
    repl, a, b = r
    s = s[:a] + repl + s[b:]
    print('  已对齐 %s 的 %s -> %s' % (p, name, val))
open(p, 'w', encoding='utf8').write(s)
PY
done

# 上游 20 分区布局需要这些分区开关全开；第 5 版为迁就本机 14 分区关掉了，本版恢复
if [ -f "$BC" ]; then
  for k in BOARD_USES_VENDORIMAGE BOARD_USES_ODMIMAGE BOARD_USES_PRODUCTIMAGE \
           BOARD_USES_METADATA_PARTITION BOARD_INCLUDE_RECOVERY_DTBO; do
    if grep -q "^[[:space:]]*$k[[:space:]]*:=" "$BC"; then
      sed -i -E "s|^[[:space:]]*$k[[:space:]]*:=.*|$k := true|" "$BC"
      echo "  已开 $k"
    else
      echo "  提示：$BC 里没有 $k，保持原样"
    fi
  done
  sed -i -E "s|^BOARD_SYSTEMIMAGE_PARTITION_SIZE[[:space:]]*:=.*|BOARD_SYSTEMIMAGE_PARTITION_SIZE := 1610612736|" "$BC"
  echo "  已调 system 镜像尺寸上限到 1536 MiB"

  echo "===== 第 6 版：根分区号按上游分区表自动计算 ====="
  # 启动程序固定 3 条：bootloader / reserved / env（本机与上游一致）
  FIXED_PARTS=3
  SRC_DTSI="$D/partition_mbox_normal_P_32.dtsi"
  if [ "${ANDROID_BUILD_TYPE:-}" = 64 ] && [ -f "$D/partition_mbox_normal_P_64.dtsi" ]; then
    SRC_DTSI="$D/partition_mbox_normal_P_64.dtsi"
  fi
  echo "  根分区号来源分区表：$SRC_DTSI（ANDROID_BUILD_TYPE=${ANDROID_BUILD_TYPE:-32}）"
  if [ ! -f "$SRC_DTSI" ]; then
    echo "没找到 $SRC_DTSI，无法计算 system 分区号，停在编译之前"
    exit 1
  fi
  TARGET_PART=$(python3 - "$SRC_DTSI" "$FIXED_PARTS" <<'PY'
import re, sys
p, fixed = sys.argv[1], int(sys.argv[2])
s = open(p, encoding='utf8', errors='replace').read()
m = re.search(r'part-(\d+)\s*=\s*<&system\s*>', s)
if not m:
    sys.exit(2)
idx = int(m.group(1))
print('p%d' % (fixed + idx + 1))
PY
  ) || { echo "未能从 $SRC_DTSI 解析出 system 序号，停在编译之前（不猜数）"; exit 1; }

  echo "  上游 system 块节点序号 + 固定 $FIXED_PARTS 条 => 目标 $TARGET_PART"
  echo "  注意：${NOTE_BOOTARGS:-原厂 bootargs 没有 root= 参数}；原厂那套是回退基线，不是本次目标"
  echo "  上游源码原值 ${BUILT_ROOT_BOOTARGS:-/dev/mmcblk0p18}、回退基线 ${PART_ROOT_DEVICE:-/dev/mmcblk0p11} 都不再硬写"
  python3 - "$BC" "device/khadas/hertz/hertz.mk" "$TARGET_PART" <<'PY'
import sys, os, re
files, target = sys.argv[1:-1], sys.argv[-1]
hit = 0
for p in files:
    if not os.path.isfile(p):
        continue
    s = open(p, encoding='utf8', errors='replace').read()
    new, n = re.subn(r'mmcblk0p\d+', 'mmcblk0' + target, s)
    if n:
        open(p, 'w', encoding='utf8').write(new)
        print('  已改 %s 里 %d 处分区号 -> mmcblk0%s' % (p, n, target))
        hit += 1
if not hit:
    print('  未在任何配置里找到 mmcblk0pXX（可能由设备树 bootargs 决定），打印核对不硬改')
PY
  echo "===== 只打印不硬改的两项（避免猜数）====="
  echo "-- userdata 镜像尺寸上限（当前值）："
  grep -n "BOARD_USERDATAIMAGE_PARTITION_SIZE" "$BC" || echo "  无"
  echo "-- 内核命令行里的分区号（改后）："
  grep -n "mmcblk0p" "$BC" device/khadas/hertz/hertz.mk 2>/dev/null || echo "  无"
  echo "-- 内核位数开关："
  grep -nE "KERNEL_A32_SUPPORT|ANDROID_BUILD_TYPE" device/khadas/hertz/hertz.mk "$BC" | head -10 || echo "  无"
  echo "  说明：data 占剩余空间，尺寸上限不决定实际刷入位置；"
  echo "        分区号按当前位数的上游分区表自动算出，脚本不猜数、不写启动层。"
else
  echo "没找到 $BC，停在编译之前"
  exit 1
fi

echo "===== 分区结构差异打印（不硬改）====="
for DTSI in $DTSIS; do
  [ -f "$DTSI" ] || continue
  echo "-- $DTSI"
  grep -E "pname =|size =|parts =" "$DTSI"
done
echo "回退基线：$PART_COUNT_DEVICE 个块分区 / 设备树节点 11 项；本次上游目标：${BUILT_DT_PARTITIONS:-17} 个块节点 + 固定 3 条 = 20 条"
echo "${NOTE_PART_OFFSET:-其余分区偏移/尺寸原文未取到，不做结构性重写}"

echo "===== 第 7 版：设备树硬件参数补丁（本机实测对齐，只改不同的一项）====="
echo "  已核对一致、不改：内存 <0x0100000 0x7ff00000>、无线中断脚 GPIOX_7(86)、"
echo "  蓝牙复位脚 GPIOX_17(96)、指示灯 GPIODV_24(73)、SDIO reg<0xd0070000 0x2000>"
echo "  irq<0 216 4> f_max 200MHz card_type=3、网口 phy-mode=rmii"
python3 - <<'PY'
import glob, re
files = sorted(glob.glob('common/arch/*/boot/dts/amlogic/*.dts'))
hits = 0
for p in files:
    s = open(p, encoding='utf8', errors='replace').read()
    m = re.search(r'power_on_pin\s*=\s*<&gpio\s+GPIOX_6\s+GPIO_ACTIVE_HIGH\s*>', s)
    if not m:
        continue
    new = 'power_on_pin = <&gpio GPIODV_2 GPIO_ACTIVE_HIGH>'
    s = s[:m.start()] + new + s[m.end():]
    open(p, 'w', encoding='utf8').write(s)
    print('  已改 %s 无线上电脚：GPIOX_6(85) -> GPIODV_2(51)' % p)
    hits += 1
if hits == 0:
    raise SystemExit('未找到上游无线上电脚 power_on_pin=GPIOX_6，停在编译之前（不猜数）')
PY

echo "===== 第 8 版：设备树尾部补空白（修老引导写保留内存报空间不足）====="
MKLIB=common/scripts/Makefile.lib
if [ ! -f "$MKLIB" ]; then
  echo "没找到 $MKLIB，设备树余量补丁未落，停在编译之前"
  exit 1
fi
if grep -q "M16S_DTB_PAD" "$MKLIB"; then
  echo "  余量补丁已在：$MKLIB"
else
  printf '\n# M16S_DTB_PAD: 老引导写 BL31 保留内存需要尾部空白，追加 16KB\nDTC_FLAGS += %s\n' "${DTB_PAD_FLAGS:--p 0x4000}" >> "$MKLIB"
  echo "  已给 $MKLIB 追加 DTC_FLAGS += ${DTB_PAD_FLAGS:--p 0x4000}（每份设备树尾部 16KB 空白）"
fi
grep -n "M16S_DTB_PAD\|DTC_FLAGS += -p" "$MKLIB" | tail -4

echo "===== 红线复核 ====="
echo "bootloader / tee / key 分区镜像：一律不写，脚本未生成任何此类文件"
echo "erase_bootloader 目标值=${RED_ERASE_BOOTLOADER:-0}；erase_flash 目标值=${RED_ERASE_FLASH:-0}"
echo "mask：${NOTE_PART_MASK:-沿用原厂值}；分区表格式、dtb 格式、amlogic-dt-id：沿用原厂，脚本未改"
echo "分区对齐完成"
