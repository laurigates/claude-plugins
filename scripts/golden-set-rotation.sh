#!/usr/bin/env bash
# Pick the golden-set canaries one sweep covers, and the turn budget it needs.
#
# `.github/workflows/golden-set-evaluation.yml` used to sweep every eval-ready
# canary each month under a fixed `--max-turns 90`. With ten canaries that needs
# about 300 turns, so the 2026-11 and 2026-12 runs stopped mid-sweep and filed no
# report: $14.27 and $15.87 for nothing (#4031). A scheduled sweep now covers
# COUNT canaries and the window moves on by COUNT each month, so every canary is
# measured in turn. `--all` is the run after a model release.
#
# The budget follows the evals, not the canaries: each eval costs one turn per
# cell (with and without the skill, per model) and about two for grading, plus
# a fixed start and report. Measured on run 49718829999: 17 evals on two models
# in 85 turns.
#
# Output follows .claude/rules/structured-script-output.md.
#
# Usage: golden-set-rotation.sh --month YYYY-MM [--count N | --all]
#                               [--models a,b] [--project-dir DIR]
# Exit:  0 selection printed, 1 nothing to select, 2 usage error.
set -euo pipefail

usage_error() { echo "golden-set-rotation.sh: $1" >&2; exit 2; }

MONTH=""; COUNT=3; ALL=false; MODELS="opus,haiku"; ROOT_DIR=""
while [ $# -gt 0 ]; do
  case "$1" in
    --month|--count|--models|--project-dir)
      [ -n "${2:-}" ] || usage_error "$1 requires a value"
      case "$1" in
        --month) MONTH="$2" ;;
        --count) COUNT="$2" ;;
        --models) MODELS="$2" ;;
        --project-dir) ROOT_DIR="$2" ;;
      esac
      shift 2 ;;
    --all) ALL=true; shift ;;
    -h|--help) sed -n '2,23p' "$0"; exit 0 ;;
    *) usage_error "unknown argument: $1" ;;
  esac
done
[[ "$MONTH" =~ ^[0-9]{4}-(0[1-9]|1[0-2])$ ]] || usage_error "--month needs YYYY-MM"
[[ "$COUNT" =~ ^[1-9][0-9]{0,2}$ ]] || usage_error "--count needs a number from 1 to 999"
[ -n "$ROOT_DIR" ] || ROOT_DIR="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$ROOT_DIR" || usage_error "--project-dir is not a directory"

GS="plugins/evaluate-plugin/golden-set.json"
ready=()
evals=()
while IFS= read -r ref; do
  file="plugins/${ref%%/*}/skills/${ref##*/}/evals.json"
  [ -f "$file" ] || continue
  ready+=("$ref")
  evals+=("$(jq '.evals | length' "$file")")
done < <(jq -r '.canaries[].skill' "$GS")

total=${#ready[@]}
if [ "$total" -eq 0 ]; then
  echo "=== GOLDEN SET ROTATION ==="
  echo "STATUS=ERROR"
  echo "REASON=no canary in $GS has an evals.json"
  echo "=== END GOLDEN SET ROTATION ==="
  exit 1
fi

if [ "$ALL" = true ] || [ "$COUNT" -ge "$total" ]; then COUNT=$total; fi
months=$(( 10#${MONTH%-*} * 12 + 10#${MONTH#*-} - 1 ))
start=$(( COUNT == total ? 0 : months * COUNT % total ))

selected=""
eval_count=0
for ((n = 0; n < COUNT; n++)); do
  i=$(( (start + n) % total ))
  selected="${selected:+$selected,}${ready[$i]}"
  eval_count=$((eval_count + ${evals[$i]}))
done

IFS=, read -r -a model_list <<<"$MODELS"
max_turns=$(( 20 + eval_count * (2 * ${#model_list[@]} + 2) ))

echo "=== GOLDEN SET ROTATION ==="
echo "MONTH=$MONTH"
echo "CANARIES_EVAL_READY=$total"
echo "SELECTED_COUNT=$COUNT"
echo "SELECTED=$selected"
echo "SELECTED_EVALS=$eval_count"
echo "MAX_TURNS=$max_turns"
echo "STATUS=OK"
echo "=== END GOLDEN SET ROTATION ==="
