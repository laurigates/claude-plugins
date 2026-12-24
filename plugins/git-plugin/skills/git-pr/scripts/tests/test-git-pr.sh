#!/usr/bin/env bash
# Regression test for git-pr.sh (issue #1552).
# Plants a tiny git repo with a base branch + a feature branch ahead of it, and
# asserts: a branch with an existing PR is detected vs a fresh branch; ahead-count
# readiness; stacked-dependent scan; closing-keyword audit. Fully offline via the
# fixture seams (no network, no live gh).
# Exit 0 on success, non-zero on failure.

set -uo pipefail
# As a commit hook in a linked worktree this inherits GIT_DIR, and `git init` in a
# fixture would then re-initialise the real repository as bare (#4173).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
pr_script="${script_dir}/../git-pr.sh"

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

pass() {
  echo "PASS: $1"
}

if ! command -v jq >/dev/null 2>&1; then
  echo "SKIP: jq not installed; cannot run git-pr tests"
  exit 0
fi

[ -f "$pr_script" ] || fail "git-pr.sh not found at $pr_script"

repo="$(mktemp -d)" || { echo "mktemp -d failed" >&2; exit 1; }
work="$(mktemp -d)" || { echo "mktemp -d failed" >&2; exit 1; }
trap 'rm -rf "$repo" "$work"' EXIT

git -C "$repo" init -q -b main
git -C "$repo" config user.email "test@example.com"
git -C "$repo" config user.name "Test"
git -C "$repo" config commit.gpgsign false

echo "base" > "$repo/base.txt"
git -C "$repo" add base.txt
git -C "$repo" commit -q -m "chore: base"

# Simulate origin/main so base_ref=origin/main resolves without a remote fetch.
git -C "$repo" update-ref refs/remotes/origin/main HEAD

# Feature branch two commits ahead.
git -C "$repo" switch -q -c feature/work
echo "a" > "$repo/a.txt"; git -C "$repo" add a.txt; git -C "$repo" commit -q -m "feat: a"
echo "b" > "$repo/b.txt"; git -C "$repo" add b.txt; git -C "$repo" commit -q -m "feat: b"

export GIT_PR_NO_FETCH=1

# -----------------------------------------------------------------------------
# Case 1: fresh branch — no existing PR fixture → EXISTING_PR=none, PR_READY=true
# -----------------------------------------------------------------------------
export GIT_PR_EXISTING_PR_FIXTURE="${work}/none.json"
echo "null" > "$GIT_PR_EXISTING_PR_FIXTURE"
export GIT_PR_DEPENDENTS_FIXTURE="${work}/nodeps.json"
echo "[]" > "$GIT_PR_DEPENDENTS_FIXTURE"

out1="$(bash "$pr_script" --project-dir "$repo" --base origin/main)"
grep -q "^EXISTING_PR=none$" <<<"$out1" \
  || fail "fresh branch expected EXISTING_PR=none, got:\n$(echo "$out1" | grep '^EXISTING_PR')"
grep -q "^AHEAD_COUNT=2$" <<<"$out1" \
  || fail "expected AHEAD_COUNT=2, got:\n$(echo "$out1" | grep '^AHEAD_COUNT')"
grep -q "^PR_READY=true$" <<<"$out1" \
  || fail "expected PR_READY=true (2 commits ahead), got:\n$(echo "$out1" | grep '^PR_READY')"
grep -q "^STACK_PARENT=false$" <<<"$out1" \
  || fail "expected STACK_PARENT=false with empty dependents, got:\n$(echo "$out1" | grep '^STACK_PARENT')"
pass "fresh branch: no existing PR, ahead-count 2, PR_READY=true, not a stack parent"

# -----------------------------------------------------------------------------
# Case 2: branch with an existing PR → EXISTING_PR=<n>, state surfaced
# -----------------------------------------------------------------------------
echo '{"number":77,"state":"OPEN"}' > "${work}/existing.json"
export GIT_PR_EXISTING_PR_FIXTURE="${work}/existing.json"

out2="$(bash "$pr_script" --project-dir "$repo" --base origin/main)"
grep -q "^EXISTING_PR=77$" <<<"$out2" \
  || fail "expected EXISTING_PR=77, got:\n$(echo "$out2" | grep '^EXISTING_PR')"
grep -q "^EXISTING_PR_STATE=OPEN$" <<<"$out2" \
  || fail "expected EXISTING_PR_STATE=OPEN, got:\n$(echo "$out2" | grep '^EXISTING_PR_STATE')"
pass "branch with existing PR detected (#77, state via 'state' field not 'merged')"

# -----------------------------------------------------------------------------
# Case 3: stacked-PR dependents detected
# -----------------------------------------------------------------------------
cat > "${work}/deps.json" <<'JSON'
[{"number":88,"title":"downstream","headRefName":"feature/child"}]
JSON
export GIT_PR_DEPENDENTS_FIXTURE="${work}/deps.json"

out3="$(bash "$pr_script" --project-dir "$repo" --base origin/main)"
grep -q "^DEPENDENT_COUNT=1$" <<<"$out3" \
  || fail "expected DEPENDENT_COUNT=1, got:\n$(echo "$out3" | grep '^DEPENDENT_COUNT')"
grep -q "^STACK_PARENT=true$" <<<"$out3" \
  || fail "expected STACK_PARENT=true, got:\n$(echo "$out3" | grep '^STACK_PARENT')"
grep -q "DEPENDENT_PR=88 HEAD=feature/child" <<<"$out3" \
  || fail "expected dependent PR #88 listed, got:\n$(echo "$out3" | grep '^DEPENDENT_PR')"
pass "stacked-PR scan flags STACK_PARENT=true and lists dependent #88"

# -----------------------------------------------------------------------------
# Case 4: closing-keyword audit via --body-file
#   Body references #1 (Fixes), #2 (Resolves), #3 (Related only → not closing).
# -----------------------------------------------------------------------------
cat > "${work}/body.md" <<'MD'
## Summary
Adds X.

## Related Issues
Fixes #1
Resolves #2
Related: #3
MD

out4="$(bash "$pr_script" --project-dir "$repo" --base origin/main --body-file "${work}/body.md")"
grep -q "^BODY_NOT_AUTOCLOSING=#3$" <<<"$out4" \
  || fail "expected BODY_NOT_AUTOCLOSING=#3, got:\n$(echo "$out4" | grep '^BODY_NOT_AUTOCLOSING')"
grep -qE "^BODY_CLOSING=#1,#2$" <<<"$out4" \
  || fail "expected BODY_CLOSING=#1,#2, got:\n$(echo "$out4" | grep '^BODY_CLOSING')"
pass "closing-keyword audit: #1/#2 auto-close, #3 (Related) flagged not-auto-closing"

# -----------------------------------------------------------------------------
# Case 5: every keyword form GitHub closes on, with and without a colon.
# -----------------------------------------------------------------------------
cat > "${work}/body5.md" <<'MD'
Close #11, closed #12, fix #13
Fixed: #14
resolve #15
RESOLVED #16
prefix #17
MD
out5="$(bash "$pr_script" --project-dir "$repo" --base origin/main --body-file "${work}/body5.md")"
grep -q "^BODY_CLOSING=#11,#12,#13,#14,#15,#16$" <<<"$out5" \
  || fail "expected all nine keyword forms to close, got:\n$(echo "$out5" | grep '^BODY_CLOSING')"
grep -q "^BODY_NOT_AUTOCLOSING=#17$" <<<"$out5" \
  || fail "expected 'prefix #17' not to close, got:\n$(echo "$out5" | grep '^BODY_NOT_AUTOCLOSING')"
pass "closing-keyword audit: close/closed/fix/fixed/resolve/resolved and a colon count"

# Trailer invariants.
grep -q "^=== GIT PR ===$" <<<"$out4" || fail "missing section header"
grep -q "^=== END GIT PR ===$" <<<"$out4" || fail "missing section footer"
grep -q "^STATUS=" <<<"$out4" || fail "missing STATUS trailer"
grep -q "^ISSUE_COUNT=" <<<"$out4" || fail "missing ISSUE_COUNT trailer"
pass "structured-output trailers present"

echo "ALL TESTS PASSED"
