#!/usr/bin/env bash
# Shared helper: the plugin registry plus the plugins synced from claude.ai.
#
# Sourced by check-hooks.sh and check-usage.sh (#3581). A plugin turned on for
# the user's claude.ai account loads as `<name>@synced` with no record in
# installed_plugins.json (https://code.claude.com/docs/en/plugins/loading
# § Plugins synced from claude.ai), so it is found on disk instead. The layout
# below synced/ is undocumented; it was read from a real tree (Claude Code
# 2.1.358, 2026-12-25):
#   <home>/.claude/plugins/synced/<bucket>/<plugin>/.claude-plugin/plugin.json
# beside the bucket's manifest.json, <plugin>.meta.json and .staging/.
# synced/ stays there when CLAUDE_CODE_PLUGIN_CACHE_DIR moves the plugins root.
#
# Each synced plugin is added as a user-scope record, so the caller's
# enabledPlugins and defaultEnabled rules apply to it unchanged. The same plugin
# in two buckets (two accounts) is added once, from the first bucket in glob
# order. A missing or unreadable tree adds nothing; a missing or invalid
# registry file reads as empty.
#
# Kept bash-3.2 safe (check-hooks.sh runs under macOS /bin/bash). Needs jq.
#
# Usage: registry_with_synced <installed_plugins.json> <home_dir>
# Prints: the registry as one line of JSON.

registry_with_synced() {
  local registry_file="$1" home="$2" registry="" paths="" manifest
  if [ -f "$registry_file" ]; then
    registry=$(jq -c 'if type == "object" then . else {} end' "$registry_file" 2>/dev/null) || registry=""
  fi
  [ -n "$registry" ] || registry='{}'
  # The globs skip dot entries, so .staging/ and .bucket-* are never read.
  for manifest in "${home}"/.claude/plugins/synced/*/*/.claude-plugin/plugin.json; do
    { [ -f "$manifest" ] && [ -r "$manifest" ]; } || continue
    paths="${paths}${manifest%/.claude-plugin/plugin.json}"$'\n'
  done
  jq -c --arg paths "$paths" '
    (.plugins | if type == "object" then . else {} end) as $installed
    | (reduce ($paths | split("\n")[] | select(. != "")) as $path ({};
        (($path | split("/") | last) + "@synced") as $id
        | if has($id) then . else .[$id] = [{scope: "user", installPath: $path}] end)) as $synced
    | .plugins = $synced + $installed' <<<"$registry"
}
