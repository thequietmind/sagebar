#!/bin/bash
# Xcode build phase: writes the version, build number, and update key into the built Info.plist before Xcode signs the
# app. VERSION, SPARKLE_PUBLIC_KEY, and the git commit count are their only sources.
# Xcode sets SRCROOT, TARGET_BUILD_DIR, and INFOPLIST_PATH. Optional: SAGEBAR_BUILD_NUMBER, to override the commit count.
set -euo pipefail

cd "$SRCROOT"
info_plist="$TARGET_BUILD_DIR/$INFOPLIST_PATH"

version="$(<VERSION)"
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    printf 'error: VERSION must look like 1.2.3, not %s\n' "$version" >&2
    exit 1
fi
# Sparkle's EdDSA public key, from `generate_keys`; while it's empty the app never starts its updater.
public_key="$(tr -d '[:space:]' < SPARKLE_PUBLIC_KEY)"
if [[ ! "$public_key" =~ ^[A-Za-z0-9+/=]*$ ]]; then
    printf 'error: SPARKLE_PUBLIC_KEY must hold a base64 EdDSA public key, not %s\n' "$public_key" >&2
    exit 1
fi
build_number="${SAGEBAR_BUILD_NUMBER:-$(git rev-list --count HEAD 2>/dev/null || echo 1)}"

plutil -replace CFBundleShortVersionString -string "$version" "$info_plist"
plutil -replace CFBundleVersion -string "$build_number" "$info_plist"
# Replacing first means there's always an entry to remove, including one left by an earlier build.
plutil -replace SUPublicEDKey -string "$public_key" "$info_plist"
if [[ -z "$public_key" ]]; then
    plutil -remove SUPublicEDKey "$info_plist"
fi
