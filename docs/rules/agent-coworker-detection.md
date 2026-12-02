# Agent Coworker Detection: anti-patterns, limits and history

The always-loaded rule [`.claude/rules/agent-coworker-detection.md`](../../.claude/rules/agent-coworker-detection.md)
states the response rules, the worktree-leak and bare-flip gotchas and the
worktree-cleanup scoping. This page holds the anti-pattern table, the limits of
detection, the related rules and the bare-flip version history, moved here
verbatim on 2026-12-01 so they no longer load on every turn.

## Bare flip: what the isolation hardening closed

Worktree-isolation hardening (2.1.216, 2.1.222; `.claude/rules/agent-runtime.md`
§ Worktree Isolation) closes the isolation-driven path to this hazard on
2.1.222+; the *shared, non-isolated* checkout cause — a script/hook bug (the
class `scripts/check-git-sandbox-guards.sh` guards against) or a bad `GIT_DIR`
export — remains.

## Anti-Patterns

| Don't | Do |
|-------|-----|
| `git stash` on "unexpected" changes | Compare against baseline first |
| `git add -A` / `git add .` | Stage explicit paths you know you touched |
| `git clean -fd` as cleanup | Never auto-clean in a shared checkout |
| `git worktree remove --force` on "branch not on origin" | Scope prune to your own `wf_<run>-*`; never force-remove a branch you didn't create |
| Resume a `Workflow` to recover a few failed worktree agents | Re-dispatch the failed ones fresh/sequentially (`agent-patterns-plugin:parallel-agent-dispatch` § Resuming a workflow, #1868) |
| Trust `git status` as "my changes" | Treat it as "everyone's changes" until proven otherwise |
| Block on the process scan alone | Treat it as a hint; the baseline + markers are authoritative |

## Limitations

- None of these signals handle concurrent writes to the **same file** — they only detect that a coworker exists, not that you are about to clobber its work.

The remaining per-signal caveats (marker adoption, sandboxed process scans, baseline ambiguity) are in `git-plugin:git-coworker-check` REFERENCE.md § Signal design.

## Related Rules

- `.claude/rules/handling-blocked-hooks.md` — how to respond when a PreToolUse coworker-check hook blocks a command
- `.claude/rules/agent-runtime.md` — worktree isolation as the preferred answer to concurrency
- `.claude/rules/sandbox-guidance.md` — `/proc` and `lsof` availability in the web sandbox
- `git-plugin:git-coworker-check` — the detection skill, its scripts, signal design, and recovery
- `agent-patterns-plugin:parallel-agent-dispatch` — `Workflow` resume (#1868) and worktree-cleanup incidents
