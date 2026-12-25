#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016  # file-level: a quoted $ is fixture text; `[ -n ] && [ -d ] || die` is a guard, not if-then-else (must precede the first command)
# Regression tests for scripts/check-git-sandbox-guards.sh (issue #1692).
#
# Run: bash scripts/tests/test-check-git-sandbox-guards.sh
# Exit 0 = all tests pass, Exit 1 = failures
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LINTER="$SCRIPT_DIR/check-git-sandbox-guards.sh"
PASS=0
FAIL=0

WORK=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
[ -n "$WORK" ] && [ -d "$WORK" ] || { echo "bad sandbox dir" >&2; exit 1; }
trap 'rm -rf "$WORK"' EXIT

# Run the linter against an isolated root containing a single fixture script.
# Returns the ISSUE_COUNT line value.
run_count() {
  local fixture_dir="$1"
  bash "$LINTER" "$fixture_dir" 2>&1 | grep -E '^ISSUE_COUNT=' | cut -d= -f2
}

assert_count() {
  local desc="$1" expected="$2" dir="$3" got
  got=$(run_count "$dir")
  if [ "$got" = "$expected" ]; then
    printf "  PASS: %s\n" "$desc"; PASS=$((PASS + 1))
  else
    printf "  FAIL: %s (expected ISSUE_COUNT=%s, got %s)\n" "$desc" "$expected" "$got"; FAIL=$((FAIL + 1))
  fi
}

echo "=== check-git-sandbox-guards regression tests ==="

# 1. Unguarded `mktemp -d` feeding `git -C "$VAR" init` → FLAGGED.
d1="$WORK/unguarded"; mkdir -p "$d1"
cat > "$d1/bad.sh" <<'EOF'
#!/usr/bin/env bash
SBX=$(mktemp -d)
git -C "$SBX" init -q -b main
EOF
assert_count "unguarded mktemp -d + git -C is flagged" 1 "$d1"

# 2. Same script, but guarded on the assignment line → NOT flagged.
d2="$WORK/guarded"; mkdir -p "$d2"
cat > "$d2/good.sh" <<'EOF'
#!/usr/bin/env bash
SBX=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
git -C "$SBX" init -q -b main
EOF
assert_count "guarded mktemp -d (|| exit) is not flagged" 0 "$d2"

# 3. Guarded via a [ -n "$VAR" ] test on a following line → NOT flagged.
d3="$WORK/guarded-test"; mkdir -p "$d3"
cat > "$d3/good2.sh" <<'EOF'
#!/usr/bin/env bash
SBX=$(mktemp -d)
[ -n "$SBX" ] && [ -d "$SBX" ] || exit 1
git -C "$SBX" init -q
EOF
assert_count "guarded mktemp -d ([ -n ] next line) is not flagged" 0 "$d3"

# 4. A temp FILE (mktemp without -d) in a git script → NOT flagged (can't be a repo/cd target).
d4="$WORK/tempfile"; mkdir -p "$d4"
cat > "$d4/file.sh" <<'EOF'
#!/usr/bin/env bash
TMP=$(mktemp)
git init -q
echo data > "$TMP"
EOF
assert_count "unguarded mktemp (file, no -d) is not flagged" 0 "$d4"

# 5. Unguarded `mktemp -d` in a script with NO git op at all → NOT flagged.
d5="$WORK/nogit"; mkdir -p "$d5"
cat > "$d5/nogit.sh" <<'EOF'
#!/usr/bin/env bash
SBX=$(mktemp -d)
cp foo "$SBX/"
EOF
assert_count "unguarded mktemp -d with no git op is not flagged" 0 "$d5"

# 6. Unguarded `mktemp -d` reaching git via a loop variable (indirection) → FLAGGED
#    (the file-level gate catches this even though the var is used indirectly).
d6="$WORK/indirect"; mkdir -p "$d6"
cat > "$d6/indirect.sh" <<'EOF'
#!/usr/bin/env bash
A=$(mktemp -d)
B=$(mktemp -d)
for d in "$A" "$B"; do git -C "$d" init -q; done
EOF
assert_count "unguarded mktemp -d reaching git via a loop var is flagged" 2 "$d6"

# 7. `git init --bare "$VAR"` with an unguarded dir → FLAGGED.
d7="$WORK/bare"; mkdir -p "$d7"
cat > "$d7/bare.sh" <<'EOF'
#!/usr/bin/env bash
ORIGIN=$(mktemp -d)
git init -q --bare "$ORIGIN"
EOF
assert_count "unguarded mktemp -d + git init --bare is flagged" 1 "$d7"

# 8. Unguarded `mktemp -d` + git op inside the gitignored dist/ OpenCode export build
#    output → NOT flagged (pruned, mirroring the #1492/#1548 worktrees prune). A
#    control copy OUTSIDE dist/ in the same root IS flagged, proving the prune is
#    scoped (count == 1, not 0 or 2).
d8="$WORK/dist-prune"; mkdir -p "$d8/dist/opencode/skills/x/scripts/tests"
cat > "$d8/dist/opencode/skills/x/scripts/tests/test-leak.sh" <<'EOF'
#!/usr/bin/env bash
SBX=$(mktemp -d)
git -C "$SBX" init -q
EOF
cat > "$d8/real-bad.sh" <<'EOF'
#!/usr/bin/env bash
SBX=$(mktemp -d)
git -C "$SBX" init -q
EOF
assert_count "dist/ build output is pruned (only the non-dist script is flagged)" 1 "$d8"

# Rule 2 (issues #1745, #3080; PR #3077): a plugins/*-plugin/hooks/test-*.sh suite running
# git must unset GIT_DIR first. Every fixture here guards its mktemp, so only
# rule 2 can fire.
mk_suite() { # mk_suite <root> <name> <body> [plugin]
  local plugin="${4:-hooks-plugin}"
  mkdir -p "$1/plugins/$plugin/hooks"
  printf '#!/usr/bin/env bash\nset -euo pipefail\n%s\n' "$3" > "$1/plugins/$plugin/hooks/$2"
}
# shellcheck disable=SC2016  # fixture text: the $ is literal script source
SBX_LINES='SBX=$(mktemp -d) || exit 1
git -C "$SBX" init -q'

# 9. Suite runs git with no unset → FLAGGED.
d9="$WORK/r2-missing"; mk_suite "$d9" test-x.sh "$SBX_LINES"
assert_count "hook suite running git without unset GIT_DIR is flagged" 1 "$d9"

# 10. Same suite with the unset before the first git command → NOT flagged.
d10="$WORK/r2-ok"; mk_suite "$d10" test-x.sh "unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR
$SBX_LINES"
assert_count "hook suite with unset GIT_DIR first is not flagged" 0 "$d10"

# 11. Unset placed AFTER the first git command → FLAGGED (too late).
d11="$WORK/r2-late"; mk_suite "$d11" test-x.sh "$SBX_LINES
unset GIT_DIR GIT_WORK_TREE"
assert_count "unset GIT_DIR after the first git command is flagged" 1 "$d11"

# 12. A git command only quoted inside a test-case string → NOT flagged.
d12="$WORK/r2-string"; mk_suite "$d12" test-x.sh 'assert_deny "git commit on main" "git commit -m x"'
assert_count "git quoted in a test-case string is not flagged" 0 "$d12"

# 13. A hook script named test-*.sh that the manifest registers → NOT flagged.
d13="$WORK/r2-registered"; mk_suite "$d13" test-verification.sh "$SBX_LINES"
mkdir -p "$d13/plugins/hooks-plugin/.claude-plugin"
printf '{"hooks":{"TaskCompleted":[{"hooks":[{"type":"command","command":"bash hooks/test-verification.sh"}]}]}}\n' \
  > "$d13/plugins/hooks-plugin/.claude-plugin/plugin.json"
assert_count "registered hook script is not flagged" 0 "$d13"

# 14. A suite in a plugin other than hooks-plugin, no unset → FLAGGED (#3080).
d14="$WORK/r2-other-plugin"; mk_suite "$d14" test-z.sh "$SBX_LINES" session-plugin
assert_count "non-hooks-plugin suite running git without unset is flagged" 1 "$d14"

# 15. Same plugin, with the unset first → NOT flagged.
d15="$WORK/r2-other-plugin-ok"; mk_suite "$d15" test-z.sh "unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR
$SBX_LINES" session-plugin
assert_count "non-hooks-plugin suite with unset first is not flagged" 0 "$d15"

# 16. A test-*.sh registered as a hook in its plugin's hooks/hooks.json → NOT flagged.
d16="$WORK/r2-other-registered"; mk_suite "$d16" test-hook.sh "$SBX_LINES" git-plugin
printf '{"hooks":{"PreToolUse":[{"hooks":[{"type":"command","command":"bash hooks/test-hook.sh"}]}]}}\n' \
  > "$d16/plugins/git-plugin/hooks/hooks.json"
assert_count "test-*.sh registered in another plugin's hooks.json is not flagged" 0 "$d16"

# Rule 2 outside hooks/ (#4173): any test-*.sh suite that creates a repo.
mk_other() { # mk_other <root> <path> <body>
  mkdir -p "$1/$(dirname "$2")"
  printf '#!/usr/bin/env bash\nset -euo pipefail\n%s\n' "$3" > "$1/$2"
}
UNSET='unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR'

# 16a. Suites elsewhere, with no unset → FLAGGED, also inside a one-line function.
d16a="$WORK/r2-anywhere"
mk_other "$d16a" plugins/x-plugin/skills/y/scripts/tests/test-a.sh "$SBX_LINES"
mk_other "$d16a" scripts/tests/test-b.sh 'repo() { mkdir -p "$1" && git -C "$1" -c init.defaultBranch=main init -q; }'
mk_other "$d16a" scripts/tests/test-c.sh 'if git init -q "$1"; then :; fi'
mk_other "$d16a" scripts/tests/test-d.sh 'until git clone -q "$1" "$2"; do sleep 1; done'
assert_count "suites outside hooks/ creating a repo without unset are flagged" 4 "$d16a"

# 16b. Unset first, itself or in a fixture file it sources, or per command → NOT flagged.
d16b="$WORK/r2-anywhere-ok"
mk_other "$d16b" scripts/tests/test-a.sh "$UNSET
$SBX_LINES"
mk_other "$d16b" scripts/tests/fixture.sh "$UNSET"
mk_other "$d16b" scripts/tests/test-b.sh '. "$(dirname "$0")/fixture.sh"
'"$SBX_LINES"
mk_other "$d16b" scripts/tests/test-c.sh 'env -u GIT_DIR -u GIT_WORK_TREE git -C "$1" init -q'
assert_count "suites that clear GIT_DIR themselves, by source or per command are not flagged" 0 "$d16b"

# 16c. A suite that creates no repo, and one that only mentions `git init` → NOT flagged.
d16c="$WORK/r2-anywhere-nogit"
mk_other "$d16c" scripts/tests/test-a.sh 'git -C "$repo_root" log -1
# then git init the fixture
assert "tells the author to git init" true'
assert_count "a suite that creates no repo is not flagged" 0 "$d16c"

# 17. REASON= on ERROR names the first finding; absent on OK; both outputs satisfy
#     the structured-output contract (#2760).
CONTRACT="$SCRIPT_DIR/check-structured-output-contract.sh"
assert_true() {
  if [ "$2" = "true" ]; then printf "  PASS: %s\n" "$1"; PASS=$((PASS + 1)); else
    printf "  FAIL: %s\n" "$1"; FAIL=$((FAIL + 1)); fi
}
out_bad="$(bash "$LINTER" "$d6" 2>&1)"
out_ok="$(bash "$LINTER" "$d2" 2>&1)"
grep -q '^REASON=.*unguarded mktemp -d.* (+1 more)$' <<<"$out_bad" && r=true || r=false
assert_true "ERROR output carries a bounded REASON= with the (+N more) suffix" "$r"
grep -q '^REASON=unguarded_mktemp_dir: indirect.sh:2: unguarded mktemp -d' <<<"$out_bad" && r=true || r=false
assert_true "REASON= opens with the first row's TYPE= (#3165)" "$r"
grep -q '^  - SEVERITY=ERROR TYPE=unguarded_mktemp_dir FILE=indirect.sh LINE=2 ' <<<"$out_bad" && r=true || r=false
assert_true "rule-1 ISSUES rows carry TYPE=unguarded_mktemp_dir (#3165)" "$r"
out_r2="$(bash "$LINTER" "$d9" 2>&1)"
grep -q '^REASON=missing_git_dir_unset: plugins/hooks-plugin/hooks/test-x.sh:' <<<"$out_r2" && r=true || r=false
assert_true "rule-2 REASON= opens with TYPE=missing_git_dir_unset (#3165)" "$r"
grep -q '^  - SEVERITY=ERROR TYPE=missing_git_dir_unset FILE=plugins/hooks-plugin/hooks/test-x.sh LINE=' <<<"$out_r2" && r=true || r=false
assert_true "rule-2 ISSUES rows carry TYPE=missing_git_dir_unset (#3165)" "$r"
printf '%s\n' "$out_r2" | bash "$CONTRACT" --validate - >/dev/null 2>&1 && r=true || r=false
assert_true "rule-2 ERROR output satisfies the structured-output contract" "$r"
grep -q '^REASON=' <<<"$out_ok" && r=false || r=true
assert_true "OK output carries no REASON=" "$r"
printf '%s\n' "$out_bad" | bash "$CONTRACT" --validate - >/dev/null 2>&1 && r=true || r=false
assert_true "ERROR output satisfies the structured-output contract" "$r"
printf '%s\n' "$out_ok" | bash "$CONTRACT" --validate - >/dev/null 2>&1 && r=true || r=false
assert_true "OK output satisfies the structured-output contract" "$r"

echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
