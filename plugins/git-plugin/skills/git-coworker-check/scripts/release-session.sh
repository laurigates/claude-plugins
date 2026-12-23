#!/usr/bin/env bash
# shellcheck disable=SC1091  # sourced file is resolved at run time
# Remove session marker and baseline files for the given PID (default: the
# Claude Code process that owns this session, as claim-session.sh uses).

set -uo pipefail

# shellcheck source=session-pid.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/session-pid.sh"

project_dir=""
pid_override=""

while [ $# -gt 0 ]; do
  case "$1" in
    --project-dir) project_dir="$2"; shift 2 ;;
    --pid) pid_override="$2"; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

if [ -z "$project_dir" ]; then
  project_dir="$(pwd)"
fi

cd "$project_dir" || exit 0

if ! git rev-parse --git-dir >/dev/null 2>&1; then
  exit 0
fi

git_dir="$(git rev-parse --git-dir)"
pid="${pid_override:-$(session_owner_pid "$$")}"

rm -f \
  "$git_dir/.claude-session-$pid" \
  "$git_dir/.claude-baseline-$pid.status" \
  "$git_dir/.claude-baseline-$pid.stash"
