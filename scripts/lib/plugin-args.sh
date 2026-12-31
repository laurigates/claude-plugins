# plugin-args.sh — shared `--plugin <name>` validation for the harness setup
# scripts: Antigravity (configure-, export-, install-antigravity.sh) and
# OpenCode (export-, install-, configure-opencode.sh). The pi Python entry
# points carry the same check as `plugin_name_error`.
#
# Source it, then call:  require_plugin <repo-root> <name>
#           or:  require_skill <repo-root> <plugin>/<skill>
# Exits 2 with a hint when <name> is not a plugin directory of this repo, so a
# typo fails loudly instead of registering or exporting nothing.

require_plugin() {
    local rp_root="$1" rp_name="$2"
    case "$rp_name" in
        "" | */* | .*)
            echo "error: invalid plugin name '$rp_name' (expected a directory name like macos-plugin)" >&2
            exit 2
            ;;
    esac
    if [ ! -f "$rp_root/plugins/$rp_name/.claude-plugin/plugin.json" ]; then
        echo "error: '$rp_name' is not a plugin in $rp_root (no plugins/$rp_name/.claude-plugin/plugin.json)" >&2
        exit 2
    fi
}

require_skill() {
    local rs_root="$1" rs_spec="$2" rs_plugin rs_skill
    rs_plugin="${rs_spec%%/*}"
    rs_skill="${rs_spec#*/}"
    case "$rs_spec" in
        */*) ;;
        *) rs_skill="" ;;
    esac
    case "$rs_skill" in
        "" | */* | .*)
            echo "error: invalid skill '$rs_spec' (expected <plugin>/<skill>, like macos-plugin/macos-disk-usage)" >&2
            exit 2
            ;;
    esac
    require_plugin "$rs_root" "$rs_plugin"
    if [ ! -f "$rs_root/plugins/$rs_plugin/skills/$rs_skill/SKILL.md" ]; then
        echo "error: '$rs_skill' is not a skill of $rs_plugin (no plugins/$rs_plugin/skills/$rs_skill/SKILL.md)" >&2
        exit 2
    fi
}
