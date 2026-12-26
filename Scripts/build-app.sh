#!/bin/bash
# Builds build/SageBar.app from SageBar.xcodeproj. Optional environment:
#   SAGEBAR_SIGN_IDENTITY  codesigning identity; ad-hoc ("-") when unset
#   SAGEBAR_UNIVERSAL=1    build for Apple silicon and Intel instead of this Mac only
#   SAGEBAR_BUILD_NUMBER   CFBundleVersion; the git commit count when unset
set -euo pipefail

project_dir="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_dir"
identity="${SAGEBAR_SIGN_IDENTITY:--}"
architectures="$(uname -m)"
if [[ "${SAGEBAR_UNIVERSAL:-}" == 1 ]]; then
    architectures="arm64 x86_64"
fi

# Xcode's own signing would follow Config/Local.xcconfig, add get-task-allow, which notarization rejects, and skip
# Sparkle's helpers, so this build leaves the app unsigned and the codesign calls below sign all of it.
# release.sh and README.md run Sparkle's tools from this derived data folder.
derived_data="build/DerivedData"
printf 'Building SageBar for %s...\n' "$architectures"
xcodebuild build -quiet \
    -project SageBar.xcodeproj -scheme SageBar -configuration Release \
    -destination generic/platform=macOS -derivedDataPath "$derived_data" \
    ARCHS="$architectures" ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO \
    SAGEBAR_BUILD_NUMBER="${SAGEBAR_BUILD_NUMBER:-}"

app="$project_dir/build/SageBar.app"
rm -rf "$app"
# ditto keeps Sparkle.framework's symlinks and modes.
ditto "$derived_data/Build/Products/Release/SageBar.app" "$app"
sparkle="$app/Contents/Frameworks/Sparkle.framework"

# Hardened runtime always; notarization also needs a secure timestamp, which only Developer ID builds request.
sign_flags=(--force --options runtime --sign "$identity")
if [[ "$identity" == "Developer ID Application"* ]]; then
    sign_flags+=(--timestamp)
fi
# Sign Sparkle's helpers one by one, inside out, keeping the entitlements each ships with; --deep signing would lose them.
for helper in XPCServices/Installer.xpc XPCServices/Downloader.xpc Autoupdate Updater.app; do
    codesign "${sign_flags[@]}" --preserve-metadata=entitlements "$sparkle/Versions/B/$helper"
done
codesign "${sign_flags[@]}" "$sparkle"
# Library validation only loads frameworks signed by the app's team, and ad-hoc signatures have none, so ad-hoc builds
# turn it off to load Sparkle. Builds signed with a certificate keep it, along with the hardened runtime.
app_sign_flags=("${sign_flags[@]}")
if [[ "$identity" == "-" ]]; then
    app_sign_flags+=(--entitlements Config/AdHoc.entitlements)
fi
codesign "${app_sign_flags[@]}" "$app"
codesign --verify --deep --strict "$app"

version="$(plutil -extract CFBundleShortVersionString raw -o - "$app/Contents/Info.plist")"
build_number="$(plutil -extract CFBundleVersion raw -o - "$app/Contents/Info.plist")"
printf 'Built %s %s (%s)\n' "$app" "$version" "$build_number"
