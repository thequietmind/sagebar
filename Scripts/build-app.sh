#!/bin/bash
# Builds build/SageBar.app. Optional environment:
#   SAGEBAR_SIGN_IDENTITY  codesigning identity; ad-hoc ("-") when unset
#   SAGEBAR_UNIVERSAL=1    build for Apple silicon and Intel instead of this Mac only
#   SAGEBAR_BUILD_NUMBER   CFBundleVersion; the git commit count when unset
set -euo pipefail

project_dir="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_dir"
export CLANG_MODULE_CACHE_PATH="$project_dir/.build/ModuleCache"
export SWIFTPM_MODULECACHE_OVERRIDE="$CLANG_MODULE_CACHE_PATH"

version="$(<VERSION)"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    printf 'VERSION must look like 1.2.3, not %s\n' "$version" >&2
    exit 1
fi
build_number="${SAGEBAR_BUILD_NUMBER:-$(git rev-list --count HEAD 2>/dev/null || echo 1)}"
# Sparkle's EdDSA public key, from `generate_keys`; while it's empty the app never starts its updater.
public_key="$(tr -d '[:space:]' < SPARKLE_PUBLIC_KEY)"
if [[ ! "$public_key" =~ ^[A-Za-z0-9+/=]*$ ]]; then
    printf 'SPARKLE_PUBLIC_KEY must hold a base64 EdDSA public key, not %s\n' "$public_key" >&2
    exit 1
fi
public_key_entry=""
if [[ -n "$public_key" ]]; then
    public_key_entry="<key>SUPublicEDKey</key><string>${public_key}</string>"
fi
identity="${SAGEBAR_SIGN_IDENTITY:--}"

swift_flags=(-c release --disable-sandbox --cache-path .build/cache)
if [[ "${SAGEBAR_UNIVERSAL:-}" == 1 ]]; then
    swift_flags+=(--arch arm64 --arch x86_64)
fi
swift build "${swift_flags[@]}"
binary_dir="$(swift build "${swift_flags[@]}" --show-bin-path)"

app="$project_dir/build/SageBar.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Frameworks"
cp "$binary_dir/SageBar" "$app/Contents/MacOS/SageBar"
# SwiftPM finds Sparkle beside the executable; the bundle keeps it in Frameworks. ditto keeps its symlinks and modes.
install_name_tool -add_rpath "@executable_path/../Frameworks" "$app/Contents/MacOS/SageBar"
sparkle="$app/Contents/Frameworks/Sparkle.framework"
ditto "$binary_dir/Sparkle.framework" "$sparkle"
ditto "$binary_dir/SageBar_SageBar.bundle" "$app/Contents/Resources/SageBar_SageBar.bundle"

# The app icon comes from one 1024 × 1024 PNG; replace Assets/AppIcon.png to change it.
icon="Assets/AppIcon.png"
icon_size="$(sips -g pixelWidth -g pixelHeight "$icon" | awk '/pixel/ {printf "%s ", $2}')"
if [[ "$icon_size" != "1024 1024 " ]]; then
    printf '%s must be 1024 × 1024 pixels, not %s\n' "$icon" "$icon_size" >&2
    exit 1
fi
iconset="build/SageBar.iconset"
rm -rf "$iconset"
mkdir -p "$iconset"
for dimension in 16 32 128 256 512; do
    sips -z "$dimension" "$dimension" "$icon" --out "$iconset/icon_${dimension}x${dimension}.png" >/dev/null
    doubled=$((dimension * 2))
    sips -z "$doubled" "$doubled" "$icon" --out "$iconset/icon_${dimension}x${dimension}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$app/Contents/Resources/SageBar.icns"

# The bundle identifier also names SageBar's Keychain items; keep it in sync with AppInfo.identifier.
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.quietmindcreative.SageBar</string>
<key>CFBundleName</key><string>SageBar</string>
<key>CFBundleDisplayName</key><string>SageBar</string>
<key>CFBundleExecutable</key><string>SageBar</string>
<key>CFBundleIconFile</key><string>SageBar</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>${version}</string>
<key>CFBundleVersion</key><string>${build_number}</string>
<key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
<key>SUFeedURL</key><string>https://sagebar.io/appcast.xml</string>
<key>SUEnableAutomaticChecks</key><true/>
<key>SUScheduledCheckInterval</key><integer>86400</integer>
<key>SUAllowsAutomaticUpdates</key><false/>
<key>SUAutomaticallyUpdate</key><false/>
${public_key_entry}
</dict></plist>
PLIST

# Hardened runtime always; notarization also needs a secure timestamp, which only Developer ID builds request.
sign_flags=(--force --options runtime --sign "$identity")
if [[ "$identity" == "Developer ID Application"* ]]; then
    sign_flags+=(--timestamp)
fi
# Sign Sparkle's helpers one by one, inside out, as Sparkle documents; --deep signing would lose their entitlements.
codesign "${sign_flags[@]}" "$sparkle/Versions/B/XPCServices/Installer.xpc"
codesign "${sign_flags[@]}" --preserve-metadata=entitlements "$sparkle/Versions/B/XPCServices/Downloader.xpc"
codesign "${sign_flags[@]}" "$sparkle/Versions/B/Autoupdate"
codesign "${sign_flags[@]}" "$sparkle/Versions/B/Updater.app"
codesign "${sign_flags[@]}" "$sparkle"
# Library validation only loads frameworks signed by the app's team, and ad-hoc signatures have none, so ad-hoc builds
# turn it off to load Sparkle. Builds signed with a certificate keep it, along with the hardened runtime.
app_sign_flags=("${sign_flags[@]}")
if [[ "$identity" == "-" ]]; then
    entitlements="build/ad-hoc.entitlements"
    cat > "$entitlements" <<ENTITLEMENTS
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>com.apple.security.cs.disable-library-validation</key><true/>
</dict></plist>
ENTITLEMENTS
    app_sign_flags+=(--entitlements "$entitlements")
fi
codesign "${app_sign_flags[@]}" "$app"
codesign --verify --deep --strict "$app"
printf 'Built %s %s (%s)\n' "$app" "$version" "$build_number"
