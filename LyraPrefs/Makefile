ARCHS = arm64
TARGET = iphone:clang:12.4:12.0

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = LyraPrefs

LyraPrefs_FILES = LYRootListController.m
LyraPrefs_FRAMEWORKS = UIKit
LyraPrefs_PRIVATE_FRAMEWORKS = Preferences
LyraPrefs_INSTALL_PATH = /Library/PreferenceBundles
LyraPrefs_CFLAGS = -fobjc-arc -Wno-deprecated-module-dot-map

include $(THEOS_MAKE_PATH)/bundle.mk
