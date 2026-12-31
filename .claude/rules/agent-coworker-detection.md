---
created: 2026-04-21
modified: 2026-12-29
reviewed: 2026-10-02
---

# Agent Coworker Detection

How an agent detects that another agent is already working in the same repository clone, and how it avoids destroying that coworker's in-flight changes.

Unscoped on purpose: the hazard fires on a git **command** (`stash`, `reset`, `add -A`, `worktree remove`), not on editing a file of a known shape, so a `paths:` glob cannot scope it (`.claude/rules/context-engineering.md`).

## Detection Signals

No single signal is reliable; treat any positive as "assume a coworker is present". `git-plugin:git-coworker-check` combines seven: baseline drift, session markers, a process scan, taskwarrior `+ACTIVE` claims, worktree leak, bare flip, and cross-session discovery (`ListAgents`). How each is computed, its cost, its platform caveats and the verdict vocabulary live in that skill (`detect-coworkers.sh`, `claim-session.sh`, and its REFERENCE.md § Signal design). Run `/git:coworker-check` rather than re-deriving a probe by hand. Two of the signals are harness gotchas worth holding every turn:

### Worktree leak (issue #1319)

A child `Agent(isolation: "worktree")` can briefly leak a new file into the **parent** checkout as an untracked file at the same relative path; it vanishes when the child commits. Do not stash, stage, or commit that path — and do not commit on the parent branch at all while child worktree agents are running, because the parent's untracked entry will be reclaimed by the child's commit.

### Bare flip (issue #1692)

`fatal: this operation must be run in a work tree` on every `git status`/`commit` means the shared checkout was flipped to `core.bare=true`, or a leaked `GIT_DIR`/`GIT_WORK_TREE` redirected git at another tree. It is not your fault; stop and recover via `git-plugin:git-coworker-check` § Recovering from a bare flip. On 2.1.222+ the remaining cause is a shared, non-isolated checkout: a script/hook bug or a bad `GIT_DIR` export.

**Commit early.** Untracked files are the only work a concurrent branch switch / reset can destroy with no recovery path — committed work survives in the reflog, untracked work does not. When many sibling worktrees are active in one clone, commit or stash new files promptly and prefer working in your own `git worktree` so a flip in the shared checkout cannot reach your tree.

## Response Rules

When any signal reports a coworker:

1. **Do not stash, restore, or reset.** Leave the working tree alone.
2. **Scope operations to your own files.** Use `git add <explicit paths>` — never `git add -A` or `git add .`.
3. **Warn the user** with the list of other PIDs or changed files, and let them decide.
4. **Prefer a worktree.** If starting a new session in a dirty clone with a live coworker, create `git worktree add ../<repo>-<task>` instead of working in-place.

When no signal reports a coworker, still prefer explicit paths over bulk staging — the detection is best-effort, not a guarantee.

### Cleanup: never force-remove worktrees you don't own

Scope worktree pruning to **your own session's** worktrees by name (only
`wf_<this-run-id>-*`, or paths you created this session); never
`git worktree remove --force` a worktree whose branch you did not create; prefer
`git worktree prune`, which removes only entries whose directory is already
gone. Gate removal on the **agent-completion notification**, never on PR state:
an agent whose PR merged may still be mid-rebase or messaging a peer. A `locked`
worktree is a live-work signal; leave it. When unsure who owns a worktree, leave
it: cleanup is never urgent.

The anti-pattern table, the limits of detection and the related rules:
[`docs/rules/agent-coworker-detection.md`](../../docs/rules/agent-coworker-detection.md).
