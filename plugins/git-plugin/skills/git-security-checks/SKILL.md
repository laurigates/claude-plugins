---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-22
name: git-security-checks
description: "Pre-commit security validation and secret detection via gitleaks. Use when scanning for secrets, setting up gitleaks, or configuring .gitleaks.toml pre-commit security."
user-invocable: false
allowed-tools: Bash(bash ${CLAUDE_PLUGIN_ROOT}/skills/git-security-checks/scripts/security-scan.sh *), Bash(gitleaks *), Bash(jq *), Bash(sort *), Bash(uniq *), Bash(pre-commit run *), Bash(pre-commit install *), Bash(git status *), Bash(git diff *), Bash(git add *), Bash(git commit *), Read
---

# Git Security Checks

## When to Use This Skill

| Use this skill when... | Use the alternative when... |
|---|---|
| Running `gitleaks` to scan for secrets before committing | Use `git-commit-workflow` for general staging and commit-message conventions |
| Configuring `.gitleaks.toml` allowlists and pre-commit integration | Use `git-maintain` for `git fsck` integrity checks rather than secret scanning |
| Validating that no credentials leak into a PR | Use `git-fix-pr` when CI gitleaks scans fail and you need to fix them on branch |
| Setting up pre-commit hooks for credential scanning | Use `release-please-protection` to detect manual edits to release-managed files |

Expert guidance for pre-commit security validation and secret detection using gitleaks and pre-commit hooks.

## Core Expertise

- **gitleaks**: Scan for hardcoded secrets and credentials using regex + entropy analysis
- **Pre-commit Hooks**: Automated security validation before commits
- **Declarative Allowlisting**: Manage false positives via `.gitleaks.toml` configuration
- **Security-First Workflow**: Prevent credential leaks before they happen

## Quick Security Scan (Recommended)

Run the comprehensive security scan pipeline in one command:

```bash
# Full scan: git history, plus the names of all tracked files
bash "${CLAUDE_PLUGIN_ROOT}/skills/git-security-checks/scripts/security-scan.sh"

# Staged-only: check only files about to be committed
bash "${CLAUDE_PLUGIN_ROOT}/skills/git-security-checks/scripts/security-scan.sh" --staged-only
```

The script checks: gitleaks scan (`STATUS=inert_config` when `.gitleaks.toml` loads zero rules), sensitive file patterns, .gitignore coverage, high-entropy strings in diffs, and pre-commit hook status. See [scripts/security-scan.sh](scripts/security-scan.sh) for details.

## Gitleaks Workflow

### Initial Setup

```bash
# Install gitleaks (macOS)
brew install gitleaks

# Install gitleaks (Go)
go install github.com/zricethezav/gitleaks/v8@latest

# Install gitleaks (binary download)
# See https://github.com/gitleaks/gitleaks/releases

# What each command reads (gitleaks 8.19 and later)
gitleaks git .              # commits only: uncommitted changes are not scanned
gitleaks git --staged .     # the index: what the next commit adds
gitleaks dir .              # files on disk, also untracked and ignored ones
echo "$TEXT" | gitleaks stdin

# Show the findings without printing the secrets
gitleaks git --staged --redact --verbose .
```

`detect` and `protect` are the old names of these: `detect --source .` is `gitleaks git .`, and
`protect --staged` is `gitleaks git --staged .`. They still run, but are hidden from `--help`.
The exit code is 1 when something is found.

### Configuration

Create `.gitleaks.toml` for project-specific allowlists. Keep the `[extend]` block: gitleaks loads rules only from `[extend]` and `[[rules]]`, so a file with just an `[[allowlists]]` table loads zero rules and every scan reports clean. `scripts/security-scan.sh` reports that as `CONFIG=inert`.

```toml
title = "Gitleaks Configuration"

[extend]
useDefault = true

[[allowlists]]
description = "Project-wide allowlist for false positives"
paths = [
    '''test/fixtures/.*''',
    '''.*\.test\.(ts|js)$''',
]

regexes = [
    '''fake-key-for-testing''',
]
```

`regexes` are matched against the found secret, unless `regexTarget` is `"match"` or
`"line"`. Before 8.25 the table was the single `[allowlist]`, which still works.

### Pre-commit Scan Workflow

Run gitleaks before every commit:

```bash
git add src/file.ts
gitleaks git --staged .

# With a config in another place than .gitleaks.toml
gitleaks git --staged --config path/to/gitleaks.toml .
```

### Managing False Positives

Gitleaks provides declarative methods for handling false positives. Every `.gitleaks.toml` snippet in this section starts with the `[extend]` block from [Configuration](#configuration), because the file replaces the built-in ruleset rather than adding to it.

**1. Inline comments** — mark specific lines:

```bash
# This line is safe
API_KEY = "fake-key-for-testing-only"  # gitleaks:allow

# Works in any language
password = "test-fixture"  # gitleaks:allow
```

**2. Path-based exclusions** — in `.gitleaks.toml`:

```toml
[extend]
useDefault = true

[[allowlists]]
paths = [
    '''test/fixtures/.*''',
    '''.*\.example$''',
    '''package-lock\.json$''',
]
```

**3. Regex-based allowlists** — for specific patterns:

```toml
[extend]
useDefault = true

[[allowlists]]
regexes = ['''PLACEHOLDER''']
```

**4. Per-rule allowlists** — target specific detection rules:

```toml
[extend]
useDefault = true

[[allowlists]]
targetRules = ["generic-api-key"]
regexes = ['''test-api-key-.*''']
paths = ['''test/.*''']
```

**5. One finding** — put its fingerprint in `.gitleaksignore`. This is the narrowest
form, and the one for a revoked secret that stays in history:

```bash
gitleaks git --report-format json --report-path - --redact . | jq -r '.[].Fingerprint'
```

### Complete Pre-commit Security Flow

```bash
# 1. Stage first: the scan reads the index, so before `git add` it passes on zero bytes
git add src/file.ts

# 2. Scan what is staged
gitleaks git --staged --redact --verbose .

# 3. Run the pre-commit hooks on the staged files
pre-commit run --show-diff-on-failure

# 4. Show what's staged
git status
git diff --cached --stat

# 5. Commit if everything passes
git commit -m "feat(auth): add authentication module"
```

## Pre-commit Hook Integration

### .pre-commit-config.yaml

Example configuration with gitleaks:

```yaml
repos:
  - repo: https://github.com/gitleaks/gitleaks
    rev: v8.30.0
    hooks:
      - id: gitleaks
```

### Running Pre-commit Hooks

```bash
# Run all hooks on all files
pre-commit run --all-files

# Run all hooks on staged files only
pre-commit run

# Run specific hook
pre-commit run gitleaks

# Show diff on failure for debugging
pre-commit run --all-files --show-diff-on-failure

# Install hooks to run automatically on commit
pre-commit install
```

### `--files` does not scope the gitleaks hook — stage first

`pre-commit run gitleaks --files <path>` looks like a scoped scan and is not
one. Upstream declares the hook `pass_filenames: false`, so the paths never
reach it, and its entry scans `--staged`:

```yaml
# gitleaks/.pre-commit-hooks.yaml, v8.30.0
- id: gitleaks
  entry: gitleaks git --pre-commit --redact --staged --verbose
  pass_filenames: false
```

In a clean worktree nothing is staged, so the command scans **zero bytes** and
prints `Passed`. Measured on one file containing a real JWT, same command both
times:

| State of the file | Result |
|---|---|
| worktree only (`??`) | `Detect hardcoded secrets … Passed` — `0 commits scanned` |
| `git add`-ed | `RuleID: jwt … leaks found: 1` |

The failure direction is what makes this worth knowing: a `--files` invocation
quoted as proof of a clean scan is a **false all-clear**, and it looks exactly
like a real one. Always:

```bash
git add <paths>
pre-commit run gitleaks
```

Two habits that generalise past gitleaks:

- **Before trusting a hook's green, read its `pass_filenames` in the upstream
  `.pre-commit-hooks.yaml` at the pinned `rev`.** A hook that ignores filenames
  ignores your scoping flag too.
- **Control-test the hook.** Put a known-bad value in a scratch file, stage it,
  and confirm the hook goes red before believing that it went green. Choose the
  bad value carefully — gitleaks does not flag AWS's own documented example key
  (`wJalrXUtnFEMI…EXAMPLEKEY`), so a probe built from one passes and proves
  nothing. A JWT or another high-entropy token works.

For detection rule coverage, false-positive management, leak remediation, CI/CD integration, troubleshooting, and the complete gitleaks/pre-commit command reference, see [REFERENCE.md](REFERENCE.md).
