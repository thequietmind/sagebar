#!/bin/bash
# Builds a universal SageBar.app signed with Developer ID, notarizes and staples it, writes
# build/SageBar-<VERSION>.zip and its copy build/SageBar-macOS.zip for a GitHub release, signs the
# zip with Sparkle's EdDSA key, and writes build/appcast.xml for sagebar.io. It publishes nothing.
# One-time setup, which stores an app-specific password in your Keychain:
#   xcrun notarytool store-credentials sagebar --apple-id <Apple ID> --team-id <team ID>
# plus Sparkle's signing key, whose public half goes in SPARKLE_PUBLIC_KEY (see README.md).
# Optional environment:
#   SAGEBAR_SIGN_IDENTITY   Developer ID Application identity; the only one in your Keychain when unset
#   SAGEBAR_NOTARY_PROFILE  notarytool Keychain profile; "sagebar" when unset
set -euo pipefail

project_dir="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_dir"
identity="${SAGEBAR_SIGN_IDENTITY:-Developer ID Application}"
profile="${SAGEBAR_NOTARY_PROFILE:-sagebar}"
version="$(<VERSION)"
app="build/SageBar.app"
archive="build/SageBar-$version.zip"
website_archive="build/SageBar-macOS.zip"
appcast="build/appcast.xml"
# Where build-app.sh has Xcode download Sparkle.
sparkle_tools="build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin"

if [[ -z "$(tr -d '[:space:]' < SPARKLE_PUBLIC_KEY)" ]]; then
    printf "SPARKLE_PUBLIC_KEY is empty, so the released app couldn't verify updates and would keep its updater off.\n" >&2
    printf 'Generate the signing key once and commit its public half; see Releasing in README.md.\n' >&2
    exit 1
fi
# CFBundleVersion, which Sparkle compares, is the commit count; a shallow clone would count too few.
if [[ "$(git rev-parse --is-shallow-repository)" == true ]]; then
    printf 'This clone is shallow, so the build number would be wrong. Run git fetch --unshallow first.\n' >&2
    exit 1
fi

SAGEBAR_SIGN_IDENTITY="$identity" SAGEBAR_UNIVERSAL=1 bash Scripts/build-app.sh
# Catch a Keychain key that doesn't match the committed public key before notarizing; updates signed with it would fail.
keychain_public_key="$("$sparkle_tools/generate_keys" -p)"
if [[ "$keychain_public_key" != "$(tr -d '[:space:]' < SPARKLE_PUBLIC_KEY)" ]]; then
    printf "The Sparkle key in your Keychain doesn't match SPARKLE_PUBLIC_KEY.\n" >&2
    exit 1
fi

# Leave out extended attributes such as com.apple.provenance: ditto would store them as ._ files,
# which unzip and other non-Apple tools extract into the bundle, breaking its signature.
zip_flags=(-c -k --norsrc --noextattr --keepParent)
rm -f "$archive"
ditto "${zip_flags[@]}" "$app" "$archive"
printf 'Submitting %s for notarization...\n' "$archive"
result="$(xcrun notarytool submit "$archive" --keychain-profile "$profile" --wait --output-format json)"
status="$(plutil -extract status raw -o - - <<< "$result")"
if [[ "$status" != Accepted ]]; then
    submission="$(plutil -extract id raw -o - - <<< "$result")"
    xcrun notarytool log "$submission" --keychain-profile "$profile" >&2
    printf 'Notarization finished with status %s.\n' "$status" >&2
    exit 1
fi

# Staple the ticket so Gatekeeper can verify the app offline, then zip the stapled copy.
xcrun stapler staple "$app"
spctl --assess --type execute --verbose=2 "$app"
rm "$archive"
ditto "${zip_flags[@]}" "$app" "$archive"
shasum -a 256 "$archive"
# sagebar.io's download button links to this fixed name on the latest release, so every release needs it.
cp "$archive" "$website_archive"

# Sign the final zip, which holds the stapled app, with the private key in your Keychain.
signature="$("$sparkle_tools/sign_update" -p "$archive")"
length="$(stat -f %z "$archive")"
build_number="$(plutil -extract CFBundleVersion raw -o - "$app/Contents/Info.plist")"
short_version="$(plutil -extract CFBundleShortVersionString raw -o - "$app/Contents/Info.plist")"
published="$(LC_ALL=C date -u '+%a, %d %b %Y %H:%M:%S +0000')"
download_url="https://github.com/thequietmind/sagebar/releases/download/v$short_version/SageBar-$short_version.zip"
cat > "$appcast" <<APPCAST
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>SageBar</title>
    <link>https://sagebar.io/appcast.xml</link>
    <language>en</language>
    <item>
      <title>SageBar $short_version</title>
      <pubDate>$published</pubDate>
      <sparkle:version>$build_number</sparkle:version>
      <sparkle:shortVersionString>$short_version</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
      <enclosure url="$download_url" length="$length" type="application/octet-stream" sparkle:edSignature="$signature"/>
    </item>
  </channel>
</rss>
APPCAST
xmllint --noout "$appcast"
printf 'Ready to upload: %s and %s\n' "$archive" "$website_archive"
printf 'After publishing the GitHub release, copy %s to public/appcast.xml in the website repository and deploy it.\n' "$appcast"
