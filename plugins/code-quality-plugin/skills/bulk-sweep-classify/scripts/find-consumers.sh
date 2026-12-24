#!/usr/bin/env bash
#
# find-consumers.sh — list every place that uses a name about to be retired or
# renamed: other repositories, local clones, and this user's config files.
#
# Usage:
#   bash find-consumers.sh <term>... --control <term> [--control <term>]...
#       [--owner <github owner>]... [--root <dir of clones>]... [--home-dir <path>]
#   Put terms that start with a dash after `--`.
#
# Tiers, and the row each match prints: HIT=<repo>|<path>|<line>|<tier>|<term>
#   code-search  GitHub code search, one call per owner and term. Default
#                branches only, no line number (`-`), no case distinction.
#   clone        every file under each --root, ignore files not consulted, so a
#                checkout nested in an ignored directory is read too. Links out
#                of the roots are not followed (NOT_FOLLOWED=<link>|<target>).
#   config       user-level config under the home directory (CONFIG_SEARCHED=).
# The clone and config tiers match a literal, case-sensitive string in text
# files. A matching line is never printed: it can hold a secret.
#
# --control is a term known to be in use. Every owner, every root and the config
# tier must contain at least one control, or its lack of matches proves nothing.
#
# STATUS  exit  TYPE
#   OK      0
#   WARN    0   tier_not_searched  no --owner, no --root, or no config found
#               truncated          GitHub counts more matches for a term than it
#                                  lists (100 at most), or an incomplete search
#               unreadable         files or directories that could not be read
#               not_followed       links that lead out of every --root
#   ERROR   1   control_missing    a scope where no control was found
#               tier_failed        gh failed; the remaining owners were skipped
#   ERROR   2   usage
# Rows are printed in every case but a usage error.
set -uo pipefail
# A hook's exported git environment would answer for the wrong repository.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
export LC_ALL=C

rg_bin="${FIND_CONSUMERS_RG_BIN:-rg}"
CLONES_EXCLUDED=".git node_modules .venv venv __pycache__ .claude/worktrees"
CONFIG_ENTRIES=".agents .bash_profile .bashrc .claude .claude.json .codex .config .gemini .gitconfig .local/bin .mcp.json .pi .profile .zprofile .zshenv .zshrc Library/LaunchAgents bin"
# Session records and caches, not configuration.
CONFIG_EXCLUDED=".claude/projects .claude/backups .claude/cache .claude/debug .claude/file-history .claude/history.jsonl .claude/jobs .claude/paste-cache .claude/plugins/cache .claude/session-env .claude/sessions .claude/shell-snapshots .claude/tasks .claude/telemetry .claude/todos .claude/uploads .claude/usage-data .codex/sessions .gemini/tmp .pi/agent/sessions"
TAB=$'\t'
NL=$'\n'

fields=""   # KEY=VALUE lines
issues=""   # SEVERITY<TAB>TYPE<TAB>MSG rows
field() { fields="${fields}$1=$2${NL}"; }
issue() { issues="${issues}$1${TAB}$2${TAB}$(tr -s '[:space:]' ' ' <<<"$3" | sed 's/ $//')${NL}"; }

finish() { # exit-code-on-error
  local level=OK count=0 first reason sev kind msg
  case "$issues" in *"ERROR$TAB"*) level=ERROR ;; ?*) level=WARN ;; esac
  echo "=== FIND CONSUMERS ==="
  printf '%s' "$fields"
  echo "STATUS=$level"
  if [ "$level" != OK ]; then
    count=$(grep -c . <<<"$issues")
    first=$(grep -m1 "^$level$TAB" <<<"$issues")
    reason="$(cut -f2 <<<"$first"): $(cut -f3 <<<"$first")"; reason="${reason:0:180}"
    [ "$count" -gt 1 ] && reason="$reason (+$((count - 1)) more)"
    echo "REASON=$reason"
  fi
  echo "ISSUE_COUNT=$count"
  if [ "$count" -gt 0 ]; then
    echo "ISSUES:"
    while IFS="$TAB" read -r sev kind msg; do
      [ -n "$sev" ] && echo "  - SEVERITY=$sev TYPE=$kind MSG=$msg"
    done <<<"$issues"
  fi
  echo "=== END FIND CONSUMERS ==="
  [ "$level" = ERROR ] && exit "$1"
  exit 0
}
usage_error() { issues=""; issue ERROR usage "$1"; finish 2; }

terms=() controls=() owners=() roots=()
home_dir="$HOME"
while [ $# -gt 0 ]; do
  case "$1" in
    --) shift; terms+=("$@"); break ;;
    --control|--owner|--root|--home-dir) [ $# -ge 2 ] || usage_error "$1 needs a value" ;;
    -*) usage_error "unknown argument $1" ;;
    *) terms+=("$1"); shift; continue ;;
  esac
  case "$1" in
    --control) controls+=("$2") ;;
    --owner)
      grep -qE '^[A-Za-z0-9_-]+$' <<<"$2" || usage_error "--owner takes one user or organization name, got $2"
      owners+=("$2") ;;
    --root)
      root=$(cd "$2" 2>/dev/null && pwd -P) || usage_error "--root is not a readable directory: $2"
      roots+=("$root") ;;
    --home-dir) home_dir=$(cd "$2" 2>/dev/null && pwd -P) || usage_error "--home-dir is not a readable directory: $2" ;;
  esac
  shift 2
done
[ "${#terms[@]}" -gt 0 ] || usage_error "at least one term is required"
[ "${#controls[@]}" -gt 0 ] || usage_error "--control <term known to be in use> is required"
for term in "${terms[@]}" "${controls[@]}"; do
  case "$term" in ""|*'"'*|*"$NL"*) usage_error "a term must be non-empty, on one line, without a double quote" ;; esac
done
for term in "${terms[@]}"; do
  for control in "${controls[@]}"; do
    [ "$term" != "$control" ] || usage_error "--control must not be one of the terms: $term"
  done
done

work=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
[ -n "$work" ] || { echo "mktemp -d printed no path" >&2; exit 1; }
trap 'rm -rf "$work"' EXIT
: > "$work/rows"   # repo<TAB>path<TAB>line<TAB>tier<TAB>term

# --- local files ----------------------------------------------------------------
patterns=()
for term in "${terms[@]}" "${controls[@]}"; do patterns+=(-e "$term"); done

# "owner/name" of the checkout a file is in: never the URL, which can carry a
# token. The directory name without a remote, `-` outside a repository.
last_dir="" last_repo=""
repo_of() {
  local dir="${1%/*}" url
  [ "$dir" != "$last_dir" ] || return 0
  last_dir="$dir"
  while [ -n "$dir" ] && [ ! -e "$dir/.git" ]; do dir="${dir%/*}"; done
  last_repo="-"
  [ -n "$dir" ] || return 0
  url=$(git -C "$dir" config --get remote.origin.url 2>/dev/null)
  last_repo=$(sed -nE 's#/$##; s#\.git$##; s#^.*[/:]([^/:@]+/[^/:@]+)$#\1#p' <<<"$url")
  : "${last_repo:=${dir##*/}}"
}

# A path as one field of an output row.
cell() { tr '\t\n|' '???' <<<"$1" | sed 's/?$//'; }

# Prints why a path that does not resolve cannot be read, and nothing when there
# is nothing to read. BSD `ls -L` and `find -L` do not report the reason.
unresolved() {
  local reason
  reason=$( { : < "$1"; } 2>&1 )
  case "$reason" in
    *": No such file or directory"|*": Not a directory") ;;
    *) printf '%s\n' "$1: ${reason##*: }" ;;
  esac
}

# Links are not followed below a --root: one can lead to / or to a home
# directory. $1 name for messages; reads the NUL-separated list $work/links.
check_links() {
  local link target dir count=0 first=""
  while IFS= read -r -d '' link; do
    if [ ! -e "$link" ]; then unresolved "$link" >> "$work/err"; continue; fi
    [ -f "$link" ] || [ -d "$link" ] || continue
    target=$(readlink -f "$link" 2>/dev/null)
    for dir in "${roots[@]}"; do
      case "$target" in "${dir%/}"/*|"$dir") continue 2 ;; esac
    done
    count=$((count + 1))
    : "${first:=$link}"
    field NOT_FOLLOWED "$(cell "$link")|$(cell "$target")"
  done < "$work/links"
  [ "$count" = 0 ] || issue WARN not_followed "$count links in $1 lead out of every --root, first: $first"
}

# Reads the NUL-separated file list $work/files. $1 tier, $2 name for messages.
search_files() {
  local tier="$1" scope="$2" file match found=false
  : > "$work/candidates"
  if [ -s "$work/files" ]; then
    # One pass over everything for any term; rg only makes that pass faster. An
    # empty list must not get here: xargs would run rg on the current directory.
    if command -v "$rg_bin" >/dev/null 2>&1; then
      xargs -0 "$rg_bin" --no-config --files-with-matches --fixed-strings --null "${patterns[@]}" -- < "$work/files"
    else
      xargs -0 grep -lIF --null "${patterns[@]}" -- < "$work/files"
    fi > "$work/candidates" 2>>"$work/err"
  fi
  if [ -s "$work/candidates" ]; then
    for control in "${controls[@]}"; do
      if [ -n "$(xargs -0 grep -lIF -e "$control" -- < "$work/candidates" 2>/dev/null | head -1)" ]; then found=true; break; fi
    done
    for term in "${terms[@]}"; do
      # -o keeps the rest of the line out of the pipe.
      while IFS= read -r -d '' file && IFS= read -r match; do
        repo_of "$file"
        printf '%s\t%s\t%s\t%s\t%s\n' "$last_repo" "$(cell "$file")" "${match%%:*}" "$tier" "$term"
      done < <(xargs -0 grep -onHIF --null -e "$term" -- < "$work/candidates" 2>>"$work/err") >> "$work/rows"
    done
  fi
  # GNU find names a symlink loop, which leads to files already listed. Anchored:
  # an unreadable path can have "loop" in its name.
  grep -v '^find: File system loop detected; ' "$work/err" | sort -u > "$work/unread"
  [ ! -s "$work/unread" ] || issue WARN unreadable "$(grep -c '' "$work/unread") files or directories in $scope, first: $(head -1 "$work/unread")"
  [ "$found" = true ] || issue ERROR control_missing "$scope: no --control term found, so a missing match proves nothing"
}

if [ "${#roots[@]}" -gt 0 ]; then
  field TIER_CLONES searched
  field CLONES_EXCLUDED "$CLONES_EXCLUDED"
  prune=(-path '*/.claude/worktrees')
  for name in $CLONES_EXCLUDED; do
    case "$name" in */*) ;; *) prune+=(-o -name "$name") ;; esac
  done
  for root in "${roots[@]}"; do
    : > "$work/links"
    # BSD find skips, without a message, what is in a directory it may list but
    # not search.
    # shellcheck disable=SC2016  # expanded by the inner sh
    find "$root" \( "${prune[@]}" \) -prune -o -type f -print0 \
      -o -type d -exec sh -c 'for d; do [ ! -r "$d" ] || [ -x "$d" ] || echo "$d: no search permission" >&2; done' sh {} + \
      -o -type l -exec sh -c 'printf "%s\0" "$@" >> "$0"' "$work/links" {} + > "$work/files" 2>"$work/err"
    check_links "root $root"
    search_files clone "root $root"
  done
else
  field TIER_CLONES not_searched
  issue WARN tier_not_searched "local clones: no --root given"
fi

config_paths=() config_names=""
: > "$work/err"
for name in $CONFIG_ENTRIES; do
  if [ -e "$home_dir/$name" ]; then config_paths+=("$home_dir/$name"); config_names="$config_names $name"
  else unresolved "$home_dir/$name" >> "$work/err"; fi
done
if [ "${#config_paths[@]}" -gt 0 ]; then
  field TIER_CONFIG searched
  field CONFIG_SEARCHED "${config_names# }"
  field CONFIG_EXCLUDED "$CONFIG_EXCLUDED .git node_modules"
  prune=(-name .git -o -name node_modules)
  for name in $CONFIG_EXCLUDED; do prune+=(-o -path "$home_dir/$name"); done
  # -L: dotfile managers link config directories into place. What is still a link
  # then does not resolve.
  : > "$work/links"
  # shellcheck disable=SC2016  # expanded by the inner sh
  find -L "${config_paths[@]}" \( "${prune[@]}" \) -prune -o -type f -print0 \
    -o -type l -exec sh -c 'printf "%s\0" "$@" >> "$0"' "$work/links" {} + > "$work/files" 2>>"$work/err"
  while IFS= read -r -d '' link; do unresolved "$link"; done < "$work/links" >> "$work/err"
  search_files config "user-level config"
else
  field TIER_CONFIG not_searched
  issue WARN tier_not_searched "user-level config: none of the known files exist under $home_dir"
fi

# --- GitHub code search -------------------------------------------------------------
planned=0 made=0 hits="" total=0 partial=false
# The API allows 10 code searches a minute, so a longer run is spaced out.
# `gh search code` escapes the quotes of an exact phrase and then misses most
# matches without an error, so the query goes to the API as written.
code_search() { # owner term limit; sets $hits, $total and $partial
  local reply
  if [ "$planned" -gt 10 ] && [ "$made" -gt 0 ]; then sleep 7; fi
  made=$((made + 1))
  reply=$(gh api -X GET search/code -f "q=\"$2\" user:$1" -f "per_page=$3" \
    --jq '"\(.total_count) \(.incomplete_results)", (.items[] | [.repository.full_name, .path] | @tsv)' 2>"$work/err") || return 1
  hits=$(tail -n +2 <<<"$reply")
  read -r total partial <<<"$(head -1 <<<"$reply")"
}
search_owner() {
  local owner="$1" found=false listed
  for control in "${controls[@]}"; do
    code_search "$owner" "$control" 1 || return 1
    if [ -n "$hits" ]; then found=true; break; fi
  done
  [ "$found" = true ] || issue ERROR control_missing "owner $owner: no --control term found, so a missing match proves nothing"
  for term in "${terms[@]}"; do
    code_search "$owner" "$term" 100 || return 1
    [ "$partial" = false ] || issue WARN truncated "owner $owner, $term: GitHub reports an incomplete search"
    listed=$(grep -c . <<<"$hits")
    [ "$total" -le "$listed" ] || issue WARN truncated "owner $owner, $term: the first $listed of $total matches are listed"
    [ -n "$hits" ] || continue
    while IFS="$TAB" read -r repo file; do
      printf '%s\t%s\t-\tcode-search\t%s\n' "$repo" "$file" "$term"
    done <<<"$hits" >> "$work/rows"
  done
}
if [ "${#owners[@]}" -gt 0 ]; then
  planned=$(( ${#owners[@]} * (${#terms[@]} + ${#controls[@]}) ))
  tier=searched
  for owner in "${owners[@]}"; do
    if ! search_owner "$owner"; then
      tier=failed
      issue ERROR tier_failed "code search stopped at owner $owner: $(tail -1 "$work/err")"
      break
    fi
  done
  field TIER_CODE_SEARCH "$tier"
else
  field TIER_CODE_SEARCH not_searched
  issue WARN tier_not_searched "code search: no --owner given"
fi

# --- rows -----------------------------------------------------------------------------
sort -t "$TAB" -k4,4 -k1,1 -k2,2 -k3,3n -k5,5 -u "$work/rows" > "$work/sorted"
field HIT_COUNT "$(grep -c . "$work/sorted")"
fields="$fields$(tr '\t' '|' < "$work/sorted" | sed 's/^/HIT=/')"
[ -s "$work/sorted" ] && fields="$fields$NL"
finish 1
