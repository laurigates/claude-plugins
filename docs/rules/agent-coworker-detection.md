# Agent Coworker Detection: anti-patterns, limits and history

The always-loaded rule [`.claude/rules/agent-coworker-detection.md`](../../.claude/rules/agent-coworker-detection.md)
states the response rules, the worktree-leak and bare-flip gotchas and the
worktree-cleanup invariants. This page holds the anti-pattern table, the limits of
detection, the related rules and the bare-flip version history, moved here
verbatim on 2026-12-01 so they no longer load on every turn, and the problem
statement and the full worktree-cleanup reasoning, moved verbatim on 2026-12-29.

## The Problem

When two agents run concurrently in the **same checkout** (rather than separate worktrees), they observe each other's uncommitted changes through `git status`. A naive agent sees files it did not touch, assumes the tree is dirty, and runs `git stash`, `git restore`, or `git checkout -- .` to "clean up". The coworker then finds its work has disappeared and may attempt its own recovery, compounding the loss.

The root cause is missing coordination: each agent assumes it is the sole writer in the working tree.

## Worktree cleanup: the full reasoning

A prune that removes **every worktree whose branch is not on origin** sweeps up
*other sessions'* in-flight worktrees — local-only branches are exactly what an
active peer is mid-work on — and `git worktree remove --force` then **discards
their uncommitted changes** with no recovery path.

**The rule:** scope worktree pruning to **your own session's** worktrees by name
(e.g. only `wf_<this-run-id>-*`, or paths you created this session). Never
`--force`-remove a worktree whose branch you did not create. To reclaim space
safely, prefer `git worktree prune` (removes only entries whose directory is
already gone) over enumerating-and-force-removing live ones. When unsure who owns
a worktree, leave it — a stale worktree costs disk; a force-removed one can cost a
coworker their afternoon.

**Correct scoping is not sufficient — "all PRs merged" is not the completion
signal.** A non-force remove refuses on a dirty tree, so it cannot lose data, but
an agent whose PR has merged may still be mid-rebase or messaging a peer, and
`SendMessage` to a removed worktree fails permanently, so the peer cannot even be
warned.

- **Gate removal on the agent-completion notification, never on PR state.** The
  harness reports each agent's completion; merged PRs say nothing about whether
  the agent has more to do.
- **Announce before removing shared state**, or simply don't — worktree cleanup
  is never urgent, and deferring it to the next session costs only disk.
- A `locked` worktree is a live-work signal. Leave it. Before 2.1.345 the lock
  could also outlive the work, so on an old client it does not prove a live agent.

The incidents behind this section (~24 force-removed peer worktrees; the 2026-08-15 non-force cleanup that still killed two live peers) are recorded in `agent-patterns-plugin:parallel-agent-dispatch` `references/worktree-hazards.md` § Remedy.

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
