#!/usr/bin/env bash
# Regression test for scripts/check-agent-failure-contract.sh — the #1601
# completion-manifest invariant specifically.
#
# Issue #1601: a refactor subagent assigned a large CLOSED LIST of mechanical
# deletions stops early but returns a plausible (often truncated) self-report,
# so the under-delivery is invisible unless the orchestrator re-runs the
# authoritative checker. The fix adds a Completion Manifest requirement +
# batch-size cap to plugins/agents-plugin/agents/refactor.md and #1601 / manifest
# language to parallel-agent-dispatch SKILL.md + REFERENCE.md. This test guards
# that those semantic markers survive future bulk edits.
#
# Guards:
#   A. the real repo passes (exit 0) — every marker present in the live files
#   B. a faithful fixture copy passes (exit 0)
#   C. refactor.md missing the "Completion Manifest" section → exit 1
#   D. refactor.md missing the "#1601" reference → exit 1
#   E. parallel-agent-dispatch SKILL.md missing "#1601" → exit 1
#   F. references/brief-templates.md missing "Completion manifest" → exit 1
#   G. parallel-agent-dispatch SKILL.md missing the #1868 resume-hazard caveat → exit 1
#   H. parallel-agent-dispatch SKILL.md missing "#1868" → exit 1
#   I. parallel-agent-dispatch SKILL.md missing "idle_notification" → exit 1
#   J. parallel-agent-dispatch SKILL.md missing "#2039" → exit 1
#   K. references/failure-recovery.md missing the #1424 "9:1" threshold → exit 1
#   L. references/worktree-hazards.md missing "Nested-repo worktree isolation" → exit 1
#   M. REFERENCE.md index no longer links references/failure-recovery.md → exit 1
#   N. references/worktree-hazards.md missing "may resolve to a LOCAL worktree" → exit 1
#   O. references/failure-recovery.md missing the local-worktree audit section → exit 1
#   P. parallel-agent-dispatch SKILL.md missing "#2447" → exit 1
#   Q. references/worktree-hazards.md missing the draft-PR-early mitigation → exit 1
#   R. parallel-agent-dispatch SKILL.md missing the "worktreePath" tell → exit 1
#   S. references/worktree-hazards.md missing "Workflow agents are unreachable" → exit 1
#   T. references/worktree-hazards.md missing the completion-notification gate → exit 1
#   U. agent-development.md missing "is a skill field, not an agent field" → exit 1
#   V. agent-development.md missing the no-parent-history statement → exit 1
#   W. agent-development.md regaining the retired "sees parent history" claim → exit 1
#   X. agent-development.md regaining the retired `context` field-table row → exit 1
#   Y. custom-agent-definitions SKILL.md regaining the `context` mode row → exit 1
#   Z1. references/brief-templates.md missing the **Budget** clause → exit 1
#   Z2. references/brief-templates.md missing "do not merge" stage authority → exit 1
#   Z3. parallel-agent-dispatch SKILL.md missing "Scope authority per stage" → exit 1
#   Z4. references/worktree-hazards.md missing "## Draft status" → exit 1
#   Z5. parallel-agent-dispatch SKILL.md missing "## Draft status" → exit 1
#
# Draft-status closing step: a draft PR with no `## Draft status` section is
# never marked ready by the PR sweep. Guards Z4/Z5 keep the closing step in the
# reference that owns it and the partial-blocker outcome in SKILL.md.
#
# Issue #2818: the refactor-brief template's **Budget** clause is the only
# per-agent context bound a copied brief carries (no frontmatter field caps a
# subagent's context). Guard Z1 keeps it from being silently dropped.
#
# Issue #2902: merge authorization in a shared constraints block let build-stage
# agents merge before review. Guards Z2/Z3 keep the per-stage prohibition in
# the reference that owns the rationale and the SKILL.md bullet that points at it.
#
# Issue #1868: Workflow({resumeFromRunId}) re-runs an already-succeeded
# isolation:"worktree" agent instead of returning its cached result, re-firing
# its outward side effects (a duplicate PR). Guards G/H keep the documented
# caveat from being silently dropped by a future bulk edit.
#
# Issue #2039: an implementer agent completes its work, then goes idle emitting
# only an idle_notification — the final report never reaches the orchestrator
# (communication loss, not work loss; recovery is SendMessage-to-resend, never
# respawn). Guards I/J keep the "Idle without report" variant documented.
#
# Issue #2143: parallel-agent-dispatch's supporting material was split from one
# REFERENCE.md into references/*.md by consumer path, and REFERENCE.md became a
# thin index. The markers the checker pins therefore live in specific reference
# files now. Guards K/L prove the checker actually reads those files (a split
# that silently stopped asserting them would still exit 0 without these), and
# guard M proves the index is required to keep linking them — a reference file
# nothing links to is unreachable from the skill even though it still exists.
#
# Issue #2447: a dispatch made with isolation:"remote" can resolve to a LOCAL
# git worktree with nothing in the tool result saying so, and a recovery audit
# that checks only the remote then reports intact-but-unpushed work as lost.
# Guards N–R keep each half of the fix pinned to the file that owns it: the
# mode-detection statement and the draft-PR-early mitigation in
# references/worktree-hazards.md, the local-worktree recovery audit in
# references/failure-recovery.md, and the pointer + tells in SKILL.md.
#
# Issue #2614: a Workflow-spawned agent is NOT SendMessage-addressable even
# after the run completes (so every "resume the original agent" remedy has no
# route there), and a run completing with ZERO errors still leaves one worktree
# per changed agent pinning its branch. Guards S/T keep both halves pinned to
# references/worktree-hazards.md — S the unreachability statement, T the
# completion-notification gate that makes the non-force cleanup safe and
# distinguishes it from the interrupted-run --force removal.
#
# Issue #2646: agent-development.md described agent-frontmatter `context: fork`
# as isolation ("the agent sees parent history") in one place and as
# inheritance ("a named plugin agent without context: fork starts cold") in
# another. `context` is a SKILL field; on an agent it is undocumented and was
# measured inert, and inheritance belongs to the runtime `fork` subagent type.
# Guards U/V pin the corrected statements. W/X/Y are the inverse half: they
# APPEND a retired sentence to an otherwise-correct fixture, so a presence-only
# checker (which every pin before #2646 was) would still exit 0 — only the
# forbid_marker pins turn them red.
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
checker="$repo_root/scripts/check-agent-failure-contract.sh"

pass_count=0
fail_count=0

assert() {
  # assert <description> <condition-result-string "true"/"false">
  if [ "$2" = "true" ]; then
    pass_count=$((pass_count + 1))
  else
    echo "FAIL: $1" >&2
    fail_count=$((fail_count + 1))
  fi
}

# build_fixture <dest-root> — copy the four contract files + the checker into a
# self-contained fixture tree that the checker can run against (it cds to its
# own parent and resolves the target files relative to there).
build_fixture() {
  local root="$1"
  mkdir -p "$root/scripts"
  cp "$checker" "$root/scripts/check-agent-failure-contract.sh"
  mkdir -p "$root/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch"
  mkdir -p "$root/plugins/agent-patterns-plugin/skills/custom-agent-definitions"
  mkdir -p "$root/plugins/agents-plugin/agents"
  cp "$repo_root/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/SKILL.md" \
     "$root/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/SKILL.md"
  cp "$repo_root/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/REFERENCE.md" \
     "$root/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/REFERENCE.md"
  # references/*.md (#2143) — the split supporting material the checker pins.
  mkdir -p "$root/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/references"
  cp "$repo_root/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/references/"*.md \
     "$root/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/references/"
  cp "$repo_root/plugins/agent-patterns-plugin/skills/custom-agent-definitions/SKILL.md" \
     "$root/plugins/agent-patterns-plugin/skills/custom-agent-definitions/SKILL.md"
  cp "$repo_root/plugins/agents-plugin/agents/refactor.md" \
     "$root/plugins/agents-plugin/agents/refactor.md"
  # agent-development.md (#2646) — the rule the context-field pins read.
  mkdir -p "$root/.claude/rules"
  cp "$repo_root/.claude/rules/agent-development.md" \
     "$root/.claude/rules/agent-development.md"
}

# append_line <file> <text> — add a line to the end of a fixture file. Used to
# re-introduce a retired claim beside the corrected text (guards W/X/Y).
append_line() {
  printf '%s\n' "$2" >> "$1"
}

# strip_marker <file> <fixed-string> — rewrite the file with every line
# containing the literal needle removed.
strip_marker() {
  local file="$1" needle="$2" tmp
  tmp="$(mktemp)"
  grep -vF -- "$needle" "$file" > "$tmp"
  mv "$tmp" "$file"
}

run_fixture() {
  # run_fixture <root> — run the fixture checker, echo its exit code.
  bash "$1/scripts/check-agent-failure-contract.sh" >/dev/null 2>&1
  echo "$?"
}

# --- Guard A: real repo passes ---
bash "$checker" >/dev/null 2>&1
real_rc=$?
assert "A: real repo passes the contract check (exit 0)" \
  "$([ "$real_rc" -eq 0 ] && echo true || echo false)"

# --- Guard B: faithful fixture passes ---
fx_b="$(mktemp -d)"
build_fixture "$fx_b"
assert "B: faithful fixture copy passes (exit 0)" \
  "$([ "$(run_fixture "$fx_b")" -eq 0 ] && echo true || echo false)"
rm -rf "$fx_b"

# --- Guard C: refactor.md missing Completion Manifest section ---
fx_c="$(mktemp -d)"
build_fixture "$fx_c"
strip_marker "$fx_c/plugins/agents-plugin/agents/refactor.md" "Completion Manifest"
assert "C: missing Completion Manifest section fails (exit 1)" \
  "$([ "$(run_fixture "$fx_c")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_c"

# --- Guard D: refactor.md missing #1601 reference ---
fx_d="$(mktemp -d)"
build_fixture "$fx_d"
strip_marker "$fx_d/plugins/agents-plugin/agents/refactor.md" "#1601"
assert "D: refactor.md missing #1601 fails (exit 1)" \
  "$([ "$(run_fixture "$fx_d")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_d"

# --- Guard E: SKILL.md missing #1601 ---
fx_e="$(mktemp -d)"
build_fixture "$fx_e"
strip_marker "$fx_e/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/SKILL.md" "#1601"
assert "E: dispatch SKILL.md missing #1601 fails (exit 1)" \
  "$([ "$(run_fixture "$fx_e")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_e"

# --- Guard F: references/brief-templates.md missing the manifest line ---
fx_f="$(mktemp -d)"
build_fixture "$fx_f"
strip_marker "$fx_f/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/references/brief-templates.md" "Completion manifest"
assert "F: brief-templates.md missing 'Completion manifest' fails (exit 1)" \
  "$([ "$(run_fixture "$fx_f")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_f"

# --- Guard G: SKILL.md missing the #1868 resumeFromRunId re-run caveat ---
# Issue #1868: Workflow({resumeFromRunId}) re-runs succeeded worktree agents,
# opening duplicate PRs. Strip the caveat heading phrase and confirm the check
# fails, so a bulk edit can't silently drop the resume-hazard documentation.
fx_g="$(mktemp -d)"
build_fixture "$fx_g"
strip_marker "$fx_g/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/SKILL.md" "re-runs succeeded worktree agents"
assert "G: dispatch SKILL.md missing the #1868 caveat heading fails (exit 1)" \
  "$([ "$(run_fixture "$fx_g")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_g"

# --- Guard H: SKILL.md missing the #1868 issue reference ---
fx_h="$(mktemp -d)"
build_fixture "$fx_h"
strip_marker "$fx_h/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/SKILL.md" "#1868"
assert "H: dispatch SKILL.md missing #1868 fails (exit 1)" \
  "$([ "$(run_fixture "$fx_h")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_h"

# --- Guard I: SKILL.md missing the #2039 idle_notification signal name ---
# Issue #2039: an agent completes its work then goes idle with only an
# idle_notification — the report never arrives. Strip the signal name and
# confirm the check fails, so a bulk edit can't silently drop the variant.
fx_i="$(mktemp -d)"
build_fixture "$fx_i"
strip_marker "$fx_i/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/SKILL.md" "idle_notification"
assert "I: dispatch SKILL.md missing idle_notification fails (exit 1)" \
  "$([ "$(run_fixture "$fx_i")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_i"

# --- Guard J: SKILL.md missing the #2039 issue reference ---
fx_j="$(mktemp -d)"
build_fixture "$fx_j"
strip_marker "$fx_j/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/SKILL.md" "#2039"
assert "J: dispatch SKILL.md missing #2039 fails (exit 1)" \
  "$([ "$(run_fixture "$fx_j")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_j"

# --- Guard K: references/failure-recovery.md missing the #1424 kill threshold ---
# The quantitative hook-thrashing heuristic moved out of REFERENCE.md into the
# failure-recovery reference (#2143). Strip the ratio and confirm the checker
# still reads that file — otherwise the split would have silently disarmed it.
fx_k="$(mktemp -d)"
build_fixture "$fx_k"
strip_marker "$fx_k/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/references/failure-recovery.md" "9:1"
assert "K: failure-recovery.md missing the 9:1 threshold fails (exit 1)" \
  "$([ "$(run_fixture "$fx_k")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_k"

# --- Guard L: references/worktree-hazards.md missing the #1838 section ---
fx_l="$(mktemp -d)"
build_fixture "$fx_l"
strip_marker "$fx_l/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/references/worktree-hazards.md" "Nested-repo worktree isolation"
assert "L: worktree-hazards.md missing the nested-repo section fails (exit 1)" \
  "$([ "$(run_fixture "$fx_l")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_l"

# --- Guard M: REFERENCE.md index no longer links a reference file ---
# A reference file nothing links to is unreachable from the skill even though it
# still exists on disk — the failure mode a thin index introduces.
fx_m="$(mktemp -d)"
build_fixture "$fx_m"
strip_marker "$fx_m/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/REFERENCE.md" "references/failure-recovery.md"
assert "M: REFERENCE.md index dropping a references/ link fails (exit 1)" \
  "$([ "$(run_fixture "$fx_m")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_m"

# --- Guard N: worktree-hazards.md missing the remote-may-be-local statement ---
# Issue #2447: isolation:"remote" can resolve to an ordinary local worktree and
# the tool result never says so. Strip the statement and confirm the checker
# fails, so a bulk edit can't silently drop the mode-detection guidance.
fx_n="$(mktemp -d)"
build_fixture "$fx_n"
strip_marker "$fx_n/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/references/worktree-hazards.md" "may resolve to a LOCAL worktree"
assert "N: worktree-hazards.md missing the remote-may-be-local statement fails (exit 1)" \
  "$([ "$(run_fixture "$fx_n")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_n"

# --- Guard O: failure-recovery.md missing the local-worktree audit section ---
# The recovery half: an empty remote is evidence about the PUSH, not the WORK.
# Without this section the documented protocol is remote-only again.
fx_o="$(mktemp -d)"
build_fixture "$fx_o"
strip_marker "$fx_o/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/references/failure-recovery.md" "Audit local worktrees alongside the remote"
assert "O: failure-recovery.md missing the local-worktree audit section fails (exit 1)" \
  "$([ "$(run_fixture "$fx_o")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_o"

# --- Guard P: SKILL.md missing the #2447 issue reference ---
fx_p="$(mktemp -d)"
build_fixture "$fx_p"
strip_marker "$fx_p/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/SKILL.md" "#2447"
assert "P: dispatch SKILL.md missing #2447 fails (exit 1)" \
  "$([ "$(run_fixture "$fx_p")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_p"

# --- Guard Q: worktree-hazards.md missing the draft-PR-early mitigation ---
# The mitigation that actually worked: commit/push/open a draft PR BEFORE the
# bulk of the work, then push after each commit, so the remote mirrors the work.
fx_q="$(mktemp -d)"
build_fixture "$fx_q"
strip_marker "$fx_q/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/references/worktree-hazards.md" "draft PR before the bulk of the work"
assert "Q: worktree-hazards.md missing the draft-PR-early mitigation fails (exit 1)" \
  "$([ "$(run_fixture "$fx_q")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_q"

# --- Guard R: SKILL.md missing the worktreePath tell ---
fx_r="$(mktemp -d)"
build_fixture "$fx_r"
strip_marker "$fx_r/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/SKILL.md" "worktreePath"
assert "R: dispatch SKILL.md missing the worktreePath tell fails (exit 1)" \
  "$([ "$(run_fixture "$fx_r")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_r"

# --- Guard S: worktree-hazards.md missing the Workflow-unreachability statement ---
# Issue #2614: a Workflow-spawned agent has no SendMessage target, so the #1546
# "resume the original agent" remedy does not transfer. Strip the statement and
# confirm the checker fails, so a bulk edit can't silently drop it.
fx_s="$(mktemp -d)"
build_fixture "$fx_s"
strip_marker "$fx_s/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/references/worktree-hazards.md" "Workflow agents are unreachable"
assert "S: worktree-hazards.md missing the Workflow-unreachability statement fails (exit 1)" \
  "$([ "$(run_fixture "$fx_s")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_s"

# --- Guard T: worktree-hazards.md missing the completion-notification gate ---
# The safety half of the #2614 remedy: removal is gated on the run's completion
# notification (never on PR state) and is never --force. Losing this line turns
# the documented cleanup into the unscoped sweep agent-coworker-detection.md
# exists to forbid.
fx_t="$(mktemp -d)"
build_fixture "$fx_t"
strip_marker "$fx_t/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/references/worktree-hazards.md" "gated on the run's completion notification"
assert "T: worktree-hazards.md missing the completion-notification gate fails (exit 1)" \
  "$([ "$(run_fixture "$fx_t")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_t"

# --- Guard U: agent-development.md missing the skill-field distinction ---
# Issue #2646: the rule must say `context:` is a skill field, not an agent
# field — the fact both contradictory passages got wrong.
fx_u="$(mktemp -d)"
build_fixture "$fx_u"
strip_marker "$fx_u/.claude/rules/agent-development.md" "is a skill field, not an agent field"
assert "U: agent-development.md missing the skill-field distinction fails (exit 1)" \
  "$([ "$(run_fixture "$fx_u")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_u"

# --- Guard V: agent-development.md missing the no-parent-history statement ---
fx_v="$(mktemp -d)"
build_fixture "$fx_v"
strip_marker "$fx_v/.claude/rules/agent-development.md" "does not see the parent's conversation history"
assert "V: agent-development.md missing the no-parent-history statement fails (exit 1)" \
  "$([ "$(run_fixture "$fx_v")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_v"

# --- Guard W: agent-development.md regaining the retired isolation claim ---
# The verbatim pre-#2646 sentence, appended beside the corrected text. A
# presence-only checker passes this fixture; forbid_marker must not.
fx_w="$(mktemp -d)"
build_fixture "$fx_w"
append_line "$fx_w/.claude/rules/agent-development.md" \
  "Creates an independent context copy. The agent sees parent history but its changes don't affect the parent session."
assert "W: agent-development.md regaining 'sees parent history' fails (exit 1)" \
  "$([ "$(run_fixture "$fx_w")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_w"

# --- Guard X: agent-development.md regaining the `context` field-table row ---
fx_x="$(mktemp -d)"
build_fixture "$fx_x"
# shellcheck disable=SC2016  # literal markdown backticks, not command substitution
append_line "$fx_x/.claude/rules/agent-development.md" \
  '| `context` | string | No | `fork` for isolated context (default: shared) |'
assert "X: agent-development.md regaining the context field-table row fails (exit 1)" \
  "$([ "$(run_fixture "$fx_x")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_x"

# --- Guard Y: custom-agent-definitions SKILL.md regaining the context-mode row ---
fx_y="$(mktemp -d)"
build_fixture "$fx_y"
# shellcheck disable=SC2016  # literal markdown backticks, not command substitution
append_line "$fx_y/plugins/agent-patterns-plugin/skills/custom-agent-definitions/SKILL.md" \
  '| `context` | string | Context mode: `fork` or default |'
assert "Y: custom-agent-definitions SKILL.md regaining the context-mode row fails (exit 1)" \
  "$([ "$(run_fixture "$fx_y")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_y"

# --- Guard Z1: brief-templates.md missing the **Budget** clause (#2818) ---
fx_z1="$(mktemp -d)"
build_fixture "$fx_z1"
strip_marker "$fx_z1/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/references/brief-templates.md" "**Budget**: finish well within your context window"
assert "Z1: brief-templates.md missing the Budget clause fails (exit 1)" \
  "$([ "$(run_fixture "$fx_z1")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_z1"

# --- Guard Z2: brief-templates.md missing the per-stage "do not merge" (#2902) ---
fx_z2="$(mktemp -d)"
build_fixture "$fx_z2"
strip_marker "$fx_z2/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/references/brief-templates.md" "stop at PR opened; do not merge"
assert "Z2: brief-templates.md missing the stage-authority prohibition fails (exit 1)" \
  "$([ "$(run_fixture "$fx_z2")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_z2"

# --- Guard Z3: SKILL.md missing the "Scope authority per stage" bullet (#2902) ---
fx_z3="$(mktemp -d)"
build_fixture "$fx_z3"
strip_marker "$fx_z3/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/SKILL.md" "Scope authority per stage"
assert "Z3: dispatch SKILL.md missing the per-stage authority bullet fails (exit 1)" \
  "$([ "$(run_fixture "$fx_z3")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_z3"

# --- Guard Z4: worktree-hazards.md missing the draft-status closing step ---
fx_z4="$(mktemp -d)"
build_fixture "$fx_z4"
strip_marker "$fx_z4/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/references/worktree-hazards.md" "## Draft status"
assert "Z4: worktree-hazards.md missing the draft-status closing step fails (exit 1)" \
  "$([ "$(run_fixture "$fx_z4")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_z4"

# --- Guard Z5: SKILL.md missing the draft-status requirement ---
fx_z5="$(mktemp -d)"
build_fixture "$fx_z5"
strip_marker "$fx_z5/plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/SKILL.md" "## Draft status"
assert "Z5: dispatch SKILL.md missing the draft-status requirement fails (exit 1)" \
  "$([ "$(run_fixture "$fx_z5")" -eq 1 ] && echo true || echo false)"
rm -rf "$fx_z5"

echo "check-agent-failure-contract (#1601/#1868/#2039/#2143/#2447/#2614/#2646/#2818/#2902): ${pass_count} passed, ${fail_count} failed"
[ "$fail_count" -eq 0 ]
