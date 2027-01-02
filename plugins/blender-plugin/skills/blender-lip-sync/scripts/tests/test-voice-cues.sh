#!/usr/bin/env bash
# test-voice-cues.sh — stress detection, and the command end to end with a stand-in for Rhubarb.
# The end-to-end test needs ffmpeg and is skipped without it.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
python3 -I -B -m unittest discover -s "$here" -p 'check_voice_cues.py'
