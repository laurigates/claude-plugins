#!/usr/bin/env bash
# Fail on skill markdown that states an upstream fact already found to be
# wrong: a CLI name, an env var, a port, an API shape. Each fact is one row of
# scripts/skill-fact-denylist.tsv (id, file gate, pattern, fix).
#
# The file gate keeps generic patterns honest: a row is checked only in skill
# .md files whose content matches its gate (case-insensitive), so LOG_LEVEL=
# is flagged in a GO Feature Flag skill and left alone in a Python one.
# Blockquote lines are skipped so a gotcha callout may cite the wrong form.
#
# Scope: every tracked *.md under <plugin>/skills/. Pre-commit stays
# network-free: the denylist encodes facts verified once against upstream, and
# the scheduled upstream review (Plugin: Feature-flag upstream review) runs
# this check after editing skills.
#
# Regression: configure-plugin go-feature-flag / openfeature /
# configure-feature-flags documented `goff lint --config`, relay env vars that
# do not exist (POLLING_INTERVAL_MS, HTTP_PORT), health on port 1032, and a
# React provider prop the SDK does not take (2026-12-01).
#
# Usage: check-skill-fact-denylist.sh [--project-dir DIR] [--denylist FILE]
# Exit: 0 OK, 1 ERROR (a denylisted fact found, or nothing to scan).
set -uo pipefail

project_dir=""
denylist=""
while [ $# -gt 0 ]; do
  case "$1" in
    --project-dir) project_dir="$2"; shift 2 ;;
    --denylist) denylist="$2"; shift 2 ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
[ -n "$project_dir" ] || project_dir="$(cd "$(dirname "$0")/.." && pwd)"
[ -n "$denylist" ] || denylist="$project_dir/scripts/skill-fact-denylist.tsv"

cd "$project_dir" || exit 1

# Under pre-commit (and some hooks) GIT_DIR / GIT_INDEX_FILE / GIT_WORK_TREE
# point at the calling repo; left set, `git -C <fixture>` answers for that repo
# instead of the scan root (#1745). Clear them so git sees only project_dir.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY

issues=()
rows=0
scanned=0

emit() {
  local fdl_status="$1" fdl_reason="${2:-}"
  echo "=== SKILL FACT DENYLIST ==="
  echo "DENYLIST_ROWS=$rows"
  echo "FILES_SCANNED=$scanned"
  echo "STATUS=$fdl_status"
  [ -n "$fdl_reason" ] && echo "REASON=$fdl_reason"
  echo "ISSUE_COUNT=${#issues[@]}"
  if [ "${#issues[@]}" -gt 0 ]; then
    echo "ISSUES:"
    printf '  - %s\n' "${issues[@]}"
  fi
  echo "=== END SKILL FACT DENYLIST ==="
}

if [ ! -f "$denylist" ]; then
  issues+=("SEVERITY=ERROR TYPE=denylist_missing MSG=$denylist not found")
  emit ERROR "denylist_missing: $denylist not found"
  exit 1
fi

# Tracked skill markdown, relative to the project root. Fall back to find when
# the directory is not a git work tree (test fixtures).
git_top="$(git -C "$project_dir" rev-parse --show-toplevel 2>/dev/null || true)"
if [ -n "$git_top" ] && [ "$(cd "$git_top" && pwd -P)" = "$(pwd -P)" ]; then
  mapfile -t skill_files < <(git -C "$project_dir" ls-files -- 'plugins/*-plugin/skills/*.md' 'plugins/*-plugin/skills/**/*.md' | sort -u)
else
  mapfile -t skill_files < <(find . -path '*/plugins/*-plugin/skills/*' -name '*.md' -not -path '*/.claude/worktrees/*' | sed 's#^\./##' | sort)
fi
scanned=${#skill_files[@]}

if [ "$scanned" -eq 0 ]; then
  issues+=("SEVERITY=ERROR TYPE=nothing_scanned MSG=no skill markdown found under $project_dir")
  emit ERROR "nothing_scanned: no skill markdown found under $project_dir"
  exit 1
fi

while IFS=$'\t' read -r fact_id fact_gate fact_pattern fact_fix; do
  case "$fact_id" in ''|'#'*) continue ;; esac
  rows=$((rows + 1))
  # One grep per row over all files, not one per file: thousands of process
  # starts took most of the run. -l lists the files in argument order.
  while IFS= read -r fact_file; do
    [ -n "$fact_file" ] || continue
    while IFS= read -r hit; do
      hit_line="${hit%%:*}"
      hit_text="${hit#*:}"
      # Blockquote: the first non-space character is '>'. Matching '>'
      # anywhere after a space would also skip JSX (`  <Tag prop={x}>`).
      hit_lead="${hit_text#"${hit_text%%[![:space:]]*}"}"
      case "$hit_lead" in
        '>'*) continue ;;
      esac
      issues+=("SEVERITY=ERROR TYPE=$fact_id FILE=$fact_file LINE=$hit_line MSG=$fact_fix")
    done < <(grep -nE -- "$fact_pattern" "$fact_file" || true)
  done < <(printf '%s\0' "${skill_files[@]}" | xargs -0 grep -liE -e "$fact_gate" -- || true)
done < "$denylist"

if [ "${#issues[@]}" -eq 0 ]; then
  emit OK
  exit 0
fi

first="${issues[0]}"
first_type="${first#*TYPE=}"; first_type="${first_type%% *}"
first_file="${first#*FILE=}"; first_file="${first_file%% *}"
first_line="${first#*LINE=}"; first_line="${first_line%% *}"
reason="$first_type: $first_file:$first_line"
[ "${#issues[@]}" -gt 1 ] && reason="$reason (+$(( ${#issues[@]} - 1 )) more)"
emit ERROR "${reason:0:200}"
exit 1
