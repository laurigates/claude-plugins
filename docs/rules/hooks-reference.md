# Hook output schemas by event

Companion of [`.claude/rules/hooks-reference.md`](../../.claude/rules/hooks-reference.md),
which keeps the `PreToolUse`, `PostToolUse` and `Stop` output schemas. The
sections below moved here verbatim on 2026-12-24 to keep that file under its
50,000-character ceiling; the `PreSkillShellCommand` section was new that day.

### Hook JSON Output — `terminalSequence` (2.1.141+)

Any hook can emit a `terminalSequence` field to send a terminal control sequence to the user's display — desktop notifications (OSC 9), window titles (OSC 0/2), or bells (`\a`) — without a controlling terminal:

```json
{
  "terminalSequence": "]9;Build finished"
}
```

Useful for `Stop`, `SubagentStop`, and `TaskCompleted` hooks that want to surface completion to the user even when Claude Code is running in a daemonised or backgrounded process.

### MessageDisplay — Transform or Hide a Message (2.1.152+)

`MessageDisplay` hooks fire for each batch of text about to be rendered (`delta`, with `index` and `final`), letting a hook replace the displayed batch via `hookSpecificOutput`:

```json
{
  "hookSpecificOutput": {
    "hookEventName": "MessageDisplay",
    "displayContent": "Redacted summary shown to the user"
  }
}
```

Return nothing (exit 0) to display the message unchanged. This affects only what the user sees — it does not alter the message in the transcript or what the model later replays.

### PermissionRequest -- Auto Approve/Deny (2.1.50+)

```json
{
  "hookSpecificOutput": {
    "hookEventName": "PermissionRequest",
    "decision": {"behavior": "allow"}
  }
}
```

```json
{
  "hookSpecificOutput": {
    "hookEventName": "PermissionRequest",
    "decision": {"behavior": "deny", "message": "Operation not permitted in this environment"}
  }
}
```

A top-level `{"decision": "approve"}` is ignored, and exit code 2 is not a decision on this event.

> **Note (2.1.299, 2.1.300; Cowork)**: Under Cowork auto mode a `PermissionRequest` hook can no longer approve shell commands or subagents (2.1.299), and a `setMode` update in a `PermissionRequest` allow is ignored (2.1.300).

### SubagentStart — Add Context

```json
{
  "hookSpecificOutput": {
    "hookEventName": "SubagentStart",
    "additionalContext": "Follow the security guidelines for this task"
  }
}
```

The text is added before the subagent's first prompt. A hook cannot block the subagent or rewrite its prompt here.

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

### PreSkillShellCommand: Refuse an Injected Command (2.1.332+)

Runs before each inline `!` command of a skill or command while it loads.
`PreToolUse` does not fire for these, so a guard that must cover both events is
registered on both. Source: code.claude.com/docs/en/hooks, read 2026-12-24.

Input, besides the common fields:

| Field | Value |
|-------|-------|
| `tool_name` | `Bash` or `PowerShell`; the matcher is tested against it |
| `tool_input.command` | The shell command as it would run |
| `tool_use_id` | ID of this command; it names no tool call in the transcript |
| `command_name` | The skill or command that is loading (`my-plugin:deploy` for a plugin's skill) |
| `command_source` | `userSettings`, `projectSettings`, `policySettings`, `plugin`, `builtin` |
| `invoked_by` | `user`, `claude` or `other` (such as a subagent that preloads the skill) |

| Hook outcome | Effect |
|--------------|--------|
| Exit 0 with no decision, or `permissionDecision: "allow"` | The command runs unless another hook blocks it |
| Exit 2, `permissionDecision: "deny"`, or top-level `decision: "block"` | The command does not run; the skill still loads and Claude reads `[not run: blocked by hook: <reason>]` in its place |
| `permissionDecision: "ask"` or `"defer"`, or any `updatedInput` | Blocked, same as `deny` |
| `continue: false` | Invoking the skill fails and none of its injected commands runs |
| The hook fails or times out | The command runs, unless the hook sets `onFailure: "block"` |

`hookEventName` may stay `PreToolUse`, so one script serves both events. Use a
`command`, `http` or `mcp_tool` hook that is not async. A `prompt` or `agent`
hook cannot run here, and each command it matches is blocked.
