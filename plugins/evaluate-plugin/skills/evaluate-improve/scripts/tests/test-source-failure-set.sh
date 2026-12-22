#!/usr/bin/env bash
# Step 1's jq command must read the benchmark.json shape in
# plugins/evaluate-plugin/references/schemas.md. It read `.cases[]`, which that file never
# had, so the source-failure set was a jq error and the delta-verify gate had no
# input. This runs the command as written in SKILL.md on a file of that shape.
#
# Auto-discovered by scripts/run-skill-script-tests.sh via
# */skills/*/scripts/tests/test-*.sh.
set -u

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skill="${EVALUATE_IMPROVE_SKILL:-$here/../../SKILL.md}"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

filter=$(awk -F"'" '/^jq -r .*with_skill/{print $2; exit}' "$skill")
if [ -z "$filter" ]; then
  echo "FAIL: no source-failure jq command found in $skill"
  exit 1
fi

cat > "$tmp/benchmark.json" <<'JSON'
{"results": [
  {"eval_id": "passes", "config": "with_skill", "runs": [{"grading": {"summary": {"pass_rate": 1}}}]},
  {"eval_id": "flaky", "config": "with_skill", "runs": [{"grading": {"summary": {"pass_rate": 1}}}, {"grading": {"summary": {"pass_rate": 0.5}}}]},
  {"eval_id": "ungraded", "config": "with_skill", "runs": [{"run_id": "r1"}]},
  {"eval_id": "passes", "config": "baseline", "runs": [{"grading": {"summary": {"pass_rate": 0}}}]}
]}
JSON

got=$(jq -c "$filter" "$tmp/benchmark.json")
want='["flaky","ungraded"]'
if [ "$got" != "$want" ]; then
  echo "FAIL: got $got, want $want"
  exit 1
fi
echo "PASS: test-source-failure-set"
