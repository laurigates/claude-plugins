#!/usr/bin/env bash
# shellcheck disable=SC2015   # `cond && ok … || notok …`: ok and notok both exit 0
# Regression tests for pre-compact-primer.sh.
#
# Pins the contract:
#   - stdout is plain text: Claude Code uses it as the compaction instructions and
#     discards a JSON systemMessage, which is what the hook used to print
#   - tool calls are read from .message.content[] (the real transcript shape), not
#     from top-level tool_use entries, which do not exist
#   - a missing transcript or a half-written last line still gives instructions
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOK="${SCRIPT_DIR}/pre-compact-primer.sh"

pass=0
fail=0
ok() { pass=$((pass + 1)); printf 'ok   - %s\n' "$1"; }
notok() { fail=$((fail + 1)); printf 'FAIL - %s\n' "$1"; }
has() { if grep -qF -- "$2" <<<"$out"; then ok "$1"; else notok "$1"; fi; }
lacks() { if grep -qF -- "$2" <<<"$out"; then notok "$1"; else ok "$1"; fi; }

work=$(mktemp -d)
if [ -z "$work" ] || [ ! -d "$work" ]; then
  echo "FATAL: mktemp failed" >&2
  exit 1
fi
trap 'rm -rf "$work"' EXIT

run() {
  out=$(jq -n --arg t "$1" '{hook_event_name: "PreCompact", trigger: "auto", transcript_path: $t}' | bash "$HOOK")
  rc=$?
}
call() { jq -nc --arg n "$1" --argjson i "$2" '{type: "assistant", message: {role: "assistant", content: [{type: "text", text: "x"}, {type: "tool_use", id: "t", name: $n, input: $i}]}}'; }

{
  echo '{"type":"user","message":{"role":"user","content":"please edit /nope.txt"}}'
  call Edit '{"file_path":"/repo/z-first.py","old_string":"a","new_string":"b"}'
  call Write '{"file_path":"/repo/a-second.py","content":"x"}'
  call Read '{"file_path":"/repo/only-read.py"}'
  call TaskUpdate '{"taskId":"1","status":"completed"}'
  call Bash '{"command":"git status\nsecond line"}'
  call Bash '{"command":"cd /repo && uv run pytest -q"}'
  printf '{"type":"assistant","message":{"cont'
} > "$work/full.jsonl"

run "$work/full.jsonl"
[ "$rc" -eq 0 ] && ok "exits 0" || notok "exits 0 (got $rc)"
if jq -e . >/dev/null 2>&1 <<<"$out"; then notok "output is plain text, not JSON"; else ok "output is plain text, not JSON"; fi
lacks "no systemMessage" "systemMessage"
has "lists an edited file" "/repo/z-first.py"
has "lists a written file" "/repo/a-second.py"
lacks "omits a file that was only read" "/repo/only-read.py"
lacks "omits a path from user text" "/nope.txt"
[ "$(grep -n 'z-first' <<<"$out" | cut -d: -f1)" -lt "$(grep -n 'a-second' <<<"$out" | cut -d: -f1)" ] \
  && ok "files are in edit order" || notok "files are in edit order"
has "task list seen" "todo/task list"
has "git seen" "git workflow state"
has "tests seen" "test/build results"

call Read '{"file_path":"/repo/only-read.py"}' > "$work/quiet.jsonl"
run "$work/quiet.jsonl"
has "quiet transcript keeps the base instructions" "overall goal"
lacks "quiet transcript claims no files" "files actively"
lacks "quiet transcript claims no git" "git workflow"
lacks "quiet transcript claims no tests" "test/build"

# 25 edits: the 20 most recent survive.
for i in $(seq 10 34); do call Edit "{\"file_path\":\"/repo/f$i\"}"; done > "$work/many.jsonl"
run "$work/many.jsonl"
has "keeps the latest file" "/repo/f34"
lacks "drops the oldest file" "/repo/f14"

run "$work/missing.jsonl"
[ "$rc" -eq 0 ] && ok "missing transcript exits 0" || notok "missing transcript exits 0"
has "missing transcript keeps the base instructions" "overall goal"

printf '%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
