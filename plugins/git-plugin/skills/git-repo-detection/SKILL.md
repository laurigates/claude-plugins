---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: git-repo-detection
description: "Detect GitHub repo owner/name from git remotes. Use when needing the owner/repo identifier for GitHub CLI or API calls, especially across multiple repos."
user-invocable: false
allowed-tools: Bash(git remote -v), Bash(git remote get-url *), Bash(git remote show *), Bash(git rev-parse *), Bash(sed *), Bash(cut *), Bash(grep *), Bash(gh repo view *), Bash(gh issue list *), Bash(gh pr list *), Read, Grep
---

# Git Repository Detection

## When to Use This Skill

| Use this skill when... | Use the alternative when... |
|---|---|
| Extracting `owner/repo` from a git remote (HTTPS or SSH URL) for `gh` calls | Use `gh-cli-agentic` once you already have the `owner/repo` identifier |
| Handling GitHub Enterprise host URLs alongside github.com | Use `git-fork-workflow` when the question is fork vs upstream identification |
| Resolving the repo identifier to pass with `gh -R` to avoid remote-required errors | Use `git-cli-agentic` for raw `git remote -v` parsing if you need URL details |
| Detecting which repo a script is running inside before issuing API calls | Use `git-coworker-check` to detect concurrent agents in the same checkout |

Expert knowledge for detecting and extracting GitHub repository information from git remotes, including repository name, owner, and full identifiers.

## Core Expertise

**Repository Identification**
- Extract owner and repository name from git remotes
- Parse GitHub URLs (HTTPS and SSH)
- Handle GitHub Enterprise URLs
- Format as `owner/repo` for CLI/API usage

**URL Parsing**
- Parse HTTPS URLs: `https://github.com/owner/repo.git`
- Parse SSH URLs: `git@github.com:owner/repo.git`
- Handle custom domains: `https://github.enterprise.com/owner/repo.git`
- Clean `.git` suffix and extra paths

## Essential Commands

### Get Remote URLs

```bash
# List all remotes
git remote -v

# Get origin URL
git remote get-url origin

# Get specific remote
git remote get-url upstream

# Show remote details
git remote show origin
```

### Extract owner/repo

One expression handles HTTPS, SSH, `ssh://` with a port and Enterprise hosts,
with or without the `.git` suffix or a trailing slash:

```bash
REPO=$(git remote get-url origin | sed -E 's,(\.git)?/?$,,; s,.*[:/]([^/:]+/[^/]+)$,\1,')
OWNER=${REPO%%/*}
NAME=${REPO##*/}
echo "$REPO"
```

> A pattern that requires a literal `.git` (`s/.*\/\(.*\)\.git/\1/`) returns the
> whole URL unchanged when the remote has no suffix, and exits 0.

## URL Format Examples

### HTTPS URLs

```bash
# Standard GitHub
https://github.com/owner/repo.git
# Extract: owner/repo

# Without .git suffix
https://github.com/owner/repo
# Extract: owner/repo

# GitHub Enterprise
https://github.company.com/owner/repo.git
# Extract: owner/repo
```

### SSH URLs

```bash
# Standard SSH
git@github.com:owner/repo.git
# Extract: owner/repo

# SSH over the HTTPS port
ssh://git@ssh.github.com:443/owner/repo.git
# Extract: owner/repo

# Enterprise SSH
git@github.company.com:owner/repo.git
# Extract: owner/repo
```

## Let gh Resolve It

Inside a clone, `gh` resolves the repository itself and follows renames, which
a parsed URL does not:

```bash
gh repo view --json nameWithOwner --jq .nameWithOwner
```

In a fork with several remotes it answers for the repository chosen with
its `set-default` subcommand, which can be the upstream. Parse the `origin` URL when
the fork itself is what you need.

## Real-World Usage

### With GitHub CLI

```bash
# Get repo identifier for gh commands
REPO=$(git remote get-url origin | sed -E 's,(\.git)?/?$,,; s,.*[:/]([^/:]+/[^/]+)$,\1,')

# Use with gh
gh repo view "$REPO"
gh issue list --repo "$REPO"
gh pr list --repo "$REPO"

# Or use current directory (gh auto-detects)
gh repo view
```

For API usage, multiple remotes, scripts, aliases, and integration examples, see [REFERENCE.md](REFERENCE.md).

## Edge Cases

| Case | Check |
|------|-------|
| No remote | `git remote get-url origin &>/dev/null` |
| Non-GitHub | `git remote get-url origin \| grep -q github.com` |
| Multiple remotes | Use `git remote get-url upstream` for fork source |
| Submodule | Inside a submodule `origin` is the submodule's own remote. For the parent: `git -C "$(git rev-parse --show-superproject-working-tree)" remote get-url origin` |

## Quick Reference

| Purpose | Command |
|---------|---------|
| Full identifier (owner/repo) | `git remote get-url origin \| sed -E 's,(\.git)?/?$,,; s,.*[:/]([^/:]+/[^/]+)$,\1,'` |
| Owner only | `${REPO%%/*}` |
| Name only | `basename "$(git remote get-url origin)" .git` |
| Is GitHub? | `git remote get-url origin \| grep -q github.com` |
| Validate in git repo | `git rev-parse --git-dir &>/dev/null` |
| List remotes | `git remote -v` |
| Set origin | `git remote set-url origin git@github.com:owner/repo.git` |

## Troubleshooting

| Problem | Fix |
|---------|-----|
| Remote not found | `git remote add origin git@github.com:owner/repo.git` |
| Wrong remote | `git remote set-url origin <correct-url>` |
| Parse failure | Check raw URL: `git remote get-url origin` |

## Related Skills

- **gh-cli-agentic** - Use the extracted name in `gh` and `gh api` calls
- **github-actions-inspection** - Pass repo to gh CLI commands
- **git-fork-workflow** - Tell the fork from its upstream
