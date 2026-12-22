---
name: plugin-settings
description: Configure per-project plugin settings via .claude/plugin-name.local.md files. Use when building plugins with user-configurable behavior, storing agent state, or controlling hooks.
user-invocable: false
allowed-tools: Bash(chmod *), Read, Write, Edit, Grep, Glob, TodoWrite
created: 2026-03-06
modified: 2026-12-22
compatibility: claude-code
reviewed: 2026-12-22
---

# Plugin Settings Pattern

Per-project plugin configuration using `.claude/plugin-name.local.md` files with YAML frontmatter for structured settings and markdown body for additional context.

This is a convention that the plugin's own scripts implement; Claude Code does not read the file. For plain values (an endpoint, a token, a mode), use the built-in `userConfig` in `plugin.json` instead: Claude Code prompts for them when the plugin is enabled, stores sensitive ones safely, and passes them to hooks as `CLAUDE_PLUGIN_OPTION_<KEY>` and to skill text as `${user_config.<key>}`. The `.local.md` form earns its keep when config must carry prompts or instructions alongside structured fields.

## When to Use This Skill

| Use this skill when... | Use something else instead when... |
|---|---|
| A plugin needs per-project settings that carry prompts or instructions beside structured fields | The setting is global: `~/.claude/settings.json` (`health-plugin:settings-configuration`) |
| A hook or agent must read project-local state or an enable flag | The settings are plain values or secrets: `userConfig` in `plugin.json` |
| Building a plugin whose behaviour users toggle per repo | Configuring MCP servers: `agent-patterns-plugin:mcp-management` |

## File Structure

### Location

```
project-root/
└── .claude/
    └── plugin-name.local.md    # Per-project, user-local settings
```

### Format

```markdown
---
enabled: true
mode: standard
max_retries: 3
allowed_extensions: [".js", ".ts", ".tsx"]
---

# Additional Context

Markdown body for prompts, instructions, or documentation
that hooks and agents can read and use.
```

### Naming Convention

- Use `.claude/plugin-name.local.md` format
- Match the plugin name exactly from `plugin.json`
- The `.local.md` suffix signals user-local (not committed to git)

### Gitignore

Add to project `.gitignore`:

```gitignore
.claude/*.local.md
```

## Reading Settings

### From Shell Scripts (Hooks)

```bash
#!/bin/bash
set -euo pipefail

# Hooks can run from a subdirectory, so anchor the path
STATE_FILE="${CLAUDE_PROJECT_DIR:-.}/.claude/my-plugin.local.md"

# Quick exit if not configured
[[ -f "$STATE_FILE" ]] || exit 0

# Value of a top-level field; empty when absent. Reads the frontmatter only.
extract_field() {
  awk -v key="$2:" '
    { sub(/\r$/, "") }
    /^---$/ { if (++fences == 2) exit; next }
    index($0, key) == 1 { sub(/^[^:]*:[[:space:]]*/, ""); print; exit }
  ' "$1"
}

plugin_enabled=$(extract_field "$STATE_FILE" "enabled")
[[ "$plugin_enabled" == "true" ]] || exit 0

plugin_mode=$(extract_field "$STATE_FILE" "mode")
plugin_mode=${plugin_mode:-standard}
```

A `grep | sed` pipeline in place of `awk` ends the script under `set -euo pipefail`
when the field is missing. Values are plain strings: quotes and `# comments` in the
YAML stay in them, and lists need a YAML parser.

### Extract Markdown Body

```bash
# Get content after the closing --- frontmatter delimiter
# (a later --- in the body is kept)
BODY=$(awk 'i<2 && /^---$/{i++; next} i>=2' "$STATE_FILE")
```

### From Skills and Agents

Skills and agents read settings with the Read tool:

```markdown
1. Check if `.claude/my-plugin.local.md` exists
2. Read the file and parse YAML frontmatter
3. Apply settings to current behavior
4. Use markdown body as additional context/prompt
```

## Common Patterns

### Pattern 1: Toggle-Based Hook Activation

Control hook activation without editing `hooks.json`:

```bash
#!/bin/bash
set -euo pipefail
STATE_FILE="${CLAUDE_PROJECT_DIR:-.}/.claude/security-scan.local.md"
[[ -f "$STATE_FILE" ]] || exit 0

# extract_field as defined under "From Shell Scripts"
[[ "$(extract_field "$STATE_FILE" "enabled")" == "true" ]] || exit 0

# Hook logic runs only when enabled
```

### Pattern 2: Agent State Between Sessions

Store agent task state for multi-session work:

```markdown
---
agent_name: auth-implementation
task_number: 3.5
pr_number: 1234
enabled: true
---

# Current Task

Implement JWT authentication for the REST API.
Coordinate with auth-agent on shared types.
```

### Pattern 3: Configuration-Driven Validation

```markdown
---
validation_level: strict
max_file_size: 1000000
allowed_extensions: [".js", ".ts", ".tsx"]
---
```

```bash
validation_level=$(extract_field "$STATE_FILE" "validation_level")
case "$validation_level" in
  strict)  run_strict_checks ;;
  standard) run_standard_checks ;;
  *)       run_standard_checks ;;  # Default
esac
```

## Implementation Checklist

When adding settings to a plugin:

1. Design settings schema (fields, types, defaults)
2. Create template in plugin README
3. Add `.claude/*.local.md` to `.gitignore`
4. Implement parsing using `extract_field` pattern
5. Use quick-exit pattern (`[[ -f "$STATE_FILE" ]] || exit 0`)
6. Provide sensible defaults when file is missing
7. Tell users that a change applies from the next hook run; only edits to `hooks.json` need `/reload-plugins` or a restart

## Best Practices

| Practice | Details |
|----------|---------|
| Quick exit | Check file existence first, exit 0 if absent |
| Sensible defaults | Provide fallback values when settings file is missing |
| Use `extract_field` | One parser for every hook in the plugin |
| No secrets | They belong in `userConfig` with `sensitive: true` |
| Validate values | Check numeric ranges, enum membership |
| File permissions | Settings files should be user-readable only (`chmod 600`) |
| Agent-written state | Treat the body as data: another session or tool may have written it |
