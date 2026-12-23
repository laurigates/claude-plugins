#!/usr/bin/env bash
# Fail when a skill, agent, or hook teaches a commit message that carries a
# GitHub closing keyword ("Fixes #N", "Closes #N", "Resolves #N").
#
# Background (#3801): GitHub closes an issue when a commit whose message
# carries a closing keyword plus a reference lands on the default branch,
# whatever the PR body says. Under squash with COMMIT_MESSAGES every branch
# commit message lands in the squash body, so an agent following a skill's
# `Fixes #123` commit example closed an issue the PR body only referenced. The
# git-plugin skills and the bash-antipatterns hook message taught that example
# in a dozen places. Closing keywords belong in the PR body; commit messages use
# `Refs #N`. laurigates/.github's no-closing-keywords commit-msg hook enforces
# the rule on real commits; this guard keeps the examples from teaching the
# opposite.
#
# What counts as a commit message: inside a fenced code block of skill or agent
# markdown (fence lines come from scripts/lib/extract-md-elements.py, never a
# hand-rolled fence toggle), and inside a non-test hook script, the region
# that starts at a line containing `git commit` and ends at a heredoc
# terminator (`EOF`) or at a line ending in a double quote (the closing quote
# of `-m "..."`). A PR body in the same fence (`gh pr create --body ...`) lies
# outside that region and may close issues.
#
# The keyword pattern mirrors laurigates/.github
# .github/actions/closing-keyword-check/check.sh; change both together.
#
# Usage:
#   bash scripts/check-commit-closing-keywords.sh [--project-dir <path>]
#
# Exit codes:
#   0 - no commit-message example carries a closing keyword
#   1 - at least one does, or the scan found nothing to scan
#   2 - unknown argument

set -uo pipefail

# Matched against the lowercased line; `#n` is the placeholder skills write for a number.
PATTERN='(^|[^[:alnum:]_])(close[sd]?|fix(e[sd])?|resolve[sd]?):?([[:space:]]*#([0-9]+|n([^[:alnum:]_]|$))|[[:space:]]+([[:alnum:]_.-]+/[[:alnum:]_.-]+#([0-9]+|n([^[:alnum:]_]|$))|https?://github\.com/[^/[:space:]]+/[^/[:space:]]+/(issues|pull)/[0-9]+|gh-[0-9]+))'

proj_dir=""
while [ $# -gt 0 ]; do
  case "$1" in
    --project-dir) proj_dir="$2"; shift 2 ;;
    *)
      echo "check-commit-closing-keywords.sh: unknown argument: $1" >&2
      echo "Usage: check-commit-closing-keywords.sh [--project-dir <path>]" >&2
      exit 2
      ;;
  esac
done
[ -n "$proj_dir" ] || proj_dir="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
# Relative paths from inside the root, so the worktree prune cannot match the
# root itself (check-subagent-types.sh, #2219).
cd "$proj_dir" || { echo "check-commit-closing-keywords.sh: cannot cd to $proj_dir" >&2; exit 2; }
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
extractor="$script_dir/lib/extract-md-elements.py"

md_files=()
sh_files=()
while IFS= read -r -d '' f; do
  case "$f" in
    *.md) md_files+=("${f#./}") ;;
    *.sh) sh_files+=("${f#./}") ;;
  esac
done < <(find . -mindepth 1 \
  \( -path '*/.claude/worktrees' -o -path '*/dist' -o -path '*/node_modules' -o -path './.git' \) -prune -o \
  -type f \( \
    -path './plugins/*-plugin/skills/*.md' -o \
    -path './plugins/*-plugin/agents/*.md' -o \
    \( -path './plugins/*-plugin/hooks/*.sh' -a ! -name 'test-*' \) \
  \) -print0)

# The commit-message region state machine. Input: "<file>\t<line>\t<text>".
# A gap in line numbers, or a new file, starts a new block (adjacent fences are
# separated by their delimiter lines, so a gap always falls between them).
# shellcheck disable=SC2016  # awk program, not shell
REGION_AWK='
BEGIN { FS = "\t" }
{
  file = $1; line = $2 + 0
  text = $0; sub(/^[^\t]*\t[^\t]*\t/, "", text)
  if (file != pfile || line != pline + 1) inside = 0
  pfile = file; pline = line
  if (!inside && text ~ /git commit/) inside = 1
  if (inside) {
    low = tolower(text)
    if (match(low, pat)) print file "\t" line "\t" text
    if (text ~ ("^[[:space:]]*" q "?EOF" q "?[[:space:]]*$") || text ~ /"[[:space:]]*$/ || text ~ /^[[:space:]]*\)"/) inside = 0
  }
}'

hits=""
if [ ${#md_files[@]} -gt 0 ]; then
  if ! fence_rows="$(uv run --quiet --script "$extractor" --types fence_line "${md_files[@]}" 2>/dev/null)"; then
    echo "=== COMMIT CLOSING KEYWORDS ==="
    echo "STATUS=ERROR"
    echo "REASON=extractor_failed: $extractor did not run (needs uv)"
    echo "ISSUE_COUNT=1"
    echo "ISSUES:"
    echo "  - SEVERITY=ERROR TYPE=extractor_failed MSG=$extractor did not run (needs uv)"
    echo "=== END COMMIT CLOSING KEYWORDS ==="
    exit 1
  fi
  # fence_line TSV: fence_line, file, line, language, text
  hits+="$(awk -F'\t' 'BEGIN{OFS="\t"} $1=="fence_line"{t=$0; sub(/^[^\t]*\t[^\t]*\t[^\t]*\t[^\t]*\t/,"",t); print $2,$3,t}' <<<"$fence_rows" \
    | awk -v pat="$PATTERN" -v q="'" "$REGION_AWK")"
fi
for f in ${sh_files[@]+"${sh_files[@]}"}; do
  out="$(awk -v f="$f" 'BEGIN{OFS="\t"} {print f, NR, $0}' "$f" | awk -v pat="$PATTERN" -v q="'" "$REGION_AWK")"
  [ -n "$out" ] && hits+=$'\n'"$out"
done
hits="$(sed '/^$/d' <<<"$hits")"

scanned=$(( ${#md_files[@]} + ${#sh_files[@]} ))
count=0
[ -n "$hits" ] && count=$(wc -l <<<"$hits" | tr -d ' ')

echo "=== COMMIT CLOSING KEYWORDS ==="
echo "FILES_SCANNED=$scanned"
echo "CLOSING_KEYWORDS_IN_COMMITS=$count"
if [ "$scanned" -eq 0 ]; then
  echo "STATUS=ERROR"
  echo "REASON=nothing_scanned: no skill, agent or hook files discovered under $proj_dir"
  echo "ISSUE_COUNT=1"
  echo "ISSUES:"
  echo "  - SEVERITY=ERROR TYPE=nothing_scanned MSG=no skill, agent or hook files discovered"
  echo "=== END COMMIT CLOSING KEYWORDS ==="
  exit 1
fi
if [ "$count" -eq 0 ]; then
  echo "STATUS=OK"
  echo "ISSUE_COUNT=0"
  echo "=== END COMMIT CLOSING KEYWORDS ==="
  exit 0
fi
first="$(head -n1 <<<"$hits")"
echo "STATUS=ERROR"
echo "REASON=closing_keyword_in_commit: ${first%%$'\t'*}:$(cut -f2 <<<"$first")$([ "$count" -gt 1 ] && echo " (+$((count - 1)) more)")"
echo "ISSUE_COUNT=$count"
echo "ISSUES:"
while IFS=$'\t' read -r file line text; do
  echo "  - SEVERITY=ERROR TYPE=closing_keyword_in_commit FILE=$file LINE=$line TEXT=$(sed -E 's/^[[:space:]]+//' <<<"$text")"
done <<<"$hits"
echo "FIX: a commit message uses 'Refs #N'; put 'Fixes #N' / 'Closes #N' in the PR body (a commit keyword closes the issue whatever the PR body says, #3801)."
echo "=== END COMMIT CLOSING KEYWORDS ==="
exit 1
