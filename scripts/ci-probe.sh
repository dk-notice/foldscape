#!/bin/zsh
# Throwaway diagnostic (step 38b-2): run each suite alone on GitHub's machine, with a time limit.
cd ${0:A:h:h}; mkdir -p build
sign=(CODE_SIGN_IDENTITY=- CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=)
xcodebuild build-for-testing -project Foldscape.xcodeproj -scheme Foldscape -destination 'platform=macOS' \
    -derivedDataPath build $sign > build/probe-build.log 2>&1 || { tail -30 build/probe-build.log; exit 1; }
echo "built"
for suite in ${(f)"$(cat scripts/ci-probe-suites.txt)"}; do
    start=$SECONDS
    xcodebuild test-without-building -project Foldscape.xcodeproj -scheme Foldscape -destination 'platform=macOS' \
        -derivedDataPath build -only-testing:FoldscapeTests/$suite $sign > build/probe-$suite.log 2>&1 &
    pid=$!
    while kill -0 $pid 2>/dev/null && (( SECONDS - start < 45 )); do sleep 1; done
    if kill -0 $pid 2>/dev/null; then
        kill $pid; pkill -9 -f MacOS/Foldscape; wait $pid 2>/dev/null
        last=$(grep -E "Test .* started" build/probe-$suite.log | tail -1 | cut -c1-120)
        echo "HUNG   $suite (last started: $last)"
    else
        wait $pid; code=$?
        n=$(grep -c -E "Test .* passed after" build/probe-$suite.log)
        f=$(grep -c -E "Test .* failed after" build/probe-$suite.log)
        echo "$( ((code==0)) && echo PASS || echo FAIL )   $suite ($n passed, $f failed, $((SECONDS-start)) s)"
        (( f > 0 )) && grep -E "Test .* failed after|Expectation failed" build/probe-$suite.log | head -4 | cut -c1-200 | sed 's/^/        /'
    fi
done
