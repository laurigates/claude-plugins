#!/usr/bin/env bash
# Join the per-canary results of the golden-set sweep into one report body.
#
# `.github/workflows/golden-set-evaluation.yml` sweeps each canary in a job of
# its own, so one job that fails or runs out of turns costs one canary and not
# the report (#4031). Each job writes `canary-result.md`; this script joins them
# in golden-set order and names every canary that returned nothing.
#
# A result counts only when it has non-whitespace content. With no result at all
# the script writes no body and exits 1, so the publish step cannot file an empty
# report.
#
# Usage: join-golden-set-results.sh --selected a/b,c/d --results-dir DIR
#          --canaries FILE --month YYYY-MM --output FILE [--previous N]
#
#   --results-dir  holds golden-result-<plugin>.<skill>/canary-result.md
#   --canaries     the gather job's canary table (Markdown)
#   --previous     last month's report, linked for canaries without a result
#
# Output follows .claude/rules/structured-script-output.md.
# Exit:  0 body written (WARN when a canary is missing), 1 no result, 2 usage.
set -uo pipefail

usage_error() { echo "join-golden-set-results.sh: $1" >&2; exit 2; }

selected=""; results=""; canaries=""; month=""; output=""; previous=""
while [ $# -gt 0 ]; do
  case "$1" in
    --selected|--results-dir|--canaries|--month|--output|--previous)
      [ $# -ge 2 ] || usage_error "$1 requires a value"
      case "$1" in
        --selected) selected="$2" ;;
        --results-dir) results="$2" ;;
        --canaries) canaries="$2" ;;
        --month) month="$2" ;;
        --output) output="$2" ;;
        --previous) previous="$2" ;;
      esac
      shift 2 ;;
    -h|--help) sed -n '2,22p' "$0"; exit 0 ;;
    *) usage_error "unknown argument: $1" ;;
  esac
done
[ -n "$selected" ] || usage_error "--selected is required"
[ -n "$results" ] || usage_error "--results-dir is required"
[ -f "$canaries" ] || usage_error "--canaries must name a file"
[ -n "$month" ] || usage_error "--month is required"
[ -n "$output" ] || usage_error "--output is required"

IFS=, read -r -a refs <<<"$selected"
found=()
missing=()
for ref in "${refs[@]}"; do
  if grep -q '[^[:space:]]' "$results/golden-result-${ref/\//.}/canary-result.md" 2>/dev/null; then
    found+=("$ref")
  else
    missing+=("$ref")
  fi
done

echo "=== GOLDEN SET JOIN ==="
echo "SELECTED_COUNT=${#refs[@]}"
echo "RESULT_COUNT=${#found[@]}"
echo "MISSING_COUNT=${#missing[@]}"
if [ "${#found[@]}" -eq 0 ]; then
  echo "STATUS=ERROR"
  echo "REASON=no canary returned a result"
  echo "=== END GOLDEN SET JOIN ==="
  exit 1
fi

{
  echo "## Golden-set cross-model sweep: $month"
  echo ""
  echo "Results for **${#found[@]} of ${#refs[@]}** canaries swept."
  if [ "${#missing[@]}" -gt 0 ]; then
    echo ""
    echo "### No result"
    echo ""
    for ref in "${missing[@]}"; do
      echo "- \`$ref\`: its job wrote no result. The run's job log and transcript say why."
    done
    if [ -n "$previous" ]; then
      echo ""
      echo "Open recommendations about these canaries are still in #${previous##*,}."
    fi
  fi
  for ref in "${found[@]}"; do
    echo ""
    cat "$results/golden-result-${ref/\//.}/canary-result.md"
  done
  echo ""
  echo "### Coverage"
  echo ""
  echo "Canaries without an \`evals.json\` are not exercised by this sweep."
  echo ""
  cat "$canaries"
} > "$output" || { echo "STATUS=ERROR"; echo "REASON=cannot write $output"; exit 1; }

if [ "${#missing[@]}" -gt 0 ]; then
  echo "STATUS=WARN"
  echo "REASON=no result for ${missing[*]}"
else
  echo "STATUS=OK"
fi
echo "=== END GOLDEN SET JOIN ==="
