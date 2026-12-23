#!/usr/bin/env bash
# Regression tests for session-end-issue-hook.sh
#
# The transcript entries below copy the shape Claude Code writes: tool calls are
# under .message.content, and a TaskCreate result carries .toolUseResult.task.
# The hook used to read .content, found nothing, and never fired.
#
# Run: bash plugins/hooks-plugin/hooks/test-session-end-issue-hook.sh
set -euo pipefail

HOOK="$(cd "$(dirname "$0")" && pwd)/session-end-issue-hook.sh"
command -v jq >/dev/null 2>&1 || { echo "SKIP: jq not installed"; exit 0; }
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
T="$WORK/t.jsonl"
PASS=0
FAIL=0

run() { # [stop_hook_active]
    jq -nc --arg t "$T" --argjson a "${1:-false}" \
        '{session_id: "s", transcript_path: $t, cwd: "/", hook_event_name: "Stop", stop_hook_active: $a}' | bash "$HOOK"
}
check() { # name expected actual
    if [ "$2" = "$3" ]; then PASS=$((PASS + 1)); else
        FAIL=$((FAIL + 1)); printf 'FAIL: %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"
    fi
}
call() { # tool input [isSidechain]
    jq -nc --arg n "$1" --argjson i "$2" --argjson s "${3:-false}" \
        '{type: "assistant", isSidechain: $s, message: {role: "assistant", content: [{type: "tool_use", id: "t", name: $n, input: $i}]}}' >>"$T"
}
created() { # id subject
    jq -nc --arg id "$1" --arg s "$2" \
        '{type: "user", isSidechain: false, message: {role: "user", content: [{type: "tool_result", tool_use_id: "t", content: "ok"}]}, toolUseResult: {task: {id: $id, subject: $s}}}' >>"$T"
}

: >"$T"
check "no todo calls: silent" "" "$(run)"

call TodoWrite '{"todos":[{"content":"old","status":"pending"}]}'
call TodoWrite '{"todos":[{"content":"Fix it'"'"'s \\n bug","status":"in_progress"},{"content":"done","status":"completed"}]}'
printf '{"type":"assis' >>"$T"
out=$(run)
check "TodoWrite: blocks" "block" "$(jq -r .decision <<<"$out")"
check "only the last list counts" "1" "$(jq -r .reason <<<"$out" | grep -c '•')"
cmd=$(jq -r .reason <<<"$out" | grep 'gh issue create')
check "title survives the shell unchanged" 'Fix it'"'"'s \n bug' \
    "$(eval "set -- ${cmd#*gh }"; printf '%s' "$4")"
check "stop_hook_active: silent" "" "$(run true)"

: >"$T"
call TodoWrite '{"todos":[{"content":"sub","status":"pending"}]}' true
check "subagent list ignored" "" "$(run)"

: >"$T"
call TaskCreate '{"subject":"A"}'; created 1 A
call TaskCreate '{"subject":"B"}'; created 2 B
call TaskCreate '{"subject":"C"}'; created 3 C
call TaskUpdate '{"taskId":"1","status":"completed"}'
call TaskUpdate '{"taskId":"3","status":"deleted"}'
check "TaskCreate: open tasks only" "  • B" "$(run | jq -r .reason | grep '•')"
call TaskUpdate '{"taskId":"2","status":"completed"}'
check "all tasks completed: silent" "" "$(run)"

echo "PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
