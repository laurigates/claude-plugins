#!/usr/bin/env bash
# hook-block.sh — version marker for blocking hooks (#3532).
#
# Since Claude Code 2.1.317 the harness labels plugin hook output
# "[command hook N]" with no script path, so the weekly friction report cannot
# tell which plugin build produced a block. A blocking hook sources this file
# and appends "[<plugin>@<version>]", read from its own plugin's
# .claude-plugin/plugin.json, to every block message.
#
# Sourcing pattern (a plugin is installed on its own, so each plugin ships a
# byte-identical copy at hooks/lib/hook-block.sh; the canonical file is
# plugins/hooks-plugin/hooks/lib/hook-block.sh, and
# scripts/check-hook-version-marker.sh fails on a copy that differs):
#
#   _lib="$(dirname "${BASH_SOURCE[0]}")/lib"
#   # shellcheck source=lib/hook-block.sh
#   # shellcheck disable=SC1091  # path resolves at runtime, relative to this hook
#   if [ -r "$_lib/hook-block.sh" ]; then . "$_lib/hook-block.sh"; else hook_block_msg() { printf '%s\n' "$1"; }; fi
#   block() {
#       hook_block_msg "$1" >&2
#       exit 2
#   }
#
# Test for the file instead of writing `. file || …`: under `set -e`, bash 3.2
# (macOS /bin/bash) exits 1 on a missing file before the `||`, and the hook then
# blocks nothing. The fallback defines hook_block_msg only, so a hook that must
# work without this file calls that, not hook_block.
#
# A JSON-decision hook passes "$(hook_block_msg "$reason")" as its reason.
#
# Functions:
#   hook_version_marker      print "[<plugin>@<version>]", or nothing
#   hook_block_msg <msg>     print <msg>, then the marker on its own line
#   hook_block <msg>         hook_block_msg to stderr, then exit 2
#
# Fail safe: a missing, unreadable or invalid manifest never stops a block.
# With no usable name the marker is dropped; with no semver version it reads
# "[<plugin>@unknown]". Every function returns 0 (hook_block exits 2), so the
# file is safe under the caller's `set -euo pipefail`.

# This file is sourced: it omits `set -e` so a helper cannot change how the
# calling hook treats a failing command. `set -uo pipefail` matches what every
# blocking hook already sets (lib/drift-protocol.sh does the same).
set -uo pipefail

# Plugin root resolution: CLAUDE_PLUGIN_ROOT when it holds a manifest, else the
# root two levels above this file (<root>/hooks/lib/hook-block.sh).
_HOOK_BLOCK_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)" || _HOOK_BLOCK_LIB_DIR=""

# _hook_block_manifest — print the path of the first readable plugin.json.
_hook_block_manifest() {
  local candidate
  for candidate in \
    "${CLAUDE_PLUGIN_ROOT:+${CLAUDE_PLUGIN_ROOT}/.claude-plugin/plugin.json}" \
    "${_HOOK_BLOCK_LIB_DIR:+${_HOOK_BLOCK_LIB_DIR}/../../.claude-plugin/plugin.json}"; do
    if [ -n "$candidate" ] && [ -f "$candidate" ] && [ -r "$candidate" ]; then
      printf '%s\n' "$candidate"
      return 0
    fi
  done
  return 0
}

hook_version_marker() {
  local manifest content hb_name="" hb_version="" fields
  local name_re='^[a-z0-9][a-z0-9._-]*$'
  local semver_re='^[0-9]+\.[0-9]+\.[0-9]+([-+][0-9A-Za-z.-]+)?$'
  manifest="$(_hook_block_manifest)" || manifest=""
  [ -n "$manifest" ] || return 0
  if command -v jq >/dev/null 2>&1; then
    # Invalid JSON makes jq fail: no fields, so no marker.
    fields="$(jq -r 'if type == "object" then [(.name // "" | tostring), (.version // "" | tostring)] | @tsv else empty end' \
      "$manifest" 2>/dev/null)" || fields=""
    hb_name="${fields%%$'\t'*}"
    hb_version="${fields#*$'\t'}"
    [ "$hb_version" != "$fields" ] || hb_version=""
  else
    # No jq: the first "name" / "version" keys. In plugin.json the top-level
    # name precedes author.name, and version occurs once.
    content="$(cat "$manifest" 2>/dev/null)" || content=""
    local key_name_re='"name"[[:space:]]*:[[:space:]]*"([^"]*)"'
    local key_version_re='"version"[[:space:]]*:[[:space:]]*"([^"]*)"'
    if [[ $content =~ $key_name_re ]]; then hb_name="${BASH_REMATCH[1]}"; fi
    if [[ $content =~ $key_version_re ]]; then hb_version="${BASH_REMATCH[1]}"; fi
  fi
  [[ $hb_name =~ $name_re ]] || return 0
  [[ $hb_version =~ $semver_re ]] || hb_version="unknown"
  printf '[%s@%s]\n' "$hb_name" "$hb_version"
  return 0
}

hook_block_msg() {
  local marker
  marker="$(hook_version_marker)" || marker=""
  printf '%s\n' "${1:-}"
  if [ -n "$marker" ]; then printf '%s\n' "$marker"; fi
  return 0
}

hook_block() {
  hook_block_msg "${1:-}" >&2
  exit 2
}
