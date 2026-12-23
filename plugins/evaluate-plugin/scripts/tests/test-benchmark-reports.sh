#!/usr/bin/env bash
# Regression test for eval_report.sh and aggregate_benchmark.sh.
#
# DEFECTS PINNED
#   1. eval_report.sh built has_baseline as `$(jq -e … && echo true || echo false)`,
#      which also captured jq's own "true". The value was "true\ntrue", so the
#      Baseline and Delta columns were never printed.
#   2. The per-eval table read `.runs[0]` only, hiding every other run.
#   3. Both scripts computed rates with bc and fell back to 0 without it, so a
#      machine with no bc reported 0% and FAIL for every skill.
#   4. `0.58 * 100 | floor` is 57 in floating point.
set -uo pipefail

scripts_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fail_count=0

has() { # <label> <expected line> <text>
  if grep -qF -- "$2" <<<"$3"; then
    echo "PASS: $1"
  else
    echo "FAIL: $1 (no line contains: $2)" >&2
    fail_count=$((fail_count + 1))
  fi
}

# bc on PATH but failing stands in for a machine without it.
mkdir -p "$tmp/bin"
printf '#!/bin/sh\nexit 127\n' >"$tmp/bin/bc"
chmod +x "$tmp/bin/bc"
export PATH="$tmp/bin:$PATH"

skills="$tmp/repo/plugins/demo-plugin/skills"
for s in good weak; do
  mkdir -p "$skills/$s/eval-results"
  echo "# $s" >"$skills/$s/SKILL.md"
done
cat >"$skills/good/eval-results/benchmark.json" <<'JSON'
{"metadata":{"skill_path":"demo","timestamp":"t","num_evals":1,"num_runs_per_eval":2},
 "results":[{"eval_id":"e1","config":"with_skill","runs":[
   {"grading":{"summary":{"pass_rate":1}}},{"grading":{"summary":{"pass_rate":0.5}}}]}],
 "summary":{"with_skill":{"mean_pass_rate":0.8,"mean_duration_ms":10},
   "baseline":{"mean_pass_rate":0.9,"mean_duration_ms":8},
   "delta":{"pass_rate_improvement":-0.1,"duration_overhead_ms":2}}}
JSON
jq '.summary = {with_skill: {mean_pass_rate: 0.58, mean_duration_ms: 10}}' \
  "$skills/good/eval-results/benchmark.json" >"$skills/weak/eval-results/benchmark.json"

out="$(bash "$scripts_dir/eval_report.sh" "$skills/good/eval-results/benchmark.json")"
has "baseline columns are printed" "| Pass Rate | 80% | 90% | -10% |" "$out"
has "per-eval rate is the mean of all runs" "| e1 | with_skill | 75% |" "$out"

out="$(bash "$scripts_dir/eval_report.sh" "$skills/weak/eval-results/benchmark.json")"
has "no baseline: single-column table" "| Pass Rate | 58% |" "$out"

out="$(cd "$tmp/repo" && bash "$scripts_dir/aggregate_benchmark.sh" demo-plugin)"
has "overall rate without bc" "Overall pass rate: 69%" "$out"
out="$(bash "$scripts_dir/eval_report.sh" "$tmp/repo/plugins/demo-plugin/eval-results/plugin-benchmark.json")"
has "0.8 is PASS" "| good | 1 | 80% | PASS |" "$out"
has "0.58 is 58% PARTIAL" "| weak | 1 | 58% | PARTIAL |" "$out"

if [ "$fail_count" -gt 0 ]; then
  echo "STATUS=FAIL FAILURES=$fail_count"
  exit 1
fi
echo "STATUS=OK"
