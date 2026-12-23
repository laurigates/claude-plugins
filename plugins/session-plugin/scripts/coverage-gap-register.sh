#!/usr/bin/env bash
# shellcheck disable=SC2016  # the single-quoted $slug/$run are jq variables
#
# coverage-gap-register.sh — record an operation no skill covers as a comment on
# the one standing "Coverage gaps:" issue, and list what is already there.
#
# session-distill runs it. A gap is one comment per run; the same slug from two
# distinct runs makes the gap ready for a [PROMOTE] proposal. The script never
# creates an issue.
#
# Usage:
#   bash coverage-gap-register.sh --list
#   bash coverage-gap-register.sh --record <file> --session-id <id> --deny-file <file>
#       [--approved] [--project-dir <path>] [--home-dir <path>]
#
# The register is the open issue labelled `epic` whose title starts with
# "Coverage gaps:" in the repository session-plugin's own plugin.json names.
#
# --record posts without a question only when both hold:
#   - check-issue-draft.sh --audience public returns OK for the record. The
#     deny file must be readable and list a term, or --record is a usage error;
#   - every remote of the calling repository (--project-dir, default the current
#     directory) is on github.com and belongs to the register's owner. Another
#     owner, another host or no remote at all is DEFERRED.
# --approved means the user selected this record in session-end's question: it
# lifts the owner rule and accepts WARN findings. An ERROR finding always blocks.
#
# The posted comment starts with two machine-read lines:
#   gap: <slug>                  [a-z0-9-], 3 to 60 characters
#   run: <12 hex>                a hash of the session id, never the id itself
# A comment whose second line is `resolved: <PR or reason>` closes that slug: it
# is no longer recorded or proposed. Only comments by an OWNER, MEMBER or
# COLLABORATOR are read.
#
# OUTCOME=   STATUS  exit  meaning
#   RECORDED       OK     0  posted; COMMENT_URL, SIGHTINGS, PROMOTE_READY follow
#   DUPLICATE_RUN  OK     0  this run already recorded the slug; nothing posted
#   RESOLVED       OK     0  the slug is closed (RESOLUTION=); nothing posted
#   DEFERRED       WARN   0  needs the user's answer first; no network call made
#   BLOCKED        ERROR  1  the scan found something that must not be public
#   FAILED         ERROR  1  register missing, ambiguous or unreachable, or the post failed
# A usage error exits 2.
set -uo pipefail
# A hook's exported git environment would answer for the wrong repository.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
gh_bin="${COVERAGE_GAP_GH_BIN:-gh}"
TAB=$'\t'
NL=$'\n'

fields=""   # KEY=VALUE lines
issues=""   # SEVERITY<TAB>TYPE<TAB>MSG rows
field() { fields="${fields}$1=$2${NL}"; }
issue() { issues="${issues}$1${TAB}$2${TAB}$3${NL}"; }

finish() { # status exit-code
  local count=0 first reason sev kind msg
  echo "=== COVERAGE GAP REGISTER ==="
  printf '%s' "$fields"
  echo "STATUS=$1"
  if [ "$1" != OK ]; then
    count=$(grep -c . <<<"$issues")
    first=$(grep -m1 "^$1${TAB}" <<<"$issues")
    reason="$(cut -f2 <<<"$first"): $(cut -f3 <<<"$first")"
    reason=$(tr -s '[:space:]' ' ' <<<"$reason"); reason="${reason% }"; reason="${reason:0:180}"
    [ "$count" -gt 1 ] && reason="$reason (+$((count - 1)) more)"
    echo "REASON=$reason"
  fi
  echo "ISSUE_COUNT=$count"
  if [ "$count" -gt 0 ]; then
    echo "ISSUES:"
    while IFS=$'\t' read -r sev kind msg; do
      [ -n "$sev" ] && echo "  - SEVERITY=$sev TYPE=$kind MSG=$msg"
    done <<<"$issues"
  fi
  echo "=== END COVERAGE GAP REGISTER ==="
  exit "$2"
}
usage_error() { issue ERROR usage "$1"; finish ERROR 2; }
failed() { field OUTCOME FAILED; issue ERROR "$1" "$2"; finish ERROR 1; }

mode="" record="" session_id="" deny_file="" project_dir="" home_dir="" approved=false
while [ $# -gt 0 ]; do
  case "$1" in
    --list) mode=list; shift; continue ;;
    --approved) approved=true; shift; continue ;;
    --record|--session-id|--deny-file|--project-dir|--home-dir) ;;
    *) usage_error "unknown argument $1" ;;
  esac
  [ $# -ge 2 ] || usage_error "$1 needs a value"
  case "$1" in
    --record) mode=record; record="$2" ;;
    --session-id) session_id="$2" ;;
    --deny-file) deny_file="$2" ;;
    --project-dir) project_dir="$2" ;;
    --home-dir) home_dir="$2" ;;
  esac
  shift 2
done
: "${project_dir:=$(pwd)}"
: "${home_dir:=$HOME}"
[ -n "$mode" ] || usage_error "--list or --record <file> is required"

slug=""
if [ "$mode" = record ]; then
  [ -f "$record" ] || usage_error "record not found: $record"
  [ -n "$session_id" ] || usage_error "--session-id <id> is required"
  # The scan reads an unreadable or empty file as "no private terms", which is
  # also what a failed `gh repo list > file` leaves. It ignores terms under three
  # characters. An omitted --deny-file fails here too; so does a pipe, which
  # would be empty by the time the scan reads it.
  { [ -f "$deny_file" ] && grep -qE '^[[:space:]]*[^#[:space:]].+[^[:space:]]' "$deny_file" 2>/dev/null; } \
    || usage_error "--deny-file <file> is required: a readable file with at least one term of 3 characters"
  slug=$(sed -n '1s/^gap: \([a-z0-9-]\{3,60\}\)[[:space:]]*$/\1/p' "$record")
  [ -n "$slug" ] || usage_error "the first line must be 'gap: <slug>', the slug 3 to 60 of a-z, 0-9 and -"
  grep -q '^Operation: .' "$record" || usage_error "the record needs an 'Operation: <one line>' line"
fi

# "owner/name" of a github.com URL, empty for anything else. Only the exact host
# counts: an ssh alias or another forge says nothing about who owns the repo.
github_slug() {
  local url="$1" host rest
  case "$url" in
    *://*/*) rest="${url#*://}"; host="${rest%%/*}"; rest="${rest#*/}" ;;
    *:*) host="${url%%:*}"; rest="${url#*:}" ;;
    *) return 0 ;;
  esac
  host="${host##*@}"; host="${host%%:*}"
  [ "$(tr '[:upper:]' '[:lower:]' <<<"$host")" = github.com ] || return 0
  rest="${rest%/}"; rest="${rest%.git}"
  if grep -qE '^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$' <<<"$rest"; then printf '%s' "$rest"; fi
}
owner_of() { local s; s=$(github_slug "$1"); tr '[:upper:]' '[:lower:]' <<<"${s%%/*}"; }

command -v jq >/dev/null 2>&1 || failed jq_missing "jq is not installed"
register_url=$(jq -r '.repository | if type == "object" then .url else . end // ""' "$script_dir/../.claude-plugin/plugin.json" 2>/dev/null)
register_repo=$(github_slug "$register_url")
[ -n "$register_repo" ] || failed register_repo_unknown "plugin.json names no github.com repository"
field REGISTER_REPO "$register_repo"

# --- gates that need no network ----------------------------------------------------
if [ "$mode" = record ]; then
  field GAP "$slug"

  scan=$(bash "$script_dir/check-issue-draft.sh" --draft "$record" --audience public --project-dir "$project_dir" \
    --home-dir "$home_dir" --target-repo "$register_repo" --deny-file "$deny_file" 2>/dev/null)
  while IFS= read -r row; do
    [ -n "$row" ] || continue
    sev="${row#*SEVERITY=}"; sev="${sev%% *}"
    kind="${row#*TYPE=}"; kind="${kind%% *}"
    issue "$sev" "$kind" "line ${row#*LINE=}"
  done < <(grep '^  - SEVERITY=' <<<"$scan")
  case "$(sed -n 's/^STATUS=//p' <<<"$scan")" in
    OK|WARN) ;;
    ERROR) field OUTCOME BLOCKED; finish ERROR 1 ;;
    *) issues=""; failed scan_failed "check-issue-draft.sh gave no verdict" ;;
  esac

  if [ "$approved" = true ]; then
    issues=""
  else
    register_owner=$(owner_of "$register_url")
    # Fetch and push URLs of every remote: a fork of someone else's repository
    # carries that repository's content.
    urls=$(git -C "$project_dir" remote -v 2>/dev/null | awk '{print $2}' | sort -u)
    [ -n "$urls" ] || issue WARN owner_unknown "the calling repository has no remote, so its owner is unknown"
    while IFS= read -r url; do
      [ -n "$url" ] || continue
      owner=$(owner_of "$url")
      if [ -z "$owner" ]; then
        issue WARN owner_unknown "a remote of the calling repository is not a github.com repository"
      elif [ "$owner" != "$register_owner" ]; then
        issue WARN other_owner "the calling repository belongs to $owner, the register to $register_owner"
      fi
    done <<<"$urls"
    if [ -n "$issues" ]; then field OUTCOME DEFERRED; finish WARN 0; fi
  fi
fi

# --- the register ------------------------------------------------------------------
work=$(mktemp -d) || failed tmp_failed "mktemp -d failed"
[ -n "$work" ] || failed tmp_failed "mktemp -d printed no path"
trap 'rm -rf "$work"' EXIT
# The register lives on github.com whatever GH_HOST the calling project uses.
api() { GH_HOST=github.com "$gh_bin" api "$@" 2>"$work/err"; }
api_error() { tail -1 "$work/err" 2>/dev/null; }

api --paginate "repos/$register_repo/issues?labels=epic&state=open&per_page=100" > "$work/issues.json" \
  || failed register_query_failed "$(api_error)"
# --paginate may print one array per page, hence -s and add.
numbers=$(jq -rs '(add // [])[] | select(.pull_request | not)
  | select(.title | startswith("Coverage gaps:")) | .number' "$work/issues.json" 2>/dev/null) \
  || failed register_query_failed "GitHub's issue list could not be parsed"
case "$numbers" in
  "") failed register_missing "no open issue labelled epic has a title starting 'Coverage gaps:'" ;;
  *"$NL"*) failed register_ambiguous "more than one open register: $(tr '\n' ' ' <<<"$numbers")" ;;
esac
field REGISTER_ISSUE "$numbers"

api --paginate "repos/$register_repo/issues/$numbers/comments?per_page=100" > "$work/comments.json" \
  || failed register_query_failed "$(api_error)"
jq -s '
  [ (add // [])[]
    | select(.author_association as $a | ["OWNER", "MEMBER", "COLLABORATOR"] | index($a))
    | .body // "" | gsub("\r"; "")
    | . as $body
    | capture("^gap: (?<slug>[a-z0-9-]{3,60})\n(?<kind>run|resolved): (?<value>[^\n]+)")
    | . + {operation: ([$body | capture("\nOperation: (?<o>[^\n]+)").o] | first // "")} ]
  | group_by(.slug)
  | map({ slug: .[0].slug,
          runs: ([.[] | select(.kind == "run") | .value] | unique),
          resolved: ([.[] | select(.kind == "resolved") | .value] | last),
          operation: ([.[].operation | select(. != "")] | first // "" | gsub("[|\t]"; "/") | .[0:160]) })
' "$work/comments.json" > "$work/gaps.json" 2>/dev/null \
  || failed register_query_failed "the register's comments could not be parsed"

if [ "$mode" = list ]; then
  field GAP_COUNT "$(jq length "$work/gaps.json")"
  while IFS='=' read -r key value; do
    [ -n "$key" ] && field "$key" "$value"
  done < <(jq -r 'to_entries[] | .key as $i | .value
    | "GAP_\($i + 1)=\(.slug)|\(.runs | length)|\(if .resolved then "resolved" else "open" end)|\(.operation)"' "$work/gaps.json")
  finish OK 0
fi

# --- record ------------------------------------------------------------------------
sha256() { if command -v sha256sum >/dev/null 2>&1; then sha256sum; else shasum -a 256; fi; }
run_key=$(printf '%s' "$session_id" | sha256 | cut -c1-12)
grep -qE '^[0-9a-f]{12}$' <<<"$run_key" || failed hash_failed "neither sha256sum nor shasum produced a run key"

gap_query() { jq -r --arg slug "$slug" --arg run "$run_key" "(map(select(.slug == \$slug)) | first // {runs: []}) | $1" "$work/gaps.json"; }
resolution=$(gap_query '.resolved // ""')
if [ -n "$resolution" ]; then
  field OUTCOME RESOLVED
  field RESOLUTION "$resolution"
  finish OK 0
fi

if [ "$(gap_query '.runs | index($run) != null')" = true ]; then
  field OUTCOME DUPLICATE_RUN
else
  { printf 'gap: %s\nrun: %s\n' "$slug" "$run_key"; tail -n +2 "$record"; } > "$work/body.md"
  comment_url=$(api --method POST "repos/$register_repo/issues/$numbers/comments" -F "body=@$work/body.md" --jq .html_url) \
    || failed post_failed "$(api_error)"
  field OUTCOME RECORDED
  field COMMENT_URL "$comment_url"
fi
sightings=$(gap_query '.runs + [$run] | unique | length')
field SIGHTINGS "$sightings"
if [ "$sightings" -ge 2 ]; then field PROMOTE_READY true; else field PROMOTE_READY false; fi
finish OK 0
