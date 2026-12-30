---
name: git-cli-agentic
description: "Machine-readable git output for scripts: status --porcelain=v2, diff --numstat, log --format placeholders, ahead/behind counts. Use when a script or agent parses git state, not to make a commit."
user-invocable: false
allowed-tools: Bash(git status *), Bash(git diff *), Bash(git log *), Bash(git branch *), Bash(git rev-list *), Bash(git rev-parse *), Bash(git add *), Bash(git push *), Read
created: 2025-01-16
modified: 2026-12-30
reviewed: 2026-12-27
---

# Git CLI Agentic Patterns

## When to Use This Skill

| Use this skill when... | Use the alternative when... |
|---|---|
| Writing scriptable `git status/diff/log` calls in porcelain or `--format` mode | Use `gh-cli-agentic` for `gh` JSON queries against the GitHub API |
| Needing `--porcelain=v2` status, `--numstat` diff counts, or custom `--format` log placeholders | Use `git-commit-workflow` for staging conventions and commit message structure |
| Reading ahead/behind counts and other branch tracking info | Use `git-branch-pr-workflow` for the broader branch + PR design choices |
| Producing deterministic output for parsers and downstream tooling | Use `git-derive-docs` to mine commit history for rules/PRDs/ADRs/PRPs |

This skill holds only what is easy to get wrong. It leaves out ordinary git usage.

## Status

`git status --porcelain=v2 --branch` gives the branch, its upstream and the
changes in one stable format. `--short` follows user config; do not parse it.

```
# branch.head <branch>
# branch.upstream <upstream>
# branch.ab +<ahead> -<behind>
1 <XY> <sub> <mH> <mI> <mW> <hH> <hI> <path>
2 <XY> <sub> <mH> <mI> <mW> <hH> <hI> <X><score> <path><tab><origPath>
u <XY> <sub> <m1> <m2> <m3> <mW> <h1> <h2> <h3> <path>
? <path>
```

- A rename line (`2`) has the new path first, then a tab and the old one.
- Paths can contain spaces: take everything after the fixed fields, not one field.

| Question | Command |
|---|---|
| Any change, untracked files included? | `git status --porcelain --untracked-files=normal` prints something; without the flag, `status.showUntrackedFiles=no` hides new files |
| Any change to tracked files, staged or not? | `git diff --quiet HEAD` exits 1 |

Plain `git diff --quiet` misses staged changes.

## Diff

`git diff --numstat` prints `<added><tab><deleted><tab><path>`; add `--cached` for
the index only or `HEAD` for staged and unstaged together. For what a branch
changed, use three dots: `origin/main...HEAD`.

### Pathspecs: use `:(glob)` for `**`

Without magic, `*` matches across `/` and `**` is just two of them, so a filter
can silently miss files:

| Pathspec | `src/proxy.ts` | `src/lib/a.ts` |
|----------|:---:|:---:|
| `'src/**/*.ts'` | no (needs a second `/`) | yes |
| `':(glob)src/**/*.ts'` | yes | yes |
| `'src/*.ts'` | yes | yes (`*` crosses `/`) |
| `':(glob)src/*.ts'` | yes | no |

```bash
git diff --name-only origin/main...HEAD -- ':(glob)src/**/*.ts'
```

The miss gives no error, only a shorter list. Test a new pathspec against a
repository with both top-level and nested matches.

## Log and tracking

```bash
git log --format='%H%x09%s' -n 10
git branch --format='%(refname:short) %(upstream:short) %(upstream:track)'

# Prints <behind><tab><ahead>: the left side is origin/main
git rev-list --left-right --count origin/main...HEAD
```

## Staging, committing, pushing

- Stage by path (`git add src/a.ts src/b.ts`). Bulk staging also takes another
  agent's uncommitted work in a shared checkout.
- In a commit message heredoc with a quoted delimiter (`<<'EOF'`), write
  backticks, `$` and `\` as they are. A backslash before them ends up in the message.
- A push refspec takes one commit, not a range:
  `git push origin <sha>:refs/heads/feature-branch`.
- The parent repository of a submodule is
  `git rev-parse --show-superproject-working-tree`; `--show-toplevel` returns
  the submodule.

## Error Handling in Context

A `## Context` command that exits non-zero stops the skill from loading. `2>/dev/null` hides the message but not the exit code; end a command that may fail with `|| true`. These exit 0 in any repository:

```markdown
- Git status: !`git status --porcelain=v2 --branch`
- Current branch: !`git branch --show-current`
- Remote URL: !`git remote -v`
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Status with branch and counts | `git status --porcelain=v2 --branch` |
| Changed files on a branch | `git diff --name-status origin/main...HEAD` |
| Staged line counts | `git diff --cached --numstat` |
| Recent commits | `git log --format='%h %s' -n 5` |
