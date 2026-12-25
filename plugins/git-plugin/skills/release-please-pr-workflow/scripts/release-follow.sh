#!/usr/bin/env bash
# release-follow.sh — follow one release from a merged PR to its public artifact.
#
# Usage:
#   release-follow.sh --repo OWNER/REPO --pr N [--merge] [--artifact KIND:NAME]...
#                     [--release-bot LOGIN] [--workflow REGEX] [--timeout SECONDS]
#
#   --repo         Repository of the PR.
#   --pr           A merged PR (follow its change), an open release PR (start
#                  there), or a merged release PR (only verify the release).
#   --merge        Merge the release PR. Without it the script stops there and
#                  prints the command that continues, as NEXT=.
#   --artifact     A public address to check; repeatable. {version} and {tag} in
#                  NAME are filled in from the release.
#                    asset:FILE            GitHub release asset
#                    npm:PKG  pypi:PKG     package registry
#                    ghcr:OWNER/IMAGE      container image, read anonymously
#                    tofu:NAMESPACE/TYPE   OpenTofu provider, each platform's download
#                  NAME@VERSION overrides the version (not for asset). With no
#                  --artifact, every asset of the release is checked.
#   --release-bot  The bot that opens release PRs. Default: github-actions, or a
#                  bot whose login contains "release-please".
#   --workflow     Case-insensitive regex on a run's name or file that marks it as
#                  a release run (default: release|publish). Runs for the release
#                  event or on the release's tag always count.
#   --timeout      Deadline of each wait (default 900).
#   RELEASE_FOLLOW_POLL_SECONDS  Poll interval (default 15).
#
# The release PR is merged only when a release bot opened it from a branch of
# this repository, it changes nothing but release files, and its checks are
# green. It is updated when BEHIND, and squash-merged pinned to the checked head.
# With --merge a release PR that does not list the change of --pr is not merged:
# the script stops before it, and NEXT= merges it by its own number.
# The external-pr-merge-guard hook cannot see a merge made inside this script, so
# the author check here is the one that keeps other people's PRs out.
#
# Output: one `=== RELEASE FOLLOW ===` section (progress goes to stderr). RESULT=:
#   RELEASE_PR_READY  stopped before the merge; NEXT= is the command to go on
#   SHIPPED           every checked address serves the release
#   RELEASED          the release exists; no artifact address was checked
#   STILL_RUNNING     a deadline passed while a run or check had not finished
#   MISSING           nothing is running and the release PR, release or artifact
#                     is not there
#   FAILED            a run or check failed, the release PR conflicts, or the
#                     release runs are green and there is no release
#   REFUSED           the release PR must not be merged by this script
#   UNREADABLE        GitHub or a registry could not be read, or a list is longer
#                     than the pages read (window_exceeded)
# STATUS= is OK for the first two (WARN when an issue is listed), WARN for RELEASED
# and STILL_RUNNING, else ERROR.
#
# Exit: 0 when STATUS is OK or WARN, 1 on ERROR, 2 on a usage error.
#
# Needs gh, jq and curl. Runs on bash 3.2.

set -uo pipefail

RF_REPO="" RF_PR="" RF_MERGE="" RF_BOT="" RF_TIMEOUT=900
RF_WORKFLOW='release|publish'
RF_ARTIFACTS=()
RF_PASS=()              # options repeated in NEXT=
RF_POLL="${RELEASE_FOLLOW_POLL_SECONDS:-15}"
RF_MIN_POLLS=3          # reads before "there is none", and before a deadline counts
RF_MAX_UPDATES=3        # update-branch attempts while the base keeps moving
RF_MAX_PAGES=30         # pages of 100 read from one list; a PR lists at most 3000 files
RF_MAX_TAGS=30          # tags looked up for releases that target a branch

ISSUES="" ISSUE_COUNT=0 NEXT=""

oneline() { tr '\n\r' '  ' | tr -s ' ' | sed 's/^ *//; s/ *$//' | cut -c1-160; }
kv() { printf '%s=%s\n' "$1" "$2"; }
say() { printf 'release-follow: %s\n' "$1" >&2; }
issue() { # issue <ERROR|WARN> <type> <message>
  ISSUES="${ISSUES}  - SEVERITY=$1 TYPE=$2 MSG=$(oneline <<<"$3")"$'\n'
  ISSUE_COUNT=$((ISSUE_COUNT + 1))
}

finish() { # finish <RESULT>: print the tail of the section and exit
  local sev="" first
  grep -q '^  - SEVERITY=WARN ' <<<"$ISSUES" && sev=WARN
  grep -q '^  - SEVERITY=ERROR ' <<<"$ISSUES" && sev=ERROR
  kv RESULT "$1"
  [ -z "$NEXT" ] || kv NEXT "$NEXT"
  kv STATUS "${sev:-OK}"
  if [ -n "$sev" ]; then
    first=$(sed -n "s/^  - SEVERITY=$sev TYPE=\([^ ]*\) MSG=/\1: /p" <<<"$ISSUES" | sed -n 1p)
    [ "$ISSUE_COUNT" -le 1 ] || first="$first (+$((ISSUE_COUNT - 1)) more)"
    kv REASON "$first"
  fi
  kv ISSUE_COUNT "$ISSUE_COUNT"
  if [ "$ISSUE_COUNT" -gt 0 ]; then echo "ISSUES:"; printf '%s' "$ISSUES"; fi
  echo "=== END RELEASE FOLLOW ==="
  [ "$sev" = ERROR ] && exit 1
  exit 0
}
stop() { issue "$2" "$3" "$4"; finish "$1"; } # stop <RESULT> <severity> <type> <message>

usage_error() {
  echo "=== RELEASE FOLLOW ==="
  kv STATUS ERROR
  kv REASON "usage: $1"
  kv ISSUE_COUNT 1
  echo "ISSUES:"
  echo "  - SEVERITY=ERROR TYPE=usage MSG=$1"
  echo "=== END RELEASE FOLLOW ==="
  exit 2
}

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) sed -n '2,/^# Needs/p' "$0"; exit 0 ;;
    --merge) RF_MERGE=1; shift; continue ;;
    --repo|--pr|--artifact|--release-bot|--workflow|--timeout)
      [ $# -ge 2 ] || usage_error "$1 needs a value" ;;
    *) usage_error "unknown argument $1" ;;
  esac
  case "$1" in
    --repo) RF_REPO="$2" ;;
    --pr) RF_PR="${2#\#}" ;;
    --artifact) RF_ARTIFACTS+=("$2"); RF_PASS+=("$1" "$2") ;;
    --release-bot) RF_BOT="${2#app/}"; RF_BOT="${RF_BOT%\[bot\]}"; RF_PASS+=("$1" "$2") ;;
    --workflow) RF_WORKFLOW="$2"; RF_PASS+=("$1" "$2") ;;
    --timeout) RF_TIMEOUT="$2"; RF_PASS+=("$1" "$2") ;;
  esac
  shift 2
done

[[ "$RF_REPO" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || usage_error "--repo OWNER/REPO is required"
[[ "$RF_PR" =~ ^[0-9]+$ ]] || usage_error "--pr needs a PR number"
[[ "$RF_TIMEOUT" =~ ^[0-9]+$ ]] || usage_error "--timeout must be a whole number of seconds"
[[ "$RF_POLL" =~ ^[0-9]+$ ]] || usage_error "RELEASE_FOLLOW_POLL_SECONDS must be a whole number"
for rf_tool in gh jq curl; do
  command -v "$rf_tool" >/dev/null 2>&1 || usage_error "$rf_tool is required"
done
jq -n --arg re "$RF_WORKFLOW" '"" | test($re; "i")' >/dev/null 2>&1 || usage_error "--workflow is not a valid regex"
RF_ARTIFACT_RE='^(asset:[^/@]+|npm:(@[^/@]+/)?[^/@]+(@[^/@]+)?|pypi:[^/@]+(@[^/@]+)?|ghcr:[^/@]+(/[^/@]+)+(@[^/@]+)?|tofu:[^/@]+/[^/@]+(@[^/@]+)?)$'
for rf_a in ${RF_ARTIFACTS[@]+"${RF_ARTIFACTS[@]}"}; do
  [[ "$rf_a" =~ ^[A-Za-z0-9@:._/{}+-]+$ && "$rf_a" =~ $RF_ARTIFACT_RE ]] ||
    usage_error "--artifact '$rf_a' is not asset:FILE, npm:PKG, pypi:PKG, ghcr:OWNER/IMAGE or tofu:NAMESPACE/TYPE"
done

RF_TMP=$(mktemp -d) || usage_error "cannot create a temporary directory"
trap 'rm -rf "$RF_TMP"' EXIT
RF_SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"

next_cmd() { # next_cmd <pr> [--merge]: the command that continues, shell-quoted
  local out
  out=$(printf ' %q' bash "$RF_SELF" --repo "$RF_REPO" --pr "$@" ${RF_PASS[@]+"${RF_PASS[@]}"})
  NEXT="${out# }"
}

# --- GitHub reads (REST) -----------------------------------------------------
# api <path> [gh args]: the JSON on stdout. Three failed reads in a row return 1
# with the error in $RF_TMP/err; a 404 returns 1 at once.
api() {
  local tries=0
  while :; do
    gh api "$@" 2>"$RF_TMP/err" && return 0
    tries=$((tries + 1))
    grep -q 'HTTP 404' "$RF_TMP/err" && return 1
    [ "$tries" -ge 3 ] && return 1
    sleep "$RF_POLL"
  done
}
unreadable() { stop UNREADABLE ERROR read_failed "$1: $(oneline <"$RF_TMP/err")"; }

# read_list <what> <path> <map> [<reached> <since>]: sets LIST to the entries of a
# GitHub list, each through the jq filter <map>. Reads until a short page, or
# until <reached> is true of a page ($since is <since>). Without either in
# RF_MAX_PAGES it stops as UNREADABLE, so a cut list never reads as "there is
# none". Not `gh api --paginate`: a session proxy rejects its Link-header URLs.
LIST='[]'
read_list() {
  local page=0 max="$RF_MAX_PAGES" sep='?' j count reached kind
  case "$2" in *\?*) sep='&' ;; esac
  : >"$RF_TMP/list"
  while :; do
    page=$((page + 1))
    j=$(api "$2${sep}per_page=100&page=$page") || unreadable "$1"
    jq -r --arg since "${5:-}" '
      (if type == "array" then . else .workflow_runs // .check_runs // .statuses // [] end) as $all
      | "\($all | length) \($all | '"${4:-false}"') \(type)", ($all | map('"$3"') | tojson)' \
      <<<"$j" >"$RF_TMP/page" 2>"$RF_TMP/err" || unreadable "$1"
    read -r count reached kind <"$RF_TMP/page"
    sed 1d "$RF_TMP/page" >>"$RF_TMP/list"
    if [ "$count" -lt 100 ] || [ "$reached" = true ]; then break; fi
    # GitHub serves at most 1000 workflow runs of a commit; checks get the same cap.
    [ "$kind" = object ] && max=10
    [ "$page" -lt "$max" ] ||
      stop UNREADABLE ERROR window_exceeded "$1: read the first $((page * 100)) and there are more${5:+, not back to $5}"
  done
  LIST=$(jq -cs 'add // []' "$RF_TMP/list")
}

# read_pr <n>: sets P (trimmed PR JSON) and its fields.
P="" P_STATE="" P_HEAD="" P_REF="" P_BASE="" P_MS="" P_SHA="" P_MERGED_AT="" P_LOGIN="" P_TYPE="" P_HEAD_REPO="" P_PRIVATE=""
read_pr() {
  P=$(api "repos/$RF_REPO/pulls/$1") || unreadable "PR #$1"
  P_STATE=$(jq -r 'if .merged then "merged" else .state end' <<<"$P") || unreadable "PR #$1 is not JSON"
  P_HEAD=$(jq -r '.head.sha // ""' <<<"$P")
  P_REF=$(jq -r '.head.ref // ""' <<<"$P")
  P_BASE=$(jq -r '.base.ref // ""' <<<"$P")
  P_MS=$(jq -r 'if .draft then "draft" else .mergeable_state // "unknown" end' <<<"$P")
  P_SHA=$(jq -r '.merge_commit_sha // ""' <<<"$P")
  P_MERGED_AT=$(jq -r '.merged_at // ""' <<<"$P")
  P_LOGIN=$(jq -r '.user.login // ""' <<<"$P")
  P_TYPE=$(jq -r '.user.type // ""' <<<"$P")
  P_HEAD_REPO=$(jq -r '.head.repo.full_name // ""' <<<"$P")
  P_PRIVATE=$(jq -r '.base.repo.private // false' <<<"$P")
}

# read_runs <sha> <tags JSON>: the release runs on a commit. Sets RUN_STATE to
# running | failed | cancelled | success | none, RUN_COUNT, and RUN_URL (the run
# that decided the state). A cancelled run counts only when no other run of its
# workflow on that commit was left to finish; skipped runs do not count.
RUN_STATE=none RUN_COUNT=0 RUN_URL=-
read_runs() {
  local line
  read_list "workflow runs of $1" "repos/$RF_REPO/actions/runs?head_sha=$1" \
    '{name, path, event, status, conclusion, workflow_id, head_branch, html_url}'
  line=$(jq -r --arg re "$RF_WORKFLOW" --argjson tags "$2" '
    [.[]
      | select(.event == "release" or (((.name // "") + " " + (.path // "")) | test($re; "i"))
               or ((.head_branch // "") as $b | $tags | index($b)))
      | select(.conclusion != "skipped")] as $all
    | [$all[] | . as $r
        | select((.conclusion == "cancelled"
                  and any($all[]; .workflow_id == $r.workflow_id and .conclusion != "cancelled")) | not)] as $runs
    | [$runs[] | select(.status != "completed")] as $running
    | [$runs[] | select(.status == "completed"
        and (.conclusion as $c | ["success", "neutral", "cancelled"] | index($c) | not))] as $failed
    | [$runs[] | select(.conclusion == "cancelled")] as $cancelled
    | (if ($running | length) > 0 then ["running", $running[0]]
       elif ($failed | length) > 0 then ["failed", $failed[0]]
       elif ($cancelled | length) > 0 then ["cancelled", $cancelled[0]]
       elif ($runs | length) > 0 then ["success", $runs[0]]
       else ["none", {}] end)
    | "\(.[0]) \($runs | length) \(.[1].html_url // "-")"' <<<"$LIST") || unreadable "workflow runs of $1 are not JSON"
  read -r RUN_STATE RUN_COUNT RUN_URL <<<"$line"
}

run_fields() { # run_fields <KEY>
  kv "$1" "$RUN_STATE"
  [ "$RUN_URL" = - ] || kv "$1_URL" "$RUN_URL"
}

# --- 1. The release PR of a merged change --------------------------------------
# find_release_pr <change pr> <merge sha> <base> <merged_at>: sets RP_FOUND to
# listed | unlisted | merged | several | none, and RP (its number, or the list).
RP="" RP_FOUND=none
find_release_pr() {
  local filter line map='{number, base: {ref: .base.ref}, merged_at, body, labels: [.labels[]? | {name}], head: {ref: .head.ref, repo: {full_name: .head.repo.full_name}}}'
  # A changelog line links the commit, or the PR number a squash merge adds.
  # shellcheck disable=SC2016  # jq variables, not shell
  filter='
    def release_pr: ((.head.ref // "") | startswith("release-please--")) and .base.ref == $base
      and ((.head.repo.full_name // "" | ascii_downcase) == ($repo | ascii_downcase));
    def lists: (.body // "") as $b | ($b | contains($sha)) or ($b | test("/" + $repo + "/(issues|pull)/" + $n + "\\)"; "i"));'
  read_list "open PRs" "repos/$RF_REPO/pulls?state=open" "$map"
  line=$(jq -r --arg base "$3" --arg repo "$RF_REPO" --arg sha "$2" --arg n "$1" "$filter"'
    [.[] | select(release_pr and any(.labels[]?; .name == "autorelease: pending"))] as $open
    | [$open[] | select(lists)] as $l
    | if ($l | length) == 1 then "listed \($l[0].number)"
      elif ($l | length) == 0 and ($open | length) == 1 then "unlisted \($open[0].number)"
      elif ($open | length) > 1 then "several " + ([(if ($l | length) > 0 then $l else $open end)[] | "#\(.number)"] | join(","))
      else "none" end' <<<"$LIST") || unreadable "open PRs are not JSON"
  read -r RP_FOUND RP <<<"$line"
  [ "$RP_FOUND" = listed ] && return
  # Merged in the meantime, by a person or by auto-merge.
  # shellcheck disable=SC2016
  read_list "closed PRs" "repos/$RF_REPO/pulls?state=closed&sort=updated&direction=desc" "$map" '.[-1].updated_at < $since' "$4"
  line=$(jq -r --arg base "$3" --arg repo "$RF_REPO" --arg sha "$2" --arg n "$1" --arg since "$4" "$filter"'
    [.[] | select(release_pr and .merged_at != null and .merged_at >= $since and lists)]
    | min_by(.merged_at).number // ""' <<<"$LIST") ||
    unreadable "closed PRs are not JSON"
  if [ -n "$line" ]; then RP_FOUND=merged RP="$line"; fi
}

wait_for_release_pr() { # <change pr> <merge sha> <base> <merged_at>
  local deadline=$((SECONDS + RF_TIMEOUT)) polls=0 green=0 detail
  while :; do
    polls=$((polls + 1))
    read_runs "$2" '[]'
    find_release_pr "$@"
    case "$RP_FOUND" in listed|merged) break ;; esac
    # Two reads, so a list that lags the run by a moment decides nothing.
    [ "$RUN_STATE" = success ] && green=$((green + 1))
    if [ "$RUN_STATE" = success ] && [ "$green" -ge 2 ]; then
      case "$RP_FOUND" in
        unlisted)
          issue WARN change_not_listed "release PR #$RP does not list #$1; a docs, chore or test change is left out of the changelog. It is merged only by its own number: --pr $RP"
          # Never merge, or update, a release that may not contain the change.
          RF_MERGE=""
          break ;;
        several)
          run_fields RELEASE_RUN
          stop REFUSED ERROR several_release_prs "$RP are open; run again with --pr set to the one to release" ;;
      esac
      run_fields RELEASE_RUN
      stop MISSING ERROR release_pr_missing "the release run finished, no release PR (autorelease: pending) is open, and no merged one lists #$1 or ${2:0:8}; are the commits releasable?"
    elif [ "$RUN_STATE" = failed ]; then
      run_fields RELEASE_RUN
      stop FAILED ERROR release_run_failed "the release run of the merge failed: $RUN_URL"
    fi
    if [ "$SECONDS" -ge "$deadline" ] && [ "$polls" -ge "$RF_MIN_POLLS" ]; then
      run_fields RELEASE_RUN
      next_cmd "$1"
      [ "$RUN_STATE" = running ] &&
        stop STILL_RUNNING WARN release_run_running "the release run has not finished after ${RF_TIMEOUT}s: $RUN_URL"
      detail="no release run started for ${2:0:8}; --workflow names it when it is not called release or publish"
      [ "$RUN_STATE" = cancelled ] && detail="the release run was cancelled and no later run listed the change: $RUN_URL"
      stop MISSING ERROR release_run_missing "$detail (waited ${RF_TIMEOUT}s)"
    fi
    [ "$polls" -eq 1 ] && say "waiting for the release PR (release run: $RUN_STATE)"
    sleep "$RF_POLL"
  done
  run_fields RELEASE_RUN
}

# --- 2. The release PR ---------------------------------------------------------
# check_release_pr <n>: refuse a PR this script must not merge. Reads P_*.
RF_CONFIG=""
check_release_pr() {
  local login="${P_LOGIN%\[bot\]}" bad ok=""
  if [ "$P_TYPE" = Bot ]; then
    if [ -n "$RF_BOT" ]; then [ "$login" = "$RF_BOT" ] && ok=1
    else case "$login" in github-actions|*release-please*) ok=1 ;; esac; fi
  fi
  [ -n "$ok" ] || stop REFUSED ERROR unexpected_author "#$1 was opened by '${P_LOGIN:-unknown}' (${P_TYPE:-unknown}), not the release bot; --release-bot names another bot"
  [ "$(tr '[:upper:]' '[:lower:]' <<<"$P_HEAD_REPO")" = "$(tr '[:upper:]' '[:lower:]' <<<"$RF_REPO")" ] ||
    stop REFUSED ERROR unexpected_head "#$1 comes from '${P_HEAD_REPO:-a deleted repository}', not a branch of $RF_REPO"

  if [ -z "$RF_CONFIG" ]; then
    # The base branch's config, so the PR cannot widen its own allowlist.
    if ! RF_CONFIG=$(api "repos/$RF_REPO/contents/release-please-config.json?ref=$P_BASE" -H 'Accept: application/vnd.github.raw'); then
      grep -q 'HTTP 404' "$RF_TMP/err" || unreadable "release-please-config.json"
      RF_CONFIG='{}'
    fi
  fi
  read_list "files of #$1" "repos/$RF_REPO/pulls/$1/files" '{filename, status, additions, deletions}'
  bad=$(jq -r --argjson cfg "$RF_CONFIG" '
    def names: ["CHANGELOG.md", ".release-please-manifest.json", "version.txt", "version.py", "version.rb",
      "package.json", "package-lock.json", "npm-shrinkwrap.json", "bun.lock", "pyproject.toml", "setup.py",
      "setup.cfg", "uv.lock", "poetry.lock", "Cargo.toml", "Cargo.lock", "Chart.yaml", "pubspec.yaml", "mix.exs",
      "pom.xml", "gradle.properties", "composer.json", "manifest.json"];
    def glob_re: gsub("(?<c>[.+^$(){}|\\[\\]\\\\])"; "\\" + .c) | gsub("\\*\\*/"; "\u0001") | gsub("\\*\\*"; "\u0002")
      | gsub("\\*"; "[^/]*") | gsub("\\?"; "[^/]") | gsub("\u0001"; "(.*/)?") | gsub("\u0002"; ".*") | "^" + . + "$";
    [($cfg.packages // {".": {}}) | to_entries[] | .key as $dir | (.value // {}) as $pkg
      | ((($pkg["extra-files"] // $cfg["extra-files"] // [])[]
            | if type == "string" then {path: ., glob: false} else {path: (.path // ""), glob: (.glob // false)} end),
         (($pkg["changelog-path"], $pkg["version-file"], $cfg["changelog-path"], $cfg["version-file"])
            | strings | {path: ., glob: false}))
      | select(.path != "")
      | .path |= (if startswith("/") then ltrimstr("/")
                  elif $dir == "." then ltrimstr("./") else ($dir | rtrimstr("/")) + "/" + ltrimstr("./") end)] as $extra
    | . as $files
    | if ($files | length) == 0 then "(no changed files)" else
      [$files[] | .filename as $f | ($f | split("/") | last) as $base
        | select((.status != "removed" and .status != "renamed"
            and (any(names[]; . == $base)
                 # release-type python bumps one version line in the package.
                 or ($base == "__init__.py" and .additions == 1 and .deletions == 1)
                 or any($extra[]; if .glob then (.path | glob_re) as $re | $f | test($re) else .path == $f end))) | not)
        | $f] | join(", ") end' <<<"$LIST") || unreadable "files of #$1 or the release-please config are not JSON"
  [ -z "$bad" ] || stop REFUSED ERROR unexpected_files "#$1 changes more than release files: $bad"
}

# read_ci <sha>: sets CI_TOTAL, CI_PENDING (counts) and CI_FAILED (names).
CI_TOTAL=0 CI_PENDING=0 CI_FAILED=""
read_ci() {
  local runs line
  read_list "checks of $1" "repos/$RF_REPO/commits/$1/check-runs" '{name, status, conclusion, app: {id: .app.id}}'
  runs="$LIST"
  read_list "statuses of $1" "repos/$RF_REPO/commits/$1/status" '{context, state}'
  # A cancelled run beside another run of the same check was superseded. Only
  # success, neutral and skipped pass, so an unknown conclusion reads red.
  line=$(jq -rs '
    .[0] as $all | .[1] as $s
    | [$all[] | . as $c | select((.conclusion == "cancelled"
          and any($all[]; .name == $c.name and .app.id == $c.app.id and .conclusion != "cancelled")) | not)] as $runs
    | "\(($runs | length) + ($s | length)) \(([$runs[] | select(.status != "completed")] | length) + ([$s[] | select(.state == "pending")] | length)) "
      + ([($runs[] | select(.status == "completed" and (.conclusion as $c | ["success", "neutral", "skipped"] | index($c) | not)) | .name),
          ($s[] | select(.state == "failure" or .state == "error") | .context)] | join(", "))' <<<"$runs$LIST") ||
    unreadable "checks of $1 are not JSON"
  read -r CI_TOTAL CI_PENDING CI_FAILED <<<"$line"
}

# settle_release_pr <n>: wait until two reads agree that the checks of one head
# are done and green. With --merge, update the branch while it is behind.
# Without it, a pending check or a behind branch is reported, not waited for.
settle_release_pr() {
  local n="$1" deadline=$((SECONDS + RF_TIMEOUT)) polls=0 reads=0 updates=0 prev="" stale="" sig out
  while :; do
    [ "$P_STATE" = merged ] && return
    [ "$P_STATE" = open ] || stop MISSING ERROR release_pr_closed "#$n was closed without a merge"
    [[ "$P_HEAD" =~ ^[0-9a-f]{40}$ ]] || stop UNREADABLE ERROR bad_head_sha "#$n has no full head SHA ('$P_HEAD')"
    reads=$((reads + 1))
    # Until GitHub shows the head update-branch made, its reads describe the old one.
    if [ "$P_HEAD" != "$stale" ]; then
      polls=$((polls + 1))
      case "$P_MS" in
        dirty) stop FAILED ERROR release_pr_conflict "#$n conflicts with $P_BASE; see references/stuck-conflicting.md" ;;
        draft) stop REFUSED ERROR release_pr_draft "#$n is a draft" ;;
      esac
      if [ "$P_MS" = behind ] && [ -n "$RF_MERGE" ]; then
        [ "$updates" -lt "$RF_MAX_UPDATES" ] || stop FAILED ERROR still_behind "$P_BASE moved $updates times while the checks of #$n ran"
        updates=$((updates + 1))
        say "#$n is behind $P_BASE; updating it"
        out=$(gh pr update-branch "$n" -R "$RF_REPO" 2>&1) || stop FAILED ERROR update_branch_failed "$out"
        grep -qiE 'already up.to.date' <<<"$out" || stale="$P_HEAD"
        polls=0 reads=0 prev="" deadline=$((SECONDS + RF_TIMEOUT))
      else
        read_ci "$P_HEAD"
        [ -z "$CI_FAILED" ] || stop FAILED ERROR release_pr_ci_red "checks of #$n failed: $CI_FAILED"
        if [ -z "$RF_MERGE" ]; then
          if [ "$P_MS" != unknown ] || [ "$polls" -ge "$RF_MIN_POLLS" ]; then return; fi
        fi
        if [ "$CI_PENDING" -eq 0 ] && [ "$P_MS" != unknown ] &&
           { [ "$CI_TOTAL" -gt 0 ] || [ "$polls" -ge "$RF_MIN_POLLS" ]; }; then
          sig="$P_HEAD|$CI_TOTAL|$P_MS"
          [ "$sig" = "$prev" ] && return
          prev="$sig"
        else
          prev=""
          [ "$polls" -eq 1 ] && say "waiting for the checks of #$n ($CI_PENDING pending)"
        fi
      fi
    fi
    if [ "$SECONDS" -ge "$deadline" ] && [ "$reads" -gt "$RF_MIN_POLLS" ]; then
      next_cmd "$n" --merge
      stop STILL_RUNNING WARN release_pr_checks_running "#$n is not ready after ${RF_TIMEOUT}s: $CI_PENDING of $CI_TOTAL checks pending, mergeable_state=$P_MS"
    fi
    sleep "$RF_POLL"
    read_pr "$n"
  done
}

merge_release_pr() {
  local n="$1" head="$P_HEAD" out rc deadline
  case "$P_MS" in
    clean|has_hooks) ;;
    blocked) stop REFUSED ERROR blocked_by_protection "branch protection refuses #$n although its checks are done (missing review or required check?)" ;;
    *) stop REFUSED ERROR unexpected_merge_state "#$n has mergeable_state=$P_MS" ;;
  esac
  say "merging #$n at ${head:0:8}"
  out=$(gh pr merge "$n" -R "$RF_REPO" --squash --delete-branch --match-head-commit "$head" 2>&1); rc=$?
  deadline=$((SECONDS + RF_TIMEOUT))
  while :; do
    read_pr "$n"
    [ "$P_STATE" = merged ] && return
    if [ "$rc" -ne 0 ]; then
      next_cmd "$n" --merge
      stop FAILED ERROR merge_failed "$out"
    fi
    if [ "$SECONDS" -ge "$deadline" ]; then
      next_cmd "$n"
      stop STILL_RUNNING WARN merge_pending "GitHub accepted the merge of #$n and has not finished it after ${RF_TIMEOUT}s (merge queue?)"
    fi
    sleep "$RF_POLL"
  done
}

# --- 3. The release ------------------------------------------------------------
# read_releases <sha> <merged_at>: RELEASES is the JSON list of published
# releases cut at that commit, DRAFTS the tags that exist only as drafts, and
# TAGS_CUT the number of tags looked up when some were left out.
RELEASES='[]' DRAFTS="" TAGS_CUT=""
read_releases() {
  local j tag tags sha looked=0
  TAGS_CUT=""
  # GitHub sorts releases by day only, so a page has to be a day older than the merge.
  # shellcheck disable=SC2016
  read_list "releases" "repos/$RF_REPO/releases" \
    '{tag: .tag_name, target: .target_commitish, draft, published_at, assets: [.assets[]? | {name, url: .browser_download_url}]}' \
    '(($since | fromdateiso8601) - 86400 | todateiso8601) as $day | all(.[]; (.published_at // .created_at) < $day)' "$2"
  j="$LIST"
  RELEASES=$(jq -c --arg s "$1" '[.[] | select(.target == $s and (.draft | not))]' <<<"$j")
  DRAFTS=$(jq -r --arg s "$1" '[.[] | select(.target == $s and .draft) | .tag] | join(",")' <<<"$j")
  [ "$RELEASES" = '[]' ] || return 0
  # A release that names a branch as its target: ask which commit its tag is on,
  # beginning with the first one after the merge.
  tags=$(jq -r --arg t "$2" '[.[] | select((.draft | not) and (.published_at // "") >= $t
      and (.target // "" | test("^[0-9a-f]{40}$") | not))] | sort_by(.published_at)[].tag' <<<"$j")
  while IFS= read -r tag; do
    [ -n "$tag" ] || continue
    if [ "$looked" -ge "$RF_MAX_TAGS" ]; then
      [ "$RELEASES" != '[]' ] ||
        stop UNREADABLE ERROR window_exceeded "tags: none of the first $looked releases after $2 is at ${1:0:8} and there are more"
      TAGS_CUT="$looked"
      return
    fi
    looked=$((looked + 1))
    if ! sha=$(api "repos/$RF_REPO/commits/$(jq -rn --arg t "$tag" '$t | @uri')"); then
      grep -q 'HTTP 404' "$RF_TMP/err" || unreadable "the commit of $tag"
      continue
    fi
    sha=$(jq -r '.sha // ""' <<<"$sha")
    [ "$sha" = "$1" ] && RELEASES=$(jq -c --arg t "$tag" --argjson got "$RELEASES" '$got + [.[] | select(.tag == $t)]' <<<"$j")
  done <<<"$tags"
}

wait_for_release() { # <sha> <merged_at>
  local deadline=$((SECONDS + RF_TIMEOUT)) polls=0 prev="" sig detail
  while :; do
    polls=$((polls + 1))
    read_releases "$1" "$2"
    read_runs "$1" "$(jq -c '[.[].tag]' <<<"$RELEASES")"
    sig="$RUN_STATE|$RUN_COUNT|$(jq -r '[.[].tag] | join(",")' <<<"$RELEASES")"
    # Decide on two agreeing reads: the publish run registers after the release.
    if [ "$sig" = "$prev" ] && [ "$RUN_STATE" != running ]; then
      if [ "$RELEASES" != '[]' ]; then
        if [ "$RUN_STATE" != none ] || [ "$polls" -ge "$RF_MIN_POLLS" ]; then run_fields PUBLISH_RUN; return; fi
      elif [ "$RUN_STATE" = failed ]; then
        run_fields PUBLISH_RUN
        stop FAILED ERROR release_run_failed "no release, and its run failed: $RUN_URL"
      elif [ "$RUN_STATE" = success ]; then
        run_fields PUBLISH_RUN
        detail="the release run is green and there is no release at ${1:0:8}: $RUN_URL"
        [ -n "$DRAFTS" ] && detail="the release run is green and the release is still a draft ($DRAFTS)"
        stop FAILED ERROR green_without_release "$detail"
      fi
    fi
    prev="$sig"
    if [ "$SECONDS" -ge "$deadline" ] && [ "$polls" -ge "$RF_MIN_POLLS" ]; then
      run_fields PUBLISH_RUN
      [ "$RUN_STATE" = running ] &&
        stop STILL_RUNNING WARN publish_run_running "a release run has not finished after ${RF_TIMEOUT}s: $RUN_URL"
      detail="no release at ${1:0:8} (release runs: $RUN_STATE)"
      [ "$RUN_STATE" = cancelled ] && detail="the release run at ${1:0:8} was cancelled and no later run made the release: $RUN_URL"
      stop MISSING ERROR release_missing "$detail (waited ${RF_TIMEOUT}s)"
    fi
    [ "$polls" -eq 1 ] && say "waiting for the release and its runs (runs: $RUN_STATE)"
    sleep "$RF_POLL"
  done
}

# --- 4. The public addresses -----------------------------------------------------
# Every request is anonymous: what it returns is what a stranger gets.
HTTP=000
http() { HTTP=$(curl -sS --connect-timeout 10 --max-time 60 -o "$RF_TMP/body" -w '%{http_code}' "$@" 2>/dev/null) || HTTP=000; }
# http_verdict: 0 served, 1 not there (private counts: a stranger cannot read it),
# 2 the server gave no answer about the artifact.
http_verdict() {
  ART_DETAIL="HTTP $HTTP"
  case "$HTTP" in 200|206) return 0 ;; 401|403|404|410) return 1 ;; *) return 2 ;; esac
}

ART_DETAIL="" ART_URL=""
check_url() { ART_URL="$1"; http -L -r 0-0 "$1"; http_verdict; }
check_npm() {
  ART_URL="https://registry.npmjs.org/${1/\//%2F}/$2"
  http -L "$ART_URL"; http_verdict
}
check_pypi() { # the simple index: the JSON API lags for a new project
  ART_URL="https://pypi.org/simple/$(tr '[:upper:]' '[:lower:]' <<<"$1" | sed 's/[-_.][-_.]*/-/g')/"
  http -L -H 'Accept: application/vnd.pypi.simple.v1+json' "$ART_URL"
  http_verdict || return
  jq -e --arg v "$2" '.versions | index($v) != null' "$RF_TMP/body" >/dev/null 2>&1 && return 0
  ART_DETAIL="$2 is not in the index"; return 1
}
check_ghcr() {
  local image token
  image=$(tr '[:upper:]' '[:lower:]' <<<"$1")
  ART_URL="ghcr.io/$image:$2"
  http "https://ghcr.io/token?scope=repository:$image:pull"
  http_verdict || { ART_DETAIL="$ART_DETAIL for an anonymous token: private or absent"; [ "$HTTP" = 000 ] || [ "$HTTP" -ge 429 ] && return 2; return 1; }
  token=$(jq -r '.token // ""' "$RF_TMP/body" 2>/dev/null)
  http -H "Authorization: Bearer $token" \
    -H 'Accept: application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json, application/vnd.oci.image.manifest.v1+json, application/vnd.docker.distribution.manifest.v2+json' \
    "https://ghcr.io/v2/$image/manifests/$2"
  http_verdict
}
check_tofu() { # the version list and each platform's download endpoint
  local base="https://registry.opentofu.org/v1/providers/$1" platforms p lag="" n=0
  ART_URL="$base/$2/download/<os>/<arch>"
  http -L "$base/versions"
  http_verdict || return
  # Platforms the registry lists, plus those the release has a provider zip for.
  platforms=$(jq -r --arg v "$2" --argjson rel "$RELEASES" '
    [.versions[]? | select(.version == $v)] as $m
    | if ($m | length) == 0 then empty else
      [($m[].platforms[]? | "\(.os)/\(.arch)"),
       ($rel[].assets[].name | capture("^terraform-provider-.+_(?<v>[^_]+)_(?<os>[a-z0-9]+)_(?<arch>[a-z0-9]+)\\.zip$")
          | select(.v == $v) | "\(.os)/\(.arch)")] | unique[] end' "$RF_TMP/body" 2>/dev/null)
  if [ -z "$platforms" ]; then ART_DETAIL="$2 is not in the version list"; return 1; fi
  while IFS= read -r p; do
    n=$((n + 1))
    http -L "$base/$2/download/$p"
    http_verdict
    case $? in 0) ;; 1) lag="$lag $p" ;; *) ART_DETAIL="HTTP $HTTP for $p"; return 2 ;; esac
  done <<<"$platforms"
  if [ -n "$lag" ]; then ART_DETAIL="listed, but no download for:$lag"; return 1; fi
  ART_DETAIL="$n platforms"
}

# artifact_release <name>: the tag and version an artifact is checked at, from
# the only release, or the one whose component is the artifact's last path part.
artifact_release() {
  jq -r --arg name "${1##*/}" '
    [.[] | .tag as $t | ($t | capture("(?<v>[0-9]+\\.[0-9]+\\.[0-9]+([-+].*)?)$").v? // "") as $v
      | {tag: $t, version: $v, component: ($t | rtrimstr($v) | sub("[-_/@]?v?$"; ""))}] as $r
    | (if ($r | length) == 1 then $r else [$r[] | select(.component == $name)] end)
    | if length == 1 then "\(.[0].tag)\t\(.[0].version)" else "" end' <<<"$RELEASES"
}

# verify_artifact <spec> <tag> <name> <version>: 0 served, 1 absent, 2 unreadable.
verify_artifact() {
  case "$1" in
    asset:*) check_url "https://github.com/$RF_REPO/releases/download/$2/$3" ;;
    npm:*) check_npm "$3" "$4" ;;
    pypi:*) check_pypi "$3" "$4" ;;
    ghcr:*) check_ghcr "$3" "$4" ;;
    tofu:*) check_tofu "$3" "$4" ;;
  esac
}

ART_CHECKED=0 ART_BAD=""
verify_artifacts() { # <sha>: one shared deadline; sets ART_BAD to missing | running | unreadable
  local deadline=$((SECONDS + RF_TIMEOUT)) spec line tag version name rc tags
  local specs=()
  specs=(${RF_ARTIFACTS[@]+"${RF_ARTIFACTS[@]}"})
  if [ "${#specs[@]}" -eq 0 ]; then
    if [ "$P_PRIVATE" = true ]; then
      issue WARN private_repository "release assets of a private repository have no public address; none was checked"
      return
    fi
    while IFS= read -r line; do [ -n "$line" ] && specs+=("url:$line"); done \
      <<<"$(jq -r '.[] | .assets[] | "\(.name)\t\(.url)"' <<<"$RELEASES")"
  fi
  # A failed publish run will not add anything, so one look is enough.
  [ "$RUN_STATE" = failed ] && deadline=$SECONDS
  tags=$(jq -c '[.[].tag]' <<<"$RELEASES")
  for spec in ${specs[@]+"${specs[@]}"}; do
    tag="" version="" name="${spec#*:}"
    case "$spec" in
      url:*) spec="asset:${name%%$'\t'*}"; name="${name#*$'\t'}"; tag=- ;;
      asset:*) ;;
      *) if [[ "$name" =~ ^(.+)@([^@/]+)$ ]]; then name="${BASH_REMATCH[1]}"; version="${BASH_REMATCH[2]}"; fi ;;
    esac
    if [ -z "$tag" ]; then
      IFS=$'\t' read -r tag line <<<"$(artifact_release "$name")"
      version="${version:-$line}"
      if [ -z "$tag" ] && { [ -z "$version" ] || [[ "$spec" == asset:* || "$name $version" == *'{tag}'* || "$version" == *'{version}'* ]]; }; then
        line="add @VERSION"
        [[ "$spec" == asset:* ]] && line="without --artifact every asset is checked"
        issue ERROR version_ambiguous "$spec matches none or several of the releases; $line"
        ART_BAD=missing; continue
      fi
      if [[ -z "$version" && "$spec" == asset:* ]]; then
        # The address of an asset holds the tag, not the version.
        if [[ "$name" == *'{version}'* ]]; then
          issue ERROR version_unreadable "tag $tag has no x.y.z version to fill in; write the file name of $spec out"
          ART_BAD=missing; continue
        fi
      elif [ -z "$version" ] || { [ -z "$line" ] && [[ "$version" == *'{version}'* ]]; }; then
        issue ERROR version_unreadable "tag $tag has no x.y.z version; add @VERSION to $spec"
        ART_BAD=missing; continue
      fi
      name="${name//\{version\}/$version}"; name="${name//\{tag\}/$tag}"
      version="${version//\{version\}/$line}"; version="${version//\{tag\}/$tag}"
    fi
    say "checking $spec"
    while :; do
      if [ "$tag" = - ]; then check_url "$name"; rc=$?; else verify_artifact "$spec" "$tag" "$name" "$version"; rc=$?; fi
      if [ "$rc" -eq 0 ] || [ "$SECONDS" -ge "$deadline" ]; then break; fi
      sleep "$RF_POLL"
    done
    if [ "$rc" -eq 0 ]; then
      ART_CHECKED=$((ART_CHECKED + 1))
      kv ARTIFACT "$spec FOUND $ART_URL ($ART_DETAIL)"
      continue
    fi
    if [ "$rc" -eq 2 ]; then
      kv ARTIFACT "$spec UNREADABLE $ART_URL ($ART_DETAIL)"
      issue ERROR artifact_unreadable "$spec: $ART_DETAIL from $ART_URL"
      [ "$ART_BAD" = missing ] || ART_BAD=unreadable
      continue
    fi
    [ "$RUN_STATE" = failed ] || read_runs "$1" "$tags"
    if [ "$RUN_STATE" = running ]; then
      kv ARTIFACT "$spec STILL_RUNNING $ART_URL ($ART_DETAIL)"
      issue WARN artifact_run_running "$spec is not public yet and a run has not finished: $RUN_URL"
      ART_BAD="${ART_BAD:-running}"; continue
    fi
    kv ARTIFACT "$spec MISSING $ART_URL ($ART_DETAIL)"
    issue ERROR artifact_missing "$spec is not at $ART_URL ($ART_DETAIL)"
    ART_BAD=missing
  done
}

# --- run -------------------------------------------------------------------------
echo "=== RELEASE FOLLOW ==="
kv REPO "$RF_REPO"
kv PR "$RF_PR"
read_pr "$RF_PR"
if [[ "$P_REF" == release-please--* ]]; then
  RP="$RF_PR"
else
  [ "$P_STATE" = merged ] || stop MISSING ERROR pr_not_merged "#$RF_PR is $P_STATE; pass a merged PR or the release PR"
  kv MERGE_SHA "$P_SHA"
  wait_for_release_pr "$RF_PR" "$P_SHA" "$P_BASE" "$P_MERGED_AT"
  read_pr "$RP"
fi
kv RELEASE_PR "$RP"
kv RELEASE_PR_TITLE "$(jq -r '.title // ""' <<<"$P" | oneline)"

if [ "$P_STATE" != merged ]; then
  check_release_pr "$RP"
  settle_release_pr "$RP"
fi
if [ "$P_STATE" != merged ]; then
  kv RELEASE_PR_HEAD "$P_HEAD"
  kv RELEASE_PR_MERGE_STATE "$P_MS"
  kv RELEASE_PR_CHECKS "$CI_TOTAL total, $CI_PENDING pending"
  if [ -z "$RF_MERGE" ]; then
    next_cmd "$RP" --merge
    finish RELEASE_PR_READY
  fi
  # Again, on the head about to be merged: it may have moved since the first look.
  # A later move makes the pinned merge fail.
  check_release_pr "$RP"
  merge_release_pr "$RP"
fi

kv RELEASE_SHA "$P_SHA"
next_cmd "$RP"
wait_for_release "$P_SHA" "$P_MERGED_AT"
kv RELEASES "$(jq -r '[.[].tag] | join(",")' <<<"$RELEASES")"
RF_PUBLISH_FAILED=""
[ "$RUN_STATE" = failed ] && RF_PUBLISH_FAILED="$RUN_URL"
[ -z "$TAGS_CUT" ] ||
  issue WARN window_exceeded "tags: looked up the first $TAGS_CUT releases after the merge and there are more, so another release of ${P_SHA:0:8} may be missing from RELEASES="
verify_artifacts "$P_SHA"
kv ARTIFACTS_FOUND "$ART_CHECKED"

if [ -n "$RF_PUBLISH_FAILED" ]; then
  # release-please can fail after it made the release, so a red run is an error
  # only when the artifacts do not prove the release.
  if [ -n "$ART_BAD" ] || [ "$ART_CHECKED" -eq 0 ]; then
    stop FAILED ERROR publish_run_failed "the release exists and a release run failed: $RF_PUBLISH_FAILED"
  fi
  issue WARN publish_run_failed "a release run failed although every checked artifact is public: $RF_PUBLISH_FAILED"
fi
case "$ART_BAD" in
  missing) finish MISSING ;;
  unreadable) finish UNREADABLE ;;
  running) finish STILL_RUNNING ;;
esac
NEXT=""
if [ "$ART_CHECKED" -eq 0 ]; then
  grep -q TYPE=private_repository <<<"$ISSUES" ||
    issue WARN no_artifact_checked "the release has no assets and no --artifact was given; only the release itself was confirmed"
  finish RELEASED
fi
finish SHIPPED
