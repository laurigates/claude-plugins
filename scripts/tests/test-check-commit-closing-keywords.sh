#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016  # file-level: guard idiom, and fixture bodies hold literal $ and backticks in single quotes
# Regression test for scripts/check-commit-closing-keywords.sh
#
# The defect this guards (#3801): git-plugin skills and the bash-antipatterns
# hook message taught commit messages ending in `Fixes #123`. GitHub closes an
# issue from a commit message that lands on the default branch whatever the PR
# body says, so an agent following the example closed an issue the PR body
# only referenced.
#
# Guards:
#   A. the real repo is clean (exit 0) and actually scanned something
#   B. the pre-fix shapes are rejected: `git commit -m "...` ending in
#      `Fixes #123"`, a heredoc commit with `Closes #N`, a cross-repo
#      `Fixes org/lib#42`, and a hook script's commit-message nudge
#   C. the fixed shape (`Refs #123`) passes
#   D. a PR body in the same fence, after the commit message ends, may close
#   E. a closing keyword outside a fence, or in a fence with no `git commit`,
#      is not flagged (the PR-body examples skills teach)
#   F. hook test scripts (test-*.sh) are not scanned
#   G. an unknown argument exits 2
#   H. a tree with nothing to scan is STATUS=ERROR TYPE=nothing_scanned
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
checker="$repo_root/scripts/check-commit-closing-keywords.sh"

pass_count=0
fail_count=0
assert() {
  if [ "$2" = "true" ]; then pass_count=$((pass_count + 1)); else echo "FAIL: $1" >&2; fail_count=$((fail_count + 1)); fi
}
contains() { grep -qF -- "$2" <<<"$1" && echo true || echo false; }
lacks() { [ "$(contains "$1" "$2")" = "false" ] && echo true || echo false; }
run() { OUT="$(bash "$checker" --project-dir "$1" 2>&1)"; RC=$?; }

tmp="$(mktemp -d)" || { echo "FAIL: mktemp" >&2; exit 1; }
[ -n "$tmp" ] && [ -d "$tmp" ] || { echo "FAIL: mktemp returned no dir" >&2; exit 1; }
trap 'rm -rf "$tmp"' EXIT

FENCE='```'
skill() { mkdir -p "$1/plugins/x-plugin/skills/s"; printf '%s\n' "$2" >"$1/plugins/x-plugin/skills/s/SKILL.md"; }

echo "=== TEST A: real repo is clean ==="
run "$repo_root"
assert "A: real repo exits 0 (got $RC): $OUT" "$([ "$RC" -eq 0 ] && echo true || echo false)"
assert "A: real repo reports zero hits" "$(contains "$OUT" 'CLOSING_KEYWORDS_IN_COMMITS=0')"
assert "A: real repo scanned files" "$(lacks "$OUT" 'FILES_SCANNED=0')"

echo "=== TEST B: pre-fix shapes are rejected ==="
d="$tmp/b1"; skill "$d" "$FENCE"'bash
git commit -m "fix(api): handle timeout

Fixes #123"
'"$FENCE"
run "$d"
assert "B1: -m commit with Fixes exits 1" "$([ "$RC" -eq 1 ] && echo true || echo false)"
assert "B1: names file and line" "$(contains "$OUT" 'FILE=plugins/x-plugin/skills/s/SKILL.md LINE=4')"

d="$tmp/b2"; skill "$d" "$FENCE"'bash
git commit -m "$(cat <<'"'"'EOF'"'"'
feat(auth): add OAuth2

Closes #N
EOF
)"
'"$FENCE"
run "$d"
assert "B2: heredoc commit with Closes #N exits 1: $OUT" "$([ "$RC" -eq 1 ] && echo true || echo false)"

d="$tmp/b3"; skill "$d" "$FENCE"'bash
git commit -m "fix(shared): x

Fixes org/shared-lib#42"
'"$FENCE"
run "$d"
assert "B3: cross-repo Fixes exits 1" "$([ "$RC" -eq 1 ] && echo true || echo false)"

d="$tmp/b4"; mkdir -p "$d/plugins/x-plugin/hooks"
cat >"$d/plugins/x-plugin/hooks/nudge.sh" <<'HOOK'
block "REMINDER: Use HEREDOC directly in git commit:

git commit -m \"\$(cat <<'EOF'
type(scope): description

Fixes #123
EOF
)\""
HOOK
run "$d"
assert "B4: hook nudge with Fixes exits 1: $OUT" "$([ "$RC" -eq 1 ] && echo true || echo false)"
assert "B4: names the hook script" "$(contains "$OUT" 'FILE=plugins/x-plugin/hooks/nudge.sh')"

echo "=== TEST C: the fixed shape passes ==="
d="$tmp/c"; skill "$d" "$FENCE"'bash
git commit -m "fix(api): handle timeout

Refs #123"
'"$FENCE"
run "$d"
assert "C: Refs passes: $OUT" "$([ "$RC" -eq 0 ] && echo true || echo false)"

echo "=== TEST D: a PR body after the commit message may close ==="
d="$tmp/d"; skill "$d" "$FENCE"'bash
git commit -m "fix(api): handle timeout

Refs #123"
gh pr create --title "fix(api): handle timeout" --body "Fixes #123"
'"$FENCE"
run "$d"
assert "D: PR body after commit passes: $OUT" "$([ "$RC" -eq 0 ] && echo true || echo false)"

echo "=== TEST E: closing keywords outside commit messages ==="
d="$tmp/e"; skill "$d" 'Put `Fixes #123` in the PR body.

'"$FENCE"'markdown
Summary of the change.

Fixes #123
'"$FENCE"
run "$d"
assert "E: prose and PR-body fence pass: $OUT" "$([ "$RC" -eq 0 ] && echo true || echo false)"

echo "=== TEST F: hook test scripts are not scanned ==="
d="$tmp/f"; mkdir -p "$d/plugins/x-plugin/hooks"; skill "$d" "clean"
printf '%s\n' 'git commit -F - <<EOF' 'fix: x' '' 'Fixes #1' 'EOF' >"$d/plugins/x-plugin/hooks/test-nudge.sh"
run "$d"
assert "F: test-*.sh ignored: $OUT" "$([ "$RC" -eq 0 ] && echo true || echo false)"

echo "=== TEST G: unknown argument ==="
OUT="$(bash "$checker" --bogus 2>&1)"; RC=$?
assert "G: unknown argument exits 2" "$([ "$RC" -eq 2 ] && echo true || echo false)"

echo "=== TEST H: nothing to scan ==="
d="$tmp/h"; mkdir -p "$d"
run "$d"
assert "H: empty tree exits 1" "$([ "$RC" -eq 1 ] && echo true || echo false)"
assert "H: reports nothing_scanned" "$(contains "$OUT" 'TYPE=nothing_scanned')"

echo ""
echo "Results: $pass_count passed, $fail_count failed"
[ "$fail_count" -eq 0 ]
