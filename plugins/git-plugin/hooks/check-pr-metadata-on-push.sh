#!/usr/bin/env bash
# shellcheck disable=SC1091  # sourced file is resolved at run time
# PreToolUse hook for Bash tool - reminds to check PR title/description on push
#
# When pushing to a branch with an existing PR, checks whether the PR title
# and description still align with the commits being pushed. Blocks with
# guidance showing current PR metadata and recent commits for review.
#
# Strategy:
# 1. Guard: only fires on git push commands
# 2. Check if gh CLI is available
# 3. Detect the target branch from the push command or current branch
# 4. Check if an open PR exists for that branch
# 5. If PR exists, gather PR title/body and recent commits
# 6. Block with a message showing both for Claude to review alignment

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

# Guard: only for git push commands
if [ -z "$COMMAND" ]; then exit 0; fi

# Decide the trigger on parsed command nodes, not on the raw string (#2737):
# `gh issue comment --body "run git push later"`, a commit message or a heredoc
# body that merely MENTIONS a push used to fire the full block. See
# lib/parsed-commands.sh. Cheap textual prefilter first: every invocation the
# parser can find spells both words, so most Bash calls never start a parser.
#
# PARSED=1 means the parser decided; PUSH_CMD is then the last `git … push`
# invocation rebuilt from its argument vector (quotes removed, git's global
# options dropped), and PUSH_DIR its `git -C <dir>`, if any. Without a usable
# parser (ast-grep absent, erroring, or the library missing from a partial
# install) the original raw-text regex decides — this is a check that fired
# everywhere before, so it keeps firing rather than going silent.
if ! grep -q 'git' <<<"$COMMAND" || ! grep -q 'push' <<<"$COMMAND"; then exit 0; fi
PARSED=0
PUSH_CMD=""
PUSH_DIR=""
PC_LIB_MISSING=0
# shellcheck source=plugins/git-plugin/hooks/lib/parsed-commands.sh
. "$(dirname "$0")/lib/parsed-commands.sh" 2>/dev/null || PC_LIB_MISSING=1
if [ "$PC_LIB_MISSING" = 0 ] && pc_scan "$COMMAND"; then
    PARSED=1
    if ! pc_find_git 'push'; then exit 0; fi
    last=$((${#PC_HIT_SUB[@]} - 1))
    PUSH_CMD="git push"
    while IFS= read -r -d "$PC_SEP" arg; do
        PUSH_CMD+=" $arg"
    done <<<"${PC_HIT_ARGS[last]}"
    PUSH_DIR=${PC_HIT_C[last]}
elif ! grep -qE '(^|\s|&&\s*|;\s*)git\s+push\b' <<<"$COMMAND"; then
    exit 0
fi

# `git -C <dir> push` writes the repo at <dir>, not the hook's cwd.
if [ -n "$PUSH_DIR" ]; then
    case "$PUSH_DIR" in
        /*) CWD="$PUSH_DIR" ;;
        *) [ -n "$CWD" ] && CWD="$CWD/$PUSH_DIR" ;;
    esac
fi

# Guard: branch deletions carry nothing to reconcile (issue #2351).
# `git push origin --delete <b>`, `git push origin -d <b>`, and the
# colon-prefix refspec `git push origin :<b>` all push zero commits, so
# none of the three checks below (title accuracy, description currency,
# issue references) has anything to act on. Deleting a merged branch is
# routine post-merge cleanup, and blocking it only leaves stale branches
# behind — the opposite of this hook's intent.
#
# Scoped to the `git push` segment (the last one, matching the branch
# detection below) so a `-d` or a leading `:` elsewhere in a chained
# command — `git push origin feat && rmdir -d /tmp/x` — cannot exempt a
# real commit push. When parsed, the segment IS that invocation's own
# argument list.
if [ "$PARSED" = 1 ]; then
    PUSH_SEGMENT=$PUSH_CMD
else
    PUSH_SEGMENT=$(printf '%s' "$COMMAND" | perl -ne '
        next unless /.*(git\s+push\b.*)$/;
        my $seg = $1;
        # Trim anything after the push at the next shell separator
        $seg =~ s/\s*(?:&&|\|\||;|\|).*$//;
        print $seg;
    ' 2>/dev/null || true)
fi
if [ -n "$PUSH_SEGMENT" ] && printf '%s' "$PUSH_SEGMENT" \
    | grep -qE '(^|[[:space:]])(--delete|-d|\+?:[^[:space:]]+)([[:space:]]|$)'; then
    exit 0
fi

# Guard: skip if not in a git repo
if [ -z "$CWD" ] || ! git -C "$CWD" rev-parse --git-dir >/dev/null 2>&1; then exit 0; fi

# Guard: skip if gh CLI is not available
if ! command -v gh >/dev/null 2>&1; then exit 0; fi

# Detect the branch being pushed
# Patterns: git push origin branch, git push -u origin branch, git push (current branch)
PUSH_BRANCH=""

# Try to extract explicit branch name from command (last non-flag argument after remote)
# Handles: git push origin branch, git push -u origin branch, git push origin HEAD:branch
# Parsed: read the push invocation itself, so a later quoted mention of
# `git push` cannot be mistaken for the arguments (#2737).
PUSH_BRANCH=$(echo "${PUSH_CMD:-$COMMAND}" | perl -ne '
    # Remove git push prefix and flags
    s/.*git\s+push\s+//;
    # Remove common flags
    s/\s+--[a-z-]+(?:=\S+)?//g;
    s/\s+-[a-zA-Z]+//g;
    # What remains should be [remote] [refspec]
    my @parts = split /\s+/;
    if (scalar @parts >= 2) {
        my $ref = $parts[1];
        # Handle HEAD:refs/heads/branch or HEAD:branch
        if ($ref =~ /:(.+)/) {
            my $target = $1;
            $target =~ s|^refs/heads/||;
            print $target;
        } else {
            print $ref;
        }
    }
' 2>/dev/null || true)

# Fall back to current branch
if [ -z "$PUSH_BRANCH" ]; then
    PUSH_BRANCH=$(git -C "$CWD" symbolic-ref --short HEAD 2>/dev/null || true)
fi

# Guard: no branch detected
if [ -z "$PUSH_BRANCH" ]; then exit 0; fi

# Check for an existing open PR on this branch
PR_JSON=$(gh pr view "$PUSH_BRANCH" --repo "$(git -C "$CWD" remote get-url origin 2>/dev/null || true)" --json title,body,number,url,updatedAt,state,baseRefName 2>/dev/null || true)

# Guard: no open PR for this branch
if [ -z "$PR_JSON" ] || [ "$PR_JSON" = "null" ]; then exit 0; fi

PR_NUMBER=$(echo "$PR_JSON" | jq -r '.number // empty')
PR_TITLE=$(echo "$PR_JSON" | jq -r '.title // empty')
PR_BODY=$(echo "$PR_JSON" | jq -r '.body // empty')
PR_URL=$(echo "$PR_JSON" | jq -r '.url // empty')
PR_UPDATED_AT=$(echo "$PR_JSON" | jq -r '.updatedAt // empty')
PR_STATE=$(echo "$PR_JSON" | jq -r '.state // empty')
PR_BASE=$(echo "$PR_JSON" | jq -r '.baseRefName // empty')

# Guard: couldn't parse PR data
if [ -z "$PR_NUMBER" ] || [ -z "$PR_TITLE" ]; then exit 0; fi

# Guard: only an OPEN PR has metadata worth reconciling (issues #2351, #2545).
#
# `gh pr view <branch>` returns the most recent PR associated with the branch
# *regardless of state*, so both finished states reach here:
#
#   MERGED (#2351) — the metadata is a historical record. Prompting to
#     reconcile it invites rewriting the description of something already
#     reviewed and landed.
#   CLOSED (#2545) — a branch reused after its PR was closed is permanently
#     tripped by that dead PR. Worse, the remedy this hook prescribes ("edit
#     the PR title or body, THEN push") forces editing a closed PR's metadata
#     purely to bump `updatedAt` past the new commit — the only escape, and
#     one that vandalises a closed PR's record to unblock unrelated work.
#
# Enumerate the finished states rather than testing `!= OPEN`, so a response
# with no `state` (an older gh, or a mocked/partial payload) keeps the legacy
# blocking behaviour instead of failing open into a blanket allow.
#
# Read the `state` enum, never a `merged` boolean — there is no such field
# (.claude/rules/gh-json-fields.md).
if [ "$PR_STATE" = "MERGED" ] || [ "$PR_STATE" = "CLOSED" ]; then exit 0; fi

# Resolve the ref to inspect for commits and bypass-timestamp comparison.
# When the push command names a branch other than the running shell's
# current branch (e.g. `git push origin fix/A` from a `fix/B` checkout —
# the default situation under `git-pr-feedback --all` where the
# orchestrator drives multiple worktrees from a main-branch checkout),
# inspecting HEAD shows the wrong commits in the block message and reads
# the wrong author time for the bypass check. Use the pushed branch's
# local ref when it exists; fall back to HEAD for first-time pushes and
# `HEAD:new-branch` refspecs where the local ref hasn't been created yet.
# Regression: see issue #1419.
PUSH_REF="HEAD"
if [ -n "$PUSH_BRANCH" ] && \
   git -C "$CWD" rev-parse --verify --quiet "refs/heads/$PUSH_BRANCH" >/dev/null 2>&1; then
    PUSH_REF="refs/heads/$PUSH_BRANCH"
fi

# Merge-sync exemption (issue #3331, decision 2026-11-21): a push whose new
# commits are ALL merges bringing in the PR's base branch adds nothing for the
# PR body to describe (e.g. `git merge origin/main` to clear a "cannot update
# branch" conflict). "New commits" are those on the pushed ref and on neither
# origin/<branch> nor origin/<base> (the base commits a merge brings in are
# not the branch's own work); a merge
# qualifies when every parent after the first is on origin/<base>, the shape
# `git merge origin/<base>` and GitHub's "Update branch" produce. Any non-merge
# commit, or a merge of some other branch, keeps the check.
#
# Fails toward checking: no baseRefName, no origin/<base> or origin/<branch>
# ref (a first push, where the new-commit set is undefined), or an empty range
# all fall through to the timestamp bypass and the block below. A merge whose
# conflict resolution changes content also passes; the owner accepted that.
# No path allowlist (e.g. regenerated fixtures) by decision.
is_merge_sync_push() {
    local base_ref="refs/remotes/origin/$PR_BASE"
    local upstream_ref="refs/remotes/origin/$PUSH_BRANCH"
    local revs sha first rest p
    [ -n "$PR_BASE" ] || return 1
    git -C "$CWD" rev-parse --verify --quiet "$base_ref" >/dev/null 2>&1 || return 1
    git -C "$CWD" rev-parse --verify --quiet "$upstream_ref" >/dev/null 2>&1 || return 1
    # Exclude origin/<base> too: the merge brings in base commits that are
    # not on origin/<branch> but are not the branch's own work either.
    revs=$(git -C "$CWD" rev-list --parents "$PUSH_REF" "^$upstream_ref" "^$base_ref" 2>/dev/null) || return 1
    [ -n "$revs" ] || return 1
    while read -r sha first rest; do
        [ -n "$sha" ] && [ -n "$first" ] && [ -n "$rest" ] || return 1
        for p in $rest; do
            git -C "$CWD" merge-base --is-ancestor "$p" "$base_ref" 2>/dev/null || return 1
        done
    done <<<"$revs"
    return 0
}
if is_merge_sync_push; then exit 0; fi

# Retry-aware bypass (issue #1041, refined in #1400, cross-branch fix in #1419):
# if the PR was edited after the latest local commit on the pushed branch was
# authored, metadata has demonstrably been reconciled for that branch — let
# the push proceed silently.
#
# Use AUTHOR date (%aI), not committer date (%cI), because `git rebase`
# refreshes committer time to "now" while preserving author time. Without
# this, every rebase invalidates a previously-fired bypass and the agent
# has to make a content-different `gh pr edit` to escape — but
# `gh pr edit --body-file <file>` no-ops when the body is unchanged, so
# the agent ends up trapped (issue #1400).
HEAD_AUTHOR_TIME=$(git -C "$CWD" log -1 --format=%aI "$PUSH_REF" 2>/dev/null || true)
if [ -n "$PR_UPDATED_AT" ] && [ -n "$HEAD_AUTHOR_TIME" ]; then
    iso_to_epoch() {
        # Convert ISO 8601 to epoch seconds. Handles both Z (UTC) and
        # offset (e.g. +03:00) suffixes on BSD date (macOS) and GNU date.
        local iso="$1"
        if [[ "$iso" == *Z ]]; then
            # UTC: parse with TZ=UTC so BSD date doesn't assume local time
            TZ=UTC date -j -f "%Y-%m-%dT%H:%M:%S" "${iso%Z}" "+%s" 2>/dev/null && return 0
        else
            # Has explicit offset like +03:00; BSD date %z wants +0300
            local tz_normalized
            tz_normalized=$(printf '%s' "$iso" | sed -E 's/([+-][0-9]{2}):([0-9]{2})$/\1\2/')
            date -j -f "%Y-%m-%dT%H:%M:%S%z" "$tz_normalized" "+%s" 2>/dev/null && return 0
        fi
        # GNU date (Linux) accepts ISO 8601 directly
        date -d "$iso" "+%s" 2>/dev/null && return 0
        return 1
    }
    PR_UPDATED_TS=$(iso_to_epoch "$PR_UPDATED_AT" || echo "")
    HEAD_AUTHOR_TS=$(iso_to_epoch "$HEAD_AUTHOR_TIME" || echo "")
    if [ -n "$PR_UPDATED_TS" ] && [ -n "$HEAD_AUTHOR_TS" ] && \
       [ "$PR_UPDATED_TS" -gt "$HEAD_AUTHOR_TS" ]; then
        exit 0
    fi
fi

# Get recent commits on the pushed branch (since divergence from default
# branch). Uses PUSH_REF instead of HEAD so the block message shows the
# commits actually being pushed when the current shell is on a different
# branch (issue #1419).
RECENT_COMMITS=""
BASE=$(git -C "$CWD" merge-base "$PUSH_REF" origin/HEAD 2>/dev/null || true)
if [ -n "$BASE" ]; then
    RECENT_COMMITS=$(git -C "$CWD" log --format='  - %s' "${BASE}..${PUSH_REF}" 2>/dev/null | head -20 || true)
fi

# Full SHA of the commit being pushed, so a delegated agent that cannot take
# the bypass can hand it back to its caller verbatim (issue #3331).
PUSH_SHA=$(git -C "$CWD" rev-parse "$PUSH_REF" 2>/dev/null || true)

# Truncate body for display (first 5 non-empty lines)
PR_BODY_PREVIEW=""
if [ -n "$PR_BODY" ]; then
    PR_BODY_PREVIEW=$(echo "$PR_BODY" | grep -v '^$' | head -5)
    BODY_LINES=$(echo "$PR_BODY" | grep -cv '^$' 2>/dev/null || true)
    if [ "$BODY_LINES" -gt 5 ]; then
        PR_BODY_PREVIEW="${PR_BODY_PREVIEW}
  ... (truncated)"
    fi
fi

block "PR METADATA CHECK: You are pushing to a branch with an existing PR.

PR #${PR_NUMBER}: ${PR_TITLE}
${PR_URL}

Current PR description:
${PR_BODY_PREVIEW:-  (empty)}

Commits on this branch:
${RECENT_COMMITS:-  (no commits found)}

Before pushing, verify:
1. PR title still accurately describes the changes (conventional commit format)
2. PR description/summary reflects what the commits actually do
3. Issue references (Closes/Fixes/Resolves #N) are still correct

Timestamps (why a bare re-run won't bypass this check):
  Latest commit authored: ${HEAD_AUTHOR_TIME:-(unknown)}
  PR last updated:        ${PR_UPDATED_AT:-(unknown)}

To bypass: edit the PR title or body so it reflects the new commit, THEN push.
Editing the PR bumps its updatedAt past your commit's author time, which the
hook reads as 'metadata reconciled' and lets the push through on the next attempt.
Re-running the push without editing the PR fires the same block again.
Run gh pr edit as a separate command, not chained with the push: this hook checks before the command runs.

If you are a delegated agent without authority to edit this PR's title/body, do not retry and do not edit the PR: report PR #${PR_NUMBER} and commit ${PUSH_SHA:-(unknown)} to your caller."
