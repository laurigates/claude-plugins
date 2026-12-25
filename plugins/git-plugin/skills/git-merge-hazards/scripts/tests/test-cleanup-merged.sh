#!/usr/bin/env bash
# test-cleanup-merged.sh — behaviour test for scripts/cleanup-merged.sh.
#
# Drives the real script and the real git against throwaway repositories, with a
# stub `gh` that serves one JSON file per PR. No network.
#
# The script deletes worktrees and branches, so every KEPT case asserts that the
# worktree and the branch are still there, not only that the script said so:
#   - dry run is the default and changes nothing;
#   - only a PR that reads MERGED is cleaned; an unreadable PR is ERROR;
#   - a dirty worktree (untracked files included, even with
#     status.showUntrackedFiles=no, which hides them from git's own check) stays;
#   - a locked worktree, the main checkout, the caller's directory, --root
#     itself and a worktree holding a process's cwd stay;
#   - a branch with a commit the PR never had ("moved") stays, with its worktree;
#   - a worktree that holds another worktree or a git repository stays, ignored
#     or not, locked or not; so does one with ignored files that exist nowhere
#     else, edits hidden by index flags, or a rebase in progress;
#   - a base, default or other long-lived branch is never deleted, the head of a
#     promotion PR included;
#   - a PR head that cannot be read locally or fetched deletes nothing.
#
# Runs the script under /bin/bash too, which is bash 3.2 on macOS.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLEANUP="$SCRIPT_DIR/../cleanup-merged.sh"
SKILL_DIR="$SCRIPT_DIR/../.."
REPO_ROOT="$(cd "$SKILL_DIR/../../../.." && pwd)"
VALIDATOR="$REPO_ROOT/scripts/check-structured-output-contract.sh"

for tool in git jq; do
  command -v "$tool" >/dev/null 2>&1 || { echo "SKIP: $tool not installed"; exit 0; }
done

pass=0
fail=0
ok() { pass=$((pass + 1)); echo "  ok  $1"; }
bad() { fail=$((fail + 1)); echo "  FAIL $1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | sed 's/^/       /'; }
expect_line() { if grep -qxF -- "$3" <<<"$2"; then ok "$1"; else bad "$1 (missing line: $3)" "$2"; fi; }
expect_has() { if grep -qE -- "$3" <<<"$2"; then ok "$1"; else bad "$1 (no match: $3)" "$2"; fi; }
expect_no() { if grep -qE -- "$3" <<<"$2"; then bad "$1 (unexpected match: $3)" "$2"; else ok "$1"; fi; }

T=$(mktemp -d) || { echo "mktemp failed" >&2; exit 1; }
{ [ -n "$T" ] && [ -d "$T" ]; } || { echo "bad temp dir" >&2; exit 1; }
T=$(cd -P -- "$T" && pwd -P) || { echo "cannot resolve temp dir" >&2; exit 1; }
SLEEPER=""
trap '[ -n "$SLEEPER" ] && kill "$SLEEPER" 2>/dev/null; rm -rf "$T"' EXIT
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.invalid
mkdir -p "$T/bin" "$T/prs"

cat >"$T/bin/gh" <<'STUB'
#!/usr/bin/env bash
# Stub gh: `gh pr view <n> …` serves $STUB_PRS/<n>.json, and `gh pr list --base
# <branch> …` serves $STUB_PRS/base-<branch>.json ('/' as '_'), or no PRs.
echo "STUB_GH $*" >>"$STUB_LOG"
if [ "$1 $2 $3" = "pr list --base" ]; then
  [ -z "${STUB_LIST_FAIL:-}" ] || { echo "HTTP 502" >&2; exit 1; }
  cat "$STUB_PRS/base-${4//\//_}.json" 2>/dev/null || echo '[]'
  exit 0
fi
if [ "$1 $2" = "pr view" ] && [ -f "$STUB_PRS/$3.json" ]; then cat "$STUB_PRS/$3.json"; exit 0; fi
echo "GraphQL: Could not resolve to a PullRequest" >&2
exit 1
STUB
chmod +x "$T/bin/gh"
export PATH="$T/bin:$PATH" STUB_PRS="$T/prs" STUB_LOG="$T/gh.log"
if [ "$(command -v gh)" = "$T/bin/gh" ]; then ok "gh resolves to the stub"; else bad "gh is $(command -v gh)"; fi

# ---- fixtures ---------------------------------------------------------------
ORIGIN="$T/origin.git"
C="$T/clone"
git init -q --bare -b main "$ORIGIN"
git init -q -b main "$C"
git -C "$C" remote add origin "$ORIGIN"
echo base >"$C/base.txt"
printf '%s\n' ignored.log .env build/ >"$C/.gitignore"
git -C "$C" add -- base.txt .gitignore
git -C "$C" commit -q -m base
git -C "$C" push -q origin main
git -C "$C" remote set-head origin main
WT="$C/.claude/worktrees"
echo '.claude/' >>"$C/.git/info/exclude"

pr_json() { # pr_json <n> <branch> <head oid> [state] [base]
  jq -n --arg b "$2" --arg o "$3" --arg s "${4:-MERGED}" --arg base "${5:-main}" \
    '{state: $s, headRefName: $b, headRefOid: $o, baseRefName: $base}' >"$STUB_PRS/$1.json"
}
# mkpr <n> [state]: branch feat/<n> with one commit in worktree wt-<n>, pushed
# as pull/<n>/head, and the PR JSON naming that head.
mkpr() {
  git -C "$C" worktree add -q -b "feat/$1" "$WT/wt-$1" main
  echo "$1" >"$WT/wt-$1/f$1.txt"
  git -C "$WT/wt-$1" add -- "f$1.txt"
  git -C "$WT/wt-$1" commit -q -m "feat: $1"
  git -C "$C" push -q origin "feat/$1:refs/pull/$1/head"
  pr_json "$1" "feat/$1" "$(git -C "$C" rev-parse "feat/$1")" "${2:-MERGED}"
}
run() { : >"$STUB_LOG"; OUT=$(cd "$T" && bash "$CLEANUP" --root "$C" "$@" 2>&1); RC=$?; }
section() { sed -n "/^=== PR $1 ===\$/,/^=== END PR $1 ===\$/p" <<<"$OUT"; }
summary() { sed -n '/^=== CLEANUP MERGED ===$/,/^=== END CLEANUP MERGED ===$/p' <<<"$OUT"; }
validate_summary() {
  [ -f "$VALIDATOR" ] || { ok "$1 (validator absent, skipped)"; return; }
  local v
  if v=$(summary | bash "$VALIDATOR" --validate - 2>&1); then ok "$1"; else bad "$1" "$v"; fi
}
has_branch() { git -C "$C" show-ref --verify --quiet "refs/heads/$1"; }
still_there() { # still_there <desc> <worktree dir> <branch>
  if [ -d "$2" ] && has_branch "$3"; then ok "$1"; else bad "$1 (worktree or branch is gone)"; fi
}
gone() { # gone <desc> <worktree dir> <branch>
  if [ ! -e "$2" ] && ! has_branch "$3"; then ok "$1"; else bad "$1 (still there)"; fi
}

# ---- dry run, then apply ----------------------------------------------------
echo "dry run / apply"
mkpr 1
mkdir "$WT/wt-1/build"
echo out >"$WT/wt-1/build/out.o"
run --prs 1
expect_line "dry run exits 0" "$RC" "0"
expect_line "dry run is the default" "$(summary)" "MODE=dry-run"
expect_line "worktree would be removed" "$(section 1)" "WORKTREE_ACTION=WOULD_REMOVE"
expect_line "the worktree is named" "$(section 1)" "WORKTREE=$WT/wt-1"
expect_line "ignored files that go with it are counted" "$(section 1)" "WORKTREE_IGNORED_FILES=1"
expect_line "branch would be deleted" "$(section 1)" "BRANCH_ACTION=WOULD_DELETE"
expect_line "nothing kept: STATUS=OK" "$(summary)" "STATUS=OK"
still_there "dry run changed nothing" "$WT/wt-1" feat/1
validate_summary "OK summary passes the structured-output validator"

tip=$(git -C "$C" rev-parse feat/1)
run --prs '#1' --apply
expect_line "apply exits 0" "$RC" "0"
expect_line "MODE=apply" "$(summary)" "MODE=apply"
expect_line "worktree removed" "$(section 1)" "WORKTREE_ACTION=REMOVED"
expect_line "branch deleted" "$(section 1)" "BRANCH_ACTION=DELETED"
expect_line "the deleted tip is printed, so it can be restored" "$(section 1)" "BRANCH_SHA=$tip"
expect_line "counts" "$(summary)" "WORKTREES_REMOVED=1"
gone "worktree and branch are gone" "$WT/wt-1" feat/1
run --prs 1 --apply
expect_line "a second run finds nothing to do" "$(section 1)" "BRANCH_ACTION=NONE"
expect_line "and is OK" "$(summary)" "STATUS=OK"

# update-branch leaves the PR head one or more commits ahead of the local tip.
mkpr 2
old=$(git -C "$C" rev-parse feat/2)
git -C "$WT/wt-2" commit -q --allow-empty -m "Merge branch 'main' into feat/2"
new=$(git -C "$C" rev-parse feat/2)
git -C "$C" push -q origin "feat/2:refs/pull/2/head"
git -C "$WT/wt-2" reset -q --hard "$old"
git -C "$C" reflog expire --expire=now --all
git -C "$C" prune --expire=now
pr_json 2 feat/2 "$new"
if git -C "$C" cat-file -e "$new^{commit}" 2>/dev/null; then bad "fixture: the PR head is already local"; else ok "fixture: the PR head is not local"; fi
run --prs 2 --apply
expect_line "a tip that is an ancestor of the fetched PR head is deleted" "$(section 2)" "BRANCH_ACTION=DELETED"
gone "worktree and branch are gone" "$WT/wt-2" feat/2

# A worktree left on a detached HEAD at the PR head belongs to the PR too; one
# detached at main does not.
mkpr 3
git -C "$WT/wt-3" switch -q --detach
git -C "$C" worktree add -q --detach "$WT/at-main" main
run --prs 3 --apply
expect_line "detached worktree at the PR head removed" "$(section 3)" "WORKTREE=$WT/wt-3"
gone "worktree and branch are gone" "$WT/wt-3" feat/3
if [ -d "$WT/at-main" ]; then ok "a worktree detached at main is left alone"; else bad "removed an unrelated detached worktree"; fi

# A branch with no commit of its own sits on a commit main has, so a worktree
# detached there is any checkout, not this PR's.
git -C "$C" branch feat/4 main
pr_json 4 feat/4 "$(git -C "$C" commit-tree -p main -m "feat: 4" "main^{tree}")"
run --prs 4 --apply
expect_line "the branch itself is deleted" "$(section 4)" "BRANCH_ACTION=DELETED"
if [ -d "$WT/at-main" ]; then ok "the worktree detached at main's commit is not"; else bad "removed a worktree detached at main"; fi

# ---- KEPT -------------------------------------------------------------------
echo "KEPT"
mkpr 10
echo wip >"$WT/wt-10/untracked.txt"
git -C "$C" config status.showUntrackedFiles no
run --prs 10 --apply
git -C "$C" config --unset status.showUntrackedFiles
expect_line "KEPT exits 0" "$RC" "0"
expect_line "dirty worktree KEPT" "$(section 10)" "WORKTREE_ACTION=KEPT"
expect_has "reason: dirty" "$(section 10)" "^WORKTREE_REASON=dirty: 1 "
expect_line "its branch is KEPT" "$(section 10)" "BRANCH_ACTION=KEPT"
expect_has "branch reason: in use by the worktree" "$(section 10)" "^BRANCH_REASON=in_use: "
still_there "dirty worktree and branch survive" "$WT/wt-10" feat/10
if [ -f "$WT/wt-10/untracked.txt" ]; then ok "the untracked file survives"; else bad "the untracked file is gone"; fi
expect_line "KEPT rolls up to WARN" "$(summary)" "STATUS=WARN"
expect_line "KEPT count" "$(summary)" "KEPT=2"
validate_summary "WARN summary passes the validator"

mkpr 11
git -C "$C" worktree lock --reason "agent running" "$WT/wt-11"
run --prs 11 --apply
expect_has "reason: locked, with git's reason" "$(section 11)" "^WORKTREE_REASON=locked: agent running$"
still_there "locked worktree survives" "$WT/wt-11" feat/11

mkpr 12
git -C "$WT/wt-12" commit -q --allow-empty -m "feat: more work after the merge"
run --prs 12 --apply
expect_has "worktree on a moved branch KEPT" "$(section 12)" "^WORKTREE_REASON=moved: "
expect_has "branch reason: moved, with the count" "$(section 12)" "^BRANCH_REASON=moved: 1 commit"
still_there "moved branch survives" "$WT/wt-12" feat/12

mkpr 13 OPEN
run --prs 13 --apply
expect_line "an open PR is KEPT" "$(section 13)" "ACTION=KEPT"
expect_has "reason: not merged" "$(section 13)" "^REASON=not_merged: .*OPEN"
still_there "nothing removed for an open PR" "$WT/wt-13" feat/13
mkpr 14 CLOSED
run --prs 14 --apply
expect_has "a closed PR is not merged either" "$(section 14)" "^REASON=not_merged: .*CLOSED"
still_there "nothing removed for a closed PR" "$WT/wt-14" feat/14

mkpr 15
# An lsof that sees nothing: the caller's directory is checked on its own.
mkdir -p "$T/blind"
printf '#!/bin/sh\nexit 1\n' >"$T/blind/lsof"
chmod +x "$T/blind/lsof"
OUT=$(cd "$WT/wt-15" && PATH="$T/blind:$PATH" bash "$CLEANUP" --root "$C" --prs 15 --apply 2>&1)
expect_has "the caller's own directory is in use" "$(section 15)" "^WORKTREE_REASON=in_use: "
still_there "the caller's worktree survives" "$WT/wt-15" feat/15
OUT=$(cd "$T" && bash "$CLEANUP" --root "$WT/wt-15" --prs 15 --apply 2>&1)
expect_has "--root itself is in use" "$(section 15)" "^WORKTREE_REASON=in_use: "
still_there "--root survives" "$WT/wt-15" feat/15

mkpr 16
if command -v lsof >/dev/null 2>&1 || [ -d /proc/self/cwd ]; then
  mkdir -p "$WT/wt-16/ignored.log"
  (cd "$WT/wt-16/ignored.log" && exec sleep 60) &
  SLEEPER=$!
  sleep 0.3
  run --prs 16 --apply
  kill "$SLEEPER" 2>/dev/null; wait "$SLEEPER" 2>/dev/null; SLEEPER=""
  expect_has "a process working in the worktree keeps it" "$(section 16)" "^WORKTREE_REASON=in_use: .*process"
  still_there "the busy worktree survives" "$WT/wt-16" feat/16
  run --prs 16 --apply
  gone "control: once the process ends it is removed" "$WT/wt-16" feat/16
else
  ok "no lsof and no /proc: process check not exercised"
fi

# A worktree git knows by another spelling of its path (#4237): a macOS volume
# ignores letter case, so `cd ~/REPO` registers a path no process reports. A link
# in the registered path gives two spellings on any file system; the letter-case
# form runs where the volume allows it.
respell() { echo "$2/.git" >"$(git -C "$1" rev-parse --absolute-git-dir)/gitdir"; }
# other_spelling <desc> <n> <registered path>
other_spelling() {
  local n="$2" real="$WT/wt-$2"
  respell "$real" "$3"
  expect_has "fixture ($1): git lists the other spelling" "$(git -C "$C" worktree list --porcelain)" "^worktree $3\$"
  OUT=$(cd "$real" && PATH="$T/blind:$PATH" bash "$CLEANUP" --root "$C" --prs "$n" --apply 2>&1)
  expect_has "$1: the caller's directory is in use" "$(section "$n")" "^WORKTREE_REASON=in_use: the caller"
  still_there "$1: it survives" "$real" "feat/$n"
  OUT=$(cd "$T" && PATH="$T/blind:$PATH" bash "$CLEANUP" --root "$real" --prs "$n" --apply 2>&1)
  expect_has "$1: --root is in use" "$(section "$n")" "^WORKTREE_REASON=in_use: it is the --root"
  still_there "$1: --root survives" "$real" "feat/$n"
  if command -v lsof >/dev/null 2>&1 || [ -d /proc/self/cwd ]; then
    mkdir -p "$real/build/deep"
    (cd "$real/build/deep" && exec sleep 60) &
    SLEEPER=$!
    sleep 0.3
    run --prs "$n" --apply
    kill "$SLEEPER" 2>/dev/null; wait "$SLEEPER" 2>/dev/null; SLEEPER=""
    expect_has "$1: a process below it is seen" "$(section "$n")" "^WORKTREE_REASON=in_use: a process"
    still_there "$1: the busy worktree survives" "$real" "feat/$n"
  fi
  run --prs "$n" --apply
  gone "control ($1): idle, it is removed" "$real" "feat/$n"
}
ln -s "$WT" "$T/alias"
mkpr 80
other_spelling "linked path" 80 "$T/alias/wt-80"
if [ -d "$WT/WT-15" ]; then
  mkpr 81
  other_spelling "letter case" 81 "$WT/WT-81"
else
  ok "case-sensitive volume: the letter-case form not exercised"
fi

# The PR branch checked out in the main checkout.
git -C "$C" switch -q -c feat/17
git -C "$C" commit -q --allow-empty -m "feat: 17"
git -C "$C" push -q origin feat/17:refs/pull/17/head
pr_json 17 feat/17 "$(git -C "$C" rev-parse feat/17)"
run --prs 17 --apply
expect_has "main checkout KEPT" "$(section 17)" "^WORKTREE_REASON=main_checkout: "
still_there "main checkout survives" "$C" feat/17
git -C "$C" switch -q main
run --prs 17 --apply
if has_branch feat/17; then bad "branch without a worktree not deleted"; else ok "a branch without a worktree is deleted"; fi

# Long-lived branches: a release PR's head (develop), and a fork PR whose head
# branch is called main.
git -C "$C" branch develop main
git -C "$C" worktree add -q "$WT/develop" develop
pr_json 18 main "$(git -C "$C" rev-parse main)" MERGED develop
run --prs 18 --apply
expect_has "the default branch is protected" "$(section 18)" "^BRANCH_REASON=protected: "
pr_json 19 develop "$(git -C "$C" rev-parse develop)" MERGED develop
run --prs 19 --apply
expect_has "the PR's base branch is protected" "$(section 19)" "^BRANCH_REASON=protected: "
still_there "the base branch and its worktree survive" "$WT/develop" develop
if has_branch main; then ok "main survives"; else bad "main was deleted"; fi

mkpr 20
pr_json 20 feat/20 "$(printf 'a%.0s' $(seq 40))"
run --prs 20 --apply
expect_has "an unavailable PR head deletes nothing" "$(section 20)" "^BRANCH_REASON=head_unavailable: "
still_there "nothing removed without the PR head" "$WT/wt-20" feat/20

# ---- what git worktree remove deletes without a word ------------------------
echo "silent losses"
# keeps <desc> <n> <file> <reason regex>: --apply keeps the PR's worktree, its
# branch and <file>, and the dry run already says so.
keeps() {
  run --prs "$2"
  expect_has "$1: the dry run says KEPT" "$(section "$2")" "^WORKTREE_REASON=$4"
  run --prs "$2" --apply
  expect_has "$1: KEPT" "$(section "$2")" "^WORKTREE_REASON=$4"
  still_there "$1: worktree and branch survive" "$WT/wt-$2" "feat/$2"
  if [ -e "$3" ]; then ok "$1: its file survives"; else bad "$1: its file is gone"; fi
}
for n in 50 51; do
  mkpr "$n"
  inner="$WT/wt-$n/.claude/worktrees/inner"
  git -C "$C" worktree add -q -b "other-$n" "$inner" main
  echo edited >"$inner/base.txt"
  echo wip >"$inner/new.txt"
done
git -C "$C" worktree lock "$WT/wt-51/.claude/worktrees/inner"
keeps "an ignored worktree inside" 50 "$WT/wt-50/.claude/worktrees/inner/new.txt" "nested_repo: .*inner"
keeps "a locked worktree inside" 51 "$WT/wt-51/.claude/worktrees/inner/new.txt" "nested_repo: .*inner"
# Its .git file gone, git still lists it, and build/ is otherwise disposable.
mkpr 52
git -C "$C" worktree add -q --detach "$WT/wt-52/build/inner" main
rm "$WT/wt-52/build/inner/.git"
keeps "a registered worktree without its .git file" 52 "$WT/wt-52/build/inner/base.txt" "nested_repo: .*inner"

mkpr 53
git init -q "$WT/wt-53/build/clone"
git -C "$WT/wt-53/build/clone" commit -q --allow-empty -m "never pushed"
keeps "a clone in build output" 53 "$WT/wt-53/build/clone/.git" "nested_repo: .*build/clone"
mkpr 54
git init -q --bare "$WT/wt-54/build/bare"
keeps "a bare repository in build output" 54 "$WT/wt-54/build/bare/HEAD" "nested_repo: .*build/bare"
mkpr 55
git init -q "$WT/wt-55/visible"
keeps "a clone that is not ignored" 55 "$WT/wt-55/visible/.git" "nested_repo: .*visible"

if [ "$(id -u)" != 0 ]; then
  mkpr 66
  mkdir -p "$WT/wt-66/build/shut"
  chmod 000 "$WT/wt-66/build/shut"
  keeps "a directory that cannot be read" 66 "$WT/wt-66/build/shut" "nested_repo: could not read"
  chmod 755 "$WT/wt-66/build/shut"
fi

mkpr 56
echo 'TOKEN=only-here' >"$WT/wt-56/.env"
keeps "an ignored file that exists only here" 56 "$WT/wt-56/.env" "ignored: .*\.env"
echo 'TOKEN=main' >"$C/.env"
keeps "an ignored file that differs from the main checkout's" 56 "$WT/wt-56/.env" "ignored: .*\.env"
cp "$C/.env" "$WT/wt-56/.env"
run --prs 56 --apply
gone "control: a copy of the main checkout's file does not keep it" "$WT/wt-56" feat/56
mkpr 57
ln "$C/.env" "$WT/wt-57/.env"
mv "$C/.env" "$C/.env.real"
ln -s "$WT/wt-57/.env" "$C/.env"
rm "$C/.env.real"
keeps "the main checkout's file is a link into the worktree" 57 "$WT/wt-57/.env" "ignored: .*\.env"

# The same through a linked directory: both names are one file.
mkpr 74
mkdir "$WT/wt-74/data"
echo "only copy" >"$WT/wt-74/data/notes.env"
echo "data" >>"$C/.git/info/exclude"
ln -s "$WT/wt-74/data" "$C/data"
keeps "the main checkout's directory is a link into the worktree" 74 "$WT/wt-74/data/notes.env" "ignored: .*data/notes\.env"
rm "$C/data"
rm "$C/.env"
mkpr 67
echo shared >"$T/shared.env"
ln -s "$T/shared.env" "$WT/wt-67/.env"
run --prs 67 --apply
gone "control: an ignored link does not keep it" "$WT/wt-67" feat/67
if [ -f "$T/shared.env" ]; then ok "and its target survives"; else bad "the link's target is gone"; fi

mkpr 58
git -C "$WT/wt-58" update-index --assume-unchanged base.txt
echo local >"$WT/wt-58/base.txt"
keeps "an edit under assume-unchanged" 58 "$WT/wt-58/base.txt" "dirty: .*base\.txt"
mkpr 59
git -C "$WT/wt-59" update-index --skip-worktree base.txt
echo local >"$WT/wt-59/base.txt"
keeps "an edit under skip-worktree" 59 "$WT/wt-59/base.txt" "dirty: .*base\.txt"
mkpr 60
git -C "$WT/wt-60" sparse-checkout set --no-cone '/f60.txt'
run --prs 60 --apply
gone "control: a sparse checkout's absent files do not keep it" "$WT/wt-60" feat/60

mkpr 61
GIT_SEQUENCE_EDITOR='printf "break\n" >' git -C "$WT/wt-61" rebase -q -i HEAD >/dev/null 2>&1
if [ -d "$(git -C "$WT/wt-61" rev-parse --absolute-git-dir)/rebase-merge" ]; then ok "fixture: a rebase is in progress"; else bad "fixture: no rebase in progress"; fi
keeps "a rebase in progress" 61 "$WT/wt-61/f61.txt" "in_use: .*rebase-merge"

# A stash lives in the clone, so it outlasts both; the run says it is there.
mkpr 62
echo stashed >"$WT/wt-62/base.txt"
git -C "$WT/wt-62" stash push -q
run --prs 62
expect_line "a stash made on the branch is reported" "$(section 62)" "BRANCH_STASHES=1"
run --prs 62 --apply
gone "it does not keep the branch" "$WT/wt-62" feat/62
expect_has "and the stash survives" "$(git -C "$C" stash show -p 'stash@{0}')" "^\+stashed$"
git -C "$C" stash drop -q
# A commit made on a detached HEAD is named only by the worktree's own reflog.
mkpr 63
git -C "$WT/wt-63" switch -q --detach
git -C "$WT/wt-63" commit -q --allow-empty -m "detached experiment"
lost=$(git -C "$WT/wt-63" rev-parse HEAD)
git -C "$WT/wt-63" switch -q feat/63
run --prs 63
expect_line "commits only its reflog names are listed" "$(section 63)" "WORKTREE_REFLOG_ONLY=$lost"
mkpr 64
run --prs 64
expect_no "control: no such line for an ordinary worktree" "$(section 64)" "REFLOG_ONLY|BRANCH_STASHES"

# lsof escapes non-ASCII bytes under LC_ALL=C.
if command -v lsof >/dev/null 2>&1; then
  mkpr 65
  git -C "$C" worktree move "$WT/wt-65" "$WT/wä-65"
  (cd "$WT/wä-65" && exec sleep 60) &
  SLEEPER=$!
  sleep 0.3
  LC_ALL=C run --prs 65 --apply
  kill "$SLEEPER" 2>/dev/null; wait "$SLEEPER" 2>/dev/null; SLEEPER=""
  expect_has "a process in a non-ASCII path is seen under LC_ALL=C" "$(section 65)" "^WORKTREE_REASON=in_use: .*process"
  still_there "that worktree survives" "$WT/wä-65" feat/65
fi

# ---- promotion PRs ----------------------------------------------------------
echo "promotion PRs"
for b in release/1.0 staging integration; do git -C "$C" branch "$b" main; done
pr_json 70 develop "$(git -C "$C" rev-parse develop)"
pr_json 71 release/1.0 "$(git -C "$C" rev-parse main)"
pr_json 72 staging "$(git -C "$C" rev-parse main)"
pr_json 73 integration "$(git -C "$C" rev-parse main)"
echo '[{"number": 7}]' >"$STUB_PRS/base-integration.json"
run --prs 70,71,72,73 --apply --repo o/r
for n in 70 71 72; do expect_has "PR $n: a long-lived head branch is protected" "$(section "$n")" "^BRANCH_REASON=protected: "; done
expect_has "so is a branch another PR was merged into" "$(section 73)" "^BRANCH_REASON=protected: .*#7"
still_there "develop and its worktree survive" "$WT/develop" develop
if has_branch release/1.0 && has_branch staging && has_branch integration; then ok "the others survive"; else bad "a long-lived branch was deleted"; fi
expect_has "--repo reaches the list read" "$(cat "$STUB_LOG")" "^STUB_GH pr list --base integration .*-R o/r"
STUB_LIST_FAIL=1 run --prs 64 --apply
expect_has "an unreadable list keeps the branch" "$(section 64)" "^BRANCH_REASON=protected: .*could not be read"
still_there "and its worktree" "$WT/wt-64" feat/64

# ---- errors -----------------------------------------------------------------
echo "errors"
mkpr 30
run --prs 999,30 --apply --repo o/r
expect_line "an unreadable PR exits 1" "$RC" "1"
expect_has "and is an ERROR row" "$(summary)" "SEVERITY=ERROR TYPE=read_failed PR=999 "
gone "the other PRs are still cleaned" "$WT/wt-30" feat/30
expect_has "--repo reaches gh" "$(cat "$STUB_LOG")" "^STUB_GH pr view 30 -R o/r "
expect_no "gh is only read" "$(cat "$STUB_LOG")" "STUB_GH pr (merge|close|edit)|STUB_GH api"
validate_summary "ERROR summary passes the validator"
run; expect_line "missing --prs exits 2" "$RC" "2"
run --prs 1,x; expect_line "non-numeric PR exits 2" "$RC" "2"
run --prs 1 --repo nope; expect_line "malformed --repo exits 2" "$RC" "2"
run --prs 1 --force; expect_line "there is no --force" "$RC" "2"
OUT=$(bash "$CLEANUP" --prs 1 2>&1); RC=$?; expect_line "missing --root exits 2" "$RC" "2"
mkdir -p "$T/plain"
OUT=$(bash "$CLEANUP" --root "$T/plain" --prs 1 2>&1); RC=$?; expect_line "a root that is not a clone exits 2" "$RC" "2"
# Comments may say "without --force"; no command line may carry it.
expect_no "no command in the script forces a removal" "$(sed 's/#.*//' "$CLEANUP")" "worktree remove.*(-f|--force)"

if [ -x /bin/bash ]; then
  mkpr 40
  OUT=$(cd "$T" && /bin/bash "$CLEANUP" --root "$C" --prs 40,41 --apply 2>&1)
  expect_no "no shell error under /bin/bash $(/bin/bash -c 'echo ${BASH_VERSION%%(*}')" "$OUT" "unbound variable|command not found|syntax error|bad substitution"
  gone "/bin/bash removes them" "$WT/wt-40" feat/40
fi

echo "skill"
# shellcheck disable=SC2016 # the literal ${CLAUDE_SKILL_DIR} is what the skill says
if grep -qF 'Bash(bash ${CLAUDE_SKILL_DIR}/scripts/cleanup-merged.sh *)' "$SKILL_DIR/SKILL.md"; then ok "SKILL.md grants the script"; else bad "SKILL.md does not grant cleanup-merged.sh"; fi
desc=$(sed -n 's/^description: //p' "$SKILL_DIR/SKILL.md")
for want in 'merge the PRs' 'clean up after merging'; do
  if grep -qiF -- "$want" <<<"$desc"; then ok "the description carries '$want'"; else bad "the description lacks '$want'" "$desc"; fi
done

echo
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
