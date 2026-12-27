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
# folder (for trying the script itself; that copy gets a socket of its own beside its folder's
# build). Both copies share the GPU: a timing test can run slow while the art copy renders.
# "main" is this clone's main branch, not GitHub's.
# Exit code: 0 when the copy is main's latest (and, unless `build`, running and answering);
# 2 when it is running an older main and was left as it is; 1 otherwise.

set -u
root=${0:A:h:h}
art=${FOLDSCAPE_ART_DIR:-$HOME/Library/Caches/Foldscape/Art}
art=${art:A}    # absolute, links resolved: a running copy is found by its binary's full path
app=$art/build/Build/Products/Debug/Foldscape.app
binary=$app/Contents/MacOS/Foldscape
tmp=$(getconf DARWIN_USER_TEMP_DIR)
socket=${tmp%/}/foldscape-art.sock
[[ -n ${FOLDSCAPE_ART_DIR:-} ]] && socket=$art/art.sock    # a trial copy never shares the real one's

if [[ $# -gt 1 || ( $# -eq 1 && $1 != build ) ]]; then
    echo "usage: scripts/art-copy.sh [build]" >&2
    exit 1
fi

want=$(git -C "$root" rev-parse --verify -q main) || { echo "No main branch in $root."; exit 1; }
have=$(cat "$art/commit" 2>/dev/null)
is_running() { pgrep -f "^$binary( |$)" >/dev/null }
answers() { "$root/scripts/control.sh" --socket "$socket" state >/dev/null 2>&1 }
# A running copy may have been started by hand on another socket: `--control <path>`,
# `--control=<path>`, or a bare `--control` (the default socket). Sets `socket` to the one it
# was given; without --control it has none, and `answers` then fails.
find_running_socket() {
    local line=$(pgrep -fl "^$binary( |$)" | head -1)
    case $line in
        *" --control="*) socket=${${line##* --control=}%% *} ;;
        *" --control "[^-]*) socket=${${line##* --control }%% *} ;;
        *" --control"*) socket=${tmp%/}/foldscape.sock ;;
    esac
}
say_how_to_reach() {
    echo "Socket: $socket"
    echo "Talk to it: scripts/control.sh --socket $socket state"
    echo "Quit it:    scripts/control.sh --socket $socket quit"
}

if [[ $want != $have ]]; then
    if is_running; then
        find_running_socket
        echo "The art copy is running main as of ${have[1,7]:-an unknown commit}; main is now ${want[1,7]}."
        echo "Left as it is. To update it: quit it, then scripts/art-copy.sh again."
        say_how_to_reach
        exit 2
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
    find_running_socket
    if ! answers; then
        echo "It is running, but nothing answers at $socket (started without --control?)."
        echo "Quit it from its own menu, then scripts/art-copy.sh again."
        exit 1
    fi
    echo "It is already running."
else
    # A socket file alone proves nothing (a crashed copy leaves one), so ask for an answer.
    if answers; then
        echo "Something else is already listening at $socket: not launching."
        exit 1
    fi
    # -n: a new instance even if another Foldscape is open. -g: don't take the front.
    open -n -g "$app" --args --control "$socket" || { echo "Couldn't launch $app"; exit 1; }
    for _ in {1..100}; do
        answers && break
        sleep 0.2
    done
    if ! answers; then
        echo "Launched, but nothing answered at $socket within 20 s."
        exit 1
    fi
    echo "Launched."
fi
say_how_to_reach
