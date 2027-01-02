#!/bin/zsh
# Build and run Foldscape's tests, printing only a short summary.
#
#   scripts/test.sh                          all tests
#   scripts/test.sh SceneFileTests           one suite
#   scripts/test.sh SceneFileTests/roundTripKeepsEveryValue   one test ("()" is added for Swift Testing)
#   scripts/test.sh 'SomeTests/someTest(label:)'              one test that takes arguments: its argument
#                                                            labels must be given ("_" for one without),
#                                                            or nothing runs
#
# Several names may be given. Environment values for the test host still need the TEST_RUNNER_
# prefix (TEST_RUNNER_SAMPLE_SHEETS=1 scripts/test.sh SampleSheets).
#
# Why a script: xcodebuild prints thousands of lines, and the traps in docs/howto.md (an open app
# makes the run wait silently; a test name without "()" runs nothing; an old result mistaken for a
# new one) are easy to hit by hand. The full log stays in build/test.log.
# Exit code: 0 when every test passed, xcodebuild exited 0 and the result says "Passed"; 1 otherwise.
#
# Pass record: a full run (no arguments) calls scripts/record-pass.py before the tests and again
# once every test passed. On a checkout with nothing uncommitted or untracked it records the commit
# (scripts/guard.py refuses a push to main that no pass covers) and the run time (the "Test cost"
# line of scripts/check-tests.py). docs/howto.md, "Guards".

set -u
root=${0:A:h:h}
cd "$root" || exit 1

log=build/test.log
result=build/TestResults/last.xcresult
mkdir -p build/TestResults
[ $# -eq 0 ] && python3 scripts/record-pass.py --start             # pass record
rm -rf "$result"

# The test host is this checkout's own app. If that copy is open, xcodebuild waits without a word.
if pgrep -fl MacOS/Foldscape | grep -q "$root/build/"; then
    echo "Foldscape from this checkout is running: quit it first (xcodebuild would wait silently)."
    exit 1
fi

# Any other copy (the owner's own, a release build) shares the GPU. A test waiting for a frame
# timed out once while one was rendering (2026-12-24), so say it is there; the run goes on.
if pgrep -x Foldscape >/dev/null; then
    echo "Note: another copy of Foldscape is running. If it is rendering, a GPU test can time out."
fi

filters=()
for name in "$@"; do
    [[ $name == */* && $name != *\) ]] && name="$name()"
    filters+=("-only-testing:FoldscapeTests/$name")
done

# A full run compiles the kernels the last runs asked for side by side, before the tests need them
# (KernelList.forTestRun; docs/features/rendering.md, "Warming the tests' kernels"). Not a run of
# named suites: it would start dozens of compiles it mostly doesn't need. xcodebuild hands the
# test host the value without its TEST_RUNNER_ prefix, as WARM_KERNELS.
[ $# -eq 0 ] && export TEST_RUNNER_WARM_KERNELS=1

start=$SECONDS
# Marks when this run began: scripts/approve-references.sh only approves pictures newer than it.
touch build/test-started
xcodebuild test -project Foldscape.xcodeproj -scheme Foldscape -destination 'platform=macOS' \
    -derivedDataPath build -resultBundlePath "$result" "${filters[@]}" > "$log" 2>&1
code=$?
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
# The counts alone aren't a pass: a test host that dies between two tests can leave none marked
# failed. xcodebuild's own exit code and the result's verdict must agree (outside review #35).
verdict=$(field result)
if (( code != 0 )) || [[ $verdict != Passed ]]; then
    echo "Not a pass: xcodebuild exit $code, result \"$verdict\", though no test is listed as failed."
    echo "Full log: $log"
    exit 1
fi
(( $# == 0 )) && python3 scripts/record-pass.py                   # pass record
exit 0
