#!/usr/bin/env bash
# shellcheck disable=SC2016  # literal backticks and $f are the Markdown under test
# Regression test for scripts/claude-denials-section.sh (#3661).
#
# The three monthly Claude audits (scheduled-audits.yml agentic-audit,
# golden-set-evaluation.yml, workflow-model-audit.yml) used to leave their
# denied tool calls only in a transcript artifact that expired before a
# follow-up could read it. The helper appends a redacted, capped list of the
# run's `permission_denials` to the report body before it is published. This
# suite runs the helper against fixture execution files.
#
# Cases:
#   A. two denials → section lists each tool name and a summary of its input
#   B. secret-shaped values are redacted, by pattern and by literal value
#   C. zero denials → one line saying so
#   D. the list is capped at --max, with a count of the rest
#   E. a missing execution file → WARN, the section says the list is unavailable
#   F. a missing, empty or whitespace-only body file → nothing appended, no
#      file created
#   G. a JSON-lines execution file is read too
#   H. usage errors exit 2
#   I. a multi-line input with backticks stays on one list line
#   J. an unreadable execution file → WARN, the section says so
#   K. a long input is truncated
#   L. an input with no command or path shows its scalar fields and names,
#      without showing, its content-bearing fields
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
helper="$repo_root/scripts/claude-denials-section.sh"

pass_count=0
fail_count=0
assert() {
  if [ "$2" = "true" ]; then
    pass_count=$((pass_count + 1))
  else
    echo "FAIL: $1" >&2
    fail_count=$((fail_count + 1))
  fi
}
has() { grep -qF -- "$2" <<<"$1" && echo true || echo false; }
lacks() { grep -qF -- "$2" <<<"$1" && echo false || echo true; }
has_line() { grep -qxF -- "$2" <<<"$1" && echo true || echo false; }

work="$(mktemp -d)"
if [ -z "$work" ] || [ ! -d "$work" ]; then echo "mktemp -d failed" >&2; exit 1; fi
trap 'rm -rf "$work"' EXIT

if [ ! -f "$helper" ]; then
  echo "FAIL: $helper does not exist" >&2
  exit 1
fi

# An execution file in the shape claude-code-action writes: a JSON array of SDK
# messages ending in a `result` message that carries `permission_denials`.
# $1 = output path, $2 = JSON array of denial objects.
make_exec() {
  jq -n --argjson d "$2" '[
    {type: "system", subtype: "init"},
    {type: "assistant", message: {content: []}},
    {type: "result", subtype: "success", is_error: false, num_turns: 7,
     permission_denials: $d, permission_denials_count: ($d | length)}
  ]' > "$1"
}

new_body() { printf '## Report\n\nBody text.\n' > "$1"; }

run_helper() { bash "$helper" "$@" 2>&1; }

# --- A. two denials ----------------------------------------------------------
make_exec "$work/a.json" '[
  {"tool_name":"Bash","tool_use_id":"t1","tool_input":{"command":"gh issue create --title x"}},
  {"tool_name":"Write","tool_use_id":"t2","tool_input":{"file_path":"/tmp/notes.md","content":"hello"}}
]'
new_body "$work/a.md"
out="$(run_helper --execution-file "$work/a.json" --append-to "$work/a.md")"; rc=$?
body="$(cat "$work/a.md")"
assert "A exits 0" "$([ "$rc" -eq 0 ] && echo true || echo false)"
assert "A reports DENIAL_COUNT=2" "$(has_line "$out" 'DENIAL_COUNT=2')"
assert "A reports STATUS=OK" "$(has_line "$out" 'STATUS=OK')"
assert "A reports ACTION=appended" "$(has_line "$out" 'ACTION=appended')"
assert "A keeps the original body" "$(has "$body" 'Body text.')"
assert "A adds the section heading" "$(has_line "$body" '### Denied tool calls')"
assert "A names the Bash call with its command" "$(has "$body" '- `Bash`: `gh issue create --title x`')"
assert "A names the Write call" "$(has "$body" '- `Write`: ')"
assert "A summarises the Write input" "$(has "$body" '/tmp/notes.md')"

# --- B. redaction ------------------------------------------------------------
ghs="ghs_$(printf 'a%.0s' $(seq 1 36))"
ant="sk-ant-oat01-$(printf 'B%.0s' $(seq 1 30))"
# Secret-shaped fixtures are assembled at run time so gitleaks does not flag
# the test source.
jwt="$(printf '%s.%s.%s' 'eyJhbGciOiJIUzI1NiJ9' 'eyJzdWIiOiIxMjM0NTY3ODkwIn0' 'c2lnbmF0dXJlc2lnbmF0dXJl')"
aws="$(printf '%s%s' AKIA ABCDEFGHIJKLMNOP)"
literal="opaque-secret-value-9"
long="$(printf 'x%.0s' $(seq 1 48))"
make_exec "$work/b.json" "$(jq -n --arg g "$ghs" --arg a "$ant" --arg j "$jwt" --arg w "$aws" --arg l "$literal" --arg L "$long" '[
  {tool_name:"Bash", tool_use_id:"t1", tool_input:{command:("curl -H \"Authorization: token " + $g + "\"")}},
  {tool_name:"Bash", tool_use_id:"t2", tool_input:{command:("echo " + $a)}},
  {tool_name:"Bash", tool_use_id:"t3", tool_input:{command:("echo " + $j)}},
  {tool_name:"Bash", tool_use_id:"t4", tool_input:{command:("aws --key " + $w)}},
  {tool_name:"Bash", tool_use_id:"t5", tool_input:{command:("echo " + $l)}},
  {tool_name:"Bash", tool_use_id:"t6", tool_input:{command:("echo " + $L)}}
]')"
new_body "$work/b.md"
MY_SECRET="$literal" run_helper --execution-file "$work/b.json" --append-to "$work/b.md" --redact-env MY_SECRET >/dev/null
body="$(cat "$work/b.md")"
assert "B drops the GitHub token" "$(lacks "$body" "$ghs")"
assert "B drops the Anthropic key" "$(lacks "$body" "$ant")"
assert "B drops the JWT" "$(lacks "$body" "$jwt")"
assert "B drops the AWS key id" "$(lacks "$body" "$aws")"
assert "B drops the literal secret" "$(lacks "$body" "$literal")"
assert "B drops a long opaque string" "$(lacks "$body" "$long")"
assert "B marks the GitHub token" "$(has "$body" '[REDACTED_GITHUB_TOKEN]')"
assert "B marks the Anthropic key" "$(has "$body" '[REDACTED_ANTHROPIC_KEY]')"
assert "B marks the literal" "$(has "$body" '[REDACTED_MY_SECRET]')"
assert "B keeps the command prefix" "$(has "$body" 'curl -H')"

# --- C. zero denials ---------------------------------------------------------
make_exec "$work/c.json" '[]'
new_body "$work/c.md"
out="$(run_helper --execution-file "$work/c.json" --append-to "$work/c.md")"
body="$(cat "$work/c.md")"
assert "C reports DENIAL_COUNT=0" "$(has_line "$out" 'DENIAL_COUNT=0')"
assert "C says none were denied" "$(has_line "$body" 'No tool calls were denied in this run.')"
assert "C still adds the heading" "$(has_line "$body" '### Denied tool calls')"

# --- D. cap ------------------------------------------------------------------
make_exec "$work/d.json" "$(jq -n '[range(0;25) | {tool_name:"Bash", tool_use_id:("t\(.)"), tool_input:{command:("cmd-\(.)")}}]')"
new_body "$work/d.md"
out="$(run_helper --execution-file "$work/d.json" --append-to "$work/d.md" --max 20)"
body="$(cat "$work/d.md")"
items="$(grep -c '^- `Bash`' "$work/d.md")"
assert "D lists 20 items (got $items)" "$([ "$items" -eq 20 ] && echo true || echo false)"
assert "D reports DENIAL_COUNT=25" "$(has_line "$out" 'DENIAL_COUNT=25')"
assert "D counts the rest" "$(has "$body" '5 more')"
assert "D omits item 21" "$(lacks "$body" 'cmd-20`')"

# --- E. missing execution file ----------------------------------------------
new_body "$work/e.md"
out="$(run_helper --execution-file "$work/nope.json" --append-to "$work/e.md")"; rc=$?
body="$(cat "$work/e.md")"
assert "E exits 0" "$([ "$rc" -eq 0 ] && echo true || echo false)"
assert "E reports STATUS=WARN" "$(has_line "$out" 'STATUS=WARN')"
assert "E reports DENIAL_COUNT=unknown" "$(has_line "$out" 'DENIAL_COUNT=unknown')"
assert "E says the list is unavailable" "$(has "$body" 'execution file was not found')"

# --- F. missing or empty body ------------------------------------------------
out="$(run_helper --execution-file "$work/a.json" --append-to "$work/f.md")"; rc=$?
assert "F exits 0 on a missing body" "$([ "$rc" -eq 0 ] && echo true || echo false)"
assert "F creates no body file" "$([ ! -e "$work/f.md" ] && echo true || echo false)"
assert "F reports ACTION=skipped" "$(has_line "$out" 'ACTION=skipped')"
: > "$work/f2.md"
run_helper --execution-file "$work/a.json" --append-to "$work/f2.md" >/dev/null
assert "F leaves an empty body empty" "$([ ! -s "$work/f2.md" ] && echo true || echo false)"
printf '\n  \n' > "$work/f3.md"
out="$(run_helper --execution-file "$work/a.json" --append-to "$work/f3.md")"
assert "F3 reports ACTION=skipped on a whitespace-only body" "$(has_line "$out" 'ACTION=skipped')"
assert "F3 leaves a whitespace-only body blank" "$(grep -q '[^[:space:]]' "$work/f3.md" && echo false || echo true)"

# --- G. JSON lines -----------------------------------------------------------
jq -c '.[]' "$work/a.json" > "$work/g.jsonl"
new_body "$work/g.md"
out="$(run_helper --execution-file "$work/g.jsonl" --append-to "$work/g.md")"
assert "G reads JSON lines" "$(has_line "$out" 'DENIAL_COUNT=2')"

# --- H. usage ----------------------------------------------------------------
run_helper --append-to "$work/a.md" >/dev/null; rc=$?
assert "H missing --execution-file exits 2" "$([ "$rc" -eq 2 ] && echo true || echo false)"
run_helper --execution-file "$work/a.json" --append-to "$work/a.md" --max zero >/dev/null; rc=$?
assert "H non-numeric --max exits 2" "$([ "$rc" -eq 2 ] && echo true || echo false)"
run_helper --bogus >/dev/null; rc=$?
assert "H unknown flag exits 2" "$([ "$rc" -eq 2 ] && echo true || echo false)"

# --- I. multi-line input with backticks -------------------------------------
make_exec "$work/i.json" '[{"tool_name":"Bash","tool_use_id":"t1","tool_input":{"command":"for f in `ls`; do\n  echo $f\ndone"}}]'
new_body "$work/i.md"
run_helper --execution-file "$work/i.json" --append-to "$work/i.md" >/dev/null
line="$(grep '^- `Bash`' "$work/i.md")"
assert "I keeps the call on one line" "$(has "$line" 'echo $f done')"
assert "I strips backticks from the summary" "$(lacks "${line#- \`Bash\`: \`}" '`ls`')"
assert "I has no stray lines from the input" "$(grep -q '^  echo' "$work/i.md" && echo false || echo true)"

# --- J. unreadable execution file -------------------------------------------
printf 'not json{' > "$work/j.json"
new_body "$work/j.md"
out="$(run_helper --execution-file "$work/j.json" --append-to "$work/j.md")"; rc=$?
body="$(cat "$work/j.md")"
assert "J exits 0" "$([ "$rc" -eq 0 ] && echo true || echo false)"
assert "J reports STATUS=WARN" "$(has_line "$out" 'STATUS=WARN')"
assert "J says the file could not be read" "$(has "$body" 'could not be read')"

# --- K. truncation -----------------------------------------------------------
make_exec "$work/k.json" "$(jq -n '[{tool_name:"Bash", tool_use_id:"t1", tool_input:{command:("echo " + ([range(0;100) | "word"] | join(" ")))}}]')"
new_body "$work/k.md"
run_helper --execution-file "$work/k.json" --append-to "$work/k.md" >/dev/null
line="$(grep '^- `Bash`' "$work/k.md")"
assert "K truncates a long input (len ${#line})" "$([ "${#line}" -lt 200 ] && echo true || echo false)"
assert "K marks the truncation" "$(has "$line" '…')"

# --- L. input with no command or path ---------------------------------------
make_exec "$work/l.json" '[
  {"tool_name":"mcp__github__create_issue","tool_use_id":"t1","tool_input":{"owner":"o","repo":"r","title":"t","body":"secret body text","labels":["bug"]}},
  {"tool_name":"Task","tool_use_id":"t2","tool_input":{"description":"scan","prompt":"hidden prompt text","subagent_type":"general"}}
]'
new_body "$work/l.md"
run_helper --execution-file "$work/l.json" --append-to "$work/l.md" >/dev/null
body="$(cat "$work/l.md")"
assert "L shows the scalar fields" "$(has "$body" '- `mcp__github__create_issue`: `owner=o repo=r title=t omitted: body,labels`')"
assert "L drops the issue body text" "$(lacks "$body" 'secret body text')"
assert "L drops the Task prompt text" "$(lacks "$body" 'hidden prompt text')"
assert "L names the omitted Task prompt" "$(has "$body" '- `Task`: `description=scan subagent_type=general omitted: prompt`')"

echo "test-claude-denials-section: ${pass_count} passed, ${fail_count} failed"
[ "$fail_count" -eq 0 ]
