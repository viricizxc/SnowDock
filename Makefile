TARGET := iphone:clang:16.5:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless
INSTALL_TARGET_PROCESSES = SpringBoard

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = SnowDock
SnowDock_FILES = Tweak.x
SnowDock_CFLAGS = -fobjc-arc -Wno-error
SnowDock_FRAMEWORKS = UIKit QuartzCore

include $(THEOS_MAKE_PATH)/tweak.mk
SUBPROJECTS += SnowDockPrefs
include $(THEOS_MAKE_PATH)/aggregate.mk
