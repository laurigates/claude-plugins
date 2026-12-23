---
name: hooks-configuration
description: Claude Code hooks configuration and development. Use when the user mentions hooks, PreToolUse, PostToolUse, SessionStart, SubagentStart, PermissionRequest, or TaskCompleted.
user-invocable: false
allowed-tools: Bash(cat *), Read, Write, Edit, Glob, Grep, TodoWrite
created: 2025-12-16
modified: 2026-12-23
compatibility: claude-code
reviewed: 2026-12-23
---

# Claude Code Hooks Configuration

Expert knowledge for configuring and developing Claude Code hooks to automate workflows and enforce best practices.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|------------------------|---------------------------|
| Configuring hook lifecycle events (PreToolUse, PostToolUse, etc.) | Writing general shell scripts unrelated to hooks |
| Blocking dangerous commands or enforcing patterns | Setting up CI/CD pipelines (use CI tooling) |
| Auto-formatting files after edits | Configuring Claude Code settings unrelated to hooks |
| Injecting context at session or subagent start | Writing standalone automation scripts |
| Setting up PermissionRequest auto-approve/deny | Managing project permissions via settings.json directly |
| Developing prompt or agent hooks for judgment-based decisions | Building MCP servers or custom tool integrations |

## Core Concepts

**What Are Hooks?**
Hooks are user-defined handlers (shell commands, HTTP calls, MCP tools or LLM prompts) that execute at specific points in Claude Code's lifecycle. Unlike relying on Claude to "decide" to run something, hooks provide **deterministic, guaranteed execution**.

**Why Use Hooks?**

- Enforce code formatting automatically
- Block dangerous commands before execution
- Inject context at session start
- Log commands for audit trails
- Send notifications when tasks complete

## Hook Lifecycle Events

| Event | When It Fires | Key Use Cases |
|---|---|---|
| **SessionStart** | Session begins, resumes, or restarts after `/clear` or compaction | Environment setup, context loading |
| **SessionEnd** | Session terminates | Cleanup, state persistence |
| **UserPromptSubmit** | User submits prompt | Input validation, context injection |
| **UserPromptExpansion** | A typed skill/command/MCP prompt expands, before it reaches Claude | Block a command, inject skill-specific context |
| **PreToolUse** | Before tool execution | Permission control, blocking dangerous ops |
| **PostToolUse** | After a tool succeeds | Auto-formatting, logging, validation |
| **PostToolUseFailure** | After a tool fails | Error handling, guidance for the retry |
| **PostToolBatch** | A batch of parallel tool calls has resolved, before the next model call | Inject context once per batch, stop the loop |
| **PermissionRequest** | A tool call needs a permission decision | Allow or deny without a user prompt |
| **PermissionDenied** | Auto mode denies a tool call | Audit denials, tell the model it may retry (`retry: true`) |
| **Stop** | **Main agent** finishes responding | Notifications, git reminders |
| **SubagentStart** | Subagent (Agent tool) is spawned | Context injection; it cannot block or change the prompt |
| **SubagentStop** | **Subagent** finishes | Per-task completion evaluation |
| **TaskCreated** / **TaskCompleted** | A task is being created / marked complete | Validation gates (exit 2 rejects) |
| **TeammateIdle** | Agent-team teammate is about to go idle | Keep it working (exit 2) |
| **WorktreeCreate** | A worktree is being created | **Replaces** git's default creation; must print the new path |
| **WorktreeRemove** | A worktree made by a WorktreeCreate hook is being removed | Matching cleanup |
| **PreCompact** / **PostCompact** | Before / after context compaction | Add summary instructions, transcript backup |
| **Notification** | Claude Code sends a notification | Custom alerts |
| **ConfigChange** | A configuration file changes during a session | Audit or block the reload |
| **PreModelSwitch** | A user or client requests a model switch (not automatic fallbacks) | Block or record the switch |
| **PostModelSwitch** | After the session model has changed, for any reason | Log the new model, add context |

Less common events: `Setup`, `InstructionsLoaded`, `PreSkillShellCommand`, `MessageDisplay`, `StopFailure`, `Interrupt`, `CwdChanged`, `DirectoryAdded`, `FileChanged`, `Elicitation`, `ElicitationResult`.

> **Stop vs SubagentStop**: `Stop` fires at the session level when the main agent finishes a response turn. `SubagentStop` fires when an individual subagent (spawned via the Agent tool) completes. Use `Stop` for session-level notifications; use `SubagentStop` for per-task quality gates.

For each event's full input schema and decision fields, read the [official hooks reference](https://code.claude.com/docs/en/hooks.md). Event names and fields change between releases, so check it before relying on a field.

## Configuration

### File Locations

Hooks are configured in settings files:

- **`~/.claude/settings.json`** - User-level (applies everywhere)
- **`.claude/settings.json`** - Project-level (committed to repo)
- **`.claude/settings.local.json`** - Local project (not committed)
- **A plugin's `hooks` directory (`hooks.json`)**, or `hooks` in its `plugin.json` - active while the plugin is enabled. Only these can use `${CLAUDE_PLUGIN_ROOT}`; a settings file uses `$CLAUDE_PROJECT_DIR`

Claude Code merges all matching hooks from all files and runs them in parallel, so one hook cannot rely on another having finished.

### Frontmatter Hooks (Skills and Subagents)

Hooks can also be defined in skill and subagent frontmatter using the `hooks` field. They run once the skill is invoked, or while the subagent runs:

Example frontmatter: [references/frontmatter-hooks.md](references/frontmatter-hooks.md).

### Basic Structure

```json
{
  "hooks": {
    "EventName": [
      {
        "matcher": "ToolPattern",
        "hooks": [
          {
            "type": "command",
            "command": "your-command-here",
            "timeout": 30
          }
        ]
      }
    ]
  }
}
```

### Matcher Patterns

| Matcher | Read as |
|---|---|
| Only letters, digits, `_`, `-`, spaces, `,` and `\|` (`"Bash"`, `"Edit\|Write"`) | Exact names, `\|` or `,` separated |
| Anything else (`"Notebook.*"`, `"mcp__github__.*"`) | Unanchored JavaScript regex; anchor with `^…$` when needed |
| `"*"`, `""` or omitted | Everything |

A matcher filters the tool name on tool events, and another field elsewhere (the start source on `SessionStart`, the agent type on `SubagentStart`). `Stop`, `UserPromptSubmit`, `PostToolBatch`, `TaskCreated`, `TaskCompleted`, `TeammateIdle`, `WorktreeCreate` and `WorktreeRemove` ignore it. It is never a permission rule: to filter on arguments, set `"if": "Bash(git *)"` on the handler. `if` is best-effort, so the script still has to check the command.

## Input/Output Schema Summary

Hooks receive JSON via stdin with common fields (`session_id`, `transcript_path`, `cwd`, `hook_event_name`, and on most events `permission_mode`). Event-specific fields include `tool_name` and `tool_input` for PreToolUse, plus `tool_response` for PostToolUse, and `agent_id`/`agent_type` for SubagentStart.

**Exit codes**: 0 = no objection, 2 = block on events that can block (stderr shown to Claude), other = non-blocking error: the action goes ahead. A guard that must hold when it crashes or times out needs `"onFailure": "block"` (Claude Code 2.1.295+). Exit 2 is not a decision on PermissionRequest.

**JSON responses** (exit 0) vary by event: PreToolUse uses `hookSpecificOutput` with `permissionDecision`; PermissionRequest uses `hookSpecificOutput.decision.behavior`; Stop/SubagentStop use `decision`/`reason`; SessionStart and SubagentStart use `hookSpecificOutput` with `additionalContext`. A field that belongs to another event is ignored without an error.

For schemas and examples, see [REFERENCE.md](REFERENCE.md).

## Common Hook Patterns

Worked scripts (block dangerous commands, auto-format after edits, tool reminders, SessionStart context): [references/hook-patterns.md](references/hook-patterns.md).

For additional patterns (subagent context, desktop notifications, audit logging, auto-approve, worktree creation, task gating), see [REFERENCE.md](REFERENCE.md).

## Hook Types

Five hook types: `command` (shell script), `http` (POST to an endpoint), `mcp_tool` (a tool on a connected MCP server), `prompt` (single-turn LLM call), and `agent` (multi-turn with tool access, experimental). Use `command` for deterministic rules; `prompt`/`agent` for judgment-based decisions. `async: true` runs a command hook in the background, where it cannot block. `once: true` works only in skill frontmatter.

Which events accept `prompt` and `agent` hooks, `CLAUDE_ENV_FILE`, and configuration examples: [REFERENCE.md](REFERENCE.md).

## Handling Blocked Commands

When a PreToolUse hook blocks a command:

| Situation                 | Action                                                           |
| ------------------------- | ---------------------------------------------------------------- |
| Hook suggests alternative | Use the suggested tool/approach                                  |
| Alternative won't work    | Ask user to run command manually                                 |
| User says "proceed"       | Still blocked - explain and provide command for manual execution |

**Critical**: User permission does NOT bypass hooks. Retrying a blocked command will fail again.

**When command is legitimately needed:**

1. Explain why the command is required
2. Describe alternatives considered and why they won't work
3. Provide exact command for user to run manually; several commands go on one line joined with `&&` (`agent-patterns-plugin:user-command-handoff`)
4. Let user decide

## Timeout Guidelines

`timeout` is in **seconds**. Defaults: 600 for `command`, `http` and `mcp_tool` hooks, 30 for `prompt`, 60 for `agent`; `UserPromptSubmit` hooks get 30. Set explicit timeouts to document intent:

| Hook Type | Recommended Timeout | Use Case |
|-----------|---------------------|----------|
| SessionStart | 120–300s | Tests, linters, dependency checks |
| SessionEnd | see the note | Logging, cleanup, state saving |
| Stop / SubagentStop | 30–60s | Git status checks, quick validations |
| PreToolUse | 10–30s | Quick validations |
| PostToolUse | 30–120s | Logging, notifications |
| PermissionRequest | 5–15s | Keep fast for good UX |

All `SessionEnd` hooks share a 1.5 s budget. A `timeout` in a settings file raises it, up to 60 s; a `timeout` in a plugin does not. `CLAUDE_CODE_SESSIONEND_HOOKS_TIMEOUT_MS` sets it directly.

For slow work, run it in a background subshell: [references/hook-patterns.md](references/hook-patterns.md#background-subshell-pattern-recommended-for-slow-hooks).

## Best Practices

| Area | Key Points |
|------|------------|
| Script | Read stdin with `cat`; parse with `jq`; quote all vars; exit 2 to block, 0 to allow; stderr for messages; keep < 5s |
| Config | `$CLAUDE_PROJECT_DIR` for portable paths; explicit timeouts; specific matchers over wildcards; test before enabling |
| Security | Validate all inputs; use absolute paths; avoid `.env` / `.git/` directly; review before deploy |

## Debugging

Hook cancelled, failing, or not firing: [references/troubleshooting.md](references/troubleshooting.md).

