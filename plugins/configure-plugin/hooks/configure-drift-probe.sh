#!/usr/bin/env bash
# configure-drift-probe.sh — SessionStart probe for configure-plugin drift.
#
# Checks (when .project-standards.yaml is present):
#   1. last_configured > 90 days ago
#   2. any component under `checked:` last checked > 90 days ago, or no date
#      tracked at all (neither last_configured nor `checked:`)
#   3. declared project_type vs detected stack (pyproject.toml / package.json /
#      Cargo.toml / go.mod)
#   4. project-scoped plugins: .claude/settings.json missing or without
#      enabledPlugins, or a stack the repo-baseline policy detects whose
#      plugins are absent from it (an explicit `false` is an opt-out, not drift)
#
# Emits findings via the shared drift-protocol library; it never edits a file.
# No-op when .project-standards.yaml is absent. Stale threshold in days:
# CONFIGURE_DRIFT_STALE_DAYS (default 90).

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

drift_init "configure-plugin"
drift_no_op_if_missing ".project-standards.yaml"

STANDARDS="${DRIFT_CWD}/.project-standards.yaml"
POLICY="${SCRIPT_DIR}/../policy/repo-baseline.json"
STALE_DAYS="${CONFIGURE_DRIFT_STALE_DAYS:-90}"
case "$STALE_DAYS" in ''|*[!0-9]*) STALE_DAYS=90 ;; esac
NOW_EPOCH=$(date +%s)

# date_to_epoch <YYYY-MM-DD[Thh:mm:ss…]> — midnight epoch on BSD and GNU date,
# empty when unparseable. The time is pinned so BSD does not fill in "now".
date_to_epoch() {
    local d="${1%%T*}"
    if date -j -f "%Y-%m-%d %H:%M:%S" "$d 00:00:00" "+%s" 2>/dev/null; then
        return 0
    fi
    date -d "$d 00:00:00" "+%s" 2>/dev/null || true
}

# age_days <date> — whole days since <date>, empty when unparseable.
age_days() {
    local e
    e=$(date_to_epoch "$1")
    [ -n "$e" ] && printf '%s' $(( (NOW_EPOCH - e) / 86400 ))
}

strip_value() {
    sed 's/^[^:]*:[[:space:]]*//; s/[[:space:]]*#.*$//' | tr -d "\"'\r"
}

# ---- check 1: last_configured ----
last_configured=$(grep -m1 '^last_configured:' "$STANDARDS" 2>/dev/null | strip_value || true)
if [ -n "$last_configured" ]; then
    lc_age=$(age_days "$last_configured")
    if [ -n "$lc_age" ] && [ "$lc_age" -gt "$STALE_DAYS" ]; then
        drift_add_finding warn \
            last_configured_stale \
            ".project-standards.yaml last_configured ${lc_age} days ago (>${STALE_DAYS})" \
            "/configure:status"
    fi
fi

# ---- check 2: per-component `checked:` dates ----
# Flat block: `checked:` then two-space-indented `<component>: "<date>"` lines.
checked_lines=$(
    awk '/^checked:[[:space:]]*$/ {on=1; next}
         on && /^[^[:space:]#]/ {on=0}
         on && /^  [A-Za-z0-9_.-]+:/ {print}' "$STANDARDS" 2>/dev/null || true
)
stale_components=""
stale_count=0
while IFS= read -r line; do
    [ -z "$line" ] && continue
    comp=$(printf '%s' "$line" | sed 's/^[[:space:]]*//; s/:.*$//')
    comp_date=$(printf '%s' "$line" | strip_value)
    comp_age=$(age_days "$comp_date")
    if [ -n "$comp_age" ] && [ "$comp_age" -gt "$STALE_DAYS" ]; then
        stale_count=$((stale_count + 1))
        stale_components="${stale_components:+${stale_components}, }${comp} (${comp_age}d)"
    fi
done <<< "$checked_lines"
if [ "$stale_count" -gt 0 ]; then
    drift_add_finding warn \
        components_stale \
        "${stale_count} configure component(s) last checked >${STALE_DAYS} days ago: ${stale_components}" \
        "/configure:all --check-only"
fi
if [ -z "$last_configured" ] && [ -z "$checked_lines" ]; then
    drift_add_finding info \
        standards_undated \
        ".project-standards.yaml records no dates, so staleness cannot be judged" \
        "/configure:all --check-only"
fi

# ---- check 3: declared project_type vs detected stack ----
declared_type=$(grep -m1 '^project_type:' "$STANDARDS" 2>/dev/null | strip_value || true)
if [ -n "$declared_type" ]; then
    declared_lc=$(printf '%s' "$declared_type" | tr '[:upper:]' '[:lower:]')

    # A repo can hold several stacks (a TypeScript app with a Python helper), and
    # declaring any one of them is right, so collect every match.
    detected=""
    accepted=""
    if [ -f "${DRIFT_CWD}/pyproject.toml" ] || [ -f "${DRIFT_CWD}/requirements.txt" ]; then
        detected="python"; accepted="python"
    fi
    if [ -f "${DRIFT_CWD}/package.json" ]; then
        # "node" is the pre-#3830 name; typescript and frontend are its successors.
        detected="${detected:+${detected}, }node"; accepted="${accepted} node typescript frontend"
    fi
    if [ -f "${DRIFT_CWD}/Cargo.toml" ]; then
        detected="${detected:+${detected}, }rust"; accepted="${accepted} rust"
    fi
    if [ -f "${DRIFT_CWD}/go.mod" ]; then
        detected="${detected:+${detected}, }go"; accepted="${accepted} go"
    fi
    # Infrastructure repos often carry a package.json or pyproject.toml for tooling.
    if [ -d "${DRIFT_CWD}/terraform" ] || [ -d "${DRIFT_CWD}/helm" ] \
        || [ -d "${DRIFT_CWD}/argocd" ] || compgen -G "${DRIFT_CWD}/*.tf" >/dev/null 2>&1; then
        accepted="${accepted} infrastructure"
    fi

    if [ -n "$detected" ]; then
        type_ok=false
        for t in $accepted; do
            # Substring match keeps compound declarations like "python+node" quiet.
            case "$declared_lc" in *"$t"*) type_ok=true ;; esac
        done
        if [ "$type_ok" = false ]; then
            drift_add_finding warn \
                project_type_drift \
                "declared project_type='${declared_type}' but detected stack '${detected}'" \
                "/configure:status"
        fi
    fi
fi

# ---- check 4: project-scoped plugins vs the repo-baseline policy ----
PROJECT_SETTINGS="${DRIFT_CWD}/.claude/settings.json"
if [ ! -f "$PROJECT_SETTINGS" ] \
    || ! jq -e '(.enabledPlugins // {}) | length > 0' "$PROJECT_SETTINGS" >/dev/null 2>&1; then
    drift_add_finding warn \
        project_plugins_unconfigured \
        "no enabledPlugins in .claude/settings.json; project plugins follow whatever is enabled globally" \
        "/configure:claude-plugins"
elif [ -f "$POLICY" ]; then
    # Plugins of every policy stack whose detect matches the repo root.
    wanted=""
    # Fields joined by \x1f: a tab is IFS whitespace, so `read` would merge an
    # empty field (a stack with no globs) into its neighbour.
    while IFS=$'\x1f' read -r det_files det_globs det_cargo det_plugins; do
        matched=false
        for f in $det_files; do
            [ -e "${DRIFT_CWD}/${f}" ] && matched=true
        done
        for g in $det_globs; do
            if compgen -G "${DRIFT_CWD}/${g}" >/dev/null 2>&1; then
                matched=true
            fi
        done
        if [ "$matched" = true ] && [ -n "$det_cargo" ]; then
            grep -Eq "^[[:space:]]*${det_cargo}[[:space:]]*[.=]" "${DRIFT_CWD}/Cargo.toml" 2>/dev/null \
                || matched=false
        fi
        [ "$matched" = true ] && wanted="${wanted} ${det_plugins}"
    done < <(
        jq -r '.stacks[]
            | [ ((.detect.files // []) | join(" ")),
                ((.detect.globs // []) | join(" ")),
                (.detect.cargoDependency // ""),
                ((.plugins // []) | join(" ")) ]
            | join("\u001f")' "$POLICY" 2>/dev/null || true
    )
    missing=""
    missing_count=0
    for plugin_key in $wanted; do
        # Absent key only: an explicit false is a deliberate opt-out.
        if ! jq -e --arg k "$plugin_key" '.enabledPlugins | has($k)' "$PROJECT_SETTINGS" >/dev/null 2>&1; then
            case " $missing " in *" ${plugin_key%@*} "*) continue ;; esac
            missing_count=$((missing_count + 1))
            missing="${missing:+${missing} }${plugin_key%@*}"
        fi
    done
    if [ "$missing_count" -gt 0 ]; then
        drift_add_finding warn \
            project_plugins_missing \
            "${missing_count} stack plugin(s) not set in .claude/settings.json: ${missing// /, }" \
            "/configure:claude-plugins"
    fi
fi

drift_emit
exit 0
