#!/usr/bin/env bash
# install-antigravity.sh — export this marketplace's subagents and lifecycle
# hooks into Antigravity CLI format and install them additively into an
# Antigravity config directory.
#
# Runs export-antigravity.sh into a disposable temp dir, then copies agents/
# and hooks into <target>. The installation is ADDITIVE: the user's own
# agents and hooks under <target> are preserved, also an agent with the name of
# ours (KEPT=), through harness.py's install record.
#
# SKILLS ARE NOT INSTALLED VIA COPYING. They reach Antigravity CLI in place
# via configure-antigravity.sh, which registers skills.json.
#
# Usage: ./scripts/install-antigravity.sh [target] [--agents-only] [--hooks-only] [--replace-hooks] [--plugin NAME ...]
#   target defaults to ~/.gemini/config (global)
#   --replace-hooks makes the active hook list exactly the selected plugins',
#   where a scoped install otherwise keeps the hooks of other plugins.
#   Each --plugin limits the install to that plugin's subagents and safety
#   hooks; when the selected plugins ship no safety hooks, none are installed.
set -euo pipefail

install_script_dir="$(cd "$(dirname "$0")" && pwd)"
install_repo_root="$(cd "$install_script_dir/.." && pwd)"
# shellcheck source=/dev/null  # lib/plugin-args.sh, linted on its own
. "$install_script_dir/lib/plugin-args.sh"
# shellcheck source=/dev/null  # lib/agy-scope.sh, linted on its own
. "$install_script_dir/lib/agy-scope.sh"

install_target=""
install_agents=1
install_hooks=1
install_replace_hooks=0
install_plugin_args=()
install_plugins=()

while [ "$#" -gt 0 ]; do
    case "$1" in
        --agents-only) install_hooks=0; shift ;;
        --hooks-only)  install_agents=0; shift ;;
        --replace-hooks) install_replace_hooks=1; shift ;;
        --plugin)
            [ "$#" -ge 2 ] || { echo "--plugin needs a plugin name" >&2; exit 2; }
            require_plugin "$install_repo_root" "$2"
            install_plugin_args+=(--plugin "$2")
            install_plugins+=("$2")
            shift 2
            ;;
        -*) echo "unknown argument: $1" >&2; exit 2 ;;
        *)
            if [ -n "$install_target" ]; then
                echo "unexpected argument: $1 (plugin names need --plugin)" >&2
                exit 2
            fi
            install_target="$1"
            shift
            ;;
    esac
done

if [ "$install_agents" -eq 0 ] && [ "$install_hooks" -eq 0 ]; then
    echo "--agents-only and --hooks-only are mutually exclusive" >&2
    exit 2
fi


install_target="${install_target:-$HOME/.gemini/config}"

# Expand leading ~
if [ "${install_target#\~}" != "$install_target" ]; then
    install_target="${HOME}${install_target#\~}"
fi

echo "=== ANTIGRAVITY INSTALL ==="
echo "TARGET=$install_target"
echo "INSTALL_AGENTS=$install_agents"
echo "INSTALL_HOOKS=$install_hooks"
echo "PLUGINS=${install_plugins[*]:-all}"

install_tmp="$(mktemp -d)"
trap 'rm -rf "$install_tmp"' EXIT

# export-antigravity.sh exits 0 on STATUS=WARN, so read its STATUS line: a
# skipped agent or a failed hook generation must not install as success.
install_export_out="$("$install_script_dir/export-antigravity.sh" "$install_tmp" ${install_plugin_args[@]+"${install_plugin_args[@]}"} 2>&1)" || true
if ! grep -qx 'STATUS=OK' <<<"$install_export_out"; then
    printf '%s\n' "$install_export_out" >&2
    echo "STATUS=ERROR"
    echo "ISSUE_COUNT=1"
    echo "ISSUES:"
    echo "  - SEVERITY=ERROR TYPE=export_failed MSG=export-antigravity.sh did not report STATUS=OK (output above); nothing installed"
    echo "=== END ANTIGRAVITY INSTALL ==="
    exit 1
fi

installed_agents_count=0
installed_hooks_count=0

if [ "$install_agents" -eq 1 ] && [ -d "$install_tmp/agents" ]; then
    mkdir -p "$install_target/agents"
    placed="$(python3 "$install_script_dir/harness.py" install agy "$install_tmp/agents" "$install_target/agents")"
    printf '%s\n' "$placed"
    kept="$(sed -n 's/^KEPT_COUNT=//p' <<<"$placed")"
    installed_agents_count=$(( $(find "$install_tmp/agents" -name agent.md | wc -l) - kept ))
fi

if [ "$install_hooks" -eq 1 ] && [ -f "$install_tmp/hooks.json" ]; then
    mkdir -p "$install_target"

    # Merge our hook entry into hooks.json. Only the `claude-safety-hooks` key
    # is ours; every other key is preserved as-is. A file that does not parse,
    # or is not a JSON object, is left untouched and the install stops: it may
    # hold the user's own hooks. The runner path is rewritten from the export's
    # temp dir to the install target.
    python3 - "$install_target/hooks.json" "$install_tmp/hooks.json" "$install_target/run-agy-hook.py" <<'PY'
import json
import shlex
import sys
from pathlib import Path

target_path = Path(sys.argv[1])
src_path = Path(sys.argv[2])
runner = str(Path(sys.argv[3]).resolve())
KEY = "claude-safety-hooks"

target_data = {}
if target_path.is_file():
    try:
        target_data = json.loads(target_path.read_text(encoding="utf-8"))
    except ValueError as exc:
        sys.exit(f"error: {target_path} is not valid JSON ({exc}); fix or move it, then re-run")
    if not isinstance(target_data, dict):
        sys.exit(f"error: {target_path} is not a JSON object; fix or move it, then re-run")

ours = json.loads(src_path.read_text(encoding="utf-8"))[KEY]
for groups in ours.values():
    for group in groups:
        for hook in group.get("hooks", []):
            hook["command"] = f"python3 -u {shlex.quote(runner)} pre-tool-use"

# `enabled: false` is how a user switches a hook off without removing it.
previous = target_data.get(KEY)
if isinstance(previous, dict) and "enabled" in previous:
    ours["enabled"] = previous["enabled"]
target_data[KEY] = ours
target_path.write_text(json.dumps(target_data, indent=2) + "\n", encoding="utf-8")
PY

    # Copy hook runner scripts and referenced script directories
    cp "$install_tmp/run-agy-hook.py" "$install_target/run-agy-hook.py"
    cp "$install_tmp/run-agy-hook.sh" "$install_target/run-agy-hook.sh"
    # A scoped install replaces only the selected plugins' manifest entries and
    # keeps every other plugin's, so installing kubernetes-plugin after
    # git-plugin leaves git-plugin's hooks active. An unscoped install exports
    # every hook and replaces the manifest outright.
    manifest_selection=()
    if [ "$install_replace_hooks" -eq 0 ]; then
        manifest_selection=(${install_plugins[@]+"${install_plugins[@]}"})
    fi
    python3 - "$install_target/hooks_manifest.json" "$install_tmp/hooks_manifest.json" \
        ${manifest_selection[@]+"${manifest_selection[@]}"} <<'PY'
import json
import sys
from pathlib import Path

target_path, src_path = Path(sys.argv[1]), Path(sys.argv[2])
selected = set(sys.argv[3:])
new = json.loads(src_path.read_text(encoding="utf-8"))
if selected and target_path.is_file():
    try:
        old = json.loads(target_path.read_text(encoding="utf-8"))
    except ValueError as exc:
        sys.exit(f"error: {target_path} is not valid JSON ({exc}); fix or move it, then re-run")
    kept = [
        h for h in old.get("hooks", [])
        if isinstance(h, dict) and h.get("plugin") not in selected
    ]
    new["hooks"] = kept + new.get("hooks", [])
target_path.write_text(json.dumps(new, indent=2) + "\n", encoding="utf-8")
print(f"ACTIVE_HOOKS={len(new.get('hooks', []))}")
PY

    if [ -d "$install_tmp/hook-scripts" ]; then
        mkdir -p "$install_target/hook-scripts"
        cp -R "$install_tmp/hook-scripts/." "$install_target/hook-scripts/"
    fi

    installed_hooks_count="$( { find "$install_target/hook-scripts" -name '*.sh' 2>/dev/null || true; } | wc -l | tr -d ' ')"
fi

receipt="$install_target/.claude-plugins-antigravity-receipt"
receipt_scopes="$(grep '_scope=' "$receipt" 2>/dev/null || true)"
agents_scope="$(agy_scope_after "$install_target" "$install_repo_root" agents add ${install_plugins[@]+"${install_plugins[@]}"})"
hooks_scope="$(agy_scope_after "$install_target" "$install_repo_root" hooks add ${install_plugins[@]+"${install_plugins[@]}"})"
{
    printf 'installed_at=%s\nagents=%s\nhook_scripts=%s\n' \
        "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" "$installed_agents_count" "$installed_hooks_count"
    if [ -n "$receipt_scopes" ]; then printf '%s\n' "$receipt_scopes"; fi
} > "$receipt"
if [ "$install_agents" -eq 1 ]; then agy_scope_write "$install_target" agents "$agents_scope"; fi
# --replace-hooks is sync applying the recorded scope, not a new choice.
if [ "$install_hooks" -eq 1 ] && [ "$install_replace_hooks" -eq 0 ]; then
    agy_scope_write "$install_target" hooks "$hooks_scope"
fi

echo "INSTALLED_AGENTS=$installed_agents_count"
echo "INSTALLED_HOOK_SCRIPTS=$installed_hooks_count"
echo "RECEIPT=$receipt"
echo "STATUS=OK"
echo "=== END ANTIGRAVITY INSTALL ==="
