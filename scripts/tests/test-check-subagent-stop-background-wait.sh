#!/usr/bin/env bash
# shellcheck disable=SC2015  # file-level: the mktemp guard idiom
# Regression test for scripts/check-subagent-stop-background-wait.sh
#
# The defect this guards (W52 regression of #3194): the hooks-plugin
# SubagentStop prompt hook had no stop_hook_active early return, so it
# re-blocked subagents that were already acting on its earlier block — 158
# blocks across 9 sessions, one subagent blocked 44 times in 4 minutes.
#
# Guards (each against a temp copy; the real plugin.json is never written):
#   A. the real hooks-plugin plugin.json passes --strict
#   B. the pre-fix prompt (no stop_hook_active clause) fails --strict
#   C. the patched prompt passes --strict
#   D. a stop_hook_active mention with no ok:true verdict still fails
#   E. removing the background-wait clause still fails (existing rule kept)
#   F. an unknown argument exits 2
#   G. a wrong-polarity clause ("is false ... ok: true") fails
#   H. the clause placed after the numbered checks fails
#   I. {"ok":true} without a space still passes
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
checker="$repo_root/scripts/check-subagent-stop-background-wait.sh"
real_json="$repo_root/plugins/hooks-plugin/.claude-plugin/plugin.json"

pass_count=0
fail_count=0
assert() {
  if [ "$2" = "true" ]; then pass_count=$((pass_count + 1)); else echo "FAIL: $1" >&2; fail_count=$((fail_count + 1)); fi
}
contains() { grep -qF -- "$2" <<<"$1" && echo true || echo false; }
run() { OUT="$(bash "$checker" --strict --plugin-json "$1" 2>&1)"; RC=$?; }

tmp="$(mktemp -d)" || { echo "FAIL: mktemp" >&2; exit 1; }
[ -n "$tmp" ] && [ -d "$tmp" ] || { echo "FAIL: mktemp returned no dir" >&2; exit 1; }
trap 'rm -rf "$tmp"' EXIT

# with_prompt OUT_FILE JQ_EXPR — copy the real plugin.json with the
# SubagentStop prompt rewritten by a jq expression over the prompt string.
with_prompt() {
  jq ".hooks.SubagentStop[0].hooks[0].prompt |= ($2)" "$real_json" >"$1"
}

STOP_CLAUSE='First check: if stop_hook_active is true in the context, respond {"ok": true} immediately: the subagent is already acting on an earlier block from this hook, and blocking again cannot change its output.

'

echo "=== TEST A: real plugin.json passes ==="
run "$real_json"
assert "A: real file exits 0 (got $RC): $OUT" "$([ "$RC" -eq 0 ] && echo true || echo false)"
assert "A: real file STATUS=OK" "$(contains "$OUT" 'STATUS=OK')"

echo "=== TEST B: pre-fix prompt (no stop_hook_active) fails ==="
# Strip any stop_hook_active paragraph, reproducing the origin/main prompt
# before this fix.
with_prompt "$tmp/b.json" 'gsub("First check: if stop_hook_active[^\n]*\n\n"; "")'
assert "B: fixture lost the clause" "$(grep -q stop_hook_active "$tmp/b.json" && echo false || echo true)"
run "$tmp/b.json"
assert "B: pre-fix exits 1 (got $RC): $OUT" "$([ "$RC" -eq 1 ] && echo true || echo false)"
assert "B: names the stop_hook_active rule" "$(contains "$OUT" 'TYPE=stop_hook_active ')"

echo "=== TEST C: patched prompt passes ==="
# Re-insert the clause into the pre-fix fixture B, at the anchor the fix uses.
jq --arg c "$STOP_CLAUSE" '.hooks.SubagentStop[0].hooks[0].prompt |= sub("Check:\n1\\."; $c + "Check:\n1.")' "$tmp/b.json" >"$tmp/c.json"
assert "C: fixture carries the clause" "$(grep -q stop_hook_active "$tmp/c.json" && echo true || echo false)"
run "$tmp/c.json"
assert "C: patched exits 0 (got $RC): $OUT" "$([ "$RC" -eq 0 ] && echo true || echo false)"

echo "=== TEST D: stop_hook_active without an ok:true verdict fails ==="
with_prompt "$tmp/d.json" 'gsub("First check: if stop_hook_active[^\n]*\n\n"; "") | sub("Check:\n1\\."; "Note: stop_hook_active may be set.\n\nCheck:\n1.")'
assert "D: fixture lost the original clause" "$(grep -q 'First check: if stop_hook_active' "$tmp/d.json" && echo false || echo true)"
run "$tmp/d.json"
assert "D: exits 1 (got $RC): $OUT" "$([ "$RC" -eq 1 ] && echo true || echo false)"
assert "D: names the verdict rule" "$(contains "$OUT" 'TYPE=stop_hook_active_ok')"

echo "=== TEST E: dropping the background-wait clause still fails ==="
with_prompt "$tmp/e.json" 'gsub("6\\. If the output says the subagent is waiting[^\n]*\n"; "")'
assert "E: fixture lost the waiting clause" "$(grep -q 'subagent is waiting' "$tmp/e.json" && echo false || echo true)"
run "$tmp/e.json"
assert "E: exits 1 (got $RC): $OUT" "$([ "$RC" -eq 1 ] && echo true || echo false)"
assert "E: names the waiting rule" "$(contains "$OUT" 'TYPE=waiting_condition')"

echo "=== TEST F: unknown argument exits 2 ==="
bash "$checker" --bogus >/dev/null 2>&1
rc=$?
assert "F: exits 2 (got $rc)" "$([ "$rc" -eq 2 ] && echo true || echo false)"

echo "=== TEST G: wrong-polarity clause fails ==="
with_prompt "$tmp/g.json" 'sub("if stop_hook_active is true"; "if stop_hook_active is false")'
assert "G: fixture has the false clause" "$(grep -q 'stop_hook_active is false' "$tmp/g.json" && echo true || echo false)"
run "$tmp/g.json"
assert "G: exits 1 (got $RC): $OUT" "$([ "$RC" -eq 1 ] && echo true || echo false)"
assert "G: names the verdict rule" "$(contains "$OUT" 'TYPE=stop_hook_active_ok')"

echo "=== TEST H: clause after the numbered checks fails ==="
jq --arg c "$STOP_CLAUSE" '.hooks.SubagentStop[0].hooks[0].prompt |= sub("\nRespond with ONLY one"; "\n" + $c + "Respond with ONLY one")' "$tmp/b.json" >"$tmp/h.json"
assert "H: fixture carries the clause" "$(grep -q stop_hook_active "$tmp/h.json" && echo true || echo false)"
run "$tmp/h.json"
assert "H: exits 1 (got $RC): $OUT" "$([ "$RC" -eq 1 ] && echo true || echo false)"
assert "H: names the ordering rule" "$(contains "$OUT" 'TYPE=stop_hook_active_first')"

echo "=== TEST I: compact verdict spacing passes ==="
with_prompt "$tmp/i.json" 'sub("respond \\{\"ok\": true\\} immediately"; "respond {\"ok\":true} immediately")'
assert "I: fixture has the compact verdict" "$(grep -qF 'respond {\"ok\":true} immediately' "$tmp/i.json" && echo true || echo false)"
run "$tmp/i.json"
assert "I: exits 0 (got $RC): $OUT" "$([ "$RC" -eq 0 ] && echo true || echo false)"

echo "PASS=$pass_count FAIL=$fail_count"
[ "$fail_count" -eq 0 ]
