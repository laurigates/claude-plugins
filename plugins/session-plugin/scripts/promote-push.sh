#!/usr/bin/env bash
#
# promote-push.sh — push a finished branch from a throwaway clone, open its PR,
# and say whether the clone may be removed.
#
# session-distill runs it as the last step of a [PROMOTE] hand-off. The clone is
# the only copy of the work, so CLONE_REMOVABLE=true is printed only after the
# PR on GitHub shows the clone's own HEAD and the same number of commits.
#
# Usage:
#   bash promote-push.sh --clone <dir> --title <title> --body-file <file> [--label <label>]...
#
# The repository and the base branch come from the clone's origin. A second run
# after a failure is safe: the push is a no-op and an open PR for the branch is
# reused (its title, body and labels stay as they are).
#
# OUTCOME=   STATUS   exit  meaning
#   OPENED     OK        0  PR read back and complete; CLONE_REMOVABLE=true
#   OPENED     WARN      0  PR complete, but the clone holds other work: keep it.
#                           IGNORED= lists gitignored files, the first 20
#   REFUSED    ERROR     1  nothing pushed: no commits over the base, changes
#                           outside a commit, a default branch or a detached HEAD
#   FAILED     ERROR     1  a push, PR or read-back step failed: keep the clone
# A usage error exits 2.
set -uo pipefail
# A hook's exported git environment would answer for the wrong repository.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
export GIT_TERMINAL_PROMPT=0

gh_bin="${PROMOTE_PUSH_GH_BIN:-gh}"
fields=""
field() { fields="${fields}$1=$2"$'\n'; }

finish() { # status exit-code removable [type message]
  local reason
  echo "=== PROMOTE PUSH ==="
  printf '%s' "$fields"
  echo "CLONE_REMOVABLE=$3"
  echo "STATUS=$1"
  if [ "$1" = OK ]; then
    echo "ISSUE_COUNT=0"
  else
    reason=$(tr -s '[:space:]' ' ' <<<"$4: $5"); reason="${reason% }"
    echo "REASON=${reason:0:180}"
    echo "ISSUE_COUNT=1"
    echo "ISSUES:"
    echo "  - SEVERITY=$1 TYPE=$4 MSG=${reason#*: }"
  fi
  echo "=== END PROMOTE PUSH ==="
  exit "$2"
}
usage_error() { finish ERROR 2 false usage "$1"; }
refuse() { field OUTCOME REFUSED; finish ERROR 1 false "$1" "$2"; }
failed() { field OUTCOME FAILED; finish ERROR 1 false "$1" "$2"; }

clone="" title="" body=""
labels=()
while [ $# -gt 0 ]; do
  case "$1" in
    --clone|--title|--body-file|--label) ;;
    *) usage_error "unknown argument $1" ;;
  esac
  [ $# -ge 2 ] || usage_error "$1 needs a value"
  case "$1" in
    --clone) clone="$2" ;;
    --title) title="$2" ;;
    --body-file) body="$2" ;;
    --label) labels+=(--label "$2") ;;
  esac
  shift 2
done
{ [ -n "$clone" ] && top=$(git -C "$clone" rev-parse --show-toplevel 2>/dev/null); } \
  || usage_error "--clone <dir> is required and must be a git checkout"
[ -n "$title" ] || usage_error "--title <title> is required"
[ -s "$body" ] || usage_error "--body-file <file> is required and must not be empty"
field CLONE "$top"
g() { git -C "$top" "$@"; }

# --- refuse before anything leaves the machine -------------------------------
branch=$(g symbolic-ref -q --short HEAD) || refuse detached_head "HEAD is on no branch"
base=$(g symbolic-ref -q --short refs/remotes/origin/HEAD); base="${base#origin/}"
: "${base:=main}"
field BRANCH "$branch"
field BASE "$base"
case "$branch" in
  "$base"|main|master) refuse default_branch "$branch is a default branch; commit on a feature branch" ;;
esac

# The raw config value: `git remote get-url` applies insteadOf rewrites.
repo=$(g config --get remote.origin.url | sed -nE 's#^(https://([^/@]+@)?github\.com/|(ssh://)?git@github\.com[:/])([^/]+/[^/]+)$#\4#p')
repo="${repo%.git}"
[ -n "$repo" ] || refuse not_github "origin is not a github.com repository"
field REPO "$repo"

changes=$(g status --porcelain --untracked-files=all) || refuse status_failed "git status failed"
if [ -n "$changes" ]; then
  refuse uncommitted_changes "$(grep -c '^[^ ?]' <<<"$changes") staged, $(grep -c '^[^?][^ ]' <<<"$changes") unstaged, $(grep -c '^??' <<<"$changes") untracked; commit them first"
fi

head=$(g rev-parse HEAD)
ahead=$(g rev-list --count "origin/$base..HEAD" 2>/dev/null) || refuse no_base "origin/$base does not exist in the clone"
field COMMITS "$ahead"
[ "$ahead" -gt 0 ] || refuse no_commits "$branch has no commit over origin/$base; the commit did not happen"
while IFS= read -r line; do field COMMIT "$line"; done < <(g log --format='%h %s' "origin/$base..HEAD")

# --- push, open, read back ----------------------------------------------------
work=$(mktemp -d) || failed tmp_failed "mktemp -d failed"
[ -n "$work" ] || failed tmp_failed "mktemp -d printed no path"
trap 'rm -rf "$work"' EXIT
hub() { GH_HOST=github.com "$gh_bin" "$@" 2>"$work/err"; }
last_error() { tail -1 "$work/err"; }

g push -q -u origin "refs/heads/$branch:refs/heads/$branch" 2>"$work/err" >&2 \
  || failed push_failed "$(grep -v '^$' "$work/err" | tail -1)"

url=$(hub pr list -R "$repo" --head "$branch" --state open --json url,isCrossRepository \
  --jq 'map(select(.isCrossRepository | not)) | .[0].url // ""') || failed pr_query_failed "$(last_error)"
if [ -z "$url" ]; then
  url=$(hub pr create -R "$repo" --base "$base" --head "$branch" --title "$title" --body-file "$body" \
    ${labels[@]+"${labels[@]}"}) || failed pr_create_failed "$(last_error)"
fi
field PR_URL "$url"

seen=$(hub pr view "$url" --json headRefOid,commits --jq '"\(.headRefOid) \(.commits | length)"') \
  || failed readback_failed "$(last_error)"
field PR_COMMITS "${seen#* }"
[ "$seen" = "$head $ahead" ] \
  || failed pr_mismatch "the PR shows ${seen#* } of $ahead commits, head ${seen%% *}; the clone has $head"

# --- anything else only this clone holds ----------------------------------------
field OUTCOME OPENED
# $head is on GitHub; a --single-branch clone has no tracking ref that says so.
other=$(g rev-list --count --branches --not --remotes "$head")
stashes=$(g stash list | grep -c .)
worktrees=$(g worktree list --porcelain | grep -c '^worktree ')
# Neither `git status` nor `git add <dir>` mentions an ignored file, so one that
# belongs in the commit is easy to miss. Caches are rebuilt, not work.
caches=()
for name in node_modules .venv venv __pycache__ .pytest_cache .ruff_cache .mypy_cache; do
  caches+=(":(exclude,glob)**/$name/**")
done
ignored=$(g ls-files --others --ignored --exclude-standard -- . "${caches[@]}" ':(exclude,glob)**/.DS_Store') \
  || ignored="(git ls-files failed)"
while IFS= read -r line; do [ -z "$line" ] || field IGNORED "$line"; done < <(head -20 <<<"$ignored")
if [ "$other" != 0 ] || [ "$stashes" != 0 ] || [ "$worktrees" != 1 ] || [ -n "$ignored" ]; then
  finish WARN 0 false other_work "the clone also holds $other unpushed commits on other branches, $stashes stashes, $((worktrees - 1)) linked worktrees and $(grep -c . <<<"$ignored") gitignored files"
fi
finish OK 0 true
