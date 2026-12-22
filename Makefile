export ARCHS = arm64 arm64e
export TARGET = iphone:clang:latest:14.0
export DEBUG = 0

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = CFMenu

CFMenu_FILES = Tweak.xm \
	Menu/CFMenu.mm \
	Core/CFLog.mm \
	Core/CFSettings.mm \
	Core/Hooker.mm \
	Core/IL2CPP.mm \
	Core/Patcher.mm \
	Features/Features.mm

CFMenu_CFLAGS = -fobjc-arc -std=c++17 \
	-I$(THEOS_PROJECT_DIR)/Menu \
	-I$(THEOS_PROJECT_DIR)/Core \
	-I$(THEOS_PROJECT_DIR)/Features

CFMenu_FRAMEWORKS = UIKit Foundation

# ---- Dobby (opcional) -------------------------------------------------
# Se vendor/dobby/lib/libdobby.a existir, entra no build e os hooks
# funcionam tambem em aparelho NAO jailbroken (TrollStore / ESign).
# Sem Dobby: hooks via MSHookFunction (Substrate/ElleKit) em JB.
DOBBY_LIB = $(THEOS_PROJECT_DIR)/vendor/dobby/lib/libdobby.a
ifneq ($(wildcard $(DOBBY_LIB)),)
CFMenu_CFLAGS += -DHAVE_DOBBY=1 -I$(THEOS_PROJECT_DIR)/vendor/dobby/include
CFMenu_LDFLAGS += $(DOBBY_LIB)
endif

include $(THEOS_MAKE_PATH)/tweak.mk
