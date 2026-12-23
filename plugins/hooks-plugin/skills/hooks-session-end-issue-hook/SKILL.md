---
name: hooks-session-end-issue-hook
description: Configure a Stop hook that surfaces unfinished todos at session end. Use when you want deferred work automatically flagged for GitHub issue creation.
args: "[--no-verify]"
allowed-tools: Read, Write, Edit, Glob, Grep, Bash(find *), Bash(jq *), Bash(gh auth status *), Bash(mkdir -p .claude/hooks), Bash(cp ${CLAUDE_SKILL_DIR}/../../hooks/session-end-issue-hook.sh .claude/hooks/session-end-issue-hook.sh), Bash(bash .claude/hooks/session-end-issue-hook.sh *), TodoWrite
argument-hint: "--no-verify to skip gh auth verification"
disable-model-invocation: true
created: 2026-02-27
modified: 2026-12-23
compatibility: claude-code
reviewed: 2026-12-23
---

# /hooks:session-end-issue-hook

Configure a `Stop` hook that checks for unfinished todos (`TaskCreate`/`TaskUpdate` or `TodoWrite`) at the end of each Claude response. If any are pending or in progress, Claude is prompted once to create GitHub issues for them before it stops.

## When to Use This Skill

| Use this skill when... | Use `/hooks:hooks-configuration` instead when... |
|---|---|
| You want unfinished todos deferred to GitHub issues | Configuring other hook types (PreToolUse, SessionEnd, etc.) |
| Preventing tasks from being forgotten at session end | Need general hooks knowledge or debugging |
| Projects with active issue trackers on GitHub | Understanding hook lifecycle events |
| Teams that rely on GitHub issues for work tracking | Writing custom hook logic from scratch |

## Context

Detect current state:

- Settings file: !`find . -maxdepth 3 -path '*/.claude/settings.json'`
- Existing Stop hooks: !`find . -maxdepth 3 -path '*/.claude/settings.json' -exec jq -r '.hooks.Stop // empty' {} +`

## Parameters

| Flag | Default | Description |
|---|---|---|
| `--no-verify` | off | Skip checking `gh` authentication status |

## Execution

### Step 1: Check prerequisites

Verify that `jq` is installed (`jq --version`): the hook parses the session transcript with it and exits silently without it. Report if missing.

Unless `--no-verify` is passed: verify `gh` is installed and authenticated (`gh auth status`). Report the auth state so the user knows whether GitHub issue creation will work when the hook fires.

Check that the todo tools are enabled for the sessions this hook will run in: the hook reads `TaskCreate`/`TaskUpdate` and `TodoWrite` calls from the transcript, and those tools are off by default on models newer than Opus 4.7, Sonnet 4.6 and Haiku 4.5 (Claude Code 2.1.233+) unless `CLAUDE_CODE_ENABLE_TODO_TOOLS=1` is set in the session environment. Background and cloud sessions always have them. If it is not set, say so and offer to add it (for example under `env` in `.claude/settings.json`) — without it the hook never fires, and that silence is not "all todos completed".

### Step 2: Copy the hook script into the project

`${CLAUDE_PLUGIN_ROOT}` works only in a plugin's own hook configuration: a settings file that names it fails with a hook error. The project needs its own copy.

```bash
mkdir -p .claude/hooks
cp "${CLAUDE_SKILL_DIR}/../../hooks/session-end-issue-hook.sh" .claude/hooks/session-end-issue-hook.sh
```

If the source file is missing, ask the user for the path to the installed hooks-plugin. If the project already has a different `session-end-issue-hook.sh`, show the difference and ask before replacing it.

### Step 3: Configure `.claude/settings.json`

Read existing `.claude/settings.json` if it exists. **Merge** the Stop hook — preserve all existing configuration.

If a `Stop` hook pointing to `session-end-issue-hook.sh` already exists, report that the hook is already configured and skip to Step 4, unless its command names `${CLAUDE_PLUGIN_ROOT}`: replace that command, since it never runs from a settings file.

If other Stop hooks exist, add alongside them (both will run).

Configuration to merge under the `hooks` key:

```json
{
  "Stop": [
    {
      "hooks": [
        {
          "type": "command",
          "command": "bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/session-end-issue-hook.sh\"",
          "timeout": 15
        }
      ]
    }
  ]
}
```

Use `timeout: 15` (15 seconds) — transcript parsing is fast.

### Step 4: Finalize

Report a summary of what was configured, including:
- Path to the hook script
- Location of `.claude/settings.json`
- Whether `gh` auth is ready

## Post-Actions

After configuring the hook:

1. Suggest committing `.claude/settings.json` and `.claude/hooks/session-end-issue-hook.sh` to share the hook with the team
2. Remind the user that the hook fires at the end of **every** Claude response — it is silent when all todos are completed, and blocks at most once per response when pending todos exist
3. If `gh` is not authenticated, remind the user to run `gh auth login` so GitHub issue creation works when the hook fires

## How the Hook Works

When the hook fires at the end of a Claude response:

1. If `stop_hook_active` is true (Claude is still answering its last block), it exits
2. It reads the session transcript from `transcript_path`
3. It rebuilds the final todo list: the last `TodoWrite` call, plus every `TaskCreate` with its later `TaskUpdate` changes. Subagent lists are ignored
4. It extracts any todos with `status: "pending"` or `status: "in_progress"`
5. If none exist → silently exits (no interruption)
6. If any exist → outputs a block decision with the list of pending todos and suggested `gh issue create` commands

Claude then has the opportunity to create the issues or ask the user what to do with the deferred work.

## Agentic Optimizations

| Context | Approach |
|---|---|
| Quick setup, skip auth check | `/hooks:session-end-issue-hook --no-verify` |
| Full setup with auth verification | `/hooks:session-end-issue-hook` |
| Test the hook manually | `echo '{"transcript_path":"/path/to/transcript","cwd":"."}' \| bash .claude/hooks/session-end-issue-hook.sh` |

## Quick Reference

| Item | Value |
|---|---|
| Hook event | `Stop` (fires after each Claude response) |
| Settings location | `.claude/settings.json` |
| Timeout | 15 seconds |
| Trigger condition | Pending or in-progress todos in the final todo list |
| Silent when | All todos completed, no todo calls in the transcript, or the block was already given |
| Requires | `jq`; `CLAUDE_CODE_ENABLE_TODO_TOOLS=1` on models where the todo tools are off by default (Step 1) |
