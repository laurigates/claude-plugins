---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
description: "Set up .pre-commit-config.yaml: hooks for the project type at current revs. Use when installing pre-commit in a repo, auditing stale hook revs, or migrating to pre-commit."
allowed-tools: Glob, Grep, Read, Write, Edit, Bash(find *), Bash(pre-commit install *), Bash(pre-commit autoupdate *), Bash(pre-commit validate-config *), Bash(cp .pre-commit-config.yaml /tmp/pc.yaml), Bash(diff *), Bash(grep *), Bash(sed *), AskUserQuestion, TodoWrite, WebSearch, WebFetch
args: "[--check-only] [--fix] [--type <frontend|typescript|infrastructure|python>]"
argument-hint: "[--check-only] [--fix] [--type <frontend|typescript|infrastructure|python>]"
name: configure-pre-commit
---

# /configure:pre-commit

Check and configure pre-commit hooks against project standards.

## When to Use This Skill

| Use this skill when... | Use another approach when... |
|------------------------|------------------------------|
| Setting up or validating pre-commit hooks | Project doesn't use pre-commit framework (use git hooks directly) |
| Checking compliance with project standards | Just running hooks manually (use `pre-commit run` command) |
| Installing project-type-specific hooks | Hooks are already properly configured |
| Migrating to pre-commit framework | Simple project with no quality checks needed |
| Updating hook configurations for detected tools | Need to disable pre-commit entirely |

## Context

- Pre-commit config: !`find . -maxdepth 1 -name '.pre-commit-config.yaml'`
- Project standards: !`find . -maxdepth 1 -name '.project-standards.yaml'`
- Has terraform: !`find . -maxdepth 2 \( -name '*.tf' -o -type d -name 'terraform' \) -print -quit`
- Has helm: !`find . -maxdepth 2 -type d -name 'helm' -print -quit`
- Has package.json: !`find . -maxdepth 1 -name 'package.json'`
- Has pyproject.toml: !`find . -maxdepth 1 -name 'pyproject.toml'`

## Parameters

Parse from `$ARGUMENTS`:

- `--check-only`: Report status without offering fixes
- `--fix`: Apply all fixes automatically without prompting
- `--type <type>`: Override project type detection (`frontend`, `typescript`, `infrastructure`, `python`)

## Execution

Execute this pre-commit compliance check:

### Step 1: Detect project type

1. Read `.project-standards.yaml` for `project_type` field if it exists
2. If not found, auto-detect:
   - **infrastructure**: Has `terraform/`, `helm/`, `argocd/`, or `*.tf` files
   - **frontend**: Has `package.json` with vue/react dependencies
   - **typescript**: Has any other `package.json` (`node` in an older standards file means the same). Use the frontend template without `helmlint`
   - **python**: Has `pyproject.toml` or `requirements.txt`
3. Apply `--type` flag override if provided

### Step 2: Check configuration file

1. If `.pre-commit-config.yaml` is missing: report FAIL, offer to create from template
2. If it exists: read and parse the configuration

### Step 3: Verify hook versions against latest releases

**CRITICAL**: Take the latest revs from the tool, not from a pinned list or memory. After writing or auditing the config, run `pre-commit autoupdate`, then `pre-commit validate-config .pre-commit-config.yaml`. A new config written from a template with older revs moved `pre-commit-hooks` v5.0.0 to v6.0.0, `conventional-pre-commit` v4.3.0 to v4.5.0 and `actionlint` v1.7.7 to v1.7.12 in one run.

`autoupdate` takes the newest tag **reachable from the hook repo's default branch** (git describe on its HEAD), not the newest release. A release tagged off a side branch is invisible to it, so it can propose a *downgrade*: gitleaks v8.30.1 is not on gitleaks' `master`, and autoupdate turns a current `v8.30.1` into `v8.30.0`. It also proposes pre-releases (helm-docs v1.16.1 → v1.17.0-rc1). Reject every proposed rev that is older than the one in the config or a pre-release, and keep the current rev.

`autoupdate` cannot resolve a `repo: local` hook; read a local hook's version from where it is pinned (for a Biome hook, `package.json`). Use WebSearch or WebFetch on a hook repo's releases page only when `autoupdate` fails for it. For `--check-only`, run it on a copy (`cp .pre-commit-config.yaml /tmp/pc.yaml && pre-commit autoupdate --config /tmp/pc.yaml`, then `diff .pre-commit-config.yaml /tmp/pc.yaml`), so the audit writes nothing.

### Step 4: Analyze compliance

Compare existing configuration against the project standards in [REFERENCE.md](REFERENCE.md):

**Required Base Hooks (All Projects):**
- `pre-commit-hooks` v5.0.0+ with: trailing-whitespace, end-of-file-fixer, check-yaml, check-json, check-merge-conflict, check-added-large-files
- `conventional-pre-commit` v4.3.0+ with commit-msg stage
- `default_install_hook_types` listing `pre-commit` and `commit-msg`, plus `default_stages: [pre-commit]` whenever `commit-msg` is installed. Flag a missing `default_stages` as WARN: without it every unstaged file hook runs at both installed stages, so each commit runs the hook list twice

**Frontend-specific:**
- `biome` (pre-commit) v2.0.0+, `rev` equal to the version in `package.json` and no `additional_dependencies`; or a local hook that runs the `package.json` version
- `helmlint` (if helm/ directory exists)

**Infrastructure-specific:**
- `tflint`, `helmlint` (gruntwork v0.1.29+)
- `actionlint` v1.7.7+
- `helm-docs` v1.14.2+
- `gitleaks` v8.22.1+

**Python-specific:**
- `ruff-pre-commit` v0.11.10+ (ruff-check, ruff-format; the `ruff` id is a legacy alias of `ruff-check`)
- `gitleaks` v8.22.1+

### Step 5: Generate compliance report

Print a report in this format:

```
Pre-commit Compliance Report
================================
Project Type: [type] ([detected|override])
Config File: .pre-commit-config.yaml ([found|missing])

Hook Status:
  [hook-name]     [version]   [PASS|WARN|FAIL] ([details])

Hook Types:
  default_install_hook_types  [pre-commit, commit-msg]  [PASS|FAIL]
  default_stages              [pre-commit]              [PASS|WARN] (missing: file hooks run twice per commit)

Outdated Hooks:
  - [hook]: [current] -> [standard]

Overall: [N] issues found
```

### Step 6: Apply fixes (if requested)

If `--fix` flag is set or user confirms:

1. **Missing config file**: Create from standard template for detected project type
2. **Missing hooks**: Add required hooks with standard versions
3. **Outdated versions**: Update `rev:` values to standard versions
4. **Missing hook types**: Add `default_install_hook_types` with `pre-commit` and `commit-msg`, and `default_stages: [pre-commit]` beside it. Keep the explicit `stages: [commit-msg]` on conventional-pre-commit or commitizen hooks

After modification, run `pre-commit install --install-hooks`. `default_install_hook_types` makes that one command install both hook types; see [REFERENCE.md](REFERENCE.md) for why `default_stages` is needed.

### Step 7: Update standards tracking

Update or create `.project-standards.yaml`:

```yaml
standards_version: "2025.1"
project_type: "[detected]"
last_configured: "[timestamp]"
components:
  pre-commit: "2025.1"
checked:
  pre-commit: "[YYYY-MM-DD]"
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Check if pre-commit installed | `command -v pre-commit >/dev/null 2>&1 && echo "installed" \|\| echo "missing"` |
| Validate config syntax | `pre-commit validate-config .pre-commit-config.yaml 2>&1` |
| List configured hooks | `grep -E '^\s+- id:' .pre-commit-config.yaml 2>/dev/null \| sed 's/.*id:[[:space:]]*//'` |
| Check hook versions without editing the config | `cp .pre-commit-config.yaml /tmp/pc.yaml && pre-commit autoupdate --config /tmp/pc.yaml 2>&1` |
| Quick compliance check | `/configure:pre-commit --check-only` |
| Auto-fix configuration | `/configure:pre-commit --fix` |

## Flags

| Flag | Description |
|------|-------------|
| `--check-only` | Report status without offering fixes |
| `--fix` | Apply all fixes automatically without prompting |
| `--type <type>` | Override project type detection (frontend, typescript, infrastructure, python) |

## Error Handling

- **No git repository**: Write the config, but `pre-commit install` and `pre-commit run` fail outside a git repository; tell the user to initialise one first
- **Invalid YAML**: Report parse error, offer to replace with template
- **Unknown hook repos**: Skip (do not remove custom hooks)
- **Permission errors**: Report and suggest manual fix

## See Also

- `/configure:all` - Run all compliance checks
- `/configure:status` - Quick compliance overview
- [REFERENCE.md](REFERENCE.md) - Canonical hook list, pinned versions, per-project-type configurations
