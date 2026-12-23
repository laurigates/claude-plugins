---
name: attributes-dashboard
description: Codebase health dashboard with scores and severity for docs, testing, security, and CI/CD. Use when wanting a health overview or terminal-style summary with action suggestions.
allowed-tools: Bash(test *), Read, Glob, Grep
args: "[--format <type>]"
argument-hint: "[--format compact|detailed]"
created: 2026-03-15
modified: 2026-12-23
reviewed: 2026-12-23
model: haiku
effort: low
---

# /attributes:dashboard

Compact text-based health dashboard with scores, bars, and findings.

## When to Use This Skill

| Use this skill when... | Use another approach when... |
|------------------------|------------------------------|
| Want quick visual health overview | Need machine-readable JSON (use `/attributes:collect`) |
| Reviewing health before a session | Want to fix issues (use `/attributes:route`) |
| Comparing categories at a glance | Need detailed diagnostics (use `/health:check`) |

## Parameters

| Parameter | Description |
|-----------|-------------|
| `--format` | Output format: `compact` (default), `detailed` |

## Execution

### Step 1: Load Attribute Data

Read `.claude/attributes.json` if it exists. Otherwise, perform the same checks as `/attributes:collect` inline.

### Step 2: Render Dashboard

Output a compact terminal-style dashboard:

```
Health: 68/100 (D)  [██████████████░░░░░░]

  Documentation    16/20  [████████████████░░░░]
  Testing           8/20  [████████░░░░░░░░░░░░]  2 critical/high
  Security          4/20  [████░░░░░░░░░░░░░░░░]  2 critical/high
  Code Quality     20/20  [████████████████████]
  CI/CD            20/20  [████████████████████]

  Critical: 1  High: 3  Medium: 1  Low: 0

  ⚠ Critical (1)
    security: .env file committed to repository
  ⚠ High (3)
    security: No security scanning in CI
    tests: No test directory or test files found
    tests: No CI workflow runs tests
  ▲ Medium (1)
    docs: Missing CLAUDE.md
```

Each bar has 20 cells: a category fills one per point, the total one per 5% of `max_score`, rounded. Show only the categories present in `scores.categories`. The counts must equal the findings listed.

### Step 3: Detailed Mode

If `--format detailed`, also show:
- Action suggestions for each finding
- Auto-fixable indicator
- Action target for each finding, as stored in its `actions` entry

```
  ⚠ Critical (1)
    security: .env file committed → agent:security "fix .env exposure" (manual)
  ⚠ High (3)
    security: No security scanning → agent:security "setup CI security scanning" [auto-fixable]
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick dashboard | `/attributes:dashboard` |
| Detailed with actions | `/attributes:dashboard --format detailed` |
| Check if data exists (exit 0 = yes) | `test -f .claude/attributes.json` |
