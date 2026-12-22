#!/usr/bin/env bash
# ============================================================
# M16S 分区对齐 · 第 1 版
# 放的位置：仓库 /scripts/align_partitions.sh
# 只在云编译的临时源码树里跑，不改我们仓库、不碰设备、不写启动层
# ============================================================
set -e
cd "${WORK:-/mnt/work}"

echo "===== 对齐口径（来自设备只读结果）====="
echo "14 个块分区；设备树 partitions 节点 11 项（part-0 ~ part-10）"
echo "system 1.5G / cache 768M / data 占剩余 / 启动层与密钥分区不写镜像"
echo "mask 沿用原厂值，不猜、不改"

# ---- 对齐表：想改数值只改这两行 ----
# 0x60000000 = 1536 MiB（1.5G）；0x30000000 = 768 MiB
SYS_SIZE=0x60000000
CACHE_SIZE=0x30000000

DTSI=common/arch/arm/boot/dts/amlogic/partition_mbox_normal_P_32.dtsi
BC=device/hertz/hertz/BoardConfig.mk

echo "===== 上游分区表原文（改前）====="
if [ -f "$DTSI" ]; then
  grep -E "parts =|pname =|size =|mask =" "$DTSI"
else
  echo "没找到 $DTSI，停在编译之前"
  exit 1
fi

echo "===== 对齐动作 ====="
# 1) 打包分区声明里 system / cache 的尺寸对齐到设备口径
python3 - "$DTSI" "$SYS_SIZE" "$CACHE_SIZE" <<'PY'
import re, sys
p, syssize, cachesize = sys.argv[1], sys.argv[2], sys.argv[3]
s = open(p, encoding='utf8', errors='replace').read()
def set_size(block, val):
    # 只改指定分区块内的 size 行，不碰别的
    m = re.search(r'(\b' + block + r'\s*:\s*' + block + r'\s*\{)(.*?)(\})', s, re.S)
    if not m:
        return False
    body = re.sub(r'size\s*=\s*<[^>]*>', 'size = <0x0 ' + val + '>', m.group(2), count=1)
    return m.group(1) + body + m.group(3), m.start(), m.end()
for name, val in (('system', syssize), ('cache', cachesize)):
    r = set_size(name, val)
    if not r:
        print('  提示：没找到 %s 分区块，跳过' % name)
        continue
    repl, a, b = r
    s = s[:a] + repl + s[b:]
    print('  已对齐 %s -> %s' % (name, val))
open(p, 'w', encoding='utf8').write(s)
PY

# 2) 上游参考板把新布局分区开关全开着，跟这台机器的老布局对不上，关掉
if [ -f "$BC" ]; then
  for k in BOARD_USES_VENDORIMAGE BOARD_USES_ODMIMAGE BOARD_USES_PRODUCTIMAGE \
           BOARD_USES_METADATA_PARTITION BOARD_INCLUDE_RECOVERY_DTBO; do
    if grep -q "^[[:space:]]*$k[[:space:]]*:=" "$BC"; then
      sed -i -E "s|^[[:space:]]*$k[[:space:]]*:=.*|$k := false|" "$BC"
      echo "  已关 $k"
    fi
  done
  # 镜像尺寸上限不能小于设备分区，调到不小于对齐表
  sed -i -E "s|^BOARD_SYSTEMIMAGE_PARTITION_SIZE[[:space:]]*:=.*|BOARD_SYSTEMIMAGE_PARTITION_SIZE := 1610612736|" "$BC"
  echo "  已调 system 镜像尺寸上限到 1536 MiB"
  echo "===== 只打印不硬改的两项（避免猜数）====="
  echo "-- userdata 镜像尺寸上限（当前值）："
  grep -n "BOARD_USERDATAIMAGE_PARTITION_SIZE" "$BC" || echo "  无"
  echo "-- 内核命令行里的分区号："
  grep -n "mmcblk0p" "$BC" || echo "  无"
  echo "  说明：data 占剩余空间，尺寸上限不决定实际刷入位置；"
  echo "        分区号沿用原厂 U-Boot 契约，脚本不猜、不硬改。"
else
  echo "没找到 $BC，停在编译之前"
  exit 1
fi

echo "===== 对齐后对照 ====="
grep -E "pname =|size =" "$DTSI"
echo "===== 红线复核 ====="
echo "bootloader / tee / key 分区镜像：一律不写，脚本未生成任何此类文件"
echo "分区表格式、dtb 格式、amlogic-dt-id：沿用原厂，脚本未改"
echo "分区对齐完成"
