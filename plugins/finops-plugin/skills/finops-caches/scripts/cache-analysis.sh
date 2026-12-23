#!/usr/bin/env bash
# Cache Analysis
# Analyzes GitHub Actions cache usage: size breakdown, key patterns,
# branch distribution, stale cache detection.
# Usage: bash cache-analysis.sh [repo|org:orgname]
#
# Modes:
#   repo        Per-repo analysis (default: current repo)
#   org:orgname Org-wide top repos by cache size

# shellcheck disable=SC2016  # jq expressions use $ for variable references, not shell expansion
set -euo pipefail

ARG="${1:-$(gh repo view --json nameWithOwner --jq '.nameWithOwner')}"

# On an HTTP error `gh api` prints the error body on stdout. Print only successes.
api() {
  local out
  out=$(gh api "$@" 2>/dev/null) || return 1
  printf '%s\n' "$out"
}

# === Org-wide mode ===
if [[ "$ARG" == org:* ]]; then
  ORG="${ARG#org:}"
  echo "=== Org Cache Usage: $ORG ==="
  api "/orgs/$ORG/actions/cache/usage" \
    --jq '"Total: \(.total_active_caches_count) caches, \(.total_active_caches_size_in_bytes / 1048576 | floor)MB"' ||
    { echo "  (not readable: not an organization, or no org admin access)"; exit 1; }

  echo ""
  echo "=== Top Repos by Cache Size ==="
  api --paginate "/orgs/$ORG/actions/cache/usage-by-repository?per_page=100" \
    --jq '.repository_cache_usages[] | [.active_caches_size_in_bytes, .active_caches_count, .full_name] | @tsv' |
    sort -rn | awk -F'\t' '$1 > 0 && ++n <= 15 { printf "  %s: %d caches, %dMB\n", $3, $2, $1 / 1048576 }'
  exit 0
fi

# === Per-repo mode ===
REPO="$ARG"
echo "=== Cache Analysis: $REPO ==="
echo ""
echo "Summary:"
USAGE=$(api "/repos/$REPO/actions/cache/usage") ||
  { echo "  (not readable: check the repository name and your access)"; exit 1; }
# The size limit is 10 GB unless the owner raised it.
LIMIT_GB=$(api "/repos/$REPO/actions/cache/storage-limit" --jq '.max_cache_size_gb') || LIMIT_GB=10
jq -r --argjson gb "$LIMIT_GB" '
  "  \(.active_caches_count) caches, \(.active_caches_size_in_bytes / 1048576 | floor)MB used",
  "  \(.active_caches_size_in_bytes * 100 / ($gb * 1073741824) | floor)% of \($gb)GB limit"' <<<"$USAGE"

CACHES=$(api --paginate "/repos/$REPO/actions/caches?per_page=100" --jq '.actions_caches[]' | jq -s '.')

echo ""
echo "=== By Key Prefix ==="
jq -r '
  group_by(.key | split("-") | .[0:2] | join("-"))
  | map({prefix: (.[0].key | split("-") | .[0:2] | join("-")), count: length,
         size: (map(.size_in_bytes) | add)})
  | sort_by(-.size)[] | "  \(.prefix): \(.count) caches, \(.size / 1048576 | floor)MB"' <<<"$CACHES"

echo ""
echo "=== By Branch ==="
jq -r '
  group_by(.ref)
  | map({branch: (.[0].ref | sub("^refs/heads/"; "") | sub("^refs/pull/(?<n>[0-9]+)/.*"; "PR \(.n)")),
         count: length, size: (map(.size_in_bytes) | add)})
  | sort_by(-.size)[] | "  \(.branch): \(.count) caches, \(.size / 1048576 | floor)MB"' <<<"$CACHES"

echo ""
echo "=== Largest Caches ==="
jq -r 'sort_by(-.size_in_bytes)[0:10][] | "  \(.key[0:60]): \(.size_in_bytes / 1048576 | floor)MB"' <<<"$CACHES"

# Entries unused for 7 days are removed by GitHub at the default retention, so
# anything listed here means a longer retention period or a pending cleanup.
echo ""
echo "=== Stale Caches (not used for 7 days) ==="
CUTOFF=$(date -u -d '7 days ago' +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -v-7d +%Y-%m-%dT%H:%M:%SZ)
jq -r --arg cutoff "$CUTOFF" '
  map(select(.last_accessed_at < $cutoff))
  | "  \(length) stale caches, \((map(.size_in_bytes) | add // 0) / 1048576 | floor)MB reclaimable",
    "  Oldest: \(map(.last_accessed_at) | min // "none")"' <<<"$CACHES"

echo ""
echo "=== PR Branch Caches ==="
jq -r '
  map(select(.ref | startswith("refs/pull/")))
  | "  \(length) PR caches, \((map(.size_in_bytes) | add // 0) / 1048576 | floor)MB (check if PRs are merged/closed)"' <<<"$CACHES"
