#!/bin/bash
# Xcode build phase: builds the app icon from one 1024 × 1024 PNG; replace Assets/AppIcon.png to change it.
# Xcode sets SCRIPT_INPUT_FILE_0 (the PNG), SCRIPT_OUTPUT_FILE_0 (the .icns), and DERIVED_FILE_DIR.
set -euo pipefail

icon="$SCRIPT_INPUT_FILE_0"
icon_size="$(sips -g pixelWidth -g pixelHeight "$icon" | awk '/pixel/ {printf "%s ", $2}')"
if [[ "$icon_size" != "1024 1024 " ]]; then
    printf 'error: %s must be 1024 × 1024 pixels, not %s\n' "$icon" "$icon_size" >&2
    exit 1
fi
iconset="$DERIVED_FILE_DIR/SageBar.iconset"
rm -rf "$iconset"
mkdir -p "$iconset"
for dimension in 16 32 128 256 512; do
    sips -z "$dimension" "$dimension" "$icon" --out "$iconset/icon_${dimension}x${dimension}.png" >/dev/null
    doubled=$((dimension * 2))
    sips -z "$doubled" "$doubled" "$icon" --out "$iconset/icon_${dimension}x${dimension}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$SCRIPT_OUTPUT_FILE_0"
