#!/usr/bin/env bash
# Regression guard for gh-workflow-monitoring/SKILL.md (issue #4265).
#
# `gh pr checks <n> --required --watch` exits at once while no *required* check
# has registered, even when other checks are already listed, so the
# "at least one check is listed" wait in § Early Return After a Push or a Rerun
# does not cover it. #4265 added a --required case that:
#   1. counts required checks (`--required --json name --jq length`),
#   2. names `mergeStateStatus` leaving BLOCKED as the alternative signal,
#   3. bounds the wait with a wall-clock deadline and a MERGED/CLOSED escape
#      (.claude/rules/gh-json-fields.md § Polling a PR),
#   4. keeps the hedge that the observed run's output was not captured.
#
# Semantic guard per .claude/rules/regression-testing.md. Auto-discovered by
# `just test-skill-scripts` (scripts/run-skill-script-tests.sh).

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skill_md="${script_dir}/../../SKILL.md"

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

pass() {
  echo "PASS: $1"
}

[ -f "$skill_md" ] || fail "SKILL.md not found at $skill_md"

# The section runs from its heading to the next level-2 heading.
section="$(awk '
  /^### Early Return After a Push or a Rerun$/ { on = 1; print; next }
  on && /^## / { exit }
  on { print }
' "$skill_md")"
[ -n "$section" ] || fail "missing '### Early Return After a Push or a Rerun' section"
pass "Early Return section present"

grep -q -- '--required' <<<"$section" \
  || fail "Early Return section has no --required case (#4265)"
grep -q -- '--required --json name --jq length' <<<"$section" \
  || fail "--required wait must count required checks with 'gh pr checks <n> --required --json name --jq length' (#4265)"
pass "--required case counts required checks"

grep -q 'mergeStateStatus' <<<"$section" \
  || fail "--required case must name mergeStateStatus as the alternative signal (#4265)"
grep -q 'BLOCKED' <<<"$section" \
  || fail "--required case must say mergeStateStatus leaving BLOCKED (#4265)"
pass "mergeStateStatus/BLOCKED alternative named"

{ grep -q 'MERGED' <<<"$section" && grep -q 'CLOSED' <<<"$section"; } \
  || fail "--required wait loop needs a MERGED/CLOSED terminal-state escape (gh-json-fields.md § Polling a PR)"
# Each wait loop in the section carries a deadline; the --required one makes three.
# shellcheck disable=SC2016  # literal $( ... ) text, matched not expanded
deadlines="$(grep -c 'deadline=\$(( \$(date +%s)' <<<"$section" || true)"
[ "$deadlines" -ge 3 ] \
  || fail "expected a wall-clock deadline in each of the 3 wait loops, found $deadlines"
pass "wait loops bounded by deadline and terminal-state escape"

grep -qi 'not captured' <<<"$section" \
  || fail "the observed early return's output was not captured; the section must say so (#4265)"
pass "unconfirmed-cause hedge present"
