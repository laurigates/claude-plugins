#!/usr/bin/env bash
# Check that every mirrored contract fixture in this repo is byte-identical to
# its counterpart in another repository.
#
# Two repos that exchange a payload (a JSON response, an issue body, an event)
# each keep a copy of it as a test fixture: the producer asserts it renders the
# fixture, the consumer asserts it parses it. That is a consumer-driven
# contract without a broker, and it holds only while the two copies are equal.
# This script is the check that makes "change both together" enforceable.
#
# Manifest (default .github/contract-mirrors.tsv), one mirror per line,
# tab-separated, '#' starts a comment:
#   <local path>  <owner/repo>  <remote path>  [<ref>, default main]
#
# Usage:
#   contract-mirrors.sh [--project-dir <dir>] [--manifest <file>]
#
# Reads the remote file with `gh api` (GH_BIN overrides the binary), so the
# token in GH_TOKEN must be able to read the counterpart repository.
#
# Output: structured KEY=VALUE between === CONTRACT MIRRORS === markers.
# Exit 0 when every mirror matches, 1 on drift / missing file / fetch failure /
# an empty manifest, 2 on a usage error.

set -uo pipefail

proj_dir="."
manifest=""
while [ $# -gt 0 ]; do
  case "$1" in
    --project-dir | --manifest)
      [ $# -ge 2 ] || { echo "contract-mirrors.sh: $1 needs a value" >&2; exit 2; }
      if [ "$1" = --project-dir ]; then proj_dir="$2"; else manifest="$2"; fi
      shift 2 ;;
    -h | --help) sed -n '2,24p' "$0"; exit 0 ;;
    *) echo "contract-mirrors.sh: unknown argument: $1" >&2; exit 2 ;;
  esac
done

cd "$proj_dir" || { echo "contract-mirrors.sh: cannot cd to $proj_dir" >&2; exit 2; }
manifest="${manifest:-.github/contract-mirrors.tsv}"
gh_bin="${GH_BIN:-gh}"

work_dir="$(mktemp -d)"
[ -n "$work_dir" ] || { echo "contract-mirrors.sh: mktemp failed" >&2; exit 2; }
trap 'rm -rf "$work_dir"' EXIT

checked=0
matched=0
issue_lines=()

add_issue() { issue_lines+=("  - SEVERITY=ERROR TYPE=$1 FILE=$2 REMOTE=$3 MSG=$4"); }

if [ ! -f "$manifest" ]; then
  add_issue manifest_missing "$manifest" - "no manifest; list mirrors as <local>\\t<owner/repo>\\t<remote>[\\t<ref>]"
else
  line_no=0
  while IFS= read -r line || [ -n "$line" ]; do
    line_no=$((line_no + 1))
    line="${line%$'\r'}"
    line="${line%%#*}"
    [ -n "${line//[[:space:]]/}" ] || continue
    IFS=$'\t' read -r local_path remote_repo remote_path remote_ref <<<"$line"
    # A comment after the last field, or a trailing tab, leaves blanks behind.
    remote_path="${remote_path%"${remote_path##*[![:space:]]}"}"
    remote_ref="${remote_ref%"${remote_ref##*[![:space:]]}"}"
    remote_ref="${remote_ref:-main}"
    if [ -z "${local_path:-}" ] || [ -z "${remote_repo:-}" ] || [ -z "${remote_path:-}" ]; then
      add_issue bad_manifest_line "$manifest:$line_no" - "expected <local>\\t<owner/repo>\\t<remote>[\\t<ref>]"
      continue
    fi
    checked=$((checked + 1))
    remote_id="$remote_repo:$remote_path@$remote_ref"
    if [ ! -f "$local_path" ]; then
      add_issue local_missing "$local_path" "$remote_id" "local fixture does not exist"
      continue
    fi
    remote_copy="$work_dir/remote-$checked"
    if ! "$gh_bin" api -H 'Accept: application/vnd.github.raw' \
      "repos/$remote_repo/contents/$remote_path?ref=$remote_ref" >"$remote_copy" 2>"$work_dir/err"; then
      add_issue fetch_failed "$local_path" "$remote_id" "$(head -c 160 "$work_dir/err" | tr -s '\n' ' ')"
      continue
    fi
    if cmp -s "$local_path" "$remote_copy"; then
      matched=$((matched + 1))
    else
      changed="$(diff "$local_path" "$remote_copy" | grep -c '^[<>]' || true)"
      add_issue mirror_drift "$local_path" "$remote_id" "copies differ ($changed changed lines); land the change in both repos"
    fi
  done <"$manifest"
  if [ "$checked" -eq 0 ] && [ ${#issue_lines[@]} -eq 0 ]; then
    add_issue nothing_checked "$manifest" - "manifest lists no mirrors"
  fi
fi

issue_count=${#issue_lines[@]}
echo "=== CONTRACT MIRRORS ==="
echo "MANIFEST=$manifest"
echo "MIRRORS_CHECKED=$checked"
echo "MIRRORS_MATCHED=$matched"
if [ "$issue_count" -eq 0 ]; then
  echo "STATUS=OK"
else
  echo "STATUS=ERROR"
  first="${issue_lines[0]}"
  first_type="${first#*TYPE=}"; first_type="${first_type%% *}"
  first_file="${first#*FILE=}"; first_file="${first_file%% *}"
  reason="$first_type: $first_file"
  [ "$issue_count" -gt 1 ] && reason="$reason (+$((issue_count - 1)) more)"
  echo "REASON=$reason"
fi
echo "ISSUE_COUNT=$issue_count"
if [ "$issue_count" -gt 0 ]; then
  echo "ISSUES:"
  for issue_line in "${issue_lines[@]}"; do echo "$issue_line"; done
fi
echo "=== END CONTRACT MIRRORS ==="
[ "$issue_count" -eq 0 ]
