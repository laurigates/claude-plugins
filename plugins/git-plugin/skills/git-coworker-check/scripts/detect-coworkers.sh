#!/usr/bin/env bash
# shellcheck disable=SC1091  # sourced file is resolved at run time
# Detect other Claude/agent processes working in the same repo clone.
#
# Combines six signals:
#   1. Baseline drift     — optional snapshot from a prior session
#   2. Session markers    — .git/.claude-session-<pid> files written by coworkers
#   3. Process scan       — other claude/node processes whose cwd is this repo
#   4. Taskwarrior claims — +ACTIVE tasks in this repo's project (best-effort)
#   5. Worktree leak      — untracked file in parent matches a path committed
#                           in a child worktree (issue #1319)
#   6. Bare flip          — shared checkout unexpectedly has core.bare=true, or a
#                           leaked GIT_DIR / GIT_WORK_TREE env points away from the
#                           repo (issue #1692)
#
# Output is a block of KEY=value lines plus === SECTION === headers so the
# invoking skill can parse results without re-running git.
#
# Exit code: 0 always (diagnostic; the skill decides how to react).

set -uo pipefail

# shellcheck source=session-pid.sh
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/session-pid.sh"

project_dir=""
baseline_status=""
baseline_stash=""
self_agent=""

while [ $# -gt 0 ]; do
  case "$1" in
    --project-dir) project_dir="$2"; shift 2 ;;
    --baseline-status) baseline_status="$2"; shift 2 ;;
    --baseline-stash) baseline_stash="$2"; shift 2 ;;
    --self-agent) self_agent="$2"; shift 2 ;;
    *) echo "unknown arg: $1" >&2; exit 2 ;;
  esac
done

# The name taskwarrior-plugin's claim-identity.sh stamps on this session's
# claims. A Bash call sees the session id as CLAUDE_CODE_SESSION_ID.
if [ -z "$self_agent" ]; then
  self_sid="${CLAUDE_CODE_SESSION_ID:-${CLAUDE_SESSION_ID:-}}"
  if [ -n "$self_sid" ]; then
    self_agent="claude-${self_sid:0:8}"
  else
    self_agent="claude-pid$(session_owner_pid "$$")"
  fi
fi

if [ -z "$project_dir" ]; then
  project_dir="$(pwd)"
fi

cd "$project_dir" || exit 0

if ! git rev-parse --git-dir >/dev/null 2>&1; then
  echo "NOT_A_REPO=true"
  exit 0
fi

# A bare-flipped repo (issue #1692) has no working tree, so --show-toplevel
# errors and would leave repo_root empty — which makes the later
# "$repo_root"/* patterns degenerate to /* and match every absolute path.
# Fall back to the project dir so the other signals stay sound.
repo_root="$(git rev-parse --show-toplevel 2>/dev/null || true)"
[ -n "$repo_root" ] || repo_root="$project_dir"
git_dir="$(git rev-parse --git-dir 2>/dev/null || true)"
self_pid="$$"

# Build an exclusion set of ancestor PIDs — the Claude process that invoked
# this script is not a "coworker".
ancestors=" $(ancestor_pids "$self_pid") "
owner_pid="$(session_owner_pid "$self_pid")"

# Without explicit --baseline-* flags, use the baseline this session's own
# claim-session.sh run left behind.
own_baseline="$git_dir/.claude-baseline-$owner_pid"
[ -n "$baseline_status" ] || [ ! -f "$own_baseline.status" ] || baseline_status="$own_baseline.status"
[ -n "$baseline_stash" ] || [ ! -f "$own_baseline.stash" ] || baseline_stash="$own_baseline.stash"

echo "REPO_ROOT=$repo_root"
echo "SELF_PID=$self_pid"
echo "SESSION_PID=$owner_pid"
echo "HOSTNAME=$(hostname)"
echo "TIMESTAMP=$(date -Iseconds)"

status_drift="unknown"
stash_drift="unknown"
marker_drift=0
proc_drift=0
tw_claim_drift=0
worktree_leak_drift=0
bare_flip_drift=0

# =========================================================================
# Signal 1: baseline drift
# =========================================================================
echo "=== BASELINE_DRIFT ==="

# `$(...)` strips the final newline the baseline file has; without it diff
# reports the last line as changed.
print_lines() { [ -z "$1" ] || printf '%s\n' "$1"; }

current_status="$(git status --porcelain=v2 --branch 2>/dev/null || true)"
current_stash="$(git stash list 2>/dev/null || true)"

if [ -n "$baseline_status" ] && [ -f "$baseline_status" ]; then
  new_status_lines="$(diff <(cat "$baseline_status") <(print_lines "$current_status") | awk '/^> / {sub(/^> /,""); print}')"
  if [ -n "$new_status_lines" ]; then
    status_drift="true"
    echo "DRIFT_FILES=true"
    echo "=== NEW_STATUS_LINES ==="
    printf '%s\n' "$new_status_lines"
    echo "=== END_NEW_STATUS_LINES ==="
  else
    status_drift="false"
    echo "DRIFT_FILES=false"
  fi
else
  echo "DRIFT_FILES=unknown"
  echo "DRIFT_FILES_REASON=no baseline snapshot provided"
fi

if [ -n "$baseline_stash" ] && [ -f "$baseline_stash" ]; then
  new_stash_lines="$(diff <(cat "$baseline_stash") <(print_lines "$current_stash") | awk '/^> / {sub(/^> /,""); print}')"
  if [ -n "$new_stash_lines" ]; then
    stash_drift="true"
    echo "DRIFT_STASH=true"
    echo "=== NEW_STASH_LINES ==="
    printf '%s\n' "$new_stash_lines"
    echo "=== END_NEW_STASH_LINES ==="
  else
    stash_drift="false"
    echo "DRIFT_STASH=false"
  fi
else
  echo "DRIFT_STASH=unknown"
fi

# =========================================================================
# Signal 2: session markers
# =========================================================================
echo "=== SESSION_MARKERS ==="

for marker in "$git_dir"/.claude-session-*; do
  [ -e "$marker" ] || continue
  marker_pid="${marker##*.claude-session-}"
  case "$marker_pid" in *[!0-9]*) continue ;; esac
  case "$ancestors" in *" $marker_pid "*) echo "OWN_MARKER=$marker"; continue ;; esac
  if kill -0 "$marker_pid" 2>/dev/null; then
    marker_drift=$((marker_drift + 1))
    echo "MARKER_PID=$marker_pid"
    echo "MARKER_FILE=$marker"
    echo "MARKER_CONTENTS=$(tr '\n' '|' < "$marker")"
  else
    echo "STALE_MARKER=$marker"
  fi
done
echo "OTHER_MARKER_COUNT=$marker_drift"

# =========================================================================
# Signal 3: process scan (best-effort)
# =========================================================================
echo "=== PROCESS_SCAN ==="

if [ -d /proc ]; then
  for pid_dir in /proc/[0-9]*; do
    pid="${pid_dir##*/}"
    case "$ancestors" in *" $pid "*) continue ;; esac
    cwd="$(readlink "$pid_dir/cwd" 2>/dev/null)" || continue
    case "$cwd" in
      "$repo_root"|"$repo_root"/*)
        comm="$(tr -d '\n' < "$pid_dir/comm" 2>/dev/null | head -c 80)"
        case "$comm" in
          claude|node|Claude|"claude code"|claude-code)
            proc_drift=$((proc_drift + 1))
            echo "PROC_PID=$pid"
            echo "PROC_COMM=$comm"
            echo "PROC_CWD=$cwd"
            ;;
        esac
        ;;
    esac
  done
  echo "PROC_SCAN_METHOD=proc"
  echo "ANCESTORS_EXCLUDED=$ancestors"
elif command -v lsof >/dev/null 2>&1; then
  lsof_out="$(lsof -a -d cwd -c claude -c node -Fpn 2>/dev/null || true)"
  pid=""
  while IFS= read -r line; do
    case "$line" in
      p*) pid="${line#p}" ;;
      n*)
        path="${line#n}"
        case "$path" in
          "$repo_root"|"$repo_root"/*)
            case "$ancestors" in *" $pid "*) continue ;; esac
            if [ -n "$pid" ]; then
              proc_drift=$((proc_drift + 1))
              echo "PROC_PID=$pid"
              echo "PROC_CWD=$path"
            fi
            ;;
        esac
        ;;
    esac
  done <<< "$lsof_out"
  echo "PROC_SCAN_METHOD=lsof"
else
  echo "PROC_SCAN_METHOD=unavailable"
fi
echo "OTHER_PROC_COUNT=$proc_drift"

# =========================================================================
# Signal 4: taskwarrior +ACTIVE claims (best-effort)
# =========================================================================
echo "=== TASKWARRIOR_CLAIMS ==="

if command -v task >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
  project="$(basename "$repo_root")"
  claims_json="$(task project:"$project" +ACTIVE export 2>/dev/null)"
  if [ -z "$claims_json" ]; then
    claims_json="[]"
  fi

  if [ "$claims_json" != "[]" ]; then
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      claim_agent="${line%%|*}"
      rest="${line#*|}"
      claim_id="${rest%%|*}"
      rest="${rest#*|}"
      claim_branch="${rest%%|*}"
      rest="${rest#*|}"
      claim_host="${rest%%|*}"
      rest="${rest#*|}"
      claim_pid="${rest%%|*}"
      rest="${rest#*|}"
      claim_start="$rest"

      if [ -n "$self_agent" ] && [ "$claim_agent" = "$self_agent" ]; then
        echo "OWN_CLAIM_TASK=$claim_id"
        echo "OWN_CLAIM_AGENT=$claim_agent"
        continue
      fi

      tw_claim_drift=$((tw_claim_drift + 1))
      echo "TW_CLAIM_TASK=$claim_id"
      echo "TW_CLAIM_AGENT=$claim_agent"
      echo "TW_CLAIM_BRANCH=$claim_branch"
      echo "TW_CLAIM_HOST=$claim_host"
      echo "TW_CLAIM_PID=$claim_pid"
      echo "TW_CLAIM_START=$claim_start"
    done < <(printf '%s' "$claims_json" | jq -r '.[] | "\(.agent // "")|\(.id)|\(.branch // "")|\(.host // "")|\(.pid // "")|\(.start // "")"')
  fi

  echo "TW_PROJECT=$project"
  echo "TW_CLAIM_COUNT=$tw_claim_drift"
  echo "TW_SCAN_METHOD=task"
else
  echo "TW_SCAN_METHOD=unavailable"
fi

# =========================================================================
# Signal 5: worktree leak — issue #1319
# =========================================================================
# `Agent(isolation: "worktree")` can briefly leak a file the child wrote in
# its worktree into the parent checkout at the same relative path. The orphan
# vanishes once the child commits, but a naive `git status` response in the
# parent would treat the file as user content and stash, restore, or commit
# it onto the wrong branch.
#
# Detection: for every untracked file in the parent, walk the list of linked
# worktrees and check whether the same relative path exists there (either as
# a working-tree file or as a path mentioned in HEAD). When both sides hold
# the path, the parent's copy is almost certainly a transient leak — leave
# it alone and let the child's commit resolve it.
echo "=== WORKTREE_LEAK_CHECK ==="

worktree_paths=()
while IFS= read -r wt_line; do
  case "$wt_line" in
    worktree\ *)
      wt_path="${wt_line#worktree }"
      # Skip the parent itself; we only care about linked worktrees.
      if [ "$wt_path" != "$repo_root" ]; then
        worktree_paths+=("$wt_path")
      fi
      ;;
  esac
done < <(git worktree list --porcelain 2>/dev/null)

echo "LINKED_WORKTREE_COUNT=${#worktree_paths[@]}"

if [ "${#worktree_paths[@]}" -gt 0 ]; then
  # `git status --porcelain` "?? path" lines list untracked files. Iterate
  # over them and probe each linked worktree.
  while IFS= read -r untracked_line; do
    case "$untracked_line" in
      "?? "*)
        rel_path="${untracked_line#?? }"
        # Strip surrounding quotes that git emits when the path contains spaces.
        case "$rel_path" in
          \"*\")
            rel_path="${rel_path#\"}"
            rel_path="${rel_path%\"}"
            ;;
        esac
        for wt in "${worktree_paths[@]}"; do
          # `.claude/worktrees/agent-*` is the harness's canonical layout, but
          # any linked worktree counts — the leak shape doesn't depend on it.
          hit=""
          if [ -e "$wt/$rel_path" ]; then
            hit="working_tree"
          elif git -C "$wt" cat-file -e "HEAD:$rel_path" 2>/dev/null; then
            hit="head_commit"
          fi
          if [ -n "$hit" ]; then
            worktree_leak_drift=$((worktree_leak_drift + 1))
            echo "WORKTREE_LEAK_PATH=$rel_path"
            echo "WORKTREE_LEAK_WORKTREE=$wt"
            echo "WORKTREE_LEAK_MATCH=$hit"
            break
          fi
        done
        ;;
    esac
  done < <(git status --porcelain --untracked-files=all 2>/dev/null)
fi

echo "WORKTREE_LEAK_COUNT=$worktree_leak_drift"

# =========================================================================
# Signal 6: bare flip — issue #1692
# =========================================================================
# A concurrent agent fleet sharing one checkout can flip the shared repo to
# `core.bare = true` (or leave a leaked GIT_DIR / GIT_WORK_TREE pointing away
# from the repo). When that happens every `git status` / `git commit` in every
# linked worktree fails with "fatal: this operation must be run in a work tree".
# Recovery means flipping core.bare back to false and/or unsetting the leaked
# env (see SKILL.md / REFERENCE.md). Detecting it here lets a session notice the
# corruption instead of misreading the cascade of git failures as its own fault.
echo "=== BARE_FLIP_CHECK ==="

is_bare="$(git rev-parse --is-bare-repository 2>/dev/null || echo unknown)"
echo "CORE_BARE=$is_bare"
if [ "$is_bare" = "true" ]; then
  bare_flip_drift=$((bare_flip_drift + 1))
  echo "BARE_FLIP_DETECTED=true"
  echo "BARE_FLIP_REASON=core.bare is true; a shared working checkout was flipped to bare (issue #1692)"
else
  echo "BARE_FLIP_DETECTED=false"
fi

# A leaked GIT_DIR / GIT_WORK_TREE env var pointing away from this repo redirects
# every git op to another tree — the same recovery surface as a bare flip.
if [ -n "${GIT_DIR:-}" ]; then
  case "$GIT_DIR" in
    "$repo_root"|"$repo_root"/*|"$git_dir"|"$git_dir"/*) ;;
    *)
      bare_flip_drift=$((bare_flip_drift + 1))
      echo "LEAKED_GIT_DIR=$GIT_DIR"
      ;;
  esac
fi
if [ -n "${GIT_WORK_TREE:-}" ]; then
  case "$GIT_WORK_TREE" in
    "$repo_root"|"$repo_root"/*) ;;
    *)
      bare_flip_drift=$((bare_flip_drift + 1))
      echo "LEAKED_GIT_WORK_TREE=$GIT_WORK_TREE"
      ;;
  esac
fi
echo "BARE_FLIP_COUNT=$bare_flip_drift"
echo "=== END BARE_FLIP_CHECK ==="

# =========================================================================
# Summary verdict
# =========================================================================
echo "=== VERDICT ==="

if [ "$bare_flip_drift" -gt 0 ]; then
  # A bare flip / leaked GIT_DIR (issue #1692) breaks git for every linked
  # worktree and needs distinct recovery; rank it ahead of the other signals.
  verdict="bare_flip_suspected"
elif [ "$marker_drift" -gt 0 ] || [ "$proc_drift" -gt 0 ] || [ "$tw_claim_drift" -gt 0 ]; then
  verdict="coworker_detected"
elif [ "$worktree_leak_drift" -gt 0 ]; then
  # A worktree leak (issue #1319) means the orchestrator must not clean the
  # untracked file even though no foreground coworker is visible — the child
  # agent's commit will reclaim it.
  verdict="worktree_leak_suspected"
elif [ "$status_drift" = "true" ] || [ "$stash_drift" = "true" ]; then
  verdict="drift_detected"
else
  verdict="clear"
fi
echo "VERDICT=$verdict"
echo "STATUS_DRIFT=$status_drift"
echo "STASH_DRIFT=$stash_drift"
echo "MARKER_COUNT=$marker_drift"
echo "PROC_COUNT=$proc_drift"
echo "TW_CLAIM_COUNT=$tw_claim_drift"
echo "WORKTREE_LEAK_COUNT=$worktree_leak_drift"
echo "BARE_FLIP_COUNT=$bare_flip_drift"
