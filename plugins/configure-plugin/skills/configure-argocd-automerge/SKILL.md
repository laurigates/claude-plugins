---
created: 2026-02-03
modified: 2026-12-23
reviewed: 2026-12-23
description: "argocd-automerge.yml: auto-create and merge PRs from ArgoCD Image Updater's image-updater-** branches. Use when setting up that workflow or checking its PAT permissions."
allowed-tools: Glob, Grep, Read, Write, Edit, TodoWrite
args: "[--check-only] [--fix]"
argument-hint: "[--check-only] [--fix]"
name: configure-argocd-automerge
---

# /configure:argocd-automerge

Configure GitHub Actions workflow to automatically create and merge PRs from ArgoCD Image Updater branches.

**What this gives away:** anyone who can push a branch named `image-updater-**`
gets their change merged into `main` without a human looking at it. The workflow
opens the PR, approves it as `github-actions[bot]` and turns on auto-merge,
whoever pushed the branch and whatever files it changes. Only the required
checks stand in between.

## When to Use This Skill

| Use this skill when... | Use another approach when... |
|------------------------|------------------------------|
| Setting up auto-merge for ArgoCD Image Updater branches | Configuring ArgoCD application definitions |
| Checking if `image-updater-**` branches have auto-merge | Managing general GitHub Actions workflows (`/configure:workflows`) |
| Creating the `argocd-automerge.yml` workflow from scratch | Setting up container builds (`/configure:container`) |
| Verifying PAT and permissions for auto-merge workflows | Configuring branch protection rules manually |
| Updating an existing ArgoCD auto-merge workflow | Configuring Kubernetes deployments (`/configure:skaffold`) |

## Context

- Workflows dir: !`find . -maxdepth 2 -type d -path './.github/workflows'`
- Existing automerge workflow: !`find . -path '*/.github/workflows/*' -maxdepth 3 \( -name '*argocd*automerge*' -o -name '*automerge*argocd*' \)`
- Image updater branches: !`git branch -r --list 'origin/image-updater-*'`
- Auto-merge workflow: !`find . -path '*/.github/workflows/*' -maxdepth 3 -name 'argocd-automerge.yml'`

## Parameters

Parse from command arguments:

- `--check-only`: Report status without offering fixes
- `--fix`: Create or update workflow automatically

## Execution

Execute this ArgoCD auto-merge workflow configuration:

### Step 1: Detect existing workflow

1. Check for `.github/workflows/` directory
2. Search for existing ArgoCD auto-merge workflow files
3. Check for `image-updater-**` branch pattern handling in any workflow

### Step 2: Check compliance

Validate the workflow against these standards:

| Check | Standard | Severity |
|-------|----------|----------|
| Workflow exists | argocd-automerge.yml | FAIL if missing |
| checkout action | v7 | WARN if older |
| Permissions | contents: write, pull-requests: write | FAIL if missing |
| Branch pattern | `image-updater-**` | WARN if different |
| Auto-merge | squash merge | INFO |

### Step 3: Report results

Print a status report:

```
ArgoCD Auto-merge Workflow Status
======================================
Workflow: .github/workflows/argocd-automerge.yml

Status:
  Workflow exists     [PASS|FAIL]
  checkout action     [version]         [PASS|WARN]
  Permissions         [explicit|missing] [PASS|FAIL]
  Branch pattern      [pattern]         [PASS|WARN]
  Auto-merge          [strategy]        [PASS|INFO]

Overall: [PASS|FAIL|WARN]
```

If `--check-only`, stop here.

### Step 4: Configure workflow (if requested)

First tell the user, in the report and before writing the file: "Anyone who can
push an `image-updater-**` branch to this repository will get it merged into
`main` without human review." Name the ruleset under
[Who can push the branches](#who-can-push-the-branches) as the way to limit it.

If `--fix` flag is set or user confirms, create or update `.github/workflows/argocd-automerge.yml` with the standard template:

```yaml
name: "Image Updater: Auto-merge"

on:
  push:
    branches:
      - 'image-updater-**'

permissions:
  contents: write
  pull-requests: write

jobs:
  create-and-merge:
    runs-on: ubuntu-latest
    env:
      GH_REPO: ${{ github.repository }}
      BRANCH: ${{ github.ref_name }}
    steps:
      - name: Checkout repository
        uses: actions/checkout@v7.0.1

      - name: Create Pull Request
        env:
          GH_TOKEN: ${{ secrets.AUTO_MERGE_PAT || secrets.GITHUB_TOKEN }}
        run: |
          url=$(gh pr list --head "$BRANCH" --state open --json url --jq '.[0].url // empty')
          if [ -z "$url" ]; then
            url=$(gh pr create \
              --base main \
              --head "$BRANCH" \
              --title "chore(deps): update container image" \
              --body "Automated image update by argocd-image-updater. Branch: $BRANCH")
          fi
          echo "PR: $url"

      - name: Approve PR
        # GITHUB_TOKEN approves the PR that AUTO_MERGE_PAT opened
        env:
          GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}
        run: gh pr review --approve "$BRANCH"
        continue-on-error: true

      - name: Enable auto-merge
        env:
          GH_TOKEN: ${{ secrets.AUTO_MERGE_PAT || secrets.GITHUB_TOKEN }}
        run: gh pr merge --auto --squash "$BRANCH"
```

## Configuration Notes

### Tokens

Two identities are needed: one opens the PR, the other approves it, because
GitHub rejects a self-approval.

| Step | Token | Why |
|------|-------|-----|
| Create | `AUTO_MERGE_PAT` (or a GitHub App token) | Workflow runs on a PR opened by `GITHUB_TOKEN` wait for a maintainer's approval, so required checks never start and auto-merge never fires |
| Approve | `GITHUB_TOKEN` | A different identity from the author |
| Merge | `AUTO_MERGE_PAT` (or a GitHub App token) | A merge made by `GITHUB_TOKEN` starts no `push` workflows on `main` |

Without `AUTO_MERGE_PAT` the template falls back to `GITHUB_TOKEN` for every
step. It then works unattended only where `main` requires neither checks nor an
approval.

`AUTO_MERGE_PAT` is a fine-grained PAT with contents and pull-requests write on
the repository (or a classic one with `repo`).

### Who can push the branches

Every account, app and deploy key with write access can push an
`image-updater-**` branch, and so can a workflow with `contents: write`. To limit
the unreviewed merge to Image Updater, add a branch ruleset for
`image-updater-**` that restricts creations and updates, with Image Updater's
identity as the only bypass actor. Without that ruleset, use this workflow only
where everyone with write access may change `main` unreviewed.

### Repository Settings

- General → Pull Requests → **Allow auto-merge**
- Actions → General → **Allow GitHub Actions to create and approve pull requests**
  (the approve step needs it, and so does the `GITHUB_TOKEN` fallback)

### Branch Protection

Ensure branch protection allows:
- Auto-merge when checks pass
- Bypass for the workflow (if using CODEOWNERS)

### Customization

| Setting | Default | Alternatives |
|---------|---------|--------------|
| Base branch | `main` | `master`, `develop` |
| Merge strategy | `--squash` | `--merge`, `--rebase` |
| PR title | `chore(deps): update container image` | Custom format |

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick status check | `/configure:argocd-automerge --check-only` |
| Auto-create workflow | `/configure:argocd-automerge --fix` |
| List image-updater branches | `git branch -r --list 'origin/image-updater-*'` |
| Verify workflow exists | `find .github/workflows -name '*argocd*automerge*' 2>/dev/null` |

## Flags

| Flag | Description |
|------|-------------|
| `--check-only` | Report status without offering fixes |
| `--fix` | Create/update workflow automatically |

## See Also

- `/configure:workflows` - GitHub Actions CI/CD workflows
- `/configure:container` - Container infrastructure
- `ci-workflows` skill - Workflow patterns
