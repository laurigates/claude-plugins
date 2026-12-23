#!/usr/bin/env bash
# Pre-compact primer hook
# Prints instructions for the compaction summary, so it keeps the active work
# state. Claude Code takes the plain stdout of a PreCompact hook that exits 0 as
# those instructions and discards a JSON `systemMessage`, so print text, not JSON.

set -euo pipefail

transcript_path=$(jq -r '.transcript_path // empty')

# One line per tool call: name, then the file path, the Bash command or nothing.
# Transcript entries nest tool calls in .message.content[]; `fromjson?` skips a
# half-written last line.
tool_calls=""
if [ -n "$transcript_path" ] && [ -f "$transcript_path" ]; then
  tool_calls=$(jq -Rr '
    fromjson? | select(.type == "assistant") | .message.content
    | if type == "array" then .[] else empty end
    | select(.type == "tool_use")
    | [.name, ((.input.file_path // .input.command // "") | tostring | split("\n")[0])]
    | @tsv
  ' "$transcript_path" 2>/dev/null || true)
fi

echo "When compacting this conversation, prioritize preserving:"

if grep -qE '^(TodoWrite|TaskCreate|TaskUpdate)'$'\t' <<<"$tool_calls"; then
  echo "- the current todo/task list state and progress on each item"
fi

# The 20 most recently edited files, oldest first, each once.
modified_files=$(awk -F'\t' '
  $1 ~ /^(Write|Edit|NotebookEdit)$/ && $2 != "" { last[$2] = NR }
  END { for (f in last) print last[f] "\t" f }
' <<<"$tool_calls" | sort -n | tail -20 | cut -f2-)
if [ -n "$modified_files" ]; then
  echo "- files actively being modified:"
  while IFS= read -r file; do echo "  - $file"; done <<<"$modified_files"
fi

if grep -qE '^Bash'$'\t''git ' <<<"$tool_calls"; then
  echo "- git workflow state (branch, uncommitted changes, recent commits)"
fi

if grep -qE '^Bash'$'\t''(.*[ ;&|])?(pytest|(npm|bun|yarn|pnpm|cargo|go|just|make) (test|build|run|check))' <<<"$tool_calls"; then
  echo "- test/build results and any failures that need fixing"
fi

cat <<'EOF'
- the overall goal the user is working toward and the current task's progress
- any architectural decisions or constraints discovered
- error messages, blockers or issues that still need resolution
EOF
