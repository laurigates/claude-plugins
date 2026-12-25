#!/usr/bin/env bash
# cleanup-merged.sh — remove the worktrees and local branches of merged PRs.
#
# Usage:
#   cleanup-merged.sh --root DIR --prs 219,220 [--repo OWNER/REPO] [--apply]
#
#   --root   The local clone (any worktree of it).
#   --prs    The PRs to clean up after, comma-separated. A leading '#' is accepted.
#   --repo   Repository the PRs belong to. Without it, gh resolves it from --root.
#   --apply  Remove and delete. Without it, print what would happen: dry run is
#            the default.
#
# Per PR that reads MERGED on GitHub:
#   - each worktree on the PR's head branch, or on a detached HEAD at the PR's
#     head commit, is removed with `git worktree remove`, never --force;
#   - the local head branch is deleted when its tip is the PR's head commit or an
#     ancestor of it, so every commit it holds is in the merged PR.
# The PR's head commit is fetched from origin (refs/pull/<n>/head) when it is not
# in the clone. A dry run may do that fetch; it changes nothing else.
#
# Everything else is KEPT, with the reason:
#   not_merged        the PR is open, or was closed without a merge
#   protected         a long-lived branch: the default branch, the PR's own base, a
#                     common name (main, develop, staging, release/*, ...), or one
#                     that other PRs were merged into, or that could not be checked
#   head_unavailable  the PR's head commit is not local and could not be fetched
#   moved             the branch has commits the PR does not
#   main_checkout     the branch is checked out in the clone's main checkout
#   locked            git worktree lock, with its reason
#   in_use            the worktree is --root, holds the caller's directory or a
#                     process's working directory, has a rebase, merge or bisect
#                     in progress, or still has the branch
#   nested_repo       another worktree or git repository is inside it
#   dirty             modified, staged or untracked files, or files that
#                     assume-unchanged or skip-worktree hides from git status
#   ignored           ignored files that are neither build output (by name) nor
#                     identical in the main checkout: .env, notes, local data
#   missing           the worktree's directory is gone (git worktree prune)
#   git_refused       git's own refusal, quoted
# `git worktree remove` checks none of nested_repo, hidden edits, a rebase or
# ignored; it deletes them without a word. The ignored paths that do go with a
# removed worktree are counted by WORKTREE_IGNORED_FILES=.
#
# Also reported, without keeping anything:
#   WORKTREE_REFLOG_ONLY=  commits that only the worktree's own HEAD reflog names
#                          (amended away, or made on a detached HEAD). The reflog
#                          goes; `git branch <name> <sha>` keeps one.
#   BRANCH_STASHES=        stashes made on the branch. They stay in the clone.
# Not looked at: refs/worktree/*, config.worktree, a process that holds a file
# open while working elsewhere, and content that a clean filter strips on git add
# (notebook outputs), which git status does not show.
#
# Output: one `=== PR <n> ===` section per PR. WORKTREE= opens each worktree's
# lines, followed by WORKTREE_ACTION=REMOVED|WOULD_REMOVE|KEPT; the branch has
# BRANCH_ACTION=DELETED|WOULD_DELETE|KEPT|NONE and BRANCH_SHA=, the deleted tip
# (`git branch <name> <sha>` restores it). Then a `=== CLEANUP MERGED ===`
# summary in the structured-script-output contract, where a KEPT row is WARN.
#
# IN_USE_CHECK=lsof|proc|none says how working directories were read; `none`
# means processes were not checked.
#
# Runs on bash 3.2 (macOS /bin/bash).
#
# Exit: 0 when STATUS is OK or WARN, 1 on ERROR (a PR that could not be read), 2 on a usage error.

set -uo pipefail

usage_error() {
  echo "=== CLEANUP MERGED ==="
  echo "STATUS=ERROR"
  echo "REASON=usage: $1"
  echo "ISSUE_COUNT=1"
  echo "ISSUES:"
  echo "  - SEVERITY=ERROR TYPE=usage MSG=$1"
  echo "=== END CLEANUP MERGED ==="
  exit 2
}

cm_root=""
cm_prs=""
cm_repo=""
cm_mode="dry-run"
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) sed -n '2,/^# Exit:/p' "$0"; exit 0 ;;
    --apply) cm_mode="apply"; shift; continue ;;
    --root|--prs|--repo) [ $# -ge 2 ] || usage_error "$1 needs a value" ;;
    *) usage_error "unknown argument $1" ;;
  esac
  case "$1" in
    --root) cm_root="$2" ;;
    --prs) cm_prs="$2" ;;
    --repo) cm_repo="$2" ;;
  esac
  shift 2
done

for cm_tool in git gh jq; do
  command -v "$cm_tool" >/dev/null 2>&1 || usage_error "$cm_tool is required"
done
[ -n "$cm_root" ] || usage_error "--root DIR is required"
[ -d "$cm_root" ] || usage_error "--root is not a directory: $cm_root"
# Resolved, because git lists worktrees by their real path.
cm_root=$(git -C "$cm_root" rev-parse --show-toplevel 2>/dev/null) || usage_error "--root is not a git checkout"
cm_root=$(cd -P -- "$cm_root" && pwd -P) || usage_error "cannot resolve --root"
[ -z "$cm_repo" ] || [[ "$cm_repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] || usage_error "--repo must be OWNER/REPO"

cm_pr_list=()
cm_raw=()
[ -n "${cm_prs// /}" ] && IFS=',' read -r -a cm_raw <<<"${cm_prs// /}"
for cm_p in ${cm_raw[@]+"${cm_raw[@]}"}; do
  cm_p="${cm_p#\#}"
  [ -z "$cm_p" ] && continue
  [[ "$cm_p" =~ ^[0-9]+$ ]] || usage_error "--prs entry '$cm_p' is not a PR number"
  cm_pr_list+=("$cm_p")
done
[ "${#cm_pr_list[@]}" -gt 0 ] || usage_error "--prs needs at least one PR number"

cm_here=$(pwd -P)
cm_default=$(git -C "$cm_root" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null)
cm_default="${cm_default#origin/}"
# The first entry is the main checkout.
cm_main=$(git -C "$cm_root" worktree list --porcelain | sed -n '1s/^worktree //p')
# Ignored paths a build or a tool makes again. Anything else counts as the user's.
CM_BUILD_OUTPUT='(^|/)(node_modules|__pycache__|target|dist|build|coverage|htmlcov|\.venv|venv|\.tox|\.nox|\.pytest_cache|\.ruff_cache|\.mypy_cache|\.next|\.nuxt|\.turbo|\.svelte-kit|\.gradle|\.terraform|[^/]*\.egg-info)(/|$)|\.(pyc|tsbuildinfo)$|(^|/)(\.DS_Store|\.coverage)$'

oneline() { tr '\n\r\t' '   ' | tr -s ' ' | sed 's/^ *//; s/ *$//' | cut -c1-160; }

# Every process's working directory, one per line. Without root, both sources
# show only the caller's own processes.
cm_in_use_check=none
cm_cwds=""
if command -v lsof >/dev/null 2>&1; then
  cm_in_use_check=lsof
  cm_cwds=$(lsof -a -d cwd -Fn 2>/dev/null | sed -n 's/^n//p' | sort -u)
  # In some locales lsof prints non-ASCII bytes as \xHH; compare both spellings.
  cm_cwds="$cm_cwds"$'\n'$(printf '%b' "$cm_cwds")
elif [ -d /proc/self/cwd ]; then
  cm_in_use_check=proc
  cm_cwds=$(for cm_l in /proc/[0-9]*/cwd; do readlink "$cm_l" 2>/dev/null; done | sort -u)
fi

# under <dir> <path>: path is dir, or below it. Git can list a worktree by another
# spelling than a process reports: a macOS volume ignores letter case, and pwd -P
# keeps the case it was given. So when the strings differ, path and each directory
# above it are compared with dir by device and inode (-ef).
under() {
  local p="$2"
  if [ "$p" = "$1" ] || [[ "$p" == "$1"/* ]]; then return 0; fi
  while [ -n "$p" ]; do
    if [ "$p" -ef "$1" ]; then return 0; fi
    [[ "$p" == */* ]] || return 1
    p="${p%/*}"
  done
  return 1
}

cm_removed=0
cm_deleted=0
cm_kept=0
cm_errors=()
cm_warns=()
kept() { cm_kept=$((cm_kept + 1)); cm_warns+=("WARN|KEPT|$1|$2"); }

# worktrees_of <branch> <PR head> <branch tip or ""> — "<path>\t<main|linked>\t<lock
# reason, - when unlocked>" for each worktree that belongs to the PR.
worktrees_of() {
  git -C "$cm_root" worktree list --porcelain | awk -v ref="refs/heads/$1" -v head="$2" -v tip="$3" '
    function flush() {
      if (p != "" && (b == ref || (d && (h == head || (tip != "" && h == tip)))))
        printf "%s\t%s\t%s\n", p, (seen == 1 ? "main" : "linked"), (l == "" ? "-" : l)
      p = ""; h = ""; b = ""; d = 0; l = ""
    }
    /^worktree / { flush(); seen++; p = substr($0, 10) }
    /^HEAD /     { h = $2 }
    /^branch /   { b = $2 }
    /^detached$/ { d = 1 }
    /^locked/    { l = (length($0) > 7) ? substr($0, 8) : "no reason given" }
    END { flush() }'
}

# nested_repo <dir>: the first worktree or git repository below dir, bare ones
# included. Fails when part of the tree cannot be read.
nested_repo() {
  local p found
  while IFS= read -r p; do
    if [ "$p" != "$1" ] && under "$1" "$p" && [ -e "$p" ]; then echo "$p"; return 0; fi
  done < <(git -C "$cm_root" worktree list --porcelain | sed -n 's/^worktree //p')
  found=$(find "$1" -mindepth 2 \( -name .git -prune -o -name HEAD \) -print 2>/dev/null) || return 1
  while IFS= read -r p; do
    case "$p" in
      */.git) echo "${p%/.git}"; return 0 ;;
      */HEAD) if [ -d "${p%/HEAD}/objects" ] && [ -d "${p%/HEAD}/refs" ]; then echo "${p%/HEAD}"; return 0; fi ;;
    esac
  done <<<"$found"
}

# hidden_edits <dir>: files present in dir that the index marks assume-unchanged
# or skip-worktree, so git status does not compare them. A name git quotes counts.
hidden_edits() {
  local f
  git -C "$1" -c core.quotePath=false ls-files -v | sed -n 's/^[a-zS] //p' | while IFS= read -r f; do
    if [[ "$f" == \"* ]] || [ -e "$1/$f" ]; then echo "$f"; fi
  done
}

# ignored_only_here <dir>: ignored files that would be lost with dir. A link is
# not followed, so only the link goes.
ignored_only_here() {
  local f dir here
  here=$(cd -P -- "$1" && pwd -P)
  git -C "$1" -c core.quotePath=false ls-files -o -i --exclude-standard | grep -vE "$CM_BUILD_OUTPUT" |
    while IFS= read -r f; do
      if [ -L "$1/$f" ]; then continue; fi
      # A linked directory in the main checkout can make both names one file.
      dir=$(cd -P -- "$(dirname -- "$cm_main/$f")" 2>/dev/null && pwd -P) || dir=""
      if [ -n "$dir" ] && ! under "$here" "$dir" && [ ! -L "$cm_main/$f" ] && cmp -s "$1/$f" "$cm_main/$f"; then continue; fi
      echo "$f"
    done
}

# listed: "<count> path(s): <the first three>" for the lines on stdin.
listed() { awk 'NR <= 3 { l = l (NR > 1 ? ", " : "") $0 } END { if (NR) printf "%d path(s): %s%s\n", NR, l, (NR > 3 ? ", ..." : "") }'; }

# keep_reason <path> <main|linked> <lock reason> <moved text> — why the worktree
# must stay, or nothing. The status read overrides status.showUntrackedFiles=no,
# under which `git worktree remove` deletes untracked files without a word.
keep_reason() {
  local wt="$1" changes cwd found gitdir op
  if [ "$2" = main ]; then echo "main_checkout: switch it to another branch first"; return; fi
  if [ "$3" != "-" ]; then echo "locked: $3"; return; fi
  if [ ! -d "$wt" ]; then echo "missing: the directory is gone; git worktree prune drops the entry"; return; fi
  if under "$wt" "$cm_root"; then echo "in_use: it is the --root checkout"; return; fi
  if under "$wt" "$cm_here"; then echo "in_use: the caller's directory is inside it"; return; fi
  while IFS= read -r cwd; do
    if [ -n "$cwd" ] && under "$wt" "$cwd"; then echo "in_use: a process is working in $cwd"; return; fi
  done <<<"$cm_cwds"
  if [ -n "$4" ]; then echo "$4"; return; fi
  found=$(nested_repo "$wt") || { echo "nested_repo: could not read all of it to look for one"; return; }
  if [ -n "$found" ]; then echo "nested_repo: $found is a worktree or git repository inside it"; return; fi
  changes=$(git -C "$wt" status --porcelain --untracked-files=normal --ignore-submodules=none 2>/dev/null) ||
    { echo "git_refused: git status failed there"; return; }
  if [ -n "$changes" ]; then
    echo "dirty: $(grep -c '' <<<"$changes") changed or untracked path(s)"; return
  fi
  found=$(hidden_edits "$wt" | listed)
  if [ -n "$found" ]; then echo "dirty: assume-unchanged or skip-worktree hides $found"; return; fi
  gitdir=$(git -C "$wt" rev-parse --absolute-git-dir 2>/dev/null) || { echo "git_refused: git rev-parse failed there"; return; }
  for op in rebase-merge rebase-apply sequencer MERGE_HEAD CHERRY_PICK_HEAD REVERT_HEAD BISECT_LOG; do
    if [ -e "$gitdir/$op" ]; then echo "in_use: a git operation is in progress ($op)"; return; fi
  done
  found=$(ignored_only_here "$wt" | listed)
  if [ -n "$found" ]; then echo "ignored: only here, $found"; fi
}

# long_lived <branch> <PR base> [gh repo args...]: why the branch outlives its PR,
# or nothing. A branch PRs were merged into is one whatever its name.
long_lived() {
  local branch="$1" base="$2" into
  shift 2
  case "$branch" in
    main|master|trunk|develop|development|dev|next|staging|stage|production|prod|release|release/*|"$cm_default"|"$base")
      echo "protected: $branch is a long-lived branch"; return ;;
  esac
  if ! into=$(cd "$cm_root" && gh pr list --base "$branch" --state merged --limit 1 --json number "$@" 2>/dev/null) ||
    ! into=$(jq -er 'map("#\(.number)") | join(" ")' <<<"$into"); then
    echo "protected: the PRs merged into $branch could not be read"
  elif [ -n "$into" ]; then
    echo "protected: $into was merged into $branch"
  fi
}

cleanup_pr() {
  local n="$1" j state branch head base tip="" moved="" tip_match="" wt kind lock reason out ignored orphans stashes blocked=0
  local repo_args=()
  [ -n "$cm_repo" ] && repo_args=(-R "$cm_repo")
  echo "PR=$n"
  if ! j=$(cd "$cm_root" && gh pr view "$n" ${repo_args[@]+"${repo_args[@]}"} \
        --json state,headRefName,headRefOid,baseRefName 2>/dev/null) ||
    ! state=$(jq -er '.state' <<<"$j") || ! branch=$(jq -er '.headRefName' <<<"$j") ||
    ! head=$(jq -er '.headRefOid' <<<"$j") || ! base=$(jq -er '.baseRefName' <<<"$j"); then
    echo "ACTION=KEPT"
    echo "REASON=read_failed: gh pr view $n could not be read"
    cm_errors+=("ERROR|read_failed|$n|gh pr view $n could not be read; nothing removed for it")
    return
  fi
  echo "STATE=$state"
  echo "BRANCH=$branch"
  if [ "$state" != MERGED ]; then
    echo "ACTION=KEPT"
    echo "REASON=not_merged: the PR is $state"
    kept "$n" "not_merged: the PR is $state"
    return
  fi

  reason=$(long_lived "$branch" "$base" ${repo_args[@]+"${repo_args[@]}"})
  tip=$(git -C "$cm_root" rev-parse --verify --quiet "refs/heads/$branch^{commit}") || tip=""
  if [ -z "$reason" ]; then
    git -C "$cm_root" cat-file -e "$head^{commit}" 2>/dev/null ||
      git -C "$cm_root" fetch -q --no-tags origin "refs/pull/$n/head" >/dev/null 2>&1
    git -C "$cm_root" cat-file -e "$head^{commit}" 2>/dev/null ||
      reason="head_unavailable: ${head:0:12} is not local and origin did not serve refs/pull/$n/head"
  fi
  if [ -n "$reason" ]; then
    if [ -n "$tip" ]; then
      echo "BRANCH_ACTION=KEPT"
      echo "BRANCH_REASON=$reason"
      kept "$n" "branch $branch: $reason"
    else
      echo "BRANCH_ACTION=NONE"
    fi
    return
  fi

  if [ -n "$tip" ] && ! git -C "$cm_root" merge-base --is-ancestor "$tip" "$head" 2>/dev/null; then
    moved="moved: $(git -C "$cm_root" rev-list --count "$head..$tip" 2>/dev/null) commit(s) on $branch are not in the PR"
  fi
  # A detached worktree at the local tip is the PR's too (update-branch moved the
  # PR head past it), unless the base has that commit: then it is any checkout.
  if [ -n "$tip" ] && [ -z "$moved" ] &&
    ! git -C "$cm_root" merge-base --is-ancestor "$tip" "refs/remotes/origin/$base" 2>/dev/null; then
    tip_match="$tip"
  fi

  while IFS=$'\t' read -r wt kind lock; do
    [ -n "$wt" ] || continue
    echo "WORKTREE=$wt"
    reason=$(keep_reason "$wt" "$kind" "$lock" "$moved")
    if [ -z "$reason" ]; then
      ignored=$(git -C "$wt" status --porcelain --ignored 2>/dev/null | grep -c '^!!')
      orphans=$(git -C "$wt" log -g --format=%H HEAD 2>/dev/null | sort -u |
        git -C "$wt" rev-list --ignore-missing --stdin --not --all "$head" 2>/dev/null | tr '\n' ' ')
      if [ "$cm_mode" = apply ]; then
        if out=$(git -C "$cm_root" worktree remove -- "$wt" 2>&1); then
          echo "WORKTREE_ACTION=REMOVED"
        else
          reason="git_refused: $(oneline <<<"$out")"
        fi
      else
        echo "WORKTREE_ACTION=WOULD_REMOVE"
      fi
    fi
    if [ -n "$reason" ]; then
      echo "WORKTREE_ACTION=KEPT"
      echo "WORKTREE_REASON=$reason"
      kept "$n" "worktree $wt: $reason"
      blocked=1
    else
      echo "WORKTREE_IGNORED_FILES=$ignored"
      [ -n "$orphans" ] && echo "WORKTREE_REFLOG_ONLY=${orphans% }"
      cm_removed=$((cm_removed + 1))
    fi
  done < <(worktrees_of "$branch" "$head" "$tip_match")

  if [ -z "$tip" ]; then echo "BRANCH_ACTION=NONE"; return; fi
  stashes=$(git -C "$cm_root" stash list --format=%gs 2>/dev/null |
    awk -v a="WIP on $branch:" -v b="On $branch:" 'index($0, a) == 1 || index($0, b) == 1 { n++ } END { print n + 0 }')
  [ "$stashes" -gt 0 ] && echo "BRANCH_STASHES=$stashes"
  reason="$moved"
  [ -z "$reason" ] && [ "$blocked" = 1 ] && reason="in_use: its worktree was kept"
  if [ -z "$reason" ]; then
    if [ "$cm_mode" != apply ]; then
      echo "BRANCH_ACTION=WOULD_DELETE"
    elif [ "$(git -C "$cm_root" rev-parse --verify --quiet "refs/heads/$branch")" != "$tip" ]; then
      reason="moved: $branch changed during this run"
    elif out=$(git -C "$cm_root" branch -D -- "$branch" 2>&1); then
      echo "BRANCH_ACTION=DELETED"
    else
      reason="git_refused: $(oneline <<<"$out")"
    fi
  fi
  if [ -n "$reason" ]; then
    echo "BRANCH_ACTION=KEPT"
    echo "BRANCH_REASON=$reason"
    kept "$n" "branch $branch: $reason"
    return
  fi
  echo "BRANCH_SHA=$tip"
  cm_deleted=$((cm_deleted + 1))
}

for cm_n in "${cm_pr_list[@]}"; do
  echo "=== PR $cm_n ==="
  cleanup_pr "$cm_n"
  echo "=== END PR $cm_n ==="
done

# ERROR rows first, so REASON= names the row that set STATUS=.
cm_rows=(${cm_errors[@]+"${cm_errors[@]}"} ${cm_warns[@]+"${cm_warns[@]}"})
if [ "${#cm_errors[@]}" -gt 0 ]; then cm_status=ERROR
elif [ "${#cm_warns[@]}" -gt 0 ]; then cm_status=WARN
else cm_status=OK; fi

echo "=== CLEANUP MERGED ==="
echo "ROOT=$cm_root"
echo "MODE=$cm_mode"
echo "IN_USE_CHECK=$cm_in_use_check"
echo "WORKTREES_REMOVED=$cm_removed"
echo "BRANCHES_DELETED=$cm_deleted"
echo "KEPT=$cm_kept"
echo "STATUS=$cm_status"
if [ "$cm_status" != OK ]; then
  IFS='|' read -r _ cm_type cm_n cm_msg <<<"${cm_rows[0]}"
  cm_reason="$cm_type: #$cm_n $(oneline <<<"$cm_msg" | cut -c1-150)"
  [ "${#cm_rows[@]}" -gt 1 ] && cm_reason="$cm_reason (+$((${#cm_rows[@]} - 1)) more)"
  echo "REASON=$cm_reason"
fi
echo "ISSUE_COUNT=${#cm_rows[@]}"
if [ "${#cm_rows[@]}" -gt 0 ]; then
  echo "ISSUES:"
  for cm_r in "${cm_rows[@]}"; do
    IFS='|' read -r cm_sev cm_type cm_n cm_msg <<<"$cm_r"
    echo "  - SEVERITY=$cm_sev TYPE=$cm_type PR=$cm_n MSG=$(oneline <<<"$cm_msg")"
  done
fi
echo "=== END CLEANUP MERGED ==="

[ "$cm_status" = ERROR ] && exit 1
exit 0
