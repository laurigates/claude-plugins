#!/usr/bin/env bash
# Regression tests for discover.sh: every repo shape has to reach the last phase.
# Before the fix `set -e` ended the report in a repo with no commits (exit 128)
# and at a Makefile without targets, and a detached HEAD printed an empty branch.
#
# Run: bash plugins/project-plugin/skills/project-discovery/scripts/tests/test-discover.sh
set -uo pipefail
# As a commit hook in a linked worktree this inherits GIT_DIR, and `git init` in a
# fixture would then re-initialise the real repository as bare (#4173).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/discover.sh"
WORK=$(mktemp -d) || { echo 'mktemp failed' >&2; exit 1; }
[ -n "$WORK" ] && [ -d "$WORK" ] || { echo "bad sandbox dir" >&2; exit 1; }
trap 'rm -rf "$WORK"' EXIT
PASS=0
FAIL=0
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null

has() { # label pattern
    if grep -Eq -- "$2" <<<"$OUT"; then PASS=$((PASS + 1)); else
        FAIL=$((FAIL + 1)); echo "FAIL: $1: no match for $2"
    fi
}
repo() { mkdir "$WORK/$1" && git -C "$WORK/$1" init -q -b main; }
commit() { git -C "$WORK/$1" -c user.name=t -c user.email=t@example.com commit -q --allow-empty -m "$2"; }
discover() {
    local rc=0
    OUT=$(bash "$SCRIPT" "$WORK/$1" 2>"$WORK/err") || rc=$?
    if [ "$rc" -eq 0 ] && [ ! -s "$WORK/err" ] && [ "$(tail -n1 <<<"$OUT")" = "=== DISCOVERY COMPLETE ===" ]; then PASS=$((PASS + 1)); else
        FAIL=$((FAIL + 1)); echo "FAIL: $1 did not complete"; cat "$WORK/err"
    fi
}

repo empty
discover empty
has "no commits" '^  - NO_COMMITS$'

repo detached
commit detached "feat: x"
git -C "$WORK/detached" checkout -q --detach
discover detached
has "detached branch" '^BRANCH=DETACHED$'
has "detached flag" '^  - DETACHED_HEAD$'
has "detached risk" '^RISK_LEVEL=CRITICAL$'
has "commit count" '^CONVENTIONAL_COMMITS=1/1$'

repo bare
commit bare x
printf 'VAR = 1\n' >"$WORK/bare/Makefile"
printf 'repos: []\n' >"$WORK/bare/.pre-commit-config.yaml"
printf '{"name": "a"}\n' >"$WORK/bare/package.json"
printf 'no heading\n' >"$WORK/bare/README.md"
discover bare
has "untracked on main" '^  - ON_MAIN_WITH_CHANGES$'

repo just
commit just x
printf 'v := "1"\n\nbuild:\n    echo hi\ntest arg="x": build\n    echo hi\n' >"$WORK/just/justfile"
mkdir "$WORK/nojust"
printf '#!/bin/sh\nexit 127\n' >"$WORK/nojust/just"
chmod +x "$WORK/nojust/just"
PATH="$WORK/nojust:$PATH" discover just
has "just fallback" '^  - test$'
grep -q '^  - v$' <<<"$OUT" && { FAIL=$((FAIL + 1)); echo "FAIL: a just variable is listed as a recipe"; }

mkdir "$WORK/plain"
OUT=$(GIT_CEILING_DIRECTORIES="$WORK" bash "$SCRIPT" "$WORK/plain")
has "not a repo" '^NOT_A_GIT_REPO=true$'

echo "PASS=$PASS"
echo "FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
