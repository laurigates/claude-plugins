---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: tfc-workspace-runs
description: "List TFC runs across a configured set of workspaces by name. Use when checking TFC status or listing runs by workspace. Requires TFE_TOKEN and TFE_ORG."
user-invocable: false
allowed-tools: Bash(curl *), Bash(jq *), Bash(column *), Read
---

# Terraform Cloud Workspace Runs

Latest and in-progress runs for a set of workspaces in one organization, addressed by name.

## When to Use This Skill

| Use this skill when... | Use a sibling instead when... |
|---|---|
| Sweeping the latest run of several workspaces at once | Filtering one workspace by status, operation, source or commit (`tfc-list-runs`) |
| Checking which workspaces have in-progress runs | Reading detailed status for a single known run (`tfc-run-status`) |
| Finding the run ID of a workspace you know by name | Reading plan/apply log content for a specific run (`tfc-run-logs`) |

## Prerequisites

```bash
# TFE_TOKEN: user or team token.
# Keep it in a secret manager and inject it into the command that needs it
# instead of exporting it, e.g. `fnox exec --only TFE_TOKEN -- <cmd>` or `op run -- <cmd>`.
export TFE_ORG="<organization>"
export TFE_WORKSPACES="<name> <name> <name>"   # Workspaces to sweep
export TFE_ADDRESS="app.terraform.io"          # Optional
```

If `TFE_ORG` or `TFE_WORKSPACES` is unset, look in the repository first: the `cloud {}` or `backend "remote"` block names the organization and workspace. To list every workspace name in the organization:

```bash
TOKEN="${TFE_TOKEN:?TFE_TOKEN not set}"
BASE_URL="https://${TFE_ADDRESS:-app.terraform.io}/api/v2"

curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/organizations/${TFE_ORG:?}/workspaces?page[size]=100" | \
  jq -r '.data[].attributes.name'
```

`curl` needs `-g` whenever the URL carries `page[size]` or `filter[…]`. Without it curl reads the brackets as a range and exits 3 (`bad range in URL`) before sending anything, and `-s` hides the message.

Save each script to a file and run it with `bash`: zsh does not split `$TFE_WORKSPACES` into words.

## Recent Runs of One Workspace

```bash
#!/bin/bash
set -euo pipefail

TOKEN="${TFE_TOKEN:?TFE_TOKEN not set}"
BASE_URL="https://${TFE_ADDRESS:-app.terraform.io}/api/v2"
WORKSPACE="${1:?Usage: $0 <workspace-name> [limit]}"
LIMIT="${2:-10}"

WS_ID=$(curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/organizations/${TFE_ORG:?}/workspaces/$WORKSPACE" | jq -r '.data.id')

curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/workspaces/$WS_ID/runs?page[size]=$LIMIT&include=plan" | \
  jq -r '
    (.included // []) as $inc |
    ["RUN_ID", "STATUS", "+", "~", "-", "CREATED", "MESSAGE"],
    (.data[] |
      .relationships.plan.data.id as $pid |
      (first($inc[] | select(.id == $pid) | .attributes) // {}) as $plan |
      [
        .id,
        .attributes.status,
        ($plan."resource-additions" // 0),
        ($plan."resource-changes" // 0),
        ($plan."resource-destructions" // 0),
        .attributes."created-at"[0:16],
        (.attributes.message // "No message")[0:30]
      ]
    ) | @tsv' | column -t -s $'\t'
```

For failed runs only, add `&filter[status]=errored` to the runs URL.

## Latest Run of Each Workspace

```bash
#!/bin/bash
set -euo pipefail

TOKEN="${TFE_TOKEN:?TFE_TOKEN not set}"
BASE_URL="https://${TFE_ADDRESS:-app.terraform.io}/api/v2"

for WS in ${TFE_WORKSPACES:?}; do
  WS_ID=$(curl -gfsS --header "Authorization: Bearer $TOKEN" \
    "$BASE_URL/organizations/${TFE_ORG:?}/workspaces/$WS" | jq -r '.data.id')

  LATEST=$(curl -gfsS --header "Authorization: Bearer $TOKEN" \
    "$BASE_URL/workspaces/$WS_ID/runs?page[size]=1" | \
    jq -r '.data[0] // empty | "\(.id) | \(.attributes.status) | \(.attributes."created-at"[0:16])"')

  echo "$WS: ${LATEST:-no runs}"
done
```

## In-Progress Runs

```bash
#!/bin/bash
set -euo pipefail

TOKEN="${TFE_TOKEN:?TFE_TOKEN not set}"
BASE_URL="https://${TFE_ADDRESS:-app.terraform.io}/api/v2"

for WS in ${TFE_WORKSPACES:?}; do
  WS_ID=$(curl -gfsS --header "Authorization: Bearer $TOKEN" \
    "$BASE_URL/organizations/${TFE_ORG:?}/workspaces/$WS" | jq -r '.data.id')

  curl -gfsS --header "Authorization: Bearer $TOKEN" \
    "$BASE_URL/workspaces/$WS_ID/runs?filter[status_group]=non_final" | \
    jq -r --arg ws "$WS" '.data[] | "\($ws): \(.id) \(.attributes.status)"'
done
```

No output means nothing is in progress. The list also holds runs that wait for confirmation; `tfc-run-status` tells the two apart.

The runs endpoints allow 30 requests per minute, so sweep at most that many workspaces per minute.

## See Also

- `tfc-list-runs`: Full-featured run listing with all filters
- `tfc-run-logs`: Get plan/apply logs for a specific run
- `tfc-run-status`: Quick status check for a run
- `tfc-plan-json`: Get structured plan JSON output
