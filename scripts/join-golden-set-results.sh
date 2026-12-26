#!/usr/bin/env bash
# Join the per-canary results of the golden-set sweep into one report body.
#
# `.github/workflows/golden-set-evaluation.yml` sweeps each canary in a job of
# its own, so one job that fails or runs out of turns costs one canary and not
# the report (#4031). Each job writes `canary-result.md`; this script joins them
# in golden-set order and names every canary that returned nothing.
#
# A result counts only when it has non-whitespace content. For a canary without
# one, its section is copied from the previous report, because the workflow closes
# that report and next month's jobs read only this one. With no result at all the
# script writes no body and exits 1, so the publish step cannot file an empty
# report.
#
# Usage: join-golden-set-results.sh --selected a/b,c/d --total N --results-dir DIR
#          --canaries FILE --month YYYY-MM --output FILE
#          [--previous N[,N...]] [--previous-report FILE]
#
#   --total            canaries in the golden set, with or without evals
#   --results-dir      holds golden-result-<plugin>.<skill>/canary-result.md
#   --canaries         the gather job's canary table (Markdown)
#   --previous         open earlier reports; the last one is named in the body
#   --previous-report  that report's body
#
# GitHub refuses an issue body over 65,536 characters, so a body near that size
# loses its denied-call lists (they stay in the transcripts).
#
# Output follows .claude/rules/structured-script-output.md.
# Exit:  0 body written (WARN when a canary is missing), 1 no result, 2 usage.
set -uo pipefail

usage_error() { echo "join-golden-set-results.sh: $1" >&2; exit 2; }

selected=""; total=""; results=""; canaries=""; month=""; output=""; previous=""; previous_report=""
while [ $# -gt 0 ]; do
  case "$1" in
    --selected|--total|--results-dir|--canaries|--month|--output|--previous|--previous-report)
      [ $# -ge 2 ] || usage_error "$1 requires a value"
      case "$1" in
        --selected) selected="$2" ;;
        --total) total="$2" ;;
        --results-dir) results="$2" ;;
        --canaries) canaries="$2" ;;
        --month) month="$2" ;;
        --output) output="$2" ;;
        --previous) previous="${2##*,}" ;;
        --previous-report) previous_report="$2" ;;
      esac
      shift 2 ;;
    -h|--help) sed -n '2,/^set /p' "$0" | sed '$d'; exit 0 ;;
    *) usage_error "unknown argument: $1" ;;
  esac
done
[ -n "$selected" ] || usage_error "--selected is required"
[ -n "$total" ] || usage_error "--total is required"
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

# The lines under `### \`<ref>\`` in the previous report, without its denied calls.
previous_section() {
  [ -f "$previous_report" ] || return 0
  REF="$1" awk '
    /^### / || /^## / { on = ($0 == "### `" ENVIRON["REF"] "`"); next }
    /^#### / { if (on) on = 2 }
    on == 1 { print }' "$previous_report"
}

{
  echo "## Golden-set cross-model sweep: $month"
  echo ""
  echo "Results for **${#found[@]} of ${#refs[@]}** canaries swept; the golden set holds $total."
  [ "${#missing[@]}" -eq 0 ] || echo ""
  for ref in "${missing[@]+"${missing[@]}"}"; do
    echo "- \`$ref\` has no result: its job wrote none. The job log and transcript say why."
  done
  for ref in "${refs[@]}"; do
    echo ""
    file="$results/golden-result-${ref/\//.}/canary-result.md"
    if grep -q '[^[:space:]]' "$file" 2>/dev/null; then
      # One level down: the denials step writes a section heading of its own.
      sed 's/^### Denied tool calls$/#### Denied tool calls/' "$file"
      continue
    fi
    echo "### \`$ref\`"
    echo ""
    section="$(previous_section "$ref")"
    if grep -q '[^[:space:]]' <<<"$section"; then
      echo "No result in $month. From #$previous:"
      printf '%s\n' "$section"
    else
      echo "No result in $month, and no earlier section to carry over."
    fi
  done
  echo ""
  echo "### Coverage"
  echo ""
  echo "Canaries without an \`evals.json\` are not exercised by this sweep."
  echo ""
  cat "$canaries"
} > "$output" || { echo "STATUS=ERROR"; echo "REASON=cannot write $output"; exit 1; }

# 60,000 leaves room for the `## Processing` section the publish step appends.
trimmed=false
if [ "$(wc -c < "$output")" -gt 60000 ]; then
  trimmed=true
  awk '
    /^#### Denied tool calls$/ { skip = 1; print; print ""; print "Left out for length; see the transcript."; print ""; next }
    /^#/ { skip = 0 }
    !skip { print }' "$output" > "$output.tmp" && mv "$output.tmp" "$output"
fi
echo "DENIALS_TRIMMED=$trimmed"

if [ "${#missing[@]}" -gt 0 ]; then
  echo "STATUS=WARN"
  echo "REASON=no result for ${missing[*]}"
else
  echo "STATUS=OK"
fi
echo "=== END GOLDEN SET JOIN ==="
