#!/usr/bin/env bash
# Regression tests for session-spinup-nudge.sh
#
# Verifies the SessionStart nudge fires only on startup/resume with genuine
# open threads (dirty tree, unpushed commits, or open taskwarrior tasks),
# injects additionalContext (never a block), and stays silent on clean state.
#
# Semantic invariant: when the hook fires, the JSON must mention
# session-plugin:session-spinup literally.
#
# Run: bash plugins/session-plugin/hooks/test-session-spinup-nudge.sh
set -euo pipefail

# Neutralize any inherited git context before building sandbox repos (issues #1745, #3080).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY \
  GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX
# HOME is a sandbox below; these would still point the ledger at the real one.
unset XDG_STATE_HOME SESSION_LEDGER_DIR

HOOK="$(dirname "$0")/session-spinup-nudge.sh"
PASS=0
FAIL=0

TEST_HOME=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
REPO_CLEAN=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
REPO_DIRTY=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
trap 'rm -rf "$TEST_HOME" "$REPO_CLEAN" "$REPO_DIRTY"' EXIT

for repo in "$REPO_CLEAN" "$REPO_DIRTY"; do
    git -C "$repo" init -q
    git -C "$repo" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
done
echo "wip" > "$REPO_DIRTY/wip.txt"

run_hook_output() {
    local session_id="$1" cwd="$2" source_kind="$3" gh_bin="${4:-/nonexistent/gh}"
    local task_bin="${5:-/nonexistent/task}"
    jq -nc --arg sid "$session_id" --arg cwd "$cwd" --arg src "$source_kind" \
        '{session_id: $sid, cwd: $cwd, source: $src}' \
        | HOME="$TEST_HOME" SESSION_NUDGE_TASK_BIN="$task_bin" \
          SESSION_NUDGE_GH_BIN="$gh_bin" \
          bash "$HOOK" 2>/dev/null || true
}

# Stub gh: `auth status` succeeds; `issue list` emits a JSON array sized by
# GH_STUB_ISSUE_COUNT (0 = empty, so the issue signal stays silent). The hook
# now delegates to the collector, which calls `gh issue list --json ...`, so
# the stub must emit JSON, not a bare integer.
GH_STUB_DIR=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
trap 'rm -rf "$TEST_HOME" "$REPO_CLEAN" "$REPO_DIRTY" "$GH_STUB_DIR"' EXIT
cat > "$GH_STUB_DIR/gh" <<'STUB'
#!/usr/bin/env bash
case "$1 $2" in
    "auth status") exit 0 ;;
    "issue list")
        n="${GH_STUB_ISSUE_COUNT:-0}"
        printf '['
        for i in $(seq 1 "$n" 2>/dev/null); do
            [ "$i" -gt 1 ] && printf ','
            printf '{"number":%d,"title":"issue %d","url":"http://x/%d","updatedAt":"2026-06-22T10:00:00Z"}' "$i" "$i" "$i"
        done
        printf ']'
        ;;
    "pr list") echo "[]" ;;
    *) echo "[]" ;;
esac
STUB
chmod +x "$GH_STUB_DIR/gh"

assert_contains() {
    local desc="$1" pattern="$2" actual="$3"
    if grep -q "$pattern" <<<"$actual"; then
        printf "  PASS: %s\n" "$desc"; PASS=$((PASS + 1))
    else
        printf "  FAIL: %s (expected '%s' in: %s)\n" "$desc" "$pattern" "$actual"; FAIL=$((FAIL + 1))
    fi
}

assert_silent() {
    local desc="$1" actual="$2"
    if [ -n "$actual" ]; then
        printf "  FAIL: %s (hook emitted: %s)\n" "$desc" "$actual"; FAIL=$((FAIL + 1))
    else
        printf "  PASS: %s\n" "$desc"; PASS=$((PASS + 1))
    fi
}

echo "=== session-spinup-nudge hook tests ==="

echo ""
echo "source gate:"
output=$(run_hook_output "sp-clear" "$REPO_DIRTY" "clear")
assert_silent "source=clear is silent" "$output"
output=$(run_hook_output "sp-compact" "$REPO_DIRTY" "compact")
assert_silent "source=compact is silent" "$output"

echo ""
echo "clean state stays silent:"
output=$(run_hook_output "sp-clean" "$REPO_CLEAN" "startup")
assert_silent "clean repo without taskwarrior threads is silent" "$output"

echo ""
echo "open threads fire additionalContext (never a block):"
output=$(run_hook_output "sp-dirty" "$REPO_DIRTY" "startup")
assert_contains "dirty tree emits additionalContext" 'additionalContext' "$output"
assert_contains "context references session-plugin:session-spinup" 'session-plugin:session-spinup' "$output"
assert_contains "context mentions uncommitted changes" 'uncommitted changes' "$output"
if grep -q '"decision"' <<<"$output"; then
    printf "  FAIL: spinup nudge must not emit a decision/block\n"; FAIL=$((FAIL + 1))
else
    printf "  PASS: spinup nudge does not block\n"; PASS=$((PASS + 1))
fi

echo ""
echo "GitHub issues signal (gh-auth-gated):"
export GH_STUB_ISSUE_COUNT=0
output=$(run_hook_output "sp-gh-zero" "$REPO_CLEAN" "startup" "$GH_STUB_DIR/gh")
assert_silent "clean repo + zero assigned issues stays silent" "$output"
export GH_STUB_ISSUE_COUNT=2
output=$(run_hook_output "sp-gh-two" "$REPO_CLEAN" "startup" "$GH_STUB_DIR/gh")
assert_contains "assigned issues emit additionalContext" 'additionalContext' "$output"
assert_contains "context mentions assigned GitHub issue(s)" 'assigned GitHub issue' "$output"
assert_contains "issue-only nudge still references the skill" 'session-plugin:session-spinup' "$output"
unset GH_STUB_ISSUE_COUNT

echo ""
echo "unauthenticated gh adds no thread (gate holds):"
# /nonexistent/gh fails `command -v`, so the issue block is skipped entirely.
output=$(run_hook_output "sp-gh-noauth" "$REPO_CLEAN" "startup" "/nonexistent/gh")
assert_silent "clean repo + no gh binary stays silent" "$output"

echo ""
echo "once-per-session marker:"
output=$(run_hook_output "sp-dirty" "$REPO_DIRTY" "startup")
assert_silent "second call in same session is silent" "$output"

# --- W1: the nudge names the scope the count actually came from (#2271) ------
# A repo whose directory basename is not the taskwarrior project slug (chezmoi
# source dir, worktree, renamed clone). Pre-fix the collector reported a
# confident OPEN_TASKS=0 for the basename and the hook stayed silent.
echo ""
echo "remote-name-resolved tasks are named by their real slug (#2271):"
REPO_CHEZMOI="$GH_STUB_DIR/chezmoi-src"
git -C "$GH_STUB_DIR" init -q "chezmoi-src"
git -C "$REPO_CHEZMOI" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
git -C "$REPO_CHEZMOI" remote add origin https://github.com/u/dotfiles.git
cat > "$GH_STUB_DIR/task" <<'TASKSTUB'
#!/usr/bin/env bash
case "$*" in
  *export*) echo '[{"uuid":"w1","project":"dotfiles","description":"chezmoi apply drift","modified":"20260601T101010Z"}]' ;;
  *) echo "[]" ;;
esac
TASKSTUB
chmod +x "$GH_STUB_DIR/task"
output=$(run_hook_output "sp-remote-name" "$REPO_CHEZMOI" "startup" "/nonexistent/gh" "$GH_STUB_DIR/task")
assert_contains "remote-resolved tasks fire the nudge" 'additionalContext' "$output"
assert_contains "nudge names project:dotfiles, not the cwd basename" 'project:dotfiles' "$output"
assert_contains "nudge still discloses the basename it detected" 'chezmoi-src' "$output"

# --- W2: a hung gh cannot eat the SessionStart budget (#2276) ---------------
echo ""
echo "a hung gh is bounded, and the local threads still surface (#2276):"
cat > "$GH_STUB_DIR/gh-slow" <<'SLOWSTUB'
#!/usr/bin/env bash
sleep 10
echo "[]"
SLOWSTUB
chmod +x "$GH_STUB_DIR/gh-slow"
start=$(date +%s)
output=$(SESSION_SURVEY_GH_TIMEOUT=1 run_hook_output "sp-slow-gh" "$REPO_DIRTY" "startup" "$GH_STUB_DIR/gh-slow")
elapsed=$(( $(date +%s) - start ))
if [ "$elapsed" -le 4 ]; then
    printf "  PASS: hung gh bounded (%ss)\n" "$elapsed"; PASS=$((PASS + 1))
else
    printf "  FAIL: hung gh not bounded (%ss, wanted <= 4)\n" "$elapsed"; FAIL=$((FAIL + 1))
fi
assert_contains "local dirty-tree thread survives a hung gh" 'uncommitted changes' "$output"

# --- W3: a checkout behind upstream is an open thread (#2500) ---------------
# Pre-fix the digest reported every direction except behind, so a stale but
# otherwise clean checkout stayed silent and read as settled.
echo ""
echo "a checkout behind its upstream surfaces (#2500):"
W3_REMOTE="$GH_STUB_DIR/behind-origin.git"
git init -q --bare "$W3_REMOTE"
REPO_BEHIND="$GH_STUB_DIR/behind-work"
git -C "$GH_STUB_DIR" init -q "behind-work"
git -C "$REPO_BEHIND" -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
W3_BRANCH=$(git -C "$REPO_BEHIND" branch --show-current)
git -C "$REPO_BEHIND" remote add origin "$W3_REMOTE"
git -C "$REPO_BEHIND" push -q -u origin "$W3_BRANCH"
git -C "$W3_REMOTE" symbolic-ref HEAD "refs/heads/$W3_BRANCH"
# Guard integrity: an in-sync clone with an upstream must stay SILENT, or the
# assertion below would pass against a hook that nudges on every repo.
output=$(run_hook_output "sp-in-sync" "$REPO_BEHIND" "startup")
assert_silent "an in-sync clone with an upstream stays silent" "$output"
W3_UP="$GH_STUB_DIR/behind-upstream"
git clone -q "$W3_REMOTE" "$W3_UP"
for n in 1 2; do
    git -C "$W3_UP" -c user.email=t@t -c user.name=t commit -q --allow-empty -m "upstream $n"
done
git -C "$W3_UP" push -q origin "$W3_BRANCH"
git -C "$REPO_BEHIND" fetch -q origin
output=$(run_hook_output "sp-behind" "$REPO_BEHIND" "startup")
assert_contains "a stale checkout fires the nudge" 'additionalContext' "$output"
assert_contains "the nudge names the behind count" '2 commit(s) behind upstream' "$output"

echo ""
echo "sessions closed without session-end surface (session-ledger.sh):"
LEDGER_DIR="$TEST_HOME/.local/state/claude-session-plugin/unfinished"
mkdir -p "$LEDGER_DIR"
ledger_entry() { # id cwd
    jq -n --arg id "$1" --arg cwd "$2" \
        '{session_id: $id, cwd: $cwd, transcript_path: "/x", first_seen: "2026-11-24T10:00:00Z",
          last_active: "2026-11-24T10:00:00Z", ended_at: "2026-11-24T11:00:00Z",
          end_reason: "other", user_turns: 5, last_user_message: "m"}' > "$LEDGER_DIR/$1.json"
}
ledger_entry sp-ledger-self "$REPO_CLEAN"
output=$(run_hook_output "sp-ledger-self" "$REPO_CLEAN" "startup")
assert_silent "the session's own entry is not reported to itself" "$output"
ledger_entry sp-ledger-here "$REPO_CLEAN"
ledger_entry sp-ledger-far "$REPO_DIRTY"
output=$(run_hook_output "sp-ledger-new" "$REPO_CLEAN" "startup")
assert_contains "an unwrapped session in this repo fires the nudge" 'additionalContext' "$output"
assert_contains "the nudge gives the resume command" 'claude --resume sp-ledger-here' "$output"
assert_contains "the nudge counts sessions elsewhere" '1 more elsewhere' "$output"
assert_contains "the nudge names the end-of-session skill" 'session-plugin:session-end' "$output"
rm -rf "$LEDGER_DIR"

echo ""
echo "=== Results: ${PASS} passed, ${FAIL} failed ==="
[ "$FAIL" -gt 0 ] && exit 1
exit 0
