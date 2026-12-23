# Health Check Reference

## Diagnostic Report Template

```
Claude Code Health Check
========================
Project: <current-directory>
Date: <timestamp>

Plugin Registry
---------------
Status: [OK|WARN|ERROR]
- Installed plugins: N
- Project-scoped: N
- Orphaned entries: N
- Issues: <details if any>

Settings Files
--------------
Status: [OK|WARN|ERROR]
- User settings: [OK|MISSING|INVALID]
- Project settings: [OK|MISSING|INVALID]
- Local settings: [OK|MISSING|N/A]
- Permission patterns: N configured
- Issues: <details if any>

Hooks
-----
Status: [OK|WARN|ERROR], or "not configured"
- Configured hooks: N
- Issues: <details if any>

MCP Servers
-----------
Status: [OK|WARN|ERROR], or "not configured"
- Configured servers: N (scanned M .mcp.json locations)
- <server-name>: <path/to/.mcp.json>
- Shadowed: <server-name> in <outer .mcp.json> (overridden by <nearer .mcp.json>)
- Issues: <details if any>

Permissions Coverage
--------------------
Status: [OK|WARN|ERROR]
- Scanned: <justfile, Makefile, .pre-commit-config.yaml | none>
- Tools found: N (covered N, missing N)
- Missing: <tool> in <file> — `<first unmatched command>`
- Unused project rules: N

Summary
-------
[All checks passed | N issues found]

Recommended Actions:
1. <action if needed>
2. <action if needed>

Run `/health:check --scope=registry --fix` to fix plugin registry issues.
Settings, hook, MCP and permission findings have no `--fix` path: fix them by hand.
```

## Summary Table

Include a summary table in the Step 3 report, one row per check:

| Check | Status | Issues |
|-------|--------|--------|
| Plugin registry | OK/WARN/ERROR | ... |
| Settings files | OK/WARN/ERROR | ... |
| Hooks configuration | OK/WARN/ERROR ("not configured" when `CONFIGURED=false`) | ... |
| MCP servers | OK/WARN/ERROR ("not configured" when `CONFIGURED=false`) | ... |
| SessionStart smoke test | OK/WARN/ERROR | ... |
| Pre-commit config | OK/WARN/ERROR/SKIP | ... |
| Permissions coverage | OK/WARN/ERROR | ... |
| Marketplace enrollment | OK/WARN/ERROR | ... |
| Registry audit | OK/WARN/ERROR | ... |
| Stack audit | OK/WARN/ERROR | ... |
| Agentic audit | OK/WARN/ERROR | ... |
| Runtime audit | OK/WARN/ERROR | ... |
| Usage audit | OK/WARN/ERROR ("skipped" when `SKIPPED=true`, cause in `SKIP_REASON=`) | ... |

## Known Issues Database

| Issue | Symptoms | Solution |
|-------|----------|----------|
| #14202 | Plugin shows "installed" but not active in project | Install it from this project with `claude plugin install <plugin>@<marketplace> --scope project` (or `--scope local`); `--fix` only removes orphaned entries |
| Orphaned projectPath | Plugin was installed for deleted project | Run `/health:check --scope=registry --fix` |
| Invalid JSON | Settings file won't load | Validate and fix JSON syntax |
| Hook timeout | Commands hang or fail silently | Hook `timeout` is in **seconds**. `check-hooks.sh` reports `ms_timeout` at 1000 or more (a millisecond figure written as seconds; divide by 1000) and `high_timeout` above the event's limit, shown as `LIMIT=`: 300 s for `SessionStart`/`Setup` install hooks, 60 s for every other event |
