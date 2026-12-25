#!/usr/bin/env bash
# test-picture-scripts.sh — contact-sheet.sh, thumbnail.sh, video-frame-review's frame-review.sh and
# video-timeline-bar's title-card.sh make a picture with ImageMagick 7 and with version 6, each
# where it is installed. Skipped without
# ImageMagick or an ffmpeg with libx264.
# shellcheck disable=SC2015  # `check && ok || bad`: ok only echoes, so bad runs on failure alone
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
review="$here/../../video-frame-review/scripts/frame-review.sh"
card="$here/../../video-timeline-bar/scripts/title-card.sh"
for tool in ffmpeg ffprobe; do
    command -v "$tool" >/dev/null 2>&1 || { echo "SKIP: $tool not found"; exit 0; }
done
command -v magick >/dev/null 2>&1 || command -v convert >/dev/null 2>&1 || { echo "SKIP: ImageMagick not found"; exit 0; }
[[ $(ffmpeg -v error -encoders 2>/dev/null) == *libx264* ]] || { echo "SKIP: ffmpeg has no libx264"; exit 0; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fails=0
ok() { echo "PASS: $1"; }
bad() { echo "FAIL: $1"; fails=$((fails + 1)); }
size() { ffprobe -v error -show_entries stream=width,height -of csv=p=0 "$1" 2>/dev/null || true; }

ffmpeg -v error -f lavfi -i testsrc=s=640x360:r=30:d=2 -pix_fmt yuv420p "$work/v.mp4"
# checks <label>: each script once, with the ImageMagick the PATH leads to.
checks() {
    rm -f "$work"/{sheet,thumb}.jpg "$work"/{review,card}.png
    bash "$here/contact-sheet.sh" "$work/v.mp4" "$work/sheet.jpg" 0.5 1 1.5 --tile-width 200 >"$work/log" 2>&1 &&
        [[ $(size "$work/sheet.jpg") == 6* ]] && ok "$1: contact-sheet.sh" || bad "$1: contact-sheet.sh: $(size "$work/sheet.jpg") $(<"$work/log")"
    bash "$here/thumbnail.sh" "$work/v.mp4" 1 "$work/thumb.jpg" >"$work/log" 2>&1 &&
        [[ $(size "$work/thumb.jpg") == 1280,720 ]] && ok "$1: thumbnail.sh" || bad "$1: thumbnail.sh: $(size "$work/thumb.jpg") $(<"$work/log")"
    bash "$review" "$work/v.mp4" 1 "$work/review.png" >"$work/log" 2>&1 &&
        [[ -n $(size "$work/review.png") ]] && ok "$1: frame-review.sh" || bad "$1: frame-review.sh: $(<"$work/log")"
    bash "$card" "$work/card.png" --title Hi --size 320x180 >"$work/log" 2>&1 &&
        [[ $(size "$work/card.png") == 320,180 ]] && ok "$1: title-card.sh" || bad "$1: title-card.sh: $(<"$work/log")"
}

if command -v magick >/dev/null 2>&1; then
    checks "version 7"
    # Again without the directories that hold `magick`, so that a version 6 beside it is used.
    # Homebrew keeps ffmpeg in the same directory; there is no version 6 to test there.
    rest=""
    IFS=: read -ra dirs <<<"$PATH"
    for dir in "${dirs[@]}"; do
        [[ -x $dir/magick ]] || rest+=${rest:+:}$dir
    done
    if (PATH=$rest; for tool in ffmpeg ffprobe convert montage identify; do command -v "$tool" || exit 1; done) >/dev/null 2>&1; then
        PATH=$rest
        checks "version 6"
    else
        echo "NOTE: no ImageMagick 6 outside the directory of magick; that branch is not tested"
    fi
else
    checks "version 6"
fi

((fails == 0)) || { echo "$fails check(s) failed"; exit 1; }
echo "All checks passed"
