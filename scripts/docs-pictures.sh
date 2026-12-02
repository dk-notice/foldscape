#!/bin/zsh
# Render the pictures used by the README and docs/ into docs/images/.
#
#   scripts/docs-pictures.sh
#
# Runs the opt-in DocsPictures test (FoldscapeTests/DocsPictures.swift): the default scene and every
# built-in preset at 960×600, 512 samples, raw like a final render. The test app can only write to its
# temporary folder, so this script copies the pictures from there, as JPEG (about a tenth of the PNG's
# size; the repository keeps every version of every picture). Run it again when a preset or the
# default look changes, look at the pictures, and commit them with that change.

set -u
root=${0:A:h:h}
cd "$root" || exit 1

TEST_RUNNER_DOCS_PICTURES=1 scripts/test.sh DocsPictures || exit 1

source_folder="$(getconf DARWIN_USER_TEMP_DIR)FoldscapeDocsPictures"
mkdir -p docs/images
count=0
for png in "$source_folder"/*.png; do
    sips -s format jpeg -s formatOptions 88 "$png" --out "docs/images/${${png:t}:r}.jpg" >/dev/null || exit 1
    count=$((count + 1))
done
echo "$count pictures written to docs/images/"
