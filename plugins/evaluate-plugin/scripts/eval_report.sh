#!/usr/bin/env bash
# Generate a formatted markdown report from benchmark data.
#
# Usage: ./plugins/evaluate-plugin/scripts/eval_report.sh <benchmark.json>
# Output: Formatted markdown report to stdout

# shellcheck disable=SC2016  # jq expressions use $ for variable references, not shell expansion
set -euo pipefail

benchmark_file="${1:?Usage: eval_report.sh <benchmark.json>}"

if [ ! -f "$benchmark_file" ]; then
  echo "Error: $benchmark_file not found" >&2
  exit 1
fi

# Percentages go through jq, which this script needs anyway: bc is missing from
# many images, and its fallback printed 0% for every rate.
pct() { jq -rn --arg r "$1" '($r | tonumber? // null) | if . == null then "N/A" else "\(. * 100 | round)%" end'; }
signed_pct() { jq -rn --arg r "$1" '($r | tonumber? // null) | if . == null then "N/A" else (. * 100 | round) | (if . >= 0 then "+" else "" end) + "\(.)%" end'; }

# Detect file type: skill-level or plugin-level
if jq -e '.skills' "$benchmark_file" >/dev/null 2>&1; then
  # Plugin-level benchmark
  plugin_name=$(jq -r '.metadata.plugin_name' "$benchmark_file")
  timestamp=$(jq -r '.metadata.timestamp' "$benchmark_file")
  evaluated=$(jq -r '.metadata.skills_evaluated' "$benchmark_file")
  total=$(jq -r '.metadata.skills_total' "$benchmark_file")
  overall=$(jq -r '.summary.overall_pass_rate' "$benchmark_file")
  overall_pct=$(pct "$overall")

  echo "## Plugin Evaluation Report: $plugin_name"
  echo ""
  echo "**Generated**: $timestamp"
  echo "**Skills evaluated**: $evaluated / $total"
  echo "**Overall pass rate**: ${overall_pct}"
  echo ""
  echo "| Skill | Evals | Pass Rate | Status |"
  echo "|-------|-------|-----------|--------|"

  jq -r '.skills[] | "| \(.skill_name) | \(.num_evals) | \(.mean_pass_rate * 100 | round)% | \(.status) |"' "$benchmark_file"

  echo ""
  echo "### Summary"
  echo ""
  passing=$(jq -r '.summary.skills_passing' "$benchmark_file")
  partial=$(jq -r '.summary.skills_partial' "$benchmark_file")
  failing=$(jq -r '.summary.skills_failing' "$benchmark_file")
  echo "- Passing (>=80%): $passing"
  echo "- Partial (50-79%): $partial"
  echo "- Failing (<50%): $failing"

else
  # Skill-level benchmark
  skill_path=$(jq -r '.metadata.skill_path' "$benchmark_file")
  timestamp=$(jq -r '.metadata.timestamp' "$benchmark_file")
  num_evals=$(jq -r '.metadata.num_evals' "$benchmark_file")
  num_runs=$(jq -r '.metadata.num_runs_per_eval' "$benchmark_file")

  echo "## Evaluation Report: $skill_path"
  echo ""
  echo "**Generated**: $timestamp"
  echo "**Eval cases**: $num_evals"
  echo "**Runs per eval**: $num_runs"
  echo ""

  # Summary table
  ws_rate=$(jq -r '.summary.with_skill.mean_pass_rate // "N/A"' "$benchmark_file")
  ws_dur=$(jq -r '.summary.with_skill.mean_duration_ms // "N/A"' "$benchmark_file")

  has_baseline=$(jq -r '.summary.baseline.mean_pass_rate != null' "$benchmark_file")

  if [ "$has_baseline" = "true" ]; then
    bl_rate=$(jq -r '.summary.baseline.mean_pass_rate' "$benchmark_file")
    bl_dur=$(jq -r '.summary.baseline.mean_duration_ms' "$benchmark_file")
    delta_rate=$(jq -r '.summary.delta.pass_rate_improvement' "$benchmark_file")
    delta_dur=$(jq -r '.summary.delta.duration_overhead_ms' "$benchmark_file")

    ws_pct=$(pct "$ws_rate")
    bl_pct=$(pct "$bl_rate")
    delta_pct=$(signed_pct "$delta_rate")

    echo "| Metric | With Skill | Baseline | Delta |"
    echo "|--------|-----------|----------|-------|"
    echo "| Pass Rate | ${ws_pct} | ${bl_pct} | ${delta_pct} |"
    echo "| Duration | ${ws_dur}ms | ${bl_dur}ms | ${delta_dur}ms |"
  else
    ws_pct=$(pct "$ws_rate")
    echo "| Metric | Value |"
    echo "|--------|-------|"
    echo "| Pass Rate | ${ws_pct} |"
    echo "| Duration | ${ws_dur}ms |"
  fi

  echo ""

  # Per-eval breakdown
  echo "### Per-Eval Results"
  echo ""
  echo "| Eval ID | Config | Pass Rate |"
  echo "|---------|--------|-----------|"

  # Mean over every run: the first run alone hides the variance --runs measures.
  jq -r '.results[]?
    | ([.runs[]?.grading.summary.pass_rate // empty]) as $r
    | "| \(.eval_id) | \(.config) | \(if ($r | length) == 0 then "N/A" else "\(($r | add / length) * 100 | round)%" end) |"' "$benchmark_file"
fi
