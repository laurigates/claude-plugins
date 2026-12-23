#!/usr/bin/env bash
# Billing Summary
# Quick FinOps overview: org billing, cache usage, repo workflow stats, waste indicators.
# Usage: bash billing-summary.sh [org] [repo]
#
# Args:
#   org   GitHub organization or user name (default: current repo's org)
#   repo  Repository in owner/name format (default: current repo)

# shellcheck disable=SC2016  # jq expressions use $ for variable references, not shell expansion
set -euo pipefail

# On an HTTP error `gh api` prints the error body on stdout. Print only successes.
api() {
  local out
  out=$(gh api "$@" 2>/dev/null) || return 1
  printf '%s\n' "$out"
}

ORG="${1:-$(gh repo view --json owner --jq '.owner.login')}"
REPO="${2:-$(gh repo view --json nameWithOwner --jq '.nameWithOwner')}"

echo "=== Org Billing: $ORG ==="
# /settings/billing/actions returns HTTP 410 ("This endpoint has been moved").
# The old failure text blamed missing admin scope, which sent readers off to
# request a permission that would not have helped. /settings/billing/usage
# replaces it and returns per-repo line items rather than a flat summary.
#
# netAmount is the spend; grossAmount ignores the public-repo discount, so a
# repo can show a large gross and cost nothing. Without ?year=&month= the
# response covers an unmarked window, so ask for the current month.
KIND=orgs
[[ "$(api "/users/$ORG" --jq '.type')" == "User" ]] && KIND=users
MONTH=$(date -u +%Y-%m)
api "/$KIND/$ORG/settings/billing/usage?year=${MONTH%-*}&month=${MONTH#*-}" \
  --jq '[.usageItems[] | select(.product == "actions" and .unitType == "Minutes")]
        | "This month: \([.[].quantity] | add // 0 | floor) minutes  net $\([.[].netAmount] | add // 0 | .*100 | round / 100)  gross $\([.[].grossAmount] | add // 0 | .*100 | round / 100)"' \
  || echo "  (no billing data — needs org admin or billing-manager access, or the user scope for a personal account)"

echo ""
echo "=== Org Cache Usage ==="
api "/orgs/$ORG/actions/cache/usage" \
  --jq '"\(.total_active_caches_count) caches, \(.total_active_caches_size_in_bytes / 1024 / 1024 | floor)MB total"' \
  || echo "  (organizations only; requires org admin access)"

echo ""
echo "=== Repo: $REPO ==="

echo "Cache:"
api "/repos/$REPO/actions/cache/usage" \
  --jq '"  \(.active_caches_count) caches, \(.active_caches_size_in_bytes / 1024 / 1024 | floor)MB"' || echo "  (not readable)"

echo ""
echo "Workflows (last 30 days, newest 100 runs):"
SINCE=$(date -u -d '30 days ago' +%Y-%m-%d 2>/dev/null || date -u -v-30d +%Y-%m-%d)
RUNS=$(api "/repos/$REPO/actions/runs?per_page=100&created=%3E%3D$SINCE") || { echo "  (not readable)"; exit 1; }
jq -r '.workflow_runs | group_by(.name) |
        map({name: .[0].name, runs: length,
             success: ([.[] | select(.conclusion == "success")] | length),
             failure: ([.[] | select(.conclusion == "failure")] | length),
             skipped: ([.[] | select(.conclusion == "skipped")] | length)}) |
        sort_by(-.runs)[] |
        "  \(.name): \(.runs) runs (\(.success) ok, \(.failure) fail, \(.skipped) skip)"' <<<"$RUNS"

echo ""
echo "=== Waste Indicators ==="
jq -r '"Skipped runs: \([.workflow_runs[] | select(.conclusion == "skipped")] | length)/\(.workflow_runs | length)"' <<<"$RUNS"

if [ -d ".github/workflows" ]; then
  MISSING_CONCURRENCY=0
  shopt -s nullglob
  for f in .github/workflows/*.yml .github/workflows/*.yaml; do
    if ! grep -q "concurrency:" "$f" 2>/dev/null; then
      MISSING_CONCURRENCY=$((MISSING_CONCURRENCY + 1))
    fi
  done
  shopt -u nullglob
  echo "Workflows missing concurrency: $MISSING_CONCURRENCY"
fi
