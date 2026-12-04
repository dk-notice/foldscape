#!/bin/zsh
# Build a Foldscape release: a Release build signed with Developer ID, notarized by Apple and
# stapled, zipped for download.
#
#   scripts/release.sh        → build/Release/Foldscape-<version>.zip and its SHA-256
#
# Needs, once per Mac (docs/features/releases.md):
#   - a "Developer ID Application" certificate in the login keychain (Apple Developer Program);
#   - a notarytool profile named foldscape-notary:
#       xcrun notarytool store-credentials foldscape-notary
# No password or key is in this script or the repository: notarytool reads the profile from the
# keychain.
#
# Publishing the zip (a GitHub Release) is a separate step, done by hand: it is public.
# Exit code: 0 when the zip is notarized and Gatekeeper accepts the app, 1 otherwise.

set -eu
root=${0:A:h:h}
cd "$root"

profile=foldscape-notary
team=T2XFMRXG55
derived=build/release-build
out=build/Release
log=$out/release.log

# A release is built from committed code only, so the zip matches a commit on GitHub.
if [[ -n $(git status --porcelain) ]]; then
    echo "Uncommitted changes: commit them first, so the release matches a commit."
    exit 1
fi

version=$(xcodebuild -project Foldscape.xcodeproj -scheme Foldscape -configuration Release -showBuildSettings 2>/dev/null \
    | awk -F' = ' '/ MARKETING_VERSION = / { print $2; exit }')
[[ -n $version ]] || { echo "Couldn't read MARKETING_VERSION."; exit 1 }
app=$derived/Build/Products/Release/Foldscape.app
zip=$out/Foldscape-$version.zip
rm -rf "$derived" "$out"
mkdir -p "$out"
echo "Foldscape $version, commit $(git rev-parse --short HEAD)"

# Apple Silicon only (the platform the app is made and tested on). Hardened runtime and a secure
# timestamp are what notarization requires; no base entitlements, so no get-task-allow (debugging),
# which notarization refuses.
echo "Building (Release, arm64, Developer ID)…"
if ! xcodebuild build -project Foldscape.xcodeproj -scheme Foldscape -configuration Release \
        -derivedDataPath "$derived" -destination 'generic/platform=macOS' \
        ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
        CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="Developer ID Application" DEVELOPMENT_TEAM=$team \
        ENABLE_HARDENED_RUNTIME=YES CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
        OTHER_CODE_SIGN_FLAGS=--timestamp > "$log" 2>&1; then
    grep -E "error:" "$log" | head -20
    echo "Build failed. Full log: $log"
    exit 1
fi

codesign --verify --strict --deep "$app"
if codesign -d --entitlements - "$app" 2>/dev/null | grep -q get-task-allow; then
    echo "The app carries get-task-allow: notarization would refuse it."
    exit 1
fi

echo "Notarizing (usually a few minutes)…"
ditto -c -k --keepParent "$app" "$zip"
submission=$(xcrun notarytool submit "$zip" --keychain-profile $profile --wait 2>&1 | tee -a "$log")
id=$(print -r -- "$submission" | awk '/^  id: / { print $2; exit }')
if ! print -r -- "$submission" | grep -q "status: Accepted"; then
    print -r -- "$submission" | tail -5
    [[ -n $id ]] && xcrun notarytool log "$id" --keychain-profile $profile "$out/notary-log.json" >/dev/null 2>&1 \
        && echo "Apple's report: $out/notary-log.json"
    echo "Notarization failed."
    exit 1
fi

# Staple the ticket to the app, so it opens even offline, then zip the stapled app.
xcrun stapler staple "$app" >> "$log"
xcrun stapler validate "$app" >> "$log"
rm "$zip"
ditto -c -k --keepParent "$app" "$zip"

assessment=$(spctl --assess --type execute -vv "$app" 2>&1)
if ! print -r -- "$assessment" | grep -q "source=Notarized Developer ID"; then
    print -r -- "$assessment"
    echo "Gatekeeper does not accept the app."
    exit 1
fi

shasum -a 256 "$zip" | tee "$zip.sha256"
echo "Done: $zip (notarized, stapled, accepted by Gatekeeper). Submission $id."
