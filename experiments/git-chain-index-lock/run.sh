#!/usr/bin/env bash
# Count index.lock failures of `git add X && git commit` (issue #4072).
#
# Usage: run.sh [chains per arm, default 1000]
#
# Arms, each in its own throwaway repository:
#   alone            the chain, nothing else touching the index
#   alone-hook       the same with a pre-commit hook that itself runs `git add`
#   status-chained   the chain while another process loops `git status`
#   writer-chained   the chain while another process loops `git add`
#   writer-separate  `git add`, 50 ms, `git commit` while the same writer runs:
#                    the two separate calls the hook asks for instead
#
# A LOCKED chain is one whose output names index.lock; OTHER is any other
# failure, which must be 0 for the counts to mean anything. WRITER_OPS shows
# that the second process really ran. The writer arms are the control: 0 there
# too would mean the script cannot see a collision.
set -uo pipefail

chains="${1:-1000}"
case "$chains" in ''|*[!0-9]*) echo "usage: run.sh [chains per arm]" >&2; exit 2 ;; esac
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com

work="$(mktemp -d "${TMPDIR:-/tmp}/git-chain-lock.XXXXXX")" || exit 1
[ -n "$work" ] && [ -d "$work" ] || exit 1
trap 'touch "$work/stop"; wait; rm -rf "$work"' EXIT

# writer <repo> <status|add> — touch the index until $work/stop exists.
writer() {
    local n=0
    while [ ! -e "$work/stop" ]; do
        if [ "$2" = status ]; then
            touch "$1/other"; git -C "$1" status --porcelain >/dev/null 2>&1
        else
            echo "$n" > "$1/other"; git -C "$1" add other >/dev/null 2>&1
        fi
        n=$((n + 1)); echo "$n" > "$work/ops"
    done
}

# arm <name> <none|status|add> <chained|separate> [hook]
arm() {
    local repo="$work/$1" i out locked=0 other=0 ops=0
    mkdir "$repo"; git -C "$repo" init -q
    seq 1 200 > "$repo/other"; git -C "$repo" add other; git -C "$repo" commit -q -m init
    if [ "${4:-}" = hook ]; then
        printf '#!/bin/sh\ngit add -u\n' > "$repo/.git/hooks/pre-commit"
        chmod +x "$repo/.git/hooks/pre-commit"
    fi
    rm -f "$work/stop" "$work/ops"
    [ "$2" = none ] || writer "$repo" "$2" &
    for ((i = 1; i <= chains; i++)); do
        echo "$i" > "$repo/file"
        if [ "$3" = chained ]; then
            out=$(cd "$repo" && git add file 2>&1 && git commit -q -m "$i" -- file 2>&1) && continue
        else
            out=$(cd "$repo" && git add file 2>&1) && sleep 0.05 &&
                out=$(cd "$repo" && git commit -q -m "$i" -- file 2>&1) && continue
        fi
        case "$out" in *index.lock*) locked=$((locked + 1)) ;; *) other=$((other + 1)); echo "$out" >&2 ;; esac
    done
    touch "$work/stop"; wait
    [ ! -e "$work/ops" ] || ops=$(cat "$work/ops")
    printf 'ARM=%s CHAINS=%d LOCKED=%d OTHER=%d WRITER_OPS=%d\n' "$1" "$chains" "$locked" "$other" "$ops"
}

echo "=== GIT CHAIN INDEX LOCK ==="
echo "GIT_VERSION=$(git version | cut -d' ' -f3)"
echo "PLATFORM=$(uname -s)"
arm alone           none   chained
arm alone-hook      none   chained hook
arm status-chained  status chained
arm writer-chained  add    chained
arm writer-separate add    separate
echo "=== END GIT CHAIN INDEX LOCK ==="
