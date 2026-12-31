#!/usr/bin/env bash
# configure-antigravity.sh — configure Antigravity CLI to discover this marketplace's
# skills in place via skills.json (ADR-0022 principles: zero copying, zero drift).
#
# Non-destructive: if <target>/skills.json exists, existing user entries are preserved
# and this marketplace's plugin skill directories are merged. With --remove, this
# marketplace's entries are cleanly removed. An add also drops plugin
# paths that no longer exist. Both record the plugin scope (lib/agy-scope.sh).
#
# Usage: ./scripts/configure-antigravity.sh [target] [--remove] [--all-surfaces] [--plugin NAME ...] [--skill PLUGIN/SKILL ...]
#   target defaults to ~/.gemini/config (global)
#   --all-surfaces makes subagents and safety hooks follow the skills scope.
#   Each --plugin limits the add (or --remove) to that plugin's skills dir;
#   none (and no --skill) means every plugin.
#   Each --skill registers (or removes) one skill directory. agy loads an entry
#   that points at a single skill (checked with `agy plugin validate`, 1.6.5).
#   A setup of only single skills records an empty scope, so `just harness-sync`
#   does not widen it. Registering its plugin replaces a skill's own entry.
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
config_skills=()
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
        --skill)
            [ "$#" -ge 2 ] || { echo "--skill needs <plugin>/<skill>" >&2; exit 2; }
            require_skill "$config_repo_root" "$2"
            config_skills+=("$2")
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

if [ "$config_all_surfaces" -eq 1 ] && [ "${#config_skills[@]}" -gt 0 ]; then
    echo "--all-surfaces takes plugins, not --skill: subagents and hooks belong to a plugin" >&2
    exit 2
fi

# Only --skill given: whole plugins and their recorded scope stay as they are.
config_skills_only=0
if [ "${#config_skills[@]}" -gt 0 ] && [ "${#config_plugins[@]}" -eq 0 ]; then
    config_skills_only=1
fi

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
if [ "$config_skills_only" -eq 1 ]; then
    echo "PLUGINS=none"
else
    echo "PLUGINS=${config_plugins[*]:-all}"
fi
echo "SKILLS=${config_skills[*]:-none}"

# Read the scope before the edit below changes what it may be inferred from.
if [ "$config_skills_only" -eq 1 ]; then
    config_scope="$(agy_scope_prior "$config_target" "$config_repo_root" skills)"
    # agents and hooks follow the empty skills scope until plugins are added.
    if [ "$config_scope" = new ]; then config_scope=""; fi
else
    config_scope="$(agy_scope_after "$config_target" "$config_repo_root" skills "$config_action" ${config_plugins[@]+"${config_plugins[@]}"})"
fi
if [ "$config_action" = remove ] && [ "$config_skills_only" -eq 0 ]; then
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
python3 - "$config_repo_root" "$skills_json" "$config_action" ${config_plugins[@]+"${config_plugins[@]}"} ${config_skills[@]+"${config_skills[@]}"} <<'PY'
import json
import sys
from pathlib import Path

repo_root = Path(sys.argv[1]).resolve()
sys.path.insert(0, str(repo_root / "scripts"))
from harness import dead_skills_path

skills_json_path = Path(sys.argv[2]).resolve()
action = sys.argv[3]
# Skill arguments hold a slash (<plugin>/<skill>), plugin names never do.
selected = {arg for arg in sys.argv[4:] if "/" not in arg}
skill_paths = [
    str((repo_root / "plugins" / plugin / "skills" / skill).resolve())
    for plugin, _, skill in (arg.partition("/") for arg in sys.argv[4:] if "/" in arg)
]
skills_only = bool(skill_paths) and not selected

# Collect the plugin skill directories in this repo (only the selected
# plugins' when --plugin was given, none when only --skill was)
marketplace_paths = []
for p in sorted(repo_root.glob("plugins/*-plugin")):
    if skills_only or (selected and p.name not in selected):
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
plugin_dirs = {str(d.resolve()) for d in repo_root.glob("plugins/*-plugin/skills")}


def is_single_skill(path):
    return isinstance(path, str) and str(Path(path).parent) in plugin_dirs


def dead_single_skill(path):
    # Also one whose whole plugin directory, or whose checkout, is gone.
    if not isinstance(path, str) or Path(path).is_dir():
        return False
    return is_single_skill(path) or dead_skills_path(str(Path(path).parent), repo_root)


def removed(path):
    # Removing a plugin also removes its skills that were registered one by one.
    return path in mp_set or path in skill_paths or (is_single_skill(path) and str(Path(path).parent) in mp_set)


if action == "remove":
    # Keep only entries that are NOT part of this marketplace
    new_entries = [e for e in existing_entries if isinstance(e, dict) and not removed(e.get("path"))]
    current_data["entries"] = new_entries
    skills_json_path.write_text(json.dumps(current_data, indent=2) + "\n", encoding="utf-8")
    kept_paths = {e.get("path") for e in new_entries}
    for skill_path in skill_paths:
        if str(Path(skill_path).parent) in kept_paths:
            print(f"STILL_COVERED={skill_path} (its whole plugin is registered)")
    print(f"REMOVED_ENTRIES={len(existing_entries) - len(new_entries)}")
    print(f"REMAINING_ENTRIES={len(new_entries)}")
else:
    # Add missing marketplace paths
    existing_paths = {e.get("path") for e in existing_entries if isinstance(e, dict)}
    added = 0
    new_entries = list(existing_entries)
    for skill_path in skill_paths:
        if str(Path(skill_path).parent) in existing_paths | mp_set:
            print(f"ALREADY_COVERED={skill_path}")
        else:
            marketplace_paths.append(skill_path)
    for mp_path in marketplace_paths:
        if mp_path not in existing_paths:
            new_entries.append({"path": mp_path})
            existing_paths.add(mp_path)
            added += 1
    # Drop the paths of plugins that were moved, renamed or deleted.
    kept_entries = []
    for entry in new_entries:
        path = entry.get("path") if isinstance(entry, dict) else None
        covered = is_single_skill(path) and str(Path(path).parent) in existing_paths
        if covered or dead_single_skill(path) or (path not in plugin_dirs and dead_skills_path(path, repo_root)):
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
