#!/usr/bin/env bash
# resolve-project.sh — single source of truth for the project-scope ladder.
#
# task-add / task-coordinate / task-status / task-reconcile all default to the
# current repo's project so an agent in repo A is not distracted by tasks from
# repos B and C. Before this script the resolution ladder was reimplemented in
# each skill; this consolidates it.
#
# Resolution order:
#   1. --project=<name>  → explicit override
#   2. --all             → no project (prints empty PROJECT=)
#   3. basename of git toplevel (run here where stderr/exit are tolerated)
#   4. basename of the cwd (no git repo)
#
# Opt-in remote-name fallback (--remote-fallback, issue #3907): after step 3,
# when the basename slug holds 0 pending tasks and the origin remote's repo
# name holds some, resolve to the remote name (SOURCE=remote). This is the
# fallback task-status applies (#3817). Only the read-only skills
# (task-coordinate, task-reconcile) pass it; task-add never does, so the project
# a new task lands under never changes without being told. "Pending tasks under
# a slug" is a hierarchy count (the slug plus its `.` children); an unreadable
# store keeps the basename. With the flag, the block also carries
# BASENAME_SLUG= and REMOTE_NAME=; without it, the output is unchanged.
#
# Run from the body of a skill, never a Context backtick — git probes write to
# stderr in a no-git cwd, which aborts a Context command (issue #1351).
#
# Flags:
#   --project=<name>    Explicit project override
#   --all               Emit empty PROJECT (cross-project scope)
#   --project-dir=<dir> Directory to resolve from (default: cwd)
#   --remote-fallback   Opt in to the remote-name fallback (read-only callers)
#
# Output: structured KEY=VALUE block. PROJECT is empty for --all.
#
# Exit code: always 0 (resolution never fails — falls back to cwd basename).

set -uo pipefail

proj_override=""
proj_all=false
proj_dir="$PWD"
proj_remote_fallback=false

while [ $# -gt 0 ]; do
  case "$1" in
    --project=*) proj_override="${1#*=}" ;;
    --project) shift; proj_override="${1:-}" ;;
    --all) proj_all=true ;;
    --project-dir=*) proj_dir="${1#*=}" ;;
    --project-dir) shift; proj_dir="${1:-$PWD}" ;;
    --remote-fallback) proj_remote_fallback=true ;;
    *) ;;
  esac
  shift
done

# remote_repo_name <dir> — the origin remote's repo name, empty when none.
remote_repo_name() {
  local rr_url rr_name
  rr_url=$(git -C "$1" remote get-url origin 2>/dev/null \
    || git -C "$1" remote -v 2>/dev/null | awk 'NR==1{print $2}')
  [ -n "${rr_url:-}" ] || return 0
  rr_name="${rr_url%.git}"
  rr_name="${rr_name##*/}"
  rr_name="${rr_name##*:}"
  printf '%s\n' "$rr_name"
}

# remote_fallback_slug <basename-slug> <remote-name> — print the remote name
# when the basename holds 0 pending tasks and the remote name holds some;
# print nothing otherwise (including when the store cannot be read).
remote_fallback_slug() {
  local rf_base="$1" rf_remote="$2" rf_json rf_counts rf_n_base rf_n_remote
  [ -n "$rf_remote" ] && [ "$rf_remote" != "$rf_base" ] || return 0
  command -v task >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 || return 0
  rf_json=$(task rc.verbose=nothing status:pending export 2>/dev/null) || return 0
  rf_counts=$(jq -r --arg b "$rf_base" --arg r "$rf_remote" '
    def n($p): [.[] | (.project // "") | select(. == $p or startswith($p + "."))] | length;
    if type == "array" then "\(n($b)) \(n($r))" else empty end' <<<"$rf_json" 2>/dev/null) || return 0
  [ -n "$rf_counts" ] || return 0
  read -r rf_n_base rf_n_remote <<<"$rf_counts"
  if [ "$rf_n_base" -eq 0 ] && [ "$rf_n_remote" -gt 0 ]; then
    printf '%s\n' "$rf_remote"
  fi
}

echo "=== PROJECT SCOPE ==="

if [ "$proj_all" = true ]; then
  echo "PROJECT="
  echo "SOURCE=all"
  echo "STATUS=OK"
  echo "=== END PROJECT SCOPE ==="
  exit 0
fi

if [ -n "$proj_override" ]; then
  echo "PROJECT=${proj_override}"
  echo "SOURCE=override"
  echo "STATUS=OK"
  echo "=== END PROJECT SCOPE ==="
  exit 0
fi

proj_toplevel=""
proj_toplevel=$(git -C "$proj_dir" rev-parse --show-toplevel 2>/dev/null || true)

if [ -n "$proj_toplevel" ]; then
  proj_base=$(basename "$proj_toplevel")
  if [ "$proj_remote_fallback" = true ]; then
    proj_remote=$(remote_repo_name "$proj_dir")
    proj_fallback=$(remote_fallback_slug "$proj_base" "$proj_remote")
    if [ -n "$proj_fallback" ]; then
      echo "PROJECT=${proj_fallback}"
      echo "SOURCE=remote"
    else
      echo "PROJECT=${proj_base}"
      echo "SOURCE=git-toplevel"
    fi
    echo "BASENAME_SLUG=${proj_base}"
    echo "REMOTE_NAME=${proj_remote}"
    echo "STATUS=OK"
    echo "=== END PROJECT SCOPE ==="
    exit 0
  fi
  echo "PROJECT=${proj_base}"
  echo "SOURCE=git-toplevel"
  echo "STATUS=OK"
  echo "=== END PROJECT SCOPE ==="
  exit 0
fi

echo "PROJECT=$(basename "$proj_dir")"
echo "SOURCE=cwd"
echo "STATUS=OK"
echo "=== END PROJECT SCOPE ==="
exit 0
