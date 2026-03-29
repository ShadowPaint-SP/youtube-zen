#!/bin/bash

set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
dist_dir="${DIST_DIR:-$repo_root/dist}"
archive_path="$dist_dir/archive/youtube-zen.xcarchive"
app_path="$dist_dir/export/youtube-zen.app"

"$repo_root/scripts/build-release-app.sh"
"$repo_root/scripts/build-dmg.sh"

version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app_path/Contents/Info.plist")"
dmg_path="$dist_dir/dmg/youtube-zen-$version.dmg"

printf 'Archive: %s\n' "$archive_path"
printf 'App: %s\n' "$app_path"
printf 'DMG: %s\n' "$dmg_path"
