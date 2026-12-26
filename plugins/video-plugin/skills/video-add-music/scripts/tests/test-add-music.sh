#!/usr/bin/env bash
# test-add-music.sh — add-music.sh with and without its options, under the PATH's bash and the
# system one: macOS ships bash 3.2, where an empty "${array[@]}" is an error under `set -u`.
# Needs ffmpeg and ffprobe; skipped without them.
set -euo pipefail

SCRIPT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/add-music.sh"
for tool in ffmpeg ffprobe; do
    command -v "$tool" >/dev/null 2>&1 || { echo "SKIP: $tool not found"; exit 0; }
done

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
ffmpeg -v error -y -f lavfi -i testsrc2=s=160x90:r=30:d=2 -c:v mpeg4 "$work/in.mp4"
ffmpeg -v error -y -f lavfi -i sine=d=3 "$work/song.wav"

fails=0
# expect <shell> <regex for a line of the output> [add-music.sh options]
expect() {
    local shell=$1 re=$2 out rc=0
    shift 2
    out=$("$shell" "$SCRIPT" "$work/in.mp4" "$work/song.wav" "$work/out.mp4" "$@" 2>&1) || rc=$?
    if [[ $rc == 0 ]] && grep -qE "$re" <<<"$out"; then
        echo "PASS: $shell ${*:-without options}"
    else
        echo "FAIL: $shell ${*:-without options}: exit $rc, wanted a line matching $re"
        printf '%s\n' "$out"
        fails=$((fails + 1))
    fi
}
for shell in bash /bin/bash; do
    expect "$shell" '^REASON=song runs 1\.00 s past'
    expect "$shell" '^REASON=song is 1\.00 s longer than the video; cut' --shortest
    expect "$shell" '^REASON=song runs 1\.00 s past' --bitrate 96k
done
((fails == 0)) || { echo "$fails case(s) failed"; exit 1; }
