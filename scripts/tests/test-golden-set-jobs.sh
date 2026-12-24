#!/usr/bin/env bash
# Regression test for the one-job-per-canary golden-set sweep:
# .github/workflows/golden-set-evaluation.yml and
# scripts/join-golden-set-results.sh.
#
# The defect (#4031): one Claude step swept every eval-ready canary under a fixed
# 90-turn cap. Ten canaries need about 300 turns, so two monthly runs in a row
# stopped mid-sweep and filed no report.
#
# The gather step is EXTRACTED from the workflow and run against a fixture tree.
#
# Usage: bash scripts/tests/test-golden-set-jobs.sh
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
JOIN="$repo_root/scripts/join-golden-set-results.sh"
WF="$repo_root/.github/workflows/golden-set-evaluation.yml"

for tool in python3 jq; do
  command -v "$tool" >/dev/null || { echo "FATAL: $tool not found on PATH" >&2; exit 1; }
done
python3 -c 'import yaml' 2>/dev/null || { echo "FATAL: PyYAML is required to read the workflow" >&2; exit 1; }

pass=0; fail=0
check() { # <label> <expected> <actual>
  if [ "$2" = "$3" ]; then pass=$((pass + 1)); else
    echo "FAIL: $1: expected '$2', got '$3'" >&2; fail=$((fail + 1)); fi
}
field() { sed -n "s/^$2=//p" <<<"$1"; }
has() { grep -qF -- "$2" "$1" && echo yes || echo no; }

fx="$(mktemp -d)" && [ -d "$fx" ] || { echo "FATAL: mktemp -d failed" >&2; exit 1; }
trap 'rm -rf "$fx"' EXIT

# --- The gather step: one matrix entry per eval-ready canary ---
python3 - "$WF" "$fx" <<'PY' || exit 1
import json, sys, yaml
wf, out = sys.argv[1:3]
jobs = yaml.safe_load(open(wf, encoding="utf-8"))["jobs"]
gather = [s for s in jobs["gather"]["steps"] if s.get("id") == "canaries"]
if len(gather) != 1:
    sys.exit(f"expected one gather step with id canaries, found {len(gather)}")
open(f"{out}/gather.sh", "w", encoding="utf-8").write(gather[0]["run"])
sweep, report = jobs["sweep"], jobs["report"]
claude = [s for s in sweep["steps"] if s.get("id") == "sweep"][0]["with"]
uploads = [s["with"]["name"] for s in sweep["steps"] if "upload-artifact" in str(s.get("uses"))]
download = [s["with"]["pattern"] for s in report["steps"] if "download-artifact" in str(s.get("uses"))]
publishes = lambda job: any("publish-agent-issue.sh" in str(s.get("run", "")) for s in job["steps"])
facts = {
    "matrix": sweep["strategy"]["matrix"],
    "fail_fast": sweep["strategy"]["fail-fast"],
    "prompt_all": "canary_report" in claude["prompt"],
    "prompt_one": "/evaluate:matrix ${{ matrix.skill }} " in claude["prompt"],
    "names_per_job": all("matrix.slug" in n for n in uploads) and len(uploads) == 2,
    "result_name": uploads[0],
    "pattern": download[0],
    "needs": ",".join(report["needs"]),
    "report_if": report["if"],
    "sweep_publishes": publishes(sweep),
    "report_publishes": publishes(report),
}
json.dump(facts, open(f"{out}/facts.json", "w", encoding="utf-8"))
PY
fact() { jq -r ".$1" "$fx/facts.json"; }

tree="$fx/tree"
mkdir -p "$tree/plugins/evaluate-plugin"
# p/s1..p/s4 plus q/s1, which shares a skill name with p/s1. p/s3 has no evals.
jq -n '{evalCoverageFloor: 1, canaries: [("p/s1","p/s2","p/s3","p/s4","q/s1") | {skill: ., pattern: "x"}]}' \
  > "$tree/plugins/evaluate-plugin/golden-set.json"
for ref in p/s1 p/s2 p/s4 q/s1; do
  mkdir -p "$tree/plugins/${ref%/*}/skills/${ref#*/}"
  echo '{"evals": []}' > "$tree/plugins/${ref%/*}/skills/${ref#*/}/evals.json"
done
(cd "$tree" && RUNNER_TEMP="$fx" GITHUB_OUTPUT="$fx/out" GITHUB_STEP_SUMMARY="$fx/summary" \
  bash "$fx/gather.sh" >/dev/null)
check "gather step exits 0" 0 $?
out="$(cat "$fx/out")"
matrix="$(field "$out" matrix)"
check "matrix holds every eval-ready canary" "p/s1,p/s2,p/s4,q/s1" "$(jq -r '[.include[].skill] | join(",")' <<<"$matrix")"
check "selected lists the same canaries" "p/s1,p/s2,p/s4,q/s1" "$(field "$out" selected)"
check "slugs are unique" 4 "$(jq '[.include[].slug] | unique | length' <<<"$matrix")"
check "slugs carry no slash" 0 "$(jq '[.include[].slug | select(contains("/"))] | length' <<<"$matrix")"

# --- The workflow's wiring ---
check "sweep takes its matrix from gather" '${{ fromJSON(needs.gather.outputs.matrix) }}' "$(fact matrix)"
check "one failed canary does not cancel the rest" false "$(fact fail_fast)"
check "a sweep job is told its own canary" true "$(fact prompt_one)"
check "a sweep job is not given the whole canary table" false "$(fact prompt_all)"
check "both artifacts are named per canary" true "$(fact names_per_job)"
check "result artifact name" 'golden-result-${{ matrix.slug }}' "$(fact result_name)"
check "the report downloads that name" 'golden-result-*' "$(fact pattern)"
check "the report waits for the sweep" gather,sweep "$(fact needs)"
check "the report runs after a failed sweep job" 2 \
  "$(fact report_if | grep -oF -e '!cancelled()' -e "needs.sweep.result != 'skipped'" | wc -l | tr -d ' ')"
check "sweep jobs publish nothing" false "$(fact sweep_publishes)"
check "the report job publishes" true "$(fact report_publishes)"

# --- The join ---
res="$fx/res"; body="$fx/body.md"
printf '| Canary |\n|---|\n| `p/s3` | no |\n' > "$fx/canaries.md"
put() { mkdir -p "$res/golden-result-$1"; printf '%s' "$2" > "$res/golden-result-$1/canary-result.md"; }
join() { bash "$JOIN" --selected p/s1,p/s2,q/s1 --results-dir "$res" \
  --canaries "$fx/canaries.md" --month 2027-01 --output "$body" "$@"; }

out="$(join)"; code=$?
check "no result at all exits 1" 1 "$code"
check "no result at all writes no body" no "$([ -e "$body" ] && echo yes || echo no)"

put p.s1 $'### `p/s1`\n\nalpha\n'
put p.s2 $' \n\t\n'
put q.s1 $'### `q/s1`\n\ngamma\n'
out="$(join --previous 40,41)"; code=$?
check "a missing canary still yields a report" 0 "$code"
check "a missing canary is a warning" WARN "$(field "$out" STATUS)"
check "a blank result counts as missing" 1 "$(field "$out" MISSING_COUNT)"
check "the body names it" yes "$(has "$body" '- `p/s2`: its job wrote no result')"
check "the body links the latest previous report" yes "$(has "$body" 'still in #41.')"
check "the body holds the first result" yes "$(has "$body" alpha)"
check "the body holds the last result" yes "$(has "$body" gamma)"
check "the body carries the coverage table" yes "$(has "$body" '| `p/s3` | no |')"

put p.s2 $'### `p/s2`\n\nbeta\n'
out="$(join)"
check "all results: OK" OK "$(field "$out" STATUS)"
check "all results: nothing listed as missing" no "$(has "$body" '### No result')"
check "results follow golden-set order" "p/s1 p/s2 q/s1 " "$(sed -n 's/^### `\(.*\)`$/\1/p' "$body" | tr '\n' ' ')"
bash "$JOIN" --month 2027-01 >/dev/null 2>&1
check "missing arguments exit 2" 2 $?

echo "test-golden-set-jobs: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
