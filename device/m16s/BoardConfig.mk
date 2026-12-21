# ============================================================
# M16S（天猫魔盒 3Pro）板级配置 · 第 1 版备用件
# 基准：device/khadas/kvim2/BoardConfig.mk 的真实写法，按我们只读结果改值
#
# 术语：
#   BoardConfig.mk = 板级配置，告诉编译系统 CPU 架构、分区大小、显示、内核参数
#   ANDROID_BUILD_TYPE = 64 → 用户态 64 位（安卓 9 的 64 位形态）
#   下面带「待核对」的项：值来自样板或只读摸底，生效前需按实际树再对一次
# ============================================================

PRODUCT_DIR := m16s

# ---- CPU / 位数 ----
# 硬件是 Cortex-A53（支持 64 位），目标分支 khadas-vims-pie_64 走 64 位用户态
ifneq ($(ANDROID_BUILD_TYPE), 64)
TARGET_CPU_ABI := armeabi-v7a
TARGET_CPU_ABI2 := armeabi
TARGET_CPU_SMP := true
TARGET_ARCH := arm
TARGET_ARCH_VARIANT := armv7-a-neon
TARGET_CPU_VARIANT := cortex-a9
else
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-a
TARGET_CPU_VARIANT := generic
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_SMP := true

TARGET_2ND_ARCH := arm
TARGET_2ND_ARCH_VARIANT := armv7-a-neon
TARGET_2ND_CPU_VARIANT := cortex-a9
TARGET_2ND_CPU_ABI := armeabi-v7a
TARGET_2ND_CPU_ABI2 := armeabi

TARGET_SUPPORTS_32_BIT_APPS := true
TARGET_SUPPORTS_64_BIT_APPS := true
endif

TARGET_USES_64_BIT_BINDER := true

TARGET_NO_BOOTLOADER := false
TARGET_NO_KERNEL := false
TARGET_NO_RADIOIMAGE := true

# 平台代号：只读结果 ro.board.platform = gxm，板级 ID = gxm_q201_2g
TARGET_BOARD_PLATFORM := gxm
TARGET_BOOTLOADER_BOARD_NAME := m16s

TARGET_BOOTLOADER_IS_2ND := true

# ---- 显示 ----
USE_OPENGL_RENDERER := true
NUM_FRAMEBUFFER_SURFACE_BUFFERS := 3
MAX_VIRTUAL_DISPLAY_DIMENSION := 1920
TARGET_APP_LAYER_USE_CONTINUOUS_BUFFER := false
USE_HWC2 := true
HWC_DISPLAY_NUM := 1
HWC_PRIMARY_FRAMEBUFFER_WIDTH := 1920
HWC_PRIMARY_FRAMEBUFFER_HEIGHT := 1080
HWC_PRIMARY_CONNECTOR_TYPE := "hdmi"
HWC_DISABLE_CURSOR_PLANE := true

# ---- 摄像头（盒子没有，用 USB 摄像头兜底，同样板）----
USE_CAMERA_STUB := false
BOARD_HAVE_FRONT_CAM := false
BOARD_HAVE_BACK_CAM := false
BOARD_USE_USB_CAMERA := true
IS_CAM_NONBLOCK := true
BOARD_HAVE_FLASHLIGHT := false
BOARD_HAVE_HW_JPEGENC := true

# ---- 分区（关键：必须与原厂启动层认得的分区表一致）----
# 只读摸底得到的原厂分区：
#   system 1.5G、cache 768M、data 11.6G、bootloader/reserved/env 归启动层
# 下面数值沿用样板，属于「待核对」：
#   生效前要用设备树 partitions 节点 + /proc/partitions 的实际值替换，
#   分区表对不上会导致烧录成功但不开机。
TARGET_USERIMAGES_USE_EXT4 := true
BOARD_USERDATAIMAGE_PARTITION_SIZE := 576716800
BOARD_FLASH_BLOCK_SIZE := 4096

BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_USES_VENDORIMAGE := true
TARGET_COPY_OUT_VENDOR := vendor

ifneq ($(BOARD_BUILD_SYSTEM_ROOT_IMAGE), true)
BOARD_ROOT_EXTRA_FOLDERS += odm
endif

BOARD_ODMIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_USES_ODMIMAGE := true
BOARD_USES_METADATA_PARTITION := true
BOARD_USES_PRODUCTIMAGE := true
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE := ext4
TARGET_COPY_OUT_PRODUCT := product

BOARD_DTBIMAGE_PARTITION_SIZE := 262144
BOARD_BOOTIMAGE_PARTITION_SIZE := 16777216

ifeq ($(ANDROID_BUILD_TYPE), 64)
BOARD_SYSTEMIMAGE_PARTITION_SIZE := 1551892480
BOARD_VENDORIMAGE_PARTITION_SIZE := 335544320
BOARD_ODMIMAGE_PARTITION_SIZE := 134217728
BOARD_PRODUCTIMAGE_PARTITION_SIZE := 134217728
else
BOARD_SYSTEMIMAGE_PARTITION_SIZE := 1342177280
BOARD_VENDORIMAGE_PARTITION_SIZE := 335544320
BOARD_ODMIMAGE_PARTITION_SIZE := 134217728
BOARD_PRODUCTIMAGE_PARTITION_SIZE := 134217728
endif

BOARD_PREBUILT_DTBOIMAGE := out/target/product/$(PRODUCT_DIR)/$(PRODUCT_DIR)-kernel/dtbo.img
BOARD_DTBOIMG_PARTITION_SIZE := 8388608
BOARD_KERNEL_CMDLINE += androidboot.dtbo_idx=0

ifeq ($(BOARD_BUILD_DISABLED_VBMETAIMAGE), true)
ifeq ($(BOARD_BUILD_SYSTEM_ROOT_IMAGE), true)
ifneq ($(AB_OTA_UPDATER),true)
BOARD_KERNEL_CMDLINE += --cmdline "root=/dev/mmcblk0p18"
endif
endif
endif

# 这一项决定打包时产出 update.img（USB 线刷工具吃的包）
TARGET_SUPPORT_USB_BURNING_V2 := true
TARGET_AMLOGIC_RES_PACKAGE := device/m16s/logo_img_files

ifeq ($(BOARD_BUILD_SYSTEM_ROOT_IMAGE), true)
TARGET_RECOVERY_FSTAB := device/m16s/recovery/recovery_system.fstab
else
TARGET_RECOVERY_FSTAB := device/m16s/recovery/recovery.fstab
endif

USE_E2FSPROGS := true

BOARD_KERNEL_BASE := 0x0
BOARD_KERNEL_OFFSET := 0x1080000

BOARD_USES_GENERIC_AUDIO := false
BOARD_USES_ALSA_AUDIO := true
TARGET_RELEASETOOLS_EXTENSIONS := device/khadas/common
TARGET_USE_BLOCK_BASE_UPGRADE := true
TARGET_OTA_UPDATE_DTB := true

TARGET_RECOVERY_PIXEL_FORMAT := BGRA_8888
TARGET_RECOVERY_UI_LIB += libamlogic_ui
TARGET_RECOVERY_UI_LIB += \
    librecovery_amlogic \
    libenv \
    libsystemcontrol_static
ifneq ($(AB_OTA_UPDATER),true)
TARGET_RECOVERY_UPDATER_LIBS := libinstall_amlogic
TARGET_RECOVERY_UPDATER_EXTRA_LIBS += libenv libsystemcontrol_static libsecurity libfdt
endif

include device/khadas/common/sepolicy.mk
MALLOC_SVELTE := true

PRODUCT_FULL_TREBLE_OVERRIDE := true
BOARD_PROPERTY_OVERRIDES_SPLIT_ENABLED := true
PRODUCT_SHIPPING_API_LEVEL := 28
TARGET_USES_MKE2FS := true

ifneq ($(TARGET_BUILD_GOOGLE_ATV), true)
DEVICE_MANIFEST_FILE := device/khadas/common/products/mbox/manifest/manifest_aosp.xml
else
DEVICE_MANIFEST_FILE := device/khadas/common/products/mbox/manifest/manifest_gtvs.xml
endif

AUTO_PATCH_AB := device/khadas/common/products/mbox/manifest/ab_update.sh
ifeq ($(AB_OTA_UPDATER),true)
$(shell ($(AUTO_PATCH_AB) $(DEVICE_MANIFEST_FILE)))
endif

BOARD_HAS_ADTV := true
BOARD_VNDK_VERSION := current
BOARD_BOOTIMG_HEADER_VERSION := 1
BOARD_INCLUDE_RECOVERY_DTBO := true
