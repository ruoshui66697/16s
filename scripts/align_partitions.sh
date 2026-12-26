#!/usr/bin/env bash
# ============================================================
# M16S 分区对齐 · 第 5 版
# 放的位置：仓库 /scripts/align_partitions.sh（覆盖第 4 版）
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
# 第 5 版（方案 A 定案）：逻辑逐字未动，仅把基线版本对齐到第 3 版；
#   第 3 版基线保留全部 PART_ 键名与取值，本脚本无需任何改动。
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

echo "===== 对齐口径（来自设备只读结果 + 板参基线）====="
echo "$PART_COUNT_DEVICE 个块分区；设备侧 partitions 节点 11 项（part-0 ~ part-10）"
echo "system 1.5G($SYS_SIZE) / cache 768M($CACHE_SIZE) / data 占剩余 / 启动层与密钥分区不写镜像"
echo "设备块分区映射：$PART_MAP"
echo "${NOTE_PART_MASK:-设备树里没有 mask 节点，不编造 mask 值}"

D=common/arch/arm/boot/dts/amlogic
DTSIS="$D/partition_mbox_normal_P_32.dtsi $D/partition_mbox_normal_P_64.dtsi"
BC=device/khadas/hertz/BoardConfig.mk

echo "===== 第 4 版：14 块分区完整原文核对（只对照，不重写）====="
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

# 上游参考板把新布局分区开关全开着，跟这台机器的老布局对不上，关掉
if [ -f "$BC" ]; then
  for k in BOARD_USES_VENDORIMAGE BOARD_USES_ODMIMAGE BOARD_USES_PRODUCTIMAGE \
           BOARD_USES_METADATA_PARTITION BOARD_INCLUDE_RECOVERY_DTBO; do
    if grep -q "^[[:space:]]*$k[[:space:]]*:=" "$BC"; then
      sed -i -E "s|^[[:space:]]*$k[[:space:]]*:=.*|$k := false|" "$BC"
      echo "  已关 $k"
    fi
  done
  sed -i -E "s|^BOARD_SYSTEMIMAGE_PARTITION_SIZE[[:space:]]*:=.*|BOARD_SYSTEMIMAGE_PARTITION_SIZE := 1610612736|" "$BC"
  echo "  已调 system 镜像尺寸上限到 1536 MiB"

  echo "===== 第 3 版：根分区号对齐（只改有实证的这一项）====="
  # 第 31 版成品实测 /dev/mmcblk0p18；设备只读确认 system=p11
  OLD=$(printf '%s' "$BUILT_ROOT_BOOTARGS" | sed 's|.*/||')
  NEW=$(printf '%s' "$PART_ROOT_DEVICE" | sed 's|.*/||')
  echo "  目标：$OLD -> $NEW"
  echo "  注意：${NOTE_BOOTARGS:-原厂 bootargs 没有 root= 参数}"
  python3 - "$BC" "device/khadas/hertz/hertz.mk" "$OLD" "$NEW" <<'PY'
import sys, os
files, old, new = sys.argv[1:-2], sys.argv[-2], sys.argv[-1]
hit = 0
for p in files:
    if not os.path.isfile(p):
        continue
    s = open(p, encoding='utf8', errors='replace').read()
    if old in s:
        open(p, 'w', encoding='utf8').write(s.replace(old, new))
        print('  已改 %s 里的 %s -> %s' % (p, old, new))
        hit += 1
if not hit:
    print('  未在任何配置里找到 %s（正常：分区号可能由设备树 bootargs 决定），打印不硬改' % old)
PY
  echo "===== 只打印不硬改的两项（避免猜数）====="
  echo "-- userdata 镜像尺寸上限（当前值）："
  grep -n "BOARD_USERDATAIMAGE_PARTITION_SIZE" "$BC" || echo "  无"
  echo "-- 内核命令行里的分区号（改后）："
  grep -n "mmcblk0p" "$BC" device/khadas/hertz/hertz.mk 2>/dev/null || echo "  无"
  echo "-- 内核位数开关："
  grep -nE "KERNEL_A32_SUPPORT|ANDROID_BUILD_TYPE" device/khadas/hertz/hertz.mk "$BC" | head -10 || echo "  无"
  echo "  说明：data 占剩余空间，尺寸上限不决定实际刷入位置；"
  echo "        分区号除上面这一处外沿用原厂 U-Boot 契约，脚本不猜、不硬改。"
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
echo "设备侧：$PART_COUNT_DEVICE 个块分区 / 设备树节点 11 项；成品实测新布局 $BUILT_DT_PARTITIONS 项"
echo "${NOTE_PART_OFFSET:-其余分区偏移/尺寸原文未取到，不做结构性重写}"

echo "===== 红线复核 ====="
echo "bootloader / tee / key 分区镜像：一律不写，脚本未生成任何此类文件"
echo "erase_bootloader 目标值=${RED_ERASE_BOOTLOADER:-0}；erase_flash 目标值=${RED_ERASE_FLASH:-0}"
echo "mask：${NOTE_PART_MASK:-沿用原厂值}；分区表格式、dtb 格式、amlogic-dt-id：沿用原厂，脚本未改"
echo "分区对齐完成"
