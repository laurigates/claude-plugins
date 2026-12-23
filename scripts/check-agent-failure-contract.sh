#!/usr/bin/env bash
# Verify the agent-patterns-plugin dispatch skills still carry the
# "loud-failure contract" — the semantic invariant that a dispatched agent
# must never surrender with a one-word final message (`Terminal.`/`Done.`).
#
# Background: issue #1422 documented dispatched worktree-isolated agents
# returning one-word summaries (e.g. "Terminal.") on failure after 50–200
# tool calls — no PR URL, no error explanation, no list of what's blocked.
# A one-word summary is indistinguishable from success to the orchestrator,
# so the harness cleans up the worktree and the work is lost. The fix is a
# loud-failure contract baked into the dispatch-prompt guidance; this check
# keeps a future bulk edit from silently "tightening" that contract away.
#
# This is a SEMANTIC gate (per .claude/rules/regression-testing.md): it asks
# whether the artefact still carries the intent it was designed for, not just
# whether it parses.
#
# What counts as compliant for each target skill:
#   parallel-agent-dispatch/SKILL.md
#     - contains the literal heading text "Loud-failure contract"
#     - cites the banned bare-surrender example "Terminal."
#     - references issue #1422
#     - references issue #1480 with the absolute-path git idiom
#       (`git -C "$WORKTREE"`) that defends against cwd-reset leaks
#   custom-agent-definitions/SKILL.md
#     - references issue #1422 (the cross-reference to the contract)
#     - does NOT describe `context: fork` as an agent context mode (#2646)
#   .claude/rules/agent-development.md (#2646)
#     - states that `context:` is a skill field, not an agent field
#     - states that a named agent does not see the parent's conversation history
#     - does NOT carry the retired "sees parent history" claim or the
#       `context` agent field-table row
#
# Supporting material for parallel-agent-dispatch lives in references/*.md
# (issue #2143 — multi-file progressive disclosure, split by the path that needs
# the detail). REFERENCE.md is a thin index over those files, so the markers
# below are asserted against the specific reference file that owns each one, and
# the index itself is asserted to still link every reference file. A split that
# moves a pinned marker without updating this script breaks the build; that is
# the point.
#
# Usage:
#   bash scripts/check-agent-failure-contract.sh
#
# Exit codes:
#   0 - both skills carry the contract markers
#   1 - one or more markers missing

set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

dispatch_skill="plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/SKILL.md"
agentdef_skill="plugins/agent-patterns-plugin/skills/custom-agent-definitions/SKILL.md"
agent_dev_rule=".claude/rules/agent-development.md"

# parallel-agent-dispatch's supporting material, split by consumer path (#2143).
dispatch_refs="plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/references"
reference_index="plugins/agent-patterns-plugin/skills/parallel-agent-dispatch/REFERENCE.md"
brief_templates_md="$dispatch_refs/brief-templates.md"
failure_recovery_md="$dispatch_refs/failure-recovery.md"
worktree_hazards_md="$dispatch_refs/worktree-hazards.md"

errors=0

require_marker() {
  # require_marker <file> <fixed-string> <human description>
  local file="$1" needle="$2" desc="$3"
  if [ ! -f "$file" ]; then
    echo "ERROR: $file not found"
    errors=$((errors + 1))
    return
  fi
  if ! grep -qF -- "$needle" "$file"; then
    echo "ERROR: $file is missing the loud-failure contract marker: $desc"
    echo "       expected to find: $needle"
    errors=$((errors + 1))
  fi
}

forbid_marker() {
  # forbid_marker <file> <fixed-string> <human description>
  # The inverse pin: a retired, factually wrong claim must not come back. A
  # presence-only pin cannot catch a bulk edit that restores the old sentence
  # beside the corrected one (#2646).
  local file="$1" needle="$2" desc="$3"
  if [ ! -f "$file" ]; then
    echo "ERROR: $file not found"
    errors=$((errors + 1))
    return
  fi
  if grep -qF -- "$needle" "$file"; then
    echo "ERROR: $file carries a retired claim: $desc"
    echo "       must not contain: $needle"
    errors=$((errors + 1))
  fi
}

# parallel-agent-dispatch is the dispatch-prompt home of the contract.
require_marker "$dispatch_skill" "Loud-failure contract" "the contract heading"
require_marker "$dispatch_skill" "Terminal." "the banned bare-surrender example"
require_marker "$dispatch_skill" "#1422" "the issue reference"

# custom-agent-definitions carries the cross-reference best practice.
require_marker "$agentdef_skill" "#1422" "the issue reference / cross-link"

# Regression #2143: REFERENCE.md is now an INDEX over references/*.md. If a
# future edit drops a row, the material behind it becomes unreachable from the
# skill even though the file still exists — so assert the index still links
# every reference file the markers below are pinned in.
for ref in "$brief_templates_md" "$failure_recovery_md" "$worktree_hazards_md" \
           "$dispatch_refs/dispatch-contract.md"; do
  require_marker "$reference_index" "references/$(basename "$ref")" \
    "index link to $(basename "$ref") (issue #2143)"
done

# Regression #1424: the recovery reference must carry the QUANTITATIVE
# hook-thrashing heuristic so an orchestrator can intervene programmatically. A
# bulk edit that "tightens" the prose may silently remove the threshold numbers,
# leaving only qualitative guidance and restoring the deferral to "issue #1424".
# Check for the specific numeric threshold strings that make the heuristic
# actionable (9:1 ratio and the 30% / 3-consecutive-blocks is_error rate).
require_marker "$failure_recovery_md" "9:1" "Bash:Edit ratio threshold (issue #1424)"
require_marker "$failure_recovery_md" "is_error" "is_error rate signal (issue #1424)"
require_marker "$failure_recovery_md" "30%" "30% is_error-rate threshold (issue #1424)"

# Regression #1491: an agent cut off (e.g. by a rate limit) AFTER implementing
# its change but BEFORE emitting StructuredOutput is reported failed, yet the
# work sits intact as uncommitted WIP in its worktree. The fix is twofold and
# both halves are semantic invariants a bulk edit could silently drop:
#   1) SKILL.md "Handling a Missing Return" must (a) tell the orchestrator to
#      DISCRIMINATE an empty worktree from a dirty one before re-dispatching,
#      and (b) instruct the brief to commit WIP at checkpoints.
#   2) references/failure-recovery.md must carry the "WIP salvage before
#      re-dispatch" subsection.
require_marker "$dispatch_skill" "empty vs dirty" "empty-vs-dirty discrimination (issue #1491)"
require_marker "$dispatch_skill" "WIP at checkpoints" "checkpoint-WIP-commit brief instruction (issue #1491)"
require_marker "$dispatch_skill" "#1491" "the issue reference"
require_marker "$failure_recovery_md" "WIP salvage before re-dispatch" "the salvage subsection heading (issue #1491)"
require_marker "$failure_recovery_md" "#1491" "the issue reference"

# Regression #1480: a git-write agent under isolation:worktree leaked its git
# writes into the MAIN repo because the agent-thread cwd reset landed on the
# session's primary cwd, not the worktree.  The dispatch contract must carry
# the cwd-reset guardrail (use `git -C "$WORKTREE"` / pin show-toplevel, plus a
# post-run main-repo integrity check) so a bulk edit can't tighten it away.
# This is DISTINCT from the #1319 transient-leak section above — assert both the
# #1480 reference and the absolute-path idiom that defends against the reset.
require_marker "$dispatch_skill" "#1480" "the cwd-reset worktree-leak reference"
# The single-quoted needle is a literal fixed string (grep -qF), not a shell
# expansion — `$WORKTREE` must stay verbatim to match the SKILL.md marker.
# shellcheck disable=SC2016
require_marker "$dispatch_skill" 'git -C "$WORKTREE"' "the absolute-path git idiom (issue #1480)"

# Regression #1546: SendMessage-resume of a COMPLETED worktree-isolated agent
# does NOT re-enter its worktree — the resumed run executes in the orchestrator's
# MAIN checkout, silently losing worktree isolation. Resuming several parallel
# file-mutating agents this way runs them concurrently in the main checkout and
# tangles branch state. The fix documents the caveat in parallel-agent-dispatch
# (and cross-references it from agent-teams) and directs re-dispatch of a fresh
# isolation:worktree agent for parallel file-mutating continuations. Assert BOTH
# the literal phrase and the issue reference survive future bulk edits.
require_marker "$dispatch_skill" "loses worktree isolation" "the SendMessage-resume isolation-loss caveat (issue #1546)"
require_marker "$dispatch_skill" "#1546" "the issue reference"

# Regression #1868: Workflow({resumeFromRunId}) does NOT cache a succeeded
# isolation:"worktree" agent — it RE-RUNS it on resume, re-firing its outward
# side effects and opening a DUPLICATE PR (#1858 dup of #1857). This is the
# opposite failure to the #1546 SendMessage-resume case (which loses isolation).
# The fix documents the caveat in parallel-agent-dispatch (subsection "Resuming
# a workflow: resumeFromRunId re-runs succeeded worktree agents") and directs
# fresh sequential re-dispatch of only the failed agents. Assert BOTH the
# load-bearing phrase and the issue reference survive future bulk edits.
require_marker "$dispatch_skill" "re-runs succeeded worktree agents" "the resumeFromRunId re-run caveat heading (issue #1868)"
require_marker "$dispatch_skill" "#1868" "the issue reference"

# Regression (#1692 sibling): the GIT_DIR/GIT_WORK_TREE export leak — exporting
# git env to paper over a bare worktree redirects every git op (and any
# git-shelling test/hook subprocess) at the shared common config, corrupting all
# worktrees. DISTINCT from the empty-mktemp vector guarded by
# check-git-sandbox-guards.sh (#1692): there the path is empty; here the path is
# correct and the exported env is the hijack. Assert the SKILL.md carries the
# hazard reference + the env-neutralizing idiom, and the worktree-hazards
# reference the section.
require_marker "$dispatch_skill" "#1692" "the GIT_DIR-export worktree-leak reference (#1692 sibling)"
require_marker "$dispatch_skill" "env -u GIT_DIR" "the env-neutralizing git idiom (#1692 sibling)"
require_marker "$worktree_hazards_md" "Worktree GIT_DIR-export leak" "the references/worktree-hazards.md GIT_DIR-export section (#1692 sibling)"

# Regression #1838: in a nested-repo workspace, isolation:"worktree" worktrees
# the OUTER session repo, not the nested independent repo the agent was told to
# edit — so the nested repo is absent and the agent must hand-roll its own
# worktree. The fix documents detecting the nesting and isolating the nested repo
# explicitly. Assert the SKILL.md carries the #1838 reference and the
# worktree-hazards reference section survives bulk edits.
require_marker "$dispatch_skill" "#1838" "the nested-repo worktree-isolation reference (#1838)"
require_marker "$worktree_hazards_md" "Nested-repo worktree isolation" "the references/worktree-hazards.md nested-repo isolation section (#1838)"
# Regression #1601: a refactor subagent assigned a large CLOSED LIST of
# mechanical deletions (symbols/files) stops early but returns a plausible
# (often truncated) self-report, so the under-delivery is invisible unless the
# orchestrator re-runs the authoritative checker. The fix is twofold and both
# halves are semantic invariants a bulk edit could silently drop:
#   1) plugins/agents-plugin/agents/refactor.md must carry the Completion Manifest
#      requirement (a machine-checkable list of what actually landed) AND the
#      batch-size cap referencing #1601.
#   2) parallel-agent-dispatch SKILL.md + references/brief-templates.md must
#      reference #1601 and carry the manifest / never-trust-self-report-alone
#      language alongside the existing Pillar 4/5 verification guidance.
refactor_agent="plugins/agents-plugin/agents/refactor.md"
require_marker "$refactor_agent" "Completion Manifest" "the completion-manifest section (issue #1601)"
require_marker "$refactor_agent" "#1601" "the issue reference in the refactor agent (batch-size cap)"
require_marker "$dispatch_skill" "#1601" "the completion-manifest reference (issue #1601)"
require_marker "$dispatch_skill" "completion manifest" "the manifest language in the dispatch skill (issue #1601)"
require_marker "$brief_templates_md" "#1601" "the completion-manifest reference (issue #1601)"
require_marker "$brief_templates_md" "Completion manifest" "the manifest line in the refactor-brief template (issue #1601)"

# Regression #2818: no agent frontmatter field caps a subagent's context, so a
# brief copied from the refactor-brief template must carry its own exit rule —
# one observed subagent compacted mid-task and returned its compaction summary
# as a false completion report. The template's **Budget** clause tells the agent
# to stop before compacting and return the Return Contract as a state packet.
# Pin the clause literal so a bulk edit cannot silently drop it.
require_marker "$brief_templates_md" "**Budget**: finish well within your context window" \
  "the context-budget clause in the refactor-brief template (issue #2818)"

# Regression #2902: one constraints block carrying merge authorization was
# pasted into every stage of an implement -> review pipeline, and three of four
# implement agents merged their own PRs before review. The fix scopes authority
# per stage: build stages are told to stop at PR opened. Pin the prohibition
# literal in the reference that owns the rationale and in the SKILL.md bullet.
require_marker "$brief_templates_md" "stop at PR opened; do not merge" \
  "the per-stage merge-authority prohibition (issue #2902)"
require_marker "$dispatch_skill" "Scope authority per stage" \
  "the per-stage authority bullet in Scope Budget (issue #2902)"

# Regression #1969: an isolation:"worktree" dispatch creates a fresh worktree
# with an AUTO-GENERATED branch name; when the agent later RENAMES onto a fixed
# conventional target name already checked out by a concurrent session's
# worktree, git refuses — and the collision surfaces only at end-of-task rename,
# ~25 min / ~400K tokens deep, after both sessions reached PR-open (two duplicate
# PRs). The fix adds a target-branch preflight to Pillar 1 (check the fixed name
# is free via git branch -a --list / worktree list / ls-remote BEFORE work) plus
# the refspec-push mitigation that sidesteps the "already checked out" refusal.
# Assert BOTH the load-bearing preflight idiom and the issue reference survive.
require_marker "$dispatch_skill" "Target-branch preflight" "the target-branch preflight subsection (issue #1969)"
require_marker "$dispatch_skill" "git ls-remote --heads origin" "the remote target-name check (issue #1969)"
require_marker "$dispatch_skill" "#1969" "the issue reference"

# Regression #2039: an implementer agent can COMPLETE its work (one clean
# commit, clean tree) then go idle emitting only an idle_notification — the
# final report message never reaches the orchestrator. This is a
# COMMUNICATION loss, not a work loss: treating it as a silent exit and
# respawning discards a done task. The fix documents the "Idle without
# report" variant in "Handling a Missing Return" (check the branch first,
# SendMessage the named agent to resend the report, never respawn; brief
# implementers to SendMessage the report to the lead as their final act).
# Assert the load-bearing tokens + the issue reference survive bulk edits.
require_marker "$dispatch_skill" "Idle without report" "the idle-without-report subsection heading (issue #2039)"
require_marker "$dispatch_skill" "idle_notification" "the idle-notification signal name (issue #2039)"
require_marker "$dispatch_skill" "#2039" "the issue reference"

# Regression #2447: a dispatch made with isolation:"remote" can resolve to an
# ordinary LOCAL git worktree, and nothing in the tool result says which mode was
# in effect. Two agents were then written off as unrecoverable because the
# recovery audit checked only the remote (gh pr list / git ls-remote, both empty)
# while a complete, unpushed commit sat on a local worktree branch. Three
# semantic halves, each pinned against the file that OWNS it:
#   1) SKILL.md carries the pointer + the #2447 reference + the worktreePath tell.
#   2) references/worktree-hazards.md carries the mode-detection section (the
#      "may resolve to a LOCAL worktree" statement) and the draft-PR-early
#      mitigation that keeps the remote a live mirror of the work.
#   3) references/failure-recovery.md carries the recovery-audit extension —
#      audit local worktrees ALONGSIDE the remote before concluding work is lost.
require_marker "$dispatch_skill" "#2447" "the remote-isolation reference (issue #2447)"
require_marker "$dispatch_skill" "worktreePath" "the completion-notification tell (issue #2447)"
require_marker "$worktree_hazards_md" "may resolve to a LOCAL worktree" \
  "the remote-may-be-local statement (issue #2447)"
require_marker "$worktree_hazards_md" "draft PR before the bulk of the work" \
  "the draft-PR-early mitigation (issue #2447)"
require_marker "$failure_recovery_md" "Audit local worktrees alongside the remote" \
  "the local-worktree recovery-audit section (issue #2447)"

# Regression #2614: the repo documented the Agent-spawned SendMessage-resume
# hazard (#1546) and the resumeFromRunId re-run hazard (#1868), but never that a
# Workflow-spawned agent is NOT SendMessage-addressable at all — so every
# "resume the original agent" remedy has no route on that substrate — nor that a
# run completing with ZERO errors still leaves one worktree per changed agent
# pinning its branch, blocking the next isolation:"worktree" dispatch. Both
# halves are pinned against references/worktree-hazards.md, which OWNS them: the
# unreachability statement, and the safety half of the cleanup remedy (the
# completion-notification gate that distinguishes it from the interrupted-run
# --force removal in workflow-interrupted-run-recovery step 5).
require_marker "$worktree_hazards_md" "Workflow agents are unreachable" \
  "the Workflow-unreachability section (issue #2614)"
require_marker "$worktree_hazards_md" "gated on the run's completion notification" \
  "the completion-gated, non-force cleanup condition (issue #2614)"

# Draft-status closing step: an agent-opened draft PR that never says why it is
# a draft stays one forever. The PR sweep readies a draft only when every PR URL
# in its `## Draft status` section has merged, and surfaces a draft without the
# section instead. references/worktree-hazards.md owns the closing step (beside
# the draft-PR-early mitigation that creates the draft); SKILL.md's partial
# outcome points at it.
require_marker "$worktree_hazards_md" "## Draft status" \
  "the draft-status closing step (gh pr ready or a ## Draft status section)"
require_marker "$dispatch_skill" "## Draft status" \
  "the draft-status requirement on the partial-blocker outcome"

# Regression #2646: agent-development.md described `context: fork` two
# contradictory ways — as isolation ("an independent context copy" in which
# "the agent sees parent history") and as inheritance ("a named plugin agent
# without context: fork starts cold"). Both were wrong: `context` is a SKILL
# frontmatter field (code.claude.com/docs/en/skills.md § Run skills in a
# subagent — the forked skill "doesn't see your conversation history"), it is
# absent from the subagent frontmatter table, and on an agent it was measured
# inert (forked and briefed probes returned bit-identical 2549 subagent_tokens,
# both blind to the parent turn). Inheritance belongs only to the runtime
# `fork` subagent type. Pin the corrected distinction and ban both retired
# claims, in the rule and in the custom-agent-definitions skill that restated
# them.
require_marker "$agent_dev_rule" "is a skill field, not an agent field" \
  "the skill-field-vs-agent-field distinction (issue #2646)"
require_marker "$agent_dev_rule" "does not see the parent's conversation history" \
  "the named-agent-starts-without-history statement (issue #2646)"
forbid_marker "$agent_dev_rule" "sees parent history" \
  "the retired isolation-with-history claim (issue #2646)"
# shellcheck disable=SC2016  # literal markdown backticks, not command substitution
forbid_marker "$agent_dev_rule" '`fork` for isolated context' \
  "the retired \`context\` agent field-table row (issue #2646)"
forbid_marker "$agentdef_skill" "sees parent history" \
  "the retired isolation-with-history claim (issue #2646)"
# shellcheck disable=SC2016  # literal markdown backticks, not command substitution
forbid_marker "$agentdef_skill" 'Context mode: `fork` or default' \
  "the retired \`context\` agent field-table row (issue #2646)"

# Regression #3558: workflow agents share the session scratchpad even when each
# runs in its own worktree (isolation: 'worktree'). Parallel agents writing fixed
# names there (commitmsg.txt, mutate.sh, merge-msg.txt) overwrote each other's
# files three times across two runs; one reported mutation results from a script
# a peer had replaced. Pin the clause in the Orchestrator Checklist that lead
# prompts copy, and the rationale in references/worktree-hazards.md, which OWNS
# it (the SKILL.md body is at its size ceiling, so only the checklist line lives
# there).
require_marker "$dispatch_skill" "#3558" "the per-agent scratch-file reference (issue #3558)"
require_marker "$dispatch_skill" "never under a fixed name at the scratchpad root" \
  "the per-agent scratch-file brief clause (issue #3558)"
require_marker "$dispatch_skill" "Each prompt names a per-agent scratch location" \
  "the per-agent scratch-file checklist item (issue #3558)"
require_marker "$worktree_hazards_md" "Scratch files collide across worktrees (#3558)" \
  "the scratch-file collision section (issue #3558)"
# shellcheck disable=SC2016  # literal markdown backticks, not command substitution
require_marker "$worktree_hazards_md" 'under `tmp/` in its own worktree' \
  "the per-worktree tmp/ remedy (issue #3558)"

if [ "$errors" -ne 0 ]; then
  echo
  echo "The loud-failure contract (issue #1422) and the hook-thrashing heuristic"
  echo "(issue #1424) must remain in the dispatch skills / references/*.md."
  echo "See .claude/rules/regression-testing.md and:"
  echo "  - 'Loud-failure contract' section in $dispatch_skill"
  echo "  - 'Killed-agent worktree recovery' section in $failure_recovery_md"
  echo "  - 'WIP salvage before re-dispatch' section in $failure_recovery_md (issue #1491)"
  echo "  - the references/*.md index rows in $reference_index (issue #2143)"
  echo "  - the 'Context Isolation' section in $agent_dev_rule (issue #2646)"
  exit 1
fi

echo "OK: loud-failure contract, hook-thrashing heuristic, WIP-salvage discrimination, and the agent context-field distinction present"
exit 0
