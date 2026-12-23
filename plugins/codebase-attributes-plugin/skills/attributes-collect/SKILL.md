---
name: attributes-collect
description: Collect codebase health attributes as structured JSON. Use when assessing project health before routing to specialized agents via attributes-route.
allowed-tools: Bash(test *), Bash(wc *), Bash(git ls-files *), Read, Write, Glob, Grep, TodoWrite
args: "[--output <path>] [--categories <list>]"
argument-hint: "[--output .claude/attributes.json] [--categories docs,tests]"
created: 2026-03-15
modified: 2026-12-23
reviewed: 2026-12-23
---

# /attributes:collect

Collect structured codebase health attributes with severity and remediation actions.

## When to Use This Skill

| Use this skill when... | Use another approach when... |
|------------------------|------------------------------|
| Need structured health assessment before routing | Quick health score only (use `/health:check`) |
| Want machine-readable attribute JSON | Human-readable report (use `/attributes:dashboard`) |
| Planning which agents to invoke | Already know what needs fixing |
| Comparing health across repos | Checking specific component only |

## Parameters

| Parameter | Description |
|-----------|-------------|
| `--output <path>` | Write JSON to file (default: stdout). `/attributes:route`, `/attributes:dashboard` and the session-start cue read `.claude/attributes.json`, so use that path to feed them |
| `--categories <list>` | Comma-separated categories to check: docs,tests,security,quality,ci |

## Execution

Perform these checks and output structured JSON. Emit an attribute only when its check fails. With `--categories`, run only the steps for the named categories.

### Step 1: Documentation Attributes

Check for these files and emit attributes:

| Check | Attribute ID | Severity |
|-------|-------------|----------|
| README.md exists | `missing-readme` | high |
| README.md > 200 chars (only when it exists) | `short-readme` | low |
| CLAUDE.md exists | `missing-claude-md` | medium |
| docs/ directory exists | `no-docs-directory` | low |
| LICENSE file exists | `missing-license` | low |


### Step 2: Testing Attributes

| Check | Attribute ID | Severity |
|-------|-------------|----------|
| tests/ or test/ directory exists | `no-test-directory` | high |
| Test config file exists (vitest, jest, pytest, etc.) | `no-test-config` | medium |
| CI workflow runs tests | `no-ci-tests` | high |

Test configs to look for: `vitest.config.*`, `jest.config.*`, `playwright.config.*`, `pytest.ini`, `conftest.py`, a `[tool.pytest]` or `[tool.pytest.ini_options]` table in `pyproject.toml`, a `jest` key in `package.json`. Rust and Go need no config file: treat a `Cargo.toml` or `go.mod` as passing this check, and inline tests (`#[cfg(test)]`, `*_test.go`) as passing the directory check.

### Step 3: Security Attributes

| Check | Attribute ID | Severity |
|-------|-------------|----------|
| .gitignore exists | `missing-gitignore` | high |
| .env file NOT tracked by git | `env-file-committed` | critical |
| Pre-commit hooks configured | `no-pre-commit-hooks` | medium |
| Security scanning in CI | `no-security-scanning` | high |
| Dependabot or Renovate configured | `no-dependabot` | low |

An untracked local `.env` is normal. Only a tracked one is a finding, so ask git, not the filesystem: `git ls-files '.env' '*/.env'` prints the tracked files and nothing when there are none.

### Step 4: Code Quality Attributes

| Check | Attribute ID | Severity |
|-------|-------------|----------|
| Linter configured (eslint, biome, ruff) | `no-linter-configured` | medium |
| Formatter configured (prettier, biome, ruff) | `no-formatter` | medium |
| Type checking (tsconfig, pyright, mypy) | `no-type-checking` | low |

### Step 5: CI/CD Attributes

| Check | Attribute ID | Severity |
|-------|-------------|----------|
| CI workflows exist | `no-ci-workflows` | high |
| Workflows dir has files (only when the directory exists) | `empty-workflows-dir` | medium |

An existing but empty workflows directory is `empty-workflows-dir` alone, not also `no-ci-workflows`.

### Step 6: Score

Each checked category starts at 20. Subtract per finding, with a floor of 0:

| Severity | Points |
|----------|--------|
| critical | 10 |
| high | 6 |
| medium | 4 |
| low | 2 |

`overall` is the sum of the checked categories and `max_score` is 20 × their number. Grade on `overall / max_score`: A ≥ 90%, B ≥ 80%, C ≥ 70%, D ≥ 60%, otherwise F. The `git-repo-agent` collector weighs its checks differently, so compare scores only between runs of the same collector.

### Step 7: Output

Give each attribute one action. `target` is a routing name that `/attributes:route` maps to an agent:

| Category | `target` | `auto_fixable` |
|----------|----------|----------------|
| docs | `docs` | true, except `missing-license` (the owner picks the license) |
| tests | `test_runner` | true |
| security | `security` | true, except `env-file-committed` (the secrets need rotating by a person) |
| quality, ci | `configure` | true |

Output JSON matching this schema (here a repo whose only finding is the README):

```json
{
  "version": "1",
  "repo": "<path>",
  "timestamp": "<ISO 8601>",
  "attributes": [
    {
      "id": "missing-readme",
      "category": "docs",
      "severity": "high",
      "description": "Missing README.md",
      "source": "attributes-collect",
      "actions": [
        {"type": "agent", "target": "docs", "args": "create README.md", "auto_fixable": true}
      ]
    }
  ],
  "scores": {
    "overall": 94,
    "grade": "A",
    "max_score": 100,
    "categories": {"docs": 14, "tests": 20, "security": 20, "quality": 20, "ci": 20}
  }
}
```

If `--output` is specified, write the JSON to that file.

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Full attribute collection | `/attributes:collect` |
| Save to file | `/attributes:collect --output .claude/attributes.json` |
| Specific categories | `/attributes:collect --categories security,tests` |
| Check README exists (exit 0 = yes) | `test -f README.md` |
| Check test dir (exit 0 = yes) | `test -d tests \|\| test -d test` |
| Tracked .env files | `git ls-files '.env' '*/.env'` |
| Count README bytes | `wc -c < README.md` |
