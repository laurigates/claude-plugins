---
name: git-rebase-patterns
description: "Advanced git rebase — linear history, stacked PRs, --update-refs, --onto. Use when rebasing branches, cleaning history, managing PR stacks, or fixing merge-heavy branches."
user-invocable: false
allowed-tools: Bash(git rebase *), Bash(git fetch *), Bash(git switch *), Bash(git pull *), Bash(git log *), Bash(git merge *), Bash(git add *), Bash(git commit *), Bash(git reflog), Read
created: 2026-01-30
modified: 2026-12-23
reviewed: 2026-12-23
---

# Git Rebase Patterns

Advanced rebase techniques for maintaining linear history, managing stacked PRs, and cleaning up commit history.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|------------------------|---------------------------|
| Rebasing feature branches onto updated main | Creating branches → `git-branch-naming` |
| Cleaning up commit history before PR | Creating PRs → `git-branch-pr-workflow` |
| Managing stacked PRs (PR chains) | Simple commits → `git-commit-workflow` |
| Converting merge-heavy branches to linear | Basic git operations → `git-cli-agentic` |

## Linear History Basics

### Trunk-Based Development

```bash
# Feature branch lifecycle (keep short - max 2 days)
git switch main
git pull origin main
git switch -c feat/user-auth

# Daily rebase to stay current
git switch main && git pull
git switch feat/user-auth
git rebase main

# Interactive cleanup before PR
git rebase -i main
# Squash, fixup, reword commits for clean history

# Push and create PR
git push -u origin feat/user-auth
```

### Squash Merge Strategy

Maintain linear main branch history:

```bash
# Manual squash merge
git switch main
git merge --squash feat/user-auth
git commit -m "feat: add user authentication system

- Implement JWT token validation
- Add login/logout endpoints
- Create user session management

Refs #123"
```

### Interactive Rebase Workflow

Clean up commits before sharing:

```bash
# Rebase last 3 commits
git rebase -i HEAD~3

# Common rebase commands:
# pick   = use commit as-is
# squash = combine with previous commit
# fixup  = squash without editing message
# reword = change commit message
# drop   = remove commit entirely

# Example rebase todo list:
pick a1b2c3d feat: add login form
fixup d4e5f6g fix typo in login form
squash g7h8i9j add form validation
reword j1k2l3m implement JWT tokens
```

## Advanced Rebase Flags

### Linearizing a Branch With Merges

A plain `git rebase` already does both cleanups: it drops merge commits, and it
skips commits whose patch is already upstream. No flag is needed.

```bash
# Scenario: You merged main into your branch a few times
git log --oneline
# abc123 Merge branch 'main' into feat/auth
# def456 feat: add login endpoint
# 789abc Merge branch 'main' into feat/auth
# 012def feat: add user validation

git fetch origin
git rebase origin/main

# Result: Linear history with just your feature commits
# def456' feat: add login endpoint
# 012def' feat: add user validation
```

Conflicts you resolved in a merge commit come back, because the merge commit
that held the resolution is dropped. `git config rerere.enabled true` before the
merges lets git replay them. `--rebase-merges` keeps the merge commits.

**Use when** converting a merge-heavy branch to linear history before a PR.

### Reapply Cherry-Picks (`--reapply-cherry-picks`)

This flag turns the duplicate check **off**: git replays every commit instead of
first comparing patch IDs with upstream. It does not clean anything up.

| | Default | `--reapply-cherry-picks` |
|---|---|---|
| Commit already upstream | Skipped, with a warning | Replayed; dropped if it becomes empty, conflicts if upstream changed the same lines since |
| Cost | Reads every upstream commit since the fork point | Skips that read |

**Use when** the upstream range is very large, a partial clone would have to
download it, or a commit that was reverted upstream must be applied again.

### Update Refs (`--update-refs`)

**Problem:** With stacked PRs (PR chains), rebasing one branch requires manually rebasing all dependent branches. Moving commits between branches in the stack is painful.

**Solution:** `--update-refs` automatically updates all branches in the chain when you rebase. Combined with interactive rebase, you can reorganize commits across your entire PR stack in one operation.

> `--update-refs` is local-only: it moves the branches but leaves the PRs, their
> bases, and the force-pushes to you. For a stack registered with GitHub,
> `gh stack rebase` / `gh stack sync` do the cascade *and* the push and PR
> update — see `git-plugin:git-stacked-prs`.

```bash
# Scenario: Stacked PRs
# main <- feat/auth-base <- feat/auth-oauth <- feat/auth-refresh

# Rebase the entire stack onto updated main
git switch feat/auth-refresh
git rebase --update-refs main

# All three branches (auth-base, auth-oauth, auth-refresh) are updated
# No manual rebasing of each branch needed

# Interactive rebase to move commits between branches
git rebase -i --update-refs main

# In the editor, move commit lines around to reorganize the stack:
# pick abc123 feat: add auth base      # Will update feat/auth-base
# pick def456 feat: add OAuth support  # Will update feat/auth-oauth
# pick ghi789 feat: add token refresh  # Will update feat/auth-refresh
```

**Stacked PR workflow with update-refs:**

```bash
# Create PR stack
git switch main
git pull origin main

# First PR: Base authentication
git switch -c feat/auth-base
# ... make commits ...
git push -u origin feat/auth-base

# Second PR: OAuth (depends on first)
git switch -c feat/auth-oauth
# ... make commits ...
git push -u origin feat/auth-oauth

# Third PR: Token refresh (depends on second)
git switch -c feat/auth-refresh
# ... make commits ...
git push -u origin feat/auth-refresh

# Main updated - rebase entire stack
git fetch origin
git switch feat/auth-refresh
git rebase --update-refs origin/main

# All branches rebased in one command
git push --force-with-lease origin feat/auth-base
git push --force-with-lease origin feat/auth-oauth
git push --force-with-lease origin feat/auth-refresh
```

**When to use:**
- Managing stacked PRs (PR chains with dependencies)
- Reorganizing commits across multiple branches
- Keeping branch hierarchies in sync during rebase

### Explicit Base Control (`--onto`)

**Problem:** Git's automatic base detection can be ambiguous or incorrect. You want precise control over where commits are rebased.

**Solution:** `--onto` explicitly specifies the new base, bypassing Git's base detection heuristics.

```bash
# Syntax: git rebase --onto <newbase> <upstream> <branch>
# Translates to: Take commits from <upstream>..<branch> and put them onto <newbase>

# Common pattern: Rebase last N commits onto a specific branch
git rebase --onto origin/develop HEAD~5
# Takes your last 5 commits and puts them on top of origin/develop
# Leave out a trailing HEAD: naming a commit instead of a branch as the last
# argument rebases a detached HEAD and leaves the branch where it was

# Example: Move feature commits from old base to new base
# Scenario: You branched from develop, but should have branched from main
git switch feat/payment
git rebase --onto main develop feat/payment
# Takes commits from develop..feat/payment and moves them onto main

# Example: Rebase specific commit range
# Move commits from abc123 to def456 onto main
git switch -c feat/moved def456
git rebase --onto main abc123^
# The ^ includes abc123 in the range

# Example: Extract commits to new branch
# You have commits on feat/auth that should be on separate branch
git switch -c feat/auth-ui feat/auth  # Create new branch
git rebase --onto main feat/auth~3 feat/auth-ui
# Takes last 3 commits from feat/auth and puts them on main
```

**Common --onto patterns:**

| Pattern | Command | Use Case |
|---------|---------|----------|
| Last N commits on trunk | `git rebase --onto origin/main HEAD~N` | Rebase recent work onto updated trunk |
| Change branch base | `git rebase --onto <new-base> <old-base>` | Fix branch created from wrong base |
| Extract commit range | `git switch -c <new> <end> && git rebase --onto <target> <start>^` | Move specific commits to new location |
| Interactive with onto | `git rebase -i --onto <base> HEAD~N` | Clean up and rebase last N commits |

**When to use:**
- When you don't trust Git's automatic base detection
- Rebasing a specific number of recent commits (`HEAD~N` pattern)
- Changing the base of a branch after it was created
- Extracting a subset of commits to a new location

### Combining Advanced Flags

These flags work together for powerful workflows:

```bash
# Interactive rebase with explicit base and branch updates
git rebase -i --onto origin/main HEAD~10 --update-refs

# Clean up merged history and update dependent branches
git rebase --update-refs --onto origin/develop origin/main
```

## Conflict Resolution

```bash
# When rebase conflicts occur
git rebase main
# Fix conflicts in editor
git add resolved-file.txt
git rebase --continue

# If rebase gets messy, abort and merge instead
git rebase --abort
git merge main
```

## Safe Force Pushing

```bash
# Always use --force-with-lease to prevent overwriting others' work
git push --force-with-lease origin feat/branch-name

# Never force push to main/shared branches
# Use this alias for safety:
git config alias.pushf 'push --force-with-lease'
```

## Quick Reference

| Operation | Command |
|-----------|---------|
| Rebase onto main | `git rebase main` |
| Interactive rebase | `git rebase -i HEAD~N` |
| Drop merges and already-merged commits | `git rebase origin/main` |
| Rebase stacked PRs | `git rebase --update-refs main` |
| Rebase last N commits | `git rebase --onto origin/main HEAD~N` |
| Change branch base | `git rebase --onto <new> <old>` |
| Abort failed rebase | `git rebase --abort` |
| Continue after conflict | `git rebase --continue` |
| Skip problematic commit | `git rebase --skip` |

## Troubleshooting

### Rebase Conflicts Are Too Complex

```bash
# Abort rebase and use merge instead
git rebase --abort
git merge main
```

### Branch Diverged from Remote

```bash
# Pull with rebase to maintain linear history
git pull --rebase origin feat/branch-name

# Or reset if local changes can be discarded
git fetch origin
git reset --hard origin/feat/branch-name
```

### Lost Commits After Rebase

```bash
# Find lost commits in reflog
git reflog

# Restore to previous state
git reset --hard HEAD@{N}
```
