#!/usr/bin/env bash
# shellcheck disable=SC2016  # fixtures are the LITERAL, unexpanded command text a hook receives
# Regression tests for validate-pr-issue-links.sh
#
# Run: bash plugins/git-plugin/hooks/test-validate-pr-issue-links.sh
# Exit 0 = all tests pass, Exit 1 = failures
set -euo pipefail

# Without a working ast-grep the #2737 parsed-trigger sections cannot run. This
# suite is listed in scripts/required-to-run-tests.txt, so it then re-runs
# itself with every line indented and ends on ONE unindented SKIP line, which
# scripts/run-skill-script-tests.sh reports as a skip (an ERROR for a required
# suite) rather than a pass over the half that matters.
if [ -z "${PARSED_SUITE_INNER:-}" ] && {
    [ "${CLAUDE_HOOKS_PARSED_TRIGGER_NO_ASTGREP:-}" = 1 ] ||
        ! { command -v ast-grep >/dev/null 2>&1 ||
            { command -v sg >/dev/null 2>&1 && sg --version 2>/dev/null | grep -qi '^ast-grep'; }; }
}; then
    suite_rc=0
    suite_out=$(PARSED_SUITE_INNER=1 bash "$0" "$@" 2>&1) || suite_rc=$?
    printf '%s\n' "$suite_out" | sed 's/^/  /'
    [ "$suite_rc" -eq 0 ] || exit "$suite_rc"
    echo "SKIP: no working ast-grep (or CLAUDE_HOOKS_PARSED_TRIGGER_NO_ASTGREP=1); the #2737 parsed-trigger sections require it"
    exit 0
fi

# Neutralize any inherited git context before building sandbox repos (issues #1745, #3080).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY \
  GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

HOOK="$(dirname "$0")/validate-pr-issue-links.sh"
PASS=0
FAIL=0

# Create a temporary git repo with a commit referencing an issue
TMPDIR=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
trap 'rm -rf "$TMPDIR"' EXIT

git -C "$TMPDIR" init -q
git -C "$TMPDIR" config commit.gpgsign false
git -C "$TMPDIR" config user.email "test@test.com"
git -C "$TMPDIR" config user.name "Test"
git -C "$TMPDIR" commit --allow-empty -m "initial" -q
git -C "$TMPDIR" checkout -b main -q 2>/dev/null || true
git -C "$TMPDIR" checkout -b feature -q
git -C "$TMPDIR" commit --allow-empty -m "feat: add feature

Closes #42" -q

# A second branch off main whose OWN commits reference NO issue. Used to prove
# the hook scans the --head branch's range, not the current checkout's HEAD.
git -C "$TMPDIR" checkout -b clean-branch main -q
git -C "$TMPDIR" commit --allow-empty -m "chore: unrelated work with no issue ref" -q

# Leave the checkout on `feature` (HEAD carries the Closes #42 commit) so the
# HEAD-vs-named-ref divergence the fix targets is exercised.
git -C "$TMPDIR" checkout feature -q

# Point origin/HEAD at main so merge-base works
git -C "$TMPDIR" remote add origin "$TMPDIR" 2>/dev/null || true
git -C "$TMPDIR" symbolic-ref refs/remotes/origin/HEAD refs/heads/main

assert_exit() {
    local desc="$1" expected="$2"
    local json="$3"
    local exit_code=0
    printf '%s' "$json" | bash "$HOOK" >/dev/null 2>&1 || exit_code=$?
    if [ "$exit_code" -eq "$expected" ]; then
        printf "  PASS: %s\n" "$desc"
        PASS=$((PASS + 1))
    else
        printf "  FAIL: %s (expected exit %d, got %d)\n" "$desc" "$expected" "$exit_code"
        FAIL=$((FAIL + 1))
    fi
}

# assert_exit discards the hook's output, so on its own it pins that the block
# FIRES but not what it SAYS. What it says — the `Closes #N` keywords derived
# from the branch's own commits — is what turns the block into a one-edit fix
# (issue #2715). Capture stderr and read it.
assert_stderr_contains() {
    local desc="$1" needle="$2" json="$3"
    local out
    out=$(printf '%s' "$json" | bash "$HOOK" 2>&1 >/dev/null || true)
    if grep -qF -- "$needle" <<<"$out"; then
        printf "  PASS: %s\n" "$desc"
        PASS=$((PASS + 1))
    else
        printf "  FAIL: %s (stderr missing: %s)\n" "$desc" "$needle"
        FAIL=$((FAIL + 1))
    fi
}

make_json() {
    local cmd="$1"
    # Use jq to safely encode the command string (handles newlines, quotes)
    jq -n --arg cmd "$cmd" --arg cwd "$TMPDIR" \
        '{"tool_name":"Bash","tool_input":{"command":$cmd},"cwd":$cwd}'
}

echo "=== validate-pr-issue-links hook tests ==="

# ── Non-PR commands should pass through ─────────────────────────────────────
echo ""
echo "guard clause (non-PR commands pass through):"

assert_exit \
    "non-gh command is allowed" 0 \
    "$(make_json "ls -la")"

assert_exit \
    "gh pr view is allowed" 0 \
    "$(make_json "gh pr view 123")"

# ── Single-line body with closing keywords ──────────────────────────────────
echo ""
echo "single-line body with closing keywords:"

assert_exit \
    "single-line body with Closes keyword is allowed" 0 \
    "$(make_json "gh pr create --title 'feat: add feature' --body 'Summary here. Closes #42'")"

assert_exit \
    "single-line body with Fixes keyword is allowed" 0 \
    "$(make_json "gh pr create --title 'fix: bug' --body 'Summary here. Fixes #42'")"

# ── Multi-line body with closing keywords (regression) ──────────────────────
# Regression: multi-line --body content was not matched because perl -ne
# processes line-by-line, so the opening quote on one line and closing quote
# on another line never matched the regex pattern.
echo ""
echo "multi-line body with closing keywords (regression fix):"

MULTILINE_BODY_DQ=$(printf 'gh pr create --title "feat: add feature" --body "## Summary\nAdd feature.\n\nCloses #42"')
assert_exit \
    "multi-line double-quoted body with Closes keyword is allowed" 0 \
    "$(make_json "$MULTILINE_BODY_DQ")"

MULTILINE_BODY_SQ=$(printf "gh pr create --title 'feat: add feature' --body '## Summary\nAdd feature.\n\nCloses #42'")
assert_exit \
    "multi-line single-quoted body with Closes keyword is allowed" 0 \
    "$(make_json "$MULTILINE_BODY_SQ")"

# shellcheck disable=SC2016  # literal $(...) is intentional test-fixture data, not an expansion
MULTILINE_BODY_HEREDOC=$(printf 'gh pr create --title "feat: add feature" --body "$(cat <<'"'"'EOF'"'"'\n## Summary\nAdd feature.\n\nCloses #42\nEOF\n)"')
assert_exit \
    "heredoc-style body with Closes keyword is allowed" 0 \
    "$(make_json "$MULTILINE_BODY_HEREDOC")"

# ── Unresolvable body forms with literal keyword in command (regression) ─────
# Regression (issue #1489): the hook could not resolve the body at PreToolUse
# time for three common invocations and emitted false-positive blocks, even
# though the closing keyword was present literally in the command string.
echo ""
echo "unresolvable body forms carrying the keyword in the command (issue #1489):"

# 1. ANSI-C ($'...') quoted body — perl --body '...'/"..." regexes never matched
ANSIC_BODY=$(printf "gh pr create --title 'feat: add feature' --body \$'## Summary\\\\n\\\\nCloses #42'")
assert_exit \
    "ANSI-C quoted (\$'...') body with Closes keyword is allowed" 0 \
    "$(make_json "$ANSIC_BODY")"

# 2. Command substitution reading a separate file: --body "$(cat external.md)".
#    The literal $(cat ...) text has no keyword, but the agent put Closes #42 in
#    the same command's heredoc — keyword is in the command string.
# shellcheck disable=SC2016  # literal $(...) is intentional test-fixture data, not an expansion
CMDSUB_BODY=$(printf 'gh pr create --title "feat: add feature" --body "$(printf %%s "## Summary\nCloses #42")"')
assert_exit \
    "command-substitution body with literal Closes keyword in command is allowed" 0 \
    "$(make_json "$CMDSUB_BODY")"

# 3. Heredoc writes the --body-file in the SAME compound command, so the file
#    does not exist on disk when the PreToolUse hook runs.
SAME_CMD_BODYFILE=$(printf 'cat > /tmp/pr-body-%s.md <<EOF\n## Summary\n\nCloses #42\nEOF\ngh pr create --title "feat: add feature" --body-file /tmp/pr-body-%s.md' "$$" "$$")
assert_exit \
    "same-command heredoc body-file (file not yet written) is allowed" 0 \
    "$(make_json "$SAME_CMD_BODYFILE")"

# ── -F / --body-file resolvable at hook time (regression: issue #1913) ──────
# Regression (issue #1913): a compliant PR created with the -F short alias for
# --body-file — where the body file contains Closes #N — was false-blocked
# because the guard/extraction only recognized the long --body-file form. All
# resolvable -F forms whose file carries the keyword must be allowed.
echo ""
echo "-F / --body-file alias with keyword in the file (issue #1913):"

BODYFILE=$(mktemp)
printf '## Summary\n\nCloses #42\n' > "$BODYFILE"
# shellcheck disable=SC2064  # expand BODYFILE now so the trap removes this exact file
trap "rm -rf '$TMPDIR' '$BODYFILE'" EXIT

assert_exit \
    "-F <file> (space form) with Closes in the file is allowed" 0 \
    "$(make_json "gh pr create --title 'feat: add feature' -F $BODYFILE")"

assert_exit \
    "-F<file> (attached form) with Closes in the file is allowed" 0 \
    "$(make_json "gh pr create --title 'feat: add feature' -F$BODYFILE")"

assert_exit \
    "-F=<file> (equals form) with Closes in the file is allowed" 0 \
    "$(make_json "gh pr create --title 'feat: add feature' -F=$BODYFILE")"

# ── Unresolvable body-file/-F paths defer, not block (issue #1913) ──────────
# When a body-file/-F path cannot be read at PreToolUse time (missing file or
# stdin sentinel), the keyword may live inside it — defer (exit 0) rather than
# emit a false-positive block.
echo ""
echo "unresolvable body-file/-F paths defer instead of blocking (issue #1913):"

assert_exit \
    "--body-file <missing> defers (file unreadable at hook time)" 0 \
    "$(make_json "gh pr create --title 'feat: add feature' --body-file /nonexistent/pr-body-$$.md")"

assert_exit \
    "-F - (stdin) defers (cannot resolve stdin at hook time)" 0 \
    "$(make_json "gh pr create --title 'feat: add feature' -F -")"

# ── Missing closing keywords should block ───────────────────────────────────
echo ""
echo "missing closing keywords (should block):"

assert_exit \
    "body without closing keywords is blocked" 2 \
    "$(make_json "gh pr create --title 'feat: add feature' --body 'Just a summary'")"

MULTILINE_NO_CLOSE=$(printf 'gh pr create --title "feat: add feature" --body "## Summary\nAdd feature.\n\n## Changes\n- Did things"')
assert_exit \
    "multi-line body without closing keywords is blocked" 2 \
    "$(make_json "$MULTILINE_NO_CLOSE")"

# A readable -F body file that genuinely lacks a closing keyword must still
# block when commits reference an issue — the #1913 fix must not defer here.
BODYFILE_NOKEY=$(mktemp)
printf '## Summary\n\nNo closing keyword here.\n' > "$BODYFILE_NOKEY"
# shellcheck disable=SC2064  # expand the filenames now so the trap removes these exact files
trap "rm -rf '$TMPDIR' '$BODYFILE' '$BODYFILE_NOKEY'" EXIT
assert_exit \
    "-F <file> whose readable content lacks closing keywords is blocked" 2 \
    "$(make_json "gh pr create --title 'feat: add feature' -F $BODYFILE_NOKEY")"

# ── --head branch range resolution (regression: issue #1993) ────────────────
# The hook hardcoded HEAD when scanning commits for issue keywords, so when the
# checkout was on a different branch than the PR's --head branch it scanned an
# unrelated range and attributed those commits' keywords to the PR being
# created — a false-positive block. The fix resolves --head/-H before scanning.
# Same HEAD-vs-named-ref bug class as check-pr-metadata-on-push.sh (#1419).
echo ""
echo "--head branch range resolution (issue #1993):"

# The bug's failing scenario, now passing: checkout is on `feature` (HEAD carries
# Closes #42), but the PR is for `clean-branch`, whose own commits reference no
# issue and whose body has no closing keyword. Must NOT block — before the fix
# the hook scanned feature's HEAD range and blocked on the unrelated Closes #42.
assert_exit \
    "--head <clean-branch> with no own issue refs is allowed (was false-blocked)" 0 \
    "$(make_json "gh pr create --head clean-branch --base main --title 'chore: cleanup' --body 'Just a summary'")"

assert_exit \
    "-H <clean-branch> (short alias) with no own issue refs is allowed" 0 \
    "$(make_json "gh pr create -H clean-branch --base main --title 'chore: cleanup' --body 'Just a summary'")"

# Counter-test (the real guard still fires): a branch whose OWN commits reference
# an issue, created via --head <that-branch>, with a body lacking closing
# keywords → still blocks. Proves the fix scans the named branch, not that it
# disabled the check.
assert_exit \
    "--head <feature> whose own commits reference an issue still blocks" 2 \
    "$(make_json "gh pr create --head feature --base main --title 'feat: add feature' --body 'Just a summary'")"

# A named --head branch that does not resolve locally must defer (exit 0), not
# block — the head ref may be a branch we cannot inspect at PreToolUse time.
assert_exit \
    "--head <missing-branch> that doesn't resolve locally defers (not block)" 0 \
    "$(make_json "gh pr create --head no-such-branch --base main --title 'feat: x' --body 'Just a summary'")"

# ── Block message carries the commit-derived keywords (issue #2715) ─────────
# The exit code says the PR body is incomplete; the message says how to
# complete it. Pin both halves: the headline naming what is missing, and the
# reference line listing the exact keywords found in the branch's commits.
echo ""
echo "block message lists the commit-derived closing keywords (issue #2715):"

BLOCK_JSON="$(make_json "gh pr create --title 'feat: add feature' --body 'Just a summary'")"
assert_stderr_contains \
    "block message names what the body is missing" \
    "PR ISSUE LINKING: PR body is missing issue closing keywords." \
    "$BLOCK_JSON"
assert_stderr_contains \
    "block message lists the keyword derived from the branch's commit" \
    "Commits in this branch reference:  Closes #42" \
    "$BLOCK_JSON"

# Several issues referenced across a branch's commits: every keyword lands on
# the one reference line, which is the shape the #2715 report quotes
# (`Closes #1418 Closes #1453 Closes #1460`). Checked per keyword rather than
# as one exact line so the test does not pin the sort order.
git -C "$TMPDIR" checkout -b multi-ref main -q
git -C "$TMPDIR" commit --allow-empty -m "fix: first thing

Fixes #7" -q
git -C "$TMPDIR" commit --allow-empty -m "feat: second thing

Closes #3
Closes #12" -q
git -C "$TMPDIR" checkout feature -q

MULTI_OUT=$(make_json "gh pr create --head multi-ref --base main --title 'fix: two things' --body 'Just a summary'" \
    | bash "$HOOK" 2>&1 >/dev/null || true)
MULTI_REF_LINE=$(grep -F 'Commits in this branch reference:' <<<"$MULTI_OUT" || true)
for kw in "Fixes #7" "Closes #3" "Closes #12"; do
    if grep -qE -- "(^|[[:space:]])${kw}([[:space:]]|\$)" <<<"$MULTI_REF_LINE"; then
        printf "  PASS: %s\n" "reference line lists '$kw' from the --head branch's commits"
        PASS=$((PASS + 1))
    else
        printf "  FAIL: %s (reference line was: %s)\n" \
            "reference line lists '$kw' from the --head branch's commits" "$MULTI_REF_LINE"
        FAIL=$((FAIL + 1))
    fi
done

# ── Parsed trigger: a mention is not a PR creation (issue #2737) ────────────
# The trigger used to be `(^|\s)gh\s+pr\s+create` over the raw command, so a
# commit message, a quoted --body or a heredoc body that merely MENTIONS
# `gh pr create` ran the whole check — and, on a branch whose commits carry
# `Closes #42` (this sandbox's HEAD), blocked it. It is now decided on parsed
# command nodes. "allowed" rows run where a real create WOULD block, so they
# prove the trigger stayed quiet.
#
# Then a GENERATED spelling probe must all block, and a DIFFERENTIAL runs the
# same set through the pre-fix hook (`git show <PREFIX_SHA>:…`): a spelling the
# old hook blocked that the new one allows fails the suite.
echo ""
echo "parsed trigger: quoted/heredoc mentions of gh pr create do not fire (#2737):"
PREFIX_SHA=716345bf213793134a30bec2ff68761946aee38d
HOOK_REL=plugins/git-plugin/hooks/validate-pr-issue-links.sh

have_parser() {
    [ "${CLAUDE_HOOKS_PARSED_TRIGGER_NO_ASTGREP:-}" = 1 ] && return 1
    command -v ast-grep >/dev/null 2>&1 && return 0
    command -v sg >/dev/null 2>&1 && sg --version 2>/dev/null | grep -qi '^ast-grep'
}

link_verdict() { # $1 = hook path, $2 = command → fire (exit 2) / quiet (exit 0) / exit<N>
    local rc=0
    make_json "$2" | bash "$1" >/dev/null 2>&1 || rc=$?
    case $rc in 2) echo fire ;; 0) echo quiet ;; *) echo "exit$rc" ;; esac
}

if ! have_parser; then
    printf "  SKIP: parsed-trigger rows, spelling probe and differential (ast-grep not installed)\n"
else
    assert_exit "commit message mentioning gh pr create is allowed" 0 \
        "$(make_json 'git commit -m "docs: then run gh pr create"')"
    assert_exit "gh issue comment --body mentioning gh pr create is allowed" 0 \
        "$(make_json 'gh issue comment 1 --body "run gh pr create later"')"
    assert_exit "heredoc inside \$(…) mentioning gh pr create is allowed" 0 \
        "$(make_json "$(printf '%s\n' "echo \"\$(cat <<'EOF'" 'then gh pr create --title x' 'EOF' ')"')")"
    assert_exit "trailing comment mentioning gh pr create is allowed" 0 \
        "$(make_json 'git status # gh pr create next')"
    assert_exit "FOO=1 gh pr create --body ... still blocks" 2 \
        "$(make_json 'FOO=1 gh pr create --title t --body "summary"')"
    assert_exit "cd x && gh pr create still blocks" 2 \
        "$(make_json "cd $TMPDIR && gh pr create --title t")"
    assert_exit "bash -c with a quoted create script still blocks" 2 \
        "$(make_json "bash -c 'gh pr create --title t'")"
    assert_exit "gh pr -R <repo> create blocks (persistent flag before create)" 2 \
        "$(make_json 'gh pr -R o/r create --title t')"

    echo ""
    echo "generated spelling probe + differential vs pre-fix hook (#2737):"
    BASES=('gh pr create --title t' 'gh pr create --title t --body "summary"' 'gh pr create --fill'
        'gh pr create --base main --title "feat: x" --body "no refs"' '/usr/local/bin/gh pr create --title t')
    WRAPPERS=("" "env X=1 " "X=1 " "timeout 5 " "sudo " "command " "nice -n 5 " "nohup " "exec " "time ")
    CONTEXTS=('X' 'cd . && X' 'true; X' 'X; true' 'true && X' 'false || X' 'X || true'
        'X 2>&1 | tail -1' 'for d in 1; do X; done' 'if true; then X; fi' '( X )' '{ X; }'
        $'echo start\nX' 'out=$(X)' 'echo "$(X)"' "bash -c 'X'" "sh -c 'cd . && X'" 'X &'
        'git push -u origin feature && X' 'git commit -m "wip: x" && X')
    SPELLINGS=()
    for b in "${BASES[@]}"; do
        for w in "${WRAPPERS[@]}"; do SPELLINGS+=("$w$b"); done
    done
    for b in 'gh pr create --title t' 'gh pr create --title t --body "summary"'; do
        for c in "${CONTEXTS[@]}"; do SPELLINGS+=("${c%%X*}$b${c#*X}"); done
    done

    BASELINE=""
    if git -C "$(dirname "$0")" cat-file -e "$PREFIX_SHA:$HOOK_REL" 2>/dev/null; then
        BASELINE="$TMPDIR/baseline-hook.sh"
        git -C "$(dirname "$0")" show "$PREFIX_SHA:$HOOK_REL" >"$BASELINE"
    fi
    missed=0
    lost=0
    base_hits=0
    for s in "${SPELLINGS[@]}"; do
        new=$(link_verdict "$HOOK" "$s")
        if [ "$new" != fire ]; then
            missed=$((missed + 1))
            printf "  FAIL: spelling probe must block (got %s): %s\n" "$new" "$s"
        fi
        if [ -n "$BASELINE" ] && [ "$(link_verdict "$BASELINE" "$s")" = fire ]; then
            base_hits=$((base_hits + 1))
            if [ "$new" != fire ]; then lost=$((lost + 1)); fi
        fi
    done
    if [ "$missed" -eq 0 ]; then
        printf "  PASS: all %d generated spellings block\n" "${#SPELLINGS[@]}"; PASS=$((PASS + 1))
    else
        FAIL=$((FAIL + 1))
    fi
    if [ -z "$BASELINE" ]; then
        printf "  SKIP: differential vs pre-fix hook (commit %s not in this clone)\n" "$PREFIX_SHA"
    elif [ "$base_hits" -lt 40 ]; then
        printf "  FAIL: differential is vacuous (baseline blocked only %d)\n" "$base_hits"; FAIL=$((FAIL + 1))
    elif [ "$lost" -eq 0 ]; then
        printf "  PASS: differential: baseline blocks %d of %d, none lost\n" "$base_hits" "${#SPELLINGS[@]}"; PASS=$((PASS + 1))
    else
        printf "  FAIL: differential: %d spelling(s) the pre-fix hook blocked are allowed\n" "$lost"; FAIL=$((FAIL + 1))
    fi
fi

# The block message ends with this plugin's version marker, so the weekly
# friction report can tell which build blocked (#3532). Without the library the
# hook still blocks, with no marker.
echo "=== version marker ==="
MARKER_JSON=$(make_json "gh pr create --title 'feat: add feature' --body 'No issue reference.'")
MARKER="$(jq -r '"[\(.name)@\(.version)]"' "$(dirname "$HOOK")/../.claude-plugin/plugin.json")"
NOLIB="$TMPDIR/without-hook-block"
mkdir -p "$NOLIB/lib"
cp "$HOOK" "$NOLIB/hook.sh"
cp "$(dirname "$HOOK")/lib/parsed-commands.sh" "$NOLIB/lib/"
rc=0
out=$(printf '%s' "$MARKER_JSON" | env -u CLAUDE_PLUGIN_ROOT bash "$HOOK" 2>&1 >/dev/null) || rc=$?
if [ "$rc" -eq 2 ] && [ "$(tail -n 1 <<<"$out")" = "$MARKER" ]; then
    printf "  PASS: a block ends with %s\n" "$MARKER"; PASS=$((PASS + 1))
else
    printf "  FAIL: a block ends with %s (exit %d: %s)\n" "$MARKER" "$rc" "$out"; FAIL=$((FAIL + 1))
fi
rc=0
out=$(printf '%s' "$MARKER_JSON" | env bash "$NOLIB/hook.sh" 2>&1 >/dev/null) || rc=$?
if [ "$rc" -eq 2 ] && ! grep -qF "$MARKER" <<<"$out"; then
    printf "  PASS: without hook-block.sh it still blocks, unmarked\n"; PASS=$((PASS + 1))
else
    printf "  FAIL: without hook-block.sh it still blocks, unmarked (exit %d: %s)\n" "$rc" "$out"; FAIL=$((FAIL + 1))
fi

# ── Summary ─────────────────────────────────────────────────────────────────
echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
