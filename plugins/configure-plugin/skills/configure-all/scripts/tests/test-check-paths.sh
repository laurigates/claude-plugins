#!/usr/bin/env bash
# shellcheck disable=SC2016  # literal $ in single quotes is deliberate
# Semantic guard for configure-all's check paths (#3829).
# A full --check-only audit had no path that fit a normal session: Step 2 made
# one skill call per component (34 SKILL.md loads), Step 3 cost 1 + N agents.
# The fix gives Step 2 a batched path (components that read the same files
# share one fact-gathering pass) and keys the fan-out on the cost of a check,
# not the row count alone. This test fails if an edit drops either invariant.
# Exit 0 on success, non-zero on failure.

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skill="${script_dir}/../../SKILL.md"
workflow="${script_dir}/../../workflows/configure-all-check.workflow.js"

fail() { printf 'FAIL: %b\n' "$1" >&2; exit 1; }
pass() { echo "PASS: $1"; }

[ -f "$skill" ] || fail "SKILL.md not found at $skill"

# The body of one "### Step N" section, up to the next ### heading.
section() { awk -v h="$1" 'index($0, h) == 1 { on = 1; next } on && /^###? / { exit } on' "$skill"; }

step2="$(section '### Step 2:')"
[ -n "$step2" ] || fail "no '### Step 2:' section in SKILL.md"
grep -qi 'batch' <<<"$step2" || fail "Step 2 must offer the batched path (components loaded in batches):\n$step2"
grep -qi 'once' <<<"$step2" || fail "Step 2 must gather a batch's shared facts once, not per component:\n$step2"
grep -q 'Skill tool' <<<"$step2" || fail "Step 2 must still run each component's own check through the Skill tool:\n$step2"
pass "Step 2 batches components and gathers shared facts once"

harness="$(awk '/^## Workflow harness/ { on = 1; next } on && /^## / { exit } on' "$skill")"
[ -n "$harness" ] || fail "no '## Workflow harness' section in SKILL.md"
grep -qiE 'web lookup|test run|build' <<<"$harness" || fail "the harness section must key fan-out on costly checks (web lookups, test runs, builds):\n$harness"
pass "fan-out is keyed on the cost of a check"

# Claude Code has no SlashCommand tool, so a check agent told to use it falls
# back to re-deriving the check. The prompt also built /configure:configure-tests,
# because a roster component already carries the configure- prefix.
[ -f "$workflow" ] || fail "workflow not found at $workflow"
if grep -n 'SlashCommand' "$skill" "$workflow"; then fail "SlashCommand is not a tool; use Skill"; fi
grep -qF 'configure-plugin:${component}' "$workflow" || fail "the check prompt must name the skill as configure-plugin:\${component}"
if grep -nF '/configure:${component}' "$workflow"; then fail "/configure:\${component} doubles the configure- prefix"; fi
pass "checks run through the Skill tool under a real skill name"

echo "ALL TESTS PASSED"
