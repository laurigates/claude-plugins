# Hooks Configuration Reference

Schemas, configuration examples, and advanced hook patterns for Claude Code hooks. The [official hooks reference](https://code.claude.com/docs/en/hooks.md) is the authority for each event's fields.

## Input Schema Details

Hooks receive JSON via stdin. These fields are common; `permission_mode` is absent on some events:

```json
{
  "session_id": "unique-session-id",
  "transcript_path": "/path/to/conversation.jsonl",
  "cwd": "/current/working/directory",
  "permission_mode": "default",
  "hook_event_name": "PreToolUse"
}
```

### PreToolUse Additional Fields

```json
{
  "tool_name": "Bash",
  "tool_input": {
    "command": "npm test"
  }
}
```

### PostToolUse Additional Fields

```json
{
  "tool_name": "Bash",
  "tool_input": { ... },
  "tool_response": { ... }
}
```

### SubagentStart Additional Fields

```json
{
  "agent_id": "agent-abc123",
  "agent_type": "Explore"
}
```

The subagent's prompt and model are not in the input.

### PermissionRequest Additional Fields

`tool_name` and `tool_input` as on PreToolUse, and an optional `permission_suggestions` array.

### TaskCreated / TaskCompleted Additional Fields

```json
{
  "task_id": "3",
  "task_subject": "Add retry to the client",
  "task_description": "..."
}
```

### WorktreeCreate / WorktreeRemove Additional Fields

`WorktreeCreate` gets `name`; `WorktreeRemove` gets `worktree_path`.

## Output Schema Details

### Exit Codes

- **0**: No objection; stdout is read as JSON output
- **2**: Blocking error on events that can block (stderr shown to Claude). Not a decision on `PermissionRequest`; on `PostToolUse` the tool has already run and Claude only sees the stderr
- **Other**: Non-blocking error, the action goes ahead, unless the handler sets `"onFailure": "block"` (Claude Code 2.1.295+). On `WorktreeCreate` any non-zero code fails the creation

### PreToolUse JSON Response

Wrapped in `hookSpecificOutput`:

```json
{
  "hookSpecificOutput": {
    "hookEventName": "PreToolUse",
    "permissionDecision": "allow|deny|ask|defer",
    "permissionDecisionReason": "explanation",
    "updatedInput": { "modified": "input" }
  }
}
```

### Stop/SubagentStop JSON Response

```json
{
  "decision": "block",
  "reason": "required explanation for continuing"
}
```

### SubagentStart JSON Response

Context can be added; the prompt cannot be changed and the subagent cannot be blocked:

```json
{
  "hookSpecificOutput": {
    "hookEventName": "SubagentStart",
    "additionalContext": "Information to add to the subagent's context"
  }
}
```

### SessionStart JSON Response

Wrapped in `hookSpecificOutput`:

```json
{
  "hookSpecificOutput": {
    "hookEventName": "SessionStart",
    "additionalContext": "Information to inject into session"
  }
}
```

### PermissionRequest JSON Response

```json
{
  "hookSpecificOutput": {
    "hookEventName": "PermissionRequest",
    "decision": { "behavior": "allow" }
  }
}
```

To deny: `"decision": { "behavior": "deny", "message": "why" }`. A top-level `{"decision": "approve"}` is ignored, and the user is still prompted. In auto mode Claude Code can ignore an `allow` and leave the call to its classifier.

## Advanced Hook Patterns

### Inject Context for Subagents (SubagentStart)

```bash
#!/bin/bash
INPUT=$(cat)

# Add project context to Explore agents ("matcher": "Explore" does the same)
if [ "$(jq -r '.agent_type // empty' <<<"$INPUT")" = "Explore" ]; then
  jq -n --arg ctx "Project uses TypeScript with Bun. Main source in src/." '{
    hookSpecificOutput: {hookEventName: "SubagentStart", additionalContext: $ctx}
  }'
fi

exit 0
```

### Desktop Notification on Stop (Stop)

```bash
#!/bin/bash
# Linux
notify-send "Claude Code" "Task completed" 2>/dev/null

# macOS
osascript -e 'display notification "Task completed" with title "Claude Code"' 2>/dev/null

exit 0
```

### Audit Logging (PostToolUse)

```bash
#!/bin/bash
INPUT=$(cat)
TOOL=$(echo "$INPUT" | jq -r '.tool_name')
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // "N/A"')

echo "$(date -Iseconds) | $TOOL | $COMMAND" >> ~/.claude/audit.log
exit 0
```

### Auto-Approve Safe Operations (PermissionRequest)

```bash
#!/bin/bash
INPUT=$(cat)
[ "$(jq -r '.tool_name' <<<"$INPUT")" = "Bash" ] || exit 0
COMMAND=$(jq -r '.tool_input.command // empty' <<<"$INPUT")

# Deny first: a recursive rm of the root directory
if grep -Eq 'rm\s+(-\S+\s+)+/(\*|\s|$)' <<<"$COMMAND"; then
  jq -nc '{hookSpecificOutput: {hookEventName: "PermissionRequest", decision: {behavior: "deny", message: "Destructive root operation blocked"}}}'
  exit 0
fi

# One plain command only: `git status && rm x` also starts with `git status`,
# and `git log --output=x` writes a file.
[[ $COMMAND =~ ^[A-Za-z0-9\ ./_:=,@+-]+$ && $COMMAND != *--output* && $COMMAND != *--ext-diff* && $COMMAND != *--textconv* ]] || exit 0
if grep -Eq '^git (status|log|diff|show)( |$)' <<<"$COMMAND"; then
  jq -nc '{hookSpecificOutput: {hookEventName: "PermissionRequest", decision: {behavior: "allow"}}}'
  exit 0
fi

exit 0
```

### Create Worktrees (WorktreeCreate)

This hook replaces git's own worktree creation, so it has to create the directory and print its path as the last line of stdout. Send everything else to stderr. To only install dependencies in a new worktree, use a `SessionStart` hook instead.

```bash
#!/bin/bash
set -euo pipefail
INPUT=$(cat)
NAME=$(jq -er '.name' <<<"$INPUT")
WORKTREE="$CLAUDE_PROJECT_DIR/.claude/worktrees/$NAME"

git -C "$CLAUDE_PROJECT_DIR" worktree add -b "worktree-$NAME" "$WORKTREE" >&2
if [ -f "$WORKTREE/package.json" ]; then
  (cd "$WORKTREE" && bun install --frozen-lockfile) >&2 || echo "bun install failed" >&2
fi

echo "$WORKTREE"
```

### Gate Task Completion (TaskCompleted)

```bash
#!/bin/bash
INPUT=$(cat)
SUBJECT=$(jq -r '.task_subject // empty' <<<"$INPUT")

if grep -Eqi 'implement|add|fix|refactor' <<<"$SUBJECT"; then
  if ! npm test >/dev/null 2>&1; then
    echo "Tests must pass before the task is accepted." >&2
    exit 2
  fi
fi

exit 0
```

## Configuration Examples

### Command Guard

```json
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          {
            "type": "command",
            "command": "bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/block-dangerous.sh\"",
            "timeout": 5
          }
        ]
      }
    ]
  }
}
```

### Auto-Format Python Files

```json
{
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "Edit|Write",
        "hooks": [
          {
            "type": "command",
            "command": "FILE=$(jq -r .tool_input.file_path); case \"$FILE\" in *.py) ruff format \"$FILE\" >&2 ;; esac"
          }
        ]
      }
    ]
  }
}
```

### Git Reminder on Stop

`Stop` takes no matcher. Plain stdout on exit 0 reaches nobody here; `systemMessage` is shown to the user.

```json
{
  "hooks": {
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "n=$(git status --porcelain | wc -l | tr -d ' '); if [ \"$n\" -gt 0 ]; then jq -nc --arg n \"$n\" '{systemMessage: (\"Reminder: \" + $n + \" uncommitted changes\")}'; fi"
          }
        ]
      }
    ]
  }
}
```

## Prompt Hook Configuration

```json
{
  "type": "prompt",
  "prompt": "Evaluate whether all tasks are complete. $ARGUMENTS",
  "model": "haiku",
  "timeout": 30,
  "statusMessage": "Checking completeness..."
}
```

## Agent Hook Configuration

```json
{
  "type": "agent",
  "prompt": "Check for TODO/FIXME comments and debugging artifacts in changed files. $ARGUMENTS",
  "model": "haiku",
  "timeout": 60,
  "statusMessage": "Checking implementation quality..."
}
```

## HTTP Hook Configuration

```json
{
  "type": "http",
  "url": "https://hooks.example.com/pre-tool-use",
  "headers": {
    "Authorization": "Bearer ${HOOKS_API_KEY}"
  },
  "allowedEnvVars": ["HOOKS_API_KEY"],
  "timeout": 30
}
```

Header values expand `$VAR` and `${VAR}` only for variables named in `allowedEnvVars`; others are left empty. A non-2xx answer or a failed connection is a non-blocking error unless `"onFailure": "block"` is set.

## Prompt/Agent Hook Response Schema

Both prompt and agent hooks return the same response format:

```json
{"ok": true}
{"ok": false, "reason": "Explanation of what's wrong"}
```

## Stop Hook Loop Prevention

Stop hooks fire every time Claude finishes responding, including after acting on stop hook feedback. Include this check in Stop hook prompts:

```
First: if stop_hook_active is true in the input, respond with {"ok": true} immediately.
```

## Hook Types

| Type | How It Works | Default Timeout | Use When |
|------|-------------|-----------------|----------|
| `command` | Runs a shell command, reads stdin, returns exit code or JSON | 600s | Deterministic rules (regex, field checks) |
| `http` | POSTs the input to a URL, reads a JSON response | 600s | Remote/centralized policy enforcement |
| `mcp_tool` | Calls a tool on a connected MCP server | 600s | The check already exists as an MCP tool |
| `prompt` | Single-turn LLM call, returns `{ok: true/false}` | 30s | Judgment on hook input data alone |
| `agent` | Multi-turn subagent with tool access (experimental), returns `{ok: true/false}` | 60s | Verification needing file/tool access |

**Additional handler fields:**
- **`async: true`** (`command` only): runs in the background; its result cannot block
- **`once: true`**: removed after the first successful run; honored only in skill frontmatter
- **`if: "Bash(git *)"`**: a permission rule that narrows a tool event by arguments
- **`onFailure: "block"`**: a crash or timeout blocks the action instead of letting it through

**Events that accept `prompt` and `agent` hooks:** `PreToolUse`, `PostToolUse`, `PostToolUseFailure`, `PostToolBatch`, `PermissionDenied`, `Stop`, `SubagentStop`, `TaskCreated`, `TaskCompleted`, `TeammateIdle`, `UserPromptSubmit`, `UserPromptExpansion`. `PermissionRequest` accepts `prompt` but not `agent`, and `ok: false` does not deny there. `Setup` accepts `command` only, `SessionStart` accepts `command` and `mcp_tool`, and the remaining events accept `command`, `http` and `mcp_tool`.

### CLAUDE_ENV_FILE (SessionStart)

SessionStart hooks can write `export` lines that apply to every later Bash command of the session:

```bash
if [ -n "$CLAUDE_ENV_FILE" ]; then
  echo 'export NODE_ENV=development' >>"$CLAUDE_ENV_FILE"
fi
```

> Prefer `command` hooks over `agent` hooks when logic is deterministic — eliminates LLM latency on every invocation.

## Debugging

`/hooks` inside a session lists the registered hooks (read-only).

```bash
# Log hook runs to ~/.claude/debug/<session-id>.txt
claude --debug

# Test a hook manually
echo '{"tool_input": {"command": "cat file.txt"}}' | bash your-hook.sh
echo $?  # Check exit code
```
