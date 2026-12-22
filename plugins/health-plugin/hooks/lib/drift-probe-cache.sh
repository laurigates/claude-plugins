#!/usr/bin/env bash
# drift-probe-cache.sh — TTL cache with background recompute for SessionStart
# drift probes (issue #3822).
#
# PARITY: this file is shipped byte-identical in plugins/taskwarrior-plugin/hooks/lib/
# and plugins/health-plugin/hooks/lib/, because the two plugins install independently
# and a relative path into another plugin is dead when only one is installed.
# plugins/taskwarrior-plugin/hooks/test-drift-probe-cache.sh fails when the copies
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
#   / past the max age /     the sync budget for it; emit its findings if it
#   refresh forced           finishes in time, otherwise emit NOTHING (no
#                            signal file = "did not run" to the aggregator,
#                            never a false "checked, no drift") and let the
#                            recompute fill the cache for the next session
#   TTL = 0                  no cache: compute in-process and emit, as before
#
# Usage (after drift_init, from a probe that sourced drift-protocol.sh):
#
#   my_compute() { ...; drift_add_finding warn kind "summary" "/plugin:skill"; }
#   my_live()    { ...; drift_add_finding warn kind2 "summary" "/plugin:skill"; }
#   probe_cache_run "my-probe" my_compute [my_live]
#
# The compute function must only add findings and return; it must not call
# drift_emit or exit (it runs in a subshell, and an exit there skips the cache
# write). It runs with stdin, stdout and stderr on /dev/null. It may set
# PROBE_CACHE_RESULT_STALE=1 to store its result as already stale: the result
# is emitted, and the next session serves it once and recomputes, so a
# transient failure is not repeated for a whole TTL.
#
# The optional live function holds the cheap local checks that must run every
# session. It runs in-process before the cache is consulted, its findings are
# emitted ahead of the cached ones and are never cached, and it may set
# PROBE_CACHE_FORCE=1 to treat the cached result as missing for this session
# (for example after it invalidated something the compute step reads). When
# nothing is emitted (missing cache, slow compute), its findings are dropped
# with the rest.
#
# Environment:
#   CLAUDE_DRIFT_PROBE_CACHE_TTL     seconds a result stays fresh (default 3600;
#                                    0 disables the cache)
#   CLAUDE_DRIFT_PROBE_CACHE_MAX_AGE seconds after which a cached result is not
#                                    served at all and is treated as missing
#                                    (default 24 x TTL; a value not above the
#                                    TTL falls back to the default). Bounds how
#                                    long a cache whose refresh keeps failing
#                                    can be served.
#   CLAUDE_DRIFT_PROBE_CACHE_DIR     cache directory (default
#                                    ${XDG_CACHE_HOME:-$HOME/.cache}/claude-drift-probes)
#   CLAUDE_DRIFT_PROBE_SYNC_BUDGET   seconds to wait on a missing cache
#                                    (default 3, inside the 5 s hook timeout)
#   CLAUDE_DRIFT_PROBE_COMPUTE_TIMEOUT
#                                    seconds a background recompute may run
#                                    before it and the commands it started are
#                                    killed (default 300, below the 10-minute
#                                    lock reclaim; 0 = no limit). A shell
#                                    watchdog enforces it rather than
#                                    timeout(1): the compute is a shell
#                                    function, and stock macOS has no
#                                    `timeout`.
#
# One cache file per probe and working directory: <dir>/<probe>-<cksum>.json,
# holding {"epoch": <unix seconds>, "findings": [...]}. A lock
# directory beside it (mkdir is atomic on every platform) keeps concurrent
# sessions from starting more than one recompute; a lock older than 10 minutes
# is treated as abandoned. The lock holds an owner token, and a run removes the
# lock on exit only while the token is still its own, so a run whose lock was
# reclaimed does not delete the reclaiming run's lock.
#
# This file is sourced — we deliberately omit `set -e` so a failing command
# here never exits the calling probe. `set -uo pipefail` matches the probes.
set -uo pipefail

PROBE_CACHE_LOCK_MAX_AGE=600
PROBE_CACHE_LOCK_TOKEN=""

_pc_now() { date +%s 2>/dev/null || echo 0; }

_pc_is_uint() { case "${1:-}" in '' | *[!0-9]*) return 1 ;; *) return 0 ;; esac; }

# _pc_read <file> — print "<epoch> <findings-json>" for a valid cache file.
_pc_read() {
    [ -f "$1" ] || return 1
    jq -er 'select((.epoch | type) == "number" and (.findings | type) == "array")
            | "\(.epoch | floor) \(.findings | tojson)"' "$1" 2>/dev/null
}

# _pc_write <file> <findings-json> [<epoch>] — atomic replace; epoch defaults to now.
_pc_write() {
    local pc_tmp="${1}.tmp.$$"
    jq -n -c --argjson e "${3:-$(_pc_now)}" --argjson f "$2" '{epoch: $e, findings: $f}' \
        >"$pc_tmp" 2>/dev/null && mv -f "$pc_tmp" "$1" 2>/dev/null
    rm -f "$pc_tmp" 2>/dev/null
    return 0
}

# _pc_take <lockdir> — create the lock and record its epoch and owner token.
_pc_take() {
    mkdir "$1" 2>/dev/null || return 1
    PROBE_CACHE_LOCK_TOKEN="$(_pc_now).$$.${RANDOM}${RANDOM}"
    _pc_now >"$1/epoch" 2>/dev/null
    printf '%s\n' "$PROBE_CACHE_LOCK_TOKEN" >"$1/owner" 2>/dev/null
    return 0
}

# _pc_lock <lockdir> — succeed when this process now holds the lock.
_pc_lock() {
    local pc_lock="$1" pc_held pc_now
    _pc_take "$pc_lock" && return 0
    pc_held=$(cat "$pc_lock/epoch" 2>/dev/null)
    pc_now=$(_pc_now)
    if ! _pc_is_uint "$pc_held" || [ $((pc_now - pc_held)) -ge "$PROBE_CACHE_LOCK_MAX_AGE" ]; then
        rm -rf "$pc_lock" 2>/dev/null
        _pc_take "$pc_lock" && return 0
    fi
    return 1
}

# _pc_unlock <lockdir> <token> — remove the lock only while it is still ours.
_pc_unlock() {
    if [ "$(cat "$1/owner" 2>/dev/null)" = "$2" ]; then
        rm -rf "$1" 2>/dev/null
    fi
    return 0
}

# _pc_spawn <cache-file> <lockdir> <compute-fn> <ttl> — background recompute, at
# most one at a time. Returns at once; the hook does not wait for it.
_pc_spawn() {
    local pc_file="$1" pc_lock="$2" pc_fn="$3" pc_ttl="$4" pc_token pc_limit
    _pc_lock "$pc_lock" || return 0
    pc_token="$PROBE_CACHE_LOCK_TOKEN"
    pc_limit="${CLAUDE_DRIFT_PROBE_COMPUTE_TIMEOUT:-300}"
    _pc_is_uint "$pc_limit" || pc_limit=300
    (
        trap '_pc_unlock "$pc_lock" "$pc_token"' EXIT
        # Job control puts the compute in its own process group, so the
        # timeout kills the commands it started (gh, python3) along with it.
        set -m
        (
            DRIFT_FINDINGS="[]"
            PROBE_CACHE_RESULT_STALE=0
            "$pc_fn"
            if printf '%s' "$DRIFT_FINDINGS" | jq -e 'type == "array"' >/dev/null 2>&1; then
                if [ "$PROBE_CACHE_RESULT_STALE" = "1" ]; then
                    _pc_write "$pc_file" "$DRIFT_FINDINGS" "$(($(_pc_now) - pc_ttl))"
                else
                    _pc_write "$pc_file" "$DRIFT_FINDINGS"
                fi
            fi
        ) &
        local pc_child=$! pc_dog=""
        if [ "$pc_limit" -gt 0 ]; then
            # The watchdog is its own process group too, so killing it after an
            # on-time finish also ends its sleep instead of orphaning it.
            ( sleep "$pc_limit"; kill -TERM -- "-$pc_child" 2>/dev/null ) &
            pc_dog=$!
        fi
        wait "$pc_child" 2>/dev/null
        if [ -n "$pc_dog" ]; then
            kill -TERM -- "-$pc_dog" 2>/dev/null
        fi
    ) </dev/null >/dev/null 2>&1 &
    return 0
}

# _pc_emit <findings-json> — emit the live findings followed by these.
_pc_emit() {
    DRIFT_FINDINGS=$(jq -n -c --argjson a "$PROBE_CACHE_LIVE" --argjson b "$1" '$a + $b' 2>/dev/null) \
        || DRIFT_FINDINGS="$1"
    drift_emit
}

# probe_cache_run <probe-name> <compute-fn> [<live-fn>]
probe_cache_run() {
    local pc_name="$1" pc_fn="$2" pc_live_fn="${3:-}"
    local pc_ttl="${CLAUDE_DRIFT_PROBE_CACHE_TTL:-3600}"
    local pc_budget="${CLAUDE_DRIFT_PROBE_SYNC_BUDGET:-3}"
    local pc_dir="${CLAUDE_DRIFT_PROBE_CACHE_DIR:-${XDG_CACHE_HOME:-${HOME:-/tmp}/.cache}/claude-drift-probes}"
    _pc_is_uint "$pc_budget" || pc_budget=3

    # No cache (TTL 0, a bad TTL, or no usable cache dir): the old synchronous path.
    if ! _pc_is_uint "$pc_ttl" || [ "$pc_ttl" -eq 0 ] || ! mkdir -p "$pc_dir" 2>/dev/null; then
        [ -n "$pc_live_fn" ] && "$pc_live_fn"
        "$pc_fn"
        drift_emit
        return 0
    fi

    local pc_max="${CLAUDE_DRIFT_PROBE_CACHE_MAX_AGE:-}"
    if ! _pc_is_uint "$pc_max" || [ "$pc_max" -le "$pc_ttl" ]; then
        pc_max=$((pc_ttl * 24))
    fi

    # Live checks first: they run every session and may force a refresh.
    PROBE_CACHE_FORCE=0
    PROBE_CACHE_LIVE="[]"
    if [ -n "$pc_live_fn" ]; then
        DRIFT_FINDINGS="[]"
        "$pc_live_fn"
        PROBE_CACHE_LIVE="$DRIFT_FINDINGS"
        DRIFT_FINDINGS="[]"
    fi

    local pc_key pc_file pc_lock pc_cached pc_epoch pc_now pc_tries pc_old
    pc_key=$(printf '%s' "${DRIFT_CWD:-$PWD}" | cksum | awk '{print $1}')
    pc_name=$(printf '%s' "$pc_name" | tr -cd 'a-zA-Z0-9_-')
    pc_file="${pc_dir}/${pc_name}-${pc_key}.json"
    pc_lock="${pc_file%.json}.lock"

    pc_now=$(_pc_now)
    if [ "$PROBE_CACHE_FORCE" != "1" ] && pc_cached=$(_pc_read "$pc_file"); then
        pc_epoch="${pc_cached%% *}"
        if [ $((pc_now - pc_epoch)) -lt "$pc_max" ]; then
            _pc_emit "${pc_cached#* }"
            if [ $((pc_now - pc_epoch)) -ge "$pc_ttl" ] || [ "$pc_epoch" -gt "$pc_now" ]; then
                _pc_spawn "$pc_file" "$pc_lock" "$pc_fn" "$pc_ttl"
            fi
            return 0
        fi
    fi

    # Missing, corrupt, past the max age, or forced: compute in the background
    # and wait up to the budget for a result that differs from what is there now
    # (a cache past the max age or a forced refresh must not be served).
    pc_old=$(_pc_read "$pc_file") || pc_old=""
    _pc_spawn "$pc_file" "$pc_lock" "$pc_fn" "$pc_ttl"
    pc_tries=$((pc_budget * 10))
    while [ "$pc_tries" -gt 0 ]; do
        if pc_cached=$(_pc_read "$pc_file") && [ "$pc_cached" != "$pc_old" ]; then
            _pc_emit "${pc_cached#* }"
            return 0
        fi
        sleep 0.1
        pc_tries=$((pc_tries - 1))
    done
    return 0
}
