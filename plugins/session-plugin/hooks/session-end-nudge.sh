#!/usr/bin/env bash
# Stop hook — offers the session-plugin:session-end orchestrator when the user
# signals end-of-session. Collapses the former user-level session-wrap-nudge
# and project-plugin's project-distill-nudge into ONE nudge (decision D4 in
# docs/archive/session-plugin-workflow.md), so wind-down produces a single offer
# instead of competing hook injections.
#
# Fires at most once per session_id (state file). Conservative gates:
#   - >= 6 genuine user turns (tool results and slash-command expansions are
#     excluded from both the turn count and the wind-down scan)
#   - a wind-down phrase in the latest genuine user message (#3180)
#   - something to capture into: taskwarrior on PATH, or a distillable
#     surface (.claude/rules/ or a justfile) in the cwd's repo
#   - silent when a session-wrap / session-end / session-distill invocation
#     already appears in the transcript — the skill owns the flow from there
#   - silent when the assistant's last message ends with a question or
#     proposes a next step — the session is mid-flow, whatever matched (#3180)
#
# Regression context (see test-session-end-nudge.sh):
#   - The old project-distill-nudge matched its wind-down regex against the
#     /session-wrap skill's own injected markdown ("Wrap up a working
#     session…") and fired mid-skill, racing a pending y/n confirmation.
#     Genuine-user-line filtering + the in-progress guard prevent both.
set -euo pipefail

# Block messages end with this plugin's version marker (#3532). Without the
# library the fallback prints the message alone, and the hook still blocks.
_lib="$(dirname "${BASH_SOURCE[0]}")/lib"
# shellcheck source=lib/hook-block.sh
# shellcheck disable=SC1091  # path resolves at runtime, relative to this hook
if [ -r "$_lib/hook-block.sh" ]; then . "$_lib/hook-block.sh"; else hook_block_msg() { printf '%s\n' "$1"; }; fi

input=$(cat)

# Hard exits — never loop or run without the data we need
stop_active=$(jq -r '.stop_hook_active // false' <<<"$input" 2>/dev/null || echo "false")
[ "$stop_active" = "true" ] && exit 0

session_id=$(jq -r '.session_id // empty' <<<"$input" 2>/dev/null || echo "")
cwd=$(jq -r '.cwd // empty' <<<"$input" 2>/dev/null || echo "")
transcript=$(jq -r '.transcript_path // empty' <<<"$input" 2>/dev/null || echo "")

[ -z "$session_id" ] && exit 0
[ -z "$transcript" ] && exit 0
[ ! -f "$transcript" ] && exit 0

# At most one nudge per session
state_dir="${HOME}/.cache/claude-session-end-nudge"
mkdir -p "$state_dir"
state_file="$state_dir/$session_id"
[ -f "$state_file" ] && exit 0

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source-path=SCRIPTDIR source=lib/session-transcript.sh
. "$script_dir/lib/session-transcript.sh"

# Skip when an end-of-session skill is already driving the flow this session
# (slash command or Skill tool; see lib/session-transcript.sh).
session_end_skill_ran "$transcript" && exit 0

# Genuine user prompts only — tool results, command expansions and
# harness-injected user-role content are dropped (#3180; the filter and its
# rationale live in lib/session-transcript.sh, shared with session-ledger.sh).
user_lines=$(session_genuine_user_lines "$transcript")

user_turns=$(printf '%s\n' "$user_lines" | grep -c '"role":"user"' || true)
user_turns=${user_turns:-0}
[ "$user_turns" -lt 6 ] && exit 0

# Something to capture into: taskwarrior (wrap destination) or a distillable
# surface in the repo (distill target). SESSION_NUDGE_TASK_BIN is a test
# seam — point it at a nonexistent path to simulate "no taskwarrior".
#
# Taskwarrior counts by presence alone; the hook does not query the store.
# It used to run session-survey.sh --summary to add a taskwarrior state-sync
# cue when tasks were open, but the offer already names "updates to tasks the
# session touched", so the cue advertised that pass twice (#2360, C8 of
# docs/plans/session-end-proposal-records.md).
task_bin="${SESSION_NUDGE_TASK_BIN:-task}"
has_surface=0
if command -v "$task_bin" >/dev/null 2>&1; then
    has_surface=1
elif [ -n "$cwd" ] && [ -d "$cwd" ]; then
    repo_root=$(git -C "$cwd" rev-parse --show-toplevel 2>/dev/null || echo "$cwd")
    if [ -d "$repo_root/.claude/rules" ] \
        || [ -f "$repo_root/justfile" ] || [ -f "$repo_root/Justfile" ]; then
        has_surface=1
    fi
fi
[ "$has_surface" = 0 ] && exit 0

# Wind-down signal in the latest genuine user message (#3180: a 3-message
# window kept an earlier "calling it X" live for two more turns)
recent=$(printf '%s\n' "$user_lines" | tail -1)
if ! grep -Eiq '\b(wrap up|wrap this|wrap the session|done for (today|now|the day)|calling it|good night|signing off|end of day|gotta go|heading out|i.?m done|thats it for|that.?s it for)\b' <<<"$recent"; then
    exit 0
fi

# Mid-flow guard (#3180): stay silent when the assistant's last text ends
# with a question or proposes a next step. Reads the final text block of the
# last assistant line (Claude Code shape .message.content, or bare .content).
last_assistant=$(grep '"role":"assistant"' "$transcript" 2>/dev/null \
    | grep '"type":"text"' | tail -1 \
    | jq -r '(.message // .).content
             | if type == "string" then .
               else [.[]? | select(.type == "text") | .text] | last // "" end' \
        2>/dev/null || true)
if [ -n "$last_assistant" ]; then
    tail_text=$(printf '%s\n' "$last_assistant" | grep -v '^[[:space:]]*$' | tail -5 || true)
    last_line=$(printf '%s\n' "$tail_text" | tail -1 | sed 's/[[:space:]*_`)]*$//')
    case "$last_line" in
        *\?) exit 0 ;;
    esac
    if grep -Eiq '\b(next steps?|want me to|shall i|should i|would you like|which (option|one|way))\b' <<<"$tail_text"; then
        exit 0
    fi
fi

# Mark and emit. `decision: block` injects the reason as continued context so
# the agent produces one more response — an offer, never an execution.
touch "$state_file"

reason="The user is winding down the session. Briefly offer to run the session-plugin:session-end orchestrator — it surveys the session once, runs the reversible end-of-session passes (session-wrap loose-thread capture, session-distill durable learnings, updates to tasks the session touched, /feedback:session issues) and asks once at the end for outward-facing items such as journal entries or cross-repo PRs. Offer only — never run it without explicit user confirmation. If nothing follow-up-worthy surfaced this session, acknowledge the wind-down and end."

jq -nc --arg r "$(hook_block_msg "$reason")" '{decision: "block", reason: $r}'
