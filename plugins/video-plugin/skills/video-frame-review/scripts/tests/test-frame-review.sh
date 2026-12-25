#!/usr/bin/env bash
# test-frame-review.sh — frame-review.sh with and without a font file, under the PATH's bash and the system
# one: macOS ships bash 3.2, where an empty "${array[@]}" is an error under `set -u`, and where
# the script then exited 0. Needs ffmpeg, ffprobe and ImageMagick; skipped without them.
set -euo pipefail

SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/frame-review.sh"
for tool in ffmpeg ffprobe; do
    command -v "$tool" >/dev/null 2>&1 || { echo "SKIP: $tool not found"; exit 0; }
done
command -v magick >/dev/null 2>&1 || command -v montage >/dev/null 2>&1 || { echo "SKIP: ImageMagick not found"; exit 0; }
font=$(find /usr/share/fonts /System/Library/Fonts /Library/Fonts -name '*.ttf' ! -iname '*emoji*' -print -quit 2>/dev/null || true)
[[ -n $font ]] || { echo "SKIP: no .ttf font found"; exit 0; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
ffmpeg -v error -y -f lavfi -i testsrc2=s=160x90:r=30:d=1 -c:v mpeg4 "$work/in.mp4"
# The same script, stopped after its EXIT trap is set by a variable that does not exist.
awk '{ print } /^trap / { print ": \"$no_such_variable\"" }' "$SCRIPT" >"$work/unset.sh"
grep -q no_such_variable "$work/unset.sh"

fails=0
bad() { echo "FAIL: $1"; fails=$((fails + 1)); }
for shell in bash /bin/bash; do
    for f in "$font" /nonexistent.ttf; do
        out=$work/out.png
        rm -f "$out"
        if log=$(VIDEO_FONT=$f "$shell" "$SCRIPT" "$work/in.mp4" 0.5 "$work/out.png" --offsets -1,0,1 2>&1) && [[ -s $out && $log == *"3 frames around frame 15"* ]]; then
            echo "PASS: $shell, font ${f##*/}"
        else
            bad "$shell, font ${f##*/}: $log"
        fi
    done
    if "$shell" "$work/unset.sh" "$work/in.mp4" 0.5 "$work/out.png" --offsets -1,0,1 >/dev/null 2>&1; then
        bad "$shell: an unset variable exits 0"
    else
        echo "PASS: $shell: an unset variable is not a success"
    fi
done

# Most Linux machines have no bash 3.2 to run the cases above with.
bare=$(grep -nE '(^|[^+])"\$\{font_args\[@\]\}"' "$SCRIPT" || true)
[[ -z $bare ]] || bad "an array that can be empty is expanded without \${a[@]+…}: $bare"
((fails == 0)) || { echo "$fails case(s) failed"; exit 1; }
