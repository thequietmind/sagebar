<div align="center">

<img src=".github/assets/logo.svg" alt="SageBar" width="80">

# SageBar

**Claude, Codex, Grok, and Antigravity usage in your Mac’s menu bar.**

Free, open source, and native. No account or analytics.

[Download for macOS](https://github.com/thequietmind/sagebar/releases/latest/download/SageBar-macOS.zip) •
[sagebar.io](https://sagebar.io) •
[Report an Issue](https://github.com/thequietmind/sagebar/issues)

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset=".github/assets/screenshot-dark.png">
    <source media="(prefers-color-scheme: light)" srcset=".github/assets/screenshot-light.png">
    <img src=".github/assets/screenshot-light.png" alt="SageBar’s dropdown showing Claude, Codex, Grok, and Antigravity usage" width="380">
  </picture>
</p>

</div>

---

SageBar keeps your AI plan limits in view. The menu bar shows the logo of each provider you choose beside how
much of its current window you’ve used, and the compact dropdown shows every limit with its reset time when
the provider reports one.

## Features

- Claude session and weekly limits (or monthly spend for usage-billed accounts), Codex limits, Grok’s weekly pool, and Antigravity’s Gemini and Claude/GPT limits side by side
- Percentages or compact fill bars in the menu bar, optionally colored by usage
- Your choice of which providers take menu bar space, with the rest still in the dropdown
- Optional reset countdowns, such as `3d4h`
- Used or remaining capacity, whichever you prefer to watch
- A dropdown that pops out into a standalone window
- Sessions kept in the macOS Keychain and sent only to the provider they belong to
- Automatic update checks with [Sparkle](https://sparkle-project.org), which you can turn off
- A native Swift app with no analytics or SageBar account

## Install

Download
[SageBar-macOS.zip](https://github.com/thequietmind/sagebar/releases/latest/download/SageBar-macOS.zip),
the latest release, unzip it, move SageBar to Applications, and open it. Releases are signed with Developer
ID and notarized by Apple, and earlier versions are on the
[Releases](https://github.com/thequietmind/sagebar/releases) page. To start SageBar when you log in, turn on
**Launch at login** in Settings.

Requires macOS 14 or later on Apple silicon or Intel.

## Updates

SageBar checks for a new version once a day. When a check finds one, the dropdown shows an **Update
available** row instead of interrupting you; click it to open Sparkle’s update dialog, where you can
install the update, skip that version, or be reminded later. The row stays until you do one of those.
Nothing downloads or installs until you choose to.

To stop scheduled checks, turn off **Check for updates automatically** in Settings → Updates.
**Check for Updates…** still checks whenever you click it.

Versions released before the updater was added can’t update themselves. Install a newer release manually
once, and it offers later updates.

`--demo` and builds without a public key in `SPARKLE_PUBLIC_KEY` never check for updates, and their Updates
controls are disabled. Once that file holds a key, builds from Xcode and from `Scripts/build-app.sh` check for
updates as releases do.

## Connect providers

Codex uses the installed CLI’s documented `account/rateLimits/read` interface and your existing sign-in. It
does not start a chat or spend model tokens. Supported CLI locations are Homebrew, `/usr/local/bin`,
`~/.local/bin`, and the Codex Desktop bundle. Each read starts a temporary app-server process, then stops it.

For Claude, open Settings and paste a `sessionKey` from claude.ai’s browser storage, or the Cookie request
header from its usage page.

Grok is off by default. Turn it on in Settings, then paste the whole Cookie request header from any grok.com
request, copied from your browser’s developer tools. SageBar reads the shared weekly pool that grok.com’s
Settings → Usage tab shows, from `grok.com/rest/grok/credits`; per-product shares are a breakdown of that
pool, not separate limits.

Antigravity is off by default too. Install its CLI, `agy`, and sign in there, then turn Antigravity on in
Settings. SageBar runs `agy usage --json` with that existing sign-in, so there’s no session to paste. It uses
the first `agy` it finds in `~/.local/bin`, `/opt/homebrew/bin`, and `/usr/local/bin`, in that order. Each
read takes several seconds and stops after 25, with the CLI’s log file turned off so reads don’t pile up logs.

Saving a Claude or Grok session turns that provider on. Disconnect removes the saved session, and an
expired session needs to be replaced in Settings. Claude’s and Grok’s web usage endpoints are undocumented
and may change without notice.

## Reading the display

The menu bar shows each chosen provider’s logo beside its percentage. Percentages mean **used** by default;
Settings can switch to remaining capacity. **Menu bar shows** can swap each percentage for a small fill bar
that follows the same used or remaining choice; the tooltip keeps the exact numbers. Bars are monochrome by
default; **Color bars by usage** fills them green below 70% used, yellow from 70%, and red from 90%, even
when showing remaining capacity.

Choose which of Claude, Codex, Grok, and Antigravity to enable in Settings → Providers. Disabled providers
disappear from the menu bar and dropdown and stop refreshing, but keep their saved connections. At least one
stays enabled.

Settings → **Show in menu bar** picks which enabled providers take menu bar space. The ones you leave out stay
in the dropdown and keep refreshing, and the menu bar tooltip covers only the ones you picked. Every enabled
provider starts out included, and enabling a provider includes it again. At least one stays in the menu bar:
if you disable the only one there, the first remaining enabled provider takes its place.

Turn on **Show reset countdowns** to add a reset icon and compact time such as `3d4h` after each
percentage. With bars, the time sits beneath each bar instead, keeping the menu bar narrow. Countdowns are
off by default, use the same usage window as the percentage, and show `due` when a fresh reading is needed.

Each chosen provider’s primary window appears in the menu bar. The dropdown names its actual duration (Codex’s
primary window is not always five hours) and shows any additional limits. Claude’s Fable weekly limit stays
hidden unless **Show Fable weekly limit** is on in Settings.

Antigravity reports separate 5-hour and weekly limits for Gemini models and for Claude and GPT models. The
dropdown shows all of them, and the menu bar follows whichever is most used, or the first in the dropdown when
they tie. The menu bar tooltip names that limit.

Each limit in the dropdown takes two lines: its name, reset time, and percentage, then a meter. A limit with
no reset time says `Not used yet` at 0% used and `Reset time unavailable` otherwise. Hover over a reset time
for the exact date, or over `Live` or `Last known` for when SageBar last read that provider. When the cards
don’t fit the height of your screen, they scroll while the header and footer stay in place.

The window button beside Settings in the dropdown opens the same dashboard in a standalone window that stays
open while you work; SageBar remembers where you put it. Once popped out, clicking the menu bar item shows
and hides that window instead of the dropdown, bringing it forward if it’s covered or minimized. Closing the
window returns the menu bar item to the dropdown.

A dash means the current reading is unavailable or stale. The last successful readings stay in the
dropdown, marked, after a refresh error. A reset countdown reaching zero does not assume fresh quota; the
next read confirms it. Provider restrictions are shown separately from percentages.

For examples of usage percentages, reset countdowns, and weekly limits, see
[How to check Claude, Codex and Grok usage limits on Mac](https://sagebar.io/how-to-check-ai-usage-limits/).

## Privacy and security

Pasted sessions live only in your Mac’s Keychain. Each is sent only to its own site (`claude.ai` or
`grok.com`) over HTTPS; SageBar refuses redirects to other hosts and doesn’t log or store responses. Codex
and Antigravity are read through their CLIs, which handle their own credentials; SageBar never reads their
tokens, and it doesn’t log or store what they return.

Each update check is one HTTPS request for `https://sagebar.io/appcast.xml`. The host sees your IP address
and a `SageBar/<version> Sparkle/<version>` user agent. No system profile is sent, and SageBar adds no query
parameters. You can turn automatic checks off in Settings. An update you choose to install downloads from
GitHub Releases, and Sparkle verifies its EdDSA signature before installing it.

There’s no SageBar account or analytics. See [SECURITY.md](SECURITY.md) to report a vulnerability.

## Build from source

Building needs the full Xcode app, version 16 or later; the Command Line Tools alone can’t build the project. The
first build downloads [Sparkle](https://sparkle-project.org), SageBar’s only dependency, from GitHub at the version
pinned in `SageBar.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved`.

Clone the repository:

```sh
git clone https://github.com/thequietmind/sagebar.git
```

Move into the checkout, where every command below runs:

```sh
cd sagebar
```

### Build with Xcode

Open the project, choose the shared **SageBar** scheme, and press Run:

```sh
open SageBar.xcodeproj
```

Open the project, not the repository folder. Xcode opens the folder as a Swift package, and only one window can
use a local package at a time. If the build fails with “Missing package product 'SageBarCore'”, close both
windows and open the project again.

Or make the same Debug build from Terminal, which writes
`build/DerivedData/Build/Products/Debug/SageBar.app`:

```sh
xcodebuild -project SageBar.xcodeproj -scheme SageBar -configuration Debug -derivedDataPath build/DerivedData build
```

Either way you get a complete app that you can copy to Applications. It has the same bundle identifier as the
installed app, so the two share settings and saved sessions. Quit the installed copy first if you don’t want two
SageBars in the menu bar.

### Build with the script

Build a Release app at `build/SageBar.app`:

```sh
bash Scripts/build-app.sh
```

Open it:

```sh
open build/SageBar.app
```

Three environment variables change what the script builds:

- `SAGEBAR_SIGN_IDENTITY` names the certificate to sign with. Unset means ad-hoc, whatever the local signing file
  below says.
- `SAGEBAR_UNIVERSAL=1` builds for Apple silicon and Intel. Unset builds for your Mac’s architecture only.
- `SAGEBAR_BUILD_NUMBER` replaces the build number, which is otherwise the git commit count.

### Signing

A fresh clone builds ad-hoc signed, with no Apple team. Ad-hoc builds run fine on the Mac that built them, but
each rebuild looks like a new app to Keychain, which asks again for the saved sessions. Signing with an Apple
Development certificate keeps the identity stable so **Always Allow** sticks.

For builds from Xcode, create `Config/Local.xcconfig`, which git ignores, with your own team ID and identity. It
applies to Debug and Release:

```text
DEVELOPMENT_TEAM = ABCDE12345
CODE_SIGN_IDENTITY = Apple Development
```

The script ignores that file, so name the identity when you run it:

```sh
SAGEBAR_SIGN_IDENTITY="Apple Development" bash Scripts/build-app.sh
```

Copy the signed app to Applications:

```sh
ditto build/SageBar.app /Applications/SageBar.app
```

Ad-hoc builds turn off library validation so they can load the embedded Sparkle framework, which has no team
signature; builds signed with a certificate keep it. The hardened runtime is on for every build except ad-hoc
Debug builds, where Xcode leaves it out.

## Development

The app lives in `Sources/SageBar` and builds with `SageBar.xcodeproj`. Its parsing and display rules live in the
root Swift package, `SageBarCore`, along with the tests. Xcode picks up files added to `Sources/SageBar` without
project changes. `Config/Info.plist` holds the fixed `Info.plist` values, while `VERSION`,
`SPARKLE_PUBLIC_KEY`, and the git commit count supply the version, update key, and build number.

Run the tests:

```sh
swift test
```

The remaining commands use the app that `bash Scripts/build-app.sh` builds. Read Codex’s limits once:

```sh
build/SageBar.app/Contents/MacOS/SageBar --check-codex
```

Read Antigravity’s limits once:

```sh
build/SageBar.app/Contents/MacOS/SageBar --check-antigravity
```

Open the dashboard window with synthetic readings:

```sh
open build/SageBar.app --args --demo --preview
```

Render the screenshots:

```sh
build/SageBar.app/Contents/MacOS/SageBar --render-screenshots "$PWD/build/screenshots"
```

`--check-codex` and `--check-antigravity` each make one live, read-only limit request and print only limit
names, percentages, and reset descriptions.
`--demo` uses synthetic readings and makes no provider requests; settings changed in demo mode last until
it quits, and saved sessions and login items are left alone. `--preview` opens the dashboard window.

The app icon is built from `Assets/AppIcon.png`, a 1024 × 1024 PNG; replace it and rebuild to change the icon.

`--render-screenshots` writes the dropdown, Settings window, and every menu bar style in light and dark from
demo readings, at 2× (menu bar labels at 3×), for this README and the website. Settings draws as an inactive
window when macOS doesn’t let SageBar take focus. Copy `popup-light.png` and `popup-dark.png` to
`.github/assets/screenshot-light.png` and `screenshot-dark.png` after changing the dropdown.

`MenuBarSelectionTests` covers which providers the menu bar shows. `AntigravityTests` covers Antigravity’s
limits and which one the menu bar shows. Core parser tests cover both Claude response formats, Codex window
durations, monthly credits, restrictions, Grok credit periods and legacy billing, empty responses, reset
boundaries, missing reset times, and session header validation. Update tests cover when the updater may start
and how long the dashboard reminder stays. `BundleMetadataTests` runs the build step that writes the version,
build number, and update key. `UpdatePrivacyTests` checks the sources and every file that supplies `Info.plist`
values, in `Config`, `Scripts`, and `SageBar.xcodeproj`, so SageBar can’t send a system profile, add feed
parameters, or use another feed URL.

## Releasing

### One-time setup

Store notarization credentials in your Keychain, using an
[app-specific password](https://support.apple.com/102654) when prompted:

```sh
xcrun notarytool store-credentials sagebar --apple-id <Apple ID> --team-id <team ID>
```

Generate Sparkle’s EdDSA signing key after a first `bash Scripts/build-app.sh` has downloaded Sparkle and its
tools. This stores the private key in your login Keychain and prints the public key:

```sh
build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys
```

Put the printed public key in `SPARKLE_PUBLIC_KEY` at the repository root, the one place every
build and the release script read it from, and commit it. Then export the private key to a file outside the checkout and
keep it somewhere safe, such as a password manager. If you lose it, you can’t sign updates that installed
copies will accept:

```sh
build/DerivedData/SourcePackages/artifacts/sparkle/Sparkle/bin/generate_keys -x "$HOME/sparkle-private-key"
```

Delete the exported file once it’s backed up, and never commit it.

### Each release

Release from an up-to-date `main` with full history. Sparkle compares `CFBundleVersion`, which is the
commit count, so a shallow clone would produce a wrong build number; the release script refuses one.

1. Set the new version in `VERSION`, then commit and tag it as `v<version>`.
2. Run `bash Scripts/release.sh`. It refuses to start while `SPARKLE_PUBLIC_KEY` is empty or the clone is
   shallow. It builds a universal app signed with your Developer ID Application certificate, stops if your
   Keychain’s Sparkle key doesn’t match `SPARKLE_PUBLIC_KEY`, then notarizes and staples the app and prints
   the zip’s SHA-256. It copies the zip to `build/SageBar-macOS.zip`, signs `build/SageBar-<version>.zip`
   with your Sparkle key, and writes `build/appcast.xml` for the new release. It publishes nothing.
3. Publish a GitHub release for the tag with `build/SageBar-<version>.zip` and `build/SageBar-macOS.zip`
   attached. The appcast points at the versioned zip, so publish it first. sagebar.io’s download button
   points at `SageBar-macOS.zip` on the latest release and breaks if a release lacks it.
4. Copy `build/appcast.xml` to `public/appcast.xml` in the website repository and deploy the site. Installed
   copies find the update at their next check.

## Contributing

Issues, bug reports, and pull requests are welcome. Please keep changes focused, prefer native macOS
patterns, and run `swift test` and build the app before opening a pull request. New providers should read usage the way the
provider’s own app or website does, without spending tokens.

## License

MIT License. See [LICENSE](LICENSE).

The bundled Claude and Codex icons come from those apps’ monochrome menu bar assets, and the Grok icon is
rendered from the mark in grok.com’s logo. The Antigravity icon is rendered from artwork in the Antigravity
IDE app. Claude, Codex, Grok, and Antigravity are trademarks of their respective owners, used here to identify
the services SageBar connects to; Antigravity and Gemini are trademarks of Google LLC. SageBar isn’t affiliated
with Anthropic, OpenAI, xAI, or Google.

Protocol reference: [Codex App Server](https://learn.chatgpt.com/docs/app-server).
