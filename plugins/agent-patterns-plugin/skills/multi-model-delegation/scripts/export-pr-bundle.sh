#!/usr/bin/env bash
# Export a pull request as files an external model can be given.
#
#   export-pr-bundle.sh --repo <owner/repo> --pr <n>
#                       [--workspace <dir>] [--max-files <n>] [--allow-private]
#
# Writes <workspace>/tmp/pr-review/<owner>-<repo>-<n>/ (workspace: --workspace,
# else the git toplevel, else the current directory):
#   pr.diff         the PR's diff
#   head-files.txt  the changed files at the PR head, one "===== §N path ====="
#                   section each. One file, because a CLAUDE.md or .claude/ from
#                   the PR written under its own name could load as instructions.
#
# A repository that is not public is refused before anything is written, unless
# --allow-private is given. Removed and binary files are left out; a file that
# could not be read, or is over --max-files (default 50, one API call each), is
# listed under ISSUES. Token counts are bytes / 4, rounded up.
#
# GitHub is only read. Exit 0 for OK/WARN, 1 for ERROR. Runs on bash 3.2.
set -uo pipefail

repo="" pr="" workspace="" max_files=50 allow_private=0

fail() {
  echo "=== PR BUNDLE ==="
  echo "STATUS=ERROR"
  printf 'REASON=%.190s\n' "$1"
  echo "ISSUE_COUNT=1"
  echo "=== END PR BUNDLE ==="
  exit 1
}

while [ $# -gt 0 ]; do
  case "$1" in
    --allow-private) allow_private=1; shift; continue ;;
    --repo | --pr | --workspace | --max-files) [ $# -ge 2 ] || fail "missing_value: $1" ;;
    *) fail "unknown_arg: $1" ;;
  esac
  case "$1" in
    --repo) repo="$2" ;;
    --pr) pr="$2" ;;
    --workspace) workspace="$2" ;;
    --max-files) max_files="$2" ;;
  esac
  shift 2
done

[[ "$repo" =~ ^[A-Za-z0-9_-]+/[A-Za-z0-9._-]+$ ]] || fail "bad_repo: --repo must be owner/repo"
[[ "$pr" =~ ^[0-9]+$ ]] || fail "bad_pr: --pr must be a number"
[[ "$max_files" =~ ^[0-9]+$ ]] || fail "bad_max_files: --max-files must be a number"
command -v gh >/dev/null 2>&1 || fail "missing_tool: gh"
[ -n "$workspace" ] || workspace=$(git rev-parse --show-toplevel 2>/dev/null) || workspace=$PWD
workspace=$(cd "$workspace" 2>/dev/null && pwd) || fail "bad_workspace: not a directory"

scratch=$(mktemp -d "${TMPDIR:-/tmp}/export-pr-bundle.XXXXXX") || fail "mktemp_failed: no scratch directory"
trap 'rm -rf "$scratch"' EXIT
err="$scratch/err"
gh_error() { head -1 "$err"; }

pull=$(gh api "repos/$repo/pulls/$pr" --jq '"\(.head.sha) \(.base.repo.visibility // "unknown")"' 2>"$err") \
  || fail "pr_fetch_failed: $(gh_error)"
head_sha=${pull%% *}
visibility=${pull##* }
if [ "$visibility" != public ] && [ "$allow_private" = 0 ]; then
  fail "not_public: $repo is $visibility; an external model is a third party. Use a Claude reviewer, or --allow-private when the user has said this code may go to this model"
fi

# One "path<TAB>URL-encoded path" line per file that exists at the head.
gh api --paginate "repos/$repo/pulls/$pr/files?per_page=100" \
  --jq '.[] | select(.status != "removed") | "\(.filename)\t\(.filename | split("/") | map(@uri) | join("/"))"' \
  >"$scratch/files" 2>"$err" || fail "file_list_failed: $(gh_error)"
gh pr diff "$pr" -R "$repo" >"$scratch/pr.diff" 2>"$err" || fail "diff_fetch_failed: $(gh_error)"

: >"$scratch/head-files.txt"
: >"$scratch/issues"
listed=0 bundled=0 binary=0
while IFS=$'\t' read -r file_path encoded; do
  listed=$((listed + 1))
  if [ "$listed" -gt "$max_files" ]; then
    printf 'over_max_files\t%s\n' "$file_path" >>"$scratch/issues"
  elif ! gh api "repos/$repo/contents/$encoded?ref=$head_sha" \
    -H "Accept: application/vnd.github.raw+json" >"$scratch/blob" 2>"$err" </dev/null; then
    printf 'fetch_failed\t%s\n' "$file_path" >>"$scratch/issues"
  elif [ -s "$scratch/blob" ] && ! LC_ALL=C grep -qI '' "$scratch/blob"; then
    binary=$((binary + 1))
  else
    bundled=$((bundled + 1))
    {
      printf '===== §%d %s =====\n' "$bundled" "$file_path"
      cat "$scratch/blob"
      printf '\n'
    } >>"$scratch/head-files.txt"
  fi
done <"$scratch/files"

parent="$workspace/tmp/pr-review"
bundle_dir="$parent/${repo/\//-}-$pr"
rm -rf "$bundle_dir"
mkdir -p "$bundle_dir" || fail "mkdir_failed: $bundle_dir"
echo '*' >"$parent/.gitignore"
cp "$scratch/pr.diff" "$scratch/head-files.txt" "$bundle_dir/" || fail "write_failed: $bundle_dir"

tokens() { echo $((($(wc -c <"$1") + 3) / 4)); }
diff_tokens=$(tokens "$bundle_dir/pr.diff")
head_tokens=$(tokens "$bundle_dir/head-files.txt")
issue_count=$(($(wc -l <"$scratch/issues")))

echo "=== PR BUNDLE ==="
echo "VISIBILITY=$visibility"
echo "HEAD_SHA=$head_sha"
echo "BUNDLE_DIR=$bundle_dir"
echo "FILES_BUNDLED=$bundled"
echo "FILES_BINARY=$binary"
echo "DIFF_TOKENS=$diff_tokens"
echo "HEAD_FILES_TOKENS=$head_tokens"
echo "EST_TOKENS=$((diff_tokens + head_tokens))"
if [ "$issue_count" -eq 0 ]; then
  echo "STATUS=OK"
  echo "ISSUE_COUNT=0"
else
  IFS=$'\t' read -r first_type first_path <"$scratch/issues"
  more=""
  [ "$issue_count" -eq 1 ] || more=" (+$((issue_count - 1)) more)"
  echo "STATUS=WARN"
  printf 'REASON=%.170s%s\n' "$first_type: $first_path" "$more"
  echo "ISSUE_COUNT=$issue_count"
  echo "ISSUES:"
  while IFS=$'\t' read -r issue_type issue_path; do
    echo "  - SEVERITY=WARN TYPE=$issue_type MSG=$issue_path"
  done <"$scratch/issues"
fi
echo "=== END PR BUNDLE ==="
