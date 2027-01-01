#!/bin/sh
# Send one command to a running Foldscape window started with --control, and print its reply.
#
#   scripts/control.sh state
#   scripts/control.sh preset "Gossamer Cage"
#   scripts/control.sh wait-samples 64
#   scripts/control.sh capture viewport.png           save the viewport PNG (permission-free)
#   scripts/control.sh render shot.png 1680 2100 512  final PNG at an exact size (optional: adaptive|uniform)
#   scripts/control.sh capture-window window.png      save the full SwiftUI+Metal window via screencapture
#   scripts/control.sh window-id [main|sheet|alert]
#   scripts/control.sh window-size [1440 930]
#   scripts/control.sh open scene.foldscape
#   scripts/control.sh save copy.foldscape
#   scripts/control.sh inspector-width 280            the inspector panel's width in points (280..420)
#   scripts/control.sh tab fractal|transform|color|surface|light|world|camera|post
#   scripts/control.sh browser on|off [presets|forms|vary]
#   scripts/control.sh mutate shape|surface|colors|finish|light [gentle|medium|wild]
#   scripts/control.sh probe-center                  distance to the surface at the picture's middle
#   scripts/control.sh meter                         set Exposure so the bright end lands just under white
#   scripts/control.sh eyedropper at 0.5 0.5         where a point of the picture gets its gradient color
#   scripts/control.sh eyedropper mask pick 0.5 0.5  center the Material Mask's band on that point's value
#   scripts/control.sh patch '{"material":{"roughness":0.2}}'   a partial scene edit, one undo step
#   scripts/control.sh controls                      the inspector's controls now showing
#   scripts/control.sh press Add Light               press a button by its name
#   scripts/control.sh set Sky brightness = 1.4      a number, on|off, or three numbers for a color
#   scripts/control.sh choose Kind = Local           pick a menu item
#   scripts/control.sh menus [View]                  list menu-bar items, enabled state and checkmarks
#   scripts/control.sh menu "View > Clean Canvas"    invoke a menu-bar item by title
#   scripts/control.sh alert                         read back an open alert, dialog or file panel
#   scripts/control.sh answer Save = Pin 1           answer an open alert (with optional text input)
#   scripts/control.sh notice [clear]                read back or clear the last HUD notice
#   scripts/control.sh timeline info                 the timeline as JSON: length, cursor, selection, rows
#   scripts/control.sh keys [shape]                  every key's id, time, easing, turns and handles (JSON)
#   scripts/control.sh key show shape@3 fractal.scale    a key's settings, or just the values named (JSON)
#   scripts/control.sh eval 1.5 camera.yaw           the scene a video shows at a time; moves nothing (JSON)
#   scripts/control.sh length 6 | play | pause | loop on|off | camera-path smooth|straight
#   scripts/control.sh go start|end|prev|next [shape]    move the cursor; with a track, along its keys
#   scripts/control.sh key select sky@0 | lane open light | zoom in|out|fit | preview commit|discard
#   scripts/control.sh key add shape@3 '{"fractal":{"scale":2.4}}'    a key at an exact time (JSON reply)
#   scripts/control.sh key set|move|copy|delete|ease|turns|handle <key> ... | key clear <row>
#   scripts/control.sh video check "out/my loop.mp4" format=h264 size=1280x720 fps=24    what would render (JSON)
#   scripts/control.sh video start "out/my loop.mp4" format=h264 size=1280x720 fps=24    quote a path with spaces
#   scripts/control.sh video status | video wait [timeout-s] | video stop [now]
#   scripts/control.sh quit
#   scripts/control.sh --socket <path> <command>      talk to a window started with --control <path>
#
# Exit code 0 if the command succeeded; 1 if the window returned "error:", no window is listening,
# the connection dropped, or screencapture failed; 2 for bad invocation. Uses macOS's built-in `nc -U`.

IFS=' '
folder=$(getconf DARWIN_USER_TEMP_DIR)
socket="${folder%/}/foldscape.sock"

if [ "$1" = --socket ]; then
    if [ -z "$2" ]; then
        echo "usage: scripts/control.sh --socket <path> <command>: missing socket path" >&2
        exit 2
    fi
    socket=$2
    shift 2
fi

if [ $# -eq 0 ]; then
    echo "usage: scripts/control.sh [--socket <path>] <command> (try: scripts/control.sh help)" >&2
    exit 2
fi

if [ ! -S "$socket" ]; then
    echo "No Foldscape window is listening at $socket: start one with --control." >&2
    exit 1
fi

send_command() {
    reply=$(printf '%s\n' "$1" | nc -U "$socket") || {
        echo "Couldn't reach Foldscape at $socket." >&2
        exit 1
    }
    if [ -z "$reply" ]; then
        echo "No reply from Foldscape at $socket: the connection was dropped." >&2
        exit 1
    fi
    printf '%s\n' "$reply"
    case $reply in
        error:*) exit 1 ;;
    esac
}

resolve_path() {
    case $1 in
        /*) printf '%s\n' "$1" ;;
        *) printf '%s/%s\n' "$(pwd)" "$1" ;;
    esac
}

# Convenience full-window screenshot using `window-id` + macOS `screencapture -l`, running in the
# caller's shell so it uses the caller's Screen Recording permission rather than prompting Foldscape.
if [ "$1" = capture-window ]; then
    if [ -z "$2" ] || [ $# -gt 3 ]; then
        echo "usage: scripts/control.sh capture-window <path.png> [main|sheet|alert]" >&2
        exit 2
    fi
    target_path=$(resolve_path "$2")
    window_target=${3:-main}
    if ! wid=$(send_command "window-id $window_target"); then
        [ -n "$wid" ] && printf '%s\n' "$wid" >&2
        exit 1
    fi
    screencapture -o -x -l "$wid" "$target_path" || {
        echo "screencapture failed for window $wid (check Screen Recording permission)." >&2
        exit 1
    }
    echo "ok window $wid $target_path"
    exit 0
fi

# Apps launched via `open` run with cwd `/`, so resolve relative paths for file commands here.
case $1 in
    capture|open|save)
        if [ -n "$2" ]; then
            cmd=$1
            shift
            file=$(resolve_path "$*")
            send_command "$cmd $file"
            exit 0
        fi
        ;;
    render)
        if [ -n "$2" ]; then
            file=$(resolve_path "$2")
            shift 2
            if [ $# -gt 0 ]; then
                send_command "render $file $*"
            else
                send_command "render $file"
            fi
            exit 0
        fi
        ;;
    video)
        # The path is one argument (quoted if it has spaces); the options follow it.
        # An option where the path belongs (the path was forgotten) is sent as it is, for
        # the window's own "no path given": resolved, it would become a folder's name.
        if { [ "$2" = check ] || [ "$2" = start ]; } && [ -n "$3" ]; then
            action=$2
            case $3 in
                /*|*/*) file=$(resolve_path "$3") ;;
                *=*) file=$3 ;;
                *) file=$(resolve_path "$3") ;;
            esac
            shift 3
            if [ $# -gt 0 ]; then
                send_command "video $action $file $*"
            else
                send_command "video $action $file"
            fi
            exit 0
        fi
        ;;
esac

send_command "$*"
