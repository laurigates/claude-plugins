#!/usr/bin/env bash
# claim-identity.sh — the identity values a claim stamps on a task.
#
# Every Bash tool call runs in a new shell, so `$$` is dead by the next call and
# release-stale-claims.sh would release the claim at once. The PID that lives as
# long as the session is the Claude Code process: $CLAUDE_PID where the harness
# exports it, else the nearest Claude Code ancestor. Outside Claude Code it is
# the calling shell. The session id reaches a Bash call as
# $CLAUDE_CODE_SESSION_ID; `$CLAUDE_SESSION_ID` is not set there.
#
# Flags:
#   --project-dir <dir>   Directory for the git probes (default: cwd)
#
# Output: KEY=VALUE block. BRANCH is empty on a detached HEAD or outside a repo;
# WORKTREE is empty outside a repo. Exit 0 always.

set -uo pipefail

ci_dir="$PWD"
while [ $# -gt 0 ]; do
  case "$1" in
    --project-dir=*) ci_dir="${1#*=}" ;;
    --project-dir) shift; ci_dir="${1:-$PWD}" ;;
    *) ;;
  esac
  shift
done

# Print "<ppid> <comm>" for a PID, from /proc or (macOS) ps.
parent_and_comm() {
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

owner_pid() {
  local cur="$PPID" info=""
  case "${CLAUDE_PID:-}" in
    ''|*[!0-9]*) ;;
    *) if kill -0 "$CLAUDE_PID" 2>/dev/null; then printf '%s\n' "$CLAUDE_PID"; return 0; fi ;;
  esac
  for _ in 1 2 3 4 5 6 7 8 9 10 11 12; do
    case "$cur" in ''|0|1) break ;; esac
    info="$(parent_and_comm "$cur")" || break
    case "${info#* }" in
      claude|claude-code|Claude|node) printf '%s\n' "$cur"; return 0 ;;
    esac
    cur="${info%% *}"
  done
  printf '%s\n' "$PPID"
}

ci_sid="${CLAUDE_CODE_SESSION_ID:-${CLAUDE_SESSION_ID:-}}"
ci_pid="$(owner_pid)"
if [ -n "$ci_sid" ]; then
  ci_agent="claude-${ci_sid:0:8}"
else
  ci_agent="claude-pid${ci_pid}"
fi

echo "=== CLAIM IDENTITY ==="
echo "AGENT=${ci_agent}"
echo "PID=${ci_pid}"
echo "HOST=$(hostname 2>/dev/null || true)"
echo "BRANCH=$(git -C "$ci_dir" branch --show-current 2>/dev/null || true)"
echo "WORKTREE=$(git -C "$ci_dir" rev-parse --show-toplevel 2>/dev/null || true)"
echo "STATUS=OK"
echo "=== END CLAIM IDENTITY ==="
exit 0
