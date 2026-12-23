# story-audit — Step 7 Task-Registry Update

Replace `success` and the two `0`s with the run's values: stories in the inventory, then Tier-1 gaps.

```bash
jq --arg now "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
   --arg result "success" \
   --argjson stories 0 \
   --argjson gaps 0 \
   '.task_registry["story-audit"].last_completed_at = $now |
    .task_registry["story-audit"].last_result = $result |
    .task_registry["story-audit"].stats.items_processed = $stories |
    .task_registry["story-audit"].stats.tier1_gaps = $gaps' \
   docs/blueprint/manifest.json > docs/blueprint/manifest.json.tmp \
   && mv docs/blueprint/manifest.json.tmp docs/blueprint/manifest.json
```

The result is `"success"`, `"{N} drift entries"`, or `"failed: {reason}"`.
