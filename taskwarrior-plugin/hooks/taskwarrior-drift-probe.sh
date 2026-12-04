#!/usr/bin/env bash
# taskwarrior-drift-probe.sh — SessionStart probe for taskwarrior-plugin drift.
#
# Surfaces three kinds of drift at session start (via the shared drift-aggregator
# nudge) so they no longer accumulate silently until a manual sweep:
#
#   1. udas_missing       — the plugin's custom UDAs (bpid, bpdoc, bpms, ghid,
#                           ghpr, agent, pid, host, branch, worktree) are not
#                           declared in ~/.taskrc, so `task add` silently drops
#                           the field. Single-sourced from scripts/ensure-udas.sh
#                           in --check mode (never mutates ~/.taskrc here).
#   2. stale_linked_tasks — pending tasks whose linked GitHub issue/PR has closed
#                           or merged. Classified by the SAME deterministic
#                           reconcile.sh that /taskwarrior:task-reconcile uses, in
#                           DRY-RUN mode, debounced behind a per-project TTL cache
#                           (forge state is a poll, not a local event).
#   3. stale_claims       — +ACTIVE claims whose claiming process is dead ON THIS
#                           host. Classified by scripts/release-stale-claims.sh in
#                           DRY-RUN mode. A dead PID is a LOCAL event (`kill -0`),
#                           so this needs no network poll and no TTL debounce.
#
# No-ops when ~/.taskrc is absent OR the task binary is missing. The stale-linked
# check additionally requires an authenticated `gh`; all checks are read-only and
# mutate no tasks. Opt out of the gh poll with CLAUDE_TASKWARRIOR_DRIFT_NO_RECONCILE=1
# and the dead-PID check with CLAUDE_TASKWARRIOR_DRIFT_NO_STALE_CLAIMS=1.
#
# Only the gh-backed reconcile poll (check 2) sits behind the whole-probe TTL
# cache with background recompute (hooks/lib/drift-probe-cache.sh, issue
# #3822): the hook emits its last result at once and refreshes it after the
# hook has returned, so it stays inside its 5 s timeout. The cheap local checks
# (UDA check, gh-sync queue drain, dead-PID claims) run in tw_live on every
# session, outside that cache. See tw_live and tw_compute below for the knobs.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# >>> drift-protocol resolver >>>
# Keep this block byte-identical in every drift probe;
# scripts/tests/test-drift-probe-lib-resolution.sh enforces it.
# hooks-plugin ships the library. Layouts searched, in order:
#   flat    <root>/<plugin>/hooks          -> <root>/hooks-plugin/hooks/lib
#           (a claude-plugins checkout, --plugin-dir)
#   cache   <mkt>/<plugin>/<version>/hooks -> <mkt>/hooks-plugin/<version>/hooks/lib
#           (marketplace installs; old versions stay cached, highest wins)
#   legacy  ~/.claude/plugins/hooks-plugin/hooks/lib
# Before the cache layout was searched, every installed probe found nothing
# here and exited silently.
PROTO_LIB=""
for _dp_base in \
    "${SCRIPT_DIR}/../.." \
    "${CLAUDE_PLUGIN_ROOT:+${CLAUDE_PLUGIN_ROOT}/..}" \
    "${SCRIPT_DIR}/../../.." \
    "${CLAUDE_PLUGIN_ROOT:+${CLAUDE_PLUGIN_ROOT}/../..}" \
    "$HOME/.claude/plugins"; do
    if [ -z "$_dp_base" ] || [ ! -d "$_dp_base/hooks-plugin" ]; then
        continue
    fi
    if [ -f "$_dp_base/hooks-plugin/hooks/lib/drift-protocol.sh" ]; then
        PROTO_LIB="$_dp_base/hooks-plugin/hooks/lib/drift-protocol.sh"
        break
    fi
    _dp_ver=$(
        for _dp_lib in "$_dp_base"/hooks-plugin/*/hooks/lib/drift-protocol.sh; do
            if [ -f "$_dp_lib" ]; then
                _dp_lib="${_dp_lib#"$_dp_base"/hooks-plugin/}"
                printf '%s\n' "${_dp_lib%%/*}"
            fi
        done | sort -V | tail -n 1
    ) || _dp_ver=""
    if [ -n "$_dp_ver" ]; then
        PROTO_LIB="$_dp_base/hooks-plugin/$_dp_ver/hooks/lib/drift-protocol.sh"
        break
    fi
done
unset _dp_base _dp_ver _dp_lib
if [ -z "$PROTO_LIB" ]; then
    exit 0
fi
# shellcheck source=../../hooks-plugin/hooks/lib/drift-protocol.sh
# shellcheck disable=SC1091  # PROTO_LIB resolves at runtime via the search above
. "$PROTO_LIB"
# <<< drift-protocol resolver <<<

drift_init "taskwarrior-plugin"

# No-op if user doesn't use taskwarrior.
TASKRC="${HOME}/.taskrc"
if [ ! -f "$TASKRC" ]; then
    drift_emit
    exit 0
fi
if ! command -v task >/dev/null 2>&1; then
    drift_emit
    exit 0
fi

# --- Live step: cheap local checks, every session (issue #3822) --------------
# tw_live runs in-process on every session start, before the cache is read, and
# its findings are never cached: the UDA check, the gh-sync queue drain and the
# dead-PID claim check are local and cheap. When the drain empties a non-empty
# queue it sets PROBE_CACHE_FORCE=1, so this session re-runs the reconcile poll
# instead of serving the cached result the drain just made stale.
tw_live() {
    # Single-source the required-UDA list: ask the shared ensure-udas.sh script
    # (which task-add / task-claim also use) what is missing, in --check mode so it
    # never mutates ~/.taskrc from a SessionStart probe.
    ENSURE_UDAS="${TW_DRIFT_ENSURE_UDAS:-${SCRIPT_DIR}/../scripts/ensure-udas.sh}"
    if [ -f "$ENSURE_UDAS" ]; then
        uda_report=$(bash "$ENSURE_UDAS" --check 2>/dev/null || true)
        missing_count=$(printf '%s\n' "$uda_report" | grep -m1 '^UDAS_MISSING=' | cut -d= -f2)
        missing_count="${missing_count:-0}"
        if [ "$missing_count" -gt 0 ] 2>/dev/null; then
            list=$(printf '%s\n' "$uda_report" | grep -m1 '^MISSING_NAMES=' | cut -d= -f2)
            drift_add_finding warn \
                udas_missing \
                "${missing_count} UDA(s) missing from ~/.taskrc: ${list}" \
                "/taskwarrior:task-add"
        fi
    fi

    # --- Drain the on-exit GitHub-sync queue -------------------------------------
    # The on-exit-taskwarrior-plugin native hook (issue #1810) queues the UUIDs of
    # tasks whose GitHub linkage changed. Drain it BEFORE the stale-check so a
    # busted drift cache forces the affected projects to re-poll in THIS run rather
    # than waiting out the TTL: the drain removes the per-project `.stale` files
    # tw_compute reads, and DRAINED>0 sets PROBE_CACHE_FORCE so the whole-probe
    # cache is bypassed too. The drain does no network I/O (it only resolves
    # UUIDs→projects via one batched `task export` and invalidates the matching
    # cache files), so it is cheap to run every session start. Fails open.
    DRAIN_SH="${TW_DRIFT_DRAIN_SCRIPT:-${SCRIPT_DIR}/../scripts/drain-ghsync-queue.sh}"
    if [ "${CLAUDE_TASKWARRIOR_NO_GHSYNC_QUEUE:-0}" != "1" ] && [ -f "$DRAIN_SH" ]; then
        drain_out=$(bash "$DRAIN_SH" 2>/dev/null || true)
        drained=$(grep -m1 '^DRAINED=' <<<"$drain_out" | cut -d= -f2-)
        case "$drained" in '' | *[!0-9]*) drained=0 ;; esac
        if [ "$drained" -gt 0 ]; then
            # shellcheck disable=SC2034  # read by probe_cache_run (drift-probe-cache.sh)
            PROBE_CACHE_FORCE=1
        fi
    fi

    # --- Stale (dead-PID) claim drift --------------------------------------------
    # Surface +ACTIVE claims whose claiming process is dead ON THIS HOST, so an
    # abandoned claim (crashed/exited agent) does not linger and pollute
    # /git:coworker-check and task-coordinate's "in flight" view.
    #
    # Unlike the linked-task check, a dead PID is a LOCAL event (`kill -0`), so
    # no network poll and no TTL debounce are needed — the check is cheap and runs
    # every session (see .claude/rules/drift-detection-triggering.md: local event ⇒
    # event/hook, no poll). release-stale-claims.sh is run in DRY-RUN (no --apply), so
    # nothing is mutated here; the finding points at the script to actually drain them.
    # Opt out with CLAUDE_TASKWARRIOR_DRIFT_NO_STALE_CLAIMS=1.
    STALE_CLAIMS_SH="${TW_DRIFT_STALE_CLAIMS_SCRIPT:-${SCRIPT_DIR}/../scripts/release-stale-claims.sh}"
    if [ "${CLAUDE_TASKWARRIOR_DRIFT_NO_STALE_CLAIMS:-0}" != "1" ] \
        && [ -f "$STALE_CLAIMS_SH" ] \
        && command -v jq >/dev/null 2>&1; then
        sc_out=$(bash "$STALE_CLAIMS_SH" 2>/dev/null || true)
        stale_claims=$(printf '%s\n' "$sc_out" | grep -m1 '^STALE_CLAIMS=' | cut -d= -f2-)
        case "$stale_claims" in ''|*[!0-9]*) stale_claims=0 ;; esac
        if [ "$stale_claims" -gt 0 ] 2>/dev/null; then
            drift_add_finding warn \
                stale_claims \
                "${stale_claims} +ACTIVE claim(s) on this host whose claiming process is gone — run scripts/release-stale-claims.sh --apply to drain them" \
                "/taskwarrior:task-status"
        fi
    fi
}

# --- Compute step: the gh-backed reconcile poll, cached (issue #3822) ---------
# hooks/lib/drift-probe-cache.sh serves tw_compute's last result at once and
# recomputes it in the background when it is older than
# CLAUDE_DRIFT_PROBE_CACHE_TTL (default 3600 s), so a slow `gh` call no longer
# runs into the 5 s hook timeout. CLAUDE_DRIFT_PROBE_CACHE_TTL=0 restores the
# synchronous run. The compute step adds findings and returns; it never emits
# or exits.
tw_compute() {
    # --- Stale linked-task drift -------------------------------------------------
    # Surface tasks whose linked GitHub issue/PR has closed or merged, so the queue
    # does not silently accumulate stale trackers between manual reconcile sweeps.
    #
    # The classification is the SAME deterministic computation /taskwarrior:task-reconcile
    # uses — we call its bundled reconcile.sh in DRY-RUN mode (mutates nothing) and
    # read STALE_COUNT. Forge state is not observable as a local event, so this is a
    # poll; to keep SessionStart fast we debounce it behind a per-project TTL cache so
    # the `gh` round-trips run at most once per interval per project.
    #
    # Opt out entirely with CLAUDE_TASKWARRIOR_DRIFT_NO_RECONCILE=1 (tw_live
    # still runs). Tune the poll interval with CLAUDE_TASKWARRIOR_DRIFT_STALE_TTL
    # (seconds, default 14400 = 4h) and the inspected-task cap with
    # CLAUDE_TASKWARRIOR_DRIFT_STALE_LIMIT (default 50; the count is a floor when the
    # queue carries more linked tasks than the cap).
    stale_ttl="${CLAUDE_TASKWARRIOR_DRIFT_STALE_TTL:-14400}"
    stale_limit="${CLAUDE_TASKWARRIOR_DRIFT_STALE_LIMIT:-50}"
    RECONCILE_SH="${TW_DRIFT_RECONCILE_SCRIPT:-${SCRIPT_DIR}/../skills/task-reconcile/scripts/reconcile.sh}"
    RESOLVE_SH="${TW_DRIFT_RESOLVE_SCRIPT:-${SCRIPT_DIR}/../scripts/resolve-project.sh}"
    cache_dir="${CLAUDE_TASKWARRIOR_DRIFT_CACHE_DIR:-${TMPDIR:-/tmp}/claude-taskwarrior-drift}"

    probe_dir="${DRIFT_CWD:-$PWD}"

    cache_get() { # cache_get <file> <KEY>
        [ -f "$1" ] || return 0
        grep -m1 "^$2=" "$1" 2>/dev/null | cut -d= -f2-
    }

    if [ "${CLAUDE_TASKWARRIOR_DRIFT_NO_RECONCILE:-0}" != "1" ] \
        && [ "$stale_ttl" != "0" ] \
        && [ -f "$RECONCILE_SH" ] \
        && command -v gh >/dev/null 2>&1 \
        && gh auth status >/dev/null 2>&1; then

        # Resolve the current repo's project so the poll is scoped (cost + parity
        # with the rest of the plugin), matching what `/taskwarrior:task-reconcile`
        # does by default: both pass --remote-fallback (read-only callers, #3907),
        # so a worktree checkout whose basename has no tasks resolves to the
        # origin remote's repo name.
        proj=""
        if [ -f "$RESOLVE_SH" ]; then
            proj=$(bash "$RESOLVE_SH" --project-dir "$probe_dir" --remote-fallback 2>/dev/null \
                | grep -m1 '^PROJECT=' | cut -d= -f2- || true)
        fi

        proj_key=$(printf '%s' "${proj:-_all}" | tr -cd 'a-zA-Z0-9_-')
        [ -n "$proj_key" ] || proj_key="_all"
        cache_file="${cache_dir}/${proj_key}.stale"

        now=$(date +%s 2>/dev/null || echo 0)
        cached_epoch=$(cache_get "$cache_file" EPOCH)
        cached_epoch="${cached_epoch:-0}"
        case "$cached_epoch" in ''|*[!0-9]*) cached_epoch=0 ;; esac

        stale=""
        if [ "$now" -gt 0 ] && [ "$cached_epoch" -gt 0 ] \
            && [ "$((now - cached_epoch))" -lt "$stale_ttl" ] 2>/dev/null; then
            # Fresh cache → reuse the cached count, no network.
            stale=$(cache_get "$cache_file" STALE)
        else
            # Stale/missing cache → claim the debounce window first (with the
            # previously-known count, so a killed poll degrades to "no change" rather
            # than re-polling every session), then run the dry-run classification.
            prev_stale=$(cache_get "$cache_file" STALE)
            prev_stale="${prev_stale:-0}"
            mkdir -p "$cache_dir" 2>/dev/null || true
            printf 'EPOCH=%s\nSTALE=%s\n' "$now" "$prev_stale" > "$cache_file" 2>/dev/null || true

            rc_out=$(bash "$RECONCILE_SH" ${proj:+--project="$proj"} \
                --project-dir "$probe_dir" --limit "$stale_limit" 2>/dev/null || true)
            gh_avail=$(printf '%s\n' "$rc_out" | grep -m1 '^GH_AVAILABLE=' | cut -d= -f2-)
            if [ "$gh_avail" = "true" ]; then
                # STALE_COUNT counts UDA-backed verdicts only: a text-ref-only task
                # is verdict=review in REVIEW_COUNT, so it never drives this line (#3126).
                stale=$(printf '%s\n' "$rc_out" | grep -m1 '^STALE_COUNT=' | cut -d= -f2-)
                stale="${stale:-0}"
                printf 'EPOCH=%s\nSTALE=%s\n' "$now" "$stale" > "$cache_file" 2>/dev/null || true
            else
                # Could not determine upstream state; leave the claim so we don't
                # re-poll this session, and surface nothing (never warn on uncertainty).
                stale=""
            fi
        fi

        case "$stale" in ''|*[!0-9]*) stale="" ;; esac
        if [ -n "$stale" ] && [ "$stale" -gt 0 ] 2>/dev/null; then
            scope_label="${proj:+ in project ${proj}}"
            drift_add_finding warn \
                stale_linked_tasks \
                "${stale} linked task(s)${scope_label} mirror a closed/merged GitHub issue or PR — reconcile to retire them" \
                "/taskwarrior:task-reconcile"
        fi
    fi
}

PROBE_CACHE="${SCRIPT_DIR}/lib/drift-probe-cache.sh"
if [ -f "$PROBE_CACHE" ]; then
    # shellcheck source=lib/drift-probe-cache.sh
    # shellcheck disable=SC1091  # path resolves at runtime from SCRIPT_DIR
    . "$PROBE_CACHE"
    probe_cache_run "taskwarrior-drift" tw_compute tw_live
else
    tw_live
    tw_compute
    drift_emit
fi
exit 0
