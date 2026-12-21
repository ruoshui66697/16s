# ============================================================
# 内核编译规则 · 第 1 版备用件
# 基准：device/khadas/kvim2/Kernel.mk 的真实写法
#
# 术语：
#   KERNEL_DEVICETREE = 设备树名，决定编哪个 .dts、产出哪个 .dtb
#   KERNEL_DEFCONFIG = 内核配置模板
#   CROSS_COMPILE = 交叉编译器前缀（源码把位置写死在 /opt/toolchains 下）
#   dt.img = 打包进线刷包的设备树小文件
# ============================================================

KERNEL_ROOTDIR := common
KERNEL_KO_OUT := $(PRODUCT_OUT)/obj/lib_vendor

INSTALLED_KERNEL_TARGET := $(PRODUCT_OUT)/kernel
BOARD_MKBOOTIMG_ARGS := --kernel_offset $(BOARD_KERNEL_OFFSET) --header_version $(BOARD_BOOTIMG_HEADER_VERSION)
INSTALLED_2NDBOOTLOADER_TARGET := $(PRODUCT_OUT)/2ndbootloader
INSTALLED_BOARDDTB_TARGET := $(PRODUCT_OUT)/dt.img

ifeq ($(PRODUCT_BUILD_SECURE_BOOT_IMAGE_DIRECTLY),true)
	INSTALLED_BOARDDTB_TARGET := $(INSTALLED_BOARDDTB_TARGET).encrypt
endif

# 设备树名：改成 m16s，对应 kernel_dts/meson-gxm-m16s.dts
# 板级 ID 在 dts 里写成 gxm_q201_2g（原厂 U-Boot 按它选 dtb）
KERNEL_DEVICETREE := m16s
KERNEL_DEFCONFIG := kvim2_defconfig

-include device/khadas/common/media_modules.mk
-include device/khadas/common/tb_modules.mk
-include hardware/amlogic/wifi/configs/wifi_modules.mk
-include hardware/amlogic/bluetooth/configs/bluetooth_modules.mk

KERNEL_ARCH := arm64
DTBO_DEVICETREE := android_p_overlay_dt
KERNEL_OUT := $(TARGET_OUT_INTERMEDIATES)/KERNEL_OBJ

# 这两套写死位置，第 14 版流程已经在编译前补齐并验货
ifeq ($(KERNEL_A32_SUPPORT), true)
KERNEL_DEFCONFIG := kvim_a32_defconfig
KERNEL_ARCH := arm
INTERMEDIATES_KERNEL := $(KERNEL_OUT)/arch/$(KERNEL_ARCH)/boot/uImage
PREFIX_CROSS_COMPILE=/opt/toolchains/gcc-linaro-6.3.1-2017.02-x86_64_arm-linux-gnueabihf/bin/arm-linux-gnueabihf-
BUILD_CONFIG := $(KERNEL_DEFCONFIG)
else
KERNEL_DEFCONFIG := kvim2_defconfig
KERNEL_ARCH := arm64
INTERMEDIATES_KERNEL := $(KERNEL_OUT)/arch/$(KERNEL_ARCH)/boot/Image.gz
PREFIX_CROSS_COMPILE=/opt/toolchains/gcc-linaro-6.3.1-2017.02-x86_64_aarch64-linux-gnu/bin/aarch64-linux-gnu-
BUILD_CONFIG := $(KERNEL_DEFCONFIG)
endif

KERNEL_CONFIG := $(KERNEL_OUT)/.config
BOARD_VENDOR_KERNEL_MODULES += $(PRODUCT_OUT)/obj/lib_vendor/ddr_window_64.ko
BOARD_VENDOR_KERNEL_MODULES += $(DEFAULT_MEDIA_KERNEL_MODULES)
BOARD_VENDOR_KERNEL_MODULES += $(DEFAULT_WIFI_KERNEL_MODULES)
BOARD_VENDOR_KERNEL_MODULES += $(DEFAULT_TB_DETECT_KERNEL_MODULES)

$(KERNEL_OUT):
	mkdir -p $(KERNEL_OUT)

$(KERNEL_CONFIG): $(KERNEL_OUT)
	$(MAKE) -C $(KERNEL_ROOTDIR) O=../$(KERNEL_OUT) ARCH=$(KERNEL_ARCH) CROSS_COMPILE=$(PREFIX_CROSS_COMPILE) $(BUILD_CONFIG)

$(INTERMEDIATES_KERNEL): $(KERNEL_OUT) $(KERNEL_CONFIG) $(INSTALLED_BOARDDTB_TARGET)
ifeq ($(KERNEL_A32_SUPPORT), true)
	$(MAKE) -C $(KERNEL_ROOTDIR) O=../$(KERNEL_OUT) ARCH=$(KERNEL_ARCH) CROSS_COMPILE=$(PREFIX_CROSS_COMPILE) modules uImage
else
	$(MAKE) -C $(KERNEL_ROOTDIR) O=../$(KERNEL_OUT) ARCH=$(KERNEL_ARCH) CROSS_COMPILE=$(PREFIX_CROSS_COMPILE) modules Image.gz
endif
	$(MAKE) KERNEL_ARCH=$(KERNEL_ARCH) CROSS_COMPILE=$(PREFIX_CROSS_COMPILE) -f hardware/amlogic/wifi/configs/wifi_driver.mk $(WIFI_MODULE)
	$(MAKE) KERNEL_ARCH=$(KERNEL_ARCH) CROSS_COMPILE=$(PREFIX_CROSS_COMPILE) -f hardware/amlogic/bluetooth/configs/bluetooth_driver.mk BLUETOOTH_INF=$(BLUETOOTH_INF) $(BLUETOOTH_MODULE)
	mkdir -p $(PRODUCT_OUT)/$(TARGET_COPY_OUT_VENDOR)/lib/modules/
	cp $(KERNEL_KO_OUT)/* $(PRODUCT_OUT)/$(TARGET_COPY_OUT_VENDOR)/lib/modules/

$(INSTALLED_2NDBOOTLOADER_TARGET): $(INSTALLED_BOARDDTB_TARGET) $(BOARD_PREBUILT_DTBOIMAGE) | $(ACP)
	$(transform-prebuilt-to-target)

$(INSTALLED_KERNEL_TARGET): $(INTERMEDIATES_KERNEL) | $(ACP)
	$(transform-prebuilt-to-target)

-include device/khadas/common/gpu/t82x-kernel.mk
