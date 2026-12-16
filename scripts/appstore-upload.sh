#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<USAGE
Usage: ASC_KEY_ID=... ASC_ISSUER_ID=... ASC_KEY_PATH=... TEAM_ID=... scripts/appstore-upload.sh --confirm <bundle id> [--no-upload]

Archives VoiceBar for iOS, signs it with the agent identity and App Store
profiles from ~/.appstoreconnect/agent-signing.json, verifies the exported IPA
and uploads it to App Store Connect for TestFlight. <bundle id> must repeat VB_APP_BUNDLE_ID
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

signing_state="${AGENT_SIGNING_STATE:-$HOME/.appstoreconnect/agent-signing.json}"
if [[ ! -f "$signing_state" ]]; then
    echo "Refusing to upload: no agent signing state at $signing_state (see docs/release.md)." >&2
    exit 2
fi
state_value() {
    plutil -extract "$1" raw -o - "$signing_state" 2>/dev/null || true
}
signing_identity="$(state_value sha1)"
signing_keychain="$(state_value keychain)"
signing_password_file="$(state_value passwordFile)"
profile_for() {
    local uuid
    uuid="$(state_value "profiles.${1//./\\.}.uuid")"
    if [[ -z "$uuid" ]]; then
        echo "Refusing to upload: no agent provisioning profile for $1 (run agent-signing.ts for it, see docs/release.md)." >&2
        exit 2
    fi
    printf '%s' "$uuid"
}
keyboard_bundle_id="$(identity_value VB_KEYBOARD_BUNDLE_ID)"
widgets_bundle_id="$(identity_value VB_WIDGETS_BUNDLE_ID)"
app_profile="$(profile_for "$bundle_id")"
keyboard_profile="$(profile_for "$keyboard_bundle_id")"
widgets_profile="$(profile_for "$widgets_bundle_id")"
if [[ -z "$signing_identity" || ! -f "$signing_keychain" || ! -f "$signing_password_file" ]]; then
    echo "Refusing to upload: the agent signing identity in $signing_state is incomplete." >&2
    exit 2
fi

out="$root/dist/appstore"
archive="$out/VoiceBar.xcarchive"
options="$out/ExportOptions.plist"

rm -rf "$out"
mkdir -p "$out"
cp "$root/Config/ExportOptions.plist" "$options"
plutil -replace teamID -string "$TEAM_ID" "$options"
plutil -replace destination -string export "$options"
plutil -replace signingStyle -string manual "$options"
plutil -replace signingCertificate -string "$signing_identity" "$options"
plutil -replace provisioningProfiles -json "{\"$bundle_id\":\"$app_profile\",\"$keyboard_bundle_id\":\"$keyboard_profile\",\"$widgets_bundle_id\":\"$widgets_profile\"}" "$options"

security unlock-keychain -p "$(cat "$signing_password_file")" "$signing_keychain"
search_list=()
while IFS= read -r line; do
    line="${line#"${line%%[![:space:]]*}"}"
    search_list+=("${line//\"/}")
done < <(security list-keychains -d user)
remove_signing_keychain() {
    local current=()
    while IFS= read -r line; do
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line//\"/}"
        [[ "$line" == "$signing_keychain" ]] || current+=("$line")
    done < <(security list-keychains -d user)
    security list-keychains -d user -s "${current[@]}"
}
if [[ " ${search_list[*]} " != *" $signing_keychain "* ]]; then
    # The agent identity must stay out of the search list outside this run, so projects that sign by certificate name never see a second Apple Distribution identity.
    security list-keychains -d user -s "${search_list[@]}" "$signing_keychain"
    trap remove_signing_keychain EXIT
fi

make -C "$root" xcodeproj
xcodebuild -project "$root/VoiceBar.xcodeproj" -scheme VoiceBar -configuration Release \
    -destination 'generic/platform=iOS' -archivePath "$archive" \
    -derivedDataPath "$root/build/appstore-DerivedData" \
    CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="$signing_identity" DEVELOPMENT_TEAM="$TEAM_ID" \
    OTHER_CODE_SIGN_FLAGS="--keychain $signing_keychain" \
    VB_APP_PROFILE="$app_profile" VB_KEYBOARD_PROFILE="$keyboard_profile" VB_WIDGETS_PROFILE="$widgets_profile" \
    archive
xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist "$options" -exportPath "$out/export"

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
