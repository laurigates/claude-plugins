#!/usr/bin/env bash
# Land named units of a finished implement-verify or repair-round run that have no
# PR: push each branch by SHA and open its PR. Dry run unless --apply is given.
#
# Usage:
#   land-held.sh <wf_run_id | output file | result.json> --units a,b
#       [--bodies DIR] [--label NAME]... [--assignee LOGIN] [--projects-dir DIR]
#       [--apply]
#
# The rows are the templates': unit, repo, root, base, branch, labels, status,
# verdicts, and fix.{head_sha, pr_title, pr_body, fixes_issues, refs_issues}. A
# repair-round row has a pr_title only when its unit was given the held row's `fix`.
#
# Per unit, in the order given:
#   1. refused unless its status is PASS, REPAIRED_PASS, HELD_PR_BODY or FIX_NEEDED
#      and it has a verdict that is not `reject`. Naming a FIX_NEEDED unit is the
#      caller's decision to land it with the defects its verifier listed.
#   2. skipped when any PR, in any state, already has its branch as head. The match
#      is by name, so a reused branch name is skipped too. A failed lookup is
#      `failed`, never "no PR".
#   3. refused when the branch tip is not fix.head_sha, or the last verdict was
#      given on another commit or names none.
#   4. PR body: DIR/<unit>.md exactly as written, else the drafted pr_body plus the
#      "Fixes #n" / "Refs #n" lines it lacks. With --bodies, a dry run writes that
#      draft to DIR/<unit>.md, ready to edit, and a copy to DIR/<unit>.md.draft. An
#      edited file is never overwritten; one that still equals its copy is not
#      edited, so a later run's draft replaces it. An edit of another run's draft is
#      refused. A unit whose last verdict lists a PR body defect is refused until its
#      file is edited.
#   5. --apply: `git push origin <sha>:refs/heads/<branch>` from the unit's own
#      clone (root), never forced, then `gh pr create` in its repo. A second run
#      finishes a unit whose push worked and whose PR did not open.
#
# Output follows .claude/rules/structured-script-output.md, with one line per unit:
#   UNIT=<id> ACTION=<would-open|needs-body|opened|skipped|refused|failed> ...
# Exit 0 on OK or WARN (needs-body in a dry run), 1 when a unit was refused or
# failed or the result could not be read, 2 on a usage error.
#
# Works with bash 3.2. Needs git, jq and gh. Reads the result through
# workflow-scale-budget/scripts/lib/workflow-runs.sh in this plugin.
set -uo pipefail
# An inherited GIT_DIR (set in a git hook) would override `git -C`.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091  # not followed when the hook lints this file alone
. "$script_dir/../../workflow-scale-budget/scripts/lib/workflow-runs.sh" || exit 1

usage() {
  echo "usage: land-held.sh <wf_run_id | output file | result.json> --units a,b [--bodies DIR] [--label NAME]... [--assignee LOGIN] [--projects-dir DIR] [--apply]" >&2
  exit 2
}

target=""
units=""
bodies_dir=""
assignee="@me"
labels=()
apply=false
projects_dir="$(workflow_projects_dir)"
while [ $# -gt 0 ]; do
  case "$1" in
    --apply) apply=true; shift; continue ;;
    --units | --bodies | --label | --assignee | --projects-dir)
      if [ $# -lt 2 ] || [ -z "$2" ]; then usage; fi ;;
    -*) usage ;;
    *) [ -z "$target" ] || usage; target="$1"; shift; continue ;;
  esac
  case "$1" in
    --units) units="$2" ;;
    --bodies) bodies_dir="$2" ;;
    --label) labels+=("$2") ;;
    --assignee) assignee="$2" ;;
    --projects-dir) projects_dir="$2" ;;
  esac
  shift 2
done
if [ -z "$target" ] || [ -z "${units//[[:space:],]/}" ]; then usage; fi
for tool in git jq gh; do
  command -v "$tool" >/dev/null 2>&1 || { echo "land-held: $tool is required" >&2; exit 1; }
done

tmp_dir=$(mktemp -d) || exit 1
[ -n "$tmp_dir" ] || exit 1
trap 'rm -rf "$tmp_dir"' EXIT

one_line() { printf '%s' "$1" | tr -s '[:space:]' ' ' | cut -c1-300; }

issue_rows=()
status_word=OK
first_warn=""
first_error=""
n_error=0
n_warn=0
add_issue() { # SEVERITY TYPE MSG
  local msg
  msg="$2: $(one_line "$3")"
  issue_rows+=("  - SEVERITY=$1 TYPE=$2 MSG=${msg#"$2: "}")
  if [ "$1" = ERROR ]; then
    status_word=ERROR
    n_error=$((n_error + 1))
    [ -n "$first_error" ] || first_error="$msg"
  else
    [ "$status_word" = ERROR ] || status_word=WARN
    n_warn=$((n_warn + 1))
    [ -n "$first_warn" ] || first_warn="$msg"
  fi
}

finish() {
  local reason total=$((n_error + n_warn)) row
  echo "STATUS=$status_word"
  if [ "$status_word" != OK ]; then
    reason="${first_error:-$first_warn}"
    reason="${reason:0:180}"
    if [ "$total" -gt 1 ]; then reason="$reason (+$((total - 1)) more)"; fi
    echo "REASON=$reason"
  fi
  echo "ISSUE_COUNT=$total"
  if [ "$total" -gt 0 ]; then
    echo "ISSUES:"
    for row in "${issue_rows[@]}"; do echo "$row"; done
  fi
  echo "=== END LAND HELD UNITS ==="
  [ "$status_word" != ERROR ]
  exit
}

echo "=== LAND HELD UNITS ==="
if [ "$apply" = true ]; then echo "MODE=apply"; else echo "MODE=dry-run"; fi

# The result: a file as given, or the summary of the run id.
source_file="$target"
if [ ! -f "$target" ]; then
  find_run_dirs "$projects_dir" "$target"
  if [ "${#RUN_DIRS[@]}" -ne 1 ]; then
    add_issue ERROR run_not_found "$target is not a file, and ${#RUN_DIRS[@]} runs match it under $projects_dir"
    finish
  fi
  source_file=$(run_summary_file "${RUN_DIRS[0]}")
  if [ ! -f "$source_file" ]; then
    add_issue ERROR run_not_finished "$target has no result yet"
    finish
  fi
fi
result_json="$tmp_dir/result.json"
if ! write_result "$source_file" "$result_json"; then
  add_issue ERROR "$RESULT_ERROR" "$RESULT_ERROR_MSG"
  finish
fi

# Set per unit by land_unit, printed by say.
repo=""; branch=""; head=""; row_status=""; verdict=""; body=""; pr_url=""
say() { # UNIT ACTION [DETAIL]
  local detail
  detail=$(one_line "${3:-}")
  echo "UNIT=$1 ACTION=$2 ROW_STATUS=${row_status:--} VERDICT=${verdict:--} REPO=${repo:--} BRANCH=${branch:--} HEAD=${head:0:12} BODY=${body:--} PR=${pr_url:--}${detail:+ DETAIL=$detail}"
  case "$2" in
    refused | failed) add_issue ERROR "unit_$2" "$1: $detail" ;;
    needs-body) add_issue WARN needs_body "$1: $detail" ;;
  esac
}

get() { jq -r "$2" <<<"$1"; }

# The drafted body plus a line for every issue it does not already name.
# shellcheck disable=SC2016  # jq variables, not shell
DRAFT_JQ='
  (.fix.pr_body // "" | sub("\\s+$"; "")) as $b
  | [ ((.fix.fixes_issues // [])[] | tostring | . as $n
        | select($b | test("\\b(close[sd]?|fix(e[sd])?|resolve[sd]?):?\\s+([\\w.-]+/[\\w.-]+)?#\($n)\\b"; "i") | not)
        | "Fixes #\($n)"),
      ((.fix.refs_issues // [])[] | tostring | . as $n
        | select($b | test("#\($n)\\b") | not) | "Refs #\($n)") ] as $refs
  | if ($refs | length) > 0 then "\($b)\n\n\($refs | join("\n"))" else $b end'

# Matches the template: a defect whose `where` starts with the PR body.
# shellcheck disable=SC2016
BODY_DEFECT_JQ='
  .status == "HELD_PR_BODY"
  or any((last_verdict | .new_defects // [])[]; .where // "" | tostring
         | test("^\\s*(pr[ _-]?body|pr description|pull request (body|description))\\b"; "i"))'

# commit_of ROOT SHA — the full id. A branch name is not a SHA: it would always
# match the branch's own tip.
commit_of() {
  [[ $2 =~ ^[0-9a-fA-F]{7,64}$ ]] && git -C "$1" rev-parse --verify --quiet "$2^{commit}"
}

land_unit() { # UNIT
  local unit="$1" row n root base title sha want verified prs pr draft_file body_file held out label lacks edited
  repo=""; branch=""; head=""; row_status=""; verdict=""; body=""; pr_url=""

  row=$(jq -c --arg u "$unit" "$WORKFLOW_RESULT_JQ"' [result_rows[] | select(. != null and (.unit // .id // .key | tostring) == $u)]' "$result_json")
  n=$(get "$row" length)
  if [ "$n" != 1 ]; then
    say "$unit" refused "$([ "$n" = 0 ] && echo "not in the result" || echo "$n rows have this name")"
    return
  fi
  row=$(get "$row" '.[0] | tojson')
  row_status=$(get "$row" '.status // ""')
  verdict=$(get "$row" "$WORKFLOW_RESULT_JQ"' last_verdict.verdict // ""')
  repo=$(get "$row" '.repo // ""')
  root=$(get "$row" '.root // ""')
  base=$(get "$row" '.base // "origin/main"')
  branch=$(get "$row" '.branch // ""')
  sha=$(get "$row" '.fix.head_sha // ""')
  title=$(get "$row" '.fix.pr_title // "" | gsub("\\s+"; " ")')
  head="$sha"

  case "$row_status" in
    PASS | REPAIRED_PASS | HELD_PR_BODY | FIX_NEEDED) ;;
    *) say "$unit" refused "status ${row_status:-missing} is never landed"; return ;;
  esac
  case "$verdict" in
    "") say "$unit" refused "no verdict: nobody verified it"; return ;;
    reject) say "$unit" refused "its verdict is reject"; return ;;
  esac
  lacks=$(get "$row" '[(select(.repo // "" | . == "") | "repo"), (select(.root // "" | . == "") | "root"),
    (select(.fix.head_sha // "" | . == "") | "fix.head_sha"), (select(.fix.pr_title // "" | . == "") | "fix.pr_title")] | join(", ")')
  if [ -n "$lacks" ]; then
    say "$unit" refused "the row lacks $lacks"; return
  fi
  if ! git check-ref-format --branch "$branch" >/dev/null 2>&1; then
    say "$unit" refused "not a branch name"; return
  fi

  if ! prs=$(gh pr list -R "$repo" --head "$branch" --state all --json number,state,url 2>"$tmp_dir/err") \
    || ! pr=$(jq -r 'sort_by(.state != "OPEN") | .[0] // empty | "\(.url) #\(.number) \(.state)"' <<<"$prs" 2>/dev/null); then
    say "$unit" failed "could not read its PRs: $(cat "$tmp_dir/err")"; return
  fi
  if [ -n "$pr" ]; then
    pr_url="${pr%% *}"
    say "$unit" skipped "the branch already has PR ${pr#* }"; return
  fi

  if ! want=$(commit_of "$root" "$sha"); then
    say "$unit" refused "$sha is not a commit in $root"; return
  fi
  head="$want"
  out=$(git -C "$root" rev-parse --verify --quiet "refs/heads/$branch")
  if [ "$out" != "$want" ]; then
    say "$unit" refused "head moved: $branch is at ${out:-no commit}, the run left it at $want"; return
  fi
  verified=$(get "$row" "$WORKFLOW_RESULT_JQ"' last_verdict.head_sha // ""')
  if ! out=$(commit_of "$root" "$verified"); then
    say "$unit" refused "its verdict names no commit in $root (head_sha: ${verified:-missing}), so nothing shows this head was checked"; return
  fi
  if [ "$out" != "$want" ]; then
    say "$unit" refused "its verifier verified $out, not this head"; return
  fi

  held=$(get "$row" "$WORKFLOW_RESULT_JQ $BODY_DEFECT_JQ")
  draft_file="$tmp_dir/draft.md"
  get "$row" "$DRAFT_JQ" > "$draft_file"
  body_file="$draft_file"
  body=drafted
  edited=false
  if [ -n "$bodies_dir" ]; then
    out="$bodies_dir/$(printf '%s' "$unit" | tr -c 'A-Za-z0-9._-' '-').md"
    if [ -e "$out" ] && ! cmp -s "$out" "$draft_file" && ! cmp -s "$out" "$out.draft"; then
      edited=true
    elif [ "$apply" = false ] && ! { mkdir -p "$bodies_dir" && cp "$draft_file" "$out" && cp "$draft_file" "$out.draft"; }; then
      say "$unit" failed "could not write $out"; return
    fi
    if [ "$edited" = true ] || [ "$apply" = false ]; then body_file="$out"; body="$out"; fi
    if [ "$edited" = true ] && [ -e "$out.draft" ] && ! cmp -s "$out.draft" "$draft_file"; then
      say "$unit" "$([ "$apply" = true ] && echo refused || echo needs-body)" "it was edited from another draft: delete $out to start from this run's draft, or $out.draft to use the edit as it is"
      return
    fi
  fi
  if ! grep -q '[^[:space:]]' "$body_file"; then
    say "$unit" refused "its PR body is empty"; return
  fi
  if [ "$held" = true ] && [ "$edited" = false ]; then
    if [ "$apply" = true ]; then
      say "$unit" refused "held over its PR body, and the body is not edited"
    else
      say "$unit" needs-body "held over its PR body: $([ -n "$bodies_dir" ] && echo "edit $body_file" || echo "pass --bodies DIR to get the draft to edit")"
    fi
    return
  fi

  if [ "$apply" = false ]; then
    say "$unit" would-open "$title"; return
  fi
  if ! out=$(git -C "$root" push origin "$want:refs/heads/$branch" 2>&1 </dev/null); then
    say "$unit" failed "push: $out"; return
  fi
  set -- pr create -R "$repo" --base "${base#origin/}" --head "$branch" --title "$title" --body-file "$body_file" --assignee "$assignee"
  while IFS= read -r label; do
    if [ -n "$label" ]; then set -- "$@" -l "$label"; fi
  done <<<"$(get "$row" '(.labels // [])[]')
$(printf '%s\n' ${labels[@]+"${labels[@]}"})"
  if ! out=$(gh "$@" 2>&1 </dev/null); then
    say "$unit" failed "pushed, but gh pr create failed: $out"; return
  fi
  pr_url=$(grep -oE 'https://[^[:space:]]+' <<<"$out" | tail -n 1)
  say "$unit" opened
}

while IFS= read -r unit; do
  if [ -n "$unit" ]; then land_unit "$unit"; fi
done <<<"$(printf '%s' "$units" | tr ',' '\n' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"
finish
