# Releases

## What it does

Each version of Foldscape is published as a zip on the
[Releases page](https://github.com/dk-notice/foldscape/releases). The app inside is signed with a
Developer ID and notarized by Apple, so a downloaded copy opens with macOS's usual one-time "downloaded
from the Internet" question instead of a warning that it can't be verified.

## How to use it

To download: unzip, drag Foldscape to Applications, open it. Apple silicon and macOS 26 or later.

To make a release (needs the setup below), from a clean checkout of `main` at the version's tag:

```bash
scripts/release.sh
```

It prints the zip's path and SHA-256 when everything passed. Then publish it as a GitHub Release
attached to the tag, for example:

```bash
gh release create v1.3 build/Release/Foldscape-1.3.zip --title "Foldscape 1.3" --notes-file notes.md
```

Setup, once per Mac:

- A **Developer ID Application** certificate in the login keychain (from a paid Apple Developer
  Program membership; `security find-identity -v -p codesigning` lists it).
- A **notarytool profile** named `foldscape-notary`, holding an Apple ID and an app-specific
  password (made at account.apple.com) in the keychain:
  `xcrun notarytool store-credentials foldscape-notary`. Nothing secret is in the repository.

The version comes from `MARKETING_VERSION` in the project (Foldscape → About shows it): raise it
when a batch is tagged.

## How it works

`scripts/release.sh`:

1. Refuses to run if `git status` shows anything, untracked files included, so a zip always
   matches a commit (write release notes outside the checkout). Then empties
   `build/release-build/` and `build/Release/`, so an earlier zip there is deleted.
2. Builds the Release configuration into `build/release-build/`, arm64 only, signed with
   "Developer ID Application" (manual signing, team `T2XFMRXG55`), with the **hardened runtime**
   (macOS's stricter mode for signed apps, which notarization requires—also enabled directly in the
   project's Release build configuration), a secure timestamp, and no `get-task-allow` (the
   debugging entitlement notarization refuses). The signing and architecture overrides are
   build-time settings passed to `xcodebuild`; day-to-day Debug builds remain unchanged.
3. Checks the signature (`codesign --verify --strict --deep`) and the entitlements.
4. Zips the app (`ditto`) and sends it to Apple with `xcrun notarytool submit --wait`. On a
   refusal it saves Apple's report as `build/Release/notary-log.json`.
5. Staples the ticket to the app (`xcrun stapler staple`), so it opens offline too, and zips the
   stapled app again: `build/Release/Foldscape-<version>.zip`.
6. Asks Gatekeeper (`spctl --assess`) and fails unless it says "Notarized Developer ID"; only then
   writes the zip's SHA-256 beside it.

The full build and notarization log is `build/Release/release.log`.

**The app icon** is `Foldscape/Assets.xcassets/AppIcon.appiconset`: one picture in seven sizes
(16 to 1024 pixels) filling the ten Mac icon slots, named by the `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon` build
setting. It is a 1024-pixel square cut, unscaled, from a 3840 × 2160 Foldscape render of the
default shape in a purple gradient (left 1082, top 0): one pentagonal flower with a dark star at
its middle, which still reads at Dock size. The smaller sizes were made with `sips -z`. The square
is full-bleed; macOS rounds its corners. To make a new one, replace the seven PNGs and keep the names
in its `Contents.json`.

## Files

`scripts/release.sh`; the version and bundle ID in `Foldscape.xcodeproj` (build settings); the
scene file type in `Foldscape-Info.plist`; the icon in `Foldscape/Assets.xcassets/`.

## How it was checked

- 1.3: notarized on the first submission (a few minutes); the zip is about 1.3 MB. The built app is
  arm64 only, version 1.3 (build 1), signed by the Developer ID with the hardened runtime and a
  timestamp. A copy unzipped with a quarantine flag (as a browser download gets) passed
  `spctl --assess` as "Notarized Developer ID" and `stapler validate`; opened, it showed macOS's
  "downloaded from the Internet" question, then the default scene rendering, About saying
  "Version 1.3 (1)", and the Megastructure preset rendering (one-off, release 1.3).
- 1.4: notarized on the first submission; the zip is about 6.6 MB (1.3's was 1.3 MB; the app icon's
  seven PNGs are new since). A copy unzipped from a zip given a quarantine flag passed
  `spctl --assess` as "Notarized Developer ID" and `stapler validate`, and is arm64 only, version
  1.4. Opened, it showed the default scene rendering with the timeline lanes, and About said
  "Version 1.4 (1)" (one-off, release 1.4). It opened without macOS's "downloaded from the
  Internet" question: the flag `ditto` gave the unzipped app read `0081;00000000;;`, which macOS (a guess, not looked up)
  treats as already approved, so the question itself was not seen this time.
- 2.1: notarized on the first submission (54 s total build + notarization, submission
  `179272c9-b084-4216-a9a2-5f5420c56df5`, commit `8dfa4b3`); `Foldscape-2.1.zip` is 7.3 MB
  (SHA-256 `a957dcbb1ca368f514c39094885c6b6905940008646c795ecb8fa79ef95e8e2c`). Built arm64 only,
  version 2.1 (build 1), Developer ID signed with hardened runtime and secure timestamp, stapled
  (`stapler validate`), accepted by Gatekeeper (`spctl --assess` → "Notarized Developer ID"), and
  published as GitHub Release `v2.1` (one-off, release 2.1; real-download check queued in
  [hand-checks.md](../hand-checks.md)).
- The icon showed in the Dock with rounded corners after relaunching the Debug build (one-off,
  housekeeping 2026-12-04). The Dock had kept the blank icon of the build before until the app was
  registered again (`docs/howto.md`, "Checking it works").
- The whole test suite passed with the new bundle ID (`scripts/test.sh`). The tests run the Debug
  build; the Release build is checked only on screen, as above.

## Not checked

- No test runs the Release build: a difference that only the optimiser brings out would show only
  on screen.
- Downloading from GitHub itself and opening from Applications (the check above simulated the
  download with a quarantine flag on a local copy).

## Known limits

- Apple silicon and macOS 26 or later only.
- No automatic updates: a new version is a new download. The usual update framework (Sparkle) is a
  third-party package, which the project doesn't take.

## Decisions

- **A zip, not a disk image** (release 1.3): GitHub shows it as a plain download, `ditto` makes it
  in one line, and the stapled app inside opens offline. A DMG adds a window to design and a second
  thing to sign.
- **Bundle ID `io.github.dk-notice.Foldscape`, scene type `io.github.dk-notice.foldscape.scene`**
  (release 1.3): the `local.foldscape` placeholders were replaced before the first public build,
  since a bundle ID change later resets every user's remembered settings. The XMP namespace inside
  renders (`http://local.foldscape/1.0/`) stays, so renders made before still open their scene.
- **arm64 only**, though the project's Release setting builds Intel too: the app is made and tested
  on Apple silicon only (`CLAUDE.md`, Platform), and Intel code no one has run shouldn't ship.
- **Signing settings live in the script, hardened runtime in Release too:** day-to-day Debug builds
  keep the Apple Development certificate, while the Release build configuration enables
  `ENABLE_HARDENED_RUNTIME = YES` directly and `scripts/release.sh` adds Developer ID signing,
  timestamps, and arm64-only distribution settings.
