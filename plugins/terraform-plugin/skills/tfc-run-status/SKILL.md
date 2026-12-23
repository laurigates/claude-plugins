---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: tfc-run-status
description: "Terraform Cloud run status with resource counts and actions. Use when polling a run, checking pass/fail, or seeing if it can be applied or canceled. Requires TFE_TOKEN."
user-invocable: false
allowed-tools: Bash(curl *), Bash(jq *), Read
---

# Terraform Cloud Run Status

Quick status check for Terraform Cloud runs with resource change counts, timestamps, and available actions.

## When to Use This Skill

| Use this skill when... | Use a sibling instead when... |
|---|---|
| Checking whether a known run ID succeeded, failed, or is mid-flight | Reading the full plan/apply log text (`tfc-run-logs`) |
| Polling a run until it reaches a final state | Analyzing structured plan JSON for resource changes (`tfc-plan-json`) |
| Inspecting available actions (confirm/cancel/discard) on a run | Listing or filtering many runs to discover an ID (`tfc-list-runs`) |
| Reading cost estimate or resource add/change/destroy counts | Finding the latest run in a set of workspaces (`tfc-workspace-runs`) |

## Prerequisites

```bash
# TFE_TOKEN: user or team token.
# Keep it in a secret manager and inject it into the command that needs it
# instead of exporting it, e.g. `fnox exec --only TFE_TOKEN -- <cmd>` or `op run -- <cmd>`.
export TFE_ADDRESS="app.terraform.io"    # Optional
```

## Core Commands

The snippets share `$TOKEN` and `$BASE_URL`. Variables do not survive between Bash tool calls, so set them in the same call as the `curl`:

```bash
TOKEN="${TFE_TOKEN:?TFE_TOKEN not set}"
BASE_URL="https://${TFE_ADDRESS:-app.terraform.io}/api/v2"
```

### Complete Status Check

```bash
#!/bin/bash
set -euo pipefail

TOKEN="${TFE_TOKEN:?TFE_TOKEN not set}"
BASE_URL="https://${TFE_ADDRESS:-app.terraform.io}/api/v2"
RUN_ID="${1:?Usage: $0 <run-id>}"

curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/runs/$RUN_ID?include=plan,apply,cost_estimate" | \
  jq -r '
    "Run ID:      " + .data.id,
    "Status:      " + .data.attributes.status,
    "Message:     " + (.data.attributes.message // "No message"),
    "Created:     " + .data.attributes."created-at",
    "Has Changes: " + (.data.attributes."has-changes" | tostring),
    "Auto-Apply:  " + (.data.attributes."auto-apply" | tostring),
    "",
    "Resource Changes:",
    "  Additions:    " + ((.included[] | select(.type == "plans") | .attributes."resource-additions") // 0 | tostring),
    "  Changes:      " + ((.included[] | select(.type == "plans") | .attributes."resource-changes") // 0 | tostring),
    "  Destructions: " + ((.included[] | select(.type == "plans") | .attributes."resource-destructions") // 0 | tostring),
    "",
    "Actions:",
    "  Confirmable:     " + (.data.attributes.actions."is-confirmable" | tostring),
    "  Cancelable:      " + (.data.attributes.actions."is-cancelable" | tostring),
    "  Discardable:     " + (.data.attributes.actions."is-discardable" | tostring),
    "  Force-Cancelable:" + (.data.attributes.actions."is-force-cancelable" | tostring)
  '
```

### Quick Status Only

```bash
TOKEN="${TFE_TOKEN:?TFE_TOKEN not set}"
BASE_URL="https://${TFE_ADDRESS:-app.terraform.io}/api/v2"
RUN_ID="run-abc123"

curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/runs/$RUN_ID" | \
  jq -r '.data.attributes.status'
```

### Status with Timestamps

```bash
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/runs/$RUN_ID" | \
  jq -r '
    .data.attributes |
    "Status: " + .status,
    "Timestamps:",
    "  Created:   " + (."created-at" // "N/A"),
    "  Planned:   " + (."status-timestamps"."planned-at" // "N/A"),
    "  Applied:   " + (."status-timestamps"."applied-at" // "N/A")
  '
```

### Check Available Actions

```bash
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/runs/$RUN_ID" | \
  jq '.data.attributes.actions'
```

### Check Permissions

```bash
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/runs/$RUN_ID" | \
  jq '.data.attributes.permissions'
```

## Poll Until Complete

```bash
#!/bin/bash
set -euo pipefail

TOKEN="${TFE_TOKEN:?TFE_TOKEN not set}"
BASE_URL="https://${TFE_ADDRESS:-app.terraform.io}/api/v2"
RUN_ID="${1:?Usage: $0 <run-id>}"

FINAL_STATES="applied planned_and_finished discarded errored canceled force_canceled policy_soft_failed"
# States that wait on a human (confirm / override); polling cannot advance them
AWAITING_STATES="planned_and_saved policy_override tf_policy_override"

TIMEOUT_SECS="${TFC_POLL_TIMEOUT:-1800}"   # wall-clock deadline, default 30 min
DEADLINE=$(( $(date +%s) + TIMEOUT_SECS ))

while [ "$(date +%s)" -lt "$DEADLINE" ]; do
  RUN=$(curl -gfsS --header "Authorization: Bearer $TOKEN" "$BASE_URL/runs/$RUN_ID")
  STATUS=$(jq -r '.data.attributes.status' <<<"$RUN")
  # Which status a run pauses in depends on cost estimation and policies
  # (planned, cost_estimated, policy_checked, ...), so ask for the action
  NEEDS_CONFIRM=$(jq -r '.data.attributes | .actions."is-confirmable" and (."auto-apply" | not)' <<<"$RUN")

  echo "$(date +%H:%M:%S) Status: $STATUS"

  if echo "$FINAL_STATES" | grep -qw "$STATUS"; then
    echo "Run completed with status: $STATUS"
    exit 0
  fi

  if [ "$NEEDS_CONFIRM" = true ] || echo "$AWAITING_STATES" | grep -qw "$STATUS"; then
    echo "Run is waiting for a human action (status: $STATUS) — confirm or override it in Terraform Cloud"
    exit 0
  fi

  sleep 5
done

echo "Timed out after ${TIMEOUT_SECS}s; last status: ${STATUS:-unknown}" >&2
exit 1
```

The loop ends on a final state, on a state that only a human can advance, or
at the deadline (`TFC_POLL_TIMEOUT` seconds, default 1800) — never open-ended.
Exit 0 means "stopped polling", not "succeeded": read the printed status.
Run it in the background, because a foreground Bash call times out sooner.

## JSON Output

### Full Run Details

```bash
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/runs/$RUN_ID" | \
  jq '{
    id: .data.id,
    status: .data.attributes.status,
    message: .data.attributes.message,
    created_at: .data.attributes."created-at",
    has_changes: .data.attributes."has-changes",
    auto_apply: .data.attributes."auto-apply",
    is_destroy: .data.attributes."is-destroy",
    actions: .data.attributes.actions,
    timestamps: .data.attributes."status-timestamps"
  }'
```

### With Cost Estimate

```bash
curl -gfsS --header "Authorization: Bearer $TOKEN" \
  "$BASE_URL/runs/$RUN_ID?include=cost_estimate" | \
  jq '
    if .included then
      (.included[] | select(.type == "cost-estimates")) as $ce |
      {
        status: .data.attributes.status,
        cost: {
          prior_monthly: $ce.attributes."prior-monthly-cost",
          proposed_monthly: $ce.attributes."proposed-monthly-cost",
          delta_monthly: $ce.attributes."delta-monthly-cost"
        }
      }
    else
      {status: .data.attributes.status, cost: "N/A"}
    end
  '
```

## Run Status Reference

### Final States (run completed)
- `applied` - Successfully applied
- `planned_and_finished` - Plan-only or no changes
- `discarded` - User discarded the run
- `errored` - Run encountered an error
- `canceled` - User canceled the run
- `force_canceled` - Forcefully terminated
- `policy_soft_failed` - Sentinel soft fail (plan-only)

### Waiting for a person
- `planned_and_saved` - Saved plan, applies only when someone confirms it
- `policy_override` / `tf_policy_override` - Policy soft fail, an authorized user can override
- `planned`, `cost_estimated`, `policy_checked`, `post_plan_completed` - Waiting only when `is-confirmable` is true and auto-apply is off

### Non-Final States (in progress)
- `pending` - Initial state
- `fetching` / `fetching_completed` - Retrieving config
- `pre_plan_running` / `pre_plan_completed`, `post_plan_running` - Run tasks
- `queuing` / `plan_queued` - Waiting for capacity
- `planning` - Plan in progress
- `cost_estimating` - Cost estimation
- `policy_checking` - Sentinel evaluation; `tf_policy_checked` - Terraform policy passed
- `confirmed` - User confirmed the plan
- `apply_queued` / `applying` - Apply in progress

## Actions

`actions` in the run says what the API accepts now. Read it instead of inferring it from the status.

| Action | Meaning |
|--------|---------|
| `is-confirmable` | The run is paused for confirmation and can be applied |
| `is-cancelable` | A plan or apply is running and can be interrupted |
| `is-discardable` | The run is paused for confirmation or queued, and can be dropped |
| `is-force-cancelable` | A normal cancel was sent and its cool-off period has passed |

## See Also

- `tfc-run-logs`: Get plan/apply logs for a run
- `tfc-list-runs`: List recent runs in a workspace
- `tfc-plan-json`: Get structured plan JSON output
