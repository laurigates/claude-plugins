# Git Branch PR Workflow — Reference

Detailed troubleshooting, safe-operation guidelines, and recovery workflows for `git-branch-pr-workflow`.

## Troubleshooting

### Branch Diverged from Remote

```bash
# Pull with rebase to maintain linear history
git pull --rebase origin feat/branch-name
```

**Note:** `git reset --hard` is rarely needed. After you rebased or amended the branch yourself, the remote commits are your own old ones: push with `--force-with-lease` instead of pulling.

### Committed to Main (Expected Workflow)

With main-branch development, committing to main is the expected workflow:

```bash
# Commits are already on main - just push to remote feature branch
git push origin main:feat/new-feature

# Create PR using GitHub MCP (head: feat/new-feature, base: main)

# After the PR is merged
git pull --rebase origin main
```

A squash or rebase merge puts **new** commits on the remote main, so local main
has diverged from it and a plain `git pull` stops with "Need to specify how to
reconcile divergent branches". `--rebase` replays the local commits, finds their
content already upstream and drops them. Only a merge-commit merge
fast-forwards.

If the rebase conflicts (main changed the same lines after the merge), and
`git log origin/main..main` shows only commits the PR contained,
`git rebase --skip` each of them.

### Rebase Conflicts Are Too Complex

```bash
# Abort rebase and use merge instead
git rebase --abort
git merge main
```

## Safe Operations

### Recognizing Normal States

These states are expected during development - proceed confidently:

| State | Meaning | Action |
|-------|---------|--------|
| Unstaged changes after pre-commit | Formatters modified files | Re-stage the same paths and continue |
| Modified files after running formatters | Expected auto-fix behavior | Stage before committing |
| Pre-commit exit code 1 | Files were modified | Stage modifications, re-run pre-commit |
| Branch behind remote | Remote has newer commits | Pull or rebase as appropriate |

### Confirmation-Required Commands

Request user confirmation before running destructive commands:

```bash
# These require explicit user approval:
git branch -D          # "Delete unmerged local branch X?"
git push origin --delete  # "Delete remote branch X?"
git reset --hard       # "Discard uncommitted changes?"
git clean -fd          # "Remove untracked files?"
```

### When State is Unclear

When encountering unexpected state:
1. Run diagnostic commands (`git status`, `git log --oneline -5`)
2. Report findings clearly
3. Present options and wait for guidance

## Recovery Workflows

### Pre-commit Modifies Files

This is normal formatter/linter behavior:

```bash
# 1. Check what changed
git status

# 2. Re-stage the paths of this commit that the hooks changed
git add <paths>

# 3. Continue with commit
git commit -m "feat(feature): description"
```

### Push Rejected (Non-Fast-Forward)

Remote has newer commits:

```bash
# Option 1: Rebase local changes on top (preferred for linear history)
git pull --rebase origin <branch>

# Option 2: Merge remote changes
git pull origin <branch>

# Option 3: Overwrite remote (your branch only, use cautiously)
git push --force-with-lease
```

### Commit Fails

1. Read the error message
2. Common causes:
   - Pre-commit hooks failed → Fix issues and retry
   - No staged changes → Stage files first
   - Empty commit message → Provide message
3. Fix the underlying issue and retry
