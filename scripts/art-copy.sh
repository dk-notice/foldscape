#!/bin/zsh
# Build and launch the art copy: Foldscape as it is on `main`, in a folder outside the project,
# for sessions that make pictures while a step is being built in this checkout.
#
#   scripts/art-copy.sh           bring the copy up to main's latest commit, then launch it
#   scripts/art-copy.sh build     the same, without launching
#
# Why a copy: an app launched from this checkout's build/ folder is the step's unfinished
# branch, and scripts/test.sh refuses to run while it is open. The art copy is apart in three
# ways:
#   - its folder: ~/Library/Caches/Foldscape/Art/ (src/ is main's files, build/ the built app);
#   - its socket: foldscape-art.sock beside the default one, so scripts/control.sh needs
#     `--socket` to reach it and a step's own window keeps the default;
#   - its bundle ID: io.github.dk-notice.Foldscape.Art, so a tool that finds an app by bundle ID
#     (computer use) reaches the step's build, never this copy.
#
# The copy is rebuilt only here, when main has moved on, and never while it is running: then
# the script says which commit it runs and how to update it. FOLDSCAPE_ART_DIR names another
# folder (for trying the script itself). Both copies share the GPU: a timing test can run slow
# while the art copy renders.
# Exit code: 0 when the copy is built (and, unless `build`, running); 1 otherwise.

set -u
root=${0:A:h:h}
art=${FOLDSCAPE_ART_DIR:-$HOME/Library/Caches/Foldscape/Art}
app=$art/build/Build/Products/Debug/Foldscape.app
binary=$app/Contents/MacOS/Foldscape
tmp=$(getconf DARWIN_USER_TEMP_DIR)
socket=${tmp%/}/foldscape-art.sock
control="scripts/control.sh --socket $socket"

if [[ $# -gt 1 || ( $# -eq 1 && $1 != build ) ]]; then
    echo "usage: scripts/art-copy.sh [build]" >&2
    exit 1
fi

want=$(git -C "$root" rev-parse --verify -q main) || { echo "No main branch in $root."; exit 1; }
have=$(cat "$art/commit" 2>/dev/null)
is_running() { pgrep -f "^$binary( |$)" >/dev/null }
# The socket a copy started by hand listens on, if it was given another one.
running_socket() { pgrep -fl "^$binary( |$)" | sed -n 's/.* --control \([^ ]*\).*/\1/p' | head -1 }

if [[ $want != $have ]]; then
    if is_running; then
        socket=${$(running_socket):-$socket}
        control="scripts/control.sh --socket $socket"
        echo "The art copy is running main as of ${have[1,7]:-an unknown commit}; main is now ${want[1,7]}."
        echo "To update it: $control quit, then scripts/art-copy.sh again."
        echo "Socket: $socket"
        exit 0
    fi
    echo "Building the art copy from main (${want[1,7]}) in $art ..."
    mkdir -p "$art" || exit 1
    # The commit file goes first, so a build that fails is never taken for a finished one.
    rm -f "$art/commit"
    rm -rf "$art/src"
    mkdir "$art/src" || exit 1
    git -C "$root" archive "$want" | tar -x -C "$art/src" || { echo "Couldn't copy main's files."; exit 1; }
    if ! xcodebuild build -project "$art/src/Foldscape.xcodeproj" -scheme Foldscape \
            -destination 'platform=macOS' -derivedDataPath "$art/build" \
            PRODUCT_BUNDLE_IDENTIFIER=io.github.dk-notice.Foldscape.Art > "$art/build.log" 2>&1; then
        echo "The build failed: see $art/build.log"
        grep -E "error:" "$art/build.log" | head -5
        exit 1
    fi
    echo "$want" > "$art/commit"
    echo "Built."
else
    echo "The art copy is up to date with main (${want[1,7]})."
fi

[[ ${1:-} == build ]] && exit 0

if is_running; then
    socket=${$(running_socket):-$socket}
    control="scripts/control.sh --socket $socket"
    echo "It is already running."
else
    # -n: a new instance even if another Foldscape is open. -g: don't take the front.
    open -n -g "$app" --args --control "$socket" || { echo "Couldn't launch $app"; exit 1; }
    for _ in {1..100}; do
        [[ -S $socket ]] && break
        sleep 0.2
    done
    if [[ ! -S $socket ]]; then
        echo "Launched, but no control socket appeared at $socket within 20 s."
        exit 1
    fi
    echo "Launched."
fi
echo "Socket: $socket"
echo "Talk to it: $control state"
echo "Quit it:    $control quit"
