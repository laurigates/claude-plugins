#!/usr/bin/env bash
# test-picture-scripts.sh — contact-sheet.sh, thumbnail.sh and video-frame-review's frame-review.sh make
# a picture with the installed ImageMagick, whether that is version 7 or 6. Skipped without
# ImageMagick or an ffmpeg with libx264.
# shellcheck disable=SC2015  # `check && ok || bad`: ok only echoes, so bad runs on failure alone
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
review="$here/../../video-frame-review/scripts/frame-review.sh"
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
bash "$here/contact-sheet.sh" "$work/v.mp4" "$work/sheet.jpg" 0.5 1 1.5 --tile-width 200 >"$work/log" 2>&1 &&
    [[ $(size "$work/sheet.jpg") == 6* ]] && ok "contact-sheet.sh" || bad "contact-sheet.sh: $(size "$work/sheet.jpg") $(<"$work/log")"
bash "$here/thumbnail.sh" "$work/v.mp4" 1 "$work/thumb.jpg" >"$work/log" 2>&1 &&
    [[ $(size "$work/thumb.jpg") == 1280,720 ]] && ok "thumbnail.sh" || bad "thumbnail.sh: $(size "$work/thumb.jpg") $(<"$work/log")"
bash "$review" "$work/v.mp4" 1 "$work/review.png" >"$work/log" 2>&1 &&
    [[ -n $(size "$work/review.png") ]] && ok "frame-review.sh" || bad "frame-review.sh: $(<"$work/log")"

((fails == 0)) || { echo "$fails check(s) failed"; exit 1; }
echo "All checks passed"
