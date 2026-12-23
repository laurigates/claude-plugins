#!/usr/bin/env bash
# Regression test for thumbnail.sh's --max-mb check: a decimal reached bash integer
# arithmetic after the video was probed and ended in a syntax error without a STATUS.
# Needs no ffmpeg or ImageMagick: the check runs before the tools are looked up.
#
# Run: bash plugins/video-plugin/skills/video-thumbnail/scripts/tests/test-thumbnail-args.sh
set -uo pipefail

script="$(cd "$(dirname "$0")" && pwd)/../thumbnail.sh"
fail=0
for bad in 1.5 0 abc; do
    err=$(bash "$script" missing.mp4 1 out.jpg --max-mb "$bad" 2>&1 >/dev/null)
    rc=$?
    if [[ $rc -ne 2 || $err != *"whole number"* ]]; then
        echo "FAIL: --max-mb $bad gave exit $rc: $err" >&2
        fail=1
    fi
done
# A whole number passes the check and stops later, at the missing tool or video.
bash "$script" missing.mp4 1 out.jpg --max-mb 2 >/dev/null 2>&1
rc=$?
[[ $rc -eq 1 ]] || { echo "FAIL: --max-mb 2 gave exit $rc" >&2; fail=1; }
[[ $fail -eq 0 ]] && echo "PASS: thumbnail.sh checks --max-mb"
exit "$fail"
