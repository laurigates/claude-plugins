# Handling Blocked Hooks: template and examples

The always-loaded rule [`.claude/rules/handling-blocked-hooks.md`](../../.claude/rules/handling-blocked-hooks.md)
keeps the decision process, the branch-protection moves and the key points.
This page holds the response template, a worked example and the legitimate use
cases, moved here verbatim on 2026-11-24 so they no longer load on every turn,
and the timeout recovery mechanics and incident, moved on 2026-12-16.

## Response Template

```
The hook blocked `[command]` because [reason from hook message].

I considered these alternatives:
- [Alternative 1]: [Why it's insufficient in this case]
- [Alternative 2]: [Why it's insufficient in this case]

If you need to proceed, please run this command manually:
`[exact command]`

This is needed because [specific justification for this edge case].
```

## Example

```
[Hook blocks git reset --hard]
Claude: "The hook blocked this command because git reset --hard
discards uncommitted changes. I considered these alternatives:
- git restore: Insufficient because we need to reset the index too
- git checkout: Insufficient because it preserves staged changes

If you need to proceed with the reset, please run this command manually:
git reset --hard <commit>

This is needed because the repository is in a corrupted state after
the failed merge."
```

## Legitimate Use Cases

| Blocked Command | Legitimate Use Case |
|-----------------|---------------------|
| `git reset --hard` | Recovering from corrupted git state |
| `rm -rf` | Cleaning build artifacts when other methods are insufficient |
| Chained git commands | Complex atomic operations |

## A Timeout Is Not a Block

The rule keeps the three invariants: note unrelated dirty paths before a
state-mutating hook run, re-read them after a timeout, and do not pop a stash
entry you did not create. The mechanics behind them, moved verbatim:

- A path that vanished is not lost. `git fsck --unreachable` still lists its
  blob, whose content stays on disk until a prune, so it can be found by
  searching for a phrase it contained and restored with
  `git cat-file -p <sha> > <path>`. The `git-plugin:git-recover` skill does
  exactly that search, with the identification and verification steps.
- Check a stash entry's identity with `git stash list` and
  `git log -g refs/stash` before and after any pop: a pop applies whatever is
  at `stash@{0}`, which may be an older file version from another session.

Observed 2026-12-05: a `git commit` whose pre-commit suite exceeded the tool
timeout left an unrelated dirty file out of the worktree, and a later
`git stash pop` applied a stale `autostash` instead of it. The file was
recovered from unreachable objects by searching for a phrase it contained
(`git-plugin:git-recover`).
