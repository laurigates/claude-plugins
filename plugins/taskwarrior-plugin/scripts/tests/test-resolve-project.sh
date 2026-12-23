#!/usr/bin/env bash
# test-resolve-project.sh — regression tests for scripts/resolve-project.sh,
# focused on the opt-in remote-name slug fallback (issue #3907).
#
# The fallback is the one task-status applies (#3817): when the git-toplevel
# basename holds 0 pending tasks and the origin remote's repo name holds some,
# resolve to the remote name. Only the read-only skills (task-coordinate,
# task-reconcile) opt in with --remote-fallback; task-add keeps the default
# ladder, so the project a new task lands under never changes silently.
#
# Pins:
#   A. default (no flag): basename 0 + remote with tasks stays on the basename,
#      SOURCE=git-toplevel, no REMOTE_NAME key, and the task store is not read
#   B. --remote-fallback: same fixture resolves to the remote name, SOURCE=remote
#   C. --remote-fallback: basename with tasks stays on the basename
#   D. --remote-fallback: remote 0 stays on the basename
#   E. --remote-fallback: dotted children count; a prefix sibling does not
#   F. --remote-fallback: unreadable store stays on the basename
#   G. --remote-fallback: --project and --all win; no git repo -> SOURCE=cwd
#   H. --remote-fallback: scp-style and https remotes both parse
#   I. task-coordinate and task-reconcile call the resolver with the flag;
#      task-add's SKILL.md never mentions it
#
# `task` is a stub on PATH that prints $TASK_FIXTURE and logs each call;
# no real store is touched.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RESOLVE="${SCRIPT_DIR}/../resolve-project.sh"

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY

pass=0
fail=0
check() { # check <description> <expected> <actual>
  if [ "$2" = "$3" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf 'FAIL: %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3" >&2
  fi
}

if ! command -v jq >/dev/null 2>&1; then
  echo "SKIP: jq not available" >&2
  exit 0
fi

SANDBOX=$(mktemp -d) || exit 1
[ -n "$SANDBOX" ] && [ -d "$SANDBOX" ] || exit 1
trap 'rm -rf "$SANDBOX"' EXIT

# --- task stub ------------------------------------------------------------------
mkdir -p "$SANDBOX/bin"
cat >"$SANDBOX/bin/task" <<'EOF'
#!/usr/bin/env bash
echo call >>"$TASK_CALL_LOG"
[ -n "${TASK_STUB_FAIL:-}" ] && exit 1
cat "$TASK_FIXTURE"
EOF
chmod +x "$SANDBOX/bin/task"
export PATH="$SANDBOX/bin:$PATH"
export TASK_CALL_LOG="$SANDBOX/task-calls.log"
check "task stub is the one on PATH" "$SANDBOX/bin/task" "$(command -v task)"

fixture() { # fixture <project>... — one pending task per argument
  local out="$SANDBOX/fixture.json"
  printf '%s\n' "$@" | jq -R . | jq -s 'map({description: "t", project: .})' >"$out"
  export TASK_FIXTURE="$out"
}

make_repo() { # make_repo <dirname> [remote-url]
  local dir="$SANDBOX/$1"
  mkdir -p "$dir"
  git -C "$dir" init -q
  [ $# -ge 2 ] && git -C "$dir" remote add origin "$2"
  printf '%s\n' "$dir"
}

field() { # field <KEY> <output>
  grep -m1 "^$1=" <<<"$2" | cut -d= -f2-
}

calls() { [ -f "$TASK_CALL_LOG" ] && wc -l <"$TASK_CALL_LOG" | tr -d ' ' || echo 0; }

# --- A. default ladder is unchanged ---------------------------------------------
repo=$(make_repo checkout git@github.com:owner/real-slug.git)
fixture real-slug real-slug.sub
rm -f "$TASK_CALL_LOG"
out=$(bash "$RESOLVE" --project-dir "$repo")
check "A project" "checkout" "$(field PROJECT "$out")"
check "A source" "git-toplevel" "$(field SOURCE "$out")"
check "A no REMOTE_NAME key" "0" "$(grep -c '^REMOTE_NAME=' <<<"$out")"
check "A store not read" "0" "$(calls)"

# --- B. opt-in resolves to the remote name ----------------------------------------
out=$(bash "$RESOLVE" --project-dir "$repo" --remote-fallback)
check "B project" "real-slug" "$(field PROJECT "$out")"
check "B source" "remote" "$(field SOURCE "$out")"
check "B remote name" "real-slug" "$(field REMOTE_NAME "$out")"
check "B basename slug" "checkout" "$(field BASENAME_SLUG "$out")"
check "B status" "OK" "$(field STATUS "$out")"

# --- C. basename with tasks stays --------------------------------------------------
fixture checkout real-slug
out=$(bash "$RESOLVE" --project-dir "$repo" --remote-fallback)
check "C project" "checkout" "$(field PROJECT "$out")"
check "C source" "git-toplevel" "$(field SOURCE "$out")"

# --- D. remote 0 stays ---------------------------------------------------------------
fixture unrelated
out=$(bash "$RESOLVE" --project-dir "$repo" --remote-fallback)
check "D project" "checkout" "$(field PROJECT "$out")"
check "D source" "git-toplevel" "$(field SOURCE "$out")"

# --- E. hierarchy count ----------------------------------------------------------------
fixture checkout-docs real-slug.child
out=$(bash "$RESOLVE" --project-dir "$repo" --remote-fallback)
check "E prefix sibling is not the basename" "real-slug" "$(field PROJECT "$out")"
fixture checkout.child real-slug
out=$(bash "$RESOLVE" --project-dir "$repo" --remote-fallback)
check "E dotted child counts for the basename" "checkout" "$(field PROJECT "$out")"

# --- F. unreadable store ------------------------------------------------------------------
fixture real-slug
out=$(TASK_STUB_FAIL=1 bash "$RESOLVE" --project-dir "$repo" --remote-fallback)
check "F project" "checkout" "$(field PROJECT "$out")"
check "F source" "git-toplevel" "$(field SOURCE "$out")"

# --- G. overrides and no-git ------------------------------------------------------------------
out=$(bash "$RESOLVE" --project-dir "$repo" --remote-fallback --project=pinned)
check "G override" "pinned" "$(field PROJECT "$out")"
check "G override source" "override" "$(field SOURCE "$out")"
out=$(bash "$RESOLVE" --project-dir "$repo" --remote-fallback --all)
check "G all source" "all" "$(field SOURCE "$out")"
plain="$SANDBOX/plain-dir"
mkdir -p "$plain"
out=$(bash "$RESOLVE" --project-dir "$plain" --remote-fallback)
check "G no git project" "plain-dir" "$(field PROJECT "$out")"
check "G no git source" "cwd" "$(field SOURCE "$out")"

# --- H. remote URL shapes ------------------------------------------------------------------------
repo_h=$(make_repo other https://github.com/owner/https-slug.git)
fixture https-slug
out=$(bash "$RESOLVE" --project-dir "$repo_h" --remote-fallback)
check "H https remote" "https-slug" "$(field PROJECT "$out")"
repo_h2=$(make_repo other2 git@host:bare-slug)
fixture bare-slug
out=$(bash "$RESOLVE" --project-dir "$repo_h2" --remote-fallback)
check "H scp remote without owner" "bare-slug" "$(field PROJECT "$out")"

# --- I. callers: read-only skills opt in, task-add does not ----------------------------------
SKILLS_DIR="${SCRIPT_DIR}/../../skills"
for opt_in in task-coordinate task-reconcile; do
  hits=$(grep -c 'resolve-project.sh" --remote-fallback' "$SKILLS_DIR/$opt_in/SKILL.md")
  check "I $opt_in calls the resolver with --remote-fallback" "true" "$([ "$hits" -gt 0 ] && echo true || echo false)"
done
check "I task-add never opts in" "0" "$(grep -c -- '--remote-fallback' "$SKILLS_DIR/task-add/SKILL.md")"

echo "=== TEST RESOLVE PROJECT ==="
echo "PASSED=${pass}"
echo "FAILED=${fail}"
if [ "$fail" -eq 0 ]; then echo "STATUS=OK"; else echo "STATUS=ERROR"; fi
echo "=== END TEST RESOLVE PROJECT ==="
[ "$fail" -eq 0 ]
