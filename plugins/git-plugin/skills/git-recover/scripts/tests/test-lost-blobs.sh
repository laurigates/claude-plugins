#!/usr/bin/env bash
# Regression test for git-plugin:git-recover's `lost_blobs.py`.
#
# The script's whole value is finding a file's vanished content in
# `.git/objects`. Three things have to hold, and each has failed a plausible
# implementation:
#
#   A. The fsck line shape. `git fsck --unreachable` prints
#      `unreachable blob <sha>` — type in field 2, hash in field 3. Reading
#      field 1 as the hash yields 7k copies of the literal word "unreachable",
#      every one reported `missing` by cat-file: a clean-looking `STATUS=OK`
#      with `MATCH_COUNT=0`.
#   B. Streaming. The sha list must not be written to a pipe the child cannot
#      drain while its stdout buffer fills (the first version deadlocked on a
#      big candidate set and never printed a block at all).
#   C. Read-only. Recovery starts from a state that is already damaged, so a
#      scan that stages, stashes or moves a ref makes it worse.
#
# The cases below pin the found-when-unreachable and not-found-when-reachable
# pair, the exact blob hash, the structured-output contract on both the OK and
# the ERROR path, and the no-mutation guarantee.
#
# Exit 0 on success, non-zero on failure.

set -uo pipefail
# A hook or agent shell can carry these; they would point git at another repo
# and make every case pass or fail for the wrong reason (#1692).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
unset GIT_NAMESPACE GIT_PREFIX

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
sut="${script_dir}/../lost_blobs.py"
contract="${script_dir}/../../../../../../scripts/check-structured-output-contract.sh"

fail() {
    echo "FAIL: $1" >&2
    exit 1
}
pass() {
    echo "PASS: $1"
}
field() {
    # field <output> <key>
    printf '%s\n' "$1" | grep -E "^$2=" | head -n 1 | cut -d= -f2-
}
assert_eq() {
    # assert_eq <label> <expected> <actual>
    [ "$2" = "$3" ] || fail "$1: expected [$2], got [$3]"
    pass "$1"
}
assert_contract() {
    # assert_contract <label> <output>
    [ -f "$contract" ] || fail "contract checker not found at $contract"
    bash "$contract" --validate - <<<"$2" >/dev/null ||
        fail "$1: structured-output contract violated:
$2"
    pass "$1: contract"
}

command -v python3 >/dev/null 2>&1 || {
    echo "SKIP: python3 not installed"
    exit 0
}
command -v git >/dev/null 2>&1 || {
    echo "SKIP: git not installed"
    exit 0
}

work="$(mktemp -d)"
[ -n "$work" ] || {
    echo "mktemp failed" >&2
    exit 1
}
# Canonical once: macOS /var -> /private/var would otherwise differ from the
# paths git reports (check-mktemp-canonical.sh; #2939).
work="$(cd -P -- "$work" && pwd -P)" || {
    echo "cannot resolve $work" >&2
    exit 1
}
trap 'rm -rf "$work"' EXIT

marker="RECOVERY-MARKER the paragraph that vanished"

make_repo() {
    # make_repo <dir>
    mkdir -p "$1"
    git -C "$1" init -q
    git -C "$1" config user.email test@example.com
    git -C "$1" config user.name "Recover Test"
    git -C "$1" config commit.gpgsign false
    # A user-global init.templateDir can install executable hooks into every new
    # repo; they print outside their own checkout and would pollute this output.
    mkdir -p "$1/.git/empty-hooks"
    git -C "$1" config core.hooksPath "$1/.git/empty-hooks"
    printf 'committed line\n' >"$1/notes.md"
    git -C "$1" add notes.md
    git -C "$1" commit -qm "base"
}

# --- fixture: two files staged, then wiped by reset --hard ---------------------
repo="$work/repo"
make_repo "$repo"
printf '%s\n' "$marker" >"$repo/notes.md"
printf 'second lost file\n' >"$repo/second.md"
git -C "$repo" add notes.md second.md
lost_blob="$(git -C "$repo" rev-parse :notes.md)" || fail "could not read the index blob"
second_blob="$(git -C "$repo" rev-parse :second.md)" || fail "could not read the second blob"
head_before="$(git -C "$repo" rev-parse HEAD)"
git -C "$repo" reset -q --hard HEAD || fail "reset --hard failed"

# Preconditions the scan depends on: present in the object database, absent
# from every ref.
git -C "$repo" cat-file -e "$lost_blob" || fail "the staged blob is gone from the object db"
# Here-string, not a pipe into `grep -q`: under pipefail grep exiting on the
# first match can SIGPIPE the writer and turn a hit into a miss (#2959).
unreachable_list="$(git -C "$repo" fsck --unreachable --no-reflogs 2>/dev/null)"
grep -q "$lost_blob" <<<"$unreachable_list" ||
    fail "the staged blob is not reported unreachable"

scan() {
    # scan <args...> — capture stdout and the exit code
    out="$(python3 "$sut" "$@" 2>&1)"
    rc=$?
}

# --- A. the lost content is found, by the exact blob hash ----------------------
echo "=== A: unreachable content is found ==="
scan --repo "$repo" "$marker"
assert_eq "A: exit status" "0" "$rc"
assert_eq "A: STATUS" "OK" "$(field "$out" STATUS)"
assert_eq "A: ISSUE_COUNT" "0" "$(field "$out" ISSUE_COUNT)"
assert_eq "A: MATCH_COUNT" "1" "$(field "$out" MATCH_COUNT)"
grep -q "^MATCH blob=${lost_blob} " <<<"$out" ||
    fail "A: the matched hash is not the staged blob ($lost_blob)"
pass "A: the matched hash is the staged blob"
assert_contract "A" "$out"
assert_eq "A: the scan reported the two unreachable blobs" "2" "$(field "$out" BLOBS_UNREACHABLE)"

# The other lost file is findable on its own terms, not only as a count.
other="$(python3 "$sut" --repo "$repo" 'second lost file' 2>&1)"
assert_eq "A: the second blob is found by its own content" "1" "$(field "$other" MATCH_COUNT)"
grep -q "^MATCH blob=${second_blob} " <<<"$other" ||
    fail "A: the second match is not the second staged blob ($second_blob)"
pass "A: the second match is the second staged blob"

# --- B. the hit restores the file verbatim -----------------------------------
echo "=== B: the hit restores verbatim ==="
restored="$(git -C "$repo" cat-file -p "$lost_blob")"
assert_eq "B: restoring by hash reproduces the lost line" "$marker" "$restored"

# --- C. read-only: HEAD, worktree and stash are untouched --------------------
echo "=== C: the scan mutates nothing ==="
assert_eq "C: HEAD unchanged" "$head_before" "$(git -C "$repo" rev-parse HEAD)"
assert_eq "C: worktree clean" "" "$(git -C "$repo" status --porcelain)"
assert_eq "C: stash empty" "" "$(git -C "$repo" stash list)"

# --- D. unreachable only: a reachable blob is not reported -------------------
echo "=== D: reachable content is not a match ==="
reachable="$work/reachable"
make_repo "$reachable"
printf '%s\n' "$marker" >"$reachable/notes.md"
git -C "$reachable" add notes.md
git -C "$reachable" commit -qm "keeps the marker in history"
scan --repo "$reachable" "$marker"
assert_eq "D: exit status" "0" "$rc"
assert_eq "D: STATUS" "OK" "$(field "$out" STATUS)"
assert_eq "D: a committed string is not reported unreachable" "0" "$(field "$out" MATCH_COUNT)"
assert_contract "D" "$out"

# --- E. no match on unrelated content ---------------------------------------
echo "=== E: no match is OK, not an error ==="
scan --repo "$repo" "zzz-not-present-anywhere"
assert_eq "E: exit status" "0" "$rc"
assert_eq "E: STATUS" "OK" "$(field "$out" STATUS)"
assert_eq "E: MATCH_COUNT" "0" "$(field "$out" MATCH_COUNT)"
assert_contract "E" "$out"

# --- F. --repo works from any cwd -------------------------------------------
echo "=== F: --repo is honoured from another cwd ==="
out="$(cd "$work" && python3 "$sut" --repo "$repo" "$marker" 2>&1)"
rc=$?
assert_eq "F: exit status" "0" "$rc"
assert_eq "F: MATCH_COUNT" "1" "$(field "$out" MATCH_COUNT)"
assert_eq "F: REPO is the resolved root" "$repo" "$(field "$out" REPO)"

# --- G. -E treats the pattern as a regex ------------------------------------
echo "=== G: -E is regex, default is literal ==="
scan --repo "$repo" -E 'RECOVERY-MARK(ER)?'
assert_eq "G: regex matches" "1" "$(field "$out" MATCH_COUNT)"
assert_eq "G: MODE" "regex" "$(field "$out" MODE)"
scan --repo "$repo" 'RECOVERY-MARK(ER)?'
assert_eq "G: the same text is literal without -E" "0" "$(field "$out" MATCH_COUNT)"
assert_eq "G: MODE" "literal" "$(field "$out" MODE)"

# --- H. --max truncates and says so ----------------------------------------
echo "=== H: --max bounds the scan ==="
scan --repo "$repo" --max 1 "$marker"
assert_eq "H: TRUNCATED" "true" "$(field "$out" TRUNCATED)"
assert_eq "H: BLOBS_SCANNED" "1" "$(field "$out" BLOBS_SCANNED)"
assert_contract "H" "$out"

# --- I. an empty history has nothing to scan -------------------------------
echo "=== I: a repo with no unreachable objects ==="
empty="$work/empty"
make_repo "$empty"
scan --repo "$empty" "$marker"
assert_eq "I: exit status" "0" "$rc"
assert_eq "I: BLOBS_UNREACHABLE" "0" "$(field "$out" BLOBS_UNREACHABLE)"
assert_eq "I: MATCH_COUNT" "0" "$(field "$out" MATCH_COUNT)"
assert_eq "I: STATUS" "OK" "$(field "$out" STATUS)"

# --- J. not a repo is an ERROR block, exit 1 --------------------------------
echo "=== J: a non-repository is an error, not an empty scan ==="
scan --repo "$work" "$marker"
assert_eq "J: exit status" "1" "$rc"
assert_eq "J: STATUS" "ERROR" "$(field "$out" STATUS)"
assert_eq "J: ISSUE_COUNT" "1" "$(field "$out" ISSUE_COUNT)"
grep -q '^REASON=not_a_git_repo: ' <<<"$out" ||
    fail "J: REASON does not name the failure"
pass "J: REASON names the failure"
assert_contract "J" "$out"

# --- K. a missing pattern is a usage error ---------------------------------
echo "=== K: a missing pattern exits 2 ==="
python3 "$sut" --repo "$repo" >/dev/null 2>&1
assert_eq "K: exit status" "2" "$?"

# --- L. a bad -E pattern is an ERROR block, not a traceback ----------------
# A typo'd regex used to escape main() as a Python traceback, which breaks the
# structured-output contract this script otherwise keeps on every other path.
echo "=== L: an invalid regex is a reported error ==="
scan --repo "$repo" -E '('
assert_eq "L: exit status" "1" "$rc"
assert_eq "L: STATUS" "ERROR" "$(field "$out" STATUS)"
assert_eq "L: ISSUE_COUNT" "1" "$(field "$out" ISSUE_COUNT)"
grep -q '^REASON=invalid_pattern: ' <<<"$out" ||
    fail "L: REASON does not name the failure"
pass "L: REASON names the failure"
assert_contract "L" "$out"


echo ""
echo "PASS: all lost_blobs.py cases"
exit 0
