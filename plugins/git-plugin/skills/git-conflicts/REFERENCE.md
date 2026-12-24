# git-conflicts - Reference

Detail moved verbatim from [SKILL.md](SKILL.md): read when conflicts keep recurring after squash merges, when landing several branches together, or for the Step 5 PR comment example. [Autostash Conflicts](#autostash-conflicts) is the path for a pull that could not reapply local edits.

## Autostash Conflicts

A pull with `--autostash` (or with `rebase.autoStash` or `merge.autoStash` set)
stashes the user's uncommitted edits, finishes the pull, then reapplies them. When
that last step conflicts, the pull is already done and the stash entry is still
there.
A merge or rebase started with `--autostash` can end the same way after its last
conflict is resolved.

`autostash.sh find` prints `STATE=autostash` for this state, with the `HASH=` of
the entry. It prints `STATE=other` when `OPERATION=` names something in progress
(merge, rebase, am, cherry-pick, revert or bisect), or when no edit in an
autostash entry is part of the conflict.

Address the entry by that hash, never by its position in the stash list. All
worktrees of a repository share one list, so another session can push an entry on
top at any time.

The unmerged files hold the pulled version as *ours* and the user's edits as
*theirs*. `--ours` therefore discards the user's edits in that file.

1. Resolve each unmerged file so both intents survive (Steps 2 and 3 of
   [SKILL.md](SKILL.md)), and `git add` it. Edits to files that did not conflict
   are already staged.
2. Compare the user's edits before the pull with the edits in the tree now:

   ```bash
   bash "${CLAUDE_SKILL_DIR}/scripts/autostash.sh" compare <hash>
   ```

   `EDITS=same` means every edit is there: content, file modes, renames, new and
   binary files. With `EDITS=different`, each line under `DIFF:` must belong to a
   conflict you resolved, or to an edit the pull already contained. A `<` line you
   cannot place is a lost edit: put it back, stage it and compare again.
3. Unstage without committing. The edits were uncommitted before the pull and
   stay that way; do not run `git commit` or `rebase --continue`. A file that was
   newly added becomes untracked, so do this after the comparison.

   ```bash
   git restore --staged :/
   ```

4. Report the comparison and how each conflict was resolved, then drop that one
   entry. Keep it if any difference is unexplained.

   ```bash
   bash "${CLAUDE_SKILL_DIR}/scripts/autostash.sh" drop <hash>
   ```

   The script finds the entry by its hash, also when it is no longer on top.
   `REASON=not_in_list` means it is already gone and nothing was dropped: tell the
   user, and do not drop another entry instead. After `REASON=wrong_entry`, put the
   entry it names back with `git stash store -m "<name>" <its hash>`.

   Give the user the hash: `git stash store -m autostash <hash>` brings the entry
   back until git prunes it.

## Squash Merge Pitfall

If the same conflicts keep recurring, the likely cause is squash merges. Squash-merging breaks the common ancestry chain, so stacked or sibling branches lose their merge base. Rerere mitigates this by replaying recorded resolutions, but the root fix is to rebase-merge branches with dependents (see [merge-strategies.md](../github-pr-title/merge-strategies.md)). When a squashed base leaves a dependent carrying the now-collapsed commits, recover with `git rebase --onto origin/main <old-base-tip> <dependent>` (see the git-pr skill's Stacked PRs section).

## Pre-Merge Trial Integration (landing a wave of PRs)

When several branches will land together — a wave of parallel feature branches,
a PR stack, or sibling fixes touching overlapping files — surface and resolve
the conflicts **once, on a throwaway branch, before touching `main`**. This also
catches the *silent* failure a plain auto-merge can't: when two branches each add
the **same** helper/import in non-adjacent spots, git merges both copies with no
conflict, producing a tree that does not compile. The merge *message* is not
proof of correctness — only compiling the merged tree is.

```bash
# rerere on, so the resolution you do here is recorded for the real merges
git config rerere.enabled true
git config rerere.autoupdate true

git switch -c trial/integration origin/main
for b in <branch-1> <branch-2> <branch-3>; do
  git merge --no-ff --no-edit "origin/$b" || git commit --no-edit || break
done
# Stops at a conflict rerere has not seen: resolve, `git add`, `git commit --no-edit`,
# then run the loop again; branches already merged are skipped.

<build + test command>          # e.g. just check / cargo test / npm test — the real gate
```

If the merged tree builds and tests green, the resolution is validated **and
rerere has cached it**. Discard the trial branch and do the real merges/rebases
in order — rerere auto-replays the same resolution on the actual base merge and
on each dependent's `--onto` rebase (see git-pr Stacked PRs), so you never
re-resolve by hand:

```bash
git switch main && git branch -D trial/integration   # the rerere cache persists
```

Payoff: conflicts surface before `main` is touched (not mid-merge under
pressure); one resolution is replayed everywhere via rerere; and compiling the
merged tree catches silent duplicate-addition merges a green merge message hides.

## PR comment example (Step 5)

  ```
  gh pr comment <number> --body "Merge conflicts with <base-branch> resolved automatically.

  Resolved files:
  - file1.json (merged entries from both sides)
  - file2.md (combined changelog entries)
  "
  ```
