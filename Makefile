SHELL := /bin/zsh

APP := LowBat
BUILD := build
APP_DIR := $(BUILD)/Payload/$(APP).app
VERSION := $(shell plutil -extract CFBundleShortVersionString raw -o - Resources/Info.plist)
TIPA := $(BUILD)/LowBatCountdown-v$(VERSION).tipa
PLATFORM := iphoneos
TARGET := arm64-apple-ios15.0
SDK := $(shell xcrun --sdk $(PLATFORM) --show-sdk-path)
CC := xcrun --sdk $(PLATFORM) clang
SWIFT := xcrun --sdk $(PLATFORM) swiftc
HOST_CC := xcrun --sdk macosx clang
ICON_SOURCE := Resources/AppIcon-source.png
ASSET_FILES := $(shell find Resources/Assets.xcassets -type f)
LEGAL_FILES := $(wildcard Resources/Legal/Terms-CN.txt Resources/Legal/Privacy-CN.txt Resources/Legal/Terms-INTL.txt Resources/Legal/Privacy-INTL.txt)

M_SOURCES := Sources/main.m Sources/LBShared.m Sources/LBApp.m Sources/LBHud.m
C_SOURCES := Sources/LBState.c
SWIFT_OBJECT := $(BUILD)/LBViews.o
OBJECTS := $(patsubst Sources/%.m,$(BUILD)/%.o,$(M_SOURCES)) $(patsubst Sources/%.c,$(BUILD)/%.o,$(C_SOURCES)) $(SWIFT_OBJECT)

CFLAGS := -target $(TARGET) -isysroot $(SDK) -O2 -fvisibility=hidden -Wall -Wextra -Werror -ISources -I$(BUILD)
OBJCFLAGS := $(CFLAGS) -fobjc-arc -fmodules
SWIFTFLAGS := -target $(TARGET) -sdk $(SDK)
LDFLAGS := $(SWIFTFLAGS) -Xlinker -dead_strip -framework Foundation -framework UIKit -framework CoreGraphics -framework QuartzCore -framework AudioToolbox

.PHONY: all package simulator app test clean inspect serve icons
.DELETE_ON_ERROR:

icons: $(ICON_SOURCE)
	python3 scripts/generate_icons.py $(ICON_SOURCE) Resources/Assets.xcassets/AppIcon.appiconset

Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png: $(ICON_SOURCE) scripts/generate_icons.py
	python3 scripts/generate_icons.py $(ICON_SOURCE) Resources/Assets.xcassets/AppIcon.appiconset

all: test package

$(BUILD):
	mkdir -p $(BUILD)

$(BUILD)/%.o: Sources/%.m | $(BUILD)
	$(CC) $(OBJCFLAGS) -c $< -o $@

$(BUILD)/%.o: Sources/%.c | $(BUILD)
	$(CC) $(CFLAGS) -c $< -o $@

$(SWIFT_OBJECT): Sources/LBViews.swift Sources/LBHead.h Sources/LBState.h | $(BUILD)
	$(SWIFT) $(SWIFTFLAGS) -O -module-name LowBat -parse-as-library -import-objc-header Sources/LBHead.h -emit-objc-header-path $(BUILD)/LowBat-Swift.h -c $< -o $@

$(BUILD)/LBApp.o: $(SWIFT_OBJECT)
$(patsubst Sources/%.m,$(BUILD)/%.o,$(M_SOURCES)): Sources/LBHead.h Sources/LBState.h

$(APP_DIR)/$(APP): $(OBJECTS) Makefile Resources/Info.plist Resources/entitlements.plist Resources/iwmei-avatar.jpg $(ASSET_FILES) $(LEGAL_FILES) LICENSE THIRD_PARTY_NOTICES.md
	mkdir -p $(APP_DIR)
	$(SWIFT) $(OBJECTS) $(LDFLAGS) -o $@
	cp Resources/Info.plist $(APP_DIR)/Info.plist
	cp LICENSE $(APP_DIR)/
	cp THIRD_PARTY_NOTICES.md $(APP_DIR)/
	cp Resources/iwmei-avatar.jpg $(APP_DIR)/
	cp Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-60@2x.png $(APP_DIR)/AppIcon60x60@2x.png
	cp Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-60@3x.png $(APP_DIR)/AppIcon60x60@3x.png
	cp Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-76@2x.png $(APP_DIR)/AppIcon76x76@2x~ipad.png
	cp Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-60@3x.png $(APP_DIR)/icon.png
ifneq ($(LEGAL_FILES),)
	cp $(LEGAL_FILES) $(APP_DIR)/
endif
ifeq ($(PLATFORM),iphoneos)
	xcrun actool Resources/Assets.xcassets --compile $(APP_DIR) --platform $(PLATFORM) --minimum-deployment-target 15.0 --app-icon AppIcon --output-partial-info-plist $(BUILD)/asset-info.plist --target-device iphone --target-device ipad --output-format human-readable-text
	/usr/libexec/PlistBuddy -c "Merge $(BUILD)/asset-info.plist" $(APP_DIR)/Info.plist 2>/dev/null || true
	ldid -SResources/entitlements.plist $@
endif

app: $(APP_DIR)/$(APP)

simulator:
	$(MAKE) BUILD=$(BUILD)/simulator PLATFORM=iphonesimulator TARGET=arm64-apple-ios15.0-simulator app

package: $(APP_DIR)/$(APP)
	cd $(BUILD) && rm -f $(notdir $(TIPA)) && zip -qry $(notdir $(TIPA)) Payload
	@print -r -- "Built $(TIPA)"

test: | $(BUILD)
	$(HOST_CC) -std=c11 -Wall -Wextra -Werror -ISources Tests/test_state.c Sources/LBState.c -o $(BUILD)/test_state
	$(BUILD)/test_state

inspect: package
	file $(APP_DIR)/$(APP)
	plutil -lint $(APP_DIR)/Info.plist Resources/entitlements.plist
	plutil -extract CFBundleIcons xml1 -o - $(APP_DIR)/Info.plist
	test -f $(APP_DIR)/Assets.car
	ldid -e $(APP_DIR)/$(APP)
	unzip -l $(TIPA)

clean:
	rm -rf $(BUILD)

serve: package
	@python3 scripts/serve.py
