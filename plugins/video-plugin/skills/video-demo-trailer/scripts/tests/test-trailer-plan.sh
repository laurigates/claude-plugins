#!/usr/bin/env bash
# test-trailer-plan.sh — unit tests for trailer.py's storyboard rules (event anchors, crossfade
# timing, reading time, typos, text escaping). Stdlib only: no ffmpeg needed, so it runs in CI.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if ! command -v python3 >/dev/null 2>&1; then
    echo "SKIP: python3 not found"
    exit 0
fi
python3 -I -m unittest discover -s "$SCRIPT_DIR" -p 'test_trailer_plan.py'
