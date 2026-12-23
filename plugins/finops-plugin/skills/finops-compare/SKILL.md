---
description: "FinOps metrics comparison across repos in an org. Use when benchmarking repos, identifying worst-performing ones, or doing org-wide CI cost analysis."
args: "<org> [repo1 repo2 ...] [--limit N]"
allowed-tools: Bash(gh api *), Bash(gh repo *), Bash(bash ${CLAUDE_SKILL_DIR}/scripts/compare-repos.sh *), Read, TodoWrite
argument-hint: Org name required, optional repo list, --limit for auto-discovery
created: 2025-01-30
modified: 2026-12-23
reviewed: 2026-12-23
name: finops-compare
model: haiku
effort: low
---

# /finops:compare

Compare GitHub Actions FinOps metrics across multiple repositories - cache usage, workflow frequency, failure rates, and efficiency.

## When to Use This Skill

| Use this skill when... | Use a sibling instead when... |
|---|---|
| You need to benchmark CI metrics across many repos in an org | You only need a snapshot of the current repo — use `/finops:overview` |
| You want to identify the worst-performing repos in an org | You need a deep dive on one repo's caches — use `/finops:caches` |
| You are running an org-wide cache or failure audit | You need per-workflow analysis on one repo — use `/finops:workflows` |
| You want to rank repos by efficiency or cache size | You want actionable workflow waste fixes — use `/finops:waste` |

## Parameters

| Parameter | Description | Default |
|-----------|-------------|---------|
| `org` | GitHub organization or user name (required) | - |
| `repos...` | Space-separated list of repo names | All org repos |
| `--limit N` | Limit auto-discovery to N repos | 30 |

## Usage Examples

```bash
# Compare specific repos
/finops:compare myorg repo1 repo2 repo3

# Compare all repos in org (up to 30)
/finops:compare myorg

# Compare more repos
/finops:compare myorg --limit 50
```

## Execution

```bash
bash ${CLAUDE_SKILL_DIR}/scripts/compare-repos.sh $ARGUMENTS
```

## Output Format

```
=== FinOps Comparison: myorg ===

Discovering repos (limit: 30)...
Found 25 repos

=== Cache Usage ===
Repository                               Caches    Size (MB)
----------                               ------    ---------
frontend-app                                 45         2340
backend-api                                  32         1850
shared-libs                                  18          420
...

=== Workflow Activity (last 30 days) ===
Repository                                   Runs  Sampled  Success   Failed  Skip Rate
----------                                   ----  -------  -------   ------  ---------
frontend-app                                  156      100       88        9         3%
backend-api                                    89       89       85        2         2%
...

=== Failure Rates (top 15) ===
Repository                                Sampled   Failed       Rate
----------                                -------   ------       ----
legacy-service                                 45       12        26%
experimental-repo                              20        5        25%
...

=== Active Workflows ===
Repository                               Workflows
----------                               ---------
frontend-app                                     8
backend-api                                      5
...

=== Summary ===
Total cache usage: 8450MB across 25 repos

Repos exceeding 1GB cache:
  frontend-app: 2340MB
  backend-api: 1850MB

Repos with >20% failure rate:
  legacy-service: 26%
  experimental-repo: 25%
```

`Runs` is the API's total for the window; the outcome columns and rates come from the newest 100 of those runs (`Sampled`). Repos the token cannot read are listed at the end instead of being counted as zero.

## Agentic Optimizations

| Context | Command |
|---------|---------|
| List org repos (JSON) | `gh repo list <org> --limit 100 --json nameWithOwner --jq '.[].nameWithOwner'` |
| Cache count per repo | `gh api "/repos/{owner}/{repo}/actions/caches?per_page=1" --jq '.total_count'` |
| Workflow runs (JSON) | `gh api "/repos/{owner}/{repo}/actions/runs?per_page=100" --jq '.workflow_runs'` |
| Compact multi-repo compare | `bash ${CLAUDE_SKILL_DIR}/scripts/compare-repos.sh $ARGUMENTS` |

## Post-actions

Based on comparison results:
- **High cache repos**: Run `/finops:caches <repo>` for detailed analysis
- **High failure repos**: Run `/finops:workflows <repo>` to investigate
- **High activity repos**: Run `/finops:waste <repo>` to find optimizations
- **Create report**: Consider creating a GitHub issue with findings
