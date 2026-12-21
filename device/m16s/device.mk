# 产品文件清单：把哪些文件拷进固件
# 基准：device/khadas/kvim2/device.mk（沿用大量 Khadas 通用盒子配置）

PRODUCT_COPY_FILES += \
    device/khadas/common/products/mbox/init.amlogic.system.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/init.amlogic.rc \
    device/m16s/init.amlogic.board.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/hw/init.amlogic.board.rc \
    device/khadas/common/products/mbox/ueventd.amlogic.rc:$(TARGET_COPY_OUT_VENDOR)/ueventd.rc

PRODUCT_PACKAGES += \
    android.hardware.drm@1.0-impl:32 \
    android.hardware.drm@1.0-service \
    android.hardware.drm@1.1-service.clearkey \
    gps.amlogic

# 遥控：只拷我们自己写的配置，不复制原厂 remote.tab* 等受限文件
PRODUCT_COPY_FILES += \
    device/m16s/remote/remote.conf:$(TARGET_COPY_OUT_VENDOR)/etc/remote.conf

# 红外/蓝牙语音遥控的键布局，生效时按设备侧实际 Vendor_*.kl 核对后补
PRODUCT_COPY_FILES += \
    device/khadas/common/products/mbox/Vendor_0001_Product_0001.kl:$(TARGET_COPY_OUT_VENDOR)/usr/keylayout/Vendor_0001_Product_0001.kl \
    device/khadas/common/products/mbox/Vendor_1915_Product_0001.kl:$(TARGET_COPY_OUT_VENDOR)/usr/keylayout/Vendor_1915_Product_0001.kl
ifneq ($(TARGET_BUILD_GOOGLE_ATV), true)
PRODUCT_COPY_FILES += \
    device/khadas/common/Generic.kl:$(TARGET_COPY_OUT_VENDOR)/usr/keylayout/Generic.kl
endif

PRODUCT_AAPT_CONFIG := xlarge hdpi xhdpi
PRODUCT_AAPT_PREF_CONFIG := hdpi

ifneq ($(TARGET_BUILD_GOOGLE_ATV), true)
DEVICE_PACKAGE_OVERLAYS := \
    device/m16s/overlay
endif

$(call inherit-product, frameworks/native/build/tablet-7in-hdpi-1024-dalvik-heap.mk)
PRODUCT_PACKAGES += android.hardware.health@2.0-service
