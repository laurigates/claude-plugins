---
name: git-recover
description: Recover lost git work — vanished uncommitted edits, dropped or stale stashes, dangling blobs, orphaned commits. Use when edits disappear after a checkout, reset or stash pop.
allowed-tools: Bash(git fsck *), Bash(git cat-file *), Bash(git stash *), Bash(git reflog *), Bash(git log *), Bash(git diff *), Bash(git show *), Bash(git rev-parse *), Bash(git status *), Bash(cut *), Bash(ls *), Bash(python3 ${CLAUDE_SKILL_DIR}/scripts/lost_blobs.py *), Read, Grep, Glob, Write, TodoWrite
created: 2026-12-05
modified: 2026-12-23
reviewed: 2026-12-23
---

# Git Recover — Nothing Is Deleted Until a gc Says So

Work does not vanish when git stops tracking it; it becomes **unreachable**. The
blob is still in `.git/objects`, addressable only by a hash nobody remembers —
but it is findable by **content**, which is the thing the user does remember.
The window is the next `git gc --prune`, not the next command.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|---|---|
| A dirty file is gone after `checkout` / `switch` / `reset --hard` / a killed process | Deciding *whether* an action destroys work → `git-local-hazards` |
| A `git stash pop` conflicted, or the stash stack looks wrong | Cleaning stashes, gc, repack, branch pruning → `git-maintain` |
| Local edits vanished during a commit hook or an agent's run | Another agent may be moving HEAD in this clone → `git-coworker-check` |
| A commit is orphaned by a failed rebase or a bad `reset` | Resolving an *in-progress* conflict → `git-conflicts` |

## Step 1 — Freeze the state

Do not run `git gc`, `git prune`, `git repack -ad` or `git maintenance run`
until the work is back. Unreachable objects survive (default
`gc.pruneExpire = 2 weeks`) but a prune is exactly what makes recovery
impossible, and `gc.auto` (default 6700 loose objects) can fire on its own.

Write down what is missing **before** searching: which file, the change's rough
size (`1 file changed, 2 insertions(+), 15 deletions(-)` off any captured diff),
and one distinctive phrase from it. That description is the identification test
in Step 4.

## Step 2 — Know where the work can be

| Store | Reach it with | Covers |
|---|---|---|
| Reflog (commits, moves) | `git reflog`, `git reflog show <branch>` | orphaned commits, a `reset` over a commit, a rebase that dropped work |
| Stash stack | `git stash list` | stashed-then-forgotten work, `pull --rebase --autostash` leftovers |
| Object database | `git fsck --unreachable`, Step 3 | staged-then-discarded edits, dropped stash entries, an amended-away commit blob. A dirty file that was never staged or stashed is not here |
| pre-commit patches | `ls -t ~/.cache/pre-commit/patch*` | unstaged edits set aside by a commit-hook run |
| Editor/IDE local history | the editor's own UI | only when the object is already pruned |

A commit is recoverable by hash alone: `git branch backup <sha>` pins it before
anything else runs.

## Step 3 — Search unreachable objects by content

```
python3 ${CLAUDE_SKILL_DIR}/scripts/lost_blobs.py "<phrase from the lost work>"
```

Options: `--repo <path>` (default cwd), `-E` for a regex, `--max <n>` to bound
the scan (default 5000), `--` before a pattern that starts with `-`. Read-only —
it never writes, stages, stashes or moves a ref.

```
=== LOST BLOB SEARCH ===
REPO=/path/to/repo
PATTERN=the paragraph that vanished
MODE=literal
BLOBS_UNREACHABLE=7231
BLOBS_SCANNED=7231
MAX=10000
TRUNCATED=false
MATCH_COUNT=2
MATCH blob=1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4d size=8523 lines=98
  13:the paragraph that vanished, with its surrounding line
MATCH blob=9f8e7d6c5b4a39281706f5e4d3c2b1a09f8e7d6c size=310 lines=8
  2:the paragraph that vanished
STATUS=OK
ISSUE_COUNT=0
=== END LOST BLOB SEARCH ===
```

`BLOBS_SCANNED` stops at `MAX`, so a scan that hits the cap shows
`BLOBS_SCANNED=MAX` and `TRUNCATED=true`.

Read the block, not the exit code:

- **`MATCH_COUNT=0`** — try a shorter or more distinctive phrase, a second
  phrase from the same edit, or raise `--max` if `TRUNCATED=true`. A pattern
  that matches many files finds too much to identify; one unusual identifier,
  comment or error message finds the right blob.
- **`TRUNCATED=true`** — the scan stopped at `--max`; raise it and re-run.
- **`BLOBS_UNREACHABLE=0`** — git already pruned, or the work was never in this
  repository. Say so plainly instead of searching a different repo.

Only unreachable objects are searched, so a string that is already committed
correctly reports `MATCH_COUNT=0` — this tool does not rediscover history.

## Step 4 — Identify the right blob

A blob carries no path and no timestamp, so the choice is made on content:

1. **The diffstat** — compare `size`/`lines` with the change remembered in
   Step 1. A 2-insertion/15-deletion edit lands on a blob about that much
   different from the file's committed version.
2. **The captured hash** — if any tool printed a diff header for the edit
   (`index 8b0bc8c2d..1a2b3c4d5 100644`), the post-edit blob is the second
   hash. That is conclusive; no guessing.
3. **The preview lines** — the numbered hits should be the actual sentence.

Cross-check before restoring: `git cat-file -p <blob> | diff - <path>` shows
exactly which lines the candidate would change.

## Step 5 — Restore and verify

```
git cat-file -p <blob> > <path>
git diff --stat -- <path>      # must match the remembered diffstat
grep -n '<<<<<<<\|=======\|>>>>>>>' <path>   # must find nothing
```

Restore to the path from Step 1, then re-read the file before reporting success:
a blob that was the wrong candidate looks fine until the diffstat or a read
disagrees.

## Stash traps

- **`git stash pop` can conflict and keep the entry.** It prints "the stash
  entry is kept"; the worktree then holds conflict markers and the stash index
  still holds the original. Resolve or `git checkout --` the file first — do not
  pop another entry on top.
- **`pop` applies `stash@{0}`, which may not be the entry you expect.** A
  `pull --rebase --autostash` or a killed commit hook can leave an unrelated
  `autostash` — possibly an *older* file version — at `stash@{0}`. Check
  `git stash list` identity before and after, and prefer
  `git stash apply <sha>` to a bare `pop`.
- **A dropped entry is still a stash commit**, but `drop` removes it from the
  stash reflog, so `git stash list` and `git log -g refs/stash` no longer show
  it. Find it among the unreachable commits, whose subject starts with
  `WIP on` or `On <branch>:`, then put it back with
  `git stash store -m recovered <sha>`:

  ```
  git log --no-walk --format='%H %ci %s' $(git fsck --unreachable --no-reflogs | grep -oE 'commit [0-9a-f]+' | cut -d' ' -f2)
  ```

- **A commit hook that timed out mid-run can own the stash.** If a git state
  changed while a hook was killed, look for `autostash`/`auto-checkpoint`
  entries before assuming the work was never stashed.

## Worked example

A commit's pre-commit run timed out; the dirty file it was checking was gone
afterwards, and `git status` showed a clean tree. The search in
*Search unreachable objects by content* found it in about three seconds: `git fsck --unreachable` listed ~7k blobs, the content phrase
matched 3, and the one whose diffstat read `2 insertions(+), 15 deletions(-)` —
the change's size, recorded before searching — was restored by hash and
verified. The decisive detail was that a diff header captured earlier in the
session named the post-edit blob (the captured-hash route in *Identify the
right blob*), which turned "probably this one" into proof.

## Boundaries

- An unreachable blob has no path, so a restore location comes from the user or
  from matching the content against a known file.
- Nothing recovers work that was never in this repository's object database:
  files deleted before `git add`, work in another clone, or objects already
  pruned. Check the editor's local history before concluding.
