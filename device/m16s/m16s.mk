# ============================================================
# M16S（天猫魔盒 3Pro）产品定义 · 第 1 版备用件
# 基准：device/khadas/kvim2/kvim2.mk 的真实写法，只换板子相关项
#
# 术语：
#   inherit-product = 继承一份现成配置（这里大量沿用 Khadas 通用盒子配置）
#   PRODUCT_NAME / PRODUCT_DEVICE = 产品名，决定 lunch 目标与输出目录
#   TARGET_PARTITION_DTSI = 分区描述文件，决定打包时的分区表长什么样
#   WIFI_MODULE / BLUETOOTH_MODULE = 选无线、蓝牙用哪套驱动
# ============================================================

PRODUCT_DIR := m16s

ifeq ($(ANDROID_BUILD_TYPE), 64)
$(call inherit-product, build/target/product/core_64_bit.mk)
endif

$(call inherit-product, device/khadas/common/products/mbox/product_mbox.mk)
$(call inherit-product, device/m16s/device.mk)
$(call inherit-product-if-exists, vendor/google/products/gms.mk)

TARGET_WITH_MEDIA_EXT_LEVEL := 4
ifeq ($(TARGET_WITH_MEDIA_EXT_LEVEL), 4)
    TARGET_WITH_MEDIA_EXT := true
    TARGET_WITH_SWCODEC_EXT := true
    TARGET_WITH_CODEC_EXT := true
    TARGET_WITH_PLAYERS_EXT := true
endif

PRODUCT_PROPERTY_OVERRIDES += \
        ro.hdmi.device_type=4 \
        ro.hdmi.set_menu_language=true \
        persist.sys.hdmi.keep_awake=false \
        persist.vendor.sys.cec.set_menu_language=false

PRODUCT_NAME := m16s
PRODUCT_DEVICE := m16s
PRODUCT_BRAND := Amlogic
PRODUCT_MODEL := M16S
PRODUCT_MANUFACTURER := Amlogic

TARGET_KERNEL_BUILT_FROM_SOURCE := true
PRODUCT_TYPE := mbox
WITH_LIBPLAYER_MODULE := false
OTA_UP_PART_NUM_CHANGED := false

BOARD_AML_VENDOR_PATH := vendor/amlogic/common/
BOARD_WIDEVINE_TA_PATH := vendor/amlogic/
BOARD_AML_TDK_KEY_PATH := device/khadas/common/tdk_keys/

# 第一轮不碰密钥、不开安全启动签名，保持和「不动启动层」一致
BUILD_WITH_AVB := true
ifeq ($(BUILD_WITH_AVB),true)
BOARD_BUILD_DISABLED_VBMETAIMAGE := true
BOARD_AVB_ALGORITHM := SHA256_RSA2048
BOARD_AVB_KEY_PATH := device/khadas/common/security/testkey_rsa2048.pem
BOARD_AVB_ROLLBACK_INDEX := 0
endif
BOARD_BUILD_SYSTEM_ROOT_IMAGE := true

# ---- 分区描述 / 固件描述 ----
# 样板在 64 位时选 partition_mbox_normal_P_64.dtsi，
# 但之前编译日志里打包设备树走的是 _32.dtsi（ARCH=arm）。
# 这一项属于「待核对」：生效前要按原厂 U-Boot 认得的分区表格式定，
# 不能凭样板值直接改设备。
TARGET_NO_RECOVERY := false
ifeq ($(ANDROID_BUILD_TYPE), 64)
TARGET_PARTITION_DTSI := partition_mbox_normal_P_64.dtsi
else
TARGET_PARTITION_DTSI := partition_mbox_normal_P_32.dtsi
endif

ifeq ($(BOARD_BUILD_SYSTEM_ROOT_IMAGE), true)
ifeq ($(BOARD_BUILD_DISABLED_VBMETAIMAGE), true)
TARGET_FIRMWARE_DTSI := firmware_system.dtsi
else
TARGET_FIRMWARE_DTSI := firmware_avb_system.dtsi
endif
else
TARGET_FIRMWARE_DTSI := firmware_normal.dtsi
endif

BOARD_CACHEIMAGE_PARTITION_SIZE := 69206016
BOARD_CACHEIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 25165824

# ---- 内核位数开关（重要，提前写清）----
# 样板 kvim2.mk 里 KERNEL_A32_SUPPORT 默认 true，
# 也就是「64 位安卓用户态 + 32 位内核(uImage)」，日志里 ARCH=arm 就是它。
# 要出 64 位内核就把它设 false（走 arm64 + Image.gz + 64 位编译器）。
# 我们设备原厂是 64 位内核，所以这一项属于阶段 2 实刷要验证的契约之一，
# 现在保持与样板一致，不提前改。
ifndef KERNEL_A32_SUPPORT
KERNEL_A32_SUPPORT := true
endif

PRODUCT_COPY_FILES += \
    device/m16s/fstab.amlogic:$(TARGET_COPY_OUT_VENDOR)/etc/fstab.amlogic

PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.ethernet.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.ethernet.xml

BOARD_ALSA_AUDIO := tiny
include device/khadas/common/audio.mk

PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.camera.external.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.camera.external.xml

# 原厂机本来就是 Widevine L3 软件实现，第一轮不设 L1 目标
ifeq ($(BOARD_WIDEVINE_OEMCRYPTO_LEVEL),)
BOARD_WIDEVINE_OEMCRYPTO_LEVEL := 3
endif

$(call inherit-product, device/khadas/common/media.mk)

PRODUCT_LOCALES := zh_CN en_US zh_TW zh_HK
BUILD_WITH_LOWMEM_COMMON_CONFIG := true
BOARD_USES_USB_PM := true
include device/khadas/common/software.mk
PRODUCT_PROPERTY_OVERRIDES += \
    ro.sf.lcd_density=280

# ============================================================
# 无线 / 蓝牙：本方案唯一需要真集成的一块
# 已核实：hardware/amlogic/wifi/configs/wifi_modules.mk 与
#         hardware/amlogic/bluetooth/configs/bluetooth_driver.mk
#         里都没有 Marvell（马维尔）选项，所以不能只改个变量。
# 下面先留出我们自己的接入文件，驱动走内核原生 mwifiex（支持 SD8897 SDIO）。
# 固件 sd8897_uapsta.bin / sdio8897_sdio_combo.bin 是受限内容，
# 不放进公开仓库，只在配置里写名字，编译期由设备侧素材提供。
# ============================================================
WIFI_MODULE := mrvl8897
include device/m16s/wifi/marvell.mk

BOARD_HAVE_BLUETOOTH := true
BLUETOOTH_MODULE := MRVLBT
include device/m16s/bluetooth/marvell.mk
