#!/usr/bin/env bash
# Regression test for blueprint-derive-tests.sh (issue #1553).
# Plants a tiny git repo (the injectable --project-dir seam) with a fix
# commit that carries no inline test file and a feat commit that DOES carry
# a test file, then asserts the semantic invariants: the untested fix is
# classified a CRITICAL coverage gap, the feat commit shipping a test is
# COVERED (not a gap), and a fix commit shipping a test is also COVERED.
# Exit 0 on success, non-zero on failure. SKIP (exit 0) if git/jq absent.

set -uo pipefail
# As a commit hook in a linked worktree this inherits GIT_DIR, and `git init` in a
# fixture would then re-initialise the real repository as bare (#4173).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
analyze_script="${script_dir}/../blueprint-derive-tests.sh"

fail() { echo "FAIL: $1" >&2; exit 1; }
pass() { echo "PASS: $1"; }

if ! command -v git >/dev/null 2>&1; then
  echo "SKIP: git not installed; cannot run blueprint-derive-tests tests"
  exit 0
fi

[ -f "$analyze_script" ] || fail "blueprint-derive-tests.sh not found at $analyze_script"

proj="$(mktemp -d)" || { echo "mktemp -d failed" >&2; exit 1; }
home="$(mktemp -d)" || { echo "mktemp -d failed" >&2; exit 1; }
trap 'rm -rf "$proj" "$home"' EXIT

git -C "$proj" init -q
git -C "$proj" config user.email "test@example.com"
git -C "$proj" config user.name "Test"
git -C "$proj" config commit.gpgsign false

# Commit 1: a fix with NO test file -> CRITICAL gap.
mkdir -p "${proj}/src"
echo "v1" > "${proj}/src/auth.js"
git -C "$proj" add src/auth.js
git -C "$proj" commit -q -m "fix(auth): handle null token"

# Commit 2: a feat WITH an inline test file -> COVERED (not a gap).
echo "feature" > "${proj}/src/widget.js"
echo "test" > "${proj}/src/widget.test.js"
git -C "$proj" add src/widget.js src/widget.test.js
git -C "$proj" commit -q -m "feat(widget): add widget"

# Commit 3: a fix WITH an inline test file -> COVERED (counter-case).
echo "v2" > "${proj}/src/parser.js"
echo "ptest" > "${proj}/src/parser.test.js"
git -C "$proj" add src/parser.js src/parser.test.js
git -C "$proj" commit -q -m "fix(parser): correct boundary"

out="$(bash "$analyze_script" --home-dir "$home" --project-dir "$proj")"

# Invariant 1: the untested fix is a CRITICAL gap.
grep -q "^GAPS_CRITICAL=1$" <<<"$out" \
  || fail "expected GAPS_CRITICAL=1 (the untested fix), got:\n$out"
grep -q "TYPE=coverage_gap.*TYPE=fix SEVERITY=CRITICAL" <<<"$out" \
  || fail "expected a CRITICAL coverage_gap issue for the fix, got:\n$out"
pass "untested fix commit is classified a CRITICAL coverage gap"

# Invariant 2: the feat shipping a test is COVERED, not a MEDIUM gap.
grep -q "^GAPS_MEDIUM=0$" <<<"$out" \
  || fail "expected GAPS_MEDIUM=0 (the feat shipped a test), got:\n$out"
grep -q "^COVERED_COMMITS=2$" <<<"$out" \
  || fail "expected COVERED_COMMITS=2 (feat+fix that shipped tests), got:\n$out"
pass "commits shipping inline tests are COVERED, not gaps"

# Invariant 3: counts and overall status reflect one critical gap.
grep -q "^FIX_COMMITS=2$" <<<"$out" \
  || fail "expected FIX_COMMITS=2, got:\n$out"
grep -q "^FEAT_COMMITS=1$" <<<"$out" \
  || fail "expected FEAT_COMMITS=1, got:\n$out"
grep -q "^GAPS_TOTAL=1$" <<<"$out" \
  || fail "expected GAPS_TOTAL=1, got:\n$out"
grep -q "^STATUS=ERROR$" <<<"$out" \
  || fail "expected STATUS=ERROR (a critical gap present), got:\n$out"
pass "commit classification counts and STATUS reflect the single critical gap"

# Counter-case: a repo whose only commit is a fully-tested fix -> no gaps, STATUS=OK.
proj2="$(mktemp -d)" || { echo "mktemp -d failed" >&2; exit 1; }
git -C "$proj2" init -q
git -C "$proj2" config user.email "test@example.com"
git -C "$proj2" config user.name "Test"
git -C "$proj2" config commit.gpgsign false
echo "x" > "${proj2}/lib.js"
echo "t" > "${proj2}/lib.test.js"
git -C "$proj2" add lib.js lib.test.js
git -C "$proj2" commit -q -m "fix(core): tested fix"
out2="$(bash "$analyze_script" --home-dir "$home" --project-dir "$proj2")"
rc2=$?
grep -q "^GAPS_TOTAL=0$" <<<"$out2" \
  || fail "expected GAPS_TOTAL=0 for a fully-tested repo, got:\n$out2"
grep -q "^STATUS=OK$" <<<"$out2" \
  || fail "expected STATUS=OK for a fully-tested repo, got:\n$out2"
[ "$rc2" -eq 0 ] || fail "expected exit 0 for a fully-tested repo, got $rc2"
rm -rf "$proj2"
pass "fully-tested repo yields no gaps, STATUS=OK, exit 0"

# Names that merely contain "test"/"spec" are not test files; real test paths are.
proj3="$(mktemp -d)" || { echo "mktemp -d failed" >&2; exit 1; }
trap 'rm -rf "$proj" "$home" "$proj3"' EXIT
git -C "$proj3" init -q
git -C "$proj3" config user.email "test@example.com"
git -C "$proj3" config user.name "Test"
git -C "$proj3" config commit.gpgsign false
plant() { # plant <date> <subject> <path>...
  local when="$1" subject="$2"; shift 2
  local path_arg
  for path_arg in "$@"; do
    mkdir -p "$proj3/$(dirname "$path_arg")"
    echo "$subject" >> "$proj3/$path_arg"
    git -C "$proj3" add "$path_arg"
  done
  GIT_AUTHOR_DATE="$when" GIT_COMMITTER_DATE="$when" git -C "$proj3" commit -q -m "$subject"
}
plant 2020-01-01T00:00:00Z "fix(api): old untested" api/server.py
plant 2024-06-01T00:00:00Z "fix(ui): latest" src/latest.js
plant 2024-06-02T00:00:00Z "fix: inspector" src/inspector.ts
plant 2024-06-03T00:00:00Z "fix: go" pkg/a.go pkg/a_test.go
plant 2024-06-04T00:00:00Z "fix: py" src/b.py tests/unit/check_b.py
plant 2024-06-05T00:00:00Z "fix: java" src/C.java src/CTest.java
plant 2024-06-06T00:00:00Z "feat: touch api" api/client.py
run3() { bash "$analyze_script" --home-dir "$home" --project-dir "$proj3" "$@"; }

out3="$(run3)"
grep -q "^GAPS_CRITICAL=3$" <<<"$out3" || fail "latest.js / inspector.ts counted as tests: $out3"
grep -q "^COVERED_COMMITS=3$" <<<"$out3" || fail "expected _test.go, tests/ and CTest.java covered: $out3"
pass "test paths are matched by convention, not by substring"

out3="$(run3 --since 2024-01-01)"
grep -q "^COMMITS_SCANNED=6$" <<<"$out3" || fail "--since not applied: $out3"
grep -q "^GAPS_CRITICAL=2$" <<<"$out3" || fail "--since not applied to gaps: $out3"
grep -q "^DATE_RANGE=2024-06-01 to 2024-06-06$" <<<"$out3" || fail "wrong DATE_RANGE: $out3"
pass "--since narrows the scan"

out3="$(run3 --scope api)"
grep -q "^FIX_COMMITS=1$" <<<"$out3" || fail "--scope missed the fix(api) commit: $out3"
grep -q "^FEAT_COMMITS=1$" <<<"$out3" || fail "--scope missed the commit touching api/: $out3"
pass "--scope matches the conventional scope and the directory"

run3 --bogus >/dev/null 2>&1
[ $? -eq 2 ] || fail "an unknown argument must exit 2"
pass "unknown arguments are rejected"

for flag in --home-dir --project-dir --limit --since --scope; do
  timeout 10 bash "$analyze_script" "$flag" >/dev/null 2>&1
  rc=$?
  [ "$rc" -eq 2 ] || fail "$flag without a value must exit 2, got $rc (124 is an endless loop)"
done
pass "a flag without a value exits 2 instead of looping"

echo "ALL TESTS PASSED"
