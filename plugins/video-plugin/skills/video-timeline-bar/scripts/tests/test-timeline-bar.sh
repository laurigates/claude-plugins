#!/usr/bin/env bash
# test-timeline-bar.sh — timeline_bar.py on a short generated clip: a song longer than the
# picture must not fail the frame-count check, and a single-face .ttf must work without
# --font-bold-index. Needs uv, ffmpeg with libsvtav1, and any .ttf font; skipped without them.
set -euo pipefail

SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/timeline_bar.py"
for tool in uv ffmpeg ffprobe; do
    command -v "$tool" >/dev/null 2>&1 || { echo "SKIP: $tool not found"; exit 0; }
done
[[ $(ffmpeg -v error -encoders 2>/dev/null) == *libsvtav1* ]] || { echo "SKIP: ffmpeg has no libsvtav1"; exit 0; }
font=$(find /usr/share/fonts /System/Library/Fonts /Library/Fonts -name '*.ttf' ! -iname '*emoji*' -print -quit 2>/dev/null || true)
[[ -n $font ]] || { echo "SKIP: no .ttf font found"; exit 0; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cat >"$work/ch.txt" <<'META'
;FFMETADATA1
[CHAPTER]
TIMEBASE=1/1000
START=0
END=1000
title=A · one
[CHAPTER]
TIMEBASE=1/1000
START=1000
END=2000
title=A · two
META
# 2 s of picture under 3 s of audio.
ffmpeg -v error -y -f lavfi -i testsrc2=s=320x180:r=30:d=2 -f lavfi -i sine=d=3 -i "$work/ch.txt" \
    -map 0:v -map 1:a -map_chapters 2 -c:v libsvtav1 -preset 12 -pix_fmt yuv420p -c:a aac "$work/in.mp4" 2>/dev/null

VIDEO_FONT=$font uv run -q --no-project --with pillow==13.0.0 --with numpy==2.5.4 python -I "$SCRIPT" \
    "$work/in.mp4" "$work/out.mp4" --bar 20 --preset 12 2>"$work/log" ||
    { echo "FAIL: timeline_bar.py exited non-zero"; cat "$work/log"; exit 1; }
size=$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=p=0 "$work/out.mp4")
[[ $size == 320,200 ]] || { echo "FAIL: output is $size, expected 320,200"; exit 1; }
grep -q '60 frames, 2 chapters' "$work/log" || { echo "FAIL: unexpected summary: $(cat "$work/log")"; exit 1; }
echo "PASS: longer audio and a single-face font"
