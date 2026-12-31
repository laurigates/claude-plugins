#!/usr/bin/env bash
# Regression tests for promote-push.sh, the last step of session-distill's
# [PROMOTE] hand-off. The defect: a commit that failed silently was followed by
# a push of an empty branch and the deletion of the only clone holding the work.
#
# git is real: the clone's origin is a github.com URL that `insteadOf` sends to
# a local bare repository. gh is a stub that answers the read-back from that
# bare repository, logs every call and fails on a call it does not know.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PUSH="$SCRIPT_DIR/../promote-push.sh"
SKILL_DIR="$SCRIPT_DIR/../../skills/session-distill"
CONTRACT="$SCRIPT_DIR/../../../../scripts/check-structured-output-contract.sh"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR

pass=0
fail=0
check() {
  if grep -qF -e "$3" <<<"$2"; then pass=$((pass + 1))
  else fail=$((fail + 1)); echo "FAIL: $1"; echo "  expected to find: $3"; echo "  in: $2"; fi
}
check_absent() {
  if grep -qF -e "$3" <<<"$2"; then fail=$((fail + 1)); echo "FAIL: $1 (unexpected: $3)"
  else pass=$((pass + 1)); fi
}
check_eq() {
  if [ "$2" = "$3" ]; then pass=$((pass + 1))
  else fail=$((fail + 1)); echo "FAIL: $1 (got '$2', want '$3')"; fi
}

SANDBOX="$(mktemp -d)" || { echo "mktemp failed"; exit 1; }
[ -n "$SANDBOX" ] || { echo "empty sandbox path"; exit 1; }
trap 'rm -rf "$SANDBOX"' EXIT

export HOME="$SANDBOX/home"; mkdir -p "$HOME"
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$HOME/.gitconfig"
export STATE="$SANDBOX/state" GH_LOG="$SANDBOX/gh.log" BARE="$SANDBOX/bare.git"
mkdir -p "$STATE"
URL=https://github.com/acme/plugins.git
git config --global user.name t
git config --global user.email t@example.com
git config --global init.defaultBranch main
git config --global "url.$BARE.insteadOf" "$URL"

STUB="$SANDBOX/gh"
cat > "$STUB" <<'GHSTUB'
#!/usr/bin/env bash
printf '%s|%s\n' "${GH_HOST:-unset}" "$*" >> "$GH_LOG"
[ ! -f "$STATE/fail-$2" ] || { echo "gh: $2 failed" >&2; exit 1; }
branch=feat/x
case "$*" in
  "pr list -R acme/plugins --head $branch --state open --json url,isCrossRepository --jq "*)
    [ -f "$STATE/prs.json" ] || echo '[]' > "$STATE/prs.json"
    jq -r "${@: -1}" "$STATE/prs.json" ;;
  "pr create -R acme/plugins --base main --head $branch --title "*" --body-file "*)
    git --git-dir "$BARE" rev-parse -q --verify "refs/heads/$branch" >/dev/null || { echo "gh: head ref not found" >&2; exit 1; }
    echo '[{"url":"https://github.com/acme/plugins/pull/5","isCrossRepository":false}]' > "$STATE/prs.json"
    echo "Creating pull request" >&2
    echo "https://github.com/acme/plugins/pull/5" ;;
  "pr view https://github.com/acme/plugins/pull/5 --json headRefOid,commits --jq "*)
    oid=$(git --git-dir "$BARE" rev-parse "refs/heads/$branch")
    n=$(git --git-dir "$BARE" rev-list --count "main..$branch")
    [ ! -f "$STATE/oid" ] || oid=$(cat "$STATE/oid")
    [ ! -f "$STATE/count" ] || n=$(cat "$STATE/count")
    jq -n --arg o "$oid" --argjson n "$n" '{headRefOid: $o, commits: [range($n)]}' | jq -r "${@: -1}" ;;
  *) echo "gh stub: unexpected argv: $*" >&2; exit 1 ;;
esac
GHSTUB
chmod +x "$STUB"
if "$STUB" issue create >/dev/null 2>&1; then echo "FAIL: the gh stub answers an unknown call"; exit 1; fi

# A fresh bare repository and clone on feat/x, one commit on main.
WORK="$SANDBOX/work"; CLONE="$WORK/plugins"
BODY="$SANDBOX/body.md"; echo "Body." > "$BODY"
reset() {
  rm -rf "$BARE" "$WORK" "$STATE" "$SANDBOX/seed"; mkdir -p "$STATE" "$WORK"; : > "$GH_LOG"
  git init -q --bare "$BARE"
  git init -q "$SANDBOX/seed"
  echo base > "$SANDBOX/seed/file"
  git -C "$SANDBOX/seed" add file
  git -C "$SANDBOX/seed" commit -qm base
  git -C "$SANDBOX/seed" push -q "$BARE" main
  git clone -q --single-branch --branch main "$URL" "$CLONE" 2>/dev/null
  git -C "$CLONE" switch -qc feat/x
}
commit() { echo "$1" >> "$CLONE/$1"; git -C "$CLONE" add "$1"; git -C "$CLONE" commit -qm "feat: $1"; }
run() {
  PROMOTE_PUSH_GH_BIN="$STUB" "${UNDER:-bash}" "$PUSH" --clone "$CLONE" --title "feat(x): add y" --body-file "$BODY" "$@"
}
pushed() { git --git-dir "$BARE" rev-parse -q --verify refs/heads/feat/x >/dev/null && echo yes || echo no; }
gh_calls() { wc -l < "$GH_LOG" | tr -d ' '; }

# === A: the commits are pushed, the PR is read back, the clone may go ===========
reset; commit one; commit two
OUT=$(run --label x-plugin); rc=$?
OK_OUT="$OUT"
check_eq "A exit 0" "$rc" 0
check "A opened" "$OUT" "OUTCOME=OPENED"
check "A repo" "$OUT" "REPO=acme/plugins"
check "A commits listed" "$OUT" "feat: one"
check "A commit count read back" "$OUT" "PR_COMMITS=2"
check "A url" "$OUT" "PR_URL=https://github.com/acme/plugins/pull/5"
check "A clone may go" "$OUT" "CLONE_REMOVABLE=true"
check_eq "A pushed" "$(pushed)" yes
check "A label and title reach gh" "$(cat "$GH_LOG")" "--title feat(x): add y --body-file $BODY --label x-plugin"
check_absent "A every gh call is pinned to github.com" "$(cat "$GH_LOG")" "unset|"

# === B: the incident: the commit failed, so the branch is empty =================
refused() { # label type
  check_eq "$1 exit 1" "$rc" 1
  check "$1 refused" "$OUT" "OUTCOME=REFUSED"
  check "$1 reason" "$OUT" "REASON=$2"
  check "$1 keep the clone" "$OUT" "CLONE_REMOVABLE=false"
  check_eq "$1 nothing pushed" "$(pushed)" no
  check_eq "$1 no gh call" "$(gh_calls)" 0
}
reset; OUT=$(run); rc=$?; refused "B empty branch" no_commits
EMPTY_OUT="$OUT"

# === C: work left outside the commit ============================================
reset; commit one; echo more >> "$CLONE/one"; git -C "$CLONE" add one
OUT=$(run); rc=$?; refused "C staged" uncommitted_changes
check "C staged count" "$OUT" "1 staged"
reset; commit one; echo more >> "$CLONE/file"
OUT=$(run); rc=$?; refused "C unstaged" uncommitted_changes
check "C unstaged count" "$OUT" "1 unstaged"
reset; commit one; mkdir "$CLONE/skills"; echo new > "$CLONE/skills/SKILL.md"
git -C "$CLONE" config status.showUntrackedFiles no
OUT=$(run); rc=$?; refused "C forgotten new file" uncommitted_changes
check "C untracked count" "$OUT" "1 untracked"

# === D: only a feature branch ===================================================
reset; git -C "$CLONE" switch -q main; commit one
OUT=$(run); rc=$?; refused "D default branch" default_branch
check_eq "D main did not move" "$(git --git-dir "$BARE" rev-list --count main)" 1
reset; commit one; git -C "$CLONE" switch -q --detach
OUT=$(run); rc=$?; refused "D detached" detached_head
# A default branch with another name, read from origin/HEAD.
reset
git --git-dir "$BARE" branch trunk main; git --git-dir "$BARE" symbolic-ref HEAD refs/heads/trunk
rm -rf "$CLONE"; git clone -q "$URL" "$CLONE" 2>/dev/null; commit one
OUT=$(run); rc=$?; refused "D trunk" default_branch
check_eq "D trunk did not move" "$(git --git-dir "$BARE" rev-list --count trunk)" 1

# === E: a failure at any later step keeps the clone =============================
failed() { # label type
  check_eq "$1 exit 1" "$rc" 1
  check "$1 failed" "$OUT" "OUTCOME=FAILED"
  check "$1 reason" "$OUT" "REASON=$2"
  check "$1 keep the clone" "$OUT" "CLONE_REMOVABLE=false"
}
reset; commit one
printf '#!/bin/sh\necho "protected" >&2\nexit 1\n' > "$BARE/hooks/pre-receive"; chmod +x "$BARE/hooks/pre-receive"
OUT=$(run); rc=$?; failed "E rejected push" push_failed
check_eq "E no gh call after a failed push" "$(gh_calls)" 0
reset; commit one; touch "$STATE/fail-create"
OUT=$(run); rc=$?; failed "E no PR" pr_create_failed
rm "$STATE/fail-create"
OUT=$(run); rc=$?
check_eq "E the re-run opens the PR" "$rc" 0
check "E the re-run frees the clone" "$OUT" "CLONE_REMOVABLE=true"
reset; commit one; touch "$STATE/fail-view"
OUT=$(run); rc=$?; failed "E read-back failed" readback_failed
check "E read-back failed still names the PR" "$OUT" "PR_URL=https://github.com/acme/plugins/pull/5"
rm "$STATE/fail-view"
OUT=$(run); rc=$?
check_eq "E an open PR is reused" "$rc" 0
check_eq "E no second create" "$(grep -c '|pr create' "$GH_LOG")" 1
reset; commit one; commit two; echo 1 > "$STATE/count"
OUT=$(run); rc=$?; failed "E commit count differs" pr_mismatch
check "E both counts are named" "$OUT" "1 of 2"
reset; commit one; echo 0000000000000000000000000000000000000000 > "$STATE/oid"
OUT=$(run); rc=$?; failed "E head differs" pr_mismatch
# A fork's PR from a branch of the same name is not this PR.
reset; commit one
echo '[{"url":"https://github.com/acme/plugins/pull/3","isCrossRepository":true}]' > "$STATE/prs.json"
OUT=$(run); check "E a fork's PR is not reused" "$OUT" "PR_URL=https://github.com/acme/plugins/pull/5"

# === F: the PR is fine, but the clone holds other work ==========================
kept() {
  check_eq "$1 exit 0" "$rc" 0
  check "$1 opened" "$OUT" "OUTCOME=OPENED"
  check "$1 reason" "$OUT" "REASON=other_work"
  check "$1 keep the clone" "$OUT" "CLONE_REMOVABLE=false"
}
reset; git -C "$CLONE" switch -qc feat/other; commit other; git -C "$CLONE" switch -q -c feat/y origin/main
git -C "$CLONE" branch -q -D feat/x; git -C "$CLONE" branch -q -m feat/x; commit one
OUT=$(run); rc=$?; kept "F another branch"
WARN_OUT="$OUT"
reset; commit one; echo more >> "$CLONE/one"; git -C "$CLONE" stash -q
OUT=$(run); rc=$?; kept "F a stash"
reset; git -C "$CLONE" worktree add -q "$WORK/linked" -b feat/z; commit one
OUT=$(run); rc=$?; kept "F a linked worktree"
# Run from the linked worktree: removing it would leave the main checkout broken.
git -C "$CLONE" switch -q --detach; git -C "$WORK/linked" switch -q feat/x
CLONE="$WORK/linked"; OUT=$(run); rc=$?; kept "F run in a linked worktree"
CLONE="$WORK/plugins"

# A commit that only a local tag reaches: no branch, and `git status` is clean.
local_tag() { git -C "$CLONE" switch -q --detach; commit tagged; git -C "$CLONE" tag "$@"; git -C "$CLONE" switch -q feat/x; }
reset; commit one; local_tag keep
OUT=$(run); rc=$?; kept "F a local tag"
check "F the tagged commit is counted" "$OUT" "1 only on local tags"
reset; commit one; local_tag -a -m note keep
OUT=$(run); rc=$?; kept "F an annotated local tag"
# The same tag on GitHub, or a local tag on a pushed commit, holds nothing more.
reset; commit one; local_tag keep; git -C "$CLONE" push -q origin keep 2>/dev/null
OUT=$(run); check "F a pushed tag does not keep the clone" "$OUT" "CLONE_REMOVABLE=true"
git -C "$CLONE" switch -q --detach keep; commit moved; git -C "$CLONE" tag -f keep >/dev/null; git -C "$CLONE" switch -q feat/x
OUT=$(run); rc=$?; kept "F a pushed tag moved locally"
reset; commit one; git -C "$CLONE" tag keep; git -C "$CLONE" tag -a -m note base-tag origin/main
OUT=$(run); check "F tags on pushed commits do not keep the clone" "$OUT" "CLONE_REMOVABLE=true"
# A tag on a file or a tree reaches no commit, so counting commits misses it.
reset; commit one; echo data > "$CLONE/.git/data"
git -C "$CLONE" tag data "$(git -C "$CLONE" hash-object -w "$CLONE/.git/data")"
OUT=$(run); rc=$?; kept "F a local tag on a file"
check "F it is counted" "$OUT" "1 local tags on a file or tree"
git -C "$CLONE" push -q origin data 2>/dev/null
OUT=$(run); check "F the same tag on GitHub does not keep the clone" "$OUT" "CLONE_REMOVABLE=true"
reset; commit one; git -C "$CLONE" tag -a -m note tree "HEAD^{tree}"; git -C "$CLONE" tag -a -m note tag-of-tag tree 2>/dev/null
OUT=$(run); rc=$?; kept "F annotated tags on a tree"
check "F both are counted" "$OUT" "2 local tags on a file or tree"
# Thousands of tags: matching each against the whole list in the shell took 41 s for
# 2,399 of them on bash 3.2. A UTF-8 locale, because only there is it that slow.
reset; commit one; oid=$(git -C "$CLONE" rev-parse HEAD)
# Annotated, so that each has an object of its own to look for.
for i in $(seq 6000); do printf 'tag v%s\nfrom %s\ntagger t <t@example.com> %s +0000\ndata 1\nx\n' "$i" "$oid" "$i"; done \
  | git -C "$CLONE" fast-import --quiet
local_tag -a -m note keep
git -C "$CLONE" push -q origin 'refs/tags/v*' 2>/dev/null
utf8=$(locale -a 2>/dev/null | awk 'tolower($0) ~ /utf-?8/ && !n++'); utf8=${utf8:-C}
SECONDS=0; OUT=$(LC_ALL=$utf8 run); rc=$?; took=$SECONDS; kept "F one local tag among 6000 pushed"
check "F only that one is counted" "$OUT" "1 only on local tags"
check_eq "F 6000 tags take under 10 s (took $took)" "$((took < 10))" 1
# With the remote's tags unreadable, a tag is not known to be pushed.
reset; commit one; local_tag keep; git -C "$CLONE" push -q origin keep 2>/dev/null
mkdir "$SANDBOX/shim"; real_git=$(command -v git)
printf '#!/bin/sh\ncase " $* " in *" ls-remote "*) exit 128 ;; esac\nexec "%s" "$@"\n' "$real_git" > "$SANDBOX/shim/git"; chmod +x "$SANDBOX/shim/git"
OUT=$(PATH="$SANDBOX/shim:$PATH" run); rc=$?; kept "F unreadable remote tags"

# A repository nested in the clone, committed as a gitlink: status is clean, and
# the commit pushed holds only its SHA.
nest() {
  mkdir -p "$CLONE/$1"; git init -q "$CLONE/$1"; echo x > "$CLONE/$1/f"
  git -C "$CLONE/$1" add f; git -C "$CLONE/$1" commit -qm nested
}
reset; nest "vendor/my dep"; git -C "$CLONE" add vendor 2>/dev/null; git -C "$CLONE" commit -qm "feat: vendor"
OUT=$(run); rc=$?; kept "F a nested repository"
check "F it is counted" "$OUT" "1 nested repositories"
check "F it is listed" "$OUT" "NESTED_REPO=vendor/my dep"
NESTED_OUT="$OUT"
# In a cache directory, which the gitignored list leaves out.
reset; echo .venv/ > "$CLONE/.gitignore"; git -C "$CLONE" add .gitignore; commit one; nest .venv/src/dep
OUT=$(run); rc=$?; kept "F a nested repository in a cache"
check "F it is listed too" "$OUT" "NESTED_REPO=.venv/src/dep"
reset; commit one; for i in $(seq 25); do nest "n/$i"; done
echo n/ >> "$CLONE/.git/info/exclude"
OUT=$(run); rc=$?; kept "F many nested repositories"
check_eq "F their list is bounded" "$(grep -c '^NESTED_REPO=' <<<"$OUT")" 20
check "F their count is not" "$OUT" "25 nested repositories"

# `git status` does not mention a gitignored file, and `git add <dir>` skips it.
reset; printf '%s\n' 'tmp/' '*.log' node_modules/ __pycache__/ .DS_Store > "$CLONE/.gitignore"
git -C "$CLONE" add .gitignore; commit one
mkdir -p "$CLONE/tmp/node_modules/dep" "$CLONE/a/__pycache__"
touch "$CLONE/tmp/node_modules/dep/index.js" "$CLONE/a/__pycache__/m.pyc" "$CLONE/a/.DS_Store"
OUT=$(run); rc=$?
check_eq "F caches alone exit 0" "$rc" 0
check "F caches alone do not keep the clone" "$OUT" "CLONE_REMOVABLE=true"
check_absent "F caches are not listed" "$OUT" "IGNORED="
echo notes > "$CLONE/tmp/notes.md"; echo x > "$CLONE/a/node_modules.log"
OUT=$(run); rc=$?; kept "F gitignored files"
check "F gitignored files are counted" "$OUT" "2 gitignored files"
check "F a file in an ignored directory is listed" "$OUT" "IGNORED=tmp/notes.md"
check "F an ignored file is listed" "$OUT" "IGNORED=a/node_modules.log"
check_absent "F caches are still not listed" "$OUT" "index.js"
IGNORED_OUT="$OUT"
rm "$CLONE/tmp/notes.md" "$CLONE/a/node_modules.log"
for i in $(seq 25); do echo x > "$CLONE/tmp/$i"; done
OUT=$(run); rc=$?; kept "F many gitignored files"
check_eq "F the list is bounded" "$(grep -c '^IGNORED=' <<<"$OUT")" 20
check "F the count is not" "$OUT" "25 gitignored files"

# === G: environment and usage ===================================================
reset; commit one; git init -q "$SANDBOX/decoy"
OUT=$(GIT_DIR="$SANDBOX/decoy/.git" run); rc=$?
check_eq "G an exported GIT_DIR does not answer for the clone" "$rc" 0
reset; commit one; git -C "$CLONE" remote set-url origin https://gitlab.com/acme/plugins.git
OUT=$(run); rc=$?; refused "G another host" not_github
usage() { # label want args...
  local label="$1" want="$2"; shift 2
  OUT=$(PROMOTE_PUSH_GH_BIN="$STUB" bash "$PUSH" "$@"); rc=$?
  check_eq "G $label exit 2" "$rc" 2
  check "G $label" "$OUT" "REASON=usage: $want"
  check "G $label keeps the clone" "$OUT" "CLONE_REMOVABLE=false"
}
usage "no clone" "--clone"
usage "not a repository" "--clone" --clone "$SANDBOX/state" --title t --body-file "$BODY"
usage "no title" "--title" --clone "$CLONE" --body-file "$BODY"
usage "no body" "--body-file" --clone "$CLONE" --title t --body-file "$SANDBOX/absent"
usage "unknown flag" "unknown argument --force" --force
usage "flag without a value" "--title needs a value" --title
USAGE_OUT="$OUT"
if [ -x /bin/bash ]; then # bash 3.2 on macOS
  reset; commit one; OUT=$(UNDER=/bin/bash run); check "G /bin/bash" "$OUT" "CLONE_REMOVABLE=true"
  reset; OUT=$(UNDER=/bin/bash run); check "G /bin/bash refuses" "$OUT" "REASON=no_commits"
fi

# === H: structured-output contract ==============================================
if [ -f "$CONTRACT" ]; then
  for out in "$OK_OUT" "$EMPTY_OUT" "$WARN_OUT" "$NESTED_OUT" "$IGNORED_OUT" "$USAGE_OUT"; do
    V=$(bash "$CONTRACT" --validate - <<<"$out"); vrc=$?
    check_eq "H contract ($(grep -m1 '^STATUS=' <<<"$out")): $(grep -m1 '^REASON=' <<<"$V")" "$vrc" 0
  done
else
  echo "SKIP: $CONTRACT not found (contract validation runs in the marketplace repo)"
fi

# === I: the skill hands off through the script ==================================
skill=$(cat "$SKILL_DIR/SKILL.md")
promote=$(cat "$SKILL_DIR/references/promote.md")
# shellcheck disable=SC2016  # the literal text of the skill
check "I SKILL.md runs the script" "$skill" 'bash "${CLAUDE_SKILL_DIR}/../../scripts/promote-push.sh" --clone'
check_absent "I SKILL.md has no bare push" "$skill" "push -u origin"
check_absent "I SKILL.md has no bare PR creation" "$skill" "gh pr create"
check "I the clone waits for the verdict" "$skill" "CLONE_REMOVABLE=true"
check "I promote.md: the commit is its own call" "$promote" "The commit runs as its own Bash call"
check "I promote.md: its exit code is visible" "$promote" "exit code"
check "I promote.md: a commit only the reflog holds is a stated limit" "$promote" "reflog"
# The commit's fenced block holds the commit and nothing after it.
after=$(awk '/^```/ {inside = !inside; hit = 0; next} inside && hit {print} / commit -m / {if (inside) hit = 1}' "$SKILL_DIR/SKILL.md")
check_eq "I nothing follows the commit in its block" "$after" ""
# The repo routes PRs with build:<plugin> labels; a bare <plugin> label does not
# exist, so gh pr create fails, and creating it adds a duplicate (#4283).
check "I SKILL.md passes the build:<plugin> label" "$skill" "--label build:<plugin>"
check_absent "I SKILL.md passes no bare <plugin> label" "$skill" "--label <plugin>"
# shellcheck disable=SC2016  # literal backticks in the expected text
check "I promote.md names the build:<plugin> label" "$promote" '`build:<plugin>` routing label'
check_absent "I promote.md does not create a missing label" "$promote" "create it if missing"

echo ""
echo "promote-push: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
