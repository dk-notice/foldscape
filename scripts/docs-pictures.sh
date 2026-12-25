#!/bin/zsh
# Render the pictures used by the README and docs/ into docs/images/.
#
#   scripts/docs-pictures.sh                                  every picture
#   scripts/docs-pictures.sh preset-east-gate 'feature-lights-*'   only the ones named
#
# A name is a picture's file name in docs/images/ without ".jpg", or a pattern with * in quotes.
# Naming pictures is for a step that adds or changes a few: the others are neither rendered nor
# touched. A step that changes the path tracer runs it with no names: that full run is the check
# that no existing picture changed (docs/howto.md, "Checking a cleanup").
#
# Runs the opt-in DocsPictures test (FoldscapeTests/DocsPictures.swift): the default scene and every
# built-in preset at 960×600, 512 samples, raw like a final render, the default scene in five
# debug views at 480×300, and the feature pages' pictures (one setting changed each) at 480×300. The test app can only write to its
# temporary folder, so this script copies the pictures from there, as JPEG (about a tenth of the PNG's
# size; the repository keeps every version of every picture). Run it again when a preset or the
# default look changes, look at the pictures, and commit them with that change.

set -u
root=${0:A:h:h}
cd "$root" || exit 1

source_folder="$(getconf DARWIN_USER_TEMP_DIR)FoldscapeDocsPictures"
rm -rf "$source_folder"   # so a picture no longer made isn't copied again
names=("${(@)@%.jpg}")
# Cleared first: a value left in the shell would turn a full run into a partial one without a word.
unset TEST_RUNNER_DOCS_PICTURES_ONLY
if (( $# )); then
    export TEST_RUNNER_DOCS_PICTURES_ONLY="${(j:,:)names}"
fi
TEST_RUNNER_DOCS_PICTURES=1 scripts/test.sh DocsPictures || exit 1

# A name that made no picture is a typing mistake: say so before anything is copied.
unknown=()
for name in "${names[@]}"; do
    made=("$source_folder"/${~name}.png(N))
    (( ${#made} )) || unknown+=("$name")
done
if (( ${#unknown} )); then
    echo "No picture is named: ${unknown[*]}"
    echo "The names are the files in docs/images/, without \".jpg\". Nothing was copied."
    exit 1
fi

mkdir -p docs/images
count=0
for png in "$source_folder"/*.png; do
    sips -s format jpeg -s formatOptions 88 "$png" --out "docs/images/${${png:t}:r}.jpg" >/dev/null || exit 1
    count=$((count + 1))
done
echo "$count pictures written to docs/images/"

# Copies such as "default 2.jpg" have twice been committed by mistake. They are most likely
# iCloud Drive's conflict copies (the project sat in a synced Documents folder then), made when a
# picture is rewritten, sometimes minutes later. Stop here so they are deleted before a commit
# picks them up.
copies=(docs/images/*\ [0-9].jpg(N))
if (( ${#copies} )); then
    echo "Stray copies in docs/images/ (delete them; nothing should link them):"
    printf '  %s\n' "${copies[@]}"
    exit 1
fi
