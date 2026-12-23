#!/usr/bin/env bash
# Aggregate benchmark results across all skills in a plugin.
#
# Usage: ./plugins/evaluate-plugin/scripts/aggregate_benchmark.sh <plugin-name>
# Reads:  plugins/<plugin-name>/skills/*/eval-results/benchmark.json
# Writes: plugins/<plugin-name>/eval-results/plugin-benchmark.json

# shellcheck disable=SC2016  # jq expressions use $ for variable references, not shell expansion
set -euo pipefail

plugin_name="${1:?Usage: aggregate_benchmark.sh <plugin-name>}"
plugin_name="${plugin_name#plugins/}"
# A plugin is named, not located: its directory is plugins/<name> in a
# marketplace that keeps them there, else <name> at the root.
plugin_path="$plugin_name"
[ ! -d "plugins/$plugin_name" ] || plugin_path="plugins/$plugin_name"

if [ ! -d "$plugin_path/skills" ]; then
  echo "Error: $plugin_path/skills directory not found" >&2
  exit 1
fi

# Count total skills
total_skills=$(find "$plugin_path/skills" -name "SKILL.md" -maxdepth 3 | wc -l)

# Find all benchmark files
benchmark_files=()
while IFS= read -r -d '' f; do
  benchmark_files+=("$f")
done < <(find "$plugin_path/skills" -path "*/eval-results/benchmark.json" -print0 2>/dev/null)

evaluated_count=${#benchmark_files[@]}

if [ "$evaluated_count" -eq 0 ]; then
  echo "No benchmark results found in $plugin_path/skills/*/eval-results/"
  exit 0
fi

# Build per-skill summaries
skill_entries=""
total_pass_rate=0
passing=0
partial=0
failing=0

for bf in "${benchmark_files[@]}"; do
  skill_dir=$(dirname "$(dirname "$bf")")
  skill_name=$(basename "$skill_dir")
  skill_path="$skill_dir/SKILL.md"

  mean_pass_rate=$(jq -r '.summary.with_skill.mean_pass_rate // 0' "$bf")
  num_evals=$(jq -r '.metadata.num_evals // 0' "$bf")

  # Determine status
  status="FAIL"
  # jq, not bc: bc is missing from many images, and its fallback scored 0.
  # The epsilon keeps 0.58 * 100 (57.99… in floating point) at 58.
  pct_int=$(jq -n --argjson r "$mean_pass_rate" '$r * 100 + 1e-9 | floor')
  if [ "$pct_int" -ge 80 ]; then
    status="PASS"
    passing=$((passing + 1))
  elif [ "$pct_int" -ge 50 ]; then
    status="PARTIAL"
    partial=$((partial + 1))
  else
    failing=$((failing + 1))
  fi

  total_pass_rate=$(jq -n --argjson t "$total_pass_rate" --argjson r "$mean_pass_rate" '$t + $r')

  entry=$(jq -n \
    --arg sn "$skill_name" \
    --arg sp "$skill_path" \
    --argjson ne "$num_evals" \
    --argjson mpr "$mean_pass_rate" \
    --arg st "$status" \
    '{skill_name: $sn, skill_path: $sp, num_evals: $ne, mean_pass_rate: $mpr, status: $st}')

  if [ -z "$skill_entries" ]; then
    skill_entries="$entry"
  else
    skill_entries="$skill_entries,$entry"
  fi
done

# Compute overall pass rate
if [ "$evaluated_count" -gt 0 ]; then
  overall_pass_rate=$(jq -n --argjson t "$total_pass_rate" --argjson n "$evaluated_count" '$t / $n')
else
  overall_pass_rate=0
fi

# Write plugin benchmark
mkdir -p "$plugin_path/eval-results"
timestamp=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

jq -n \
  --arg pn "$plugin_name" \
  --arg ts "$timestamp" \
  --argjson se "$evaluated_count" \
  --argjson st "$total_skills" \
  --argjson opr "$overall_pass_rate" \
  --argjson sp "$passing" \
  --argjson spt "$partial" \
  --argjson sf "$failing" \
  --argjson skills "[$skill_entries]" \
  '{
    metadata: {
      plugin_name: $pn,
      timestamp: $ts,
      skills_evaluated: $se,
      skills_total: $st
    },
    skills: $skills,
    summary: {
      overall_pass_rate: $opr,
      skills_passing: $sp,
      skills_partial: $spt,
      skills_failing: $sf
    }
  }' > "$plugin_path/eval-results/plugin-benchmark.json"

echo "Plugin benchmark written to $plugin_path/eval-results/plugin-benchmark.json"
echo "Skills evaluated: $evaluated_count / $total_skills"
echo "Overall pass rate: $(jq -n --argjson r "$overall_pass_rate" '$r * 100 | round')%"
