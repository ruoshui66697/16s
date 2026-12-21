# ============================================================
# Marvell（马维尔）SD8897 无线接入点 · 第 1 版
#
# 已核实的事实：
#   1. 源码原有的 hardware/amlogic/wifi/configs/wifi_modules.mk
#      只列了博通/瑞昱/高通/联发科/多合一，没有 Marvell 选项
#   2. 设备里固件是 /system/etc/firmware/mrvl/sd8897_uapsta.bin
#      与 sdio8897_sdio_combo.bin
#   3. SDIO 设备 vendor = 0x02df，接口 wlan0 / p2p0
#   4. 内核原生 mwifiex 驱动支持 SD8897 的 SDIO 接口
#
# 许可界限：固件 .bin 属于受限内容，不放进公开仓库、不复制到仓库里。
# 这里只写「名字和引用」，编译期由设备侧素材提供，符合前面定的界限。
# ============================================================

PRODUCT_PACKAGES += wpa_supplicant.conf

PRODUCT_COPY_FILES += \
    frameworks/native/data/etc/android.hardware.wifi.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.wifi.xml \
    device/m16s/wifi/wpa_supplicant.conf:$(TARGET_COPY_OUT_VENDOR)/etc/wifi/wpa_supplicant.conf

PRODUCT_PROPERTY_OVERRIDES += \
    ro.carrier=wifi-only \
    wifi.interface=wlan0 \
    wlan.driver.status=ok

PRODUCT_PACKAGES += \
    wificond \
    wifilogd \
    libwifi-hal-common-ext

# 驱动编译目标名：原 wifi_driver.mk 里没有 mrvl8897 这个目标，
# 生效时需要在该文件里加一条，或改由内核内置 mwifiex（推荐后者，省一层）
# 先声明模块列表，避免打包阶段找不到 .ko 而报错
ifeq ($(WIFI_MODULE),mrvl8897)
DEFAULT_WIFI_KERNEL_MODULES :=
WIFI_FIRMWARE_NAME := sd8897_uapsta.bin
WIFI_FIRMWARE_COMBO := sdio8897_sdio_combo.bin
WIFI_SDIO_VENDOR := 0x02df
endif
