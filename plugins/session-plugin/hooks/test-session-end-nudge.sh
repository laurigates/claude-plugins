#!/usr/bin/env bash
# Regression tests for session-end-nudge.sh
#
# Verifies the collapsed Stop-hook nudge (design D4) fires only when all
# gates pass, and specifically covers the two failure modes that motivated
# the collapse (observed 2026-06-10 in a live /session-wrap run):
#
#   1. The wind-down regex must NOT match skill markdown injected by a
#      slash-command expansion ("Wrap up a working session…"), and tool
#      results must NOT count toward the turn floor.
#   2. The nudge must stay silent when a session-wrap / session-end /
#      session-distill invocation already appears in the transcript — the
#      skill owns the flow; the hook must not race its confirmation gate.
#
# Semantic invariant (per .claude/rules/regression-testing.md): when the
# hook fires, the emitted JSON must mention session-plugin:session-end
# literally so prose edits cannot silently break the nudge contract.
#
# Run: bash plugins/session-plugin/hooks/test-session-end-nudge.sh
# Exit 0 = all tests pass, Exit 1 = failures
set -euo pipefail

# Neutralize any inherited git context before building sandbox repos (issues #1745, #3080).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY \
  GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

HOOK="$(dirname "$0")/session-end-nudge.sh"
PASS=0
FAIL=0

TEST_HOME=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
REPO_WITH_RULES=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
REPO_PLAIN=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
trap 'rm -rf "$TEST_HOME" "$REPO_WITH_RULES" "$REPO_PLAIN"' EXIT

git -C "$REPO_WITH_RULES" init -q
mkdir -p "$REPO_WITH_RULES/.claude/rules"
echo "# rule" > "$REPO_WITH_RULES/.claude/rules/example.md"

git -C "$REPO_PLAIN" init -q
echo "# readme" > "$REPO_PLAIN/README.md"

# Build a fake transcript: N genuine user messages, then an optional final
# user phrase. Callers append special-shape lines themselves.
make_transcript() {
    local turns="$1"
    local final_phrase="${2:-}"
    local path
    path=$(mktemp)
    local i=1
    while [ "$i" -lt "$turns" ]; do
        printf '{"role":"user","content":"step %d"}\n' "$i" >> "$path"
        i=$((i + 1))
    done
    if [ -n "$final_phrase" ]; then
        printf '{"role":"user","content":"%s"}\n' "$final_phrase" >> "$path"
    else
        printf '{"role":"user","content":"step %d"}\n' "$turns" >> "$path"
    fi
    echo "$path"
}

# Run the hook; echo its stdout. NO_TASK=1 simulates absent taskwarrior.
run_hook_output() {
    local session_id="$1" cwd="$2" transcript="$3" extra="${4:-}"
    local json
    if [ -n "$extra" ]; then
        json=$(jq -nc --arg sid "$session_id" --arg cwd "$cwd" --arg tp "$transcript" \
            "{session_id: \$sid, cwd: \$cwd, transcript_path: \$tp, $extra}")
    else
        json=$(jq -nc --arg sid "$session_id" --arg cwd "$cwd" --arg tp "$transcript" \
            '{session_id: $sid, cwd: $cwd, transcript_path: $tp}')
    fi
    printf '%s' "$json" \
        | HOME="$TEST_HOME" SESSION_NUDGE_TASK_BIN="${NO_TASK:+/nonexistent/task}" \
          bash "$HOOK" 2>/dev/null || true
}

assert_contains() {
    local desc="$1" pattern="$2" actual="$3"
    if grep -q "$pattern" <<<"$actual"; then
        printf "  PASS: %s\n" "$desc"; PASS=$((PASS + 1))
    else
        printf "  FAIL: %s (expected '%s' in: %s)\n" "$desc" "$pattern" "$actual"; FAIL=$((FAIL + 1))
    fi
}

assert_silent() {
    local desc="$1" actual="$2"
    if grep -q '"decision"' <<<"$actual"; then
        printf "  FAIL: %s (hook emitted: %s)\n" "$desc" "$actual"; FAIL=$((FAIL + 1))
    else
        printf "  PASS: %s\n" "$desc"; PASS=$((PASS + 1))
    fi
}

echo "=== session-end-nudge hook tests ==="

# ── stop_hook_active and hard guards ─────────────────────────────────────────
echo ""
echo "hard guards:"
TRANSCRIPT=$(make_transcript 10 "wrap up for the day")
output=$(run_hook_output "sess-loop" "$REPO_WITH_RULES" "$TRANSCRIPT" '"stop_hook_active":true')
assert_silent "stop_hook_active=true is silent" "$output"

output=$(printf '{"cwd":"%s","transcript_path":"%s"}' "$REPO_WITH_RULES" "$TRANSCRIPT" \
    | HOME="$TEST_HOME" bash "$HOOK" 2>/dev/null || true)
assert_silent "missing session_id is silent" "$output"
rm -f "$TRANSCRIPT"

# ── turn-count floor over GENUINE user turns ─────────────────────────────────
echo ""
echo "turn-count floor (>=6 genuine user turns):"
TRANSCRIPT=$(make_transcript 4 "wrap up for the day")
output=$(run_hook_output "sess-short" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_silent "4 genuine turns does NOT nudge" "$output"
rm -f "$TRANSCRIPT"

# Regression: tool_result lines carry role=user but must not count.
TRANSCRIPT=$(make_transcript 3 "wrap up for the day")
for i in 1 2 3 4 5 6 7 8; do
    printf '{"role":"user","content":[{"tool_use_id":"toolu_%d","type":"tool_result","content":"ok"}]}\n' "$i" >> "$TRANSCRIPT"
done
output=$(run_hook_output "sess-toolresults" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_silent "tool_result lines do NOT count toward the turn floor" "$output"
rm -f "$TRANSCRIPT"

# ── wind-down phrase gates on genuine user text only ─────────────────────────
echo ""
echo "wind-down phrase (genuine user text only):"
TRANSCRIPT=$(make_transcript 10 "what does this function do?")
output=$(run_hook_output "sess-no-winddown" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_silent "no wind-down phrase does NOT nudge" "$output"
rm -f "$TRANSCRIPT"

# Regression: a slash-command expansion containing skill markdown ("Wrap up a
# working session…") fired the old nudge mid-skill. Expansion lines must be
# excluded from the wind-down scan.
TRANSCRIPT=$(make_transcript 10 "show me the open PRs")
printf '{"role":"user","content":"<command-name>/some-other-skill</command-name> Wrap up a working session by capturing loose threads"}\n' >> "$TRANSCRIPT"
output=$(run_hook_output "sess-expansion" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_silent "skill markdown in a command expansion does NOT trigger the wind-down gate" "$output"
rm -f "$TRANSCRIPT"

# ── #3180 gate B: harness-injected user-role lines are not user text ─────────
# Real transcripts carry harness content on "role":"user" lines: task
# notifications, PR-activity wake events, scheduled check-in bodies, system
# reminders and isMeta records. On 2026-11-01 such lines fired the nudge twice
# after a status report while none of the user's typed messages wound down.
echo ""
echo "harness-injected user-role lines (#3180 gate B):"
TRANSCRIPT=$(make_transcript 10 "show me the open PRs")
cat >> "$TRANSCRIPT" <<'JSONL'
{"type":"user","message":{"role":"user","content":"<task-notification>\n<task-id>x</task-id>\n<summary>agent stopped; calling it done for now</summary>\n</task-notification>"},"origin":{"kind":"task-notification"}}
{"type":"user","message":{"role":"user","content":"<wake reason=\"external-event\"><event source=\"github\">PR merged, wrap up the follow-ups</event></wake>"}}
{"type":"user","message":{"role":"user","content":"Scheduled check-in: check-ins have stopped, calling it for this PR"},"origin":{"kind":"scheduled-task"}}
{"type":"user","message":{"role":"user","content":"<system-reminder>The user may be done for the day.</system-reminder>"}}
{"type":"user","isMeta":true,"message":{"role":"user","content":"Stop hook feedback: wrap up the session"}}
JSONL
output=$(run_hook_output "sess-harness-lines" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_silent "harness notifications carrying wind-down wording do NOT trigger the nudge" "$output"
rm -f "$TRANSCRIPT"

# Queued messages: Claude Code records them as "type":"queue-operation" lines
# with no "role":"user", so the role grep already drops them; a dequeued
# message lands as an ordinary user record and goes through the filters above.
TRANSCRIPT=$(make_transcript 10 "show me the open PRs")
printf '{"type":"queue-operation","operation":"enqueue","content":"ok calling it for today"}\n' >> "$TRANSCRIPT"
output=$(run_hook_output "sess-queue-op" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_silent "queue-operation record carrying wind-down wording does NOT trigger the nudge" "$output"
rm -f "$TRANSCRIPT"

# Positive control in the real transcript shape: a human-origin line still fires.
TRANSCRIPT=$(make_transcript 9 "step 9")
printf '{"type":"user","message":{"role":"user","content":"ok, wrap up for the day"},"origin":{"kind":"human"}}\n' >> "$TRANSCRIPT"
output=$(run_hook_output "sess-human-origin" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_contains "human-origin wind-down line (real transcript shape) still nudges" '"decision":"block"' "$output"
rm -f "$TRANSCRIPT"

# ── #3180 gate A: only the latest genuine user message is scanned ────────────
echo ""
echo "latest genuine user message only (#3180 gate A):"
TRANSCRIPT=$(make_transcript 9 "thats it for the tests, calling it there")
printf '{"role":"user","content":"now refactor the parser"}\n' >> "$TRANSCRIPT"
output=$(run_hook_output "sess-older-winddown" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_silent "wind-down phrase one message back does NOT nudge" "$output"
rm -f "$TRANSCRIPT"

# ── #3180 gate C: assistant just asked a question or proposed a next step ────
echo ""
echo "assistant question / next-step proposal (#3180 gate C):"
TRANSCRIPT=$(make_transcript 10 "wrap up for the day")
printf '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Committed. Is the PR title right before you go?"}]}}\n' >> "$TRANSCRIPT"
output=$(run_hook_output "sess-asst-question" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_silent "assistant ending with a question does NOT nudge" "$output"
rm -f "$TRANSCRIPT"

TRANSCRIPT=$(make_transcript 10 "wrap up for the day")
printf '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Status: 3 of 5 done.\\n\\nNext step: wire the parser into the CLI."}]}}\n' >> "$TRANSCRIPT"
output=$(run_hook_output "sess-asst-nextstep" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_silent "assistant proposing a next step does NOT nudge" "$output"
rm -f "$TRANSCRIPT"

# Positive control: a plain closing assistant message keeps the nudge.
TRANSCRIPT=$(make_transcript 10 "wrap up for the day")
printf '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"All changes are committed and pushed."}]}}\n' >> "$TRANSCRIPT"
output=$(run_hook_output "sess-asst-plain" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_contains "plain closing assistant message still nudges" '"decision":"block"' "$output"
rm -f "$TRANSCRIPT"

# ── in-progress guard: wrap/end/distill already invoked ──────────────────────
echo ""
echo "in-progress guard (skill owns the flow):"
TRANSCRIPT=$(make_transcript 10 "wrap up for the day")
printf '{"role":"user","content":"<command-name>/session-wrap</command-name> expanded skill body"}\n' >> "$TRANSCRIPT"
output=$(run_hook_output "sess-wrap-running" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_silent "slash-invoked session-wrap suppresses the nudge" "$output"
rm -f "$TRANSCRIPT"

TRANSCRIPT=$(make_transcript 10 "wrap up for the day")
printf '{"role":"assistant","content":[{"type":"tool_use","name":"Skill","input":{"skill":"session-plugin:session-distill"}}]}\n' >> "$TRANSCRIPT"
output=$(run_hook_output "sess-distill-running" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_silent "Skill-tool-invoked session-distill suppresses the nudge" "$output"
rm -f "$TRANSCRIPT"

TRANSCRIPT=$(make_transcript 10 "wrap up for the day")
printf '{"role":"assistant","content":[{"type":"tool_use","name":"Skill","input":{"skill":"session-plugin:session-workflow-capture"}}]}\n' >> "$TRANSCRIPT"
output=$(run_hook_output "sess-wfcap-running" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_silent "Skill-tool-invoked session-workflow-capture suppresses the nudge" "$output"
rm -f "$TRANSCRIPT"

TRANSCRIPT=$(make_transcript 10 "wrap up for the day")
printf '{"role":"user","content":"<command-name>/session-plugin:session-workflow-capture</command-name> expanded skill body"}\n' >> "$TRANSCRIPT"
output=$(run_hook_output "sess-wfcap-slash" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_silent "slash-invoked session-workflow-capture suppresses the nudge" "$output"
rm -f "$TRANSCRIPT"

# ── surface gate ─────────────────────────────────────────────────────────────
echo ""
echo "surface gate (no taskwarrior, no distillable surface):"
TRANSCRIPT=$(make_transcript 10 "wrap up for the day")
output=$(NO_TASK=1 run_hook_output "sess-plain" "$REPO_PLAIN" "$TRANSCRIPT")
assert_silent "plain repo without taskwarrior does NOT nudge" "$output"

output=$(NO_TASK=1 run_hook_output "sess-rules-notask" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_contains "distillable surface alone still nudges" '"decision":"block"' "$output"
rm -f "$TRANSCRIPT"

# ── happy path + semantic invariant ──────────────────────────────────────────
echo ""
echo "happy path (semantic invariant: session-plugin:session-end in reason):"
TRANSCRIPT=$(make_transcript 10 "im done for now")
output=$(run_hook_output "sess-happy" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_contains "all gates pass emits block" '"decision":"block"' "$output"
assert_contains "reason references session-plugin:session-end" 'session-plugin:session-end' "$output"
assert_contains "reason instructs offer-only" 'never run it without explicit user confirmation' "$output"

# ── once-per-session marker ──────────────────────────────────────────────────
echo ""
echo "once-per-session marker:"
output=$(run_hook_output "sess-happy" "$REPO_WITH_RULES" "$TRANSCRIPT")
assert_silent "second call in same session is silent" "$output"
rm -f "$TRANSCRIPT"

# ── no per-task cue (#2360 C8) ───────────────────────────────────────────────
#
# The nudge used to append "Also mention that a taskwarrior state-sync pass
# looks worth offering." when the collector saw open tasks. The offer already
# names "updates to tasks the session touched" as one of session-end's passes,
# so the cue advertised the per-task loop a second time (design doc
# docs/plans/session-end-proposal-records.md, C8). Taskwarrior on PATH still
# counts as something to capture into; the hook no longer queries the store.
echo ""
echo "no per-task cue (#2360 C8):"

# run_hook_output always injects SESSION_NUDGE_TASK_BIN from the NO_TASK seam;
# here we call the hook directly so we can point it at a logging stub.
run_hook_with_task_bin() {
    local task_bin="$1" session_id="$2" cwd="$3" transcript="$4"
    local json
    json=$(jq -nc --arg sid "$session_id" --arg cwd "$cwd" --arg tp "$transcript" \
        '{session_id: $sid, cwd: $cwd, transcript_path: $tp}')
    printf '%s' "$json" \
        | HOME="$TEST_HOME" SESSION_NUDGE_TASK_BIN="$task_bin" \
          bash "$HOOK" 2>/dev/null || true
}

# A store with an open task in the cwd's own project: the case that used to
# add the cue. The stub logs every invocation.
MOCK_TASK_DIR=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
trap 'rm -rf "$TEST_HOME" "$REPO_WITH_RULES" "$REPO_PLAIN" "$MOCK_TASK_DIR"' EXIT
MOCK_TASK_LOG="$MOCK_TASK_DIR/invocations.log"
: > "$MOCK_TASK_LOG"
REPO_WITH_RULES_BASENAME=$(basename "$REPO_WITH_RULES")
cat > "$MOCK_TASK_DIR/task" <<MOCK
#!/bin/sh
echo "\$*" >> "$MOCK_TASK_LOG"
case "\$*" in
  *export*) printf '[{"id":1,"description":"open task","status":"pending","uuid":"00000000-0000-0000-0000-000000000001","project":"$REPO_WITH_RULES_BASENAME"}]\n' ;;
  *) exit 0 ;;
esac
MOCK
chmod +x "$MOCK_TASK_DIR/task"

TRANSCRIPT=$(make_transcript 10 "im done for now")
output=$(run_hook_with_task_bin "$MOCK_TASK_DIR/task" "sess-tw-tasks" "$REPO_PLAIN" "$TRANSCRIPT")
# Positive control: taskwarrior on PATH alone still opens the surface gate
# (REPO_PLAIN has no rules and no justfile).
assert_contains "taskwarrior on PATH still fires the offer" '"decision":"block"' "$output"
assert_contains "offer still references session-plugin:session-end" 'session-plugin:session-end' "$output"
if grep -q 'state-sync' <<<"$output"; then
    printf "  FAIL: open tasks must not add the taskwarrior state-sync cue\n"; FAIL=$((FAIL + 1))
else
    printf "  PASS: open tasks do not add the taskwarrior state-sync cue\n"; PASS=$((PASS + 1))
fi
if grep -q 'export' "$MOCK_TASK_LOG"; then
    printf "  FAIL: the nudge must not query the task store\n"; FAIL=$((FAIL + 1))
else
    printf "  PASS: the nudge does not query the task store\n"; PASS=$((PASS + 1))
fi
rm -f "$TRANSCRIPT"

# ── Version marker (#3532) ──────────────────────────────────────────────────
# The block message ends with this plugin's version marker, so the weekly
# friction report can tell which build blocked (#3532). A copy of the hook
# without lib/ still blocks, with no marker.
echo ""
echo "version marker:"
MARKER="$(jq -r '"[\(.name)@\(.version)]"' "$(dirname "$HOOK")/../.claude-plugin/plugin.json")"
TRANSCRIPT=$(make_transcript 10 "wrap up for the day")
output=$(unset CLAUDE_PLUGIN_ROOT; run_hook_output "sess-marker" "$REPO_WITH_RULES" "$TRANSCRIPT")
if [ "$(jq -r .reason <<<"$output" | tail -n 1)" = "$MARKER" ]; then
    printf "  PASS: the reason ends with %s\n" "$MARKER"; PASS=$((PASS + 1))
else
    printf "  FAIL: the reason ends with %s (got: %s)\n" "$MARKER" "$output"; FAIL=$((FAIL + 1))
fi
rm -f "$TRANSCRIPT"

echo ""
echo "=== Results: ${PASS} passed, ${FAIL} failed ==="
[ "$FAIL" -gt 0 ] && exit 1
exit 0
