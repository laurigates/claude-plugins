---
created: 2026-02-26
modified: 2026-12-03
reviewed: 2026-09-16
paths:
  - ".claude/hooks/**"
  - "**/.claude-plugin/plugin.json"
  - ".claude/settings*.json"
---

# Hook System Reference (Claude Code 2.1.251+)

Comprehensive reference for Claude Code hook events, schemas, and patterns. This supplements `.claude/rules/handling-blocked-hooks.md` with full event coverage. For guidance on when to use `type: "prompt"`, `type: "agent"`, and `type: "http"` hooks instead of `type: "command"`, see `.claude/rules/prompt-agent-hooks.md`.

> **Note (2.1.142)**: `SessionStart`, `Setup`, and `SubagentStart` accept only `type: "command"` hooks. Configuring a prompt- or agent-type hook for these events now surfaces a clear "use a command-type hook instead" error at load time, rather than silently ignoring the handler. See `.claude/rules/prompt-agent-hooks.md` for the events that do support prompt and agent hooks.

> **Note (2.1.280)**: `PermissionRequest` no longer runs `type: "agent"` hooks — their answer could never allow or deny the request. Configuring one shows an error pointing to `command` or `http` hooks.

> **Note (2.1.281)**: `claude --bg` asks for workspace trust before running project hooks.

> **Fail-closed (2.1.288, 2.1.295)**: Since 2.1.288, a `PreToolUse` or `PermissionRequest` call is **blocked** when matching its hooks fails or the tool input cannot be serialized to JSON; before, the hook was silently skipped. Every other command and HTTP hook still fails open unless it sets `onFailure: "block"` (2.1.295), which blocks the action when the hook cannot start, times out, or exits with an unexpected code. Set it only on safety hooks: a nudge that fails closed dead-ends work (`.claude/rules/hook-block-vs-nudge.md`). Since 2.1.296, a managed-settings `PreToolUse` hook denying with `"continue": false`, or a managed `prompt` hook that blocks, also ends the turn; before, it refused the call and the turn went on.

> **Plugin-hook fail-closed (2.1.299)**: Extends the notes above. An action a plugin hook can block is **refused** when the hook cannot be handed the action or cannot hand back its answer, and a tool that already ran has its result withheld. Values nested deeper than 28,000 levels are refused; before, plugin hooks were skipped on very deeply nested tool input.

> **Windows fail-open fixes (2.1.299, 2.1.309, 2.1.310)**: `PreToolUse`/`PermissionRequest` hooks no longer let a call through when Git for Windows is missing: hooks that set no shell (2.1.299), `"shell": "powershell"` hooks (2.1.309), and hooks whose command is only quoted strings, such as a quoted path (2.1.310). A Windows guard that cannot run now blocks the call.

> **Skill hook cap (2.1.304)**: the skills of one source (a repo, the user's own folder or a plugin) can register at most **1,024 hooks and 16,384 matcher characters per session**. A plugin that spreads hooks across many skills' frontmatter shares one budget.

> **Version-history sidecar**: [`docs/hooks-version-history.md`](../../docs/hooks-version-history.md) holds dated notes for bugs since fixed (2.1.141-2.1.304) and, because this file is at its 50,000-char ceiling, the hook behaviour changes from 2.1.317 on, by release window. Read it before relying on a hook detail newer than 2.1.316.

## Hook Events

### Core Session Events

| Event | When It Fires | Matcher Support |
|-------|--------------|-----------------|
| `SessionStart` | Session begins, resumes, or after `/clear` | matcher: `"startup"`, `"resume"`, `"clear"`, `"compact"`, `"fork"`, `""` (all) |
| `Setup` | `claude --init-only`, `-p --init` or `-p --maintenance` only | matcher: `"init"`, `"maintenance"` |
| `SessionEnd` | Session terminates | none |
| `UserPromptSubmit` | User submits a prompt | none |
| `UserPromptExpansion` | A typed command or MCP prompt expands, before it reaches Claude | `command_name` |
| `PreSkillShellCommand` | A skill's or command's inline `!` shell line, as it loads; can refuse it (2.1.332+, sidecar) | — |
| `PreCompact` | Before context compaction | none |
| `PostCompact` | After context compaction completes (2.1.76+) | matcher: `"manual"`, `"auto"`, `""` (all) |

> **Note (2.1.214)**: A session that begins as a fork now reports source `"fork"` — previously it reported `"resume"`. A `SessionStart` hook matched only on `"resume"` no longer fires for forked sessions; add a `"fork"` matcher (or `""`) if it should.

> **Note (2.1.299)**: `UserPromptSubmit` hooks run **before** a skill or custom slash command expands, so a hook that blocks the prompt also stops the command's embedded `!` shell lines. A skill's own front-matter `UserPromptSubmit` hook first runs on the prompt *after* the one that invokes the skill, so it cannot gate its own invocation. `SessionEnd` hooks now run on exit even while a background command is still running (2.1.300).

### Tool Execution Events

| Event | When It Fires | Matcher Support |
|-------|--------------|-----------------|
| `PreToolUse` | Before a tool executes | tool name (regex) |
| `PostToolUse` | After a tool completes | tool name (regex) |
| `PostToolUseFailure` | After a tool execution fails | tool name (regex) |
| `PermissionRequest` | Claude requests permission for a tool | tool name (regex) |
| `PermissionDenied` | Auto mode denies a tool call (not a manual denial, `PreToolUse` block or `deny` rule) | tool name (regex) |
| `PostToolBatch` | Once per resolved batch of tool calls, before the next model call | none |

### Agent Lifecycle Events

| Event | When It Fires | Matcher Support |
|-------|--------------|-----------------|
| `Stop` | **Main agent** finishes responding | none |
| `StopFailure` | The turn ends due to an API error (rate limit, auth failure, etc.) (2.1.78+) | none |
| `SubagentStart` | A subagent (Task tool) is about to start | subagent type |
| `SubagentStop` | A **subagent** finishes | none |

### Worktree Events (2.1.50+)

| Event | When It Fires | Matcher Support |
|-------|--------------|-----------------|
| `WorktreeCreate` | A new git worktree is created via `EnterWorktree` | none |
| `WorktreeRemove` | A worktree is removed after a session exits | none |

> **Note (2.1.300, 2.1.301)**: Plugin `WorktreeCreate`/`WorktreeRemove` hooks run under `--worktree` (not yet with `--tmux`). Quitting no longer removes a `WorktreeCreate`-hook worktree that may hold unpushed commits without asking.

### Agent Teams Events (2.1.50+)

| Event | When It Fires | Matcher Support |
|-------|--------------|-----------------|
| `TeammateIdle` | A teammate in an agent team goes idle | teammate name |
| `TaskCreated` | A task is created via `TaskCreate` (2.1.84+) | not stated upstream — likely task list name by analogy to `TaskCompleted`, unconfirmed |
| `TaskCompleted` | A task in the shared task list is marked complete — driven by `TaskUpdate status=completed`; those task tools are unavailable on Opus 4.8, Sonnet 5, Fable 5/5.1, Mythos 5 and newer unless `CLAUDE_CODE_ENABLE_TODO_TOOLS=1` (2.1.233), so the event does not fire on those models by default | task list name |

### MCP Events (2.1.76+)

| Event | When It Fires | Matcher Support |
|-------|--------------|-----------------|
| `Elicitation` | An MCP server requests structured user input mid-task | MCP server name |
| `ElicitationResult` | After the user responds to an MCP elicitation dialog | MCP server name |

### Notification and Config Events

| Event | When It Fires | Matcher Support |
|-------|--------------|-----------------|
| `Notification` | Claude sends a desktop/system notification | none |
| `ConfigChange` | Claude Code settings change at runtime (2.1.50+) | config key (regex) |
| `MessageDisplay` | An assistant message is about to be displayed (2.1.152+) | none |
| `PreModelSwitch` | Before the session's model is switched — block, confirm, or annotate a model switch (2.1.251+) | none |
| `PostModelSwitch` | After a model switch takes effect — block, confirm, or annotate a model switch (2.1.251+) | none |
| `CwdChanged` | The working directory changes (2.1.83+) | not stated upstream — confirm against code.claude.com/docs |
| `FileChanged` | A watched file changes on disk (2.1.83+) | not stated upstream — confirm against code.claude.com/docs |
| `InstructionsLoaded` | A rule or CLAUDE.md file is loaded into context. Since 2.1.288 it carries `agent_id`/`agent_type` when a subagent's file access triggered the load, and `effort` for files loaded on file access | not stated upstream |

> **Note (2.1.83)**: `CwdChanged` and `FileChanged` were added for reactive environment management (e.g. `direnv`). The changelog does not detail their input schema or matcher support beyond the trigger itself.

### Directory Events (2.1.219+)

| Event | When It Fires | Matcher Support |
|-------|--------------|-----------------|
| `DirectoryAdded` | A new working directory is registered mid-session, via `/add-dir` or the SDK `register_repo_root` control request | not stated upstream — confirm against code.claude.com/docs before relying on it |

---

## Stop vs SubagentStop Distinction

These are the two most commonly confused events:

| Aspect | `Stop` | `SubagentStop` |
|--------|--------|----------------|
| **Fires when** | Main session agent completes a response | A subagent spawned via the Task tool finishes |
| **Scope** | Session-level | Per-subagent |
| **Use case** | Git reminders, session-end notifications | Per-task validation, quality gates |
| **Blocking** | Can block next user turn with `"decision": "block"` | Can block subagent from being considered complete |
| **Frequency** | Once per response cycle | Once per Task tool invocation (before 2.1.311, about twice a minute for each running subagent) |

```json
// Stop — blocks the session from completing the turn
{
  "decision": "block",
  "reason": "Uncommitted changes detected. Please commit before finishing."
}

// SubagentStop — blocks the subagent result from being accepted
{
  "decision": "block",
  "reason": "Tests must pass before this task is considered complete."
}
```

---

## Timeouts

Default timeouts vary by hook type:

| Hook Type | Default Timeout |
|-----------|-----------------|
| `command` | 600 seconds (10 minutes) |
| `prompt` | 30 seconds |
| `agent` | 60 seconds |

The command hook default was increased from 60 seconds in Claude Code 2.1.50. For `prompt` and `agent` hooks a `timeout` under 1 second counts as 1 second, and their concurrency is capped per session (2.1.312; cap and queueing in `prompt-agent-hooks.md` § Optimization Tips).

| Hook Type | Recommended Timeout | Notes |
|-----------|---------------------|-------|
| `SessionStart` | 300–600s | Dependency installs can be slow |
| `SessionEnd` | 60–120s | Configurable via `CLAUDE_CODE_SESSIONEND_HOOKS_TIMEOUT_MS` |
| `PreToolUse` | 10–30s | Keep fast to avoid blocking tool execution |
| `PostToolUse` | 30–120s | Formatting, linting, logging |
| `Stop` / `SubagentStop` | 30–60s | Notifications, git checks |
| `PermissionRequest` | 5–15s | Must respond quickly for good UX |
| `WorktreeCreate` | 60–300s | May involve setup scripts |
| `WorktreeRemove` | 30–60s | Cleanup operations |
| `TeammateIdle` | 10–30s | Should assign work quickly |
| `TaskCompleted` | 30–60s | Validation before acceptance |

> **Note (2.1.296)**: To find a slow hook, run with `--debug`: command hooks on tool calls, prompts, SessionStart and Stop log their command, plugin, outcome and duration.

Set timeout explicitly even though the default is now 10 minutes — explicit timeouts document intent. The unit is **seconds**; `5000` is 83 minutes, not 5 s, and under `onFailure: "block"` a budget that never fires leaves a safety hook able to hang a session. `scripts/check-hook-timeout-units.sh` fails any plugin hook `timeout` >= 1000 (#3079):

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          {
            "type": "command",
            "command": "bash .claude/hooks/bash-validator.sh",
            "timeout": 10
          }
        ]
      }
    ]
  }
}
```

---

## Command Invocation Forms (2.1.139+)

Command hooks support two invocation forms:

| Form | Field | Shell? | Quoting | When to use |
|------|-------|--------|---------|-------------|
| Shell form | `command` (string) | Yes — runs via `sh -c` | Caller responsible for quoting | Pipes, redirects, shell builtins |
| Exec form | `args` (string array) | No — spawns directly | Path placeholders never need quoting | Path arguments with spaces, untrusted input |

```json
{
  "type": "command",
  "args": ["bash", "${CLAUDE_PLUGIN_ROOT}/hooks/validate.sh", "${CLAUDE_PROJECT_DIR}"],
  "timeout": 30
}
```

The exec form (`args: string[]`) spawns the command directly without a shell, so path placeholders like `${CLAUDE_PROJECT_DIR}` are passed as a single argument even when they contain spaces. Prefer the exec form when the only reason to use a shell would be quoting paths.

In the shell form, quote the placeholder: `"command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/<script>.sh\""`. `claude plugin validate` warns on an unquoted `${CLAUDE_PLUGIN_ROOT}` in a shell-form hook, and plugin hook-failure errors name the plugin (2.1.281).

When another enabled plugin has the same name, a plugin's hooks are left out; `/plugin` notes this since 2.1.296.

---

## Input Schemas

### Common Fields (all events)

```json
{
  "session_id": "abc-123",
  "transcript_path": "/path/to/conversation.json",
  "cwd": "/current/working/directory",
  "permission_mode": "default",
  "hook_event_name": "PreToolUse",
  "effort": {"level": "high"}
}
```

### SessionStart (resume) — Input (2.1.251+)

As of 2.1.251, a `SessionStart` hook firing with matcher `"resume"` receives additional input describing the session's staleness and the estimated cost of re-warming the prompt cache. The changelog names these two signals but not their exact field names or shape — confirm against code.claude.com/docs before parsing them in a script.

### Setup

Event field: `trigger` (`"init"` or `"maintenance"`). Cannot block; its JSON output is discarded on every exit code.

### UserPromptExpansion

Event fields: `expansion_type` (`"slash_command"` for skills and custom commands, `"mcp_prompt"` for MCP prompts), `command_name`, `command_args`, `command_source`, `prompt`. Top-level `decision: "block"` stops the expansion and shows `reason` to the user; exit 2 does the same with stderr. `hookSpecificOutput.additionalContext` is added beside the expanded prompt.

### PreToolUse / PostToolUse / PostToolUseFailure

```json
{
  "tool_name": "Bash",
  "tool_input": {
    "command": "npm test"
  },
  "tool_response": { },
  "duration_ms": 1234
}
```
`tool_response` is only present for `PostToolUse` and `PostToolUseFailure`.

### PermissionRequest (2.1.50+)

```json
{
  "tool_name": "Bash",
  "tool_input": {
    "command": "rm -rf build/"
  },
  "permission_type": "tool_use",
  "description": "Run shell command: rm -rf build/"
}
```

### PermissionDenied

Event fields: `tool_name`, `tool_input`, `tool_use_id`, `reason` (the matched classifier rule in brackets, e.g. `[Irreversible Local Destruction]`; a no-verdict denial starts `Auto mode could not evaluate this action`; `Classifier unavailable` when the classifier is down). Exit code and stderr are ignored, since the denial already happened. `hookSpecificOutput.retry: true` tells the model it may retry; it is ignored for a no-verdict denial.

### PostToolBatch

Event field: `tool_calls`, an array of `{tool_name, tool_input, tool_use_id, tool_response}` for every call in the batch. `hookSpecificOutput.additionalContext` is injected once before the next model call. `decision: "block"` or `continue: false` stops the agentic loop before that call (message from `reason`/`stopReason`, or stderr on exit 2).

### SubagentStart

```json
{
  "subagent_type": "Explore",
  "subagent_prompt": "original prompt text",
  "subagent_model": "claude-sonnet-4-6"
}
```

### Stop / SubagentStop (2.1.145+)

```json
{
  "stop_hook_active": false,
  "background_tasks": [],
  "session_crons": []
}
```

`background_tasks` and `session_crons` were added in 2.1.145 — they let a `Stop` or `SubagentStop` hook see still-running background tasks and scheduled crons before deciding whether to block the turn (e.g. don't nag about "unfinished work" while a background build is mid-flight).

### WorktreeCreate (2.1.50+)

```json
{
  "worktree_path": "/path/to/worktrees/feature-branch",
  "worktree_branch": "feature-branch",
  "worktree_name": "feature-branch"
}
```

### WorktreeRemove (2.1.50+)

```json
{
  "worktree_path": "/path/to/worktrees/feature-branch",
  "worktree_branch": "feature-branch",
  "worktree_name": "feature-branch",
  "had_changes": false
}
```

### DirectoryAdded (2.1.219+)

```json
{
  "directory": "/path/to/newly-added/dir"
}
```

Fires after `/add-dir` or the SDK `register_repo_root` control request registers a new working directory mid-session. The field name shown is a best-effort reading of the changelog entry, not a confirmed schema — verify against code.claude.com/docs before relying on it.

### TeammateIdle (2.1.50+)

```json
{
  "teammate_name": "researcher",
  "teammate_id": "agent-uuid",
  "team_name": "my-team",
  "last_task_id": "task-123",
  "last_task_status": "completed"
}
```

### TaskCompleted (2.1.50+)

```json
{
  "task_id": "task-123",
  "task_title": "Implement authentication",
  "task_owner": "researcher",
  "team_name": "my-team",
  "completed_at": "2026-02-25T14:00:00Z"
}
```

### ConfigChange (2.1.50+)

```json
{
  "config_key": "permissions.allow",
  "old_value": ["Bash(git *)"],
  "new_value": ["Bash(git *)", "Bash(npm *)"],
  "source_file": ".claude/settings.json"
}
```

### PreCompact (2.1.105+)

`PreCompact` uses only the Common Fields — no event-specific input. Since 2.1.105 a `PreCompact` hook can **block** compaction, either by exiting with code 2 (see Exit Codes) or by returning:

```json
{"decision": "block"}
```

Since 2.1.314 each `PreCompact` hook's output is cut at 10,000 characters; larger output used to make compaction fail or repeat.

### PostCompact (2.1.76+)

```json
{
  "trigger": "auto",
  "compact_summary": "Summary of compacted conversation content..."
}
```

`trigger` is `"manual"` or `"auto"`. PostCompact is observability only — no decision control.

### Elicitation (2.1.76+)

```json
// Form mode
{
  "mcp_server_name": "my-mcp-server",
  "message": "Please provide the deployment parameters",
  "mode": "form",
  "requested_schema": { }
}

// URL mode
{
  "mcp_server_name": "my-mcp-server",
  "message": "Please authorize via browser",
  "mode": "url",
  "url": "https://example.com/authorize"
}
```

### ElicitationResult (2.1.76+)

```json
{
  "mcp_server_name": "my-mcp-server",
  "action": "accept",
  "mode": "form",
  "elicitation_id": "elicit-uuid-123",
  "content": { "environment": "production" }
}
```

Output can override `action`/`content`. Exit code 2 changes action to `decline`.

### Notification (2.1.198+)

```json
{
  "message": "...",
  "source": "agent_needs_input"
}
```

`source` is `"agent_needs_input"` or `"agent_completed"` for background-agent notifications (`claude agents`), alongside the pre-existing desktop/system-notification cases. `Notification` hooks also fire for permission prompts under Claude Desktop and VS Code (2.1.233+).

---

## Output Schemas

### PreToolUse — Allow, Deny, or Modify

PreToolUse hooks wrap their JSON response in a `hookSpecificOutput` envelope:

```json
{
  "hookSpecificOutput": {
    "hookEventName": "PreToolUse",
    "permissionDecision": "allow",
    "permissionDecisionReason": "Command matches approved pattern"
  }
}
```

```json
{
  "hookSpecificOutput": {
    "hookEventName": "PreToolUse",
    "permissionDecision": "deny",
    "permissionDecisionReason": "Destructive operation blocked by policy"
  }
}
```

```json
{
  "hookSpecificOutput": {
    "hookEventName": "PreToolUse",
    "permissionDecision": "ask",
    "permissionDecisionReason": "Unusual command, require human confirmation"
  }
}
```

> **Note (2.1.89)**: A fourth `permissionDecision` value, `"defer"`, lets a headless (`-p`) session pause at the tool call instead of resolving it; resuming with `-p --resume` re-invokes the hook to re-evaluate the deferred call.

> **Note (2.1.299, 2.1.301)**: The permission prompt for a plugin or skill hook's `ask` decision names that plugin or skill (2.1.301). A write (MCP tool, file or shell) that a `PreToolUse` hook allowed no longer runs in plan mode (2.1.299).

#### Who reads `permissionDecisionReason`

The three decisions differ in **audience**, which decides whether the agent can
recover on its own:

| Decision | Tool runs? | Reason is read by | Agent can self-correct? |
|---|---|---|---|
| `allow` | yes, no prompt | nobody | n/a |
| `deny` | no | **the model** — returned as tool feedback | yes: it reads the remedy and retries |
| `ask` | pending the user's answer | **the human** — it is prompt text | no: the model never sees the string |

There is no agent-facing variant of `ask`. A "No" reaches the agent as a bare
permission denial with no explanation, which it correctly reads as a stop signal
— so an `ask` inside a workflow subagent stalls the run until a human re-prompts
it. Write the reason for whichever audience the decision actually reaches: a
question for `ask`, an instruction naming the alternative for `deny`.

Reserve `ask` for a decision that genuinely needs a human — an irreversible
mutation with no mechanical remedy. When the remedy *is* mechanical (a safer
flag, a different command), `deny` hands the decision to the agent and costs no
interruption. See `.claude/rules/hook-block-vs-nudge.md` for whether to gate at
all, and `feedback-plugin/hooks/check-open-pr.sh` for a worked example of the
`ask` → `deny` reclassification.

> **Security Note (2.1.72+)**: A hook `"allow"` never overrides a `deny` rule, managed ones included. The bypasses fixed in 2.1.72, 2.1.290 and 2.1.292 are in the version-history sidecar.

Optionally modify the tool input before execution:

```json
{
  "hookSpecificOutput": {
    "hookEventName": "PreToolUse",
    "permissionDecision": "allow",
    "updatedInput": {
      "command": "npm test -- --bail=1"
    }
  }
}
```

> **Note (2.1.85)**: The same `updatedInput` + `permissionDecision: "allow"` shape can satisfy an `AskUserQuestion` call — a headless integration collects the answer through its own UI and hands it back as `updatedInput`, instead of the question reaching a terminal.

> **Note (2.1.300)**: `updatedInput` from `PreToolUse` and `PermissionRequest` hooks is validated like Claude's own tool input: unknown keys are dropped, and input the tool rejects denies the call. A hook that rewrites input must emit a shape the tool accepts, or its rewrite becomes a denial.

### PostToolUse -- Replace Tool Output (2.1.121+)

`PostToolUse` hooks can replace tool output via `hookSpecificOutput.updatedToolOutput`.

**`updatedToolOutput` is validated against the tool's own output schema and must
be an object of that shape.** A bare string is rejected — `Invalid input:
expected object, received string`, with `"path": []` proving the *top-level*
value is schema-checked — and the harness then **silently falls back** to the
original output. The hook exits 0, nothing is logged, and it is a no-op (issue
#2275: two hooks shipped this way and discarded 29 outputs over 7.5 days).

The only safe construction is to read `.tool_response` (the harness's own object
for that tool) and overwrite exactly the field you mean, inventing no keys:

```jsonc
// Bash — tool_response is {stdout, stderr, interrupted, isImage, noOutputExpected}
{
  "hookSpecificOutput": {
    "hookEventName": "PostToolUse",
    "updatedToolOutput": {
      "stdout": "<original stdout>\n\n---\n💡 hint",
      "stderr": "",
      "interrupted": false,
      "isImage": false,
      "noOutputExpected": false
    }
  }
}
```

```bash
# jq: merge into the harness's own object rather than rebuilding it.
jq -n --argjson orig "$tool_response" --arg out "$augmented" \
  '{hookSpecificOutput: {hookEventName: "PostToolUse",
                         updatedToolOutput: ($orig + {stdout: $out})}}'
```

**Not every tool can carry a cue this way.** `Write`/`Edit` output is
`{content, filePath, originalFile, structuredPatch, type, userModified}` — it has
**no free-text field**, and `content` is the file's actual content, so a banner
appended there makes the model believe the banner was written to disk. For a cue
on `Write`/`Edit`, use the block-with-reason channel below with
`continueOnBlock: true` instead.

Pin the shape with an executable test, not a version comment — a version note
cannot detect a contract change (`.claude/rules/regression-testing.md`).

### PostToolUse -- Continue After Block (2.1.139+)

By default, a blocking `PostToolUse` hook (decision `"block"`) ends the turn with the reason shown to Claude. Set `continueOnBlock: true` on the hook handler to instead feed the rejection reason back to Claude and continue the turn — useful for soft validators that nudge a retry without aborting:

```json
{
  "type": "command",
  "command": "bash .claude/hooks/post-validate.sh",
  "continueOnBlock": true,
  "timeout": 30
}
```

This is `PostToolUse`-specific. Other events do not accept the field.

### Hook JSON Output — `terminalSequence` (2.1.141+)

Any hook can emit a `terminalSequence` field to send a terminal control sequence to the user's display — desktop notifications (OSC 9), window titles (OSC 0/2), or bells (`\a`) — without a controlling terminal:

```json
{
  "terminalSequence": "]9;Build finished"
}
```

Useful for `Stop`, `SubagentStop`, and `TaskCompleted` hooks that want to surface completion to the user even when Claude Code is running in a daemonised or backgrounded process.

### MessageDisplay — Transform or Hide a Message (2.1.152+)

`MessageDisplay` hooks fire as an assistant message is about to be rendered, letting a hook rewrite or suppress the displayed text via `hookSpecificOutput`:

```json
{
  "hookSpecificOutput": {
    "hookEventName": "MessageDisplay",
    "updatedMessage": "Redacted summary shown to the user"
  }
}
```

Return nothing (exit 0) to display the message unchanged. This affects only what the user sees — it does not alter the message in the transcript or what the model later replays.

### PermissionRequest -- Auto Approve/Deny (2.1.50+)

```json
{
  "decision": "approve",
  "reason": "Command matches trusted pattern"
}
```

```json
{
  "decision": "deny",
  "reason": "Operation not permitted in this environment"
}
```

> **Note (2.1.299, 2.1.300; Cowork)**: Under Cowork auto mode a `PermissionRequest` hook can no longer approve shell commands or subagents (2.1.299), and a `setMode` update in a `PermissionRequest` allow is ignored (2.1.300).

### Stop / SubagentStop — Block or Allow

```json
{
  "decision": "block",
  "reason": "Uncommitted changes detected. Commit your work before finishing."
}
```

Return nothing (exit 0) to allow the stop.

#### `additionalContext` — Feedback Without a Hook Error (2.1.163+)

As of 2.1.163, `Stop` and `SubagentStop` hooks can return `hookSpecificOutput.additionalContext` to give Claude feedback and **keep the turn going without being labeled a hook error**. Unlike `{"decision":"block","reason":...}` — which surfaces as a hook block — this feeds context back as ordinary guidance:

```json
{
  "hookSpecificOutput": {
    "hookEventName": "Stop",
    "additionalContext": "Reminder: the CHANGELOG still needs an entry for this change."
  }
}
```

Use it for soft nudges that should steer the next turn without the friction (and the `CLAUDE_CODE_STOP_HOOK_BLOCK_CAP` accounting) of a blocking decision. Like any model-visible output it replays each turn — keep it short and self-extinguishing (see Transcript Replay Cost).

### SubagentStart — Modify Prompt

```json
{
  "updatedPrompt": "Additional context injected...\n\nOriginal prompt here"
}
```

### SessionStart — Inject Context

```json
{
  "hookSpecificOutput": {
    "hookEventName": "SessionStart",
    "additionalContext": "Branch: main\nUncommitted: 0 files\nTests: passing"
  }
}
```

As of 2.1.152, `SessionStart` hooks accept two more `hookSpecificOutput` fields:

```json
{
  "hookSpecificOutput": {
    "hookEventName": "SessionStart",
    "reloadSkills": true,
    "sessionTitle": "Auth refactor — PR #482"
  }
}
```

| Field | Effect |
|-------|--------|
| `reloadSkills` | `true` re-scans skill directories in the same session — picks up skills installed or edited after the session began, without a restart |
| `sessionTitle` | Sets the session title on startup and resume |

### TaskCompleted — Gate Completion (2.1.50+)

```json
{
  "decision": "block",
  "reason": "Tests must pass before this task is accepted. Run: npm test"
}
```

### Elicitation — Accept, Decline, or Cancel (2.1.76+)

```json
{ "action": "accept", "content": { } }
{ "action": "decline" }
{ "action": "cancel" }
```

Exit code 2 also declines. Return nothing to show dialog to user. `{"decision":"block"}` from an Elicitation or ElicitationResult hook declines too; before 2.1.284 it was ignored.

---

## Transcript Replay Cost

A second cost axis sits alongside the timeout budget: **anything a hook
makes the model *see* lands in the transcript and is re-sent on every
subsequent turn.** A one-line hint that fires on a high-frequency tool
call isn't a one-time ~30-token cost — it's ~30 tokens × every remaining
turn in the session. Hook authors should design for "never bloats the
replayed transcript" as deliberately as "never reaches a diff."

> **Note (2.1.89)**: Hook output over 50K characters is no longer injected into context directly — it's saved to disk and the model sees a file path + preview instead. This caps the worst case of an unbounded hook output blowing up the transcript, but design for the smaller output regardless (see Design guidance below).

> **Note (2.1.280)**: The `hook_execution_complete` OTel event reports output sizes and a count of oversized outputs, so hook output cost can be measured rather than estimated. The `UserPromptSubmit` timeout notice names the hook that timed out.

> **Note (2.1.292)**: `<system-reminder>` tags written in hook output are escaped before they reach Claude, so a hook cannot pose as a harness reminder.

> **Note (2.1.307)**: The `claude_code.safety_event` OTel event is emitted for each tool call that a permission rule, auto mode, a safety check, a hook or the sandbox stopped, prompted or sent back, so hook blocks can be counted beside the other layers.

### Which output the model sees (and replays)

| Output mechanism | Reaches the model? | Replays each turn? |
|---|---|---|
| Exit 0, write to a log file / disk only | No | No — **free** |
| PreToolUse exit-2 stderr (block message) | Yes (as the tool result) | Yes |
| PostToolUse `updatedToolOutput` | Yes (replaces the tool result) — **must be an object matching the tool's own output schema**; unusable for Write/Edit, which have no free-text field (#2275) | Yes |
| SessionStart `additionalContext` | Yes (prepended to first turn) | Yes |
| `Stop` / `SubagentStop` `{"decision":"block","reason":...}` | **Yes** — the `reason` is shown so the model keeps working | Yes |
| `Stop` exit 0 (allow) | No | No — **free** |

A common misconception is that "`Stop` output never reaches the model."
It does: a blocking `Stop` hook's `reason` is precisely what tells the
model to continue, and the `CLAUDE_CODE_STOP_HOOK_BLOCK_CAP` safety net
(2.1.143+) exists *because* the model re-reads that reason and keeps
addressing it. What actually makes our `Stop` checks
(`task-completeness.sh`, `git-stash-reminder.sh`) cheap is **frequency and
conditionality**, not invisibility:

- they fire at most once per stop attempt, not per tool call;
- they stay silent (exit 0) unless there is a concrete finding; and
- they are self-extinguishing — once the agent fixes the TODO / stray
  debug line / stash, the next stop passes clean and the reason stops
  replaying.

### Design guidance

| If the hook output is… | Do |
|---|---|
| Pure observability (logging, metrics) | Write to disk, exit 0 — never emit to the model (`event-logger.sh`) |
| A correction the model needs once | Emit once, then **dedup per session** so repeats don't accumulate (`bash-antipatterns-teach.sh` keys a per-session seen-list under `${TMPDIR:-/tmp}/claude-bash-teach-seen/<session_id>`) |
| A blocking gate | Keep the message short; fire only on a real finding; make it self-extinguishing so it stops replaying once resolved |
| A safety block (`deny` / exit 2) | Make it hold under re-spelling — `command git push`, `\git push`, `git  push`, `env … git push`, a `bash -c` / `xargs` wrapper — because Fable 5.1 has been observed rewriting a routine command so a misfiring regex hook would not recognise it (system card §6.1.2). Resolve the command structurally the way `external-pr-merge-guard.sh` does (wrapper stripping, `bash -c`/heredoc body scan; `ast-grep --lang bash` where a parse helps) and fail **closed with a clear reason** on input the guard cannot parse — a hook that misfires silently is what invites the workaround, so a wrong block should say why it fired, not just refuse. (Style nudges may fail open, as `bash-antipatterns.sh`'s read-blocks do; safety blocks must not.) Auto mode is the second layer and blocks the workaround itself; the hook is the layer that works where auto mode is off. |
| High-frequency per-call feedback | Reconsider — this is the most expensive shape; cap, dedup, or move the check to `Stop` |

---

## Stop-Hook Nudges: Transcript Parsing and Confirmation Races

Stop hooks that read the transcript to decide whether to nudge (offer a
skill, remind about a wrap-up) have two failure modes observed live on
2026-06-10, when a distill nudge fired mid-`/session-wrap` and split the
skill's pending confirmation into a two-part question.

### `"role":"user"` lines are not user prompts

In the transcript JSONL, three very different things carry
`"role":"user"`:

| Line shape | Actually is | Identify by |
|---|---|---|
| Plain content string | A genuine user prompt | Neither marker below |
| Content array with `tool_use_id` | A **tool result** (harness-generated) | `"tool_use_id"` |
| Content containing `<command-name>` | A **slash-command expansion** — the skill's own markdown | `command-name>` |

Any gate on "the user said X" or "N user turns" must filter the latter
two first, or the hook will trigger on skill prose (a wind-down regex
matching "Wrap up a working session…" in an expansion) and tool-heavy
sessions will trivially pass turn floors:

```bash
user_lines=$(grep '"role":"user"' "$transcript" 2>/dev/null \
    | grep -v '"tool_use_id"' \
    | grep -v 'command-name>' || true)
```

### Stop fires while a typed confirmation is pending

`Stop` fires when the agent **ends its turn** — including ending it to
wait for a typed reply. A skill that asks a freeform "Apply? (y/n)" has
ended its turn, so every Stop hook runs *between the question and the
answer*; a `decision: block` nudge then forces an extra agent turn that
must re-stitch the pending question. Two defences, use both:

1. **Hook side** — skip when the skill the nudge feeds (or any wrap-up
   flow) is already in the transcript, via the `<command-name>` tag or
   the Skill tool's `"skill":"…"` input.
2. **Skill side** — gate confirmations with `AskUserQuestion`, which
   keeps the turn open: no Stop event, no race (see
   `skill-execution-structure.md` § Confirmation gates).

Canonical implementation with regression tests:
`session-plugin/hooks/session-end-nudge.sh` +
`session-plugin/hooks/test-session-end-nudge.sh`.

---

## PermissionRequest Hook Pattern

`PermissionRequest` hooks fire when Claude requests permission for an operation (e.g., in default permission mode). They allow automated approval/denial without user interaction. Use `command` or `http` hooks here; agent-type hooks are refused on this event (2.1.280).

### Auto-Approve Known Safe Patterns

```bash
#!/bin/bash
INPUT=$(cat)
TOOL=$(echo "$INPUT" | jq -r '.tool_name')
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')

# Auto-approve read-only git operations
if [ "$TOOL" = "Bash" ] && echo "$COMMAND" | grep -Eq '^git (status|log|diff|branch|remote)'; then
  echo '{"decision": "approve", "reason": "Read-only git operation"}'
  exit 0
fi

# Auto-approve npm test runs
if [ "$TOOL" = "Bash" ] && echo "$COMMAND" | grep -Eq '^npm (test|run test)'; then
  echo '{"decision": "approve", "reason": "Test execution approved"}'
  exit 0
fi

# All other requests: require human approval (default behavior)
exit 0
```

### Auto-Deny Dangerous Patterns

```bash
#!/bin/bash
INPUT=$(cat)
TOOL=$(echo "$INPUT" | jq -r '.tool_name')
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')

# Block destructive filesystem operations
if [ "$TOOL" = "Bash" ] && echo "$COMMAND" | grep -Eq 'rm\s+(-rf|-fr)\s+/'; then
  echo '{"decision": "deny", "reason": "Destructive root filesystem operation blocked"}'
  exit 0
fi

# Block force push to protected branches
if [ "$TOOL" = "Bash" ] && echo "$COMMAND" | grep -Eq 'git push.*--force.*main|git push.*--force.*master'; then
  echo '{"decision": "deny", "reason": "Force push to protected branch blocked"}'
  exit 0
fi

exit 0
```

---

## New Event Examples

Worked `WorktreeCreate`, `WorktreeRemove`, `TeammateIdle`, `TaskCompleted` and `ConfigChange` scripts live in [`docs/hooks-event-examples.md`](../../docs/hooks-event-examples.md); the input fields each reads are under Input Schemas above.

---

## HTTP Hooks (2.1.63+)

HTTP hooks send hook data to a URL endpoint instead of executing a shell command. Useful for centralized hook management and remote hook processing.

### Configuration

```json
{
  "type": "http",
  "url": "https://hooks.example.com/pre-tool-use",
  "headers": {
    "Authorization": "Bearer ${HOOKS_API_KEY}"
  },
  "timeout": 30
}
```

| Field | Required | Default | Description |
|-------|----------|---------|-------------|
| `type` | Yes | — | `"http"` |
| `url` | Yes | — | HTTPS endpoint to receive hook data |
| `headers` | No | `{}` | HTTP headers; values support `${ENV_VAR}` expansion |
| `timeout` | No | 30s | Seconds before request is canceled |

### Security

- Only HTTPS URLs are allowed
- Environment variable expansion in headers uses `${VAR}` syntax
- Use `allowedEnvVars` in the hook configuration to restrict which env vars can be referenced

### Response Format

The HTTP endpoint returns the same JSON schema as command hooks for the given event. Non-2xx responses are treated as hook failures.

---

## Async Hooks

Command hooks can run asynchronously with `async: true`. Async hooks fire-and-forget — they do not block the operation and their exit code is ignored.

```json
{
  "type": "command",
  "command": "bash .claude/hooks/log-audit.sh",
  "async": true,
  "timeout": 60
}
```

Use async hooks for non-blocking side effects like logging, metrics, and notifications where you do not need to gate the operation on the hook result.

> **Note (2.1.75)**: Async hook completion messages are suppressed by default. Use `--verbose` or transcript mode to see them.

---

## Hook Handler Fields

### `once` Field

Set `once: true` on a hook handler to run it only once per session. Subsequent triggers of the same hook are skipped.

```json
{
  "type": "command",
  "command": "bash .claude/hooks/one-time-setup.sh",
  "once": true,
  "timeout": 120
}
```

Useful for `SessionStart` setup scripts or one-time validation checks. Since 2.1.304 a skill's `once` hook no longer removes another skill's identical hook after it runs.

---

## Hooks in Skill/Agent Frontmatter

Skills and agents can define scoped hooks in their YAML frontmatter. These hooks are only active when the skill/agent is loaded. Skill hooks count toward the per-source cap of 1,024 hooks and 16,384 matcher characters (2.1.304; top of this file).

### Skill Frontmatter Hooks

```yaml
---
name: my-skill
hooks:
  PreToolUse:
    - matcher: "Bash"
      hooks:
        - type: command
          command: 'bash "${CLAUDE_PLUGIN_ROOT}/hooks/validate.sh"'
          timeout: 10
---
```

### Agent Frontmatter Hooks

> **Note (2.1.218)**: Agent frontmatter hooks only run when the agent file's own folder has accepted workspace trust. An agent shipped in an untrusted directory has its frontmatter hooks silently skipped.

Agent hooks defined with `Stop` are automatically converted to `SubagentStop` when the agent runs as a subagent, since agents execute in subagent context.

```yaml
---
name: my-agent
hooks:
  Stop:
    - matcher: ""
      hooks:
        - type: command
          command: 'bash "${CLAUDE_PLUGIN_ROOT}/hooks/verify-output.sh"'
          timeout: 30
---
```

---

## Environment Variables

### `CLAUDE_EFFORT` (2.1.133+)

Hooks receive the active effort level via the `effort.level` field in the Common Fields JSON input (see Input Schemas above) and via the `$CLAUDE_EFFORT` environment variable exported to hook processes. Bash tool commands can also read `$CLAUDE_EFFORT`. This is distinct from `${CLAUDE_EFFORT}` skill-content substitution — see `.claude/rules/skill-development.md`.

### `CLAUDE_ENV_FILE`

When set, `CLAUDE_ENV_FILE` points to a file path where `SessionStart` hooks can write environment variables that persist for the session. Write `KEY=VALUE` lines to this file.

```bash
#!/bin/bash
# SessionStart hook using CLAUDE_ENV_FILE
if [ -n "$CLAUDE_ENV_FILE" ]; then
  echo "NODE_ENV=development" >> "$CLAUDE_ENV_FILE"
  echo "PYTHONDONTWRITEBYTECODE=1" >> "$CLAUDE_ENV_FILE"
fi
exit 0
```

### `CLAUDE_CODE_SESSIONEND_HOOKS_TIMEOUT_MS` (2.1.74+)

Override the `SessionEnd` hook timeout in milliseconds, to allow longer cleanup hooks:

```bash
export CLAUDE_CODE_SESSIONEND_HOOKS_TIMEOUT_MS=30000  # 30 seconds
```

### `CLAUDE_CODE_REMOTE`

Set to `"true"` when Claude Code is running in a remote/web session (e.g., Claude Code on the web). Use this to conditionally run hooks only in remote environments:

```bash
#!/bin/bash
if [ "$CLAUDE_CODE_REMOTE" != "true" ]; then
  exit 0  # Skip in local sessions
fi
# Remote-only setup here
```

### `CLAUDE_CODE_STOP_HOOK_BLOCK_CAP` (2.1.143+)

A `Stop` hook that repeatedly returns `{"decision": "block"}` used to loop forever — Claude would address the feedback, hit the hook again, get blocked again, and never end the turn. As of 2.1.143, the turn ends with a warning after **8 consecutive blocks**. Override via:

```bash
export CLAUDE_CODE_STOP_HOOK_BLOCK_CAP=16   # raise the ceiling
export CLAUDE_CODE_STOP_HOOK_BLOCK_CAP=0    # disable the cap (not recommended)
```

The cap is a safety net, not a substitute for the `stop_hook_active` check documented in `.claude/rules/prompt-agent-hooks.md` — a well-written stop hook still short-circuits when `stop_hook_active` is true.

---

## Self-Hosted Runner Lifecycle (2.1.169+)

Self-hosted runners gained a `post-session` lifecycle hook that runs **after the session ends and before the workspace is deleted**. Use it to snapshot uncommitted work or export logs before the ephemeral workspace is torn down — the last chance to rescue anything not already committed/pushed.

This is a runner lifecycle hook (configured in the runner's lifecycle config), distinct from the in-session `SessionEnd` hook event above: `post-session` fires in the runner harness around the whole session, whereas `SessionEnd` fires inside the session.

> **Note (2.1.229)**: Self-hosted runner sessions can also receive **server-supplied hooks** — hooks injected by the runner infrastructure itself, matching how managed environments already deliver hooks.

> **Note (2.1.281)**: A runner `command` hook that appends a system prompt must use `--system-prompt-file` / `--append-system-prompt-file`, not the inline `--system-prompt` / `--append-system-prompt` forms.

---

## Matcher Patterns

A tool-event `matcher` is tested against the **tool name only** — never the
tool's input. Letters, digits, `_`, `-`, spaces, `,` and `|` make an exact name
or name list (`"Write|Edit|Bash"`); any other character makes it an unanchored
JavaScript regex. So permission-rule syntax in a matcher is a silent no-op:
`"Write(docs/adrs/**)"` is the regex `/Write(docs/adrs/**)/`, which does not
even compile, and `"Skill(prp-execute)"` compiles but can only match the text
`Skillprp-execute`. blueprint-plugin shipped 17 such matchers and none of
those hooks ever ran. Put an argument or path filter in the handler's `if` field
(one permission rule per handler), or filter inside the script.
`scripts/check-hook-matchers.sh` rejects the permission-rule form in CI.

Two limits on `if` (observed on 2.1.295): it does not match Skill calls by
skill name — neither `Skill(probe-skill)` nor `Skill(skill:probe-*)` fired for a
call whose `tool_input.skill` was `probe-skill` — so filter `tool_input.skill`
in the script; and a Write/Edit `if` never sees an edit made through Bash. For
"this file changed, whatever changed it", read the Bash payload's
`tool_response.bashEditDiff.changedFiles` (2.1.269+, best-effort; recorded by
default in auto and bypassPermissions modes, elsewhere only with the user- or
managed-scope `bashEditDiffEnabled`) — `blueprint-plugin/hooks/lib/doc-paths.sh`
reads both payload shapes.

Hooks that match `Bash` also run on shell commands the Monitor tool starts
(2.1.314). They can block or ask on those commands but cannot approve or rewrite
them, and an `if` condition such as `Monitor(tail *)` matches Monitor's
commands the way `Bash(tail *)` matches Bash's.

### MCP Tool Matching

MCP tools use the naming pattern `mcp__<server>__<tool>`. Match them with regex patterns:

```json
{
  "matcher": "mcp__.*",
  "hooks": [...]
}
```

| Pattern | Matches |
|---------|---------|
| `mcp__.*` | All MCP tools from any server |
| `mcp__github__.*` | All tools from the `github` MCP server |
| `mcp__github__create_pull_request` | Specific MCP tool |

> **Note (2.1.195)**: A matcher naming a hyphenated identifier (e.g. `code-reviewer`, `mcp__brave-search`) now **exact-matches** rather than substring-matches. `mcp__brave-search` no longer matches `mcp__brave-search__search`; use `mcp__brave-search__.*` to match all of a hyphenated MCP server's tools.

> **BREAKING (2.1.214)**: `if:` glob conditions now match depth-strictly — a single-segment `dir/**` matches only `<cwd>/dir`, not `dir` at any depth. Write `**/dir/**` for any-depth matching. This differs from `deny`/`ask` **permission** rules (`.claude/rules/agentic-permissions.md`), which keep their any-depth match — the two surfaces now diverge.

---

## Exit Codes

| Code | Meaning | Effect |
|------|---------|--------|
| `0` | Success | Operation allowed/continues |
| `2` | Blocking error | Operation blocked; stderr shown to Claude |
| Other | Non-blocking error | Logged in verbose mode, operation continues |

> **Note**: `WorktreeCreate` and `WorktreeRemove` treat any non-zero exit code as a failure (not just exit code 2).

Exit code 2 blocks even when the hook's stdout JSON fails schema validation (2.1.214), and PowerShell hooks block on exit code 2 as documented (2.1.309), including a command that begins with a type cast, `param`, `using` or an attribute (2.1.316).

---

## Configuration Example

```json
{
  "hooks": {
    "PermissionRequest": [
      {
        "matcher": "Bash",
        "hooks": [
          {
            "type": "command",
            "command": "bash .claude/hooks/permission-request.sh",
            "timeout": 10
          }
        ]
      }
    ],
    "WorktreeCreate": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "bash .claude/hooks/worktree-create.sh",
            "timeout": 300
          }
        ]
      }
    ],
    "WorktreeRemove": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "bash .claude/hooks/worktree-remove.sh",
            "timeout": 60
          }
        ]
      }
    ],
    "TeammateIdle": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "bash .claude/hooks/teammate-idle.sh",
            "timeout": 30
          }
        ]
      }
    ],
    "TaskCompleted": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "bash .claude/hooks/task-completed.sh",
            "timeout": 60
          }
        ]
      }
    ],
    "ConfigChange": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "bash .claude/hooks/config-change.sh",
            "timeout": 10
          }
        ]
      }
    ]
  }
}
```

---

## Quick Reference

### All Hook Events

| Event | Category | Since |
|-------|----------|-------|
| `SessionStart` | Session | |
| `SessionEnd` | Session | |
| `UserPromptSubmit` | Session | |
| `PreCompact` | Session | |
| `PostCompact` | Session | 2.1.76 |
| `PreSkillShellCommand` | Session | 2.1.332 |
| `PreToolUse` | Tool | |
| `PostToolUse` | Tool | |
| `PostToolUseFailure` | Tool | |
| `PermissionRequest` | Tool | 2.1.50 |
| `Stop` | Agent | |
| `StopFailure` | Agent | 2.1.78 |
| `SubagentStart` | Agent | |
| `SubagentStop` | Agent | |
| `WorktreeCreate` | Worktree | 2.1.50 |
| `WorktreeRemove` | Worktree | 2.1.50 |
| `TeammateIdle` | Teams | 2.1.50 |
| `TaskCreated` | Teams | 2.1.84 |
| `TaskCompleted` | Teams | 2.1.50 |
| `Elicitation` | MCP | 2.1.76 |
| `ElicitationResult` | MCP | 2.1.76 |
| `Notification` | Misc | |
| `ConfigChange` | Misc | 2.1.50 |
| `MessageDisplay` | Misc | 2.1.152 |
| `PreModelSwitch` | Misc | 2.1.251 |
| `PostModelSwitch` | Misc | 2.1.251 |
| `CwdChanged` | Misc | 2.1.83 |
| `FileChanged` | Misc | 2.1.83 |
| `DirectoryAdded` | Directory | 2.1.219 |

