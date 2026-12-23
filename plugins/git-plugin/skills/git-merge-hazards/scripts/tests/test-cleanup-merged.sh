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
#   - a base or default branch is never deleted, whatever the PR's head is named;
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
# Stub gh: `gh pr view <n> …` serves $STUB_PRS/<n>.json.
echo "STUB_GH $*" >>"$STUB_LOG"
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
echo 'ignored.log' >"$C/.gitignore"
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
echo log >"$WT/wt-1/ignored.log"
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
