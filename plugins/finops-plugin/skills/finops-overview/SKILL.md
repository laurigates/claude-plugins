---
description: "FinOps snapshot — org billing, workflow stats, cache usage. Use when you want a high-level view of CI spending or workflow health before diving deeper."
args: "[org]"
allowed-tools: Bash(gh api *), Bash(gh repo *), Bash(gh workflow *), Bash(bash ${CLAUDE_SKILL_DIR}/scripts/billing-summary.sh *), Read, TodoWrite
argument-hint: Optional org name (defaults to current repo's org)
created: 2025-01-30
modified: 2026-12-23
reviewed: 2026-12-23
name: finops-overview
model: haiku
effort: low
---

# /finops:overview

Display a quick FinOps summary including the owner's billing for the current month (if admin) and current repository workflow/cache statistics.

## When to Use This Skill

| Use this skill when... | Use a sibling instead when... |
|---|---|
| You need a first-look snapshot of CI costs, cache, and workflow health | You need a detailed cache breakdown — use `/finops:caches` |
| You want billing + cache + workflow stats in one view before drilling deeper | You need per-workflow run frequency and duration analysis — use `/finops:workflows` |
| You are deciding which finops skill to run next | You want to find and fix CI waste patterns — use `/finops:waste` |
| You want a single-repo summary | You want to benchmark across many repos in an org — use `/finops:compare` |

## Context

- Current repo URL: !`git remote -v`

## Parameters

| Parameter | Description | Default |
|-----------|-------------|---------|
| `org` | GitHub organization or user name | Current repo's owner |

## Execution

```bash
bash ${CLAUDE_SKILL_DIR}/scripts/billing-summary.sh $ARGUMENTS
```

## Output Format

```
=== Org Billing: orgname ===
This month: 1234 minutes  net $0  gross $7.4

=== Org Cache Usage ===
45 caches, 2340MB total

=== Repo: orgname/reponame ===
Cache:
  12 caches, 450MB

Workflows (last 30 days, newest 100 runs):
  CI: 45 runs (40 ok, 3 fail, 2 skip)
  Deploy: 12 runs (12 ok, 0 fail, 0 skip)
  CodeQL: 30 runs (28 ok, 0 fail, 2 skip)

=== Waste Indicators ===
Skipped runs: 4/87
Workflows missing concurrency: 2
```

Quote **net** as the spend; gross ignores discounts such as free public-repo minutes.

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Org billing (JSON; `/users/{user}/…` for a personal account) | `gh api "/orgs/{org}/settings/billing/usage" --jq '.usageItems'` |
| Repo cache summary | `gh api "/repos/{owner}/{repo}/actions/cache/usage"` |
| Workflow list | `gh workflow list --json name,state` |
| Recent runs (compact) | `gh run list --limit 20 --json status,conclusion,name` |
| Compact overview | `bash ${CLAUDE_SKILL_DIR}/scripts/billing-summary.sh $ARGUMENTS` |

## Post-actions

Suggest next steps based on findings:
- High skipped runs -> `/finops:waste`
- High cache usage -> `/finops:caches`
- Want detailed workflow analysis -> `/finops:workflows`
- Compare across repos -> `/finops:compare`
