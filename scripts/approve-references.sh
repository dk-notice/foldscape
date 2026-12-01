#!/bin/zsh
# Approves every reference picture the last test run saved as different or missing:
# copies each <name>-actual.png from the tests' output folder over
# FoldscapeTests/ReferenceImages/<name>.png. Only after showing the owner the pictures
# (gallery-changes.png, or the -actual and -difference PNGs). Run from the repo root,
# then run the tests again and commit the PNGs.
set -e
out="$(getconf DARWIN_USER_TEMP_DIR)FoldscapeReferenceImages"
dest="FoldscapeTests/ReferenceImages"
[[ -d "$dest" ]] || { echo "Run from the repo root."; exit 1; }
marker=build/test-started
[[ -f "$marker" ]] || { echo "No test run found: run scripts/test.sh first."; exit 1; }
count=0
for f in "$out"/*-actual.png(N); do
  # A picture left by an earlier run (another suite failed then) was never shown: skip it.
  if [[ ! "$f" -nt "$marker" ]]; then echo "skipped ${f:t}: from an earlier test run"; continue; fi
  name="${${f:t}%-actual.png}"
  cp "$f" "$dest/$name.png"
  echo "approved $name.png"
  count=$((count + 1))
done
echo "$count picture(s) approved."
