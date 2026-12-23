#!/usr/bin/env bash
# shellcheck disable=SC2016  # the needles are literal SKILL.md text, never expansions
#
# The eval-analyzer agent's step 4 diagnoses a variable assertion by reading one
# passing and one failing run's transcript.md. evaluate-improve's Step 2 Task
# prompt passed only the SKILL.md path and benchmark.json, so the analyzer had
# no run directories to read and the step could not run (#3658). This pins the
# hand-off: the prompt names where the per-run directories live.
#
# Auto-discovered by scripts/run-skill-script-tests.sh via
# */skills/*/scripts/tests/test-*.sh.
set -u

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skill="${EVALUATE_IMPROVE_SKILL:-$here/../../SKILL.md}"
fail=0

step2=$(awk '/^### Step 2:/{f=1; next} f && /^### /{exit} f' "$skill")
prompt=$(awk '/Task subagent_type: evaluate-plugin:eval-analyzer/{f=1} f && /^```/{exit} f' <<<"$step2")

check() { # check <label> <needle>
  if grep -qF -- "$2" <<<"$prompt"; then
    echo "PASS $1"
  else
    echo "FAIL $1: the eval-analyzer prompt lacks '$2'"
    fail=1
  fi
}

check "the prompt carries the skill path" "Skill: <path to SKILL.md>"
check "the prompt carries the benchmark" "Benchmark: <benchmark.json contents>"
check "the prompt passes the run directories" "Run directories:"
check "the run directories hold transcript.md" "transcript.md"
check "the run directories are located the way prepare_run.sh writes them" '<runs-root>/<plugin>/<skill>/runs/'

[ "$fail" -eq 0 ] && echo "PASS: test-analyzer-handoff"
exit "$fail"
