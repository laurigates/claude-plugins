#!/usr/bin/env bash
# Download the Claude Code changelog and keep the versions newer than one.
#
# Usage: fetch-changelog-slice.sh <last-checked-version>
#
# Prints KEY=VALUE lines: VERSIONS (newest first), NEW_COUNT and SLICE, the file
# to pass to analyze-changelog.sh --excerpt. STATUS=WARN when the changelog has
# no heading for the given version: the slice is then the whole changelog.
# A script, so that the skill needs no general curl or awk grant.
set -euo pipefail

URL="https://raw.githubusercontent.com/anthropics/claude-code/main/CHANGELOG.md"
last="${1:-}"
if [ $# -ne 1 ] || ! [[ $last =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Usage: fetch-changelog-slice.sh <last-checked-version>, such as 2.1.7" >&2
  exit 2
fi

work=$(mktemp -d)
if ! curl -fsSL "$URL" -o "$work/changelog.md"; then
  rm -rf "$work"
  echo "ERROR: could not download $URL" >&2
  exit 1
fi

# The newest version is first, so the slice is everything before the given one.
awk -v v="$last" '$1 == "##" && $2 == v { exit } { print }' "$work/changelog.md" >"$work/slice.md"
versions=$(awk '$1 == "##" { printf "%s%s", sep, $2; sep = " " }' "$work/slice.md")
count=$(wc -w <<<"$versions" | tr -d ' ')

echo "=== CHANGELOG SLICE ==="
echo "LAST_CHECKED=$last"
echo "NEW_COUNT=$count"
echo "VERSIONS=$versions"
echo "SLICE=$work/slice.md"
if cmp -s "$work/changelog.md" "$work/slice.md"; then
  echo "STATUS=WARN"
  echo "ISSUES:"
  echo "  - SEVERITY=WARN TYPE=version_not_found MSG=no heading for $last; the slice is the whole changelog"
else
  echo "STATUS=OK"
fi
echo "=== END CHANGELOG SLICE ==="
