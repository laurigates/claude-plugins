# agy-scope.sh — the plugin scope of an Antigravity setup, kept as `plugins=` in
# <target>/.claude-plugins-antigravity-receipt so `just harness-sync` refreshes
# a setup without widening it.
#
#   plugins=all          every plugin, also ones added later
#   plugins=a-plugin …   only these
#   plugins=             removed by `configure-antigravity.sh --remove`
#
# A receipt without the line predates scopes and reads as `all`.

# agy_scope_after <target> <repo_root> add|remove [plugin...]
# Print the scope that the operation leaves. An add joins an earlier scope, since
# installs are additive; no names means every plugin.
agy_scope_after() {
    local target="$1" root="$2" action="$3" receipt previous="" dir
    shift 3
    receipt="$target/.claude-plugins-antigravity-receipt"
    if [ "$#" -eq 0 ]; then
        if [ "$action" = add ]; then echo all; else echo ""; fi
        return 0
    fi
    if [ -f "$receipt" ]; then
        previous=all
        if grep -q '^plugins=' "$receipt"; then previous="$(sed -n 's/^plugins=//p' "$receipt")"; fi
    elif [ "$action" = remove ]; then
        previous=all
    fi
    if [ "$action" = add ]; then
        if [ "$previous" = all ]; then echo all; return 0; fi
        # shellcheck disable=SC2086  # a space-separated list of plugin names
        printf '%s\n' $previous "$@" | sort -u | paste -sd ' ' -
        return 0
    fi
    if [ "$previous" = all ]; then
        previous=""
        for dir in "$root"/plugins/*-plugin; do previous="$previous ${dir##*/}"; done
    fi
    # shellcheck disable=SC2086
    printf '%s\n' $previous | grep -vxF "$(printf '%s\n' "$@")" | paste -sd ' ' - || true
}

# agy_scope_write <target> <scope>: set the line, keeping the receipt's others.
agy_scope_write() {
    local receipt="$1/.claude-plugins-antigravity-receipt" rest=""
    if [ -f "$receipt" ]; then rest="$(grep -v '^plugins=' "$receipt" || true)"; fi
    { [ -z "$rest" ] || printf '%s\n' "$rest"; printf 'plugins=%s\n' "$2"; } > "$receipt"
}
