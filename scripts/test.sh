#!/bin/zsh
# Build and run Foldscape's tests, printing only a short summary.
#
#   scripts/test.sh                          all tests
#   scripts/test.sh SceneFileTests           one suite
#   scripts/test.sh SceneFileTests/roundTripKeepsEveryValue   one test ("()" is added for Swift Testing)
#
#   scripts/test.sh --ci                     what GitHub's CI runs (.github/workflows/ci.yml)
#
# --ci builds without signing (GitHub's Macs don't have the owner's certificate), shows
# xcodebuild's output live as well as logging it, and leaves out the suites listed in
# scripts/gpu-tests.txt, which need a real GPU. Every session on a Mac runs
# without it, so those suites still run there.
#
# Several names may be given. Environment values for the test host still need the TEST_RUNNER_
# prefix (TEST_RUNNER_SAMPLE_SHEETS=1 scripts/test.sh SampleSheets).
#
# Why a script: xcodebuild prints thousands of lines, and the traps in docs/howto.md (an open app
# makes the run wait silently; a test name without "()" runs nothing; an old result mistaken for a
# new one) are easy to hit by hand. The full log stays in build/test.log.
# Exit code: 0 when every test passed, 1 otherwise.

set -u
root=${0:A:h:h}
cd "$root" || exit 1

log=build/test.log
result=build/TestResults/last.xcresult
mkdir -p build/TestResults
rm -rf "$result"

# The test host is this checkout's own app. If that copy is open, xcodebuild waits without a word.
if pgrep -fl MacOS/Foldscape | grep -q "$root/build/"; then
    echo "Foldscape from this checkout is running: quit it first (xcodebuild would wait silently)."
    exit 1
fi

ci=0
if [[ ${1:-} == --ci ]]; then
    ci=1
    shift
fi

filters=()
extra=()
if (( ci )); then
    # Ad hoc signing: the build is signed with no identity, which is enough to run on this machine.
    extra+=(CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=)
    # One suite per line; anything after "#" is the reason it needs the GPU.
    for name in ${(f)"$(sed -e 's/#.*//' -e 's/[[:space:]]//g' scripts/gpu-tests.txt)"}; do
        [[ -n $name ]] && filters+=("-skip-testing:FoldscapeTests/$name")
    done
fi
for name in "$@"; do
    [[ $name == */* && $name != *\) ]] && name="$name()"
    filters+=("-only-testing:FoldscapeTests/$name")
done

start=$SECONDS
# Marks when this run began: scripts/approve-references.sh only approves pictures newer than it.
touch build/test-started
run_tests() {
    xcodebuild test -project Foldscape.xcodeproj -scheme Foldscape -destination 'platform=macOS' \
        -derivedDataPath build -resultBundlePath "$result" "${filters[@]}" "${extra[@]}"
}
if (( ci )); then
    # On GitHub nobody can open the log while the run is going, so show it live as well:
    # a slow or stuck test is then visible in the job's page.
    run_tests 2>&1 | tee "$log"
    code=${pipestatus[1]}
else
    run_tests > "$log" 2>&1
    code=$?
fi
elapsed=$(( SECONDS - start ))

# A failed build still leaves a result bundle (with no tests), so look for compiler errors first:
# "file.swift:12:5: error: …", "error: …" or "** BUILD FAILED **". The app's own log lines also say
# "error:" mid-line, so match only these shapes.
build_error='^/[^ ]+:[0-9]+:[0-9]+: error:|^error:|^macro expansion .*: error:|\*\* (TEST )?BUILD FAILED \*\*'
summary=build/TestResults/last-summary.json
if grep -q -E "$build_error" "$log" ||
   [[ ! -d $result ]] || ! xcrun xcresulttool get test-results summary --path "$result" > "$summary" 2>/dev/null; then
    echo "Build failed or no results (exit $code, ${elapsed} s). First errors:"
    grep -E "$build_error" "$log" | sort -u | head -20
    echo "Full log: $log"
    exit 1
fi

field() { plutil -extract "$1" raw -o - "$summary" 2>/dev/null }

total=$(field totalTestCount); passed=$(field passedTests)
failed=$(field failedTests); skipped=$(field skippedTests)
echo "$(field result): $total tests, $passed passed, $failed failed, $skipped skipped (${elapsed} s incl. build)"

if (( total == 0 )); then
    echo "No tests ran: check the suite or test name ($*)."
    exit 1
fi

count=$(plutil -extract testFailures raw -o - "$summary" 2>/dev/null || echo 0)
for (( i = 0; i < count; i++ )); do
    echo "- $(field testFailures.$i.testIdentifierString || field testFailures.$i.testName)"
    field testFailures.$i.failureText | sed 's/^/    /'
done

if (( count > 0 )) && grep -q ReferenceImage "$summary"; then
    echo "Reference images (actual and 8x difference): $(getconf DARWIN_USER_TEMP_DIR)FoldscapeReferenceImages"
fi
# A Metal validation run (docs/howto.md, "Metal validation run") reports what it finds in the log
# only: the command buffer still completes and the tests still pass. So look for its reports.
faults=$(grep -c -E "Invalid Metal usage|failed assertion" "$log")
if (( faults > 0 )); then
    echo "Metal validation: $faults report(s). First ones:"
    grep -E -A1 "Invalid Metal usage|failed assertion" "$log" | cut -c1-300 | sort -u | head -10
    echo "Full log: $log"
    exit 1
fi
if (( failed > 0 || count > 0 )); then
    echo "Full log: $log"
    exit 1
fi
exit 0
