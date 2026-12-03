#!/usr/bin/env bash
# drift-probe-cache.sh — TTL cache with background recompute for SessionStart
# drift probes (issue #3822).
#
# PARITY: this file is shipped byte-identical in taskwarrior-plugin/hooks/lib/
# and health-plugin/hooks/lib/, because the two plugins install independently
# and a relative path into another plugin is dead when only one is installed.
# taskwarrior-plugin/hooks/test-drift-probe-cache.sh fails when the copies
# differ. Edit both together.
#
# Both probes hit their 5 s hook timeout on some sessions, which cost ~5 s of
# startup and left the drift aggregator with no signal from them. Instead of
# computing findings inside the hook's time budget, a probe hands its compute
# step to probe_cache_run, which serves the last result and refreshes it off
# the critical path:
#
#   cache fresh (age < TTL)  emit the cached findings; compute does not run
#   cache stale (age >= TTL) emit the cached findings, then start one
#                            background recompute that rewrites the cache
#   cache missing / corrupt  start the background recompute and wait up to
#                            the sync budget for it; emit its findings if it
#                            finishes in time, otherwise emit NOTHING (no
#                            signal file = "did not run" to the aggregator,
#                            never a false "checked, no drift") and let the
#                            recompute fill the cache for the next session
#   TTL = 0                  no cache: compute in-process and emit, as before
#
# Usage (after drift_init, from a probe that sourced drift-protocol.sh):
#
#   my_compute() { ...; drift_add_finding warn kind "summary" "/plugin:skill"; }
#   probe_cache_run "my-probe" my_compute
#
# The compute function must only add findings and return; it must not call
# drift_emit or exit (it runs in a subshell, and an exit there skips the cache
# write). It runs with stdin, stdout and stderr on /dev/null.
#
# Environment:
#   CLAUDE_DRIFT_PROBE_CACHE_TTL     seconds a result stays fresh (default 3600;
#                                    0 disables the cache)
#   CLAUDE_DRIFT_PROBE_CACHE_DIR     cache directory (default
#                                    ${XDG_CACHE_HOME:-$HOME/.cache}/claude-drift-probes)
#   CLAUDE_DRIFT_PROBE_SYNC_BUDGET   seconds to wait on a missing cache
#                                    (default 3, inside the 5 s hook timeout)
#
# One cache file per probe and working directory: <dir>/<probe>-<cksum>.json,
# holding {"epoch": <unix seconds>, "findings": [...]}. A lock directory beside
# it (mkdir is atomic on every platform) keeps concurrent sessions from starting
# more than one recompute; a lock older than 10 minutes is treated as abandoned.
#
# This file is sourced — we deliberately omit `set -e` so a failing command
# here never exits the calling probe. `set -uo pipefail` matches the probes.
set -uo pipefail

PROBE_CACHE_LOCK_MAX_AGE=600

_pc_now() { date +%s 2>/dev/null || echo 0; }

_pc_is_uint() { case "${1:-}" in '' | *[!0-9]*) return 1 ;; *) return 0 ;; esac; }

# _pc_read <file> — print "<epoch> <findings-json>" for a valid cache file.
_pc_read() {
    [ -f "$1" ] || return 1
    jq -er 'select((.epoch | type) == "number" and (.findings | type) == "array")
            | "\(.epoch | floor) \(.findings | tojson)"' "$1" 2>/dev/null
}

# _pc_write <file> <findings-json> — atomic replace.
_pc_write() {
    local pc_tmp="${1}.tmp.$$"
    jq -n -c --argjson e "$(_pc_now)" --argjson f "$2" '{epoch: $e, findings: $f}' \
        >"$pc_tmp" 2>/dev/null && mv -f "$pc_tmp" "$1" 2>/dev/null
    rm -f "$pc_tmp" 2>/dev/null
    return 0
}

# _pc_lock <lockdir> — succeed when this process now holds the lock.
_pc_lock() {
    local pc_lock="$1" pc_held pc_now
    if mkdir "$pc_lock" 2>/dev/null; then
        _pc_now >"$pc_lock/epoch" 2>/dev/null
        return 0
    fi
    pc_held=$(cat "$pc_lock/epoch" 2>/dev/null)
    pc_now=$(_pc_now)
    if ! _pc_is_uint "$pc_held" || [ $((pc_now - pc_held)) -ge "$PROBE_CACHE_LOCK_MAX_AGE" ]; then
        rm -rf "$pc_lock" 2>/dev/null
        if mkdir "$pc_lock" 2>/dev/null; then
            _pc_now >"$pc_lock/epoch" 2>/dev/null
            return 0
        fi
    fi
    return 1
}

# _pc_spawn <cache-file> <lockdir> <compute-fn> — background recompute, at most
# one at a time. Returns at once; the hook does not wait for it.
_pc_spawn() {
    local pc_file="$1" pc_lock="$2" pc_fn="$3"
    _pc_lock "$pc_lock" || return 0
    (
        trap 'rm -rf "$pc_lock"' EXIT
        DRIFT_FINDINGS="[]"
        "$pc_fn"
        if printf '%s' "$DRIFT_FINDINGS" | jq -e 'type == "array"' >/dev/null 2>&1; then
            _pc_write "$pc_file" "$DRIFT_FINDINGS"
        fi
    ) </dev/null >/dev/null 2>&1 &
    return 0
}

# probe_cache_run <probe-name> <compute-fn>
probe_cache_run() {
    local pc_name="$1" pc_fn="$2"
    local pc_ttl="${CLAUDE_DRIFT_PROBE_CACHE_TTL:-3600}"
    local pc_budget="${CLAUDE_DRIFT_PROBE_SYNC_BUDGET:-3}"
    local pc_dir="${CLAUDE_DRIFT_PROBE_CACHE_DIR:-${XDG_CACHE_HOME:-${HOME:-/tmp}/.cache}/claude-drift-probes}"
    _pc_is_uint "$pc_budget" || pc_budget=3

    # No cache (TTL 0, a bad TTL, or no usable cache dir): the old synchronous path.
    if ! _pc_is_uint "$pc_ttl" || [ "$pc_ttl" -eq 0 ] || ! mkdir -p "$pc_dir" 2>/dev/null; then
        "$pc_fn"
        drift_emit
        return 0
    fi

    local pc_key pc_file pc_lock pc_cached pc_epoch pc_now pc_tries
    pc_key=$(printf '%s' "${DRIFT_CWD:-$PWD}" | cksum | awk '{print $1}')
    pc_name=$(printf '%s' "$pc_name" | tr -cd 'a-zA-Z0-9_-')
    pc_file="${pc_dir}/${pc_name}-${pc_key}.json"
    pc_lock="${pc_file%.json}.lock"

    if pc_cached=$(_pc_read "$pc_file"); then
        pc_epoch="${pc_cached%% *}"
        DRIFT_FINDINGS="${pc_cached#* }"
        drift_emit
        pc_now=$(_pc_now)
        if [ $((pc_now - pc_epoch)) -ge "$pc_ttl" ] || [ "$pc_epoch" -gt "$pc_now" ]; then
            _pc_spawn "$pc_file" "$pc_lock" "$pc_fn"
        fi
        return 0
    fi

    # Missing or corrupt: compute in the background, wait up to the budget.
    _pc_spawn "$pc_file" "$pc_lock" "$pc_fn"
    pc_tries=$((pc_budget * 10))
    while [ "$pc_tries" -gt 0 ]; do
        if pc_cached=$(_pc_read "$pc_file"); then
            DRIFT_FINDINGS="${pc_cached#* }"
            drift_emit
            return 0
        fi
        sleep 0.1
        pc_tries=$((pc_tries - 1))
    done
    return 0
}
