# agy-scope.sh — which plugins an Antigravity setup covers, kept in
# <target>/.claude-plugins-antigravity-receipt so `just harness-sync` refreshes
# a setup without widening it. One line per surface:
#
#   skills_scope=all           every plugin, also ones added later
#   agents_scope=a-plugin …    only these
#   hooks_scope=               none: removed, or never set up
#
# agents and hooks follow skills until a recipe installs a different set of
# them. A setup from before scopes were recorded is read off skills.json: fewer
# than half of the plugins registered is a chosen subset, more is an old `all`.

agy_scope_receipt() { printf '%s' "$1/.claude-plugins-antigravity-receipt"; }

# agy_scope_infer <target> <repo_root>: all, plugin names, or `new` (no setup).
agy_scope_infer() {
    python3 - "$1" "$2" <<'PY'
import json
import re
import sys
from pathlib import Path

target, root = Path(sys.argv[1]), Path(sys.argv[2])
shipped = {path.name for path in root.glob("plugins/*-plugin")}
try:
    entries = json.loads((target / "skills.json").read_text(encoding="utf-8"))["entries"]
    paths = [str(entry["path"]) for entry in entries if isinstance(entry, dict) and "path" in entry]
except (OSError, ValueError, KeyError, TypeError):
    paths = []
found = {match[1] for path in paths if (match := re.search(r"/([^/]+-plugin)/skills/?$", path))}
names = sorted(found & shipped)
if not names:
    print("all" if (target / ".claude-plugins-antigravity-receipt").is_file() else "new")
else:
    print("all" if 2 * len(names) >= len(shipped) else " ".join(names))
PY
}

# agy_scope_prior <target> <repo_root> skills|agents|hooks
agy_scope_prior() {
    local receipt
    receipt="$(agy_scope_receipt "$1")"
    if [ -f "$receipt" ] && grep -q "^$3_scope=" "$receipt"; then
        sed -n "s/^$3_scope=//p" "$receipt"
    elif [ "$3" != skills ]; then
        agy_scope_prior "$1" "$2" skills
    else
        agy_scope_infer "$1" "$2"
    fi
}

# agy_scope_read <target> <repo_root> <surface>: what sync should install.
agy_scope_read() {
    local scope
    scope="$(agy_scope_prior "$@")"
    if [ "$scope" = new ]; then echo all; else echo "$scope"; fi
}

# agy_scope_after <target> <repo_root> <surface> add|remove [plugin...]
# Print the scope the operation leaves. An add joins an earlier scope, since
# installs are additive; no names means every plugin.
agy_scope_after() {
    local target="$1" root="$2" surface="$3" action="$4" prior dir
    shift 4
    if [ "$#" -eq 0 ]; then
        if [ "$action" = add ]; then echo all; else echo ""; fi
        return 0
    fi
    prior="$(agy_scope_prior "$target" "$root" "$surface")"
    if [ "$action" = add ]; then
        case "$prior" in
            all) echo all; return 0 ;;
            new) prior="" ;;
        esac
        # shellcheck disable=SC2086  # a space-separated list of plugin names
        printf '%s\n' $prior "$@" | sort -u | paste -sd ' ' -
        return 0
    fi
    case "$prior" in
        all | new)
            prior=""
            for dir in "$root"/plugins/*-plugin; do prior="$prior ${dir##*/}"; done
            ;;
    esac
    # shellcheck disable=SC2086
    printf '%s\n' $prior | grep -vxF "$(printf '%s\n' "$@")" | paste -sd ' ' - || true
}

# agy_scope_write <target> <surface> [scope]: set the line, or drop it when no
# scope argument is given, keeping the receipt's other lines.
agy_scope_write() {
    local receipt rest=""
    receipt="$(agy_scope_receipt "$1")"
    if [ -f "$receipt" ]; then rest="$(grep -v "^$2_scope=" "$receipt" || true)"; fi
    {
        if [ -n "$rest" ]; then printf '%s\n' "$rest"; fi
        if [ "$#" -gt 2 ]; then printf '%s_scope=%s\n' "$2" "$3"; fi
    } > "$receipt"
}
