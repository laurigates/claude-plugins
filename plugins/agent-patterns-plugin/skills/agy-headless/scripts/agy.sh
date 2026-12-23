#!/usr/bin/env bash
# Deterministic wrapper around the Antigravity CLI (`agy`) for Claude Code.
#
#   agy.sh status                          CLI version, live conversations, daemon state
#   agy.sh run [opts] -- <prompt>          one headless turn, KEY=VALUE summary + response
#   agy.sh peek <conversation-id> [N]      read-only: last N tool calls of a conversation
#   agy.sh tmux-start <session> [--dir D] [-- <agy args>]
#                                          start an interactive agy in a detached tmux session
#   agy.sh tmux-send <target> [--timeout S] -- <prompt>
#                                          type a prompt into that TUI, wait, print the answer
#   agy.sh tmux-read <target> [N]          last N non-blank lines of the TUI's screen
#
# run options:
#   --resume <id>     continue that conversation; refused while an agy TUI has it
#                     open, because the TUI overwrites the headless turn's steps
#   --model <id>      model id from `agy models` (default: agy's settings.json)
#   --timeout <dur>   --print-timeout value, e.g. 300s (default 600s)
#   --dir <path>      working directory for the run (default: current)
#   --schema <json>   --json-schema value (inline JSON or a file path)
#   --out <file>      keep the raw JSON result here (default: a mktemp file)
#   --yolo            pass --dangerously-skip-permissions
#
# Exit codes: 0 success, 1 agy reported an error or timed out, 2 refused/usage,
# 3 tool missing. Output contract (stdout): KEY=VALUE lines, then a line `---`,
# then the response.
set -uo pipefail

AGY_DATA_DIR="${AGY_DATA_DIR:-$HOME/.gemini/antigravity-cli}"
UUID_RE='^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'

die() { printf 'STATUS=REFUSED\nREASON=%s\n' "$1"; exit 2; }

need() {
  local tool
  for tool in "$@"; do
    command -v "$tool" >/dev/null 2>&1 || { printf 'STATUS=ERROR\nREASON=%s not on PATH\n' "$tool"; exit 3; }
  done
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
  [[ "${1:-}" =~ $UUID_RE ]] || return 0
  local lock="$AGY_DATA_DIR/presence/$1.lock" pids
  [ -e "$lock" ] || return 0
  pids="$(lsof -t "$lock" 2>/dev/null)"
  sed -n 1p <<<"$pids"
}

cmd_status() {
  need agy jq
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
  need agy jq
  local resume="" resume_set=0 model="" timeout="600s" dir="" schema="" out="" yolo=0
  while [ $# -gt 0 ]; do
    case "$1" in
      --resume) resume="${2:-}"; resume_set=1; shift 2 ;;
      --model) model="${2:-}"; shift 2 ;;
      --timeout) timeout="${2:-}"; shift 2 ;;
      --dir) dir="${2:-}"; shift 2 ;;
      --schema) schema="${2:-}"; shift 2 ;;
      --out) out="${2:-}"; shift 2 ;;
      --yolo) yolo=1; shift ;;
      --allow-live) die "--allow-live was removed: an open agy TUI overwrites a headless turn's steps with its own next turn (agy 1.5.20), so the turn is lost; use tmux-send for a TUI running in tmux" ;;
      --) shift; break ;;
      *) die "unknown option: $1" ;;
    esac
  done
  local prompt="$*"
  [ -n "$prompt" ] || die "empty prompt (pass it after --)"

  # agy accepts a headless turn on a conversation another process has open,
  # and that process then writes its own next turn over the same step rows.
  if [ "$resume_set" -eq 1 ]; then
    [[ "$resume" =~ $UUID_RE ]] || die "--resume needs a conversation id, got '$resume'"
    if grep -qx -- "$resume" <<<"$(live_ids)" || [ -n "$(lock_holder "$resume")" ]; then
      die "conversation $resume is open in another agy process; its next turn would overwrite this headless turn. Close that agy first, or use tmux-send if it runs in tmux"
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

  local item_status
  item_status="$(jq -r '.status // "UNKNOWN"' "$out")"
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
  [ "$item_status" = "SUCCESS" ] && [ "$rc" -eq 0 ] && exit 0
  exit 1
}

# Best-effort, read-only: tool-call arguments embedded in the conversation's
# step payloads (protobuf blobs; layout observed in agy 1.5.x, not a stable API).
cmd_peek() {
  local id="${1:-}" n="${2:-10}"
  [[ "$id" =~ $UUID_RE ]] || die "peek needs a conversation id"
  [[ "$n" =~ ^[0-9]+$ ]] || die "N must be a number"
  local db="$AGY_DATA_DIR/conversations/$id.db"
  [ -f "$db" ] || die "no conversation database at $db"
  need sqlite3 xxd strings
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

# --- tmux route --------------------------------------------------------------
# The agy 1.5.x TUI's bottom line reads "? for shortcuts" when idle and
# "esc to cancel" while a turn runs. Anything else (a trust prompt, a tool
# approval, a banner) is a state this script will not type into.

tmux_screen() { tmux capture-pane -p -t "$1" 2>/dev/null; }

# idle | busy | trust | banner | gone | unknown
tmux_state() {
  local screen last
  screen="$(tmux_screen "$1")" || { echo gone; return; }
  # A pane that has not drawn yet is empty; that is "unknown", not "gone".
  [ -n "$screen" ] || { echo unknown; return; }
  if grep -q 'Do you trust the contents' <<<"$screen"; then echo trust; return; fi
  if grep -q 'esc to dismiss' <<<"$screen"; then echo banner; return; fi
  last="$(grep -v '^[[:space:]]*$' <<<"$screen" | tail -n 1)"
  case "$last" in
    '? for shortcuts'*) echo idle ;;
    'esc to cancel'*) echo busy ;;
    *) echo unknown ;;
  esac
}

wait_state() {  # target, wanted state, seconds; prints the last state seen
  local target="$1" want="$2" secs="$3" st i
  for ((i = 0; i < secs * 2; i++)); do
    st="$(tmux_state "$target")"
    [ "$st" = "$want" ] && { echo "$st"; return 0; }
    [ "$st" = gone ] && break
    sleep 0.5
  done
  echo "$st"
  return 1
}

cmd_tmux_start() {
  need tmux agy
  local session="${1:-}" dir="$PWD"
  [ -n "$session" ] || die "tmux-start needs a session name"
  shift
  while [ $# -gt 0 ]; do
    case "$1" in
      --dir) dir="${2:-}"; shift 2 ;;
      --) shift; break ;;
      *) die "unknown option: $1" ;;
    esac
  done
  tmux has-session -t "=$session" 2>/dev/null && die "tmux session '$session' already exists"
  local -a agy_cmd=(agy "$@")
  tmux new-session -d -s "$session" -x 200 -y 50 -c "$dir" "$(printf '%q ' "${agy_cmd[@]}")" \
    || die "tmux new-session failed"
  local st
  st="$(wait_state "$session" idle 30)"
  if [ "$st" = banner ]; then
    tmux send-keys -t "$session" Escape
    st="$(wait_state "$session" idle 10)"
  fi
  case "$st" in
    idle) ;;
    trust) die "agy is asking whether to trust $dir; attach with 'tmux attach -t $session' and answer it yourself" ;;
    gone) die "agy exited right after starting in tmux session '$session'" ;;
    *) die "agy did not reach its prompt (state: $st); inspect with 'tmux attach -t $session'" ;;
  esac
  local pid
  pid="$(tmux display -p -t "$session" '#{pane_pid}' 2>/dev/null)"
  printf 'STATUS=OK\nSESSION=%s\nAGY_PID=%s\n' "$session" "$pid"
}

cmd_tmux_send() {
  need tmux
  local target="${1:-}" timeout=600
  [ -n "$target" ] || die "tmux-send needs a tmux target"
  shift
  while [ $# -gt 0 ]; do
    case "$1" in
      --timeout) timeout="${2:-}"; shift 2 ;;
      --) shift; break ;;
      *) die "unknown option: $1" ;;
    esac
  done
  [[ "$timeout" =~ ^[0-9]+$ ]] || die "--timeout takes whole seconds"
  local prompt="$*"
  [ -n "$prompt" ] || die "empty prompt (pass it after --)"
  [[ "$prompt" != *$'\n'* ]] || die "prompt must be one line; a newline would submit early"

  local st
  st="$(tmux_state "$target")"
  [ "$st" = idle ] || die "agy in '$target' is not at an idle prompt (state: $st); nothing was typed"

  # Land check: the text must show up on screen before Enter is pressed. A
  # banner or dialog swallows keystrokes without an error.
  local needle i landed=0
  needle="$(printf '%s' "$prompt" | tr -s '[:space:]' ' ' | cut -c1-40)"
  tmux send-keys -t "$target" -l -- "$prompt"
  for ((i = 0; i < 10; i++)); do
    sleep 0.3
    if grep -qF -- "$needle" <<<"$(tmux_screen "$target")"; then landed=1; break; fi
  done
  [ "$landed" -eq 1 ] || die "typed text did not appear in '$target'; Enter was not pressed (check the prompt line by hand)"
  tmux send-keys -t "$target" Enter

  wait_state "$target" busy 15 >/dev/null  # a fast turn may finish before we look
  if ! st="$(wait_state "$target" idle "$timeout")"; then
    printf 'STATUS=ERROR\nREASON=no idle prompt within %ss (state: %s)\nTARGET=%s\n' "$timeout" "$st" "$target"
    exit 1
  fi

  # The answer is everything between the echoed prompt and the input box.
  local history
  history="$(tmux capture-pane -p -J -S -500 -t "$target")"
  printf 'STATUS=SUCCESS\nTARGET=%s\n---\n' "$target"
  awk -v needle="$needle" '
    index($0, needle) && $0 ~ /^> / { buf = ""; on = 1; next }
    on && /^─+/ { exit }
    on { buf = buf $0 "\n" }
    END { printf "%s", buf }
  ' <<<"$history" | sed 's/[[:space:]]*$//; /^$/d'
}

cmd_tmux_read() {
  need tmux
  local target="${1:-}" n="${2:-40}"
  [ -n "$target" ] || die "tmux-read needs a tmux target"
  [[ "$n" =~ ^[0-9]+$ ]] || die "N must be a number"
  printf 'STATE=%s\n---\n' "$(tmux_state "$target")"
  tmux_screen "$target" | grep -v '^[[:space:]]*$' | tail -n "$n"
}

case "${1:-}" in
  status) shift; cmd_status "$@" ;;
  run) shift; cmd_run "$@" ;;
  peek) shift; cmd_peek "$@" ;;
  tmux-start) shift; cmd_tmux_start "$@" ;;
  tmux-send) shift; cmd_tmux_send "$@" ;;
  tmux-read) shift; cmd_tmux_read "$@" ;;
  *) sed -n '2,25p' "$0"; exit 2 ;;
esac
