#!/usr/bin/env bash
# Re-score the calibration repos and fail if any lands outside its expected quadrant.
# Usage: calibrate.sh <work-dir>   (clones into <work-dir>; reuses existing clones)
set -euo pipefail
work="${1:?usage: calibrate.sh <work-dir>}"
here="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$work"

# name|url|ref|expected substrings of the scorecard, ';'-separated, all required
repos=(
  "ripgrep|https://github.com/BurntSushi/ripgrep|13.0.0|Quadrant: hand-written, well engineered"
  "requests|https://github.com/psf/requests|v2.25.1|Quadrant: hand-written, well engineered"
  "ralph-os|https://github.com/schani/ralph-os|cd6dac930284|Quadrant: vibecoded"
  # Self-declared vibe-coded, but no AI trailers and low velocity: provenance is only
  # 'mixed'. Pinned at what the rubric detects; see SKILL.md Limits.
  "10S-Comfy-nodes|https://github.com/TenStrip/10S-Comfy-nodes|c231acaaf66d|weak control;mixed / assisted"
  "Ographis|https://github.com/gishubio/Ographis|0.96.9|Quadrant: disciplined AI-assisted"
)

fail=0
for row in "${repos[@]}"; do
  IFS='|' read -r name url ref expect <<<"$row"
  dir="$work/$name"
  [[ -d "$dir/.git" ]] || git clone -q "$url" "$dir"
  git -C "$dir" checkout -q "$ref"
  card="$(python3 -I "$here/vibe_metrics.py" "$dir" | python3 -I "$here/vibe_score.py")"
  summary="$(grep -E '^\*\*(Provenance|Control|Quadrant)' <<<"$card" | tr '\n' ' ')"
  ok=1
  IFS=';' read -ra wants <<<"$expect"
  for w in "${wants[@]}"; do grep -qF "$w" <<<"$card" || ok=0; done
  if [[ $ok -eq 1 ]]; then
    echo "PASS $name@$ref $summary"
  else
    echo "FAIL $name@$ref expected '$expect': $summary"
    fail=1
  fi
done
exit "$fail"
