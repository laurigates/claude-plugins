#!/usr/bin/env bash
# shellcheck disable=SC2016  # file-level: fixture bodies deliberately contain literal backticks/`$` in single quotes
# Regression test for scripts/check-subagent-types.sh
#
# The defect this guards (test-analyze, Refs #2174): a skill body named
# `subagent_type` values that resolved to no agent anywhere, so every dispatch
# it instructed failed at "Agent type not found" — invisible to every existing
# structural lint.
#
# Guards:
#   A. the real repo has zero unresolvable subagent_type values (exit 0)
#   B. the exact pre-fix test-analyze routing table is REJECTED, and every one
#      of its 6 stale names is reported by name (guard integrity: a guard that
#      cannot fail on the original defect is not a guard)
#   C. a plugin-qualified value that resolves passes
#   D. a bare-but-resolvable value is a WARN, not an ERROR — and --strict
#      escalates it
#   E. built-in agent types (general-purpose, Explore) are never flagged
#   F. prose mentions / jq field reads / the uppercase shell var are NOT
#      extracted as dispatches (false-positive integrity)
#   G. an exception entry suppresses a value at one path only
#   H. .claude/worktrees/ copies are pruned, not scanned (#1492 parity)
#   J. prose agent mentions (`name` agent, (use name agent)) must resolve;
#      tool names and bare live agents are not flagged
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
checker="$repo_root/scripts/check-subagent-types.sh"

pass_count=0
fail_count=0

assert() {
  if [ "$2" = "true" ]; then
    pass_count=$((pass_count + 1))
  else
    echo "FAIL: $1" >&2
    fail_count=$((fail_count + 1))
  fi
}

contains() { grep -q -- "$2" <<<"$1" && echo true || echo false; }

# make_agent <path> — minimal agent .md so the inventory picks it up.
make_agent() {
  mkdir -p "$(dirname "$1")"
  printf -- '---\nname: %s\nmodel: opus\n---\nFixture agent.\n' "$(basename "$1" .md)" > "$1"
}

# make_skill <path> <body>
make_skill() {
  mkdir -p "$(dirname "$1")"
  printf '%s\n' "$2" > "$1"
}

run() {
  local dir="$1"; shift
  OUT="$(bash "$checker" --project-dir "$dir" "$@" 2>&1)"
  RC=$?
}

# --- TEST A: the real repo is clean ------------------------------------------
echo "=== TEST A: real repo has no unresolvable subagent_type ==="
run "$repo_root"
assert "real repo exits 0" "$([ "$RC" -eq 0 ] && echo true || echo false)"
assert "real repo reports UNRESOLVABLE=0" "$(contains "$OUT" 'UNRESOLVABLE=0')"
assert "real repo scanned some skill files" "$([ "$(contains "$OUT" 'FILES_SCANNED=0')" = "false" ] && echo true || echo false)"

fx_b=""; fx_c=""; fx_d=""; fx_e=""; fx_f=""; fx_g=""; fx_h=""
cleanup() { rm -rf "$fx_b" "$fx_c" "$fx_d" "$fx_e" "$fx_f" "$fx_g" "$fx_h"; }
trap cleanup EXIT

# --- TEST B: the pre-fix routing table is rejected ---------------------------
# Verbatim shape of the defect: the six stale names test-analyze shipped.
echo "=== TEST B: pre-fix test-analyze table is rejected, each stale name named ==="
fx_b="$(mktemp -d)"
[ -n "$fx_b" ] || { echo "mktemp failed" >&2; exit 1; }
make_agent "$fx_b/plugins/agents-plugin/agents/review.md"
make_agent "$fx_b/plugins/agents-plugin/agents/security-audit.md"
make_agent "$fx_b/plugins/agents-plugin/agents/debug.md"
make_agent "$fx_b/plugins/agents-plugin/agents/refactor.md"
make_agent "$fx_b/plugins/agents-plugin/agents/test.md"
make_agent "$fx_b/plugins/agents-plugin/agents/ci.md"
make_agent "$fx_b/plugins/agents-plugin/agents/docs.md"
make_skill "$fx_b/plugins/testing-plugin/skills/test-analyze/SKILL.md" '# Test Analysis

- Accessibility → Use `Task` tool with `subagent_type: code-review`
- Security → Use `Task` tool with `subagent_type: security-audit`
- Performance → Use `Task` tool with `subagent_type: system-debugging`
- Code quality → Use `Task` tool with `subagent_type: code-refactoring`
- Flaky tests → Use `Task` tool with `subagent_type: test-architecture`
- CI/CD → Use `Task` tool with `subagent_type: cicd-pipelines`
- Docs → Use `Task` tool with `subagent_type: documentation`'
run "$fx_b"
assert "pre-fix table exits 1" "$([ "$RC" -eq 1 ] && echo true || echo false)"
assert "pre-fix table reports UNRESOLVABLE=6" "$(contains "$OUT" 'UNRESOLVABLE=6')"
for stale in code-review system-debugging code-refactoring test-architecture cicd-pipelines documentation; do
  assert "pre-fix table names stale value $stale" "$(contains "$OUT" "VALUE=$stale")"
done
# security-audit is the one of the seven that did resolve as a bare name.
assert "pre-fix table treats security-audit as WARN, not ERROR" \
  "$(contains "$OUT" 'TYPE=unqualified_subagent_type FILE=plugins/testing-plugin/skills/test-analyze/SKILL.md VALUE=security-audit')"

contract="$repo_root/scripts/check-structured-output-contract.sh"
# assert_contract <label> <output>: block satisfies the structured-output contract (#2760).
assert_contract() {
  assert "$1" "$(printf '%s\n' "$2" | bash "$contract" --validate - >/dev/null 2>&1 && echo true || echo false)"
}
assert "pre-fix table REASON= names the first error finding" \
  "$(contains "$OUT" 'REASON=unresolvable_subagent_type: plugins/testing-plugin/skills/test-analyze/SKILL.md names code-review (+6 more)')"
assert_contract "pre-fix (ERROR) output satisfies the structured-output contract" "$OUT"

# --- TEST C: qualified values resolve ----------------------------------------
echo "=== TEST C: plugin-qualified values pass ==="
fx_c="$(mktemp -d)"
[ -n "$fx_c" ] || { echo "mktemp failed" >&2; exit 1; }
make_agent "$fx_c/plugins/agents-plugin/agents/review.md"
make_agent "$fx_c/plugins/agents-plugin/agents/docs.md"
make_skill "$fx_c/plugins/demo-plugin/skills/thing/SKILL.md" '# Thing

| Category | Dispatch |
|---|---|
| Review | `subagent_type: agents-plugin:review` |
| Docs | `subagent_type: agents-plugin:docs` |'
run "$fx_c"
assert "qualified fixture exits 0" "$([ "$RC" -eq 0 ] && echo true || echo false)"
assert "qualified fixture is STATUS=OK" "$(contains "$OUT" 'STATUS=OK')"
assert "qualified fixture checked 2 refs" "$(contains "$OUT" 'REFS_CHECKED=2')"
assert "qualified fixture (OK) carries no REASON=" "$([ "$(contains "$OUT" 'REASON=')" = "false" ] && echo true || echo false)"
assert_contract "qualified (OK) output satisfies the structured-output contract" "$OUT"

# --- TEST D: bare-but-resolvable is WARN; --strict escalates -----------------
echo "=== TEST D: bare-but-resolvable is WARN, escalated by --strict ==="
fx_d="$(mktemp -d)"
[ -n "$fx_d" ] || { echo "mktemp failed" >&2; exit 1; }
make_agent "$fx_d/plugins/agents-plugin/agents/review.md"
make_skill "$fx_d/plugins/demo-plugin/skills/thing/SKILL.md" 'Use `subagent_type: review` here.'
run "$fx_d"
assert "bare resolvable exits 0 by default" "$([ "$RC" -eq 0 ] && echo true || echo false)"
assert "bare resolvable is STATUS=WARN" "$(contains "$OUT" 'STATUS=WARN')"
assert "bare resolvable suggests the qualified form" "$(contains "$OUT" 'FIX=agents-plugin:review')"
assert "bare resolvable REASON= names the WARN finding" \
  "$(contains "$OUT" 'REASON=unqualified_subagent_type: plugins/demo-plugin/skills/thing/SKILL.md names review')"
assert_contract "bare resolvable (WARN) output satisfies the structured-output contract" "$OUT"
run "$fx_d" --strict
assert "bare resolvable exits 1 under --strict" "$([ "$RC" -eq 1 ] && echo true || echo false)"

# --- TEST E: built-ins are never flagged -------------------------------------
echo "=== TEST E: built-in agent types pass ==="
fx_e="$(mktemp -d)"
[ -n "$fx_e" ] || { echo "mktemp failed" >&2; exit 1; }
make_agent "$fx_e/plugins/agents-plugin/agents/review.md"
make_skill "$fx_e/plugins/demo-plugin/skills/thing/SKILL.md" 'Task({subagent_type: "general-purpose"}) and "subagent_type": "Explore",'
run "$fx_e"
assert "built-ins exit 0" "$([ "$RC" -eq 0 ] && echo true || echo false)"
assert "built-ins are STATUS=OK" "$(contains "$OUT" 'STATUS=OK')"
assert "built-ins were counted as refs" "$(contains "$OUT" 'REFS_CHECKED=2')"

# --- TEST F: non-dispatch mentions are not extracted -------------------------
echo "=== TEST F: prose / jq / shell-var mentions are not dispatches ==="
fx_f="$(mktemp -d)"
[ -n "$fx_f" ] || { echo "mktemp failed" >&2; exit 1; }
make_agent "$fx_f/plugins/agents-plugin/agents/review.md"
make_skill "$fx_f/plugins/demo-plugin/skills/thing/SKILL.md" 'Invocations are keyed by `subagent_type`.
Event fields include `subagent_type`/`subagent_prompt` for SubagentStart.
SUBAGENT_TYPE=$(echo "$INPUT" | jq -r '"'"'.subagent_type // empty'"'"')'
run "$fx_f"
assert "non-dispatch mentions exit 0" "$([ "$RC" -eq 0 ] && echo true || echo false)"
assert "non-dispatch mentions extract nothing" "$(contains "$OUT" 'REFS_CHECKED=0')"

# --- TEST G: exceptions are path-scoped --------------------------------------
echo "=== TEST G: an exception suppresses one path only ==="
fx_g="$(mktemp -d)"
[ -n "$fx_g" ] || { echo "mktemp failed" >&2; exit 1; }
make_agent "$fx_g/plugins/agents-plugin/agents/review.md"
make_skill "$fx_g/plugins/demo-plugin/skills/doc-example/SKILL.md" 'subagent_type: "third-party-agent"'
make_skill "$fx_g/plugins/demo-plugin/skills/real/SKILL.md" 'subagent_type: "third-party-agent"'
OUT="$(CHECK_SUBAGENT_TYPE_EXCEPTIONS='plugins/demo-plugin/skills/doc-example/SKILL.md|third-party-agent' \
  bash "$checker" --project-dir "$fx_g" 2>&1)"
RC=$?
assert "exception fixture still fails on the un-excepted path" "$([ "$RC" -eq 1 ] && echo true || echo false)"
assert "exception fixture reports exactly 1 unresolvable" "$(contains "$OUT" 'UNRESOLVABLE=1')"
assert "exception fixture names the un-excepted file" "$(contains "$OUT" 'FILE=plugins/demo-plugin/skills/real/SKILL.md')"
assert "exception fixture does not name the excepted file" \
  "$([ "$(contains "$OUT" 'FILE=plugins/demo-plugin/skills/doc-example/SKILL.md')" = "false" ] && echo true || echo false)"

# --- TEST H: worktree copies are pruned (#1492 parity) -----------------------
echo "=== TEST H: .claude/worktrees/ copies are pruned, not scanned ==="
fx_h="$(mktemp -d)"
[ -n "$fx_h" ] || { echo "mktemp failed" >&2; exit 1; }
make_agent "$fx_h/plugins/agents-plugin/agents/review.md"
make_skill "$fx_h/plugins/demo-plugin/skills/thing/SKILL.md" 'subagent_type: agents-plugin:review'
# A worktree copy nested inside a plugin dir carrying a broken value.
make_skill "$fx_h/plugins/demo-plugin/.claude/worktrees/agent-deadbeef/skills/leak/SKILL.md" 'subagent_type: ghost-agent'
run "$fx_h"
assert "worktree fixture exits 0 (copy pruned)" "$([ "$RC" -eq 0 ] && echo true || echo false)"
assert "worktree fixture scanned only the real skill" "$(contains "$OUT" 'FILES_SCANNED=1')"
assert "no .claude/worktrees/ path leaks into output" \
  "$([ "$(contains "$OUT" '.claude/worktrees/')" = "false" ] && echo true || echo false)"

# --- TEST I: workflow agentType literals resolve (#3047 review) --------------
echo "=== TEST I: a bundled workflow's agentType literal must resolve ==="
fx_i="$(mktemp -d)"
[ -n "$fx_i" ] || { echo "mktemp failed" >&2; exit 1; }
trap 'cleanup; rm -rf "$fx_i"' EXIT
make_agent "$fx_i/plugins/agents-plugin/agents/lean-reader.md"
make_skill "$fx_i/plugins/demo-plugin/skills/thing/workflows/thing.workflow.js" "const a = await agent(p, { label: 'parse', agentType: 'agents-plugin:lean-reader', effort: 'low' })
const b = await agent(p, { label: 'gone', agentType: \"agents-plugin:renamed-reader\" })
const c = await agent(p, { label: 'dyn', agentType: g.at })"
run "$fx_i"
assert "workflow fixture exits 1 on the unresolvable agentType" "$([ "$RC" -eq 1 ] && echo true || echo false)"
assert "workflow fixture reports exactly 1 unresolvable" "$(contains "$OUT" 'UNRESOLVABLE=1')"
assert "workflow fixture names the renamed agent" \
  "$(contains "$OUT" 'FILE=plugins/demo-plugin/skills/thing/workflows/thing.workflow.js VALUE=agents-plugin:renamed-reader')"
assert "workflow fixture checks the two literals, not the computed g.at" "$(contains "$OUT" 'REFS_CHECKED=2')"

# --- TEST J: prose agent mentions must resolve (test pyramid audit) ----------
# The pre-fix test-consult / test-tier-selection / configure-* lines: prose that
# routes the reader to an agent ADR-0009 deleted. No subagent_type, so TEST B's
# extraction never saw them.
echo "=== TEST J: prose agent mentions resolve; tool names and bare live agents pass ==="
fx_j="$(mktemp -d)"
[ -n "$fx_j" ] || { echo "mktemp failed" >&2; exit 1; }
trap 'cleanup; rm -rf "$fx_i" "$fx_j"' EXIT
make_agent "$fx_j/plugins/agents-plugin/agents/test.md"
make_agent "$fx_j/plugins/agents-plugin/agents/debug.md"
make_agent "$fx_j/plugins/testing-plugin/agents/test-runner.md"
make_skill "$fx_j/plugins/testing-plugin/skills/test-tier-selection/SKILL.md" '**Consult `test-architecture` agent when:**
**Consult `test-runner` agent when:**
Use the `Task` tool, or the `Agent` subagent, or `agents-plugin:debug` agent.'
make_skill "$fx_j/plugins/configure-plugin/skills/configure-ux-testing/SKILL.md" '| E2E | Debugging a failing test (use system-debugging agent) |
| API | Reviewing design (code-review agent) |
| Cov | Analyzing failures (test-runner agent) |'
run "$fx_j"
assert "prose fixture exits 1" "$([ "$RC" -eq 1 ] && echo true || echo false)"
assert "prose fixture reports UNRESOLVABLE=3" "$(contains "$OUT" 'UNRESOLVABLE=3')"
for stale in test-architecture system-debugging code-review; do
  assert "prose fixture names stale mention $stale" "$(contains "$OUT" "TYPE=unresolvable_agent_mention FILE=.* VALUE=$stale")"
done
assert "bare live agent in prose is not a WARN" "$(contains "$OUT" 'UNQUALIFIED=0')"
assert "tool names Task/Agent are not checked" \
  "$([ "$(contains "$OUT" 'VALUE=Task')" = "false" ] && [ "$(contains "$OUT" 'VALUE=Agent')" = "false" ] && echo true || echo false)"
run "$fx_j" --strict
assert "prose fixture still exits 1 under --strict" "$([ "$RC" -eq 1 ] && echo true || echo false)"

# --- Summary -----------------------------------------------------------------
echo ""
echo "Passed: $pass_count  Failed: $fail_count"
[ "$fail_count" -eq 0 ]
