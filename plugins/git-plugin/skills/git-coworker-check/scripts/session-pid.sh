#!/usr/bin/env bash
# Sourced by claim-session.sh, release-session.sh and detect-coworkers.sh.
#
# Every Bash tool call runs in a new shell, so a script's own `$$` is dead by
# the next call. A marker keyed on it reads as stale at once and --release can
# never find it. The Claude Code process is the one ancestor that lives as long
# as the session, so markers and baselines are keyed on its PID.

# Print "<ppid> <comm>" for a PID, from /proc or (macOS) ps. comm is a basename.
pid_parent_and_comm() {
  local pid="$1" ppid="" comm="" line=""
  if [ -r "/proc/$pid/status" ]; then
    ppid="$(awk '/^PPid:/ {print $2; exit}' "/proc/$pid/status" 2>/dev/null)"
    comm="$(tr -d '\n' < "/proc/$pid/comm" 2>/dev/null)"
  else
    line="$(ps -o ppid=,comm= -p "$pid" 2>/dev/null)" || return 1
    read -r ppid comm <<<"$line"
    # The native installer runs .../claude/versions/<version>.
    case "$comm" in */claude/versions/*) comm="claude" ;; esac
    comm="${comm##*/}"
  fi
  [ -n "$ppid" ] || return 1
  printf '%s %s\n' "$ppid" "$comm"
}

# Print the PIDs of $1 and its ancestors, nearest first, on one line.
ancestor_pids() {
  local cur="$1" out="$1" info=""
  for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do
    info="$(pid_parent_and_comm "$cur")" || break
    cur="${info%% *}"
    case "$cur" in ''|0|1) break ;; esac
    out="$out $cur"
  done
  printf '%s\n' "$out"
}

# Print the PID of the nearest Claude Code ancestor of $1. Outside Claude Code
# (a plain terminal) print the parent of $1, the shell that called the script.
session_owner_pid() {
  local pid="" info="" first=1 parent=""
  for pid in $(ancestor_pids "$1"); do
    if [ "$first" = 1 ]; then first=0; continue; fi
    [ -n "$parent" ] || parent="$pid"
    info="$(pid_parent_and_comm "$pid")" || continue
    case "${info#* }" in
      claude|claude-code|Claude|node) printf '%s\n' "$pid"; return 0 ;;
    esac
  done
  printf '%s\n' "${parent:-$1}"
}
