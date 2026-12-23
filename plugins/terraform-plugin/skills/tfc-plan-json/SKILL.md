---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: tfc-plan-json
description: "TFC plan JSON download and analysis. Use when diffing resource changes, inspecting replacements, or feeding plan data downstream. Requires TFE_TOKEN."
user-invocable: false
allowed-tools: Bash(curl *), Bash(jq *), Read
---

# Terraform Cloud Plan JSON

Download and analyze structured plan JSON output from Terraform Cloud runs for detailed resource change analysis.

## When to Use This Skill

| Use this skill when... | Use a sibling instead when... |
|---|---|
| Programmatically diffing which resources a plan will create/update/delete | Reading the human-readable plan/apply log (`tfc-run-logs`) |
| Inspecting provider versions or planned output values in a run | Checking only the pass/fail status of a run (`tfc-run-status`) |
| Auditing resource replacement reasons across a plan | Listing multiple runs to find the right run ID (`tfc-list-runs`) |
| Feeding plan JSON into downstream tooling (cost, policy, drift) | Finding the latest run in a set of workspaces (`tfc-workspace-runs`) |

## Prerequisites

```bash
# TFE_TOKEN: user or team token with admin workspace access.
# Keep it in a secret manager and inject it into the command that needs it
# instead of exporting it, e.g. `fnox exec --only TFE_TOKEN -- <cmd>` or `op run -- <cmd>`.
export TFE_ADDRESS="app.terraform.io"    # Optional
```

## Core Commands

### Download Plan JSON

```bash
#!/bin/bash
set -euo pipefail

TOKEN="${TFE_TOKEN:?TFE_TOKEN not set}"
BASE_URL="https://${TFE_ADDRESS:-app.terraform.io}/api/v2"
RUN_ID="${1:?Usage: $0 <run-id> [output-file]}"
OUTPUT="${2:-plan.json}"

# Download with redirect following (API returns 307)
curl -fsSL --header "Authorization: Bearer $TOKEN" \
  -o "$OUTPUT" \
  "$BASE_URL/runs/$RUN_ID/plan/json-output"

echo "Plan JSON saved to: $OUTPUT"
```

### Download via Plan ID

```bash
TOKEN="${TFE_TOKEN:?TFE_TOKEN not set}"
BASE_URL="https://${TFE_ADDRESS:-app.terraform.io}/api/v2"
PLAN_ID="plan-xyz789"

curl -fsSL --header "Authorization: Bearer $TOKEN" \
  -o plan.json \
  "$BASE_URL/plans/$PLAN_ID/json-output"
```

## Analysis Commands

These read the downloaded `plan.json`. Download once: it saves API calls, and the file stays available between Bash calls.

A replacement carries both `create` and `delete`, so it is counted in each of those, as in Terraform's own `Plan: 1 to add, 0 to change, 1 to destroy`.

### Resource Change Summary

```bash
jq '{
    terraform_version: .terraform_version,
    format_version: .format_version,
    summary: {
      create: [.resource_changes[] | select(.change.actions | contains(["create"]))] | length,
      update: [.resource_changes[] | select(.change.actions | contains(["update"]))] | length,
      delete: [.resource_changes[] | select(.change.actions | contains(["delete"]))] | length,
      replace: [.resource_changes[] | select(.change.actions | contains(["delete", "create"]))] | length,
      read: [.resource_changes[] | select(.change.actions | contains(["read"]))] | length,
      no_op: [.resource_changes[] | select(.change.actions == ["no-op"])] | length
    }
  }' plan.json
```

### List Resources Being Created

```bash
jq -r '.resource_changes[] | select(.change.actions | contains(["create"])) | .address' plan.json
```

### List Resources Being Destroyed

```bash
jq -r '.resource_changes[] | select(.change.actions | contains(["delete"])) | .address' plan.json
```

### List Resources Being Updated

```bash
jq -r '.resource_changes[] | select(.change.actions | contains(["update"])) | .address' plan.json
```

### Resources Being Replaced

```bash
jq -r '.resource_changes[] | select(.change.actions | contains(["delete", "create"])) |
    "\(.address) (replace due to: \(.action_reason // "unknown"))"' plan.json
```

### Detailed Resource Changes

```bash
jq '.resource_changes[] | select(.change.actions != ["no-op"]) | {
    address: .address,
    actions: .change.actions,
    before: .change.before,
    after: .change.after
  }' plan.json
```

### Show What's Changing in a Specific Resource

```bash
RESOURCE="aws_instance.web"

jq --arg addr "$RESOURCE" '
    .resource_changes[] | select(.address == $addr) | {
      address: .address,
      actions: .change.actions,
      before: .change.before,
      after: .change.after,
      after_unknown: .change.after_unknown
    }' plan.json
```

### Provider Versions Used

```bash
jq '.configuration.provider_config | to_entries | map({
    provider: .key,
    version: .value.version_constraint
  })' plan.json
```

### Output Values

```bash
jq '.output_changes | to_entries | map({
    name: .key,
    actions: .value.actions,
    sensitive: .value.after_sensitive
  })' plan.json
```

### Variables Used

```bash
jq '.variables | keys' plan.json
```

## Plan JSON Structure

The plan JSON output follows Terraform's JSON plan format:

```json
{
  "format_version": "1.2",
  "terraform_version": "1.17.3",
  "planned_values": { ... },
  "resource_changes": [
    {
      "address": "aws_instance.web",
      "mode": "managed",
      "type": "aws_instance",
      "name": "web",
      "provider_name": "registry.terraform.io/hashicorp/aws",
      "change": {
        "actions": ["create"],
        "before": null,
        "after": { ... },
        "after_unknown": { ... },
        "before_sensitive": false,
        "after_sensitive": { ... }
      }
    }
  ],
  "output_changes": { ... },
  "configuration": { ... },
  "variables": { ... }
}
```

### Change Actions

- `["create"]` - Resource will be created
- `["delete"]` - Resource will be destroyed
- `["update"]` - Resource will be updated in-place
- `["delete", "create"]` - Resource will be replaced
- `["create", "delete"]` - Resource will be replaced, new one first (`create_before_destroy`)
- `["forget"]` - Resource will leave the state without being destroyed
- `["read"]` - Data source will be read
- `["no-op"]` - No changes

## Important Notes

- **Requires Terraform 0.12+** for JSON output support
- **The plan holds sensitive values in plain text**; `*_sensitive` only marks them. Do not paste `before`/`after` into issues or chat, and delete `plan.json` when done
- **Returns 204 No Content** if plan hasn't completed yet; `curl -f` still exits 0 and leaves an empty or missing file, so check that `plan.json` is not empty
- **Follow redirects** - API returns HTTP 307 to temporary download URL
- **Temporary URL** - Download URL is valid for ~1 minute
- **Admin access required** - Need admin permissions on the workspace

## Error Handling

### 204 No Content
Plan hasn't completed yet. Check run status first.

### 401 Unauthorized
Token is invalid or expired.

### 404 Not Found
Run doesn't exist, or the token lacks admin access to the workspace. An organization token never works here.

## See Also

- `tfc-run-logs`: Get plan/apply logs (human-readable)
- `tfc-run-status`: Quick status check for a run
- `tfc-list-runs`: List recent runs in a workspace
