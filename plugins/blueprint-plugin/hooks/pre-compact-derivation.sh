#!/usr/bin/env bash
# PreCompact hook for blueprint-plugin
#
# When a document derivation (derive-plans, derive-rules, derive-tests) is under
# way, tell the compaction what to keep: which document is being derived from,
# which files are being written, and what remains.
#
# Claude Code takes the plain stdout of a PreCompact hook that exits 0 as
# instructions for the summary and discards a JSON `systemMessage`, so print
# text, not JSON.
#
# Prints nothing when no derivation is in progress.

set -euo pipefail

transcript_path=$(jq -r '.transcript_path // empty')
[ -n "$transcript_path" ] && [ -f "$transcript_path" ] || exit 0

# One line per tool call: name, then the skill or file path, then the arguments.
# Transcript entries nest tool calls in .message.content[]; `fromjson?` skips a
# half-written last line. Older transcripts call the skill tool SlashCommand.
tool_calls=$(jq -Rr '
  fromjson? | select(.type == "assistant") | .message.content
  | if type == "array" then .[] else empty end
  | select(.type == "tool_use")
  | [.name,
     ((.input.skill // .input.command // .input.file_path // "") | tostring | split("\n")[0]),
     ((.input.args // "") | tostring | split("\n")[0])]
  | @tsv
' "$transcript_path" 2>/dev/null || true)

derivation=$(awk -F'\t' '
  ($1 == "Skill" || $1 == "SlashCommand") && tolower($2) ~ /derive-/ { name = $2; args = $3 }
  END { if (name != "") print name (args != "" ? " (arguments: " args ")" : "") }
' <<<"$tool_calls")

# The last three derivation targets written, oldest first, each once.
outputs=$(awk -F'\t' '
  $1 ~ /^(Write|Edit)$/ && $2 ~ /docs\/(adrs|prds|prps|plans|tests)\/|\.claude\/rules\// { last[$2] = NR }
  END { for (f in last) print last[f] "\t" f }
' <<<"$tool_calls" | sort -n | tail -3 | cut -f2-)

# An edited ADR or rule alone is ordinary work, not a derivation.
[ -n "$derivation" ] || exit 0

echo "A blueprint derivation is in progress. When compacting, prioritize preserving:"
echo "- the active derivation: ${derivation}"
if [ -n "$outputs" ]; then
  echo "- output documents being written:"
  while IFS= read -r file; do echo "  - $file"; done <<<"$outputs"
fi
if grep -qE '^(TodoWrite|TaskCreate|TaskUpdate)'$'\t' <<<"$tool_calls"; then
  echo "- the current task list state"
fi
cat <<'EOF'
- the source PRP/ADR/PRD: its name, path and frontmatter fields
- which sections are written and which remain
- validation errors and quality checks already performed

Do not summarize away the derivation source, the target path or the list of remaining sections: the derivation must resume where it stopped.
EOF
