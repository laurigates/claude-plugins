#!/usr/bin/env bash
# Compare Repos FinOps
# Compares GitHub Actions FinOps metrics across repositories of an owner.
# Usage: bash compare-repos.sh <org> [repo1 repo2 ...] [--limit N]
#
# Args:
#   org       GitHub organization or user name (required)
#   repos     Space-separated repo names (default: all repos of the owner)
#   --limit   Max repos for auto-discovery (default: 30)
#
# Run statistics cover the last 30 days. "Runs" is the API's total for that
# window; the outcome columns come from the newest 100 of those runs.

# shellcheck disable=SC2016  # jq expressions use $ for variable references, not shell expansion
set -euo pipefail

if [[ $# -eq 0 ]]; then
  echo "Usage: bash compare-repos.sh <org> [repo1 repo2 ...] [--limit N]"
  exit 1
fi

ORG="$1"
shift

LIMIT=30
REPOS=()
while [[ $# -gt 0 ]]; do
  case $1 in
    --limit)
      LIMIT="$2"
      shift 2
      ;;
    *)
      REPOS+=("${1#"$ORG"/}")
      shift
      ;;
  esac
done

# On an HTTP error `gh api` prints the error body on stdout, --jq or not, so
# `$(gh api ... || echo 0)` is the body followed by 0. Print only successes.
api() {
  local out
  out=$(gh api "$@" 2>/dev/null) || return 1
  printf '%s\n' "$out"
}

SINCE=$(date -u -d '30 days ago' +%Y-%m-%d 2>/dev/null || date -u -v-30d +%Y-%m-%d)

echo "=== FinOps Comparison: $ORG ==="
echo ""

# Discover repos if not specified
if [[ ${#REPOS[@]} -eq 0 ]]; then
  echo "Discovering repos (limit: $LIMIT)..."
  while IFS= read -r repo; do
    REPOS+=("$repo")
  done < <(gh repo list "$ORG" --json name --limit "$LIMIT" --jq '.[].name')
  echo "Found ${#REPOS[@]} repos"
  echo ""
fi
if [[ ${#REPOS[@]} -eq 0 ]]; then
  echo "No repositories found for $ORG"
  exit 1
fi

# One fetch per repo and endpoint; every section below reads these rows.
CACHE_ROWS=""   # repo<TAB>count<TAB>bytes
RUN_ROWS=""     # repo<TAB>runs<TAB>sampled<TAB>success<TAB>failed<TAB>skip%<TAB>fail%
UNREADABLE=()
for repo in "${REPOS[@]}"; do
  if row=$(api "/repos/$ORG/$repo/actions/cache/usage" \
    --jq '"\(.active_caches_count // 0)\t\(.active_caches_size_in_bytes // 0)"'); then
    CACHE_ROWS+="$repo"$'\t'"$row"$'\n'
  else
    UNREADABLE+=("$repo (cache)")
  fi
  if row=$(api "/repos/$ORG/$repo/actions/runs?per_page=100&created=%3E%3D$SINCE" \
    --jq '.total_count as $n | .workflow_runs | length as $s
          | ([.[] | select(.conclusion == "success")] | length) as $ok
          | ([.[] | select(.conclusion == "failure")] | length) as $bad
          | ([.[] | select(.conclusion == "skipped")] | length) as $skip
          | def pct($x): if $s > 0 then ($x * 100 / $s | floor) else 0 end;
            "\($n)\t\($s)\t\($ok)\t\($bad)\t\(pct($skip))\t\(pct($bad))"'); then
    RUN_ROWS+="$repo"$'\t'"$row"$'\n'
  else
    UNREADABLE+=("$repo (runs)")
  fi
done

echo "=== Cache Usage ==="
printf "%-40s %10s %12s\n" "Repository" "Caches" "Size (MB)"
printf "%-40s %10s %12s\n" "----------" "------" "---------"
sort -t$'\t' -k3 -n -r <<<"$CACHE_ROWS" | awk -F'\t' '$2 > 0 { printf "%-40s %10d %12d\n", $1, $2, $3 / 1048576 }'

echo ""
echo "=== Workflow Activity (last 30 days) ==="
printf "%-40s %8s %8s %8s %8s %10s\n" "Repository" "Runs" "Sampled" "Success" "Failed" "Skip Rate"
printf "%-40s %8s %8s %8s %8s %10s\n" "----------" "----" "-------" "-------" "------" "---------"
sort -t$'\t' -k2 -n -r <<<"$RUN_ROWS" | awk -F'\t' '$2 > 0 { printf "%-40s %8d %8d %8d %8d %9d%%\n", $1, $2, $3, $4, $5, $6 }'

echo ""
echo "=== Failure Rates (top 15) ==="
printf "%-40s %8s %8s %10s\n" "Repository" "Sampled" "Failed" "Rate"
printf "%-40s %8s %8s %10s\n" "----------" "-------" "------" "----"
sort -t$'\t' -k7 -n -r <<<"$RUN_ROWS" | awk -F'\t' '$5 > 0 && ++n <= 15 { printf "%-40s %8d %8d %9d%%\n", $1, $3, $5, $7 }'

echo ""
echo "=== Active Workflows ==="
printf "%-40s %10s\n" "Repository" "Workflows"
printf "%-40s %10s\n" "----------" "---------"
for repo in "${REPOS[@]}"; do
  count=$(gh workflow list --repo "$ORG/$repo" --limit 500 --json id --jq 'length' 2>/dev/null) || continue
  if [[ "${count:-0}" -gt 0 ]]; then
    printf "%-40s %10s\n" "$repo" "$count"
  fi
done

echo ""
echo "=== Summary ==="
awk -F'\t' -v n="${#REPOS[@]}" '{ s += $3 } END { printf "Total cache usage: %dMB across %d repos\n", s / 1048576, n }' <<<"$CACHE_ROWS"
echo ""
echo "Repos exceeding 1GB cache:"
awk -F'\t' '$3 > 1073741824 { printf "  %s: %dMB\n", $1, $3 / 1048576 }' <<<"$CACHE_ROWS"
echo ""
echo "Repos with >20% failure rate:"
awk -F'\t' '$7 > 20 { printf "  %s: %d%%\n", $1, $7 }' <<<"$RUN_ROWS"
if [[ ${#UNREADABLE[@]} -gt 0 ]]; then
  echo ""
  echo "Not readable (no access, or Actions disabled):"
  printf '  %s\n' "${UNREADABLE[@]}"
fi
