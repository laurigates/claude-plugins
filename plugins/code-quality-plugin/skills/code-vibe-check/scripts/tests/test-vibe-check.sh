#!/usr/bin/env bash
# Regression test for code-vibe-check/scripts/{vibe_metrics.py,vibe_score.py}.
#
# Every guard below pins a detector bug that a calibration repo exposed while
# the skill was built; each one made a real repo score wrongly.
#
# Guards:
#   A. custom assertion macros (eqnice!, assert_eq_printed!) count as assertions
#   B. a test delegating to a helper (.test(), check_*) counts as asserting
#   C. a #[test] inside a macro_rules! template is skipped, not misattributed
#   D. braces inside a raw-string JSON fixture do not truncate the test body
#   E. CI that runs `${{ env.CARGO }} test` is detected as running tests
#   F. a first commit holding most of the code is a snapshot import, and
#      velocity is measured after it
#   G. AI tool files count only when tracked; an untracked .claude/ does not
#   H. AI co-author trailers are counted per commit
#   I. the duplication detector finds identical files and passes distinct ones
#   J. scoring direction: a low no-assert rate raises the control score
#   K. every metric rubric.json names (any_of members included) is emitted by
#      the collector or derived by the scorer (rubric and collector cannot drift)
#   L. the commit-shape criterion scores either shape: an agent loop (many
#      commits a day, ralph-os) and a dump (big commits, Ographis) both score 2
#   M. under 5 commits after a snapshot import, history criteria are n/a and the
#      scorecard says so (Win-box: one import, then README edits)
#   N. vendored code (js-lib/, *.min.js) is not counted as the project's own
#   O. a mixed-language repo is measured as a whole, not by its majority language
#   P. a lockfile in a nested directory counts (RuView: v2/Cargo.lock, no root
#      lockfile); one inside node_modules/ does not
#   Q. bundler caches (.vite/deps, .next) are not counted as source (RuView:
#      a committed .vite/deps held a 21k-line react-dom bundle)
set -uo pipefail

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
metrics="$script_dir/../vibe_metrics.py"
score="$script_dir/../vibe_score.py"
rubric="$script_dir/../../rubric.json"

pass_count=0
fail_count=0
assert() {
  if [ "$2" = "true" ]; then
    pass_count=$((pass_count + 1))
  else
    fail_count=$((fail_count + 1))
    echo "FAIL: $1"
  fi
}
val() { grep -E "^$1=" <<<"$2" | head -1 | cut -d= -f2-; }

tmp="$(mktemp -d)" || { echo 'mktemp failed' >&2; exit 1; }
trap 'rm -rf "$tmp"' EXIT

g() { git -C "$1" -c core.hooksPath=/dev/null -c user.name=t -c user.email=t@example.invalid "${@:2}"; }
newrepo() { mkdir -p "$1" && git -C "$1" init -q; }

# --- Rust fixture for A–E ---------------------------------------------------
r="$tmp/rust"
newrepo "$r"
mkdir -p "$r/src" "$r/.github/workflows"
cat >"$r/src/lib.rs" <<'EOF'
pub fn add(a: i32, b: i32) -> i32 {
    a + b
}

macro_rules! gen_test {
    ($name:ident) => {
        #[test]
        fn $name() {
            let _ = 1;
        }
    };
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn custom_macro() {
        eqnice!(add(1, 2), 3);
    }

    #[test]
    fn delegated() {
        Tester::new("x").expected("y").test();
    }

    #[test]
    fn raw_string_fixture() {
        let j = r#"{"a": {"b": 1}}"#;
        let k = r#"{"c": }"#;
        assert_eq!(add(1, 1), 2);
    }

    fn helper_without_assert() -> String {
        String::new()
    }
}
EOF
cat >"$r/.github/workflows/ci.yml" <<'EOF'
env:
  CARGO: cargo
jobs:
  test:
    steps:
      - run: ${{ env.CARGO }} test --verbose
EOF
g "$r" add -A && g "$r" commit -qm init
out="$(python3 -I "$metrics" "$r" --lang rust --sample-dir "$tmp/rs-samples")"

assert "A/B/D: 3 real tests, none without an assertion (got TESTS=$(val TESTS "$out"), NO_ASSERT=$(val TEST_NO_ASSERT_PCT "$out"))" \
  "$([ "$(val TESTS "$out")" = 3 ] && [ "$(val TEST_NO_ASSERT_PCT "$out")" = 0.0 ] && echo true)"
assert "C: macro template is not a test (no_assert list must be empty)" \
  "$([ ! -s "$tmp/rs-samples/no_assert_tests.txt" ] && echo true)"
assert "E: \${{ env.CARGO }} test detected (CI_TEST=$(val CI_TEST "$out"))" \
  "$([ "$(val CI_TEST "$out")" = 1 ] && echo true)"

# --- F: snapshot import -----------------------------------------------------
s="$tmp/snap"
newrepo "$s"
mkdir -p "$s/src"
python3 -I -c "print('\n'.join(f'pub fn f{i}() -> i32 {{ {i} }}' for i in range(6000)))" >"$s/src/big.rs"
g "$s" add -A && GIT_AUTHOR_DATE=2026-01-01T00:00:00 GIT_COMMITTER_DATE=2026-01-01T00:00:00 g "$s" commit -qm "import"
for i in 1 2 3 4 5; do
  echo "pub fn s$i() -> i32 { $i }" >"$s/src/s$i.rs"
  g "$s" add -A && GIT_AUTHOR_DATE="2026-01-1${i}T00:00:00" GIT_COMMITTER_DATE="2026-01-1${i}T00:00:00" g "$s" commit -qm "small $i"
done
out="$(python3 -I "$metrics" "$s" --lang rust)"
assert "F: snapshot import detected (SNAPSHOT_IMPORT=$(val SNAPSHOT_IMPORT "$out"))" \
  "$([ "$(val SNAPSHOT_IMPORT "$out")" = 1 ] && echo true)"
assert "F: velocity excludes the import (NET_SRC_LINES_PER_DAY=$(val NET_SRC_LINES_PER_DAY "$out"))" \
  "$([ "$(val NET_SRC_LINES_PER_DAY "$out")" -lt 10 ] && echo true)"

# --- G/H: AI tool files and trailers ----------------------------------------
a="$tmp/ai"
newrepo "$a"
printf 'def f():\n    return 1\n' >"$a/m.py"
echo "# agents" >"$a/AGENTS.md"
mkdir -p "$a/.claude" && echo '{}' >"$a/.claude/settings.local.json"
g "$a" add m.py AGENTS.md
g "$a" commit -qm "feat: one" -m "Co-Authored-By: Claude Opus <noreply@anthropic.com>"
printf 'def g():\n    return 2\n' >>"$a/m.py"
g "$a" add m.py && g "$a" commit -qm "feat: two"
out="$(python3 -I "$metrics" "$a" --lang python)"
assert "G: tracked AGENTS.md counted, untracked .claude/ not (AI_TOOL_FILE_LIST=$(val AI_TOOL_FILE_LIST "$out"))" \
  "$([ "$(val AI_TOOL_FILE_LIST "$out")" = AGENTS.md ] && echo true)"
assert "H: 1 of 2 commits has an AI trailer (AI_TRAILER_COMMIT_PCT=$(val AI_TRAILER_COMMIT_PCT "$out"))" \
  "$([ "$(val AI_TRAILER_COMMIT_PCT "$out")" = 50.0 ] && echo true)"

# --- I: duplication control -------------------------------------------------
d="$tmp/dup"
mkdir -p "$d"
python3 -I -c "print('\n'.join(f'def f{i}(x):\n    y = x * {i}\n    return y + {i}' for i in range(40)))" >"$d/a.py"
cp "$d/a.py" "$d/b.py"
out="$(python3 -I "$metrics" "$d" --lang python)"
assert "I: identical files are duplicated (DUP_WINDOW_PCT=$(val DUP_WINDOW_PCT "$out"))" \
  "$(python3 -I -c "print('true' if float('$(val DUP_WINDOW_PCT "$out")') > 90 else '')")"
rm "$d/b.py"
out="$(python3 -I "$metrics" "$d" --lang python)"
assert "I: a single file has no duplication (DUP_WINDOW_PCT=$(val DUP_WINDOW_PCT "$out"))" \
  "$([ "$(val DUP_WINDOW_PCT "$out")" = 0.0 ] && echo true)"

# --- J: scoring direction ---------------------------------------------------
card="$(printf 'LANG=rust\nSRC_LINES=1000\nTESTS=10\nTEST_NO_ASSERT_PCT=0.0\n' | python3 -I "$score" --rubric "$rubric")"
assert "J: 0% no-assert tests scores 2 on C3" \
  "$(grep -qE '^\| C3 \| TEST_NO_ASSERT_PCT \| 0 \| 2 \|' <<<"$card" && echo true)"
card="$(printf 'LANG=rust\nSRC_LINES=1000\nTESTS=10\nTEST_NO_ASSERT_PCT=50\n' | python3 -I "$score" --rubric "$rubric")"
assert "J: 50% no-assert tests scores 0 on C3" \
  "$(grep -qE '^\| C3 \| TEST_NO_ASSERT_PCT \| 50 \| 0 \|' <<<"$card" && echo true)"

# --- K: rubric metrics exist ------------------------------------------------
emitted="$(python3 -I "$metrics" "$r" --lang rust | cut -d= -f1; printf 'CI_GATES\nSUPPLY_CHAIN\nDOC_TEST_DRIFT_PCT\n')"
missing="$(python3 -I -c "
import json, sys
r = json.load(open(sys.argv[1]))
have = set(sys.argv[2].split())
need = [s['metric'] for a in ('provenance', 'control') for c in r[a]['criteria'] for s in c.get('any_of', [c])]
print(' '.join(m for m in need if m not in have))
" "$rubric" "$emitted")"
assert "K: rubric metrics missing from collector: [$missing]" "$([ -z "$missing" ] && echo true)"

# --- L: commit shape scores either shape ------------------------------------
base='LANG=rust\nSRC_LINES=1000\nTESTS=10\nGIT_COMMITS=40\nPOST_IMPORT_COMMITS=40\n'
card="$(printf '%b' "${base}BIG_COMMIT_SHARE_PCT=0\nCOMMITS_PER_ACTIVE_DAY=16.6\n" | python3 -I "$score" --rubric "$rubric")"
assert "L: agent-loop cadence scores 2 on P3" \
  "$(grep -qE '^\| P3 \| COMMIT_SHAPE \(COMMITS_PER_ACTIVE_DAY\) \| 16.6 \| 2 \|' <<<"$card" && echo true)"
card="$(printf '%b' "${base}BIG_COMMIT_SHARE_PCT=99\nCOMMITS_PER_ACTIVE_DAY=1.2\n" | python3 -I "$score" --rubric "$rubric")"
assert "L: dump-shaped history scores 2 on P3" \
  "$(grep -qE '^\| P3 \| COMMIT_SHAPE \(BIG_COMMIT_SHARE_PCT\) \| 99 \| 2 \|' <<<"$card" && echo true)"

# --- M: thin post-import history is n/a -------------------------------------
card="$(printf 'LANG=ts\nSRC_LINES=1000\nGIT_COMMITS=7\nPOST_IMPORT_COMMITS=3\nNET_SRC_LINES_PER_DAY=-5\nBIG_COMMIT_SHARE_PCT=0\nCOMMITS_PER_ACTIVE_DAY=1\n' | python3 -I "$score" --rubric "$rubric")"
assert "M: P1 and P3 are n/a and the header says history n/a" \
  "$(grep -qE '^\| P1 \| NET_SRC_LINES_PER_DAY \| n/a' <<<"$card" && grep -qE '^\| P3 \| COMMIT_SHAPE \| n/a' <<<"$card" && grep -q 'history: n/a' <<<"$card" && echo true)"

# --- N/O: vendored code skipped; mixed languages measured together ----------
v="$tmp/mixed"
newrepo "$v"
mkdir -p "$v/src" "$v/js-lib" "$v/tools"
printf 'pub fn a() -> i32 {\n    1\n}\n' >"$v/src/lib.rs"
printf 'def b():\n    return 2\n' >"$v/tools/gen.py"
python3 -I -c "print('\n'.join(f'var v{i} = {i};' for i in range(500)))" >"$v/js-lib/crypto.js"
python3 -I -c "print('\n'.join(f'var w{i} = {i};' for i in range(500)))" >"$v/src/app.min.js"
g "$v" add -A && g "$v" commit -qm init
out="$(python3 -I "$metrics" "$v")"
assert "N: vendored JS not counted (SRC_LINES=$(val SRC_LINES "$out"), expected 5)" \
  "$([ "$(val SRC_LINES "$out")" = 5 ] && echo true)"
assert "O: both languages measured (LANG=$(val LANG "$out"))" \
  "$([ "$(val LANG "$out")" = rust+python ] && echo true)"

# --- P: nested lockfiles ----------------------------------------------------
l="$tmp/locks"
mkdir -p "$l/src" "$l/v2" "$l/node_modules/dep"
printf 'pub fn a() -> i32 {\n    1\n}\n' >"$l/src/lib.rs"
echo '{}' >"$l/node_modules/dep/package-lock.json"
out="$(python3 -I "$metrics" "$l" --lang rust)"
assert "P: a lockfile only under node_modules/ does not count (LOCKFILE=$(val LOCKFILE "$out"))" \
  "$([ "$(val LOCKFILE "$out")" = 0 ] && echo true)"
echo '# lock' >"$l/v2/Cargo.lock"
out="$(python3 -I "$metrics" "$l" --lang rust)"
assert "P: nested v2/Cargo.lock counts (LOCKFILE=$(val LOCKFILE "$out"))" \
  "$([ "$(val LOCKFILE "$out")" = 1 ] && echo true)"

# --- Q: bundler caches are not source ---------------------------------------
c="$tmp/caches"
mkdir -p "$c/ui/src" "$c/ui/.vite/deps" "$c/web/.next/static"
printf 'export function a(): number {\n  return 1;\n}\n' >"$c/ui/src/app.ts"
python3 -I -c "print('\n'.join(f'var r{i} = {i};' for i in range(500)))" >"$c/ui/.vite/deps/react-dom_client.js"
python3 -I -c "print('\n'.join(f'var n{i} = {i};' for i in range(500)))" >"$c/web/.next/static/chunk.js"
out="$(python3 -I "$metrics" "$c" --lang ts)"
assert "Q: .vite/deps and .next not counted (SRC_LINES=$(val SRC_LINES "$out"), expected 3)" \
  "$([ "$(val SRC_LINES "$out")" = 3 ] && echo true)"

echo "passed=$pass_count failed=$fail_count"
[ "$fail_count" -eq 0 ]
