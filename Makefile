# 26Home — iOS 12 build (rootful, arm64) for e.g. iPod touch 6 (A8).
#
# Deployment target is 12.0 so APIs newer than iOS 12 are weak-linked instead of
# hard-required (a hard reference makes dyld refuse to load the dylib on iOS 12).
# Use the newest SDK you have; the deployment target is what matters.
#
# Rootful is the default (iOS 12 jailbreaks: checkra1n, unc0ver, Chimera...).
# For a modern rootless/roothide build override on the command line, e.g.:
#   make package THEOS_PACKAGE_SCHEME=rootless ARCHS="arm64 arm64e" TARGET=iphone:clang:latest:15.0
TARGET := iphone:clang:latest:12.0
ARCHS = arm64
INSTALL_TARGET_PROCESSES = SpringBoard Preferences

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = 26Home

26Home_FILES = H26Compat.m H26Safety.m \
               LGLiveBackdropView.m LGAdjustableBlurView.m HomeCustomizationMenu.m HomeCustomizationMenu18.m LGCustomIconGenerator2.m LGButtonView.m Home26LiquidMenu.m \
               Hooks/HooksCommon.m \
               Hooks/EditingButtons.x \
               Hooks/IconView.x \
               Hooks/BadgesAndWidgets.x \
               Hooks/SpringBoardCore.x \
               Hooks/Preferences.x \
               Hooks/Spotlight.x \
               Hooks/Main.x
# Metal was linked but never used; dropping it keeps the load footprint small.
26Home_FRAMEWORKS = UIKit QuartzCore CoreGraphics CoreImage
26Home_CFLAGS = -fobjc-arc -fvisibility=hidden -O2 -Iinclude -Wno-unguarded-availability-new
26Home_LDFLAGS = -Wl,-dead_strip

include $(THEOS_MAKE_PATH)/tweak.mk
SUBPROJECTS += 26HomePrefs
include $(THEOS_MAKE_PATH)/aggregate.mk
