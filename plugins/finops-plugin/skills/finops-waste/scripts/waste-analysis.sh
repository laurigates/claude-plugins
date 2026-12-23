#!/usr/bin/env bash
# Waste Analysis
# Identifies GitHub Actions waste patterns: skipped runs, bot triggers,
# duplicate runs, high-frequency workflows, and gaps in the workflow files.
# Usage: bash waste-analysis.sh [repo]
#
# Args:
#   repo  Repository in owner/name format (default: current repo)
#
# Run statistics come from the newest 100 runs. The workflow-file section reads
# .github/workflows in the current directory, so it is skipped when the target
# repo is not the checkout's own.

# shellcheck disable=SC2016  # jq expressions use $ for variable references, not shell expansion
set -euo pipefail

HERE=$(gh repo view --json nameWithOwner --jq '.nameWithOwner' 2>/dev/null) || HERE=""
REPO="${1:-$HERE}"
if [[ -z "$REPO" ]]; then
  echo "No repository: pass owner/name, or run inside a GitHub checkout" >&2
  exit 1
fi
echo "=== Waste Analysis: $REPO ==="
echo ""

echo "=== Skipped Runs ==="
SKIPPED_DATA=$(gh api "/repos/$REPO/actions/runs?per_page=100" \
  --jq '{
    total: (.workflow_runs | length),
    skipped: [.workflow_runs[] | select(.conclusion == "skipped")] | length,
    by_workflow: ([.workflow_runs[] | select(.conclusion == "skipped")] |
                  group_by(.name) |
                  map({workflow: .[0].name, count: length}) |
                  sort_by(-.count))
  }')

echo "$SKIPPED_DATA" | jq -r '"Total runs: \(.total)\nSkipped: \(.skipped) (\(if .total > 0 then (.skipped * 100 / .total | floor) else 0 end)%)"'
echo ""
echo "By workflow:"
echo "$SKIPPED_DATA" | jq -r '.by_workflow[] | "  \(.workflow): \(.count) skipped"'

echo ""
echo "=== Bot-Triggered Runs ==="
gh api "/repos/$REPO/actions/runs?per_page=100" \
  --jq '{
    total: (.workflow_runs | length),
    bot_triggered: [.workflow_runs[] | select(.triggering_actor.type == "Bot")] | length,
    bots: ([.workflow_runs[] | select(.triggering_actor.type == "Bot")] |
           group_by(.triggering_actor.login) |
           map({bot: .[0].triggering_actor.login, count: length}) |
           sort_by(-.count))
  } |
  "Bot-triggered: \(.bot_triggered)/\(.total) runs\n\nBy bot:\(.bots | map("\n  \(.bot): \(.count) runs") | join(""))"'

echo ""
echo "=== Potential Duplicate Runs ==="
gh api "/repos/$REPO/actions/runs?per_page=100" \
  --jq '.workflow_runs | group_by(.head_sha) |
        map(select(length > 1)) |
        map({
          sha: .[0].head_sha[0:7],
          runs: length,
          workflows: [.[].name] | unique
        }) |
        .[0:5][] |
        "  Commit \(.sha): \(.runs) runs (\(.workflows | join(", ")))"'

echo ""
echo "=== High-Frequency Workflows ==="
gh api "/repos/$REPO/actions/runs?per_page=100" \
  --jq '.workflow_runs | group_by(.name) |
        map(select(length > 30)) |
        map({workflow: .[0].name, count: length}) |
        sort_by(-.count)[] |
        "  \(.workflow): \(.count) runs in sample - review trigger conditions"'

echo ""
echo "=== Workflow File Analysis ==="
lc() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; } # the ,, expansion needs bash 4
if [[ "$(lc "$REPO")" != "$(lc "$HERE")" || ! -d .github/workflows ]]; then
  echo "  skipped: $REPO is not the current checkout, or it has no .github/workflows"
  exit 0
fi

shopt -s nullglob
for f in .github/workflows/*.yml .github/workflows/*.yaml; do
  issues=""
  # Comments are dropped so a commented-out key does not count as present.
  body=$(grep -vE '^[[:space:]]*#' "$f" || true)
  has() { grep -qE "$1" <<<"$body"; }

  has 'concurrency:' || issues+="missing-concurrency "
  if has '(^|[^_[:alnum:]])(push|pull_request)([^_[:alnum:]]|$)' && ! has '^[[:space:]]+paths(-ignore)?:'; then
    issues+="no-path-filter "
  fi
  has 'github\.event\.sender\.type|github\.(triggering_)?actor' || issues+="no-bot-filter "
  if has '(^|[^_[:alnum:]])pull_request([^_[:alnum:]]|$)' && ! has 'cancel-in-progress:'; then
    issues+="no-cancel-in-progress "
  fi
  echo "  ${f##*/}: ${issues:-OK}"
done
