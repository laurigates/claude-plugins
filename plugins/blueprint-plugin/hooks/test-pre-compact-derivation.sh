#!/usr/bin/env bash
# shellcheck disable=SC2015   # `cond && ok … || notok …`: ok and notok both exit 0
# Regression tests for pre-compact-derivation.sh.
#
# Pins the contract:
#   - stdout is plain text: Claude Code uses it as compaction instructions and
#     discards a JSON systemMessage, which is what the hook used to print
#   - tool calls are read from .message.content[] (the real transcript shape), not
#     from top-level tool_use entries, so the hook used to find nothing at all
#   - no derivation, no transcript: no output, exit 0
set -u

HOOK="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/pre-compact-derivation.sh"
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
  echo '{"type":"user","message":{"role":"user","content":"derive the rules"}}'
  call Skill '{"skill":"blueprint-plugin:blueprint-derive-rules","args":"--since 2026-01-01"}'
  call Read '{"file_path":"/repo/docs/adrs/0009-read-only.md"}'
  call Write '{"file_path":"/repo/.claude/rules/api.md","content":"x"}'
  call Edit '{"file_path":"/repo/docs/adrs/0002-b.md","old_string":"a","new_string":"b"}'
  call Edit '{"file_path":"/repo/src/main.py","old_string":"a","new_string":"b"}'
  call TaskUpdate '{"taskId":"1","status":"completed"}'
  printf '{"type":"assistant","message":{"cont'
} > "$work/derive.jsonl"

run "$work/derive.jsonl"
[ "$rc" -eq 0 ] && ok "exits 0" || notok "exits 0 (got $rc)"
if jq -e . >/dev/null 2>&1 <<<"$out"; then notok "output is plain text, not JSON"; else ok "output is plain text, not JSON"; fi
lacks "no systemMessage" "systemMessage"
has "names the derivation and its arguments" "blueprint-plugin:blueprint-derive-rules (arguments: --since 2026-01-01)"
has "lists a written rule" "/repo/.claude/rules/api.md"
has "lists an edited ADR" "/repo/docs/adrs/0002-b.md"
lacks "omits a document that was only read" "0009-read-only"
lacks "omits an unrelated source file" "main.py"
has "task list seen" "task list state"

call SlashCommand '{"command":"/blueprint:derive-plans"}' > "$work/old.jsonl"
run "$work/old.jsonl"
has "an older SlashCommand transcript still counts" "/blueprint:derive-plans"
lacks "no task list, no task line" "task list state"

{
  call Edit '{"file_path":"/repo/docs/adrs/0002-b.md","old_string":"a","new_string":"b"}'
  call Bash '{"command":"echo derive-plans"}'
} > "$work/none.jsonl"
run "$work/none.jsonl"
[ "$rc" -eq 0 ] && [ -z "$out" ] && ok "no derivation: silent" || notok "no derivation: silent (rc=$rc, out=$out)"
run "$work/missing.jsonl"
[ "$rc" -eq 0 ] && [ -z "$out" ] && ok "missing transcript: silent" || notok "missing transcript: silent (rc=$rc)"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
