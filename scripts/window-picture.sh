#!/bin/zsh
# Retakes docs/images/window.jpg, the README's picture of the whole window: Darkroom chrome at
# 1440 × 930 showing the default scene converged to 256 samples, the left Studio Drawer (Presets),
# the right Inspector (Fractal tab with fresh-launch section states), the Mixer hidden, toolbar and
# title bar included, no shadow, scaled to 1440 pixels wide.
#
#     scripts/window-picture.sh
#
# Build the app first (docs/howto.md, "Build and run"). No Foldscape may be running. The terminal
# needs Screen Recording permission. The app comes to the front briefly while rendering to 256
# samples and quits cleanly via the control channel at the end.
#
# The window's size, open sections and panel choices are remembered in preferences, so the script
# puts them aside, starts the app on fresh ones with --control, and puts them back on exit.
set -euo pipefail

root="${0:A:h:h}"
app="$root/build/Build/Products/Debug/Foldscape.app"
control="$root/scripts/control.sh"
domain=io.github.dk-notice.Foldscape
picture="$root/docs/images/window.jpg"

[[ -d "$app" ]] || { echo "No built app at $app: build it first." >&2; exit 1 }
if pgrep -x Foldscape >/dev/null; then
    echo "Foldscape is running: quit it first." >&2; exit 1
fi

work=$(mktemp -d)
# With no preferences yet this writes an empty file, which is put back as none.
defaults export "$domain" "$work/preferences.plist" 2>/dev/null || : > "$work/preferences.plist"
restore() {
    "$control" quit >/dev/null 2>&1 || pkill -x Foldscape 2>/dev/null || true
    # Wait for the app to go: it writes its window's size as it closes.
    while pgrep -x Foldscape >/dev/null; do sleep 0.2; done
    defaults delete "$domain" 2>/dev/null || true
    if [[ -s "$work/preferences.plist" ]]; then
        defaults import "$domain" "$work/preferences.plist"
    fi
    rm -rf "$work"
}
trap restore EXIT
trap 'exit 1' INT TERM HUP

defaults delete "$domain" 2>/dev/null || true

open -n "$app" --args --control

# Wait for the control socket to come up.
ready=0
for _ in {1..50}; do
    if "$control" state >/dev/null 2>&1; then
        ready=1
        break
    fi
    sleep 0.1
done
(( ready )) || { echo "Foldscape control socket did not become ready." >&2; exit 1 }

"$control" window-size 1440 930 >/dev/null
"$control" appearance darkroom >/dev/null
"$control" mixer off >/dev/null
"$control" browser on presets >/dev/null
"$control" tab fractal >/dev/null
"$control" samples 256 >/dev/null
"$control" wait-samples 256 >/dev/null
# Give Studio Drawer thumbnails a brief moment to settle alongside the converged viewport.
sleep 1.5
"$control" capture-window "$work/window.png" >/dev/null
"$control" quit >/dev/null

sips --resampleWidth 1440 -s format jpeg -s formatOptions 85 "$work/window.png" --out "$picture" >/dev/null
echo "Wrote $picture: $(sips -g pixelWidth -g pixelHeight "$picture" | awk '/pixel/ {printf "%s ", $2}')pixels. Look at it before committing."
