#!/usr/bin/env bash
# blueprint-drift-probe.sh — SessionStart probe for blueprint-plugin drift.
#
# Checks (when docs/blueprint/manifest.json is present):
#   1. manifest.format_version vs the plugin's current format version
#      (CURRENT_FORMAT_VERSION below)
#   2. generated.rules{filename}.content_hash vs current hash of the file on disk
#   3. docs/blueprint/feature_tracker.json `last_updated` vs TODO.md mtime
#
# Emits findings to the shared drift-signal directory via drift-protocol.sh.
# No-ops silently when manifest.json is absent.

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

drift_init "blueprint-plugin"
drift_no_op_if_missing "docs/blueprint/manifest.json"

CURRENT_FORMAT_VERSION="3.5.0"
MANIFEST="${DRIFT_CWD}/docs/blueprint/manifest.json"

# ---- check 1: format_version drift ----
manifest_version=$(jq -r '.format_version // empty' "$MANIFEST" 2>/dev/null || echo "")
if [ -n "$manifest_version" ] && [ "$manifest_version" != "$CURRENT_FORMAT_VERSION" ]; then
    # Lexical compare is enough for "differs"; we don't try to order versions.
    # The 3.5.0 upgrade reconciles id_registry once; say what that removes (#3951).
    prune_note=""
    prunes=$(bash "${SCRIPT_DIR}/../scripts/blueprint-autorun.sh" \
        --registry-reconcile --check --project-dir "$DRIFT_CWD" 2>/dev/null \
        | sed -n 's/^[[:space:]]*- ACTION=prune ID=\([^ ]*\).*/\1/p')
    if [ -n "$prunes" ]; then
        prune_count=$(printf '%s\n' "$prunes" | wc -l | tr -d ' ')
        prune_ids=$(printf '%s\n' "$prunes" | head -n 5 | paste -sd ' ' -)
        [ "$prune_count" -gt 5 ] && prune_ids="${prune_ids} ..."
        prune_note="; the upgrade removes ${prune_count} id_registry entry(ies) whose document no longer carries the id: ${prune_ids}"
    fi
    drift_add_finding warn \
        format_version_drift \
        "manifest format_version ${manifest_version} != plugin ${CURRENT_FORMAT_VERSION}${prune_note}" \
        "/blueprint:upgrade"
fi

# ---- check 2: generated rule content_hash drift ----
# generated.rules is an OBJECT map, filename -> generatedRecord, per
# plugins/blueprint-plugin/schemas/manifest.schema.json — NOT an array. Iterating it as
# an array (`(.generated.rules // [])[]`) yields nothing on every real manifest,
# so this check silently passed over every registered rule (issue #2331).
#
# The key is a bare filename relative to structure.generated_rules_path,
# INCLUDING the .md extension, so the file is "$RULES_DIR/$key" — never
# "$RULES_DIR/$key.md". A record may also carry an explicit `path` (relative to
# the repo root) from an older migration; prefer it when present.
if command -v shasum >/dev/null 2>&1; then
    rules_dir=$(jq -r '.structure.generated_rules_path // ".claude/rules/"' "$MANIFEST" 2>/dev/null)
    [ -n "$rules_dir" ] && [ "$rules_dir" != "null" ] || rules_dir=".claude/rules/"
    rules_dir="${rules_dir%/}"

    drifted_count=0
    while IFS=$'\t' read -r rule_path rule_hash; do
        [ -z "$rule_path" ] && continue
        [ -z "$rule_hash" ] && continue
        case "$rule_path" in
            /*) full="$rule_path" ;;
            *)  full="${DRIFT_CWD}/${rule_path}" ;;
        esac
        [ -f "$full" ] || continue
        current=$(shasum -a 256 "$full" 2>/dev/null | awk '{print $1}')
        [ -z "$current" ] && continue
        if [ "$current" != "$rule_hash" ]; then
            drifted_count=$((drifted_count + 1))
        fi
    done < <(
        jq -r --arg dir "$rules_dir" '
            (.generated.rules // {})
            | to_entries[]
            | select((.value.content_hash // "") != "")
            | [(.value.path // ($dir + "/" + .key)), .value.content_hash]
            | @tsv
        ' "$MANIFEST" 2>/dev/null
    )
    if [ "$drifted_count" -gt 0 ]; then
        drift_add_finding warn \
            generated_rules_drift \
            "${drifted_count} generated rule file(s) drifted from manifest hash" \
            "/blueprint:sync"
    fi
fi

# ---- check 3: feature_tracker last_updated vs TODO.md mtime ----
TRACKER="${DRIFT_CWD}/docs/blueprint/feature_tracker.json"
TODO="${DRIFT_CWD}/TODO.md"
if [ -f "$TRACKER" ] && [ -f "$TODO" ]; then
    tracker_iso=$(jq -r '.last_updated // empty' "$TRACKER" 2>/dev/null || echo "")
    if [ -n "$tracker_iso" ]; then
        # Convert tracker timestamp + TODO mtime to epoch seconds (portable).
        tracker_epoch=""
        if date -j -f "%Y-%m-%dT%H:%M:%SZ" "$tracker_iso" "+%s" >/dev/null 2>&1; then
            tracker_epoch=$(date -j -f "%Y-%m-%dT%H:%M:%SZ" "$tracker_iso" "+%s" 2>/dev/null)
        elif date -j -f "%Y-%m-%d" "${tracker_iso%%T*}" "+%s" >/dev/null 2>&1; then
            tracker_epoch=$(date -j -f "%Y-%m-%d" "${tracker_iso%%T*}" "+%s" 2>/dev/null)
        elif date -d "$tracker_iso" "+%s" >/dev/null 2>&1; then
            tracker_epoch=$(date -d "$tracker_iso" "+%s" 2>/dev/null)
        fi
        # GNU form first: on GNU, `stat -f %m` succeeds but prints the MOUNT
        # POINT (non-numeric); BSD lacks -c and falls through to -f %m (mtime).
        todo_epoch=$(stat -c %Y "$TODO" 2>/dev/null || stat -f %m "$TODO" 2>/dev/null || echo "")
        case "$todo_epoch" in
            *[!0-9]*) todo_epoch="" ;;
        esac
        if [ -n "$tracker_epoch" ] && [ -n "$todo_epoch" ] && [ "$todo_epoch" -gt "$tracker_epoch" ]; then
            drift_add_finding warn \
                feature_tracker_stale \
                "TODO.md modified after feature_tracker last_updated (${tracker_iso})" \
                "/blueprint:feature-tracker-sync"
        fi
    fi
fi

drift_emit
exit 0
