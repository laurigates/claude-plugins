#!/usr/bin/env bash
# test-title-card.sh — title-card.sh with and without a font file, and --before a video with and
# without sound, under the PATH's bash and the system one: macOS ships bash 3.2, where an empty
# "${array[@]}" is an error under `set -u`, and where the script then exited 0.
# Needs ImageMagick, jq, and ffmpeg with libsvtav1; skipped without them.
set -euo pipefail

SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/title-card.sh"
for tool in jq ffmpeg ffprobe; do
    command -v "$tool" >/dev/null 2>&1 || { echo "SKIP: $tool not found"; exit 0; }
done
command -v magick >/dev/null 2>&1 || command -v convert >/dev/null 2>&1 || { echo "SKIP: ImageMagick not found"; exit 0; }
[[ $(ffmpeg -v error -encoders 2>/dev/null) == *libsvtav1* ]] || { echo "SKIP: ffmpeg has no libsvtav1"; exit 0; }
font=$(find /usr/share/fonts /System/Library/Fonts /Library/Fonts -name '*.ttf' ! -iname '*emoji*' -print -quit 2>/dev/null || true)
[[ -n $font ]] || { echo "SKIP: no .ttf font found"; exit 0; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
ffmpeg -v error -y -f lavfi -i testsrc2=s=160x90:r=30:d=1 -c:v mpeg4 "$work/silent.mp4"
ffmpeg -v error -y -i "$work/silent.mp4" -f lavfi -i sine=d=1 -c:v copy -c:a aac "$work/sound.mp4"
# The same script, stopped after its EXIT trap is set by a variable that does not exist.
awk '{ print } /^trap / { print ": \"$no_such_variable\"" }' "$SCRIPT" >"$work/unset.sh"
grep -q no_such_variable "$work/unset.sh"

fails=0
# expect <name> <0 or 1: exit 0 or not> <regex for a line of the output> <command>...
expect() {
    local what=$1 want=$2 re=$3 out rc=0
    shift 3
    out=$("$@" 2>&1) || rc=$?
    if [[ $((rc != 0)) == "$want" ]] && grep -qE "$re" <<<"$out"; then
        echo "PASS: $what"
    else
        echo "FAIL: $what: exit $rc, wanted a line matching $re"
        printf '%s\n' "$out"
        fails=$((fails + 1))
    fi
}
for shell in bash /bin/bash; do
    for f in "$font" /nonexistent.ttf; do
        name="$shell, font ${f##*/}"
        export VIDEO_FONT=$f
        expect "$name: a card" 0 '^STATUS=OK$' "$shell" "$SCRIPT" "$work/card.png" --title Hi --size 160x90
        for v in silent sound; do
            rm -f "$work/out.mp4"
            expect "$name: before a $v video" 0 '^STATUS=OK$' "$shell" "$SCRIPT" "$work/out.mp4" --title Hi \
                --before "$work/$v.mp4" --seconds 1 --preset 12
            streams=$(ffprobe -v error -show_entries stream=codec_type -of csv=p=0 "$work/out.mp4" 2>&1 | grep -c audio || true)
            [[ $streams == $([[ $v == sound ]] && echo 1 || echo 0) ]] ||
                { echo "FAIL: $name: $streams audio streams after a $v video"; fails=$((fails + 1)); }
        done
    done
    expect "$shell: a failing command is reported" 1 '^STATUS=ERROR$' \
        "$shell" "$SCRIPT" "$work/no.mp4" --title Hi --size 160x90 --seconds x
    expect "$shell: an unset variable is not a success" 1 '^STATUS=ERROR$' \
        "$shell" "$work/unset.sh" "$work/no.png" --title Hi --size 160x90
done

# Most Linux machines have no bash 3.2 to run the cases above with.
bare=$(grep -nE '(^|[^+])"\$\{(font_args|audio)\[@\]\}"' "$SCRIPT" || true)
[[ -z $bare ]] || { echo "FAIL: an array that can be empty is expanded without \${a[@]+…}: $bare"; fails=$((fails + 1)); }
((fails == 0)) || { echo "$fails case(s) failed"; exit 1; }
