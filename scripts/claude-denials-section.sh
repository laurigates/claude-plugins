#!/usr/bin/env bash
# Append a redacted list of a Claude run's denied tool calls to a report body.
#
# Background (#3661, #2493). claude-code-action prints only
# `permission_denials_count` to the job log; the denied calls themselves are in
# its execution file ($RUNNER_TEMP/claude-execution-output.json, the step's
# `execution_file` output), which the monthly audits upload as an artifact. A
# follow-up that wanted to name the denied calls after the next monthly run
# found the artifact expired. This script writes them into the report the
# workflow files, so nothing depends on artifact retention.
#
# What goes into the body, under `### Denied tool calls`:
#   - one list line per denial, `- \`<tool>\`: \`<summary>\``, for the first
#     --max denials, then a line counting the rest;
#   - the summary is the input's `command`, else its `file_path`/`path`/
#     `pattern`/`url`/`notebook_path`, else the input's other fields as
#     `key=value`: content-bearing fields (body, content, prompt, text,
#     message, new_string, old_string, new_source, edits, todos) and nested
#     values are named under `omitted:` but not shown. It never carries file
#     contents or a full input: whitespace is collapsed, backticks become
#     quotes, secret-shaped strings are redacted, and the result is cut to
#     120 characters;
#   - redaction replaces the values of the --redact-env variables literally,
#     then the token shapes the transcript redaction step in the audit
#     workflows scrubs (GitHub, Anthropic, Slack, JWT, AWS key id), then any
#     run of 40+ token characters.
#
# Zero denials: the section is written with the single line "No tool calls
# were denied in this run.", so a reader can tell the check ran from "nothing
# was denied". A missing or unreadable execution file, or one with no result
# message, writes a line saying the list is unavailable (STATUS=WARN).
#
# The body is appended to only when it exists and has a non-whitespace
# character, the same test publish-agent-issue.sh uses for a missing body. A
# missing or blank body means the Claude step wrote no report; appending to it
# here would let a denials-only body pass as a filed report.
#
# Usage:
#   bash scripts/claude-denials-section.sh --execution-file PATH \
#     --append-to BODY [--max N] [--redact-env NAME]...
#
# Output follows .claude/rules/structured-script-output.md
# (=== CLAUDE DENIALS === / DENIAL_COUNT= / ACTION= / STATUS= / ISSUE_COUNT=).
#
# Exit codes:
#   0 - section appended, or skipped because the body is missing (OK or WARN)
#   2 - usage error

set -uo pipefail

usage() {
  echo "Usage: claude-denials-section.sh --execution-file PATH --append-to BODY [--max N] [--redact-env NAME]..." >&2
}

exec_file=""
body_file=""
max_items=20
redact_names=()

while [ $# -gt 0 ]; do
  case "$1" in
    --execution-file|--append-to|--max|--redact-env)
      if [ $# -lt 2 ]; then
        echo "claude-denials-section.sh: $1 requires a value" >&2
        usage
        exit 2
      fi
      case "$1" in
        --execution-file) exec_file="$2" ;;
        --append-to) body_file="$2" ;;
        --max) max_items="$2" ;;
        --redact-env) redact_names+=("$2") ;;
      esac
      shift 2
      ;;
    -h|--help) usage; exit 0 ;;
    *)
      echo "claude-denials-section.sh: unknown argument: $1" >&2
      usage
      exit 2
      ;;
  esac
done

if [ -z "$exec_file" ] || [ -z "$body_file" ]; then
  usage
  exit 2
fi
if ! [[ "$max_items" =~ ^[1-9][0-9]*$ ]]; then
  echo "claude-denials-section.sh: --max must be a positive integer" >&2
  exit 2
fi
if ! command -v jq >/dev/null 2>&1; then
  echo "claude-denials-section.sh: jq is required" >&2
  exit 2
fi

# The literal values to redact, as [{name, value}], read from the environment
# so they never appear on a command line.
literals='[]'
for redact_name in "${redact_names[@]}"; do
  if ! [[ "$redact_name" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]; then
    echo "claude-denials-section.sh: --redact-env takes a variable name" >&2
    exit 2
  fi
  literals="$(jq -c --arg n "$redact_name" --arg v "${!redact_name:-}" '. + [{name: $n, value: $v}]' <<<"$literals")"
done

emit() {
  # $1 denial count, $2 listed, $3 action, $4 status, $5 reason
  echo "=== CLAUDE DENIALS ==="
  echo "EXECUTION_FILE=$exec_file"
  echo "DENIAL_COUNT=$1"
  echo "LISTED=$2"
  echo "ACTION=$3"
  echo "STATUS=$4"
  if [ "$4" != "OK" ]; then
    echo "REASON=$5"
    echo "ISSUE_COUNT=1"
    echo "ISSUES:"
    echo "  - SEVERITY=$4 TYPE=${5%%:*} MSG=${5#*: }"
  else
    echo "ISSUE_COUNT=0"
  fi
  echo "=== END CLAUDE DENIALS ==="
}

# Read the denials. The action writes a JSON array of SDK messages; JSON lines
# are accepted too. The last `result` message carries `permission_denials`.
lines=""
denial_count="unknown"
item_status="OK"
reason=""
if [ ! -f "$exec_file" ]; then
  lines="Denied tool calls are unavailable: the execution file was not found."
  item_status="WARN"
  reason="execution_file_missing: $exec_file"
elif ! denials="$(jq -c 'if type == "array" then .[] else . end' "$exec_file" 2>/dev/null \
    | jq -sc '[.[] | select(type == "object" and .type == "result")] | last
              | if . == null then null else (.permission_denials // []) end' 2>/dev/null)"; then
  lines="Denied tool calls are unavailable: the execution file could not be read as JSON."
  item_status="WARN"
  reason="execution_file_unreadable: $exec_file"
elif [ "$denials" = "null" ]; then
  lines="Denied tool calls are unavailable: the execution file has no result message (the Claude step did not finish)."
  item_status="WARN"
  reason="no_result_message: $exec_file"
else
  denial_count="$(jq 'length' <<<"$denials")"
  if [ "$denial_count" -eq 0 ]; then
    lines="No tool calls were denied in this run."
  else
    lines="$(jq -r --argjson lits "$literals" --argjson max "$max_items" '
      def redact:
        reduce $lits[] as $l (.;
          if ($l.value | length) >= 8
          then split($l.value) | join("[REDACTED_" + $l.name + "]")
          else . end)
        | gsub("gh[pousr]_[A-Za-z0-9]{36,255}"; "[REDACTED_GITHUB_TOKEN]")
        | gsub("github_pat_[A-Za-z0-9_]{11,221}"; "[REDACTED_GITHUB_TOKEN]")
        | gsub("sk-ant-[A-Za-z0-9_-]{20,}"; "[REDACTED_ANTHROPIC_KEY]")
        | gsub("xox[abpsr]-[A-Za-z0-9-]{10,}"; "[REDACTED_SLACK_TOKEN]")
        | gsub("eyJ[A-Za-z0-9_-]{10,2000}\\.eyJ[A-Za-z0-9_-]{10,4000}\\.[A-Za-z0-9_-]{10,2000}"; "[REDACTED_JWT]")
        | gsub("(?<![A-Za-z0-9])(AKIA|ASIA)[A-Z0-9]{16}(?![A-Za-z0-9])"; "[REDACTED_AWS_KEY_ID]")
        | gsub("[A-Za-z0-9_+=-]{40,}"; "[REDACTED_LONG_STRING]");
      def oneline: gsub("\\s+"; " ") | gsub("`"; ([39] | implode)) | ltrimstr(" ") | rtrimstr(" ");
      def cut($n): if length > $n then .[0:$n] + "…" else . end;
      # The fallback for an input with no command or path: scalar fields as
      # key=value; content-bearing and nested fields by name only.
      def fields($in):
        ["body", "content", "prompt", "text", "message", "new_string",
         "old_string", "new_source", "edits", "todos"] as $content
        | ($in | to_entries) as $e
        | ([$e[] | select((.key | IN($content[]) | not)
                          and (.value | type | IN("string", "number", "boolean")))
            | "\(.key)=\(.value)"]) as $shown
        | ([$e[] | select((.key | IN($content[]))
                          or (.value | type | IN("string", "number", "boolean") | not))
            | .key]) as $omitted
        | ($shown + (if ($omitted | length) > 0
                     then ["omitted: " + ($omitted | join(","))] else [] end))
        | if length == 0 then "(no input)" else join(" ") end;
      def summary:
        (.tool_input // {}) as $in
        | if ($in | type) != "object" then ($in | tostring)
          elif ($in.command | type) == "string" then $in.command
          else ([$in.file_path, $in.path, $in.pattern, $in.url, $in.notebook_path]
                | map(select(type == "string")) | first) // fields($in)
          end;
      (.[0:$max][]
        | "- `" + ((.tool_name // "unknown") | tostring | oneline | cut(80)) + "`: `"
          + (summary | redact | oneline | cut(120)) + "`"),
      (if length > $max then "- …and \(length - $max) more (the uploaded transcript has the full list)" else empty end)
    ' <<<"$denials")"
  fi
fi

listed=0
if [ "$denial_count" != "unknown" ]; then
  listed=$(( denial_count < max_items ? denial_count : max_items ))
fi

if [ ! -f "$body_file" ] || ! grep -q '[^[:space:]]' "$body_file"; then
  emit "$denial_count" "$listed" "skipped" "$item_status" "$reason"
  exit 0
fi

{
  printf '\n### Denied tool calls\n\n'
  printf '%s\n' "$lines"
} >> "$body_file"

emit "$denial_count" "$listed" "appended" "$item_status" "$reason"
exit 0
