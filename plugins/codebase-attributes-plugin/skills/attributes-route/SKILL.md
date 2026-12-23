---
name: attributes-route
description: "Route to specialized agents (security, test, refactor, docs) based on codebase health attributes by severity. Use when the user has attribute data and wants automated remediation."
allowed-tools: Read, Glob, Grep, Agent, TodoWrite
args: "[--dry-run] [--focus <category>] [--min-severity <level>]"
argument-hint: "[--dry-run] [--focus security] [--min-severity high]"
created: 2026-03-15
modified: 2026-12-23
reviewed: 2026-12-23
---

# /attributes:route

Route to specialized agents based on codebase health attributes.

## When to Use This Skill

| Use this skill when... | Use another approach when... |
|------------------------|------------------------------|
| Have attribute data and want automated remediation | Need to collect attributes first (use `/attributes:collect`) |
| Want severity-based agent prioritization | Know exactly which agent to use |
| Batch-fixing multiple health findings | Fixing a single specific issue |

## Parameters

| Parameter | Description |
|-----------|-------------|
| `--dry-run` | Show routing plan without spawning agents |
| `--focus <category>` | Only route for: docs, tests, security, quality, ci |
| `--min-severity <level>` | Minimum severity: critical, high, medium (default), low |

## Execution

### Step 1: Load Attributes

Read attribute data from one of:
1. `.claude/attributes.json` (if exists)
2. Otherwise, the checks in `/attributes:collect`, run now

### Step 2: Filter and Prioritize

1. Filter attributes by `--focus` category if specified
2. Filter by `--min-severity` threshold
3. Group by the `target` of each entry in the `actions` array
4. Calculate priority per agent using weights: critical=4, high=3, medium=2, low=1
5. Sort by descending priority, but put a target with a critical `security` finding first

### Step 3: Display Routing Plan

Show the routing plan:

```
Attribute-Based Routing

Based on attribute analysis, prioritize these agents in order:

1. security (priority 7): .env file committed; No security scanning in CI
2. test_runner (priority 6): No test directory or test files found; No CI workflow runs tests
3. docs (priority 2): Missing CLAUDE.md
```

The names are the `target` values from the data; Step 4 maps them to agents.

If `--dry-run`, stop here.

### Step 4: Execute Routing

For each target in priority order, spawn the mapped agent with its findings as context. The agents ship in `agents-plugin`:

| `target` | Route to |
|---|---|
| `security` | `agents-plugin:security-audit` |
| `test_runner` | `agents-plugin:test` |
| `docs` | `agents-plugin:docs` |
| `configure`, category `ci` | `agents-plugin:ci` |
| `configure`, category `quality` | No agent: recommend the matching `configure-plugin` skill (`/configure:linting`, `/configure:formatting`) |

When an action's `type` is `skill` or `command`, its `target` names that skill or command instead of an agent. If `agents-plugin` is not installed, say so and use a general-purpose agent with the same findings. List a finding with `auto_fixable: false` for the user rather than asking an agent to fix it; a committed `.env` needs its secrets rotated by a person.

When spawning each agent, include:
- The specific findings for that agent
- Whether each finding is auto-fixable
- The severity level

### Step 5: Report

After all agents complete, summarize:
- Which agents were invoked
- Which findings were addressed
- Remaining findings that need manual attention

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Preview routing | `/attributes:route --dry-run` |
| Security only | `/attributes:route --focus security` |
| Critical only | `/attributes:route --min-severity critical` |
| Full remediation | `/attributes:route` |
