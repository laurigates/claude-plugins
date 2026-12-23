#!/usr/bin/env bash
# Shared helper: the project-local settings files for a project directory.
#
# Sourced by check-hooks.sh and check-usage.sh (#3581). Since Claude Code
# 2.1.211, "Always allow" rules are saved to .claude/settings.local.json at the
# repository root, which for a linked worktree is the main checkout's root, so
# a --project-dir in a subdirectory or a worktree can have its local override
# there and not under <project>/.claude/. Both files are printed, the
# repository-root one first, so a caller that merges in order lets the
# project directory's own file win on a conflicting key. That order is this
# helper's choice: the docs do not state how the two files combine.
#
# Kept bash-3.2 safe (check-hooks.sh runs under macOS /bin/bash).
#
# Usage: local_settings_files <project_dir>
# Prints: one path per line (files that may not exist), deduplicated.

local_settings_files() {
  local project="$1" common="" root=""
  if command -v git >/dev/null 2>&1 && [ -d "$project" ]; then
    common=$(git -C "$project" rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || common=""
    # git before 2.31 has no --path-format; its common dir may be relative.
    if [ -z "$common" ]; then
      common=$(git -C "$project" rev-parse --git-common-dir 2>/dev/null) || common=""
      case "$common" in
        "" | /*) ;;
        *) common="$(cd "$project" && cd "$common" 2>/dev/null && pwd -P)" || common="" ;;
      esac
    fi
    # A bare repository's common dir is not a .git directory; no checkout root.
    case "$common" in
      */.git) root="${common%/.git}" ;;
    esac
  fi
  if [ -n "$root" ] && [ "$(cd "$root" 2>/dev/null && pwd -P)" != "$(cd "$project" 2>/dev/null && pwd -P)" ]; then
    printf '%s\n' "${root}/.claude/settings.local.json"
  fi
  printf '%s\n' "${project}/.claude/settings.local.json"
}
