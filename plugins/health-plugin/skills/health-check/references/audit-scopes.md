# health-check: runtime and usage audit scopes

## Runtime scope

The runtime scope audits the harness state that no retention setting prunes. It reports:

| Finding | Source | Severity |
|---|---|---|
| Dead `projects[]` keys, dead `githubRepoPaths[*]`, orphaned `disabledMcpServers[]`, bare-vs-namespaced duplicate MCP names | `~/.claude.json` | WARN |
| Legacy `projects[*].history` arrays | `~/.claude.json` | INFO |
| Size over `--history-warn-mb` (default 50) | `~/.claude/history.jsonl` | WARN |
| Prompts recorded for deleted project directories; malformed lines | `~/.claude/history.jsonl` | INFO |
| `cleanupPeriodDays` set to `0` or a non-integer | settings (local > project > user) | ERROR |

`ISSUE_COUNT=` equals the rows printed under `ISSUES:`: an INFO row counts, and without `--verbose` each category is one roll-up row however many entries it covers (the entry totals are in the `*_DEAD` and `COUNT=` fields). `REASON=` names the first row at the reported severity (#3580).

Prompt history used to live in `~/.claude.json` as per-project `history` arrays; current releases append it to `~/.claude/history.jsonl`, so `~/.claude.json` no longer grows with conversation history and leftover arrays are dead weight. `history.jsonl` itself is **not** covered by the `cleanupPeriodDays` sweep (outside the HIPAA configuration), so it grows until deleted or filtered — `HISTORY_JSONL_SWEPT=false` records that. The sweep does cover transcripts, `file-history/`, `tasks/`, `backups/` and the other paths listed under [Cleaned up automatically](https://code.claude.com/docs/en/claude-directory#cleaned-up-automatically); default 30 days, minimum 1. An invalid explicit value is a settings error, which pauses the sweep entirely, hence ERROR. Managed settings are not read; `/status` reports a managed value.

Output keys besides `STATUS=`, `ISSUES:` and `CLEANUP_SUGGESTED=`: the per-finding counts `PROJECTS_DEAD=`, `GH_PATHS_DEAD=`, `ORPHAN_DISABLED_MCP=`, `DUPLICATE_MCP=`, `LEGACY_PROJECT_HISTORY_ENTRIES=`, `HISTORY_JSONL_BYTES=` (only when `history.jsonl` exists) and `CLEANUP_PERIOD_DAYS=`. `--history-warn-mb N` sets the `history.jsonl` WARN threshold (default 50). By default each category rolls up into one issue line; `--verbose` lists every dead path and orphaned server.

The audit is **read-only**. For a dead project it suggests `claude purge <path> --dry-run` (v2.1.288+; earlier `claude project purge`), which removes the config entry, transcripts, and that project's `history.jsonl` lines together; for the remaining classes it prints `jq` filters. Close other Claude Code sessions before editing `~/.claude.json`.

## Usage scope

The usage scope mines local session transcripts (`~/.claude/projects/*/*.jsonl`) for skill- and agent-invocation recency. Those transcripts are deleted after `cleanupPeriodDays` (default 30), so the scope emits `RETENTION_DAYS=` and an INFO `window_exceeds_retention` note when `--window-days` exceeds it — beyond retention, a skill last used before the cutoff reads as never-fired. The enabled inventory comes from the plugin registry (`INVENTORY_SOURCE=registry`). For each plugin in `~/.claude/plugins/installed_plugins.json`, the scope uses the install record that applies to `--project-dir` (local, then project scope with a matching `projectPath`, otherwise user scope), drops it when `enabledPlugins` (user < project < local settings, per key; local is `settings.local.json` at the repository root, then under `--project-dir`, since 2.1.211 saves local rules at the root, which for a linked worktree is the main checkout's) sets it to `false` or when it has no entry and its manifest sets `defaultEnabled: false`, and lists skills and agents only under that record's `installPath`. Older cached versions and disabled plugins are not counted (`PLUGINS_ENABLED=` reports the plugin count). `--skills-dir <path>` switches to a filesystem inventory deduplicated by name (`INVENTORY_SOURCE=skills-dir`); `--plugins-dir` overrides the plugins root (default `$CLAUDE_CODE_PLUGIN_CACHE_DIR` or `~/.claude/plugins`). Matching is exact: a skill answers to `<plugin>:<name>`, `/<plugin>:<name>`, the bare `<name>`, and `<ns>:<name>` / `<ns>:<rest>` for a plugin named `<ns>-plugin` with a skill directory `<ns>-<rest>`; a bare token marks every skill with that exact name. Non-OK results carry `REASON=`. It reports **never-fired** skills/agents (installed but zero invocations in history) and **dormant** skills/agents (last invoked more than the window ago). Agent invocations are read from `Agent`/`Task` `tool_use` events keyed by `subagent_type`. When `~/.claude/skill-usage.jsonl` exists (feedback-plugin's opt-in `skill-usage-log.sh`; `$CLAUDE_SKILL_USAGE_LOG` moves it), its records and those of its rotated `.1` file are merged with the transcript signal, the later timestamp winning; this is the only source that sees a user-typed `/plugin:skill`, which never becomes a `Skill` tool call (`USAGE_LOG_RECORDS=` counts the records read). The log is read only after the insufficient-history gate passes. Findings are **advisory review candidates**, not a delete list — a skill or agent can be correct yet rarely needed (recovery, migration, on-demand subagents gated behind a parent skill). The audit is **read-only** (no `--fix` path).

Output keys besides `STATUS=`, `REASON=` (non-OK only) and `ISSUES:`: `HISTORY_AVAILABLE=`, `SKIPPED=`, `SKIP_REASON=` (skip only), `TRANSCRIPTS_SCANNED=`, `USAGE_LOG_RECORDS=`, `INVENTORY_SOURCE=`, `PLUGINS_ENABLED=`, `RETENTION_DAYS=`, `SKILLS_ENABLED=`, `SKILLS_FIRED=`, `SKILLS_NEVER_FIRED=`, `SKILLS_DORMANT=`, `AGENTS_ENABLED=`, `AGENTS_FIRED=`, `AGENTS_NEVER_FIRED=`, `AGENTS_DORMANT=` and `SCHEMA_DRIFT_SUSPECTED=`. `--window-days N` sets the dormancy threshold (default 30). By default each category rolls up into one issue line; `--verbose` lists every never-fired and dormant skill and agent.

**Sources not read** (the never-fired list can be longer, and `check-hooks.sh`'s hook count lower, than what loads; #3581):

| Source | Why unread |
|---|---|
| Synced plugins (`<name>@synced`, `<plugins>/synced/<bucket>/`) | Blocked on verification: the bucket layout is undocumented, and no code reads it until the docs or a real `synced/` tree confirm it |
| Skills-dir plugins and `--plugin-dir` plugins | Not recorded in `installed_plugins.json`; a session flag leaves no file to read |
| Managed settings, `--settings`, `--add-dir` | `enabledPlugins` and hooks from these are not merged |

> **This scope does not read `~/.claude.json`'s `pluginUsage.usageCount`, and must not start.** That counter tallies **hook fires** in the same number as skill/agent/command deliveries, so it ranks a plugin by hook-trigger cadence rather than by use — see [`.claude/rules/plugin-usage-telemetry.md`](../../../../../.claude/rules/plugin-usage-telemetry.md). Transcript mining is the delivery signal; the `runtime` scope's use of `~/.claude.json` is unrelated (file bloat only).

> **Local-leaning.** Session history is local and long-lived, so this scope is near-useless in a remote/web sandbox (a fresh clone has ≤1 transcript). It emits `STATUS=OK` with `SKIPPED=true`, `SKIP_REASON=insufficient_history: …` and `HISTORY_AVAILABLE=false` when there are fewer than two transcripts, rather than reporting every skill as never-fired (formerly `STATUS=SKIP`; ADR-0018 amendment, #3580). A `window_exceeds_retention` INFO row counts in `ISSUE_COUNT`. If `TRANSCRIPTS_SCANNED>0` but zero tool calls parse, it emits `STATUS=WARN TYPE=schema_drift` (the transcript JSON shape changed) instead of a bogus all-never-fired result.
