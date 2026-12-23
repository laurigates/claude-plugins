#!/usr/bin/env bash
# Stop hook - surfaces unfinished todos before Claude stops and suggests GitHub issues
# Fires when the main agent finishes a response; blocks once if unfinished todos
# exist, so Claude can offer to create GitHub issues before the user leaves.
#
# Not registered in plugin.json. /hooks:session-end-issue-hook copies this file
# into a project's .claude/hooks/ and registers it in .claude/settings.json.
#
# Reads both todo tool families from the transcript, whose entries carry the
# tool calls under .message.content:
#   TodoWrite                   the last call holds the whole list
#   TaskCreate / TaskUpdate     the list is replayed: the id of a new task is in
#                               the result entry's .toolUseResult.task.id
#
# PREREQUISITE: the todo tools are off by default on models newer than
# Opus 4.7 / Sonnet 4.6 / Haiku 4.5 unless CLAUDE_CODE_ENABLE_TODO_TOOLS=1 (Claude
# Code 2.1.233+). Without them this hook is silent on every response, which is
# NOT "all todos completed".
set -euo pipefail

command -v jq >/dev/null 2>&1 || exit 0

INPUT=$(cat)

# Claude is already acting on an earlier block: blocking again would loop until
# the harness's continuation cap.
[ "$(jq -r '.stop_hook_active // false' <<<"$INPUT")" = "true" ] && exit 0

TRANSCRIPT_PATH=$(jq -r '.transcript_path // empty' <<<"$INPUT")
[ -n "$TRANSCRIPT_PATH" ] && [ -f "$TRANSCRIPT_PATH" ] || exit 0

# JSONL: fromjson? skips a line that is still being written. Subagent entries
# (isSidechain) keep their own lists.
# shellcheck disable=SC2016  # jq program, not shell expansion
jq -nR '
    reduce (inputs | fromjson? | select(type == "object" and .isSidechain != true)) as $e
      ({todos: [], tasks: {}};
        if ($e.toolUseResult | type) == "object" and ($e.toolUseResult.task | type) == "object"
           and $e.toolUseResult.task.id != null
           and (.tasks[$e.toolUseResult.task.id | tostring] == null) then
          .tasks[$e.toolUseResult.task.id | tostring] =
            {content: ($e.toolUseResult.task.subject // "untitled task"), status: ($e.toolUseResult.task.status // "pending")}
        else . end
        | reduce (($e.message.content // empty) | arrays[] | objects | select(.type == "tool_use")) as $c (.;
            if $c.name == "TodoWrite" then .todos = ($c.input.todos // [])
            elif $c.name == "TaskUpdate" and .tasks[$c.input.taskId // "" | tostring] != null then
              ($c.input.taskId | tostring) as $id
              | if $c.input.status == "deleted" then del(.tasks[$id])
                else .tasks[$id].status = ($c.input.status // .tasks[$id].status)
                     | .tasks[$id].content = ($c.input.subject // .tasks[$id].content)
                end
            else . end))
    | [(.todos[], .tasks[]) | select(.status == "pending" or .status == "in_progress") | .content]
    | select(length > 0)
    | {decision: "block", reason: (
        ["Found \(length) unfinished todo(s). Before finishing, consider creating GitHub issues for deferred work.",
         "", "Pending todos:"]
        + map("  • " + .)
        + ["", "Suggested commands (run or offer to run):"]
        + map("  gh issue create --title \(@sh) --body \("Deferred from a Claude Code session." | @sh)")
        + ["", "Alternatively, complete or remove the todos that are no longer relevant."]
        | join("\n"))}
' "$TRANSCRIPT_PATH" 2>/dev/null || true
