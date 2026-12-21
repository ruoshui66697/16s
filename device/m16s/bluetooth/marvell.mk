# ============================================================
# Marvell 蓝牙接入点 · 第 1 版
#
# 已核实：源码原有 bluetooth.mk 只支持 RTKBT / QCABT / BCMBT / MTKBT，
# 没有 Marvell。设备里是 mbt8xxx.ko（3.14 内核模块）+ 平台专用蓝牙 HAL，
# 这两样都不能跨到 4.9 / 64 位复用，只能做集成。
#
# 第一轮目标只是能开机进桌面，蓝牙先按「不启用厂商专用栈」写，
# 走安卓通用蓝牙实现；语音遥控走 UHID（一种输入设备注入方式）。
# ============================================================

ifeq ($(BOARD_HAVE_BLUETOOTH),true)
PRODUCT_PROPERTY_OVERRIDES += \
    config.disable_bluetooth=false \
    ro.vendor.autoconnectbt.isneed=false \
    ro.vendor.autoconnectbt.nameprefix=M16S_RC \
    persist.bluetooth.has_bleremote=1

PRODUCT_PACKAGES += \
    Bluetooth \
    bt_vendor.conf \
    bt_stack.conf \
    bt_did.conf \
    android.hardware.bluetooth@1.0-impl \
    android.hardware.bluetooth@1.0-service

PRODUCT_COPY_FILES += \
    device/m16s/bluetooth/bt_vendor.conf:$(TARGET_COPY_OUT_VENDOR)/etc/bluetooth/bt_vendor.conf \
    frameworks/native/data/etc/android.hardware.bluetooth.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.bluetooth.xml \
    frameworks/native/data/etc/android.hardware.bluetooth_le.xml:$(TARGET_COPY_OUT_VENDOR)/etc/permissions/android.hardware.bluetooth_le.xml
endif

# 原 bluetooth_driver.mk 里没有 MRVLBT 目标，
# 生效时要么补一条，要么直接把 mrvl 蓝牙固件放进 vendor 由通用栈使用。
# 固件名只记录、不放进公开仓库。
MRVL_BT_FIRMWARE_NAME := sd8897_uapsta.bin
