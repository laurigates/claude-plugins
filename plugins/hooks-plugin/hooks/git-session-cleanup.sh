#!/usr/bin/env bash
# SessionEnd hook - removes per-session temp state
#
# The stash and HEAD baselines of git-stash-session-init.sh stay on purpose: they
# are write-once per session, and a resumed session keeps its id, so removing
# them here would move the session start to the resume.
set -euo pipefail

# Read JSON input from stdin
INPUT=$(cat)

SESSION_ID=$(echo "$INPUT" | jq -r '.session_id // empty')
SESSION_ID=$(echo "$SESSION_ID" | tr -cd 'a-zA-Z0-9_-')
if [ -n "$SESSION_ID" ]; then
    # bash-antipatterns-teach.sh dedup state (once-per-session hint tracking)
    rm -f "${TMPDIR:-/tmp}/claude-bash-teach-seen/${SESSION_ID}" 2>/dev/null || true
fi

exit 0
