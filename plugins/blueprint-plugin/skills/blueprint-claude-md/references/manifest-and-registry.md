# blueprint-claude-md — Manifest and Task Registry

The bookkeeping every run records before its report. Entry point:
[`../SKILL.md`](../SKILL.md) § Step 9.

## Update the manifest

Set `updated_at`. The run itself, with the PRDs it read, goes in the task registry: the
manifest schema is closed, so add no other key.

## Update the task registry

Update the task registry entry in `docs/blueprint/manifest.json`:

```bash
jq --arg now "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  --argjson prds '["docs/prds/example.md"]' \
  '.updated_at = $now |
   .task_registry["claude-md"].last_completed_at = $now |
   .task_registry["claude-md"].last_result = "success" |
   .task_registry["claude-md"].context.source_prds = $prds' \
  docs/blueprint/manifest.json > docs/blueprint/manifest.json.tmp && mv docs/blueprint/manifest.json.tmp docs/blueprint/manifest.json
```
