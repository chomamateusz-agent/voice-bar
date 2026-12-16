DEVELOPER_DIR ?= /Applications/Xcode.app/Contents/Developer
export DEVELOPER_DIR

PROJECT := VoiceBar.xcodeproj
SCHEME := VoiceBar
DERIVED_DATA := build/DerivedData
ASC_ENV ?= $(HOME)/.appstoreconnect/asc.env
APP_BUNDLE_ID := $(shell sed -nE 's/^VB_APP_BUNDLE_ID = (.*)$$/\1/p' Config/Identity.xcconfig)
SIM_ID ?= $(shell xcrun simctl list devices available 2>/dev/null | grep -m1 -E '^[[:space:]]+iPhone' | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')
DESTINATION := platform=iOS Simulator,id=$(SIM_ID)
SIM_SIGNING := CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= PROVISIONING_PROFILE_SPECIFIER=
XCODEBUILD := xcodebuild -project $(PROJECT) -scheme $(SCHEME) -derivedDataPath $(DERIVED_DATA) -destination '$(DESTINATION)' $(SIM_SIGNING)

.PHONY: xcodeproj build test uitest kit-test bump check-sim testflight archive-check

xcodeproj:
	xcodegen generate --quiet

check-sim:
	@test -n "$(SIM_ID)" || { echo "No available iPhone Simulator; install an iOS runtime: xcodebuild -downloadPlatform iOS"; exit 1; }

build: xcodeproj check-sim
	$(XCODEBUILD) build

test: xcodeproj check-sim
	$(XCODEBUILD) clean test -skip-testing:VoiceBarUITests

uitest: xcodeproj check-sim
	$(XCODEBUILD) test -only-testing:VoiceBarUITests

kit-test:
	cd Packages/VoiceBarKit && swift test

bump:
	@current=$$(sed -nE 's/^CURRENT_PROJECT_VERSION = ([0-9]+)$$/\1/p' Config/Version.xcconfig); \
	next=$$((current + 1)); \
	sed -i '' -E "s/^CURRENT_PROJECT_VERSION = [0-9]+$$/CURRENT_PROJECT_VERSION = $$next/" Config/Version.xcconfig; \
	echo "CURRENT_PROJECT_VERSION $$current -> $$next"

testflight:
	set -a && . $(ASC_ENV) && set +a && scripts/appstore-upload.sh --confirm "$(APP_BUNDLE_ID)"

archive-check:
	set -a && . $(ASC_ENV) && set +a && scripts/appstore-upload.sh --confirm "$(APP_BUNDLE_ID)" --no-upload
