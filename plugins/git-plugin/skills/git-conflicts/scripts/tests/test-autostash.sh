#!/usr/bin/env bash
# Runs autostash.sh on real autostash conflicts in scratch repositories.
#
# Load-bearing invariants:
#   - an autostash conflict is recognised, and an operation in progress or an old
#     autostash entry is not taken for one
#   - compare shows every kind of lost edit, whatever the diff settings are
#   - the entry is addressed by hash, so a stash pushed on top changes nothing
#   - finishing leaves HEAD alone, nothing staged and only that stash dropped
#
# Run: bash plugins/git-plugin/skills/git-conflicts/scripts/tests/test-autostash.sh
set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid
export GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid

skill_dir=$(cd "$(dirname "$0")/../.." && pwd)
script="$skill_dir/scripts/autostash.sh"

sandbox=$(mktemp -d "${TMPDIR:-/tmp}/test-autostash.XXXXXX") || exit 1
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

run() { "$BASH" "$script" "$@"; }
field() { sed -n "s/^$2=//p" <<<"$1"; }
reason() { field "$1" REASON | cut -d: -f1; }
differences() { grep '^[<>]' <<<"$1"; }
stashes() { git stash list --format=%gs; }
swap() { sed "s/$2/$3/" "$1" >"$sandbox/swapped" && cat "$sandbox/swapped" >"$1"; }

echo "-- the documents use the script"
section=$(sed -n '/^## Autostash Conflicts/,/^## [^A]/p' "$skill_dir/REFERENCE.md")
skill=$(cat "$skill_dir/SKILL.md")
assert_has "SKILL.md runs find" "$skill" 'scripts/autostash.sh" find'
assert_has "SKILL.md routes to the section" "$skill" "REFERENCE.md#autostash-conflicts"
# shellcheck disable=SC2016  # literal text of the grant
assert_has "SKILL.md grants the script" "$skill" 'Bash(bash ${CLAUDE_SKILL_DIR}/scripts/autostash.sh *)'
assert_has "the section compares" "$section" 'scripts/autostash.sh" compare <hash>'
assert_has "the section drops" "$section" 'scripts/autostash.sh" drop <hash>'
assert_lacks "the section names no stash position" "$section" 'stash@{'
unstage=$(sed -n 's/^ *\(git restore --staged .*\)/\1/p' <<<"$section")
assert_eq "the section unstages" "$unstage" "git restore --staged :/"

# base: an upstream repository, and a clone with a local commit and an older stash.
base() {
  rm -rf "${sandbox:?}/up" "${sandbox:?}/me"
  git init -q -b main "$sandbox/up"
  cd "$sandbox/up" || exit 1
  printf '%s\n' v1 b c d e f g h >pins
  echo x >other
  echo r >old
  echo t >tool
  printf 'A\0' >logo
  mkdir sub && echo s >sub/file
  git add . && git commit -qm base
  git clone -q "$sandbox/up" "$sandbox/me"
  cd "$sandbox/me" || exit 1
  echo older >other && git stash push -qm "older work"
  echo l >local && git add local && git commit -qm local
}
upstream() { # <shell command>: commit its result upstream
  cd "$sandbox/up" || exit 1
  eval "$1" && git add -A && git commit -qm upstream
  cd "$sandbox/me" || exit 1
}

# as_autostash: put the current edits away under the name git gives an autostash.
as_autostash() { git stash store -m autostash "$(git stash create)" && git reset -q --hard; }

# conflicted <pull flags>: a pull that could not reapply the user's edits: one
# conflicting line, and clean edits of every other kind.
conflicted() {
  base
  upstream "swap pins v1 v2"
  printf '%s\n' mine b c d e f g h2 >pins
  echo more >>other
  echo new >added
  : >empty
  printf 'B\0' >logo
  chmod +x tool
  git mv old renamed
  git add added empty
  # shellcheck disable=SC2086  # flags are split on purpose
  git pull -q $1 --autostash >/dev/null 2>&1
}
resolve() { printf '%s\n' "v2 mine" b c d e f g h2 >pins && git add pins; }
only_conflict=$(printf '< -v1\n< +mine\n> -v2\n> +v2 mine')

for flags in "--rebase" "--no-rebase --no-edit"; do
  echo "-- git pull $flags --autostash"
  conflicted "$flags"
  git rev-parse HEAD >.git/REBASE_HEAD
  head_before=$(git rev-parse HEAD)
  assert_eq "pins is unmerged" "$(git diff --name-only --diff-filter=U)" pins
  out=$(run find)
  hash=$(field "$out" HASH)
  assert_eq "recognised despite a leftover REBASE_HEAD" "$(field "$out" STATE)" autostash
  assert_eq "HASH is the autostash" "$hash" "$(git rev-parse 'stash@{0}')"
  assert_eq "find works in a subdirectory" "$(cd sub && run find)" "$out"
  out=$(run compare "$hash"); rc=$?
  assert_eq "compare refuses unmerged paths" "$rc $(reason "$out")" "1 unmerged_paths"
  out=$(run drop "$hash"); rc=$?
  assert_eq "drop refuses unmerged paths" "$rc $(reason "$out")" "1 unmerged_paths"

  resolve
  out=$(run compare "$hash")
  assert_eq "a resolved conflict is a difference" "$(field "$out" EDITS)" different
  assert_eq "only the conflicting line differs" "$(differences "$out")" "$only_conflict"
  eval "$unstage"
  assert_eq "nothing staged" "$(git diff --cached --name-only)" ""
  assert_eq "resolution kept" "$(head -1 pins)" "v2 mine"
  assert_eq "new file kept" "$(cat added)" new
  assert_eq "nothing committed" "$(git rev-parse HEAD)" "$head_before"
  assert_eq "drop reports the hash" "$(field "$(run drop "$hash")" DROPPED)" "$hash"
  assert_eq "only the older stash is left" "$(stashes)" "On main: older work"
done

echo "-- compare shows each kind of lost edit"
conflicted --rebase
hash=$(field "$(run find)" HASH)
resolve
resolved=$(git write-tree)
lost() { # <name> <expected line> <command that loses the edit>
  eval "$3" && git add -A
  assert_has "$1" "$(differences "$(run compare "$hash")")" "$2"
  git read-tree -u --reset "$resolved"
}
lost "a clean edit in the conflicting file" "< +h2" "swap pins h2 h"
lost "mode change" "< new mode 100755" "chmod -x tool"
lost "rename" "< diff --git a/renamed b/renamed" "git mv renamed old"
lost "new file" "< +new" "rm added"
lost "new file that is not staged" "< +new" "git rm -q --cached added; echo /added >>.git/info/exclude"
lost "empty new file" "< diff --git a/empty b/empty" "rm empty"
lost "binary file" "< Binary files a/logo and b/logo differ" "git checkout HEAD -- logo"
lost "part of a binary file" "< Binary files a/logo and b/logo differ" "printf 'C\0' >logo"
assert_eq "only the conflict differs again" "$(differences "$(run compare "$hash")")" "$only_conflict"

echo "-- diff settings do not change the comparison"
printf '* diff=drv\n' >.git/info/attributes
for setting in diff.mnemonicPrefix=true diff.noprefix=true diff.srcPrefix=x/ color.ui=always \
  diff.context=5 diff.interHunkContext=9 diff.renames=copies diff.external=false \
  diff.drv.command=false diff.drv.textconv=false diff.relative=true; do
  git config "${setting%%=*}" "${setting#*=}"
  assert_eq "$setting" "$(cd sub && differences "$(run compare "$hash")")" "$only_conflict"
  git config --unset "${setting%%=*}"
done
assert_eq "GIT_DIFF_OPTS" "$(export GIT_DIFF_OPTS=-u3; differences "$(run compare "$hash")")" "$only_conflict"
assert_eq "GIT_EXTERNAL_DIFF" "$(export GIT_EXTERNAL_DIFF=false; differences "$(run compare "$hash")")" "$only_conflict"
touch -t 200001010000 sub/file logo
assert_eq "a touched file is not an edit" "$(differences "$(run compare "$hash")")" "$only_conflict"

echo "-- an edit that conflicts with nothing"
git show "$hash:pins" >pins && git add pins
git commit -q --allow-empty -m same && git reset -q --soft "$hash^1" && git read-tree "$hash" && git checkout-index -qfa
assert_eq "the tree as it was before the pull" "$(field "$(run compare "$hash")" EDITS)" same

echo "-- another stash on top"
conflicted --rebase
expected=$(git rev-parse 'stash@{0}')
newer=$(git commit-tree -p HEAD -p HEAD~1 -m newer 'HEAD^{tree}')
git stash store -m autostash "$newer"
hash=$(field "$(run find)" HASH)
assert_eq "find picks the entry behind the conflict" "$hash" "$expected"
git show HEAD:pins >pins && git show HEAD:other >other && git add pins other
out=$(run compare "$hash")
assert_has "compare sees the lost edit in the conflicting file" "$out" "< +h2"
assert_has "compare sees the lost edit in another file" "$out" "< +more"
run drop "$hash" >/dev/null
assert_eq "drop takes it from second place" "$(stashes)" "$(printf 'autostash\nOn main: older work')"
out=$(run drop "$hash"); rc=$?
assert_eq "a hash no longer listed: error" "$rc $(reason "$out")" "1 not_in_list"
assert_eq "a hash no longer listed: nothing dropped" "$(stashes | grep -c .)" 2

mkdir "$sandbox/bin"
real_git=$(command -v git)
cat >"$sandbox/bin/git" <<STUB
#!/usr/bin/env bash
if [ "\$1 \$2" = "stash drop" ]; then "$real_git" stash store -m raced $hash; fi
exec "$real_git" "\$@"
STUB
chmod +x "$sandbox/bin/git"
out=$(PATH="$sandbox/bin:$PATH" run drop "$newer"); rc=$?
assert_eq "an entry pushed during drop: error" "$rc $(reason "$out")" "1 wrong_entry"
assert_has "an entry pushed during drop: its hash is printed" "$out" "$hash"

echo "-- conflicts over a rename, a mode or a deletion"
shape() { # <name> <upstream edit> <user edit> <resolution that loses it> <expected line>
  base
  upstream "$2"
  eval "$3"
  git pull -q --rebase --autostash >/dev/null 2>&1
  assert_eq "$1: recognised" "$(field "$(run find)" HASH)" "$(git rev-parse 'stash@{0}')"
  eval "$4" && git add -A
  assert_has "$1: losing it shows" "$(run compare "$(git rev-parse 'stash@{0}')")" "$5"
}
shape "renamed on both sides" "git mv old theirs" "git mv old mine" \
  "rm -f mine old; git show HEAD:theirs >theirs" "< diff --git a/mine b/mine"
shape "renamed, and edited upstream" "swap pins v1 v2" "git mv pins moved && swap moved v1 mine" \
  "rm moved; git show HEAD:pins >pins" "< diff --git a/moved b/moved"
shape "edited, and renamed upstream" "git mv pins moved && swap moved v1 v2" "swap pins v1 mine" \
  "git show HEAD:moved >moved" "< +mine"
shape "mode and content" "echo t2 >tool" "echo t3 >tool && chmod +x tool" \
  "echo t3 >tool && chmod -x tool" "< new mode 100755"
shape "deleted, and edited upstream" "echo t2 >tool" "git rm -q tool" \
  "git checkout HEAD -- tool" "< deleted file mode 100644"
shape "added on both sides" "echo a >fresh" "echo b >fresh && git add fresh" \
  "git show HEAD:fresh >fresh" "< +b"

for flags in "--rebase" "--no-rebase --no-edit"; do
  base
  upstream "git mv sub lib"
  rm sub/file
  # shellcheck disable=SC2086  # flags are split on purpose
  git pull -q $flags --autostash >/dev/null 2>&1
  assert_eq "deleted, and moved upstream ($flags): unmerged at the new path" "$(git ls-files -u | cut -f2 | sort -u)" lib/file
  assert_eq "deleted, and moved upstream ($flags)" "$(field "$(run find)" STATE)" autostash
done

echo "-- an operation in progress is not an autostash conflict"
# The stash entry holds the same edit as the operation's incoming side, so only the
# operation tells the two apart; the squash merge without one is the control.
in_operation() { # <OPERATION value> <STATE value> <command>
  base
  git checkout -qb side && echo mine >pins && git commit -qam side
  git format-patch -q -1 -o "$sandbox/patch"
  echo again >pins && git commit -qam again
  git checkout -q main
  echo mine >pins && as_autostash
  echo ours >pins && git commit -qam ours
  eval "$3" >/dev/null 2>&1
  out=$(run find)
  assert_eq "$3" "$(field "$out" OPERATION) $(field "$out" STATE)" "$1 $2"
}
in_operation none autostash "git merge --squash side~1"
in_operation merge other "git merge side~1"
in_operation rebase other "git rebase main side"
in_operation rebase other "git rebase --apply main side"
in_operation am other "git am -3 \"\$sandbox\"/patch/*"
in_operation cherry-pick other "git cherry-pick side~1"
in_operation revert other "git revert --no-edit side"
in_operation sequencer other "git cherry-pick side~1 side; git checkout --ours pins; git add pins; git commit -qm x --allow-empty"
in_operation bisect other "git merge --squash side~1; git bisect start"

echo "-- an old autostash entry is not this conflict"
base
echo unrelated >other && as_autostash
git checkout -qb side && echo theirs >pins && git commit -qam side
git checkout -q main && echo ours >pins && git commit -qam ours
git merge --squash side >/dev/null 2>&1
assert_eq "the fixture has a conflict" "$(git diff --name-only --diff-filter=U)" pins
assert_eq "squash merge over an old autostash" "$(field "$(run find)" STATE)" other
git reset -q --hard
echo mine >pins && git stash push -qm "by hand" && echo other >pins && git commit -qam other
git stash pop >/dev/null 2>&1
assert_eq "the second fixture has a conflict" "$(git diff --name-only --diff-filter=U)" pins
assert_eq "git stash pop of a stash made by hand" "$(field "$(run find)" STATE)" other
git reset -q --hard
assert_eq "clean tree with an old autostash" "$(field "$(run find)" STATE)" other

echo "-- usage"
before=$(git stash list)
for args in "" "find x" "compare" "compare stash@{0}" "drop" "drop stash@{0}" "drop abc123" "bogus"; do
  # shellcheck disable=SC2086  # split on purpose
  out=$(run $args); rc=$?
  assert_eq "'$args': exit 1" "$rc $(field "$out" STATUS)" "1 ERROR"
done
out=$(run compare "$(git rev-list --max-parents=0 HEAD)"); rc=$?
assert_eq "compare with a commit that is no stash" "$rc $(reason "$out")" "1 not_in_list"
out=$(run compare "$(git rev-parse HEAD)"); rc=$?
assert_eq "compare with an ordinary commit" "$rc $(reason "$out")" "1 not_in_list"
assert_eq "no usage error dropped anything" "$(git stash list)" "$before"
out=$(cd "$sandbox" && run find); rc=$?
assert_eq "outside a repository" "$rc $(reason "$out")" "1 not_a_worktree"

echo
echo "PASSED=$pass FAILED=$fail"
[ "$fail" -eq 0 ]
