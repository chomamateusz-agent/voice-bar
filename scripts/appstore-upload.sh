#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<USAGE
Usage: ASC_KEY_ID=... ASC_ISSUER_ID=... ASC_KEY_PATH=... TEAM_ID=... scripts/appstore-upload.sh --confirm <bundle id> [--no-upload]

Archives VoiceBar for iOS, signs it with automatic signing through the
App Store Connect API key, verifies the exported IPA and uploads it to
App Store Connect for TestFlight. <bundle id> must repeat VB_APP_BUNDLE_ID
from Config/Identity.xcconfig; the first upload fixes it for good, so it is
refused while IDENTITY_IS_PLACEHOLDER = YES. --no-upload stops after the
verified export. Bump the build number first (make bump).
USAGE
}

confirmed_bundle_id=
upload=1
while [[ $# -gt 0 ]]; do
    case "$1" in
        --confirm)
            if [[ $# -lt 2 || "$2" == --* ]]; then
                echo "--confirm needs a value." >&2
                exit 2
            fi
            confirmed_bundle_id="$2"
            shift
            ;;
        --no-upload) upload=0 ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown argument: $1" >&2
            usage >&2
            exit 2
            ;;
    esac
    shift
done

missing=()
for name in ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_PATH TEAM_ID; do
    [[ -n "${!name:-}" ]] || missing+=("$name")
done
if ((${#missing[@]})); then
    echo "Refusing to upload: set ${missing[*]}." >&2
    exit 2
fi
if [[ ! -f "$ASC_KEY_PATH" ]]; then
    echo "Refusing to upload: no API key file at $ASC_KEY_PATH." >&2
    exit 2
fi
key_path="$(cd "$(dirname "$ASC_KEY_PATH")" && pwd -P)/$(basename "$ASC_KEY_PATH")"
if [[ "$key_path" == */claude-tmp/* || "$key_path" == */repositories/voice-bar* ]]; then
    echo "Refusing to upload: $key_path is inside a served folder or the repository." >&2
    exit 2
fi
if (( 8#$(stat -f %Lp "$key_path") & 8#077 )); then
    echo "Refusing to upload: $key_path is readable by other users. Run chmod 600 on it." >&2
    exit 2
fi
if [[ -z "$confirmed_bundle_id" ]]; then
    echo "Refusing to upload without --confirm <bundle id>." >&2
    exit 2
fi

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
identity_value() {
    sed -nE "s/^$1 = (.*)$/\1/p" "$root/Config/Identity.xcconfig"
}
bundle_id="$(identity_value VB_APP_BUNDLE_ID)"
app_group="$(identity_value VB_APP_GROUP)"
if [[ "$(identity_value IDENTITY_IS_PLACEHOLDER)" != NO ]]; then
    echo "Refusing to upload: $bundle_id is still a placeholder identity. Set IDENTITY_IS_PLACEHOLDER = NO in Config/Identity.xcconfig once the owner confirmed it." >&2
    exit 2
fi
if [[ "$confirmed_bundle_id" != "$bundle_id" ]]; then
    echo "Refusing to upload: --confirm $confirmed_bundle_id does not match $bundle_id." >&2
    exit 2
fi
if [[ "$TEAM_ID" != "$(identity_value VB_TEAM_ID)" ]]; then
    echo "Refusing to upload: TEAM_ID does not match VB_TEAM_ID in Config/Identity.xcconfig." >&2
    exit 2
fi

out="$root/dist/appstore"
archive="$out/VoiceBar.xcarchive"
options="$out/ExportOptions.plist"
auth=(
    -allowProvisioningUpdates
    -authenticationKeyPath "$key_path"
    -authenticationKeyID "$ASC_KEY_ID"
    -authenticationKeyIssuerID "$ASC_ISSUER_ID"
)

rm -rf "$out"
mkdir -p "$out"
cp "$root/Config/ExportOptions.plist" "$options"
plutil -replace teamID -string "$TEAM_ID" "$options"
plutil -replace destination -string export "$options"

build_keychain="${BUILD_KEYCHAIN:-$HOME/.appstoreconnect/keychains/build.keychain-db}"
build_keychain_pass="${BUILD_KEYCHAIN_PASS_FILE:-$HOME/.appstoreconnect/build-keychain.pass}"
if [[ -f "$build_keychain" && -f "$build_keychain_pass" ]]; then
    # Other upload scripts on this machine may leave the shared build keychain locked, and a locked keychain makes codesign hang instead of failing.
    security unlock-keychain -p "$(cat "$build_keychain_pass")" "$build_keychain"
fi

make -C "$root" xcodeproj
xcodebuild -project "$root/VoiceBar.xcodeproj" -scheme VoiceBar -configuration Release \
    -destination 'generic/platform=iOS' -archivePath "$archive" \
    -derivedDataPath "$root/build/appstore-DerivedData" "${auth[@]}" archive
xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist "$options" \
    -exportPath "$out/export" "${auth[@]}"

ipa="$(find "$out/export" -maxdepth 1 -type f -name '*.ipa' -print -quit)"
if [[ -z "$ipa" ]]; then
    echo "Refusing to upload: export produced no IPA." >&2
    exit 1
fi
unpacked="$out/unpacked"
ditto -x -k "$ipa" "$unpacked"
app="$unpacked/Payload/VoiceBar.app"

require_signed_with_group() {
    local bundle="$1"
    local entitlements="$out/$(basename "$bundle").entitlements.plist"
    if [[ ! -d "$bundle" ]]; then
        echo "Refusing to upload: $(basename "$bundle") is missing from the IPA." >&2
        exit 1
    fi
    if ! codesign --verify --strict "$bundle" || ! codesign -d --entitlements :- "$bundle" > "$entitlements" 2>/dev/null; then
        echo "Refusing to upload: $(basename "$bundle") has no valid signature." >&2
        exit 1
    fi
    if [[ "$(/usr/libexec/PlistBuddy -c 'Print :com.apple.security.application-groups:0' "$entitlements" 2>/dev/null)" != "$app_group" ]]; then
        echo "Refusing to upload: $(basename "$bundle") is not signed into $app_group." >&2
        exit 1
    fi
}
require_signed_with_group "$app"
require_signed_with_group "$app/PlugIns/VoiceBarKeyboard.appex"
require_signed_with_group "$app/PlugIns/VoiceBarWidgets.appex"
echo "Verified $ipa"

if ((upload)); then
    xcrun altool --upload-package "$ipa" \
        --api-key "$ASC_KEY_ID" --api-issuer "$ASC_ISSUER_ID" --p8-file-path "$key_path"
    echo "Uploaded VoiceBar to App Store Connect"
fi
