THEOS ?= $(HOME)/theos
THEOS_DEVICE_IP ?= 192.168.0.119
THEOS_DEVICE_PORT ?= 22

ARCHS = arm64
TARGET = iphone:clang:12.4:12.0
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = Lyra

Lyra_FILES = $(wildcard Sources/*.x) $(wildcard Sources/*.m)
Lyra_CFLAGS = -fobjc-arc -Wall -Wno-deprecated-declarations -Wno-deprecated-module-dot-map -ISources
Lyra_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore

ifneq ($(FINALPACKAGE),1)
Lyra_CFLAGS += -DDEBUG_LOG
endif

include $(THEOS_MAKE_PATH)/tweak.mk

SUBPROJECTS += LyraPrefs
include $(THEOS_MAKE_PATH)/aggregate.mk
