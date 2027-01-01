#!/bin/zsh
# Runs Foldscape's OrbitBenchmark across the 4-scene suite (Default, Gossamer Cage,
# Bioluminescent Cavern, Fossil Reliquary), launching the window in front with auto-quit and
# summarizing the lines appended to $(getconf DARWIN_USER_TEMP_DIR)FoldscapeOrbitBenchmark.txt.
#
#   scripts/benchmark.sh
#   scripts/benchmark.sh --matrix
#   scripts/benchmark.sh --preview full --denoise off --seconds 10 --label step62
#
# Options:
#   --matrix            Run all 4 scenes across Full/Raw, Full/Denoise, 720p/Denoise, Auto/Denoise
#   --seconds N         Measurement seconds per run after warm-up (default: 8)
#   --preview MODE      auto|full|720p|540p|360p|180p (default: auto; not with --matrix)
#   --denoise on|off    MetalFX Denoise state (default: on; not with --matrix)
#   --label PREFIX      Optional label prefix added to each logged line
#   --app PATH          Path to Foldscape.app (default: build/Build/Products/Debug/Foldscape.app)
#   --out FILE          Also write this invocation's result lines to FILE
#
# Build the app first (docs/howto.md, "Build and run"). No Foldscape instance may be running.
# Do not launch behind other windows (no -g): macOS throttles obscured windows.
set -euo pipefail

root="${0:A:h:h}"
app="$root/build/Build/Products/Debug/Foldscape.app"
results="${$(getconf DARWIN_USER_TEMP_DIR)%/}/FoldscapeOrbitBenchmark.txt"
matrix=0
seconds=8
preview=""
denoise=""
label_prefix=""
out_file=""

usage() {
    sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'
}

while (( $# > 0 )); do
    case "$1" in
        --matrix)
            matrix=1
            shift
            ;;
        --seconds)
            [[ $# -ge 2 ]] || { echo "Missing value for --seconds" >&2; exit 2 }
            seconds=$2
            shift 2
            ;;
        --preview)
            [[ $# -ge 2 ]] || { echo "Missing value for --preview" >&2; exit 2 }
            preview=${2:l}
            shift 2
            ;;
        --denoise)
            [[ $# -ge 2 ]] || { echo "Missing value for --denoise" >&2; exit 2 }
            denoise=${2:l}
            shift 2
            ;;
        --label)
            [[ $# -ge 2 ]] || { echo "Missing value for --label" >&2; exit 2 }
            label_prefix=$2
            shift 2
            ;;
        --app)
            [[ $# -ge 2 ]] || { echo "Missing value for --app" >&2; exit 2 }
            app=$2
            shift 2
            ;;
        --out)
            [[ $# -ge 2 ]] || { echo "Missing value for --out" >&2; exit 2 }
            out_file=$2
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

if (( matrix )) && [[ -n "$preview" || -n "$denoise" ]]; then
    echo "--matrix cannot be combined with --preview or --denoise." >&2
    exit 2
fi

if ! [[ "$seconds" =~ '^[0-9]+([.][0-9]+)?$' ]] || (( seconds <= 0 )); then
    echo "Invalid --seconds value: $seconds" >&2
    exit 2
fi

preview=${preview:-auto}
denoise=${denoise:-on}

case "$preview" in
    auto|full|720p|540p|360p|180p) ;;
    *) echo "Invalid --preview value: $preview (expected auto|full|720p|540p|360p|180p)" >&2; exit 2 ;;
esac

case "$denoise" in
    on|off) ;;
    *) echo "Invalid --denoise value: $denoise (expected on|off)" >&2; exit 2 ;;
esac

[[ -d "$app" ]] || { echo "No built app at $app: build it first." >&2; exit 1 }
if [[ -n "$out_file" ]]; then
    out_dir=$(dirname "$out_file")
    [[ -d "$out_dir" && -w "$out_dir" ]] || { echo "Output directory is missing or not writable: $out_dir" >&2; exit 2 }
fi
if pgrep -x Foldscape >/dev/null; then
    echo "Foldscape is running: quit it first." >&2
    exit 1
fi

scenes=(
    "Default"
    "Gossamer Cage"
    "Bioluminescent Cavern"
    "Fossil Reliquary"
)

if (( matrix )); then
    configs=("full:off" "full:on" "720p:on" "auto:on")
else
    configs=("${preview}:${denoise}")
fi

preview_label() {
    case "$1" in
        auto) print -r -- "Auto" ;;
        full) print -r -- "Full" ;;
        *) print -r -- "$1" ;;
    esac
}

denoise_label() {
    case "$1" in
        on) print -r -- "Denoise" ;;
        off) print -r -- "Raw" ;;
    esac
}

cleanup() {
    if pgrep -x Foldscape >/dev/null; then
        pkill -x Foldscape 2>/dev/null || true
    fi
}
# Ctrl-C quits the app and ends the script: without the exit it carried on to a misleading
# "No benchmark result appended".
trap 'cleanup; exit 1' INT TERM HUP

start_line=0
if [[ -f "$results" ]]; then
    start_line=$(wc -l < "$results" | tr -d ' ')
fi

# Give launch + kernel compile + max warm-up (6 s) + teardown plenty of headroom. The app's clock
# starts once the scene's kernels are compiled, so after a shader edit a cold compile (up to a
# minute for the largest combinations) comes on top of the measured time.
timeout_seconds=$(( ${seconds%.*} + 150 ))
total_runs=$(( ${#scenes[@]} * ${#configs[@]} ))
run_index=0

echo "Running $total_runs benchmark(s) (${seconds}s measure + warm-up each)..."
echo "Results file: $results"

for cfg in "${configs[@]}"; do
    cfg_preview=${cfg%%:*}
    cfg_denoise=${cfg##*:}
    cfg_tag="$(preview_label "$cfg_preview")/$(denoise_label "$cfg_denoise")"
    for scene in "${scenes[@]}"; do
        run_index=$(( run_index + 1 ))
        run_label="${label_prefix:+${label_prefix} }${scene} (${cfg_tag})"
        before_lines=0
        if [[ -f "$results" ]]; then
            before_lines=$(wc -l < "$results" | tr -d ' ')
        fi

        echo "[$run_index/$total_runs] $run_label"
        open -n \
            --env "FOLDSCAPE_ORBIT_BENCHMARK=$seconds" \
            --env "FOLDSCAPE_BENCHMARK_LABEL=$run_label" \
            --env "FOLDSCAPE_BENCHMARK_PRESET=$scene" \
            --env "FOLDSCAPE_BENCHMARK_PREVIEW=$cfg_preview" \
            --env "FOLDSCAPE_BENCHMARK_DENOISE=$cfg_denoise" \
            --env "FOLDSCAPE_BENCHMARK_QUIT=1" \
            "$app"

        # Wait up to 10 s for launch, then wait until auto-quit terminates Foldscape.
        launched=0
        for _ in {1..100}; do
            if pgrep -x Foldscape >/dev/null; then
                launched=1
                break
            fi
            sleep 0.1
        done
        if (( ! launched )); then
            # Fast runs or launch failures both land here; check whether a line was written.
            after_lines=0
            [[ -f "$results" ]] && after_lines=$(wc -l < "$results" | tr -d ' ')
            if (( after_lines <= before_lines )); then
                echo "Foldscape did not launch or write a result for: $run_label" >&2
                exit 1
            fi
        fi

        waited=0
        while pgrep -x Foldscape >/dev/null; do
            sleep 0.5
            waited=$(( waited + 1 ))
            if (( waited >= timeout_seconds * 2 )); then
                echo "Timed out waiting for Foldscape to finish: $run_label" >&2
                pkill -x Foldscape 2>/dev/null || true
                exit 1
            fi
        done

        after_lines=0
        [[ -f "$results" ]] && after_lines=$(wc -l < "$results" | tr -d ' ')
        if (( after_lines <= before_lines )); then
            echo "No benchmark result appended for: $run_label" >&2
            exit 1
        fi
        tail -n 1 "$results"
    done
done

echo ""
echo "=== Summary ==="
summary=$(tail -n +$(( start_line + 1 )) "$results")
print -r -- "$summary"
if [[ -n "$out_file" ]]; then
    print -r -- "$summary" > "$out_file"
    echo "Wrote summary to $out_file"
fi
