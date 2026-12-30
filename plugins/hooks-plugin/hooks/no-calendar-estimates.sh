#!/usr/bin/env bash
# Stop hook — soft suggestion that the agent restate work in tokens / effort
# tier rather than human calendar time. AI work doesn't map to hours, days,
# weeks, or months; quoting calendar estimates is consistently misleading.
#
# Shape: one nudge per response. Fires {"decision":"block","reason":"..."} on
# first detection; the agent revises; the stop_hook_active guard accepts the
# revised response silently. The reason text carries the positive guidance
# inline so it ships self-contained with the plugin — consumers don't need a
# separate .claude/rules/ file. That guidance has three branches: agent *effort*
# restates in tokens / effort tier / tool calls; external machine work the agent
# *measured* (a CI run, build, model download, render, long test suite) really
# is wall-clock and restates as rate x quantity with the measurement named
# (#2574); and a wait on external events with no measured rate (production
# traffic, scheduled jobs, human actions) restates as the number of events
# needed and what triggers them (#2901). The matcher stays deliberately broad
# *semantically* — it still fires
# on a measured rate, and the message tells the reader how to phrase it honestly
# rather than offering only units that cannot express it. #2654 narrowed it
# *syntactically* only: the number must sit next to a word-bounded time unit, so
# currency rates ("roughly €20 a year") and day counts whose unit is four words
# away ("take 16 weekdays off a year") stop matching. Which of the two messages is
# emitted is chosen per block (#2650): a measured rate in the matched text leads
# with rate x quantity; everything else gets the generic message, which carries
# all three branches. The external-event branch (#2901) is guidance only — no
# matcher change, and no detector of its own, since "waiting on events" has no
# reliable surface form; the measured-rate message points at it too.
#
# Match scope (#2650): only the text the *main* agent actually ended its turn
# with. Subagent/sidechain entries share the transcript file, and one assistant
# entry can hold several text blocks around tool calls — matching either of
# those made the hook block a visible message for words it never contained
# (the reported symptom: a block on the line "Seed hunt at 4 of 32."). The extractor
# therefore drops `isSidechain: true` entries and, within the chosen entry,
# keeps only the text blocks after the last tool_use. Both filters are written
# to fail *open* (absent field / no tool_use => today's behaviour), so a renamed
# transcript field degrades to "unchanged", never to "hook disabled".
#
# Opt-in: set CLAUDE_HOOKS_ENABLE_CALENDAR_ESTIMATES=1 to enable.
set -uo pipefail

# Block messages end with this plugin's version marker (#3532). Without the
# library the fallback prints the message alone, and the hook still blocks.
_lib="$(dirname "${BASH_SOURCE[0]}")/lib"
# shellcheck source=lib/hook-block.sh
# shellcheck disable=SC1091  # path resolves at runtime, relative to this hook
if [ -r "$_lib/hook-block.sh" ]; then . "$_lib/hook-block.sh"; else hook_block_msg() { printf '%s\n' "$1"; }; fi

# Opt-in guard — disabled by default
if [ "${CLAUDE_HOOKS_ENABLE_CALENDAR_ESTIMATES:-0}" != "1" ]; then
    exit 0
fi

INPUT=$(cat)
STOP_HOOK_ACTIVE=$(echo "$INPUT" | jq -r '.stop_hook_active // false')
TRANSCRIPT_PATH=$(echo "$INPUT" | jq -r '.transcript_path // empty')

# One nudge per response: after the agent revises, stop_hook_active=true and
# the second pass accepts silently. Prevents loops.
if [ "$STOP_HOOK_ACTIVE" = "true" ]; then
    exit 0
fi

if [ -z "$TRANSCRIPT_PATH" ] || [ ! -f "$TRANSCRIPT_PATH" ]; then
    exit 0
fi

if ! command -v jq >/dev/null 2>&1; then
    exit 0
fi

# Extract the main agent's own trailing text from the JSONL transcript (#2650).
#
#   select(.isSidechain != true)  — drop subagent turns, which are appended to
#       the same transcript file. `!= true` (not `== false`) so an entry with no
#       isSidechain field is kept: absent field => unchanged behaviour.
#   rindex(true) over tool_use    — within the chosen entry, keep only the text
#       blocks after the last tool call. A turn's pre-tool-call narration is not
#       the message the user is looking at when the Stop hook fires. No tool_use
#       in the content array => the whole array is used, i.e. unchanged.
LAST_RESPONSE=$(jq -Rs '
    split("\n")
    | map(select(length > 0))
    | map(try fromjson catch null)
    | map(select(. != null))
    | map(select(.message.role == "assistant"))
    | map(select(.isSidechain != true))
    | last
    | if . == null then "" else
        (.message.content
         | if type == "string" then .
           else
             (. as $blocks
              | ($blocks | map(.type == "tool_use") | rindex(true)) as $last_tool
              | if $last_tool == null then $blocks else $blocks[($last_tool + 1):] end)
             | map(select(.type == "text") | .text)
             | join("\n")
         end)
      end
' "$TRANSCRIPT_PATH" 2>/dev/null || echo "")

if [ -z "$LAST_RESPONSE" ]; then
    exit 0
fi

# Calendar-time estimation regexes. Two carefully-scoped patterns, both ending
# in the shared $QTY quantity fragment built just below:
#
#   PATTERN_FUTURE — future-tense modal + estimation verb + quantity.
#     Catches: "this'll take 3 hours", "would take roughly 5 minutes",
#              "should require 2 weeks", "will need about 30 minutes",
#              "will take 3 to 4 days".
#     Skips:   "took 2 minutes" (past tense), "every 3 hours" (frequency),
#              "modified 2 days ago" (observation), "30s timeout" (config),
#              "would take 16 weekdays off a year" (#2654 — a count of calendar
#              days whose number is nowhere near a time unit).
#
#   PATTERN_MARKER — explicit estimation marker + quantity.
#     Catches: "ETA: 30 minutes", "estimated 2 days", "approximately 5 hours",
#              "expect this in 2 weeks".
#     Skips:   "about 30 minutes ago" (we drop "about" — too ambiguous
#              past/future), "roughly €20 a year", "roughly €15–35 a year",
#              "roughly $50 per hour" (#2654 — currency rates, where the number
#              is money and the time unit is only the period it is quoted over).
#
# The quantity fragment carries two *syntactic* narrowings (#2654). Neither
# touches the *semantics* #2574 declined to exempt — a measured rate still
# blocks, and the message branch above is what adapts to it:
#
#   1. Word-bounded unit. The time-unit alternation ends in a right-hand
#      boundary, so "weekdays" no longer matches on the "week" / "day"
#      substrings it happens to contain. Written as ([^[:alnum:]]|$) rather
#      than GNU's \b so the pattern behaves the same under BSD grep. No
#      left-hand boundary is needed: the number-adjacency below supplies it.
#   2. Number adjacent to unit. The number and the unit may be separated only
#      by spaces or a hyphen. The previous unbounded [^.!?]* gap between them
#      paired "20" with "year" across "€20 a year", and "16" with "year" four
#      words later in "take 16 weekdays off a year".
#
# The trade is deliberately asymmetric: an estimate with an adjective wedged in
# ("2 full days") now slips through, which costs a reader nothing, while a
# currency figure no longer costs a turn spent explaining that no estimate was
# present. No filler word is allowed back in, because any filler wide enough to
# re-admit "2 full days" also re-admits "€20 a year" / "20 euros a year".
#
# Ranges need no branch of their own: "3 to 4 days", "30-45 minutes" and the
# #2574 control's "70–80 minutes" all put the unit after the range's *last*
# number, so plain adjacency already covers them. The assertions for those
# forms are in the test suite regardless — they pin the behaviour, so a later
# tightening that does break them goes red. The only quantifier that genuinely
# needs help is the idiomatic "a couple of days", whose "of" the adjacency rule
# would otherwise reject.
#
# Time-unit floor is "minute" — seconds are usually config (timeouts, sleeps,
# retries) rather than effort estimates.
#
# Regex uses [^.!?]* (unbounded, but sentence-terminator-anchored) rather than
# bounded {0,N} repetition. GNU grep's NFA implementation can hit catastrophic
# backtracking on long bounded patterns with multiple groups; the unbounded
# form stays linear and naturally stops at sentence boundaries.
TIME_UNIT='(minute|hour|day|week|month|year)s?([^[:alnum:]]|$)'
QTY="([0-9]+|(a few|several|many|couple)([[:space:]]+of)?)[[:space:]-]*${TIME_UNIT}"

PATTERN_FUTURE="(will|would|should|could|may|might|'ll|going to|gonna)[^.!?]*(take|takes|taking|require|requires|need|needs)[^.!?]*${QTY}"
PATTERN_MARKER="(ETA|estimate|estimated|estimating|expect|expects|expected|approximately|roughly|around)[^.!?]*${QTY}"

# Message-branch selection (#2650). These two patterns do NOT gate the block —
# the matcher above stays exactly as broad as it was (#2574 control). They only
# choose *which* remediation text ships, because "restate as tokens / effort
# tier" is unusable advice for a render queue.
#
# Both must match, in either order: a numeric rate expression (N unit per thing)
# AND a word claiming the figure was measured. Requiring both keeps this
# conservative, and its two failure directions are both mild — a rate phrased
# unusually falls back to the generic message (today's behaviour), and prose
# that merely says "measured" near a rate gets machine-work guidance (a
# less-apt nudge, never an extra block).
PATTERN_RATE_UNIT="[0-9]+(\.[0-9]+)?[[:space:]]*(s|ms|sec|secs|second|seconds|min|mins|minute|minutes|h|hr|hrs|hour|hours)[[:space:]]*(/|per[[:space:]])[[:space:]]*[a-z]"
PATTERN_MEASUREMENT="(measured|measurement|median|average|benchmarked|observed|sampled|throughput)"

if grep -qiE "$PATTERN_FUTURE|$PATTERN_MARKER" <<<"$LAST_RESPONSE"; then
    REASON="Avoid quoting AI work in calendar time (hours, days, weeks, months) — it does not map to agent effort and consistently misleads. Restate the estimate as tokens consumed, effort tier (low / medium / high / xhigh / max), tool-call count, or files / lines to touch. Exception: external machine work you measured rather than paced yourself (a CI run, a build, a model download, a render, a long test suite) genuinely is wall-clock — state it as rate × quantity with the measurement named, e.g. \"3870 frames at a measured 1.0 s/frame, so about 65 minutes\". Waiting on external events with no measured rate (production traffic, scheduled jobs, human actions): state how many events are needed and what triggers them (e.g. \"3–5 production runs; triggering them manually gets there sooner\"), not a calendar span."

    if grep -qiE "$PATTERN_RATE_UNIT" <<<"$LAST_RESPONSE" \
        && grep -qiE "$PATTERN_MEASUREMENT" <<<"$LAST_RESPONSE"; then
        REASON="That names a measured rate, so it reads as external machine work you measured rather than paced yourself (a CI run, a build, a model download, a render, a long test suite). Wall-clock is the honest unit for that — keep it, but state it as rate × quantity with the measurement named, e.g. \"3870 frames at a measured 1.0 s/frame, so about 65 minutes\". A bare total hides whether the time is the hardware's or yours. If part of the figure is your own work rather than the machine's, restate that part as tokens consumed, tool-call count, or files / lines to touch. If the wait is on external events rather than machine work you measured, state how many events are needed and what triggers them, not a calendar span."
    fi

    # shellcheck disable=SC2016  # jq expression, not shell expansion
    jq -n --arg reason "$(hook_block_msg "$REASON")" '{"decision": "block", "reason": $reason}'
    exit 0
fi

exit 0
