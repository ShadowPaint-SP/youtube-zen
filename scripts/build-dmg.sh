#!/bin/bash

set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
dist_dir="${DIST_DIR:-$repo_root/dist}"
volume_name="${DMG_VOLUME_NAME:-youtube-zen}"
developer_id="${DEVELOPER_ID_APPLICATION:-}"
app_path="$dist_dir/export/youtube-zen.app"
dmg_dir="$dist_dir/dmg"
staging_dir="$(mktemp -d "${TMPDIR:-/tmp}/youtube-zen-dmg-staging.XXXXXX")"
mount_dir="$(mktemp -d "${TMPDIR:-/tmp}/youtube-zen-dmg-mount.XXXXXX")"
mount_dir="$(cd "$mount_dir" && pwd -P)"

cleanup() {
    if mount | grep " on $mount_dir " >/dev/null 2>&1; then
        hdiutil detach "$mount_dir" -force -quiet || true
    fi
    rm -rf "$staging_dir" "$mount_dir"
}

trap cleanup EXIT

require_tool() {
    local tool="$1"

    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "Missing required tool: $tool" >&2
        exit 1
    fi
}

require_tool hdiutil
require_tool codesign
require_tool security
require_tool /usr/libexec/PlistBuddy

if [[ ! -d "$app_path" ]]; then
    echo "Expected exported app at $app_path" >&2
    exit 1
fi

plist_path="$app_path/Contents/Info.plist"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$plist_path")"
dmg_path="$dmg_dir/youtube-zen-$version.dmg"

if [[ -n "$developer_id" ]]; then
    if ! security find-identity -v -p codesigning | grep -F "$developer_id" >/dev/null 2>&1; then
        echo "Developer ID identity not found: $developer_id" >&2
        exit 1
    fi
fi

mkdir -p "$dmg_dir"
rm -f "$dmg_path"

ditto "$app_path" "$staging_dir/youtube-zen.app"
ln -s /Applications "$staging_dir/Applications"

hdiutil create \
    -volname "$volume_name" \
    -srcfolder "$staging_dir" \
    -ov \
    -format UDZO \
    "$dmg_path"

if [[ -n "$developer_id" ]]; then
    codesign --force --sign "$developer_id" "$dmg_path"
    codesign --verify --verbose=2 "$dmg_path"
fi

hdiutil attach "$dmg_path" -readonly -nobrowse -mountpoint "$mount_dir" -quiet

if [[ ! -d "$mount_dir/youtube-zen.app" ]]; then
    echo "DMG is missing youtube-zen.app" >&2
    exit 1
fi

if [[ ! -L "$mount_dir/Applications" ]]; then
    echo "DMG is missing the Applications symlink" >&2
    exit 1
fi

appex_path="$mount_dir/youtube-zen.app/Contents/PlugIns/youtube-zen Extension.appex"
if [[ ! -d "$appex_path" ]]; then
    echo "Mounted app is missing the embedded extension: $appex_path" >&2
    exit 1
fi
