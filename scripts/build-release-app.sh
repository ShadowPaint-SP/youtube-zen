#!/bin/bash

set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
dist_dir="${DIST_DIR:-$repo_root/dist}"
project_path="$repo_root/youtube-zen.xcodeproj"
scheme="youtube-zen"
archive_path="$dist_dir/archive/youtube-zen.xcarchive"
export_dir="$dist_dir/export"
app_path="$export_dir/youtube-zen.app"
export_options_template="$repo_root/scripts/export-options-developer-id.plist"
derived_data_path="$(mktemp -d "${TMPDIR:-/tmp}/youtube-zen-release-build.XXXXXX")"
export_options_path="$derived_data_path/export-options.plist"
team_id="${TEAM_ID:-}"
developer_id="${DEVELOPER_ID_APPLICATION:-}"

trap 'rm -rf "$derived_data_path"' EXIT

require_tool() {
    local tool="$1"

    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "Missing required tool: $tool" >&2
        exit 1
    fi
}

require_tool xcodebuild
require_tool security
require_tool lipo
require_tool ditto

if [[ -n "$developer_id" ]]; then
    if [[ -z "$team_id" ]]; then
        echo "TEAM_ID is required when DEVELOPER_ID_APPLICATION is set." >&2
        exit 1
    fi

    if ! security find-identity -v -p codesigning | grep -F "$developer_id" >/dev/null 2>&1; then
        echo "Developer ID identity not found: $developer_id" >&2
        exit 1
    fi
fi

mkdir -p "$dist_dir/archive" "$dist_dir/export"
rm -rf "$archive_path" "$app_path"

archive_args=(
    xcodebuild archive
    -scheme "$scheme"
    -project "$project_path"
    -configuration Release
    -archivePath "$archive_path"
    -derivedDataPath "$derived_data_path"
)

if [[ -n "$developer_id" ]]; then
    archive_args+=(DEVELOPMENT_TEAM="$team_id")
else
    archive_args+=(
        CODE_SIGNING_ALLOWED=NO
        CODE_SIGNING_REQUIRED=NO
        CODE_SIGN_IDENTITY=
    )
fi

"${archive_args[@]}"

if [[ -n "$developer_id" ]]; then
    sed "s/__TEAM_ID__/$team_id/g" "$export_options_template" > "$export_options_path"

    xcodebuild -exportArchive \
        -archivePath "$archive_path" \
        -exportPath "$export_dir" \
        -exportOptionsPlist "$export_options_path"
else
    ditto "$archive_path/Products/Applications/youtube-zen.app" "$app_path"
fi

if [[ ! -d "$app_path" ]]; then
    echo "Expected exported app at $app_path" >&2
    exit 1
fi

if [[ ! -d "$app_path/Contents/PlugIns/youtube-zen Extension.appex" ]]; then
    echo "Expected embedded extension at $app_path/Contents/PlugIns/youtube-zen Extension.appex" >&2
    exit 1
fi

app_executable="$app_path/Contents/MacOS/youtube-zen"
lipo_output="$(lipo -info "$app_executable")"

if [[ "$lipo_output" != *"arm64"* || "$lipo_output" != *"x86_64"* ]]; then
    echo "Expected universal app binary, got: $lipo_output" >&2
    exit 1
fi

if [[ -n "$developer_id" ]]; then
    codesign --verify --deep --strict --verbose=2 "$app_path"
    spctl --assess --type execute --verbose "$app_path"
fi
