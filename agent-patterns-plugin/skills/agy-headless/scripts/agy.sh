#!/usr/bin/env bash
# Deterministic wrapper around the Antigravity CLI (`agy`) for Claude Code.
#
#   agy.sh status                      CLI version, live conversations, daemon state
#   agy.sh run [opts] -- <prompt>      one headless turn, KEY=VALUE summary + response
#   agy.sh peek <conversation-id> [N]  read-only: last N tool calls of a conversation
#
# run options:
#   --resume <id>     continue that conversation (refused while it is live)
#   --allow-live      resume even a live conversation (writes into an open session)
#   --model <id>      model id from `agy models` (default: agy's settings.json)
#   --timeout <dur>   --print-timeout value, e.g. 300s (default 600s)
#   --dir <path>      working directory for the run (default: current)
#   --schema <json>   --json-schema value (inline JSON or a file path)
#   --out <file>      keep the raw JSON result here (default: a mktemp file)
#   --yolo            pass --dangerously-skip-permissions
#
# Exit codes: 0 success, 1 agy reported an error, 2 refused/usage, 3 tool missing.
# Output contract (stdout): KEY=VALUE lines, then a line `---`, then the response.
set -uo pipefail

AGY_DATA_DIR="${AGY_DATA_DIR:-$HOME/.gemini/antigravity-cli}"

die() { printf 'STATUS=REFUSED\nREASON=%s\n' "$1"; exit 2; }

need_agy() {
  command -v agy >/dev/null 2>&1 || { printf 'STATUS=ERROR\nREASON=agy not on PATH\n'; exit 3; }
  command -v jq >/dev/null 2>&1 || { printf 'STATUS=ERROR\nREASON=jq not on PATH\n'; exit 3; }
}

# Conversation ids whose `agy conversations list` status is `active`.
live_ids() {
  local listing
  listing="$(agy conversations list --limit 0 2>/dev/null)" || return 0
  # Columns: ID SIZE(2 words) MODIFIED(2 words) STATUS TITLE; take the first
  # status word so a title containing "active" cannot match.
  awk '$1 ~ /^[0-9a-f-]{36}$/ {
    for (i = 2; i <= 7; i++) if ($i == "active" || $i == "idle") { if ($i == "active") print $1; break }
  }' <<<"$listing"
}

# PID of the process holding a conversation's presence lock, empty if none.
lock_holder() {
  local lock="$AGY_DATA_DIR/presence/$1.lock" pids
  [ -e "$lock" ] || return 0
  pids="$(lsof -t "$lock" 2>/dev/null)"
  sed -n 1p <<<"$pids"
}

cmd_status() {
  need_agy
  printf 'AGY_VERSION=%s\n' "$(agy --version 2>/dev/null | sed -n 1p)"
  local ids id pid cmd n=0
  ids="$(live_ids)"
  while IFS= read -r id; do
    [ -n "$id" ] || continue
    n=$((n + 1))
    pid="$(lock_holder "$id")"
    cmd=""
    [ -n "$pid" ] && cmd="$(ps -o command= -p "$pid" 2>/dev/null | cut -c1-80)"
    printf 'LIVE=%s pid=%s cmd=%s\n' "$id" "${pid:-?}" "$cmd"
  done <<<"$ids"
  printf 'LIVE_COUNT=%s\n' "$n"
  printf 'REMOTE_CONTROL=%s\n' "$(agy remote-control status 2>/dev/null | sed -n 's/^Daemon status: //p')"
}

cmd_run() {
  need_agy
  local resume="" allow_live=0 model="" timeout="600s" dir="" schema="" out="" yolo=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --resume) resume="${2:-}"; shift 2 ;;
      --allow-live) allow_live=1; shift ;;
      --model) model="${2:-}"; shift 2 ;;
      --timeout) timeout="${2:-}"; shift 2 ;;
      --dir) dir="${2:-}"; shift 2 ;;
      --schema) schema="${2:-}"; shift 2 ;;
      --out) out="${2:-}"; shift 2 ;;
      --yolo) yolo=1; shift ;;
      --) shift; break ;;
      *) die "unknown option: $1" ;;
    esac
  done
  local prompt="$*"
  [ -n "$prompt" ] || die "empty prompt (pass it after --)"

  # agy does not refuse a headless turn on a conversation another process has
  # open (its presence lock is advisory), so the guard lives here.
  if [ -n "$resume" ] && [ "$allow_live" -eq 0 ]; then
    if grep -qx -- "$resume" <<<"$(live_ids)" || [ -n "$(lock_holder "$resume")" ]; then
      die "conversation $resume is live in another agy process; a headless turn would write into it (pass --allow-live to do so anyway)"
    fi
  fi

  local -a args=(-p "$prompt" --output-format json --print-timeout "$timeout")
  [ -n "$resume" ] && args+=(--conversation "$resume")
  [ -n "$model" ] && args+=(--model "$model")
  [ -n "$schema" ] && args+=(--json-schema "$schema")
  [ "$yolo" -eq 1 ] && args+=(--dangerously-skip-permissions)

  [ -n "$out" ] || out="$(mktemp "${TMPDIR:-/tmp}/agy-run.XXXXXX")"
  local errf="$out.stderr" rc
  if [ -n "$dir" ]; then
    (cd "$dir" && agy "${args[@]}") >"$out" 2>"$errf"; rc=$?
  else
    agy "${args[@]}" >"$out" 2>"$errf"; rc=$?
  fi

  if ! jq -e . "$out" >/dev/null 2>&1; then
    printf 'STATUS=ERROR\nAGY_EXIT=%s\nREASON=non-JSON output\nRAW=%s\nSTDERR=%s\n---\n' "$rc" "$out" "$errf"
    head -c 2000 "$errf"
    exit 1
  fi

  local status
  status="$(jq -r '.status // "UNKNOWN"' "$out")"
  jq -r --arg rc "$rc" --arg raw "$out" '
    "STATUS=\(.status // "UNKNOWN")",
    "AGY_EXIT=\($rc)",
    "CONVERSATION_ID=\(.conversation_id // "")",
    "DURATION_S=\(.duration_seconds // "")",
    "TOTAL_TOKENS=\(.usage.total_tokens // "")",
    "RAW=\($raw)",
    (if .error then "REASON=\(.error | split("\n")[0])" else empty end),
    "---",
    (.structured_output // .response // "" | if type == "string" then . else tojson end)
  ' "$out"
  [ "$status" = "SUCCESS" ] && [ "$rc" -eq 0 ] && exit 0
  exit 1
}

# Best-effort, read-only: tool-call arguments embedded in the conversation's
# step payloads (protobuf blobs; layout observed in agy 1.5.x, not a stable API).
cmd_peek() {
  local id="${1:-}" n="${2:-10}"
  [[ "$id" =~ ^[0-9a-f-]{36}$ ]] || die "peek needs a conversation id"
  [[ "$n" =~ ^[0-9]+$ ]] || die "N must be a number"
  local db="$AGY_DATA_DIR/conversations/$id.db"
  [ -f "$db" ] || die "no conversation database at $db"
  command -v sqlite3 >/dev/null 2>&1 || die "sqlite3 not on PATH"
  printf 'CONVERSATION_ID=%s\nSTEPS=%s\nHOLDER_PID=%s\n---\n' "$id" \
    "$(sqlite3 -readonly "$db" 'select count(*) from steps')" "$(lock_holder "$id")"
  local rows idx hex call shown=0
  rows="$(sqlite3 -readonly "$db" \
    "select idx, hex(step_payload) from steps where step_payload is not null order by idx desc limit 400")"
  while IFS='|' read -r idx hex; do
    [ "$shown" -lt "$n" ] || break
    call="$(xxd -r -p <<<"$hex" | strings -n 12 | grep -oE '\{"[A-Za-z]+":.*"toolSummary":"[^"]*"\}')"
    [ -n "$call" ] || continue
    printf '%s %s\n' "$idx" "$(sed -n 1p <<<"$call")"
    shown=$((shown + 1))
  done <<<"$rows"
}

case "${1:-}" in
  status) shift; cmd_status "$@" ;;
  run) shift; cmd_run "$@" ;;
  peek) shift; cmd_peek "$@" ;;
  *) sed -n '2,20p' "$0"; exit 2 ;;
esac
