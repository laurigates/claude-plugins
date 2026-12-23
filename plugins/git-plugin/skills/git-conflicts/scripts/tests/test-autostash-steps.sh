#!/usr/bin/env bash
# Runs the "Autostash Conflicts" commands from REFERENCE.md against a real
# autostash conflict in a scratch repository. The commands are read out of the
# document, so an edit that breaks them fails here.
#
# Load-bearing invariants:
#   - the state is recognised although no merge or rebase is in progress, and a
#     leftover REBASE_HEAD does not read as one
#   - the comparison shows an edit that the resolution lost, a new file included
#   - finishing leaves HEAD alone, nothing staged and only that stash dropped
#
# Run: bash plugins/git-plugin/skills/git-conflicts/scripts/tests/test-autostash-steps.sh
set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid
export GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid

skill_dir=$(cd "$(dirname "$0")/../.." && pwd)
section=$(sed -n '/^## Autostash Conflicts/,/^## [^A]/p' "$skill_dir/REFERENCE.md")

sandbox=$(mktemp -d "${TMPDIR:-/tmp}/test-autostash-steps.XXXXXX") || exit 1
if [ -z "$sandbox" ] || [ ! -d "$sandbox" ]; then
  echo "FAIL: mktemp -d produced no directory" >&2
  exit 1
fi
cleanup() { rm -rf "$sandbox"; }
trap cleanup EXIT

pass=0
fail=0
ok() { printf 'PASS %s\n' "$1"; pass=$((pass + 1)); }
bad() { printf 'FAIL %s\n' "$1"; fail=$((fail + 1)); }
assert_eq() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1 (expected '$3', got '$2')"; fi; }
assert_has() { if grep -qF -- "$3" <<<"$2"; then ok "$1"; else bad "$1 (missing '$3')"; fi; }
assert_lacks() { if grep -qF -- "$3" <<<"$2"; then bad "$1 (unexpected '$3')"; else ok "$1"; fi; }

# doc_cmd <prefix>: the section's one code line that starts with <prefix>.
doc_cmd() { grep -m1 -F -- "$1" <<<"$(sed -n -E 's/^ *((git|diff) )/\1/p' <<<"$section")"; }
compare=$(doc_cmd 'diff <(')
unstage=$(doc_cmd 'git restore --staged')
identify=$(doc_cmd 'git stash list -1')
drop=$(doc_cmd 'git stash drop')
for cmd in "$compare" "$unstage" "$identify" "$drop"; do
  [ -n "$cmd" ] || { bad "REFERENCE.md has every documented command"; echo "PASSED=$pass FAILED=$fail"; exit 1; }
done
ok "REFERENCE.md has every documented command"
assert_has "SKILL.md routes here" "$(cat "$skill_dir/SKILL.md")" "REFERENCE.md#autostash-conflicts"

# conflicted <pull flags>: a clone whose pull could not reapply the user's edits:
# one conflicting line, one clean edit in the same file, another file, a new file.
conflicted() {
  rm -rf "${sandbox:?}/up" "${sandbox:?}/me"
  git init -q -b main "$sandbox/up"
  cd "$sandbox/up" || exit 1
  printf '%s\n' v1 b c d e f g h >pins
  echo x >other
  git add . && git commit -qm base
  git clone -q "$sandbox/up" "$sandbox/me"
  printf '%s\n' v2 b c d e f g h >pins
  git commit -qam upstream
  cd "$sandbox/me" || exit 1
  echo older >other && git stash push -qm "older work"
  echo l >local && git add local && git commit -qm local
  printf '%s\n' mine b c d e f g h2 >pins
  echo more >>other
  echo new >added && git add added
  # shellcheck disable=SC2086  # flags are split on purpose
  git pull -q $1 --autostash >/dev/null 2>&1
}

for flags in "--rebase" "--no-rebase --no-edit"; do
  echo "-- git pull $flags --autostash"
  conflicted "$flags"
  git rev-parse HEAD >.git/REBASE_HEAD
  head_before=$(git rev-parse HEAD)
  state=$(git status)
  assert_eq "pins is unmerged" "$(git diff --name-only --diff-filter=U)" pins
  assert_lacks "no rebase in progress despite REBASE_HEAD" "$state" "rebase in progress"
  assert_lacks "no merge in progress" "$state" "still merging"
  assert_has "top stash is the autostash" "$(eval "$identify")" " autostash"

  printf '%s\n' "v2 mine" b c d e f g h >pins # h2 lost
  git add pins
  assert_has "comparison shows the lost edit" "$(eval "$compare")" "< +h2"

  printf '%s\n' "v2 mine" b c d e f g h2 >pins
  git rm -q --cached added
  assert_has "comparison shows a new file that is not staged" "$(eval "$compare")" "< +new"
  git add added pins

  assert_eq "only the conflicting line differs" \
    "$(eval "$compare" | grep '^[<>]')" "$(printf '< -v1\n< +mine\n> -v2\n> +v2 mine')"
  eval "$unstage"
  assert_eq "nothing staged" "$(git diff --cached --name-only)" ""
  assert_eq "no unmerged path" "$(git diff --name-only --diff-filter=U)" ""
  assert_eq "resolution kept" "$(head -1 pins)" "v2 mine"
  assert_eq "new file kept" "$(cat added)" new
  assert_eq "nothing committed" "$(git rev-parse HEAD)" "$head_before"
  eval "$drop" >/dev/null
  assert_eq "only the older stash is left" "$(git stash list --format=%gs)" "On main: older work"
done

echo
echo "PASSED=$pass FAILED=$fail"
[ "$fail" -eq 0 ]
