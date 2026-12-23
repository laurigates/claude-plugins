---
name: github-actions-cache-optimization
description: "GitHub Actions cache analysis and optimization. Use when investigating cache bloat, finding stale caches, optimizing keys, or comparing cache usage across repos."
user-invocable: false
allowed-tools: Bash(gh api *), Bash(gh cache *), Bash(jq *), Bash(sort *), Bash(head *), Read, Grep, Glob, TodoWrite
created: 2025-01-30
modified: 2026-12-22
reviewed: 2026-12-22
---

# GitHub Actions Cache Optimization

Analyze cache usage, identify bloat, and optimize cache strategies for GitHub Actions.

## When to Use This Skill

| Use this skill when... | Use X instead when... |
|------------------------|----------------------|
| Analyzing cache size and count | Investigating workflow run failures → gh-workflow-monitoring |
| Identifying stale or bloated caches | Analyzing billing/minutes → github-actions-finops |
| Optimizing cache key strategies | Writing or editing a workflow → github-actions-plugin:workflow-dev |
| Cleaning up old caches | General workflow efficiency → github-actions-finops |

## Cache Limits

| Limit | Default | Can be changed |
|-------|---------|----------------|
| Total size | 10 GB per repository | Up to 10 TB; usage over 10 GB is billed |
| Retention | 7 days without access | Yes, per repository, organization or enterprise |
| Eviction | Least recently used first, when a save exceeds the limit | |
| Rate | 200 uploads and 1500 downloads per minute per repository | |

```bash
gh api "/repos/$OWNER/$REPO/actions/cache/storage-limit"
gh api "/repos/$OWNER/$REPO/actions/cache/retention-limit"
```

GitHub removes stale entries by itself. The problem to look for is the opposite:
entries that are evicted before anyone reuses them, because the total is at the limit.

## Org-Level Cache Usage

```bash
# Total cache usage across org
gh api /orgs/$GITHUB_ORG/actions/cache/usage \
  --jq '{total_active_caches_count, total_active_caches_size_in_bytes}'

# Formatted output
gh api /orgs/$GITHUB_ORG/actions/cache/usage \
  --jq '"\(.total_active_caches_count) caches, \(.total_active_caches_size_in_bytes / 1024 / 1024 | floor)MB total"'
```

## Per-Repo Cache Usage

### Cache Summary

```bash
# Basic cache stats for repo
gh api "/repos/$OWNER/$REPO/actions/cache/usage" \
  --jq '{active_caches_count, active_caches_size_in_bytes}'

# Formatted
gh api "/repos/$OWNER/$REPO/actions/cache/usage" \
  --jq '"\(.active_caches_count) caches, \(.active_caches_size_in_bytes / 1024 / 1024 | floor)MB"'
```

### Cache List and Breakdown

```bash
# List all caches
gh api "/repos/$OWNER/$REPO/actions/caches?per_page=100" \
  --jq '.actions_caches[] | "\(.key): \(.size_in_bytes / 1024 / 1024 | floor)MB, last used: \(.last_accessed_at)"'

# Group by key prefix (first 3 segments)
gh api "/repos/$OWNER/$REPO/actions/caches?per_page=100" \
  --jq '.actions_caches | group_by(.key | split("-") | .[0:3] | join("-")) |
        map({prefix: .[0].key | split("-") | .[0:3] | join("-"),
             count: length,
             size_mb: (map(.size_in_bytes) | add / 1024 / 1024 | floor)}) |
        sort_by(-.size_mb)'

# Caches by branch
gh api "/repos/$OWNER/$REPO/actions/caches?per_page=100" \
  --jq '.actions_caches | group_by(.ref) |
        map({branch: .[0].ref, count: length,
             size_mb: (map(.size_in_bytes) | add / 1024 / 1024 | floor)}) |
        sort_by(-.size_mb)'
```

### Caches Saved but Never Reused

```bash
# Never read after the save: last access within a minute of creation
gh api --paginate "/repos/$OWNER/$REPO/actions/caches?per_page=100" \
  --jq '.actions_caches[]
        | select((.last_accessed_at[0:19] + "Z" | fromdate) - (.created_at[0:19] + "Z" | fromdate) < 60)
        | "\(.size_in_bytes / 1048576 | floor)MB \(.ref) \(.key)"' | sort -rn | head -20
```

`gh api --jq` takes one filter and no `--arg`. To pass a variable, pipe to `jq --arg`.

## Cache Cleanup

### Delete Specific Cache

```bash
# Delete cache by ID
gh api -X DELETE "/repos/$OWNER/$REPO/actions/caches/$CACHE_ID"

# Delete cache by key (exact match)
gh api -X DELETE "/repos/$OWNER/$REPO/actions/caches?key=$CACHE_KEY"
```

### Bulk Cleanup

`ref` is where the cache was saved: `refs/heads/<branch>` for a push, and
`refs/pull/<number>/merge` for a pull request, never the head branch.

```bash
# All caches of one pull request
gh cache delete --all --ref "refs/pull/$PR/merge" --succeed-on-no-caches -R "$OWNER/$REPO"

# Caches with a key prefix (list first, then delete)
gh cache list --key "PREFIX-" --limit 1000 --json id --jq '.[].id' -R "$OWNER/$REPO" |
  while read -r id; do gh cache delete "$id" -R "$OWNER/$REPO"; done
```

## Cache Bloat Indicators

| Indicator | Threshold | Issue |
|-----------|-----------|-------|
| Total size | Near the storage limit | Eviction starts; useful caches are lost |
| Never reused | Many large entries | The key changes on every run |
| Same prefix, many entries | More than the lockfile changes explain | A volatile value in the key |
| Single cache | Restore slower than a clean install | Do not cache it |
| `refs/pull/*` | Most of the total | Save only on the default branch, or clean up on close |

## Cache Key Strategies

### Good Key Patterns

```yaml
# OS + lockfile hash (recommended)
key: ${{ runner.os }}-node-${{ hashFiles('**/package-lock.json') }}

# With restore keys for partial matches
restore-keys: |
  ${{ runner.os }}-node-

# Include tool version
key: ${{ runner.os }}-node-${{ matrix.node-version }}-${{ hashFiles('**/package-lock.json') }}
```

### Problematic Patterns

| Pattern | Issue | Fix |
|---------|-------|-----|
| `${{ github.sha }}` or `github.run_id` in key, no `restore-keys` | Never reused | Use lockfile hash |
| The same with `restore-keys` | One new entry per run | Fine for incremental build caches only; save on the default branch |
| No `restore-keys` | Cache misses | Add fallback keys |
| Branch in key | Pointless: caches are already scoped by ref, and pull requests can read the base branch's | Remove it |

To let pull requests read without saving, use `actions/cache/restore` in them and
`actions/cache/save` on the default branch.

## Cache Cleanup Workflow

Deletes a pull request's caches when it closes, so they do not push out the default
branch's. No scheduled job is needed for old entries: retention handles them.

```yaml
name: Cache Cleanup
on:
  pull_request:
    types: [closed]

permissions:
  actions: write  # delete caches

jobs:
  cleanup:
    runs-on: ubuntu-latest
    steps:
      - run: gh cache delete --all --ref "refs/pull/$PR/merge" --succeed-on-no-caches
        env:
          GH_TOKEN: ${{ github.token }}
          GH_REPO: ${{ github.repository }}
          PR: ${{ github.event.pull_request.number }}
```

A pull request from a fork gets a read-only token, so its caches stay until they
expire.

## Multi-Repo Cache Comparison

```bash
# Compare cache usage across repos
for repo in repo1 repo2 repo3; do
  echo "=== $repo ==="
  gh api "/repos/$GITHUB_ORG/$repo/actions/cache/usage" \
    --jq '"\(.active_caches_count) caches, \(.active_caches_size_in_bytes / 1024 / 1024 | floor)MB"'
done

# Full org scan, largest first
gh api --paginate "/orgs/$GITHUB_ORG/actions/cache/usage-by-repository?per_page=100" \
  --jq '.repository_cache_usages[] | "\(.active_caches_size_in_bytes / 1048576 | floor)MB \(.full_name)"' |
  sort -rn | head -20
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Org total | `gh api /orgs/$ORG/actions/cache/usage --jq '.total_active_caches_size_in_bytes / 1024 / 1024 \| floor'` |
| Repo summary | `gh api "/repos/$O/$R/actions/cache/usage" --jq '"\(.active_caches_count) caches, \(.active_caches_size_in_bytes / 1048576 \| floor)MB"'` |
| List caches | `gh api "/repos/$O/$R/actions/caches?per_page=30" --jq '.actions_caches[] \| "\(.key): \(.size_in_bytes / 1048576 \| floor)MB"'` |
| By prefix | `gh api "..." --jq '.actions_caches \| group_by(.key \| split("-") \| .[0]) \| map({prefix: .[0].key \| split("-") \| .[0], count: length})'` |
| Delete cache | `gh api -X DELETE "/repos/$O/$R/actions/caches/$ID"` |

## Quick Reference

| API Endpoint | Method | Purpose |
|--------------|--------|---------|
| `/orgs/{org}/actions/cache/usage` | GET | Org-wide cache stats |
| `/orgs/{org}/actions/cache/usage-by-repository` | GET | Usage of each repository |
| `/repos/{owner}/{repo}/actions/cache/usage` | GET | Repo cache stats |
| `/repos/{owner}/{repo}/actions/cache/storage-limit` | GET, PUT | Size limit |
| `/repos/{owner}/{repo}/actions/cache/retention-limit` | GET, PUT | Days without access |
| `/repos/{owner}/{repo}/actions/caches` | GET | List caches; filters `key` (prefix) and `ref` |
| `/repos/{owner}/{repo}/actions/caches/{id}` | DELETE | Delete specific cache |
| `/repos/{owner}/{repo}/actions/caches?key={key}` | DELETE | Delete by complete key |

## See Also

- **github-actions-finops** - Billing and workflow efficiency analysis
- **gh-workflow-monitoring** - Watching workflow runs
