ARCHS = arm64
TARGET = iphone:clang:latest:14.0

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = CFMenu

CFMenu_FILES = Tweak.xm \
    CFMenu.mm \
    CFLog.mm \
    CFSettings.mm \
    Hooker.mm \
    IL2CPP.mm \
    Patcher.mm \
    Features.mm

CFMenu_CFLAGS = -fobjc-arc -std=c++17 -I$(THEOS_PROJECT_DIR) -I./dobby/include
CFMenu_LDFLAGS = -L./dobby/lib -ldobby
CFMenu_LIBRARIES = substrate

include $(THEOS_MAKE_PATH)/tweak.mk
