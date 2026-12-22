#!/usr/bin/env bash
# test-drift-probe-cache.sh — regression tests for the SessionStart drift-probe
# TTL cache (issue #3822): taskwarrior-drift-probe.sh and config-drift-probe.sh
# hit their 5 s hook timeout, so both now run their compute step through
# hooks/lib/drift-probe-cache.sh, shipped byte-identical in taskwarrior-plugin
# and health-plugin.
#
# Pins, run against BOTH helper copies:
#   P. the two copies are byte-identical
#   1. fresh cache  -> cached findings emitted, compute never runs
#   2. stale cache  -> cached findings emitted at once (compute sleeps 2 s, the
#                      run returns before it), and a background recompute
#                      rewrites the cache
#   3. missing cache, fast compute -> computed within the budget, emitted, cached
#   4. missing cache, slow compute -> returns inside the budget with NO signal
#                      file (never a false "checked, no drift"), and the
#                      background run fills the cache for the next session
#   5. corrupt cache -> treated as missing
#   6. TTL=0        -> no cache file, compute runs every time (old behaviour)
#   7. two sessions on a stale cache start ONE recompute (lock)
#   8. a live step runs every session; its findings join the cached ones and
#      are never cached
#   9. a live step that sets PROBE_CACHE_FORCE bypasses a fresh cache
#  10. a cache past CLAUDE_DRIFT_PROBE_CACHE_MAX_AGE (default 24 x TTL) is
#      treated as missing
#  11. a compute past CLAUDE_DRIFT_PROBE_COMPUTE_TIMEOUT is killed and unlocks
#  12. a run whose lock was reclaimed leaves the new owner's lock in place
#  13. a PROBE_CACHE_RESULT_STALE result is emitted, then recomputed next session
# And against the real probes:
#   T. taskwarrior-drift-probe.sh with a reconcile step that takes 8 s returns
#      inside its 5 s timeout, then serves the background result next session
#  T2. its dead-PID claim check runs every session while the poll is cached
#  T3. a non-empty gh-sync drain forces the poll to re-run in the same session
#   H. config-drift-probe.sh with an analyzer that takes 8 s does the same
#  H2. an analyzer failure is emitted, then recomputed next session
#
# Each case runs in its own cache dir; the real HOME and XDG cache are never used.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../../.." && pwd)"
TW_HELPER="${REPO_ROOT}/plugins/taskwarrior-plugin/hooks/lib/drift-probe-cache.sh"
HP_HELPER="${REPO_ROOT}/plugins/health-plugin/hooks/lib/drift-probe-cache.sh"
PROTO="${REPO_ROOT}/plugins/hooks-plugin/hooks/lib/drift-protocol.sh"
TW_PROBE="${REPO_ROOT}/plugins/taskwarrior-plugin/hooks/taskwarrior-drift-probe.sh"
HP_PROBE="${REPO_ROOT}/plugins/health-plugin/hooks/config-drift-probe.sh"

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

WORK="$(mktemp -d)" || exit 1
[ -n "$WORK" ] && [ -d "$WORK" ] || exit 1
trap 'rm -rf "$WORK"' EXIT
export HOME="$WORK/home"
mkdir -p "$HOME"
unset XDG_CACHE_HOME

# now_ms — portable millisecond clock (BSD date has no %N).
now_ms() {
    if command -v python3 >/dev/null 2>&1; then python3 -c 'import time; print(int(time.time()*1000))'
    elif command -v perl >/dev/null 2>&1; then perl -MTime::HiRes=time -e 'print int(time()*1000)'
    else echo $(($(date +%s) * 1000)); fi
}

# wait_for <seconds> <command...> — poll until the command succeeds.
wait_for() {
    local wf_tries=$(($1 * 10))
    shift
    while [ "$wf_tries" -gt 0 ]; do
        "$@" && return 0
        sleep 0.1
        wf_tries=$((wf_tries - 1))
    done
    return 1
}

cache_has() { # cache_has <dir> <kind>
    jq -e --arg k "$2" '.findings | map(.kind) | index($k)' "$1"/*.json >/dev/null 2>&1
}

# --- P. parity -------------------------------------------------------------------
check "P helper copies are byte-identical" "same" \
    "$(cmp -s "$TW_HELPER" "$HP_HELPER" && echo same || echo differ)"

# --- Driver: a minimal probe around the helper ----------------------------------
DRIVER="$WORK/driver.sh"
cat >"$DRIVER" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
. "$PROTO"
. "$HELPER"
# Indented on purpose: scripts/tests/test-drift-probe-lib-resolution.sh treats
# any hook file with a column-0 `drift_init` line as a probe and runs it.
{ drift_init "cache-test"; }
compute() {
    echo run >>"$COMPUTE_LOG"
    if [ "${COMPUTE_STEAL:-0}" = "1" ]; then
        # Simulate another run reclaiming the lock while this one still runs.
        for l in "$CLAUDE_DRIFT_PROBE_CACHE_DIR"/*.lock; do
            rm -rf "$l"; mkdir "$l"; echo foreign >"$l/epoch"; echo foreign >"$l/owner"
        done
    fi
    sleep "${COMPUTE_SLEEP:-0}"
    [ "${COMPUTE_RESULT_STALE:-0}" = "1" ] && PROBE_CACHE_RESULT_STALE=1
    drift_add_finding warn "${COMPUTE_KIND:-fresh}" "computed" "/x:y"
}
live() {
    echo run >>"$LIVE_LOG"
    [ "${LIVE_FORCE:-0}" = "1" ] && PROBE_CACHE_FORCE=1
    [ -n "${LIVE_KIND:-}" ] && drift_add_finding warn "$LIVE_KIND" "live" "/x:y"
    return 0
}
probe_cache_run "cache-test" compute live
exit 0
SH

# run_driver <helper> <case-dir> -> sets OUT (finding kinds, or
# __NO_SIGNAL_FILE__) and ELAPSED_MS in the calling shell; never call it inside $( ).
run_driver() {
    local rd_dir="$2" rd_start
    rd_start=$(now_ms)
    rm -rf "$rd_dir/sig"
    printf '{"session_id":"s1","cwd":"%s"}' "$rd_dir" \
        | PROTO="$PROTO" HELPER="$1" COMPUTE_LOG="$rd_dir/compute.log" LIVE_LOG="$rd_dir/live.log" \
          CLAUDE_DRIFT_SIGNALS_DIR="$rd_dir/sig" CLAUDE_DRIFT_PROBE_CACHE_DIR="$rd_dir/cache" \
          bash "$DRIVER" >/dev/null 2>&1
    ELAPSED_MS=$(($(now_ms) - rd_start))
    local rd_sig="$rd_dir/sig/s1/cache-test.json"
    if [ -f "$rd_sig" ]; then
        OUT=$(jq -r '[.findings[].kind] | join(" ")' "$rd_sig")
    else
        OUT="__NO_SIGNAL_FILE__"
    fi
}

seed() { # seed <case-dir> <epoch> — one cached finding of kind "cached"
    mkdir -p "$1/cache"
    local sd_key
    sd_key=$(printf '%s' "$1" | cksum | awk '{print $1}')
    jq -n -c --argjson e "$2" '{epoch: $e, findings: [{severity: "warn", kind: "cached", summary: "c", remediation_skill: "/x:y"}]}' \
        >"$1/cache/cache-test-${sd_key}.json"
}

runs() { [ -f "$1/compute.log" ] && wc -l <"$1/compute.log" | tr -d ' ' || echo 0; }
live_runs() { [ -f "$1/live.log" ] && wc -l <"$1/live.log" | tr -d ' ' || echo 0; }

for helper in "$TW_HELPER" "$HP_HELPER"; do
    tag=$(basename "$(dirname "$(dirname "$(dirname "$helper")")")")
    now=$(date +%s)

    # 1. fresh
    d="$WORK/$tag-1"; mkdir -p "$d"; seed "$d" "$now"
    run_driver "$helper" "$d"; out=$OUT
    check "$tag 1 fresh cache is served" "cached" "$out"
    sleep 0.5
    check "$tag 1 compute did not run" "0" "$(runs "$d")"

    # 2. stale
    d="$WORK/$tag-2"; mkdir -p "$d"; seed "$d" $((now - 7200))
    COMPUTE_SLEEP=2 run_driver "$helper" "$d"; out=$OUT
    check "$tag 2 stale cache is served" "cached" "$out"
    check "$tag 2 run did not wait for the recompute" "true" "$([ "$ELAPSED_MS" -lt 1500 ] && echo true || echo false)"
    wait_for 8 cache_has "$d/cache" fresh
    check "$tag 2 background recompute rewrote the cache" "true" \
        "$(cache_has "$d/cache" fresh && echo true || echo false)"
    check "$tag 2 lock released after recompute" "true" \
        "$(wait_for 3 bash -c "! ls -d '$d'/cache/*.lock >/dev/null 2>&1" && echo true || echo false)"

    # 3. missing, fast
    d="$WORK/$tag-3"; mkdir -p "$d"
    run_driver "$helper" "$d"; out=$OUT
    check "$tag 3 missing cache computes within budget" "fresh" "$out"
    check "$tag 3 result is cached" "true" "$(cache_has "$d/cache" fresh && echo true || echo false)"

    # 4. missing, slow
    d="$WORK/$tag-4"; mkdir -p "$d"
    COMPUTE_SLEEP=4 CLAUDE_DRIFT_PROBE_SYNC_BUDGET=1 run_driver "$helper" "$d"; out=$OUT
    check "$tag 4 slow compute leaves no signal file" "__NO_SIGNAL_FILE__" "$out"
    check "$tag 4 run returned inside the budget" "true" "$([ "$ELAPSED_MS" -lt 2000 ] && echo true || echo false)"
    wait_for 8 cache_has "$d/cache" fresh
    run_driver "$helper" "$d"; out=$OUT
    check "$tag 4 next session serves the background result" "fresh" "$out"

    # 5. corrupt
    d="$WORK/$tag-5"; mkdir -p "$d"; seed "$d" "$now"
    printf 'not json\n' >"$d"/cache/*.json
    run_driver "$helper" "$d"; out=$OUT
    check "$tag 5 corrupt cache is recomputed" "fresh" "$out"

    # 6. TTL 0
    d="$WORK/$tag-6"; mkdir -p "$d"
    CLAUDE_DRIFT_PROBE_CACHE_TTL=0 run_driver "$helper" "$d"; out=$OUT
    CLAUDE_DRIFT_PROBE_CACHE_TTL=0 run_driver "$helper" "$d"; out=$OUT
    check "$tag 6 TTL=0 computes every run" "fresh 2" "$out $(runs "$d")"
    check "$tag 6 TTL=0 writes no cache" "false" "$([ -d "$d/cache" ] && echo true || echo false)"

    # 7. lock
    d="$WORK/$tag-7"; mkdir -p "$d"; seed "$d" $((now - 7200))
    COMPUTE_SLEEP=2 run_driver "$helper" "$d"
    COMPUTE_SLEEP=2 run_driver "$helper" "$d"
    wait_for 8 cache_has "$d/cache" fresh
    sleep 0.5
    check "$tag 7 two stale sessions start one recompute" "1" "$(runs "$d")"

    # 8. live checks run every session, outside the cache
    d="$WORK/$tag-8"; mkdir -p "$d"; seed "$d" "$now"
    LIVE_KIND=livek run_driver "$helper" "$d"; out=$OUT
    check "$tag 8 live findings join the cached ones" "livek cached" "$out"
    LIVE_KIND='' run_driver "$helper" "$d"; out=$OUT
    check "$tag 8 a cleared live finding disappears at once" "cached" "$out"
    check "$tag 8 live step ran each session, compute never" "2 0" "$(live_runs "$d") $(runs "$d")"
    check "$tag 8 live findings are not cached" "false" \
        "$(cache_has "$d/cache" livek && echo true || echo false)"
    d="$WORK/$tag-8t"; mkdir -p "$d"
    CLAUDE_DRIFT_PROBE_CACHE_TTL=0 LIVE_KIND=livek run_driver "$helper" "$d"; out=$OUT
    check "$tag 8 TTL=0 runs live and compute" "livek fresh" "$out"

    # 9. a live step that sets PROBE_CACHE_FORCE bypasses a fresh cache
    d="$WORK/$tag-9"; mkdir -p "$d"; seed "$d" "$now"
    LIVE_FORCE=1 run_driver "$helper" "$d"; out=$OUT
    check "$tag 9 forced refresh recomputes despite a fresh cache" "fresh 1" "$out $(runs "$d")"
    d="$WORK/$tag-9s"; mkdir -p "$d"; seed "$d" "$now"
    LIVE_FORCE=1 COMPUTE_SLEEP=4 CLAUDE_DRIFT_PROBE_SYNC_BUDGET=1 run_driver "$helper" "$d"; out=$OUT
    check "$tag 9 slow forced refresh never serves the old result" "__NO_SIGNAL_FILE__" "$out"

    # 10. a cache older than the max age is treated as missing
    d="$WORK/$tag-10"; mkdir -p "$d"; seed "$d" $((now - 1000))
    CLAUDE_DRIFT_PROBE_CACHE_TTL=10 COMPUTE_SLEEP=4 CLAUDE_DRIFT_PROBE_SYNC_BUDGET=1 run_driver "$helper" "$d"; out=$OUT
    check "$tag 10 cache past 24x TTL is not served" "__NO_SIGNAL_FILE__" "$out"
    d="$WORK/$tag-10o"; mkdir -p "$d"; seed "$d" $((now - 1000))
    CLAUDE_DRIFT_PROBE_CACHE_TTL=10 CLAUDE_DRIFT_PROBE_CACHE_MAX_AGE=5000 COMPUTE_SLEEP=2 run_driver "$helper" "$d"; out=$OUT
    check "$tag 10 CLAUDE_DRIFT_PROBE_CACHE_MAX_AGE widens the bound" "cached" "$out"
    wait_for 8 cache_has "$d/cache" fresh

    # 11. a hung compute is killed at the compute timeout and releases the lock
    d="$WORK/$tag-11"; mkdir -p "$d"; seed "$d" $((now - 7200))
    CLAUDE_DRIFT_PROBE_COMPUTE_TIMEOUT=1 COMPUTE_SLEEP=6 run_driver "$helper" "$d"
    check "$tag 11 timed-out compute releases the lock" "true" \
        "$(wait_for 4 bash -c "! ls -d '$d'/cache/*.lock >/dev/null 2>&1" && echo true || echo false)"
    sleep 3
    check "$tag 11 timed-out compute writes nothing" "false" \
        "$(cache_has "$d/cache" fresh && echo true || echo false)"

    # 12. the EXIT trap leaves a lock another run has reclaimed
    d="$WORK/$tag-12"; mkdir -p "$d"; seed "$d" $((now - 7200))
    COMPUTE_STEAL=1 run_driver "$helper" "$d"
    wait_for 8 cache_has "$d/cache" fresh
    sleep 0.5
    check "$tag 12 a reclaimed lock survives the old run's exit" "foreign" \
        "$(cat "$d"/cache/*.lock/epoch 2>/dev/null || echo gone)"

    # 13. a result marked PROBE_CACHE_RESULT_STALE is emitted but recomputed next session
    d="$WORK/$tag-13"; mkdir -p "$d"
    COMPUTE_RESULT_STALE=1 run_driver "$helper" "$d"; out=$OUT
    check "$tag 13 stale-marked result is emitted" "fresh" "$out"
    wait_for 3 bash -c "! ls -d '$d'/cache/*.lock >/dev/null 2>&1"
    COMPUTE_RESULT_STALE=1 run_driver "$helper" "$d"; out=$OUT
    wait_for 4 bash -c "[ \"\$(wc -l <'$d/compute.log')\" -ge 2 ]"
    check "$tag 13 stale-marked result is served and recomputed" "fresh 2" "$out $(runs "$d")"
done

# --- T. taskwarrior-drift-probe.sh ---------------------------------------------------
T="$WORK/tw"
mkdir -p "$T/bin" "$T/proj" "$T/home"
: >"$T/home/.taskrc"
printf '#!/usr/bin/env bash\nexit 0\n' >"$T/bin/task"
printf '#!/usr/bin/env bash\nexit 0\n' >"$T/bin/gh"
cat >"$T/reconcile.sh" <<'SH'
#!/usr/bin/env bash
sleep 8
echo "GH_AVAILABLE=true"
echo "STALE_COUNT=3"
SH
printf '#!/usr/bin/env bash\necho PROJECT=twproj\n' >"$T/resolve.sh"
printf '#!/usr/bin/env bash\necho UDAS_MISSING=0\n' >"$T/udas.sh"
chmod +x "$T/bin/task" "$T/bin/gh" "$T/reconcile.sh" "$T/resolve.sh" "$T/udas.sh"
run_tw() {
    local rt_start
    rt_start=$(now_ms)
    rm -rf "$T/sig"
    printf '{"session_id":"tw1","cwd":"%s"}' "$T/proj" \
        | PATH="$T/bin:$PATH" HOME="$T/home" \
          CLAUDE_DRIFT_SIGNALS_DIR="$T/sig" CLAUDE_DRIFT_PROBE_CACHE_DIR="$T/cache" \
          CLAUDE_TASKWARRIOR_DRIFT_CACHE_DIR="$T/twcache" CLAUDE_TASKWARRIOR_NO_GHSYNC_QUEUE=1 \
          CLAUDE_TASKWARRIOR_DRIFT_NO_STALE_CLAIMS=1 \
          TW_DRIFT_RECONCILE_SCRIPT="$T/reconcile.sh" TW_DRIFT_RESOLVE_SCRIPT="$T/resolve.sh" \
          TW_DRIFT_ENSURE_UDAS="$T/udas.sh" \
          bash "$TW_PROBE" >/dev/null 2>&1
    ELAPSED_MS=$(($(now_ms) - rt_start))
    if [ -f "$T/sig/tw1/taskwarrior-plugin.json" ]; then
        OUT=$(jq -r '[.findings[].kind] | join(" ")' "$T/sig/tw1/taskwarrior-plugin.json")
    else
        OUT="__NO_SIGNAL_FILE__"
    fi
}
run_tw; out=$OUT
check "T slow taskwarrior probe returns inside its 5 s timeout" "true" \
    "$([ "$ELAPSED_MS" -lt 5000 ] && echo true || echo false)"
check "T first session with no cache writes no signal" "__NO_SIGNAL_FILE__" "$out"
wait_for 12 cache_has "$T/cache" stale_linked_tasks
run_tw; out=$OUT
check "T next session serves the background finding" "stale_linked_tasks" "$out"
check "T serving the cache is fast" "true" "$([ "$ELAPSED_MS" -lt 2000 ] && echo true || echo false)"

# T2/T3. The cheap local checks (UDA, gh-sync drain, dead-PID claims) run every
# session outside the cache; only the gh-backed reconcile poll is cached, and a
# non-empty drain forces that poll to re-run in the same session.
T2="$WORK/tw2"
mkdir -p "$T2/proj" "$T2/home"
: >"$T2/home/.taskrc"
cat >"$T2/reconcile.sh" <<'SH'
#!/usr/bin/env bash
echo run >>"$T2_RECONCILE_LOG"
echo "GH_AVAILABLE=true"
echo "STALE_COUNT=${T2_STALE:-0}"
SH
cat >"$T2/claims.sh" <<'SH'
#!/usr/bin/env bash
echo run >>"$T2_CLAIMS_LOG"
echo "STALE_CLAIMS=${T2_CLAIMS:-0}"
SH
cat >"$T2/drain.sh" <<'SH'
#!/usr/bin/env bash
echo "DRAINED=${T2_DRAINED:-0}"
[ "${T2_DRAINED:-0}" -gt 0 ] && rm -f "$CLAUDE_TASKWARRIOR_DRIFT_CACHE_DIR"/*.stale
exit 0
SH
chmod +x "$T2/reconcile.sh" "$T2/claims.sh" "$T2/drain.sh"
run_tw2() {
    rm -rf "$T2/sig"
    printf '{"session_id":"tw2","cwd":"%s"}' "$T2/proj" \
        | PATH="$T/bin:$PATH" HOME="$T2/home" \
          T2_RECONCILE_LOG="$T2/reconcile.log" T2_CLAIMS_LOG="$T2/claims.log" \
          CLAUDE_DRIFT_SIGNALS_DIR="$T2/sig" CLAUDE_DRIFT_PROBE_CACHE_DIR="$T2/cache" \
          CLAUDE_TASKWARRIOR_DRIFT_CACHE_DIR="$T2/twcache" \
          TW_DRIFT_RECONCILE_SCRIPT="$T2/reconcile.sh" TW_DRIFT_RESOLVE_SCRIPT="$T/resolve.sh" \
          TW_DRIFT_ENSURE_UDAS="$T/udas.sh" TW_DRIFT_STALE_CLAIMS_SCRIPT="$T2/claims.sh" \
          TW_DRIFT_DRAIN_SCRIPT="$T2/drain.sh" \
          bash "$TW_PROBE" >/dev/null 2>&1
    if [ -f "$T2/sig/tw2/taskwarrior-plugin.json" ]; then
        OUT=$(jq -r '[.findings[].kind] | sort | join(" ")' "$T2/sig/tw2/taskwarrior-plugin.json")
    else
        OUT="__NO_SIGNAL_FILE__"
    fi
}
lines() { if [ -f "$1" ]; then wc -l <"$1" | tr -d ' '; else echo 0; fi; }
T2_STALE=2 run_tw2; out=$OUT
check "T2 first session computes the poll within budget" "stale_linked_tasks" "$out"
T2_STALE=2 T2_CLAIMS=1 run_tw2; out=$OUT
check "T2 a new dead claim surfaces while the poll is cached" "stale_claims stale_linked_tasks" "$out"
T2_STALE=2 T2_CLAIMS=0 run_tw2; out=$OUT
check "T2 a released claim clears while the poll is cached" "stale_linked_tasks" "$out"
check "T2 claims ran every session, the poll once" "3 1" \
    "$(lines "$T2/claims.log") $(lines "$T2/reconcile.log")"
T2_STALE=0 run_tw2; out=$OUT
check "T2 without a drain the cached poll is still served" "stale_linked_tasks" "$out"
T2_STALE=0 T2_DRAINED=1 run_tw2; out=$OUT
check "T3 a drained queue forces the poll in the same session" "" "$out"
check "T3 the forced poll ran" "2" "$(lines "$T2/reconcile.log")"

# --- H. config-drift-probe.sh -------------------------------------------------------
H="$WORK/hp"
mkdir -p "$H/health-plugin/hooks/lib" "$H/health-plugin/scripts" "$H/hooks-plugin/hooks/lib" "$H/cwd"
cp "$HP_PROBE" "$H/health-plugin/hooks/config-drift-probe.sh"
cp "$HP_HELPER" "$H/health-plugin/hooks/lib/drift-probe-cache.sh"
cp "$PROTO" "$H/hooks-plugin/hooks/lib/drift-protocol.sh"
cat >"$H/health-plugin/scripts/config-drift.py" <<'PY'
import json, time
time.sleep(8)
print(json.dumps({"findings": [{"severity": "warn", "kind": "review_staleness", "summary": "s"}]}))
PY
run_hp() {
    local rh_start
    rh_start=$(now_ms)
    rm -rf "$H/sig"
    printf '{"session_id":"hp1","cwd":"%s"}' "$H/cwd" \
        | H2_LOG="${H2_LOG:-/dev/null}" CLAUDE_DRIFT_SIGNALS_DIR="$H/sig" CLAUDE_DRIFT_PROBE_CACHE_DIR="$H/cache" \
          bash "$H/health-plugin/hooks/config-drift-probe.sh" >/dev/null 2>&1
    ELAPSED_MS=$(($(now_ms) - rh_start))
    if [ -f "$H/sig/hp1/config-drift.json" ]; then
        OUT=$(jq -r '[.findings[].kind] | join(" ")' "$H/sig/hp1/config-drift.json")
    else
        OUT="__NO_SIGNAL_FILE__"
    fi
}
if command -v python3 >/dev/null 2>&1; then
    run_hp; out=$OUT
    check "H slow config probe returns inside its 5 s timeout" "true" \
        "$([ "$ELAPSED_MS" -lt 5000 ] && echo true || echo false)"
    check "H first session with no cache writes no signal" "__NO_SIGNAL_FILE__" "$out"
    wait_for 12 cache_has "$H/cache" review_staleness
    run_hp; out=$OUT
    check "H next session serves the background finding" "review_staleness" "$out"
    # H2. an analyzer failure is emitted but cached as already stale, so the next
    # session serves it once and recomputes instead of repeating it for a full TTL.
    cat >"$H/health-plugin/scripts/config-drift.py" <<'PY'
import os, sys
open(os.environ["H2_LOG"], "a").write("run\n")
sys.stderr.write("ModuleNotFoundError: No module named 'lib'\n")
sys.exit(1)
PY
    rm -rf "$H/cache"
    H2_LOG="$H/h2.log" run_hp; out=$OUT
    check "H2 analyzer failure is reported" "analyzer_failed" "$out"
    wait_for 3 bash -c "! ls -d '$H'/cache/*.lock >/dev/null 2>&1"
    H2_LOG="$H/h2.log" run_hp; out=$OUT
    wait_for 4 bash -c "[ \"\$(wc -l <'$H/h2.log')\" -ge 2 ]"
    check "H2 next session recomputes after an analyzer failure" "analyzer_failed 2" \
        "$out $(wc -l <"$H/h2.log" | tr -d ' ')"
else
    echo "note: python3 missing, skipping H" >&2
fi

echo "=== TEST DRIFT PROBE CACHE ==="
echo "PASSED=${pass}"
echo "FAILED=${fail}"
if [ "$fail" -eq 0 ]; then echo "STATUS=OK"; else echo "STATUS=ERROR"; fi
echo "=== END TEST DRIFT PROBE CACHE ==="
[ "$fail" -eq 0 ]
