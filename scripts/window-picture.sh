#!/bin/zsh
# Retakes docs/images/window.jpg, the README's picture of the whole window: the default scene, the
# inspector's Shape tab with the sections open that start open, the mixer strip hidden, the window
# at the size it has on a first launch, toolbar and title bar included, no shadow, scaled to 1440
# pixels wide (1440 × 855 when last taken; the app asks for 1440 × 930 points, and why the window
# came out lower was not looked into).
#
#     scripts/window-picture.sh
#
# Build the app first (docs/howto.md, "Build and run"). No Foldscape may be running. The terminal
# (or the Claude app) needs Screen Recording permission. The app comes to the front for about half
# a minute and is quit at the end.
#
# The window's size, the shown tab, the open sections and the mixer strip are remembered in the
# app's preferences, so the script puts them aside, starts the app on fresh ones, and puts them
# back when it ends, also after Ctrl-C or a failure (not after `kill -9`).
set -euo pipefail

root="${0:A:h:h}"
app="$root/build/Build/Products/Debug/Foldscape.app"
domain=io.github.dk-notice.Foldscape
picture="$root/docs/images/window.jpg"
seconds_to_finish=30   # the default scene reaches 256 samples well inside this on an M4 Max

[[ -d "$app" ]] || { echo "No built app at $app: build it first." >&2; exit 1 }
if pgrep -x Foldscape >/dev/null; then
    echo "Foldscape is running: quit it first." >&2; exit 1
fi

# A crash backup makes the app open with a "Restore?" question over the window.
backup="$HOME/Library/Application Support/Foldscape/Autosave"
if [[ -d "$backup" && -n "$(ls -A "$backup")" ]]; then
    echo "There is a crash backup in $backup: open Foldscape and answer its question first." >&2; exit 1
fi

work=$(mktemp -d)
# With no preferences yet this writes an empty file, which is put back as none.
defaults export $domain "$work/preferences.plist"
restore() {
    pkill -x Foldscape 2>/dev/null || true
    # Wait for the app to go: it writes its window's size as it closes.
    while pgrep -x Foldscape >/dev/null; do sleep 0.2; done
    defaults delete $domain 2>/dev/null || true
    defaults import $domain "$work/preferences.plist"
    rm -rf "$work"
}
trap restore EXIT
trap 'exit 1' INT TERM HUP   # so the line above runs for these too

defaults delete $domain 2>/dev/null || true
defaults write $domain showsMixer -bool false

open -n "$app"
sleep $seconds_to_finish

# The window's number, for screencapture: the app's largest window on screen.
window=$(swift - <<'EOF'
import CoreGraphics
let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
let ours = all.filter { ($0[kCGWindowOwnerName as String] as? String) == "Foldscape" }
func area(_ w: [String: Any]) -> Double {
    let b = w[kCGWindowBounds as String] as? [String: Double] ?? [:]
    return (b["Width"] ?? 0) * (b["Height"] ?? 0)
}
if let biggest = ours.max(by: { area($0) < area($1) }), let number = biggest[kCGWindowNumber as String] as? Int {
    print(number)
}
EOF
)
[[ -n "$window" ]] || { echo "Found no Foldscape window." >&2; exit 1 }

# -o: no shadow; -x: no sound.
screencapture -o -x -l "$window" "$work/window.png"
sips --resampleWidth 1440 -s format jpeg -s formatOptions 85 "$work/window.png" --out "$picture" >/dev/null
echo "Wrote $picture: $(sips -g pixelWidth -g pixelHeight "$picture" | awk '/pixel/ {printf "%s ", $2}')pixels. Look at it before committing."
