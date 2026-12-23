#!/usr/bin/env bash
# configure-antigravity.sh — configure Antigravity CLI to discover this marketplace's
# skills in place via skills.json (ADR-0022 principles: zero copying, zero drift).
#
# Non-destructive: if <target>/skills.json exists, existing user entries are preserved
# and this marketplace's plugin skill directories are merged. With --remove, this
# marketplace's entries are cleanly removed. An add also drops plugin
# paths that no longer exist. Both record the plugin scope (lib/agy-scope.sh).
#
# Usage: ./scripts/configure-antigravity.sh [target] [--remove] [--all-surfaces] [--plugin NAME ...]
#   target defaults to ~/.gemini/config (global)
#   --all-surfaces makes subagents and safety hooks follow the skills scope.
#   Each --plugin limits the add (or --remove) to that plugin's skills dir;
#   none means every plugin.
set -euo pipefail

config_script_dir="$(cd "$(dirname "$0")" && pwd)"
config_repo_root="$(cd "$config_script_dir/.." && pwd)"
# shellcheck source=/dev/null  # lib/plugin-args.sh, linted on its own
. "$config_script_dir/lib/plugin-args.sh"
# shellcheck source=/dev/null  # lib/agy-scope.sh, linted on its own
. "$config_script_dir/lib/agy-scope.sh"

config_target=""
config_action="add"
config_plugins=()
config_all_surfaces=0

while [ "$#" -gt 0 ]; do
    case "$1" in
        --remove) config_action="remove"; shift ;;
        --all-surfaces) config_all_surfaces=1; shift ;;
        --plugin)
            [ "$#" -ge 2 ] || { echo "--plugin needs a plugin name" >&2; exit 2; }
            require_plugin "$config_repo_root" "$2"
            config_plugins+=("$2")
            shift 2
            ;;
        -*) echo "unknown argument: $1" >&2; exit 2 ;;
        *)
            if [ -n "$config_target" ]; then
                echo "unexpected argument: $1 (plugin names need --plugin)" >&2
                exit 2
            fi
            config_target="$1"
            shift
            ;;
    esac
done

config_target="${config_target:-$HOME/.gemini/config}"

# Expand leading ~
if [ "${config_target#\~}" != "$config_target" ]; then
    config_target="${HOME}${config_target#\~}"
fi

skills_json="$config_target/skills.json"
mkdir -p "$config_target"

echo "=== ANTIGRAVITY CONFIGURE ==="
echo "TARGET=$config_target"
echo "ACTION=$config_action"
echo "REPO_ROOT=$config_repo_root"
echo "PLUGINS=${config_plugins[*]:-all}"

# Read the scope before the edit below changes what it may be inferred from.
config_scope="$(agy_scope_after "$config_target" "$config_repo_root" skills "$config_action" ${config_plugins[@]+"${config_plugins[@]}"})"
if [ "$config_action" = remove ]; then
    # Only the skills go. Subagents and hooks that are installed stay in use, so
    # they keep the scope they had, and `just harness-sync` keeps them current.
    config_hooks="" config_agents=""
    if grep -q 'claude-safety-hooks' "$config_target/hooks.json" 2>/dev/null; then
        config_hooks="$(agy_scope_read "$config_target" "$config_repo_root" hooks)"
    fi
    if [ -f "$config_target/.claude-plugins-files.json" ] || grep -q '^agents=[1-9]' "$(agy_scope_receipt "$config_target")" 2>/dev/null; then
        config_agents="$(agy_scope_read "$config_target" "$config_repo_root" agents)"
    fi
    agy_scope_write "$config_target" hooks "$config_hooks"
    agy_scope_write "$config_target" agents "$config_agents"
fi

# Run Python helper to cleanly inspect, merge, or remove JSON entries
python3 - "$config_repo_root" "$skills_json" "$config_action" ${config_plugins[@]+"${config_plugins[@]}"} <<'PY'
import json
import sys
from pathlib import Path

repo_root = Path(sys.argv[1]).resolve()
sys.path.insert(0, str(repo_root / "scripts"))
from harness import dead_skills_path

skills_json_path = Path(sys.argv[2]).resolve()
action = sys.argv[3]
selected = set(sys.argv[4:])

# Collect the plugin skill directories in this repo (only the selected
# plugins' when --plugin was given)
marketplace_paths = []
for p in sorted(repo_root.glob("plugins/*-plugin")):
    if selected and p.name not in selected:
        continue
    skills_dir = p / "skills"
    if skills_dir.is_dir():
        marketplace_paths.append(str(skills_dir.resolve()))

# A skills.json this script cannot read is left untouched and the run stops:
# resetting it would delete the user's own skill registrations.
current_data = {"entries": []}
if skills_json_path.is_file():
    try:
        current_data = json.loads(skills_json_path.read_text(encoding="utf-8"))
    except ValueError as exc:
        sys.exit(f"error: {skills_json_path} is not valid JSON ({exc}); fix or move it, then re-run")
    if not isinstance(current_data, dict):
        sys.exit(f"error: {skills_json_path} is not a JSON object; fix or move it, then re-run")

existing_entries = current_data.get("entries", [])
if not isinstance(existing_entries, list):
    sys.exit(f"error: {skills_json_path} has an `entries` value that is not a list; fix or move it, then re-run")

mp_set = set(marketplace_paths)

if action == "remove":
    # Keep only entries that are NOT part of this marketplace
    new_entries = [e for e in existing_entries if isinstance(e, dict) and e.get("path") not in mp_set]
    current_data["entries"] = new_entries
    skills_json_path.write_text(json.dumps(current_data, indent=2) + "\n", encoding="utf-8")
    print(f"REMOVED_ENTRIES={len(existing_entries) - len(new_entries)}")
    print(f"REMAINING_ENTRIES={len(new_entries)}")
else:
    # Add missing marketplace paths
    existing_paths = {e.get("path") for e in existing_entries if isinstance(e, dict)}
    added = 0
    new_entries = list(existing_entries)
    for mp_path in marketplace_paths:
        if mp_path not in existing_paths:
            new_entries.append({"path": mp_path})
            added += 1
    # Drop the paths of plugins that were moved, renamed or deleted.
    current = {str(d.resolve()) for d in repo_root.glob("plugins/*-plugin/skills")}
    kept_entries = []
    for entry in new_entries:
        path = entry.get("path") if isinstance(entry, dict) else None
        if path not in current and dead_skills_path(path, repo_root):
            print(f"PRUNED_PATH={path}")
        else:
            kept_entries.append(entry)
    pruned = len(new_entries) - len(kept_entries)
    new_entries = kept_entries
    current_data["entries"] = new_entries
    skills_json_path.write_text(json.dumps(current_data, indent=2) + "\n", encoding="utf-8")
    print(f"ADDED_ENTRIES={added}")
    print(f"PRUNED_ENTRIES={pruned}")
    print(f"TOTAL_ENTRIES={len(new_entries)}")

PY

agy_scope_write "$config_target" skills "$config_scope"
if [ "$config_all_surfaces" -eq 1 ]; then
    agy_scope_write "$config_target" agents
    agy_scope_write "$config_target" hooks
fi
echo "SCOPE=${config_scope:-none}"
echo "STATUS=OK"
echo "=== END ANTIGRAVITY CONFIGURE ==="
