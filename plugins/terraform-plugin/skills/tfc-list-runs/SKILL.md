---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: tfc-list-runs
description: "List Terraform Cloud workspace runs filtered by status or date. Use when reviewing run history, finding failed runs, or auditing infra changes. Requires TFE_TOKEN."
user-invocable: false
allowed-tools: Bash(curl *), Bash(jq *), Bash(column *), Read
---

# Terraform Cloud List Runs

List and filter runs from Terraform Cloud workspaces with formatted output.

## When to Use This Skill

| Use this skill when... | Use a sibling instead when... |
|---|---|
| Listing recent runs for an arbitrary TFC workspace by ID | Inspecting a single known run ID for status (`tfc-run-status`) |
| Filtering runs by status, operation, or source across an org | Reading plan/apply log content for a run (`tfc-run-logs`) |
| Searching runs by commit SHA or VCS user | Analyzing structured plan JSON for resource changes (`tfc-plan-json`) |
| Auditing run history across many TFC workspaces | Sweeping a fixed set of workspaces at once (`tfc-workspace-runs`) |

## Prerequisites

```bash
# TFE_TOKEN: user or team token.
# Keep it in a secret manager and inject it into the command that needs it
# instead of exporting it, e.g. `fnox exec --only TFE_TOKEN -- <cmd>` or `op run -- <cmd>`.
export TFE_ADDRESS="app.terraform.io"    # Optional
```

## Core Commands

`curl` needs `-g` whenever the URL carries `page[size]` or `filter[…]`. Without it curl reads the brackets as a range and exits 3 (`bad range in URL`) before sending anything, and `-s` hides the message.

The snippets share `$TOKEN` and `$BASE_URL`. Variables do not survive between Bash tool calls, so set them in the same call as the `curl`:

```bash
TOKEN="${TFE_TOKEN:?TFE_TOKEN not set}"
BASE_URL="https://${TFE_ADDRESS:-app.terraform.io}/api/v2"
```

### List Recent Runs for a Workspace

```bash
#!/bin/bash
set -euo pipefail

TOKEN="${TFE_TOKEN:?TFE_TOKEN not set}"
BASE_URL="https://${TFE_ADDRESS:-app.terraform.io}/api/v2"
WORKSPACE_ID="${1:?Usage: $0 <workspace-id> [limit]}"
LIMIT="${2:-10}"

curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/workspaces/$WORKSPACE_ID/runs?page[size]=$LIMIT" | \
  jq -r '.data[] | [
    .id,
    .attributes.status,
    .attributes."created-at"[0:19],
    (.attributes.message // "No message")[0:50]
  ] | @tsv' | \
  column -t -s $'\t'
```

### List Runs by Workspace Name (requires org)

```bash
TOKEN="${TFE_TOKEN:?TFE_TOKEN not set}"
BASE_URL="https://${TFE_ADDRESS:-app.terraform.io}/api/v2"
ORG="<organization>"
WORKSPACE="<workspace-name>"

# Get workspace ID first
WS_ID=$(curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/organizations/$ORG/workspaces/$WORKSPACE" | \
  jq -r '.data.id')

# List runs
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/workspaces/$WS_ID/runs?page[size]=10" | \
  jq -r '.data[] | "\(.id) | \(.attributes.status) | \(.attributes."created-at"[0:19]) | \(.attributes.message // "No message")"'
```

### Filter by Status

```bash
TOKEN="${TFE_TOKEN:?TFE_TOKEN not set}"
BASE_URL="https://${TFE_ADDRESS:-app.terraform.io}/api/v2"
WORKSPACE_ID="ws-abc123"

# Filter by single status
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/workspaces/$WORKSPACE_ID/runs?filter[status]=errored" | \
  jq -r '.data[] | "\(.id) | \(.attributes.status) | \(.attributes."created-at")"'

# Filter by multiple statuses
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/workspaces/$WORKSPACE_ID/runs?filter[status]=errored,canceled" | \
  jq -r '.data[] | "\(.id) | \(.attributes.status)"'
```

### Filter by Status Group

```bash
# Non-final runs (in progress)
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/workspaces/$WORKSPACE_ID/runs?filter[status_group]=non_final"

# Final runs (completed)
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/workspaces/$WORKSPACE_ID/runs?filter[status_group]=final"

# Discardable runs
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/workspaces/$WORKSPACE_ID/runs?filter[status_group]=discardable"
```

### Include Plan-Only Runs

By default, plan-only runs are excluded. To include them:

```bash
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/workspaces/$WORKSPACE_ID/runs?filter[operation]=plan_and_apply,plan_only,save_plan,refresh_only,destroy,empty_apply,action_only"
```

### List Runs Across Organization

```bash
TOKEN="${TFE_TOKEN:?TFE_TOKEN not set}"
BASE_URL="https://${TFE_ADDRESS:-app.terraform.io}/api/v2"
ORG="<organization>"

# All runs in org (limited info, no total count)
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/organizations/$ORG/runs?page[size]=20" | \
  jq -r '.data[] | "\(.id) | \(.attributes.status)"'

# Filter by workspace names
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/organizations/$ORG/runs?filter[workspace_names]=<name>,<name>"
```

## Formatted Output Examples

### Table Format with Resource Changes

```bash
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/workspaces/$WORKSPACE_ID/runs?page[size]=10&include=plan" | \
  jq -r '
    (.included // []) as $inc |
    ["RUN_ID", "STATUS", "ADD", "CHG", "DEL", "CREATED"],
    (.data[] |
      .relationships.plan.data.id as $pid |
      (first($inc[] | select(.id == $pid) | .attributes) // {}) as $plan |
      [
        .id,
        .attributes.status,
        ($plan."resource-additions" // 0),
        ($plan."resource-changes" // 0),
        ($plan."resource-destructions" // 0),
        .attributes."created-at"[0:19]
      ]
    ) | @tsv' | column -t -s $'\t'
```

### JSON Output for Further Processing

```bash
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/workspaces/$WORKSPACE_ID/runs?page[size]=5" | \
  jq '[.data[] | {
    id: .id,
    status: .attributes.status,
    created: .attributes."created-at",
    message: .attributes.message,
    has_changes: .attributes."has-changes",
    auto_apply: .attributes."auto-apply"
  }]'
```

## Available Filter Parameters

| Parameter | Description | Example Values |
|-----------|-------------|----------------|
| `filter[status]` | Run status | `applied`, `errored`, `planned`, `canceled` |
| `filter[status_group]` | Status group | `non_final`, `final`, `discardable` |
| `filter[operation]` | Operation type | `plan_and_apply`, `plan_only`, `save_plan`, `refresh_only`, `destroy` |
| `filter[source]` | Run source | `tfe-api`, `tfe-ui`, `tfe-configuration-version` |
| `filter[timeframe]` | One year | `2026`, or `year` for the past year. The organization endpoint defaults to the past year |
| `search[user]` | VCS username | Username string |
| `search[commit]` | Commit SHA | SHA string |
| `search[basic]` | Combined search | Search term |

## Run Statuses

The full list, with which states are final and which wait for a person, is in `tfc-run-status`.

## Pagination

```bash
# Page 2 with 20 items per page
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/workspaces/$WORKSPACE_ID/runs?page[number]=2&page[size]=20"

# Check pagination info
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/workspaces/$WORKSPACE_ID/runs" | \
  jq '.meta.pagination'
```

## Rate Limiting

The two list endpoints (`/workspaces/:id/runs` and `/organizations/:name/runs`) have a special rate limit of **30 requests/minute** (not 30/second like most endpoints). Plan accordingly when scripting.

## See Also

- `tfc-run-logs`: Get plan/apply logs for a run
- `tfc-run-status`: Quick status check for a run
- `tfc-workspace-runs`: Latest and in-progress runs across a configured set of workspaces
