#!/usr/bin/env bash
# merge-chain.sh — merge an ordered list of PRs one at a time, deterministically.
#
# Usage:
#   merge-chain.sh --repo OWNER/REPO --prs 219,220,227 --review-ts 2026-10-27T08:00:00Z \
#                  [--method squash|merge|rebase] [--timeout SECONDS] [--fetch-dir PATH] \
#                  [--include-bot-deps] [--rerun-refused N] \
#                  [--advisory-check NAME]... [--no-update-branch]
#
#   --repo       Repository the PRs belong to. Every gh call passes -R, which
#                also stops `gh pr merge --delete-branch` from touching a local
#                checkout.
#   --prs        Merge order, comma-separated. A leading '#' is accepted.
#   --review-ts  UTC time verification ended (YYYY-MM-DDTHH:MM:SSZ). Any
#                commit newer than this is unreviewed (the §6 guard), except a
#                merge commit GitHub made itself through update-branch: two or
#                more parents AND committer email noreply@github.com, both read
#                from GitHub. The subject line is not consulted, and a merge
#                commit anyone else made (a conflict agent merging main into the
#                branch) is unreviewed like any other commit. A value more
#                than 60 s after the current UTC time is a usage error: it
#                would count commits pushed during the run as reviewed.
#   --method     Merge method for every PR. Without it, each PR takes the
#                METHOD= that plugins/git-plugin/scripts/pr-merge-method.py prints for
#                it after update-branch (a branch with a merge commit squashes),
#                because the check-pr-merge-method hook cannot see inside this
#                script either.
#   --timeout    Per-PR wall-clock budget for CI to settle (default 1800).
#   --fetch-dir  A clone to `git fetch origin` after each merge.
#   --include-bot-deps
#                Merge listed Renovate PRs too, which are skipped otherwise. One
#                dependency PR (Renovate or Dependabot) that ends CONFLICT, CI_RED
#                or GUARD_LATE_COMMIT is then left open and the chain goes on,
#                because no later PR depends on it. A listed PR stacked on its
#                branch is skipped (base_left_open): merging would push into the
#                branch left open. Every other check stays.
#   --rerun-refused N
#                Re-run REFUSED jobs, at most N times per PR (default 0), with
#                `gh run rerun <run> --failed`, once nothing else is pending.
#   --advisory-check NAME
#                A check whose verdict does not count, by its exact name (the
#                context name for a commit status); repeatable. While it is red
#                or pending it is neither CI_RED nor waited for, and it does not
#                make UNSTABLE a stop. UNSTABLE still stops when any run of
#                another check on the head is red, even one a newer run of the
#                same name replaced. While no other check has registered, a
#                pending one is waited for. GitHub is asked whether the check is
#                required for this PR; one that is, or that cannot be shown not
#                to be, blocks as if the flag were absent.
#   --no-update-branch
#                Do not run update-branch first, for PRs whose combined tree was
#                already tested. A PR that GitHub reports BEHIND is updated all the
#                same, because its base requires up-to-date branches.
#   MERGE_CHAIN_POLL_SECONDS  CI poll interval (default 20).
#   MERGE_CHAIN_METHOD_CMD    Replaces pr-merge-method.py (tests use a stub).
#
# Per PR, in order: read state and author; `gh pr update-branch` (see
# --no-update-branch); unless gh said
# the branch was already up-to-date, ignore reads that still show the pre-update
# head (its checks are not the merging head's); wait until
# every check on the head completes and two consecutive reads agree; read
# mergeStateStatus; refuse any commit newer than --review-ts other than a
# GitHub-made update-branch merge, and a head that moved after CI settled; resolve the merge method; merge
# with `--match-head-commit <full 40-char SHA>` (GitHub rejects a short SHA with
# "Could not coerce value to GitObjectID"); read the state back.
#
# Output: one `=== PR <n> ===` section per PR processed, whose STATUS= is
#   MERGED | SKIPPED | CONFLICT | CI_RED | REFUSED | GUARD_LATE_COMMIT | DENIED | ERROR
# then a `=== MERGE CHAIN ===` summary in the structured-script-output contract
# (STATUS=OK|WARN|ERROR, REASON=, ISSUE_COUNT=, ISSUES:), with REMAINING= naming
# the PRs still to merge, stopped PR first. SKIPPED continues the chain; every
# other non-MERGED status stops it, because later PRs may depend on that one.
# With --include-bot-deps the summary adds LEFT_OPEN=, the dependency PRs that
# did not merge while the chain went on; they roll up to WARN.
# A PR with auto-merge enabled that GitHub merges during the CI wait is MERGED
# with REASON=auto-merge: …; the §6 guard never ran on it. A PR merged during
# the wait without auto-merge (by someone else) is SKIPPED, which rolls up to WARN.
# REFUSED means every failed check is an Actions job that ran zero steps (a
# billing or budget block, no runner), so it says nothing about the PR. One failed
# check that did run, or whose job cannot be read, makes the PR CI_RED. REFUSED
# always stops the chain, because the block usually covers the whole account.
# RERUNS= counts the re-runs a PR got. ADVISORY= names the checks that
# --advisory-check left out of the judgement, each with its state, and
# ADVISORY_BLOCKING= the ones it could not leave out, each with the reason.
# ERROR is the fail-closed catch-all: a read that failed, an unexpected state,
# or an unclassified merge error. An unreadable result never means "clean".
#
# Authorship: the PreToolUse external-pr-merge-guard hook reads --repo/--prs
# from the command and checks every listed PR before this script runs. The
# script applies the same rule again as a second layer
# (git-plugin:external-pr-trust): merge only PRs authored by the authenticated
# user or a bot. Any other author, or one whose login
# cannot be read, is skipped; an unreadable self login stops the run before any
# PR is touched. Release-please PRs are skipped, and Renovate PRs without
# --include-bot-deps; they have their own merge flows.
#
# Upstream PRs: when --repo is a fork, a PR whose base branch is not the default
# branch and is the head of an open PR in the fork's parent is skipped
# (base_is_upstream_pr_head), because merging it pushes into that upstream PR
# (#3445). An unreadable repository or parent PR list is ERROR.
#
# Cloud sessions: before any PR, one `gh api graphql` probe. When a Claude Code
# cloud session's proxy refuses it (its "GraphQL is not available" message, or
# an HTTP 403 under CLAUDE_CODE_REMOTE=true), no PR is read: the summary is
# STATUS=ERROR with TYPE=CLOUD_RESTRICTED, REMAINING= is every PR, and REASON=
# points at references/merge-shepherd.md#no-gh-cloud-session, the MCP route.
#
# Exit: 0 when STATUS is OK or WARN, 1 on ERROR, 2 on a usage error.

set -uo pipefail

MC_REPO=""
MC_PRS=""
MC_REVIEW_TS=""
MC_METHOD=""
MC_METHOD_CMD="${MERGE_CHAIN_METHOD_CMD:-$(dirname "$0")/../../../scripts/pr-merge-method.py}"
MC_TIMEOUT=1800
MC_FETCH_DIR=""
MC_BOT_DEPS=false
MC_RERUN_MAX=0
MC_ADVISORY=()
MC_NO_UPDATE=false
MC_POLL="${MERGE_CHAIN_POLL_SECONDS:-20}"
MC_MIN_EMPTY_POLLS=3   # reads with zero checks before "this repo has no CI"
MC_MAX_UPDATES=3       # BEHIND again after CI settled: re-update at most this often

PERMISSION_RE='HTTP 40[13]|[Pp]ermission|not authori[sz]ed|[Rr]esource not accessible|must have (admin|write|push)|[Dd]enied'
HEAD_MOVED_RE='[Hh]ead branch was modified|[Hh]ead (commit|sha)|expected head|match-head'

usage_error() {
  echo "=== MERGE CHAIN ==="
  echo "STATUS=ERROR"
  echo "REASON=usage: $1"
  echo "ISSUE_COUNT=1"
  echo "ISSUES:"
  echo "  - SEVERITY=ERROR TYPE=usage MSG=$1"
  echo "=== END MERGE CHAIN ==="
  exit 2
}

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) sed -n '2,/^# Exit:/p' "$0"; exit 0 ;;
    --include-bot-deps) MC_BOT_DEPS=true; shift; continue ;;
    --no-update-branch) MC_NO_UPDATE=true; shift; continue ;;
    --repo|--prs|--review-ts|--method|--timeout|--fetch-dir|--rerun-refused|--advisory-check)
      [ $# -ge 2 ] || usage_error "$1 needs a value" ;;
    *) usage_error "unknown argument $1" ;;
  esac
  case "$1" in
    --repo) MC_REPO="$2" ;;
    --prs) MC_PRS="$2" ;;
    --review-ts) MC_REVIEW_TS="$2" ;;
    --method) MC_METHOD="$2" ;;
    --timeout) MC_TIMEOUT="$2" ;;
    --fetch-dir) MC_FETCH_DIR="$2" ;;
    --rerun-refused) MC_RERUN_MAX="$2" ;;
    --advisory-check)
      [ -n "$2" ] || usage_error "--advisory-check needs a check name"
      MC_ADVISORY+=("$2") ;;
  esac
  shift 2
done

[[ "$MC_REPO" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || usage_error "--repo OWNER/REPO is required"
[[ "$MC_REVIEW_TS" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]] ||
  usage_error "--review-ts must be a UTC timestamp like 2026-10-27T08:00:00Z"
# A future --review-ts would count commits pushed during the run as reviewed,
# turning the §6 guard off. Same fixed-width UTC format, so a string compare
# orders it, as the guard's own jq compare does. 60 s of clock skew is allowed.
mc_now_epoch=$(date -u +%s)
mc_ts_fmt='+%Y-%m-%dT%H:%M:%SZ'
mc_now=$(date -u -d "@$mc_now_epoch" "$mc_ts_fmt" 2>/dev/null || date -u -r "$mc_now_epoch" "$mc_ts_fmt")
mc_ts_limit=$(date -u -d "@$((mc_now_epoch + 60))" "$mc_ts_fmt" 2>/dev/null ||
  date -u -r "$((mc_now_epoch + 60))" "$mc_ts_fmt")
[[ "$mc_ts_limit" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$ ]] ||
  usage_error "cannot read the current UTC time to check --review-ts"
[[ "$MC_REVIEW_TS" > "$mc_ts_limit" ]] &&
  usage_error "--review-ts $MC_REVIEW_TS is in the future (current UTC time is $mc_now); pass the time verification ended"
[ -z "$MC_METHOD" ] || [[ "$MC_METHOD" =~ ^(squash|merge|rebase)$ ]] ||
  usage_error "--method must be squash, merge or rebase"
[[ "$MC_TIMEOUT" =~ ^[0-9]+$ ]] || usage_error "--timeout must be a whole number of seconds"
[[ "$MC_RERUN_MAX" =~ ^[0-9]+$ ]] || usage_error "--rerun-refused must be a whole number"
[[ "$MC_POLL" =~ ^[0-9]+$ ]] || usage_error "MERGE_CHAIN_POLL_SECONDS must be a whole number"

MC_PR_LIST=()
mc_raw=()
[ -n "${MC_PRS// /}" ] && IFS=',' read -r -a mc_raw <<<"${MC_PRS// /}"
for mc_p in ${mc_raw[@]+"${mc_raw[@]}"}; do
  mc_p="${mc_p#\#}"
  [ -z "$mc_p" ] && continue
  [[ "$mc_p" =~ ^[0-9]+$ ]] || usage_error "--prs entry '$mc_p' is not a PR number"
  MC_PR_LIST+=("$mc_p")
done
[ "${#MC_PR_LIST[@]}" -gt 0 ] || usage_error "--prs needs at least one PR number"
command -v jq >/dev/null 2>&1 || usage_error "jq is required"
command -v gh >/dev/null 2>&1 || usage_error "gh is required"
MC_ADVISORY_JSON='[]'
[ "${#MC_ADVISORY[@]}" -eq 0 ] || MC_ADVISORY_JSON=$(printf '%s\n' "${MC_ADVISORY[@]}" | jq -Rnc '[inputs]') ||
  usage_error "--advisory-check names could not be encoded"
[ -n "$MC_METHOD" ] || [ -x "$MC_METHOD_CMD" ] ||
  usage_error "pass --method, or make $MC_METHOD_CMD available to choose it per PR"

oneline() { tr '\n\r' '  ' | tr -s ' ' | sed 's/^ *//; s/ *$//' | cut -c1-160; }

# Per-PR result, set by process_pr.
PR_STATUS=""
PR_REASON=""
PR_HEAD=""
PR_MERGE_COMMIT=""
MC_SETTLED_HEAD=""
MC_AUTO_MERGE=""
MC_IS_DEP=false
MC_RERUNS=0         # --rerun-refused re-runs spent on this PR
MC_RERUN_JOBS=" "   # job ids already re-run; their old entries are not judged

# The §6 guard's read. GraphQL, because `gh pr view --json commits` carries no
# parent count. The exemption needs both the parent count and the committer:
# update-branch merges are committed by GitHub (noreply@github.com), while a
# merge a person or agent pushes carries their own committer, and its conflict
# resolution is new code.
# shellcheck disable=SC2016  # $owner etc. are GraphQL variables, not shell
GUARD_QUERY='query($owner: String!, $name: String!, $number: Int!) {
  repository(owner: $owner, name: $name) { pullRequest(number: $number) {
    headRefOid
    commits(last: 100) { totalCount
      nodes { commit { oid committedDate messageHeadline parents { totalCount } committer { email } } } }
  } } }'

# Whether each check on the PR's head is required for this PR, by rulesets and by
# branch protection alike. The same field backs `gh pr checks --required`.
# shellcheck disable=SC2016  # GraphQL variables, not shell
REQUIRED_QUERY='query($owner: String!, $name: String!, $number: Int!) {
  repository(owner: $owner, name: $name) { pullRequest(number: $number) {
    commits(last: 1) { nodes { commit { oid statusCheckRollup { contexts(first: 100) {
      pageInfo { hasNextPage }
      nodes {
        ... on CheckRun { name isRequired(pullRequestNumber: $number) }
        ... on StatusContext { context isRequired(pullRequestNumber: $number) }
      } } } } } }
  } } }'

result() { PR_STATUS="$1"; PR_REASON="${2:-}"; }

view() { gh pr view "$1" -R "$MC_REPO" --json "$2" 2>/dev/null; }

# Repository metadata, read once per run: the default branch, and the fork
# parent (empty when --repo is not a fork). Returns 1 when it cannot be read.
MC_DEFAULT_BRANCH=""
MC_PARENT=""
repo_meta() {
  [ -n "$MC_DEFAULT_BRANCH" ] && return 0
  local j
  j=$(gh api "repos/$MC_REPO" 2>/dev/null) || return 1
  MC_DEFAULT_BRANCH=$(jq -r '.default_branch // ""' <<<"$j") || return 1
  MC_PARENT=$(jq -r 'if .fork then (.parent.full_name // "") else "" end' <<<"$j") || return 1
  [ -n "$MC_DEFAULT_BRANCH" ]
}

# split_advisory <pr> <head> <checks JSON>: apply --advisory-check. Sets MC_CHECKS
# to the checks JSON without the red and pending checks the flag names, and
# MC_IGNORED to those (MC_IGNORED_NAMES as a JSON list, MC_IGNORED_PENDING how many
# have not completed). A named check stays in, listed in MC_HELD, unless every
# entry of that name on this head reads isRequired == false: a failed read, a
# null, another head or a list cut at 100 entries proves nothing. Returns 1 when the
# checks JSON cannot be evaluated.
split_advisory() {
  local open req="" split
  MC_CHECKS="$3" MC_IGNORED="" MC_IGNORED_NAMES='[]' MC_IGNORED_PENDING=0 MC_HELD=""
  [ "$MC_ADVISORY_JSON" != "[]" ] || return 0
  open=$(jq -c --argjson names "$MC_ADVISORY_JSON" '[.statusCheckRollup[]
      | {name: (.name // .context), status, conclusion: (.conclusion // ""), state}
      | select(.name as $n | $names | index([$n]))
      | (if .status then (if .status == "COMPLETED" then .conclusion else .status end) else .state end) as $s
      | select($s | IN("SUCCESS", "NEUTRAL", "SKIPPED") | not)
      | {name, label: "\(.name) (\($s // ""))",
         pending: (if .status then .status != "COMPLETED" else (.state | IN("PENDING", "EXPECTED")) end)}]' <<<"$3") || return 1
  [ "$open" != "[]" ] || return 0
  req=$(gh api graphql -f query="$REQUIRED_QUERY" -F owner="${MC_REPO%%/*}" -F name="${MC_REPO#*/}" \
          -F number="$1" 2>/dev/null) &&
    req=$(jq -c --arg h "$2" '[.data.repository.pullRequest.commits.nodes[0].commit | select(.oid == $h)
      | .statusCheckRollup.contexts | select(.pageInfo.hasNextPage == false)
      | .nodes[] | {name: (.name // .context), isRequired}]' <<<"$req" 2>/dev/null) || req=""
  split=$(jq -c --argjson open "$open" --argjson req "${req:-[]}" '
      [$open[] | .name as $n | [$req[] | select(.name == $n) | .isRequired] as $r
        | .why = (if any($r[]; . == true) then "required"
                  elif ($r | length) > 0 and all($r[]; . == false) then ""
                  else "whether it is required could not be determined" end)] as $o
      | [$o[] | select(.why == "") | .name] as $drop
      | {ignored: ([$o[] | select(.why == "") | .label] | join(", ")),
         names: $drop, pending: ([$o[] | select(.why == "" and .pending)] | length),
         held: ([$o[] | select(.why != "") | "\(.label): \(.why)"] | join(", ")),
         checks: (.statusCheckRollup |= map(select((.name // .context) as $n | $drop | index([$n]) | not)))}' <<<"$3") || return 1
  MC_CHECKS=$(jq -c .checks <<<"$split")
  MC_IGNORED=$(jq -r .ignored <<<"$split")
  MC_IGNORED_NAMES=$(jq -c .names <<<"$split")
  MC_IGNORED_PENDING=$(jq -r .pending <<<"$split")
  MC_HELD=$(jq -r .held <<<"$split")
}

# other_red: print the red entries of MC_ROLLUP, the rollup with every run still in
# it, that --advisory-check does not ignore. wait_for_ci keeps one run per (workflow,
# name), but a push run and a pull_request run of one workflow share that key, so
# the red one can be hidden and still be what makes GitHub report UNSTABLE. The
# rollup does not name the event, so every such entry counts, a run superseded
# within one event too: that costs a stop, never a merge over a red check. Only the
# old entries of jobs this script re-ran are known to be superseded.
other_red() {
  jq -r --argjson names "$MC_IGNORED_NAMES" --arg rerun "$MC_RERUN_JOBS" '[.statusCheckRollup // [] | .[]
      | (.name // .context // "?") as $n
      | select($names | index([$n]) | not)
      | (([(.detailsUrl // "") | capture("/actions/runs/[0-9]+/job/(?<job>[0-9]+)")] | .[0].job) // "-") as $job
      | select($rerun | contains(" \($job) ") | not)
      | (if .status then (if .status == "COMPLETED" then (.conclusion // "") else .status end) else .state end) as $s
      | select($s | IN("SUCCESS", "NEUTRAL", "SKIPPED") | not)
      | "\($n) (\($s // ""))"] | unique | join(", ")' <<<"$MC_ROLLUP"
}

# job_never_ran <job id>: the Actions job completed with zero steps. A job that
# cannot be read, or has no steps list, is not proven refused.
job_never_ran() {
  local j
  j=$(gh api "repos/$MC_REPO/actions/jobs/$1" 2>/dev/null </dev/null) || return 1
  jq -e '.status == "completed" and (.steps | type == "array" and length == 0)' <<<"$j" >/dev/null 2>&1
}

# Sort failed checks (rows of run, job, name; "-" when not an Actions job) into
# MC_RED and MC_REFUSED (names), MC_REFUSED_RUNS and MC_REFUSED_JOBS (ids), and
# MC_RERUNNING, the entries of jobs already re-run that GitHub still lists.
classify_failed() {
  local run job cname
  MC_RED="" MC_REFUSED="" MC_REFUSED_RUNS=" " MC_REFUSED_JOBS="" MC_RERUNNING=0
  while IFS=$'\t' read -r run job cname; do
    [ -n "$run" ] || continue
    if [[ "$job" != "-" && "$MC_RERUN_JOBS" == *" $job "* ]]; then
      MC_RERUNNING=$((MC_RERUNNING + 1))
    elif [ "$job" != "-" ] && job_never_ran "$job"; then
      MC_REFUSED="${MC_REFUSED:+$MC_REFUSED, }$cname"
      MC_REFUSED_JOBS="$MC_REFUSED_JOBS$job "
      [[ "$MC_REFUSED_RUNS" == *" $run "* ]] || MC_REFUSED_RUNS="$MC_REFUSED_RUNS$run "
    else
      MC_RED="${MC_RED:+$MC_RED, }$cname"
    fi
  done <<<"$1"
}

# rerun_refused: re-run the refused jobs, one call per run (a second call on the
# same run is an error). --failed re-runs only that run's failed jobs, all of
# which are refused here. Returns 1 with result() set when gh refuses.
rerun_refused() {
  local run out runs jobs
  read -r -a runs <<<"$MC_REFUSED_RUNS"
  read -r -a jobs <<<"$MC_REFUSED_JOBS"
  for run in "${runs[@]}"; do
    out=$(gh run rerun "$run" -R "$MC_REPO" --failed 2>&1) ||
      { result REFUSED "rerun_failed: run $run: $(oneline <<<"$out")"; return 1; }
  done
  MC_RERUNS=$((MC_RERUNS + 1))
  MC_RERUN_JOBS="$MC_RERUN_JOBS${jobs[*]} "
}

# refused_reason: the refused checks, with the first job's annotation (GitHub's
# own words for the block) when it can be read.
refused_reason() {
  local note
  note=$(gh api "repos/$MC_REPO/check-runs/${MC_REFUSED_JOBS%% *}/annotations" 2>/dev/null |
    jq -r '.[0].message // ""' 2>/dev/null | oneline)
  echo "job_never_ran: $MC_REFUSED (zero steps)${note:+: $note}"
}

# 6. After a merge, refresh the local clone for whoever resolves the next conflict.
refresh_clone() {
  [ -n "$MC_FETCH_DIR" ] || return 0
  if git -C "$MC_FETCH_DIR" fetch -q origin >/dev/null 2>&1; then MC_FETCH=ok; else MC_FETCH=failed; fi
}

# Wait until the PR's checks have all completed on a stable head. Sets
# PR_HEAD to every head it reads, so a stop reports the head it inspected, and
# MC_SETTLED_HEAD and MC_MS (mergeStateStatus) on success; calls result() and returns 1
# when the PR must stop here. $2, when set, is the pre-update head: update-branch
# reported an update, so a read still showing that head carries the OLD head's
# checks and is not judged at all (#3421).
wait_for_ci() {
  local n="$1" stale="${2:-}" deadline polls=0 prev="" j state head ms total pending failed sig
  MC_RERUNNING=0
  deadline=$((SECONDS + MC_TIMEOUT))
  while :; do
    polls=$((polls + 1))
    j=$(view "$n" state,headRefOid,mergeStateStatus,statusCheckRollup,mergeCommit) ||
      { result ERROR "read_failed: gh pr view (checks) failed"; return 1; }
    state=$(jq -r '.state // ""' <<<"$j") || { result ERROR "read_failed: unparseable checks JSON"; return 1; }
    if [ "$state" = "MERGED" ]; then
      # Auto-merge was on: GitHub merged it once update-branch's CI went green.
      # That is the intended outcome, but this script's §6 guard never ran.
      if [ "$MC_AUTO_MERGE" = "true" ]; then
        PR_MERGE_COMMIT=$(jq -r '.mergeCommit.oid // ""' <<<"$j")
        result MERGED "auto-merge: merged by GitHub auto-merge while waiting for CI; §6 guard not applied"
      else
        result SKIPPED "already_merged: merged while waiting for CI"
      fi
      return 1
    fi
    if [ "$state" != "OPEN" ]; then result SKIPPED "closed: state became $state while waiting for CI"; return 1; fi
    head=$(jq -r '.headRefOid // ""' <<<"$j")
    [ -n "$head" ] && PR_HEAD="$head"
    ms=$(jq -r '.mergeStateStatus // ""' <<<"$j")
    # GitHub has not caught up with update-branch yet: this rollup is the
    # pre-update head's, and a failure there (an infra flake, a fixed bug) says
    # nothing about the head that will merge. Do not count this read toward
    # settling or toward the empty-rollup wait either.
    if [ -n "$stale" ] && [ "$head" = "$stale" ]; then
      prev="" polls=0
      if [ "$SECONDS" -ge "$deadline" ]; then
        result ERROR "head_not_updated: update-branch reported an update, but the head is still ${stale:0:8} after ${MC_TIMEOUT}s"
        return 1
      fi
      sleep "$MC_POLL"
      continue
    fi
    MC_ROLLUP="$j"
    # The rollup lists every run of a check on the head, so a run cancelled by
    # workflow concurrency sits beside the run that superseded it. Judge
    # only the latest (other_red reads them all), so keep the latest CheckRun per (workflowName, name). A run
    # that has not completed sorts as newest; a completed run with no start time
    # (cancelled before it started) sorts as oldest; completedAt breaks a tie on
    # startedAt's one-second resolution. StatusContexts are already one per context.
    j=$(jq '.statusCheckRollup = ((.statusCheckRollup // []) as $r
          | [$r[] | select(type != "object" or .__typename != "CheckRun")]
          + ([$r[] | select(type == "object" and .__typename == "CheckRun")]
             | group_by([.workflowName // "", .name])
             | map(max_by(
                   ((.startedAt // "") | if startswith("0001-") then "" else . end) as $s
                   | ((.completedAt // "") | if startswith("0001-") then "" else . end) as $c
                   | if (.status // "COMPLETED") != "COMPLETED" then ["9999", ""] else [$s, $c] end))))' <<<"$j") ||
      { result ERROR "read_failed: could not evaluate superseded check runs"; return 1; }
    split_advisory "$n" "$head" "$j" ||
      { result ERROR "read_failed: could not evaluate the advisory checks"; return 1; }
    j="$MC_CHECKS"
    # CheckRun carries status/conclusion; StatusContext carries state.
    total=$(jq '[.statusCheckRollup // [] | .[]] | length' <<<"$j") || { result ERROR "read_failed: unparseable checks JSON"; return 1; }
    pending=$(jq '[.statusCheckRollup // [] | .[]
        | select(if .__typename == "StatusContext" or (has("state") and (has("status") | not))
                 then (.state == "PENDING" or .state == "EXPECTED")
                 else (.status != "COMPLETED") end)] | length' <<<"$j") ||
      { result ERROR "read_failed: could not evaluate pending status checks"; return 1; }
    # Only ignored checks have registered, and one is still pending: the others may
    # not have registered yet, so it is not "no CI" and holds the wait open.
    if [ "$total" -eq 0 ] && [ "$MC_IGNORED_PENDING" -gt 0 ]; then
      total="$MC_IGNORED_PENDING" pending="$MC_IGNORED_PENDING"
    fi
    # An allowlist: a completed run passes only on SUCCESS, NEUTRAL or SKIPPED, so
    # a null conclusion or one GitHub adds later reads red instead of green (#3771).
    failed=$(jq -r '[.statusCheckRollup // [] | .[]
        | select(if .__typename == "StatusContext" or (has("state") and (has("status") | not))
                 then (.state == "FAILURE" or .state == "ERROR")
                 else (.status == "COMPLETED" and ((.conclusion // "") as $c
                       | ["SUCCESS", "NEUTRAL", "SKIPPED"] | index($c) | not))
                 end)
        | (([(.detailsUrl // "") | capture("/actions/runs/(?<run>[0-9]+)/job/(?<job>[0-9]+)")] | .[0]) // {run: "-", job: "-"})
          + {name: (.name // .context // "?")}
        | [.run, .job, .name] | @tsv] | join("\n")' <<<"$j") ||
      { result ERROR "read_failed: could not evaluate failed status checks"; return 1; }
    classify_failed "$failed"
    if [ -n "$MC_RED" ]; then
      result CI_RED "check_failed: $MC_RED${MC_REFUSED:+ (never ran: $MC_REFUSED)}"; return 1
    fi
    if [ -n "$MC_REFUSED" ]; then
      if [ "$MC_RERUNS" -ge "$MC_RERUN_MAX" ]; then result REFUSED "$(refused_reason)"; return 1; fi
      if [ "$pending" -eq 0 ]; then
        rerun_refused || return 1
        MC_RERUNNING=1
      fi
      pending=$((pending + 1))
    fi
    pending=$((pending + MC_RERUNNING))
    if [ "$ms" = "DIRTY" ]; then result CONFLICT "dirty: mergeStateStatus=DIRTY, the branch conflicts with its base"; return 1; fi
    if [ "$pending" -eq 0 ] && [ "$ms" != "UNKNOWN" ] && { [ "$total" -gt 0 ] || [ "$polls" -ge "$MC_MIN_EMPTY_POLLS" ]; }; then
      sig="$head|$total|$ms"
      if [ "$sig" = "$prev" ]; then MC_SETTLED_HEAD="$head"; MC_MS="$ms"; return 0; fi
      prev="$sig"
    else
      prev=""
    fi
    if [ "$SECONDS" -ge "$deadline" ]; then
      if [ "$MC_RERUNNING" -gt 0 ]; then
        result REFUSED "rerun_not_started: the re-run jobs still show their old failed run after ${MC_TIMEOUT}s"
        return 1
      fi
      result CI_RED "ci_timeout: $pending of $total checks still pending after ${MC_TIMEOUT}s (mergeStateStatus=$ms)"
      return 1
    fi
    sleep "$MC_POLL"
  done
}

process_pr() {
  local n="$1" j state draft login is_bot head_ref out rc updates=0 late head mstate
  local missing method red pre_head stale_head base_ref up_head up_prs
  PR_STATUS="" PR_REASON="" PR_HEAD="" PR_MERGE_COMMIT="" MC_SETTLED_HEAD="" MC_AUTO_MERGE="" MC_IS_DEP=false
  MC_RERUNS=0 MC_RERUN_JOBS=" " MC_IGNORED="" MC_HELD=""

  # 1. State, author, and whether auto-merge is on.
  j=$(view "$n" state,isDraft,author,headRefName,headRefOid,baseRefName,autoMergeRequest) ||
    { result ERROR "read_failed: gh pr view $n failed"; return; }
  state=$(jq -r '.state // ""' <<<"$j") || { result ERROR "read_failed: unparseable PR JSON"; return; }
  MC_AUTO_MERGE=$(jq -r 'if .autoMergeRequest then "true" else "false" end' <<<"$j")
  draft=$(jq -r '.isDraft // false' <<<"$j")
  login=$(jq -r '.author.login // ""' <<<"$j")
  is_bot=$(jq -r '.author.is_bot // false' <<<"$j")
  head_ref=$(jq -r '.headRefName // ""' <<<"$j"); MC_HEAD_REF="$head_ref"
  base_ref=$(jq -r '.baseRefName // ""' <<<"$j")
  PR_HEAD=$(jq -r '.headRefOid // ""' <<<"$j")
  case "$state" in
    MERGED) result SKIPPED "already_merged: nothing to do"; return ;;
    CLOSED) result SKIPPED "closed: PR is closed, not merging it"; return ;;
    OPEN) ;;
    *) result ERROR "read_failed: unexpected PR state '$state'"; return ;;
  esac
  if [ "$draft" = "true" ]; then result SKIPPED "draft: PR is a draft"; return; fi
  if [[ "$head_ref" == release-please--* || "$login" == *release-please* ]]; then
    result SKIPPED "release_please: release PRs merge via git-plugin:release-please-pr-workflow, not this chain"; return
  fi
  if [[ "$head_ref" == renovate/* || "$login" == *renovate* ]]; then
    if [ "$MC_BOT_DEPS" = false ]; then
      result SKIPPED "renovate: dependency PRs merge through their own flow (--include-bot-deps merges them here)"; return
    fi
    MC_IS_DEP=true
  elif [[ "$MC_BOT_DEPS" = true && ( "$head_ref" == dependabot/* || "$login" == *dependabot* ) ]]; then
    MC_IS_DEP=true
  fi
  if ! { [ -n "$login" ] && { [ "$login" = "$MC_SELF" ] || [ "$is_bot" = "true" ] ||
        [[ "$login" == *"[bot]" || "$login" == app/* ]]; }; }; then
    result SKIPPED "non_self_author: author '${login:-unknown}' is neither $MC_SELF nor a bot; review it, do not chain-merge it"
    return
  fi

  # 1a. Stacked on a dependency PR this run left open (or on a PR skipped for
  #     that reason): the merge would go into that PR's branch, not main.
  if [ -n "$base_ref" ] && grep -qxF -- "$base_ref" <<<"$MC_LEFT_HEADS"; then
    MC_LEFT_HEADS+=$'\n'"$head_ref"
    result SKIPPED "base_left_open: base '$base_ref' is the branch of a PR this run left open; merge that one first"
    return
  fi

  # 1b. In a fork, a base branch that is also the head of an open PR against
  #     the parent: merging pushes this PR's commits into that upstream PR, an
  #     outward-facing change to someone else's review (#3445). A same-repo
  #     stacked base is the ordinary case and is not checked.
  repo_meta || { result ERROR "read_failed: gh api repos/$MC_REPO (default branch, fork parent) failed"; return; }
  [ -n "$base_ref" ] || { result ERROR "read_failed: PR $n has no baseRefName"; return; }
  if [ -n "$MC_PARENT" ] && [ "$base_ref" != "$MC_DEFAULT_BRANCH" ]; then
    up_head=$(jq -rn --arg h "${MC_REPO%%/*}:$base_ref" '$h | @uri')
    out=$(gh api "repos/$MC_PARENT/pulls?state=open&head=$up_head&per_page=100" 2>/dev/null) ||
      { result ERROR "read_failed: could not list open PRs in $MC_PARENT for head ${MC_REPO%%/*}:$base_ref"; return; }
    up_prs=$(jq -r --arg p "$MC_PARENT" '[.[] | "\($p)#\(.number)"] | join(", ")' <<<"$out") ||
      { result ERROR "read_failed: unparseable open-PR list from $MC_PARENT"; return; }
    if [ -n "$up_prs" ]; then
      result SKIPPED "base_is_upstream_pr_head: base '$base_ref' is the head of open $up_prs; merging would push into it, so merge by hand once that is intended"
      return
    fi
  fi

  # 1c. --no-update-branch: judge the head as it is. BEHIND, which GitHub reports
  #     only where the base requires up-to-date branches, leads to an update below.
  [ "$MC_NO_UPDATE" = false ] || updates=-1

  while :; do
    # 2. Bring the branch up to date with its base (no-op when already current).
    #    PR_HEAD is the head as last read (step 1, or the previous CI wait).
    pre_head="$PR_HEAD"
    if [ "$updates" -lt 0 ]; then out="already up-to-date" rc=0
    else out=$(gh pr update-branch "$n" -R "$MC_REPO" 2>&1); rc=$?; fi
    if [ "$rc" -ne 0 ]; then
      if grep -qi 'conflict' <<<"$out"; then result CONFLICT "update_branch_conflict: $(oneline <<<"$out")"
      elif grep -qE "$PERMISSION_RE" <<<"$out"; then result DENIED "update_branch_denied: $(oneline <<<"$out")"
      else result ERROR "update_branch_failed: $(oneline <<<"$out")"; fi
      return
    fi
    # gh prints "PR branch already up-to-date" when the branch was not behind
    # (cli/cli pkg/cmd/pr/update-branch, BehindBy == 0); the head stays put.
    # Anything else moved the head, and reads may lag behind that move.
    stale_head=""
    grep -qiE 'already up.to.date' <<<"$out" || stale_head="$pre_head"

    # 3. Wait for CI on the new head, then read mergeStateStatus.
    MC_MS=""
    wait_for_ci "$n" "$stale_head" || { [ "$PR_STATUS" = MERGED ] && refresh_clone; return; }
    case "$MC_MS" in
      CLEAN|HAS_HOOKS) break ;;
      BEHIND)
        updates=$((updates + 1))
        if [ "$updates" -ge "$MC_MAX_UPDATES" ]; then
          result CI_RED "still_behind: base moved during CI $updates times"; return
        fi ;;
      UNSTABLE)
        # The ignored check accounts for UNSTABLE only when nothing else in the
        # rollup is red; wait_for_ci judged just the latest run per check.
        if [ -n "$MC_IGNORED" ]; then
          red=$(other_red) || { result ERROR "read_failed: could not evaluate the full check list"; return; }
          [ -n "$red" ] || break
          result CI_RED "unstable: a run hidden by a newer one is red: $red"; return
        fi
        result CI_RED "unstable: a non-required status is not passing (see SKILL.md §4)"; return ;;
      BLOCKED) result DENIED "blocked_by_protection: checks are green but branch protection refuses the merge (required review?)"; return ;;
      DRAFT) result SKIPPED "draft: PR is a draft"; return ;;
      *) result ERROR "unexpected_merge_state: mergeStateStatus=$MC_MS"; return ;;
    esac
  done

  # 4. The §6 guard: no commit newer than the review except GitHub's own
  #    update-branch merges, and the head must be the one CI just settled on.
  #    Fail closed on any read error.
  j=$(gh api graphql -f query="$GUARD_QUERY" -F owner="${MC_REPO%%/*}" -F name="${MC_REPO#*/}" \
        -F number="$n" 2>/dev/null) || { result ERROR "read_failed: commit list query for $n failed"; return; }
  j=$(jq -ce '.data.repository.pullRequest | select(.headRefOid and .commits.nodes)' <<<"$j") ||
    { result ERROR "read_failed: commit list query returned no pull request"; return; }
  missing=$(jq -r '.commits.totalCount - (.commits.nodes | length)' <<<"$j") ||
    { result ERROR "read_failed: could not count the commit list"; return; }
  if [ "$missing" != 0 ]; then
    result ERROR "commits_truncated: $missing older commits were not read, so the guard cannot clear them"; return
  fi
  late=$(jq -r --arg t "$MC_REVIEW_TS" '[.commits.nodes[].commit | select(.committedDate > $t)
      | select(((.parents.totalCount // 0) >= 2 and (.committer.email // "") == "noreply@github.com") | not)
      | "\(.oid[0:8]) \(.messageHeadline)"] | join("; ")' <<<"$j") ||
    { result ERROR "read_failed: could not evaluate the commit list"; return; }
  head=$(jq -r '.headRefOid // ""' <<<"$j")
  [ -n "$head" ] && PR_HEAD="$head"
  if [ -n "$late" ]; then result GUARD_LATE_COMMIT "late_commits: $late"; return; fi
  if ! [[ "$head" =~ ^[0-9a-f]{40}$ ]]; then result ERROR "bad_head_sha: '$head' is not a full 40-character SHA"; return; fi
  if [ "$head" != "$MC_SETTLED_HEAD" ]; then
    result GUARD_LATE_COMMIT "head_moved: head changed from ${MC_SETTLED_HEAD:0:8} to ${head:0:8} after CI settled"; return
  fi

  # 5a. The merge method: --method, else the rule pr-merge-method.py applies.
  method="$MC_METHOD"
  if [ -z "$method" ]; then
    if ! out=$("$MC_METHOD_CMD" --repo "$MC_REPO" --pr "$n" 2>&1); then
      method=$(sed -n 's/^REASON=//p' <<<"$out" | head -n 1)
      result ERROR "method_unresolved: ${method:-$(oneline <<<"$out")}"; return
    fi
    method=$(sed -n 's/^METHOD=//p' <<<"$out" | head -n 1)
    if ! [[ "$method" =~ ^(squash|merge|rebase)$ ]]; then
      result ERROR "method_unresolved: pr-merge-method.py printed METHOD='$method'"; return
    fi
  fi

  # 5b. Merge pinned to that head, then read the state back.
  out=$(gh pr merge "$n" -R "$MC_REPO" "--$method" --delete-branch --match-head-commit "$head" 2>&1); rc=$?
  if [ "$rc" -ne 0 ]; then
    if grep -qE "$HEAD_MOVED_RE" <<<"$out"; then result GUARD_LATE_COMMIT "head_moved: $(oneline <<<"$out")"
    elif grep -qE "$PERMISSION_RE" <<<"$out"; then result DENIED "merge_denied: $(oneline <<<"$out")"
    elif grep -qi 'conflict' <<<"$out"; then result CONFLICT "merge_conflict: $(oneline <<<"$out")"
    else result ERROR "merge_failed: $(oneline <<<"$out")"; fi
    return
  fi
  local tries=0
  while [ "$tries" -lt 5 ]; do
    tries=$((tries + 1))
    j=$(view "$n" state,mergeCommit) || { sleep "$MC_POLL"; continue; }
    mstate=$(jq -r '.state // ""' <<<"$j")
    if [ "$mstate" = "MERGED" ]; then
      PR_MERGE_COMMIT=$(jq -r '.mergeCommit.oid // ""' <<<"$j")
      result MERGED ""
      refresh_clone
      return
    fi
    sleep "$MC_POLL"
  done
  result ERROR "not_merged_after_merge: gh pr merge exited 0 but the PR is not MERGED (merge queue or auto-merge?)"
}

# Cloud-session probe (#3757). A Claude Code cloud session's GitHub proxy
# refuses GraphQL, which `gh pr view`, `gh pr update-branch`, `gh pr merge` and
# the §6 guard all use, while REST (`gh api user`) still works. Without this
# probe the first PR stops as ERROR read_failed, which reads like a flaky API.
# Classified as session-survey.sh does (#3488): the proxy's own wording, or a
# 403 under CLAUDE_CODE_REMOTE=true. Any other probe failure is left to the
# per-PR reads, which fail closed on their own.
mc_cloud_restricted() {
  local err
  err=$(gh api graphql -f query='{viewer{login}}' 2>&1 >/dev/null) && return 1
  grep -qi 'GraphQL is not available' <<<"$err" && return 0
  [ "${CLAUDE_CODE_REMOTE:-}" = true ] && grep -qE 'HTTP 403' <<<"$err"
}
MC_CLOUD_MSG="gh cannot use GitHub GraphQL here (Claude Code cloud session); merge by the MCP route in references/merge-shepherd.md#no-gh-cloud-session"

# ---- main -----------------------------------------------------------------

MC_MERGED=()
MC_SKIPPED=()
MC_LEFT_OPEN=()
MC_LEFT_HEADS=""
MC_ROWS=()
MC_STOPPED_AT=""
MC_REMAINING=""
MC_SELF=""

if mc_cloud_restricted; then
  MC_STOPPED_AT="${MC_PR_LIST[0]}"
  MC_ROWS+=("ERROR|CLOUD_RESTRICTED|${MC_PR_LIST[0]}|$MC_CLOUD_MSG")
  MC_REMAINING=$(IFS=,; echo "${MC_PR_LIST[*]}")
  echo "merge-chain.sh: $MC_CLOUD_MSG ($(cd "$(dirname "$0")/.." && pwd)/references/merge-shepherd.md)" >&2
elif ! MC_SELF=$(gh api user --jq .login 2>/dev/null) || [ -z "$MC_SELF" ]; then
  MC_SELF=""
  MC_STOPPED_AT="${MC_PR_LIST[0]}"
  MC_ROWS+=("ERROR|ERROR|${MC_PR_LIST[0]}|self_unknown: gh api user failed, so authorship cannot be checked")
  MC_REMAINING=$(IFS=,; echo "${MC_PR_LIST[*]}")
else
  for i in "${!MC_PR_LIST[@]}"; do
    n="${MC_PR_LIST[$i]}"
    MC_FETCH=""
    process_pr "$n"
    echo "=== PR $n ==="
    echo "PR=$n"
    [ -n "$PR_HEAD" ] && echo "HEAD_SHA=$PR_HEAD"
    echo "STATUS=$PR_STATUS"
    [ -n "$PR_REASON" ] && echo "REASON=$(oneline <<<"$PR_REASON" | cut -c1-200)"
    [ -n "$MC_IGNORED" ] && echo "ADVISORY=$MC_IGNORED"
    [ -n "$MC_HELD" ] && echo "ADVISORY_BLOCKING=$MC_HELD"
    [ "$MC_RERUNS" -gt 0 ] && echo "RERUNS=$MC_RERUNS"
    [ -n "$PR_MERGE_COMMIT" ] && echo "MERGE_COMMIT=$PR_MERGE_COMMIT"
    [ -n "$MC_FETCH" ] && echo "FETCH=$MC_FETCH"
    echo "=== END PR $n ==="
    case "$PR_STATUS" in
      MERGED) MC_MERGED+=("$n") ;;
      SKIPPED) MC_SKIPPED+=("$n"); MC_ROWS+=("WARN|SKIPPED|$n|$PR_REASON") ;;
      *)
        if [ "$MC_IS_DEP" = true ] && [[ "$PR_STATUS" =~ ^(CONFLICT|CI_RED|GUARD_LATE_COMMIT)$ ]]; then
          MC_LEFT_OPEN+=("$n"); MC_LEFT_HEADS+=$'\n'"$MC_HEAD_REF"; MC_ROWS+=("WARN|$PR_STATUS|$n|$PR_REASON"); continue
        fi
        MC_ROWS+=("ERROR|$PR_STATUS|$n|$PR_REASON")
        MC_STOPPED_AT="$n"
        MC_REMAINING=$(IFS=,; echo "${MC_PR_LIST[*]:$i}")
        break ;;
    esac
  done
fi

# Summary. ERROR rows sort first so REASON= names the stop, not a skip.
mc_errors=() mc_warns=()
for r in ${MC_ROWS[@]+"${MC_ROWS[@]}"}; do
  case "$r" in ERROR\|*) mc_errors+=("$r") ;; *) mc_warns+=("$r") ;; esac
done
mc_sorted=(${mc_errors[@]+"${mc_errors[@]}"} ${mc_warns[@]+"${mc_warns[@]}"})
if [ "${#mc_errors[@]}" -gt 0 ]; then mc_status=ERROR
elif [ "${#mc_warns[@]}" -gt 0 ]; then mc_status=WARN
else mc_status=OK; fi

echo "=== MERGE CHAIN ==="
echo "REPO=$MC_REPO"
echo "REVIEW_TS=$MC_REVIEW_TS"
echo "SELF=$MC_SELF"
echo "MERGED=$(IFS=,; echo "${MC_MERGED[*]+"${MC_MERGED[*]}"}")"
echo "SKIPPED=$(IFS=,; echo "${MC_SKIPPED[*]+"${MC_SKIPPED[*]}"}")"
[ "$MC_BOT_DEPS" = true ] && echo "LEFT_OPEN=$(IFS=,; echo "${MC_LEFT_OPEN[*]+"${MC_LEFT_OPEN[*]}"}")"
echo "STOPPED_AT=$MC_STOPPED_AT"
echo "REMAINING=$MC_REMAINING"
echo "STATUS=$mc_status"
if [ "$mc_status" != OK ]; then
  IFS='|' read -r _ mc_type mc_n mc_msg <<<"${mc_sorted[0]}"
  mc_reason="$mc_type: #$mc_n $(oneline <<<"$mc_msg" | cut -c1-150)"
  [ "${#mc_sorted[@]}" -gt 1 ] && mc_reason="$mc_reason (+$((${#mc_sorted[@]} - 1)) more)"
  echo "REASON=$mc_reason"
fi
echo "ISSUE_COUNT=${#mc_sorted[@]}"
if [ "${#mc_sorted[@]}" -gt 0 ]; then
  echo "ISSUES:"
  for r in "${mc_sorted[@]}"; do
    IFS='|' read -r mc_sev mc_type mc_n mc_msg <<<"$r"
    echo "  - SEVERITY=$mc_sev TYPE=$mc_type PR=$mc_n MSG=$(oneline <<<"$mc_msg")"
  done
fi
echo "=== END MERGE CHAIN ==="

[ "$mc_status" = ERROR ] && exit 1
exit 0
