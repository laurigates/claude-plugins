#!/usr/bin/env bash
# Regression test for scripts/golden-set-rotation.sh and its use in
# .github/workflows/golden-set-evaluation.yml.
#
# The defect (#4031): the monthly sweep took every eval-ready canary under a
# fixed 90-turn cap. Ten canaries need about 300 turns, so two monthly runs in a
# row stopped mid-sweep and filed no report.
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
ROTATE="$repo_root/scripts/golden-set-rotation.sh"
WF="$repo_root/.github/workflows/golden-set-evaluation.yml"

pass=0; fail=0
check() { # <label> <expected> <actual>
  if [ "$2" = "$3" ]; then pass=$((pass + 1)); else
    echo "FAIL: $1: expected '$2', got '$3'" >&2; fail=$((fail + 1)); fi
}
field() { sed -n "s/^$2=//p" <<<"$1"; }

fx="$(mktemp -d)"; [ -n "$fx" ] || { echo "mktemp failed" >&2; exit 1; }
trap 'rm -rf "$fx"' EXIT

# Seven canaries, p/s1..p/s7. s4 has no evals.json, the others carry two evals.
mkdir -p "$fx/plugins/evaluate-plugin"
jq -n '{canaries: [range(1; 8) | {skill: "p/s\(.)", pattern: "x"}]}' \
  > "$fx/plugins/evaluate-plugin/golden-set.json"
for i in 1 2 3 5 6 7; do
  mkdir -p "$fx/plugins/p/skills/s$i"
  echo '{"evals": [{"id": "a"}, {"id": "b"}]}' > "$fx/plugins/p/skills/s$i/evals.json"
done
rotate() { bash "$ROTATE" --project-dir "$fx" "$@"; }

# 1. Consecutive months cover every eval-ready canary, also across a year end.
seen=""
for month in 2026-12 2027-01; do
  out="$(rotate --month "$month" --count 3)"
  check "$month selects three" 3 "$(field "$out" SELECTED_COUNT)"
  seen="$seen,$(field "$out" SELECTED)"
done
check "two months cover all six, without s4" "p/s1 p/s2 p/s3 p/s5 p/s6 p/s7" \
  "$(tr ',' '\n' <<<"$seen" | grep . | sort -u | paste -sd ' ' -)"

# 2. A window that passes the end of the list wraps around.
wrapped=0
for month in 2027-01 2027-02 2027-03; do
  sel="$(field "$(rotate --month "$month" --count 4)" SELECTED)"
  check "$month --count 4 has no duplicate" 4 "$(tr ',' '\n' <<<"$sel" | sort -u | grep -c .)"
  case "$sel" in *p/s7,p/s1*) wrapped=1 ;; esac
done
check "one window wraps" 1 "$wrapped"

# 3. The budget follows the evals and the models.
check "budget, 6 evals, 2 models" 56 "$(field "$(rotate --month 2027-01)" MAX_TURNS)"
check "budget, 6 evals, 1 model" 44 "$(field "$(rotate --month 2027-01 --models opus)" MAX_TURNS)"
check "budget, all 12 evals" 92 "$(field "$(rotate --month 2027-01 --all)" MAX_TURNS)"
check "--all starts at the first canary" "p/s1,p/s2,p/s3,p/s5,p/s6,p/s7" \
  "$(field "$(rotate --month 2027-05 --all)" SELECTED)"

# 4. Months 08 and 09 are decimal, and bad input is refused.
check "month 08" OK "$(field "$(rotate --month 2027-08)" STATUS)"
rotate --month 2027-13 >/dev/null 2>&1; check "bad month" 2 "$?"
rotate --month 2027-01 --count 0 >/dev/null 2>&1; check "zero count" 2 "$?"
echo '{"canaries": []}' > "$fx/plugins/evaluate-plugin/golden-set.json"
rotate --month 2027-01 >/dev/null 2>&1; check "empty golden set" 1 "$?"

# 5. The real golden set resolves.
real="$(bash "$ROTATE" --project-dir "$repo_root" --month 2027-01)"
check "real golden set" OK "$(field "$real" STATUS)"
check "real selection" 3 "$(field "$real" SELECTED_COUNT)"

# 6. The workflow uses the selection: the step fills the outputs, and the Claude
#    step takes its cap from them.
python3 -c 'import yaml' 2>/dev/null || { echo "FATAL: PyYAML is required to read the workflow" >&2; exit 1; }
python3 - "$WF" "$fx/step.sh" <<'PY'
import sys, yaml
jobs = yaml.safe_load(open(sys.argv[1], encoding="utf-8"))["jobs"]
step = [s for s in jobs["gather"]["steps"] if s.get("id") == "canaries"][0]
open(sys.argv[2], "w", encoding="utf-8").write(step["run"])
PY
run_step() { # <canaries input>
  : > "$fx/out"
  (cd "$repo_root" && GITHUB_OUTPUT="$fx/out" GITHUB_STEP_SUMMARY=/dev/null RUNNER_TEMP="$fx" \
    MONTH=2027-01 MODELS=opus,haiku CANARIES="$1" bash "$fx/step.sh" >/dev/null)
  check "canaries step exits 0 ($1)" 0 "$?"
}
run_step ""
check "scheduled run sweeps the rotation" "$(field "$real" SELECTED)" "$(field "$(cat "$fx/out")" selected)"
check "scheduled run budget" "$(field "$real" MAX_TURNS)" "$(field "$(cat "$fx/out")" max_turns)"
check "table marks three as due" 3 "$(grep -c '| yes | yes |' "$fx/out")"
run_step all
check "release run sweeps every eval-ready canary" "$(field "$real" CANARIES_EVAL_READY)" \
  "$(grep -c '| yes | yes |' "$fx/out")"
# A failed selection stops the run before the Claude step spends anything.
(cd "$repo_root" && GITHUB_OUTPUT=/dev/null GITHUB_STEP_SUMMARY=/dev/null RUNNER_TEMP="$fx" \
  MONTH=broken MODELS=opus,haiku CANARIES="" bash "$fx/step.sh" >/dev/null 2>&1)
check "failed selection fails the step" 1 "$?"
# shellcheck disable=SC2016 # the literal workflow expression
check "cap comes from the gather job" 1 \
  "$(grep -cF -- '--max-turns ${{ needs.gather.outputs.max_turns }}' "$WF")"

echo "PASSED=$pass"
echo "FAILED=$fail"
[ "$fail" -eq 0 ]
