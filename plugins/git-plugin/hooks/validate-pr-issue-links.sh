#!/usr/bin/env bash
# PreToolUse hook for Bash tool - validates gh pr create includes issue closing keywords
#
# When creating a PR, checks that the PR body contains GitHub closing keywords
# (Closes #N, Fixes #N, Resolves #N) that auto-close issues when the PR merges.
#
# Strategy:
# 1. Guard: only fires on gh pr create commands
# 2. Extract body from --body-file (most common) or --body flag
# 3. If body has closing keywords, allow immediately
# 4. Check git log for issue references in commits being PR'd
# 5. If commits reference issues but body doesn't, block with guidance
# 6. If no evidence this PR closes specific issues, allow silently

set -euo pipefail

# Block messages end with this plugin's version marker (#3532). Without the
# library the fallback prints the message alone, and the hook still blocks.
_lib="$(dirname "${BASH_SOURCE[0]}")/lib"
# shellcheck source=lib/hook-block.sh
# shellcheck disable=SC1091  # path resolves at runtime, relative to this hook
if [ -r "$_lib/hook-block.sh" ]; then . "$_lib/hook-block.sh"; else hook_block_msg() { printf '%s\n' "$1"; }; fi

block() {
    hook_block_msg "$1" >&2
    exit 2
}

INPUT=$(cat)
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')
CWD=$(echo "$INPUT" | jq -r '.cwd // empty')

# Guard: only for gh pr create commands
#
# Decided on parsed command nodes, not on the raw string (#2737): a commit
# message, a quoted `--body "run gh pr create later"` or a heredoc body that
# merely MENTIONS a PR creation used to run this check — and block, whenever
# the current branch's commits carry a closing keyword. See
# lib/parsed-commands.sh. A cheap textual prefilter runs first so most Bash
# calls never start a parser.
#
# Without a usable parser (ast-grep absent or erroring, or the library missing
# from a partial install) the original raw-text regex decides — this check
# fired everywhere before, so it keeps firing rather than going silent.
if [ -z "$COMMAND" ]; then exit 0; fi
if ! grep -q 'gh' <<<"$COMMAND" || ! grep -q 'create' <<<"$COMMAND"; then exit 0; fi
PC_LIB_MISSING=0
# shellcheck source=plugins/git-plugin/hooks/lib/parsed-commands.sh
. "$(dirname "$0")/lib/parsed-commands.sh" 2>/dev/null || PC_LIB_MISSING=1
if [ "$PC_LIB_MISSING" = 0 ] && pc_scan "$COMMAND"; then
    if ! pc_find_gh_pr_create; then exit 0; fi
elif ! grep -qE '(^|\s)gh\s+pr\s+create' <<<"$COMMAND"; then
    exit 0
fi

# Extract body content from --body-file / -F (preferred pattern for multi-line
# bodies). gh accepts the long form (--body-file <path> or --body-file=<path>)
# and its documented short alias -F, in space (-F <path>), attached (-F<path>),
# and equals (-F=<path>) forms. Uses perl instead of grep -P for macOS BSD grep
# compatibility.
BODY=""
BODY_FILE=""
BODY_FILE_SPECIFIED=false
if grep -qE '(^|[[:space:]])(--body-file([= ]|$)|-F)' <<<"$COMMAND"; then
    BODY_FILE_SPECIFIED=true
    BODY_FILE=$(echo "$COMMAND" | perl -ne 'if (/(?:--body-file[= ]|-F[= ]?)(\S+)/) { print $1; exit; }' 2>/dev/null || true)
    # "-" is the stdin sentinel and cannot be resolved at PreToolUse time.
    if [ -n "$BODY_FILE" ] && [ "$BODY_FILE" != "-" ] && [ -f "$BODY_FILE" ] && [ -r "$BODY_FILE" ]; then
        BODY=$(cat "$BODY_FILE")
    fi
fi

# Fall back to inline --body argument (single-quoted, then double-quoted)
# Uses -0777 to slurp entire input so multi-line body content is matched correctly
if [ -z "$BODY" ] && grep -qE '\-\-body\b' <<<"$COMMAND"; then
    BODY=$(echo "$COMMAND" | perl -0777 -ne "if (/--body '([^']*)'/) { print \$1; }" 2>/dev/null || true)
    if [ -z "$BODY" ]; then
        BODY=$(echo "$COMMAND" | perl -0777 -ne 'if (/--body "([^"]*)"/) { print $1; }' 2>/dev/null || true)
    fi
fi

# Body already has closing keywords — allow
if [ -n "$BODY" ] && grep -qiE '\b(closes?|fixes?|resolves?)[: ]+#[0-9]+' <<<"$BODY"; then
    exit 0
fi

# Safety net: the body may be supplied via a form we cannot resolve at
# PreToolUse time —
#   1. an ANSI-C quoted body:  --body $'## Summary\n\nCloses #42'
#   2. a command substitution: --body "$(cat <<EOF ... Closes #42 ... EOF)"
#   3. a heredoc that writes the --body-file in the SAME compound command, so
#      the file does not exist on disk yet:
#         cat > body.md <<EOF ... Closes #42 ... EOF; gh pr create --body-file body.md
# In every one of these the closing keyword is present literally in the command
# string itself. GitHub honours closing keywords in the PR title as well as the
# body, so a keyword anywhere in the command means the linkage will exist once
# the command runs — allow rather than emit a false-positive block.
#
# Translate literal \n \r \t escape sequences to spaces first: in an ANSI-C
# ($'...') body the keyword can be written as "...\n\nCloses #42", where the
# backslash-n sits directly against "Closes" with no word boundary, defeating
# the \b anchor. Unescaping restores the boundary without weakening the regex
# (which still guards against suffix words like "prefixes"/"discloses").
COMMAND_UNESCAPED=$(printf '%s' "$COMMAND" | sed 's/\\[nrt]/ /g')
if grep -qiE '\b(closes?|fixes?|resolves?)[: ]+#[0-9]+' <<<"$COMMAND_UNESCAPED"; then
    exit 0
fi

# A body-file/-F path was specified but could not be resolved at PreToolUse
# time — the path is the stdin sentinel "-", the file does not exist yet, or it
# is unreadable. We cannot inspect its contents, so the closing keyword may well
# be inside that unresolved file. Defer (exit 0) rather than emit a
# false-positive block (see .claude/rules/hook-block-vs-nudge.md: never
# hard-block on unresolvable input).
if [ "$BODY_FILE_SPECIFIED" = true ] && [ -z "$BODY" ]; then
    exit 0
fi

# Resolve the branch this PR is created FROM: gh pr create --head <branch> /
# -H <branch> names the head branch, which may differ from the current checkout
# (creating a PR for another branch, or local main ahead of origin/HEAD with a
# coworker's unpushed commit). Hardcoding HEAD scans an unrelated commit range
# and attributes those commits' keywords to this PR — a false-positive block
# (same HEAD-vs-named-ref bug class as check-pr-metadata-on-push.sh, #1419).
# gh accepts --head <branch>/--head=<branch> and short -H <branch>/-H=<branch>.
# Uses perl instead of grep -P for macOS BSD grep compatibility, mirroring the
# --body-file/-F parsing above.
HEAD_REF="HEAD"
HEAD_BRANCH=$(echo "$COMMAND" | perl -ne 'if (/(?:--head[= ]|-H[= ]?)(\S+)/) { print $1; exit; }' 2>/dev/null || true)

# Check git log for issue closing keywords in commits being PR'd
# Uses merge-base with origin/HEAD to find commits unique to the head branch
COMMIT_ISSUES=""
if [ -n "$CWD" ] && git -C "$CWD" rev-parse --git-dir >/dev/null 2>&1; then
    # If a --head/-H branch was named, resolve the range against it. The branch
    # may be a local ref not currently checked out; if it doesn't resolve
    # locally, defer safely (exit 0) rather than block on unresolvable input
    # (.claude/rules/hook-block-vs-nudge.md: never hard-block on input we can't
    # inspect).
    if [ -n "$HEAD_BRANCH" ]; then
        if git -C "$CWD" rev-parse --verify --quiet "$HEAD_BRANCH" >/dev/null 2>&1; then
            HEAD_REF="$HEAD_BRANCH"
        else
            exit 0
        fi
    fi
    BASE=$(git -C "$CWD" merge-base "$HEAD_REF" origin/HEAD 2>/dev/null || true)
    if [ -n "$BASE" ]; then
        COMMIT_ISSUES=$(git -C "$CWD" log --format='%s%n%b' "${BASE}..${HEAD_REF}" 2>/dev/null \
            | grep -oiE '\b(closes?|fixes?|resolves?)[: ]+#[0-9]+' \
            | sort -u | head -5 || true)
    fi
fi

# No commit issue references — this PR may not be closing a specific issue, allow
if [ -z "$COMMIT_ISSUES" ]; then
    exit 0
fi

# Commits reference issues but PR body doesn't — block with specific guidance
ISSUE_LIST=$(echo "$COMMIT_ISSUES" | tr '\n' ' ')
ISSUE_LIST=${ISSUE_LIST% }
block "PR ISSUE LINKING: PR body is missing issue closing keywords.

Commits in this branch reference:  ${ISSUE_LIST}

Add closing keywords to the PR body to auto-close issues when the PR merges to the default branch:

  Fixes #N     — for bug fixes
  Closes #N    — for features and resolved issues
  Resolves #N  — for general resolution

For multiple issues, repeat the keyword:
  Fixes #1, Fixes #2

Keywords are case-insensitive. Colons are optional (Closes: #10 works).
Issue auto-close only triggers when merging to the repository's default branch."
