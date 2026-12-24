#!/usr/bin/env bash
# test-claim-identity.sh — the claim's PID must outlive the Bash call that read
# it, and its agent id must name the session (a `$$` stamp was dead at once and
# `${CLAUDE_SESSION_ID:0:8}` expanded to nothing).
set -uo pipefail
# As a commit hook in a linked worktree this inherits GIT_DIR, and `git init` in a
# fixture would then re-initialise the real repository as bare (#4173).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SUT="$SCRIPT_DIR/../claim-identity.sh"
WORK="$(mktemp -d)" || { echo 'mktemp failed' >&2; exit 1; }
[ -n "$WORK" ] && [ -d "$WORK" ] || { echo "bad sandbox dir" >&2; exit 1; }
trap 'rm -rf "${WORK:?}"' EXIT
pass=0; fail=0
check() { # check <label> <expected> <actual>
  if [ "$2" = "$3" ]; then pass=$((pass + 1)); echo "PASS: $1"
  else fail=$((fail + 1)); echo "FAIL: $1 (expected '$2', got '$3')"; fi
}
get() { grep -m1 "^$2=" <<<"$1" | cut -d= -f2-; }

# 1. The harness-provided PID and session id win.
sleep 60 & live=$!
out="$(env -u CLAUDE_SESSION_ID CLAUDE_PID=$live CLAUDE_CODE_SESSION_ID=abcdef0123456789 bash "$SUT" --project-dir "$WORK")"
check "CLAUDE_PID is used" "$live" "$(get "$out" PID)"
check "agent from CLAUDE_CODE_SESSION_ID" "claude-abcdef01" "$(get "$out" AGENT)"
check "no repo: empty branch" "" "$(get "$out" BRANCH)"
check "no repo: empty worktree" "" "$(get "$out" WORKTREE)"
kill "$live" 2>/dev/null; wait "$live" 2>/dev/null

# 2. No CLAUDE_PID: the nearest ancestor named claude, not the shell between.
cp "$(command -v bash)" "$WORK/claude"
# shellcheck disable=SC2016  # expanded by the inner shells
out="$(env -u CLAUDE_PID -u CLAUDE_CODE_SESSION_ID -u CLAUDE_SESSION_ID SUT="$SUT" \
  "$WORK/claude" -c 'echo "OWNER=$$"; bash -c "bash \"\$SUT\"; :"; :')"
check "nearest claude ancestor" "$(get "$out" OWNER)" "$(get "$out" PID)"
check "agent never empty without a session id" "claude-pid$(get "$out" OWNER)" "$(get "$out" AGENT)"

# 3. A dead CLAUDE_PID is not trusted.
out="$(CLAUDE_PID=$live bash "$SUT")"
pid="$(get "$out" PID)"
check "dead CLAUDE_PID ignored" "alive" "$([ "$pid" != "$live" ] && kill -0 "$pid" 2>/dev/null && echo alive || echo dead)"

# 4. Branch and worktree inside a repo.
git init -q -b topic "$WORK/repo"
out="$(bash "$SUT" --project-dir "$WORK/repo")"
check "branch" "topic" "$(get "$out" BRANCH)"
check "worktree" "$(git -C "$WORK/repo" rev-parse --show-toplevel)" "$(get "$out" WORKTREE)"

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
