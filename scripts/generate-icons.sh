#!/bin/bash

set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source_svg="$repo_root/youtube-zen.svg"
app_icon_dir="$repo_root/youtube-zen/Assets.xcassets/AppIcon.appiconset"
extension_icon_dir="$repo_root/youtube-zen Extension/Resources/images"
onboarding_icon="$repo_root/youtube-zen/Resources/Icon.png"
tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/youtube-zen-icons.XXXXXX")"
module_cache_dir="${TMPDIR:-/tmp}/youtube-zen-swift-module-cache"
renderable_svg="$tmp_dir/youtube-zen-renderable.svg"
master_png="$tmp_dir/youtube-zen-master-1024.png"

trap 'rm -rf "$tmp_dir"' EXIT

mkdir -p "$module_cache_dir"

# NSImage drops shapes that reference the SVG drop-shadow filter, so strip only
# that unsupported filter from a temporary render copy and keep the source SVG untouched.
perl -0pe 's/ filter="url\(#softShadow\)"//g' "$source_svg" > "$renderable_svg"

swift -module-cache-path "$module_cache_dir" - "$renderable_svg" "$master_png" <<'SWIFT'
import AppKit
import Foundation

let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    fputs("Usage: render-svg <source-svg> <output-png>\n", stderr)
    exit(1)
}

let sourceURL = URL(fileURLWithPath: arguments[1])
let outputURL = URL(fileURLWithPath: arguments[2])
let targetSize = NSSize(width: 1024, height: 1024)

guard let image = NSImage(contentsOf: sourceURL) else {
    fputs("Failed to load SVG: \(sourceURL.path)\n", stderr)
    exit(1)
}

guard let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(targetSize.width),
    pixelsHigh: Int(targetSize.height),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else {
    fputs("Failed to allocate bitmap\n", stderr)
    exit(1)
}

guard let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
    fputs("Failed to create graphics context\n", stderr)
    exit(1)
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = context
context.cgContext.interpolationQuality = .high
context.cgContext.setShouldAntialias(true)
NSColor.clear.setFill()
NSRect(origin: .zero, size: targetSize).fill()
image.draw(
    in: NSRect(origin: .zero, size: targetSize),
    from: NSRect(origin: .zero, size: image.size),
    operation: .copy,
    fraction: 1.0
)
context.flushGraphics()
NSGraphicsContext.restoreGraphicsState()

guard let pngData = bitmap.representation(using: .png, properties: [:]) else {
    fputs("Failed to encode PNG data\n", stderr)
    exit(1)
}

do {
    try pngData.write(to: outputURL)
} catch {
    fputs("Failed to write PNG: \(error)\n", stderr)
    exit(1)
}
SWIFT

resize_from_master() {
    local size="$1"
    local destination="$2"

    sips -z "$size" "$size" "$master_png" --out "$destination" >/dev/null
}

copy_master() {
    local destination="$1"

    cp "$master_png" "$destination"
}

resize_from_master 16 "$app_icon_dir/app-icon-16.png"
resize_from_master 32 "$app_icon_dir/app-icon-16@2x.png"
resize_from_master 32 "$app_icon_dir/app-icon-32.png"
resize_from_master 64 "$app_icon_dir/app-icon-32@2x.png"
resize_from_master 128 "$app_icon_dir/app-icon-128.png"
resize_from_master 256 "$app_icon_dir/app-icon-128@2x.png"
resize_from_master 256 "$app_icon_dir/app-icon-256.png"
resize_from_master 512 "$app_icon_dir/app-icon-256@2x.png"
resize_from_master 512 "$app_icon_dir/app-icon-512.png"
copy_master "$app_icon_dir/app-icon-512@2x.png"

resize_from_master 48 "$extension_icon_dir/icon-48.png"
resize_from_master 64 "$extension_icon_dir/icon-64.png"
resize_from_master 96 "$extension_icon_dir/icon-96.png"
resize_from_master 128 "$extension_icon_dir/icon-128.png"
resize_from_master 256 "$extension_icon_dir/icon-256.png"
resize_from_master 512 "$extension_icon_dir/icon-512.png"

resize_from_master 384 "$onboarding_icon"
