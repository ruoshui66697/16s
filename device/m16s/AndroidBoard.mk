# 板级入口：拉进内核编译规则和通用打包规则
# 对应样板 device/khadas/kvim2/AndroidBoard.mk
LOCAL_PATH := $(call my-dir)

include $(LOCAL_PATH)/Kernel.mk
include device/khadas/common/factory.mk
