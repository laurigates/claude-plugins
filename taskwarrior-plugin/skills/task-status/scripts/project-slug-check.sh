#!/usr/bin/env bash
# project-slug-check.sh — resolve the task-status project slug, and when it
# holds no pending tasks, name the nearest slugs that do (issue #3817).
#
# The base ladder comes from the plugin's shared scripts/resolve-project.sh
# (--project > git toplevel basename > cwd basename); this script layers on
# what only task-status needs. The skill handles --all itself and never calls it.
#   --project <slug>                         DETECTION=flag
#   basename of the git toplevel             DETECTION=basename
#   the origin remote's repo name, ONLY when the basename slug has 0 pending
#   tasks and the remote name has some       DETECTION=remote
#   no git repo: basename of the project dir DETECTION=cwd
#
# "Pending tasks under a slug" is a HIERARCHY count: the slug itself plus its
# `.` children (`foo` counts `foo.bar`, not `foo-docs`). The taskwarrior CLI's
# `project:` filter is a prefix match and would also count `foo-docs`.
#
# When the final slug has 0 pending tasks, NEAREST_SLUGS lists up to 5 existing
# slugs as `slug:count`, comma-separated. Slugs similar to the basename or the
# remote name come first (equal after dropping separators, one containing the
# other, or a shared word of 3+ letters); the first NEAREST_SIMILAR entries are
# those. The rest are filled with the slugs holding the most pending tasks, so
# a checkout whose tasks live under an unrelated slug still sees it.
#
# Usage:
#   bash project-slug-check.sh [--project-dir DIR] [--project SLUG]
#
# Output: one `=== TASK STATUS PROJECT ===` section of KEY=VALUE lines.
# STATUS=WARN (exit 0) when the slug matched no pending task or the store could
# not be read; STATUS=ERROR (exit 1) on a usage error.

set -uo pipefail

section="TASK STATUS PROJECT"
proj_dir="$PWD"
flag_project=""

usage_error() {
  echo "=== ${section} ==="
  echo "STATUS=ERROR"
  echo "REASON=usage: $1"
  echo "ISSUE_COUNT=1"
  echo "ISSUES:"
  echo "  - SEVERITY=ERROR TYPE=usage MSG=$1"
  echo "=== END ${section} ==="
  exit 1
}

while [ $# -gt 0 ]; do
  case "$1" in
    --project-dir) [ $# -ge 2 ] || usage_error "--project-dir needs a value"; proj_dir="$2"; shift 2 ;;
    --project) [ $# -ge 2 ] || usage_error "--project needs a value"; flag_project="$2"; shift 2 ;;
    *) usage_error "unknown argument $1" ;;
  esac
done
[ -d "$proj_dir" ] || usage_error "project dir $proj_dir does not exist"
command -v jq >/dev/null 2>&1 || usage_error "jq is required"

# --- Candidates ---------------------------------------------------------------
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
shared_resolver="${script_dir}/../../../scripts/resolve-project.sh"
[ -f "$shared_resolver" ] || usage_error "shared resolver $shared_resolver not found"
ladder_args=(--project-dir "$proj_dir")
[ -n "$flag_project" ] && ladder_args+=(--project "$flag_project")
ladder=$(bash "$shared_resolver" "${ladder_args[@]}")
ladder_project=$(grep -m1 '^PROJECT=' <<<"$ladder" | cut -d= -f2-)
ladder_source=$(grep -m1 '^SOURCE=' <<<"$ladder" | cut -d= -f2-)

basename_slug=""
case "$ladder_source" in
  override) detection="flag" ;;
  git-toplevel) detection="basename"; basename_slug="$ladder_project" ;;
  cwd) detection="cwd"; basename_slug="$ladder_project" ;;
  *) usage_error "shared resolver returned SOURCE=${ladder_source}" ;;
esac
project="$ladder_project"

remote_name=""
remote_url=$(git -C "$proj_dir" remote get-url origin 2>/dev/null \
  || git -C "$proj_dir" remote -v 2>/dev/null | awk 'NR==1{print $2}')
if [ -n "${remote_url:-}" ]; then
  remote_name="${remote_url%.git}"
  remote_name="${remote_name##*/}"
  remote_name="${remote_name##*:}"
fi

# --- Store ----------------------------------------------------------------------
store_reachable=true
tasks_json=$(task rc.verbose=nothing status:pending export 2>/dev/null) || store_reachable=false
if [ "$store_reachable" = true ] && ! jq -e 'type == "array"' >/dev/null 2>&1 <<<"$tasks_json"; then
  store_reachable=false
fi
[ "$store_reachable" = true ] || tasks_json="[]"

count_of() { # count_of <slug> — pending tasks under the slug's hierarchy
  jq --arg p "$1" '[.[] | (.project // "") | select(. == $p or startswith($p + "."))] | length' \
    <<<"$tasks_json"
}

# --- Resolve ----------------------------------------------------------------------
pending=$(count_of "$project")

if [ "$detection" = "basename" ] && [ "$pending" -eq 0 ] \
   && [ -n "$remote_name" ] && [ "$remote_name" != "$basename_slug" ]; then
  remote_pending=$(count_of "$remote_name")
  if [ "$remote_pending" -gt 0 ]; then
    project="$remote_name"; detection="remote"; pending="$remote_pending"
  fi
fi

# --- Nearest slugs (only when the resolved slug holds nothing) ----------------------
nearest=""
nearest_similar=0
if [ "$pending" -eq 0 ]; then
  ranked=$(jq -r --arg p "$project" --arg b "$basename_slug" --arg r "$remote_name" '
    def norm: ascii_downcase | gsub("[-_. ]"; "");
    def toks: ascii_downcase | [splits("[-_. ]+")] | map(select(length >= 3));
    def score($s; $c):
      if ($s | norm) == ($c | norm) then 4
      elif (($s | norm | length) >= 3 and ($c | norm | length) >= 3
            and ((($s | norm) | contains($c | norm)) or (($c | norm) | contains($s | norm)))) then 3
      elif ((($s | toks) - (($s | toks) - ($c | toks))) | length) > 0 then 2
      else 0 end;
    ([$b, $r, $p] | map(select(length > 0)) | unique) as $cands
    | [ .[] | (.project // "") | select(. != "" and . != $p) ]
    | group_by(.) | map({slug: .[0], n: length})
    | map(. as $e | . + {score: ([$cands[] | score($e.slug; .)] | max // 0)})
    | sort_by(-.score, -.n, .slug) | .[0:5]
    | [ (map(select(.score > 0)) | length | tostring),
        (map((.slug | gsub("[\t\r\n,:]"; " ")) + ":" + (.n | tostring)) | join(",")) ]
    | join("\t")' <<<"$tasks_json")
  IFS=$'\t' read -r nearest_similar nearest <<<"$ranked"
fi

# --- Report -------------------------------------------------------------------------
issues=()
if [ "$store_reachable" = false ]; then
  issues+=("  - SEVERITY=WARN TYPE=store_unreadable MSG=task status:pending export failed or returned no JSON array")
fi
if [ "$store_reachable" = true ] && [ "$pending" -eq 0 ]; then
  issues+=("  - SEVERITY=WARN TYPE=slug_no_tasks MSG=project:${project} matched no pending task; rerun with --project=<slug> from NEAREST_SLUGS")
fi

echo "=== ${section} ==="
echo "PROJECT=${project}"
echo "DETECTION=${detection}"
echo "BASENAME_SLUG=${basename_slug}"
echo "REMOTE_NAME=${remote_name}"
echo "TASK_STORE_REACHABLE=${store_reachable}"
echo "PROJECT_PENDING=${pending}"
echo "NEAREST_SLUGS=${nearest}"
echo "NEAREST_SIMILAR=${nearest_similar:-0}"
if [ "${#issues[@]}" -eq 0 ]; then
  echo "STATUS=OK"
else
  first="${issues[0]}"
  first_type=$(sed -E 's/.*TYPE=([^ ]+).*/\1/' <<<"$first")
  first_msg=$(sed -E 's/.*MSG=//' <<<"$first")
  reason="${first_type}: ${first_msg}"
  reason="${reason:0:180}"
  [ "${#issues[@]}" -gt 1 ] && reason="${reason} (+$(( ${#issues[@]} - 1 )) more)"
  echo "STATUS=WARN"
  echo "REASON=${reason}"
fi
echo "ISSUE_COUNT=${#issues[@]}"
if [ "${#issues[@]}" -gt 0 ]; then
  echo "ISSUES:"
  printf '%s\n' "${issues[@]}"
fi
echo "=== END ${section} ==="
exit 0
