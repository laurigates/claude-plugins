#!/usr/bin/env bash
# Regression test for scripts/select-skill-tests.py: the pull-request test
# selector for `Test: Skill scripts`.
#
# Semantic, not syntactic: it runs the real selector (and, through it, the real
# runner's --list discovery) over a planted fixture tree and asserts which tests
# each diff selects. Every "not selected" assertion is paired with a positive
# control in the same case, so a selector that picked nothing, or everything,
# cannot pass.
# shellcheck disable=SC2016  # fixture scripts are planted with their $ unexpanded
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SELECTOR="$REPO_ROOT/scripts/select-skill-tests.py"
RUNNER="$REPO_ROOT/scripts/run-skill-script-tests.sh"

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

pass=0
fail=0
check() { # check <description> <expected> <actual>
    if [ "$2" = "$3" ]; then
        pass=$((pass + 1))
    else
        fail=$((fail + 1))
        printf 'FAIL: %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"
    fi
}
has() { grep -qxF -- "TEST=$1" <<<"$2" && echo yes || echo no; }
mode() { sed -n 's/^MODE=//p' <<<"$1"; }
select_for() { printf '%s\n' "$@" | python3 "$SELECTOR" --root "$ROOT" --changed -; }
plant() { mkdir -p "$(dirname "$ROOT/$1")"; printf '%s\n' "${@:2}" > "$ROOT/$1"; }

ROOT="$WORK/tree"
mkdir -p "$ROOT/scripts"
cp "$RUNNER" "$ROOT/scripts/run-skill-script-tests.sh"

# alpha's test uses only its own plugin.
plant plugins/alpha-plugin/skills/a/scripts/a.sh 'echo a'
plant plugins/alpha-plugin/skills/a/scripts/tests/test-a.sh \
    '# plugins/beta-plugin/skills/b/scripts/b.sh is named in a comment only' \
    'bash "$(dirname "$0")/../a.sh"'
# gamma's test reaches beta through a sourced helper (two hops).
plant plugins/beta-plugin/skills/b/scripts/b.sh 'echo b'
plant plugins/gamma-plugin/scripts/helper.sh 'source "$REPO_ROOT/plugins/beta-plugin/skills/b/scripts/b.sh"'
plant plugins/gamma-plugin/scripts/tests/test-g.sh 'source "$REPO_ROOT/plugins/gamma-plugin/scripts/helper.sh"'
# A root guard that scans every plugin.
plant scripts/check-all.sh 'for f in */skills/*/SKILL.md; do :; done'
plant scripts/tests/test-check-all.sh 'bash "$REPO_ROOT/scripts/check-all.sh"'
# A root guard that reads one doc.
plant docs/map.md '# map'
plant scripts/tests/test-map.sh 'grep -q map "$REPO_ROOT/docs/map.md"'
plant README.md 'readme'
# A guard reached through a directory variable that points one level up.
plant scripts/guard-up.sh 'echo up'
plant scripts/tests/test-up.sh 'SCRIPTS_DIR="$(cd "$(dirname "$0")/.." && pwd)"' 'bash "$SCRIPTS_DIR/guard-up.sh"'
# A guard whose script the PR deletes (absent from the tree).
plant scripts/tests/test-gone.sh 'bash "$REPO_ROOT/scripts/gone.sh"'
# A test that only names the docs/ directory as a path prefix.
plant docs/other.md '# other'
plant scripts/tests/test-prefix.sh 'DOCS="$REPO_ROOT/docs"; echo "$DOCS/generated.md"'
# delta's shim globs its Python suites; the suite loads a fixture generator
# that builds hook paths from pathlib joins (#4149). Three hops, no full path.
plant plugins/delta-plugin/scripts/tests/test-delta.sh \
    'TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"' \
    'for suite in "$TESTS_DIR"/test_*.py; do python3 "$suite"; done'
plant plugins/delta-plugin/scripts/tests/test_delta.py \
    'HERE = Path(__file__).resolve().parent' \
    'FIXTURES = HERE / "fixtures"' \
    'GEN_DIR = FIXTURES / "gen"' \
    'load(GEN_DIR / "generate.py")'
plant plugins/delta-plugin/scripts/tests/fixtures/gen/generate.py \
    'HERE = Path(__file__).resolve().parent' \
    'REPO_ROOT = HERE.parents[4]' \
    'HOOKS = REPO_ROOT / "epsilon-plugin" / "hooks"' \
    'NUDGE = HOOKS / "nudge.sh"' \
    'MANIFEST = REPO_ROOT / "epsilon-plugin" / ".claude-plugin" / "plugin.json"'
plant plugins/epsilon-plugin/hooks/nudge.sh 'echo nudge'
plant plugins/epsilon-plugin/.claude-plugin/plugin.json '{}'
plant plugins/epsilon-plugin/README.md 'epsilon'

# CASE 1: a change inside beta reaches gamma's test through the helper, and the
# corpus-wide guard; alpha's comment-only mention does not count.
out="$(select_for plugins/beta-plugin/skills/b/scripts/b.sh)"
check "case 1: scoped" "scoped" "$(mode "$out")"
check "case 1: two-hop reference selects gamma" "yes" "$(has plugins/gamma-plugin/scripts/tests/test-g.sh "$out")"
check "case 1: corpus-wide guard selected" "yes" "$(has scripts/tests/test-check-all.sh "$out")"
check "case 1: comment-only mention ignored" "no" "$(has plugins/alpha-plugin/skills/a/scripts/tests/test-a.sh "$out")"
check "case 1: unrelated doc guard not selected" "no" "$(has scripts/tests/test-map.sh "$out")"

# CASE 2: any file in a plugin selects that plugin's tests (owner rule).
out="$(select_for plugins/alpha-plugin/skills/a/SKILL.md)"
check "case 2: owner rule selects alpha" "yes" "$(has plugins/alpha-plugin/skills/a/scripts/tests/test-a.sh "$out")"
check "case 2: gamma not selected" "no" "$(has plugins/gamma-plugin/scripts/tests/test-g.sh "$out")"

# CASE 3: a root doc selects only the guard naming it; no plugin is touched, so
# the corpus-wide guard stays out.
out="$(select_for docs/map.md)"
check "case 3: doc guard selected" "yes" "$(has scripts/tests/test-map.sh "$out")"
check "case 3: corpus guard not selected without a plugin change" "no" "$(has scripts/tests/test-check-all.sh "$out")"

# CASE 4: a diff no test can reach selects nothing.
out="$(select_for README.md)"
check "case 4: mode none" "none" "$(mode "$out")"
check "case 4: zero selected" "SELECTED=0" "$(grep -m1 '^SELECTED=' <<<"$out")"

# CASE 5: the runner, the selector and the workflow force a full run.
for f in scripts/run-skill-script-tests.sh scripts/select-skill-tests.py .github/workflows/test-skill-scripts.yml scripts/required-to-run-tests.txt; do
    check "case 5: $f forces MODE=all" "all" "$(mode "$(select_for "$f")")"
done

# CASE 6: a changed test selects itself.
out="$(select_for scripts/tests/test-map.sh)"
check "case 6: self rule" "yes" "$(has scripts/tests/test-map.sh "$out")"

# CASE 7: an empty diff selects nothing, and the contract lines are present.
out="$(: | python3 "$SELECTOR" --root "$ROOT" --changed -)"
check "case 7: empty diff is MODE=none" "none" "$(mode "$out")"
check "case 7: STATUS line" "STATUS=OK" "$(grep -m1 '^STATUS=' <<<"$out")"
check "case 7: discovery counted the fixture's tests" "DISCOVERED=8" "$(grep -m1 '^DISCOVERED=' <<<"$out")"

# CASE 8: naming a bare top-level directory is a path prefix, not a dependency
# on every file under it; the guard naming docs/map.md is the control.
out="$(select_for docs/other.md docs/map.md)"
check "case 8: bare docs/ prefix does not select" "no" "$(has scripts/tests/test-prefix.sh "$out")"
check "case 8: control: docs/map.md guard selected" "yes" "$(has scripts/tests/test-map.sh "$out")"

# CASE 9: `$SCRIPTS_DIR` set to the test's parent: the tail resolves against
# an ancestor when the test's own directory has no such file.
out="$(select_for scripts/guard-up.sh)"
check "case 9: directory variable one level up selects the guard's test" "yes" "$(has scripts/tests/test-up.sh "$out")"
check "case 9: control: unrelated guard test not selected" "no" "$(has scripts/tests/test-map.sh "$out")"

# CASE 10: a deleted file still selects the tests that name it.
out="$(select_for scripts/gone.sh)"
check "case 10: deleted dependency selects its test" "yes" "$(has scripts/tests/test-gone.sh "$out")"
check "case 10: control: unrelated test not selected" "no" "$(has scripts/tests/test-up.sh "$out")"

# CASE 11: a hook source read by a fixture generator selects the shim that
# globs the suite loading that generator (#4149).
for f in plugins/epsilon-plugin/hooks/nudge.sh plugins/epsilon-plugin/.claude-plugin/plugin.json; do
    out="$(select_for "$f")"
    check "case 11: $f selects the delta shim" "yes" "$(has plugins/delta-plugin/scripts/tests/test-delta.sh "$out")"
done
out="$(select_for plugins/epsilon-plugin/README.md)"
check "case 11: control: unread epsilon file does not select the delta shim" "no" "$(has plugins/delta-plugin/scripts/tests/test-delta.sh "$out")"

# CASE 12: the workflow's select step, run with a stub selector. It installs the
# video tools (`video`) unless the selection rules out every video-plugin test: a
# selector that crashes leaves the mode empty, and the suite then runs in full.
STEP="$WORK/select-step.sh"
awk '/^      - name: / { on = ($0 ~ /Select tests for this pull request$/); body = 0; next }
     on && body && /^ *$/ { print ""; next }
     on && body && !/^          / { on = 0 }
     on && body { print substr($0, 11) }
     on && /^        run: \|$/ { body = 1 }' "$REPO_ROOT/.github/workflows/test-skill-scripts.yml" > "$STEP"
check "case 12: the step was found" "1" "$(grep -c 'select-skill-tests.py' "$STEP")"
mkdir "$WORK/shim" "$WORK/runner"
printf '#!/bin/sh\nexit 0\n' > "$WORK/shim/git"
printf '#!/bin/sh\nprintf "$STUB_OUT"\nexit "$STUB_RC"\n' > "$WORK/shim/python3"
chmod +x "$WORK/shim/git" "$WORK/shim/python3"
step() { # step <selector's output> <its exit code>: the step's outputs on one line
    : > "$WORK/github-output"
    STUB_OUT="$1" STUB_RC="$2" PATH="$WORK/shim:$PATH" RUNNER_TEMP="$WORK/runner" \
        GITHUB_OUTPUT="$WORK/github-output" bash -e "$STEP" >/dev/null 2>&1
    tr '\n' ' ' < "$WORK/github-output"
}
video_test=plugins/video-plugin/skills/x/scripts/tests/test-x.sh
check "case 12: a crashed selector installs the video tools" "mode= video=true " "$(step 'Traceback\n' 1)"
check "case 12: MODE=all does" "mode=all video=true " "$(step 'MODE=all\n' 0)"
check "case 12: a selected video-plugin test does" "mode=scoped video=true " "$(step "MODE=scoped\nTEST=scripts/a.sh\nTEST=$video_test\n" 0)"
check "case 12: other tests do not" "mode=scoped video=false " "$(step "MODE=scoped\nTEST=scripts/a.sh\nWHY=$video_test\n" 0)"
check "case 12: MODE=none does not" "mode=none video=false " "$(step 'MODE=none\n' 0)"

echo "=== SUMMARY ==="
echo "PASS_COUNT=${pass}"
echo "FAIL_COUNT=${fail}"
if [ "$fail" -eq 0 ]; then
    echo "STATUS=OK"
    exit 0
fi
echo "STATUS=FAIL"
exit 1
