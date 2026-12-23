#!/usr/bin/env bash
# Regression tests for workflow-run-report.sh: the progress of a live Workflow
# run, and the readable result of a finished one. Every fixture is synthetic;
# real transcripts and results are private and must never be committed.
#
# Pinned here:
#   - the returned value is unwrapped whether it is an object or a JSON string,
#     from a task output file and from the harness's run summary alike;
#   - a dead agent's null row and a defect without a severity stay visible;
#   - an empty output file (what a live run has) is an ERROR that names the run
#     id as the next step, never "no result";
#   - the run id lookup is the one workflow-run-tally.sh uses.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPORT="$SCRIPT_DIR/../workflow-run-report.sh"
TALLY="$SCRIPT_DIR/../workflow-run-tally.sh"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../../../../.." && pwd)"
VALIDATOR="$REPO_ROOT/scripts/check-structured-output-contract.sh"
# Run the scripts under the bash that runs this test, so `/bin/bash <test>` on
# macOS exercises them on 3.2.
SH="${BASH:-bash}"

for tool in jq python3; do
  command -v "$tool" >/dev/null 2>&1 || { echo "SKIP: $tool not installed"; exit 0; }
done

T=$(mktemp -d) || { echo "mktemp failed" >&2; exit 1; }
if [ -z "$T" ] || [ ! -d "$T" ]; then echo "bad temp dir" >&2; exit 1; fi
T=$(cd -P -- "$T" && pwd -P) || { echo "cannot resolve temp dir" >&2; exit 1; }
trap 'rm -rf "$T"' EXIT
export TMPDIR="$T"
P="$T/projects"
export WORKFLOW_RUN_TALLY_PROJECTS_DIR="$P"

pass=0
fail=0
ok() { pass=$((pass + 1)); echo "PASS: $1"; }
bad() { fail=$((fail + 1)); echo "FAIL: $1"; printf '%s\n' "$OUT" | sed 's/^/    /'; }
expect_eq() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1 (expected '$2', got '$3')"; fi; }
expect_line() { if grep -qxF -- "$2" <<<"$OUT"; then ok "$1"; else bad "$1 (no line '$2')"; fi; }
expect_match() { if grep -qE -- "$2" <<<"$OUT"; then ok "$1"; else bad "$1 (no match /$2/)"; fi; }
expect_no() { if grep -qE -- "$2" <<<"$OUT"; then bad "$1 (unexpected /$2/)"; else ok "$1"; fi; }
field() { awk -v k="$1" 'index($0, k "=") == 1 { print substr($0, length(k) + 2); exit }' <<<"$OUT"; }
report() { OUT=$("$SH" "$REPORT" "$@" 2>&1); RC=$?; }
contract() { # contract LABEL — the captured block meets the output contract
  if [ ! -f "$VALIDATOR" ]; then return 0; fi
  local v
  if v=$(bash "$VALIDATOR" --validate <<<"$OUT" 2>&1); then ok "$1: output contract"; else bad "$1: output contract: $v"; fi
}
mk_run() { # mk_run SESSION RUN — create and echo one run directory
  local d="$P/-synthetic-project/$1/subagents/workflows/$2"
  mkdir -p "$d" && printf '%s' "$d"
}
started() { jq -cn --arg a "$1" --arg l "$2" --arg p "$3" '{type:"started", key:("k-" + $a), agentId:$a, label:$l, phase:$p}'; }
result() { jq -cn --arg a "$1" '{type:"result", key:("k-" + $a), agentId:$a, result:{}}'; }
age() { python3 -c 'import os,sys,time; t=time.time()-60*float(sys.argv[2]); os.utime(sys.argv[1],(t,t))' "$1" "$2"; }

echo "--- A: live run"
RUN=$(mk_run S-A wf_live-0001)
{
  echo '{"type":"launched"}'
  started a1 implement:alpha Implement
  started a2 implement:beta Implement
  result a1
  started a3 verify:alpha Verify
  printf '{"type":"star' # a journal caught mid-write
} > "$RUN/journal.jsonl"
for a in a1 a2 a3; do echo '{}' > "$RUN/agent-$a.jsonl"; done
# The newest file is neither the first nor the last in glob order.
age "$RUN/agent-a1.jsonl" 90
age "$RUN/agent-a2.jsonl" 7
age "$RUN/agent-a3.jsonl" 42
report wf_live-0001
expect_eq "A: exit 0" 0 "$RC"
expect_line "A: state" "STATE=running"
expect_line "A: started" "AGENTS_STARTED=3"
expect_line "A: finished" "AGENTS_FINISHED=1"
expect_line "A: newest label" "NEWEST_LABEL=verify:alpha"
expect_line "A: newest phase" "NEWEST_PHASE=Verify"
expect_line "A: minutes since the newest transcript write" "MINUTES_SINCE_WRITE=7"
expect_match "A: the quiet agent shows its own age" "LABEL=verify:alpha PHASE=Verify MINUTES_SINCE_WRITE=42$"
expect_no "A: a finished agent is not listed as unfinished" "LABEL=implement:alpha"
expect_match "A: says a long-running command also looks quiet" "^NOTE=.*long-running command"
expect_line "A: a live run is OK" "STATUS=OK"
contract A

echo "--- A2: started, nothing written yet"
RUN=$(mk_run S-A2 wf_live-0002)
started b1 plan Plan > "$RUN/journal.jsonl"
report wf_live-0002
expect_line "A2: unknown, never 0" "MINUTES_SINCE_WRITE=unknown"
expect_match "A2: per agent too" "LABEL=plan PHASE=Plan MINUTES_SINCE_WRITE=unknown"

echo "--- A3: no journal"
RUN=$(mk_run S-A3 wf_live-0003)
echo '{}' > "$RUN/agent-z1.jsonl"
report wf_live-0003
expect_line "A3: started count is unknown, never 0" "AGENTS_STARTED=unknown"
expect_match "A3: WARN" "^REASON=journal_unreadable: "
contract A3

echo "--- B: finished run, rows in the summary"
rows='{"rows":[
 {"unit":"alpha","branch":"feat/a","status":"REPAIRED_PASS","fix":{"decisions_for_user":[{"question":"Keep the | flag?","recommendation":"Yes"}]},
  "verdicts":[{"verdict":"fix-needed","new_defects":[{"severity":"critical"}]},
              {"verdict":"pass","new_defects":[{"severity":"minor"},{"severity":"major"},{"severity":"minor"},{"what":"no severity"}]}]},
 {"unit":"beta","branch":"feat/b","status":"UNVERIFIED","fix":{},"verdicts":[]},
 {"unit":"gamma","status":"PASS","fix":{"decisions_for_user":[]},"verdicts":[{"verdict":"pass","new_defects":[]}]}],
 "finalisePlan":[{"unit":"gamma","status":"x"}],"prs":[{"unit":"gamma","status":"opened"}]}'
RUN=$(mk_run S-B wf_done-0001)
{ started c1 implement:alpha Implement; result c1; } > "$RUN/journal.jsonl"
echo '{}' > "$RUN/agent-c1.jsonl"
mkdir -p "$P/-synthetic-project/S-B/workflows"
SUMMARY="$P/-synthetic-project/S-B/workflows/wf_done-0001.json"
jq -n --argjson r "$rows" '{runId:"wf_done-0001",status:"completed",agentCount:1,result:$r}' > "$SUMMARY"
report wf_done-0001 --out "$T/b.json"
expect_eq "B: exit 0" 0 "$RC"
expect_line "B: state" "STATE=completed"
expect_line "B: result file named" "RESULT_FILE=$T/b.json"
expect_eq "B: result.json is the unwrapped value" "$(jq -S . <<<"$rows")" "$(jq -S . "$T/b.json" 2>/dev/null)"
expect_line "B: table header" "| unit | status | verdict | defects | decisions |"
expect_line "B: the last verdict's defects, by severity" "| alpha | REPAIRED_PASS | pass | major:1 minor:2 unrated:1 | 1 |"
expect_line "B: no verdict prints - , not pass and not 0" "| beta | UNVERIFIED | - | - | - |"
expect_line "B: an empty defect list is 0" "| gamma | PASS | pass | 0 | 0 |"
expect_match "B: decision text" "^  - alpha: Keep the \| flag\? \(recommended: Yes\)$"
expect_line "B: row count" "ROW_COUNT=3"
contract B

echo "--- C: task output file, .result an object or a JSON string"
jq -n --argjson r "$rows" '{summary:"s",agentCount:2,logs:[],result:$r,workflowProgress:[]}' > "$T/obj.output"
jq -n --argjson r "$rows" '{summary:"s",agentCount:2,logs:[],result:($r|tojson),workflowProgress:[]}' > "$T/str.output"
report "$T/obj.output" --out "$T/c1.json"
obj_table=$(grep '^|' <<<"$OUT")
expect_eq "C: exit 0" 0 "$RC"
expect_line "C: object result has rows" "ROW_COUNT=3"
report "$T/str.output" --out "$T/c2.json"
expect_eq "C: a JSON string gives the same table" "$obj_table" "$(grep '^|' <<<"$OUT")"
expect_eq "C: and the same result.json" "$(jq -S . "$T/c1.json")" "$(jq -S . "$T/c2.json")"
report "$T/c2.json" --out "$T/c3.json"
expect_line "C: an already unwrapped result.json is read as is" "ROW_COUNT=3"
report "$T/obj.output"
f=$(field RESULT_FILE)
if [ -s "$f" ] && [ "$(basename "$f")" = result.json ]; then ok "C: default result.json is written under TMPDIR"; else bad "C: default result.json ('$f')"; fi
report "$T/obj.output" --out "$T/obj.output"
expect_eq "C: --out never overwrites the input" 2 "$RC"

echo "--- D: other result shapes"
jq -n '{agentCount:1,result:{fix:{a:1},verdict:{verdict:"pass"}}}' > "$T/keys.output"
report "$T/keys.output"
expect_line "D: no rows, so the top-level keys" "RESULT_KEYS=fix,verdict"
expect_no "D: no table" "^\|"
jq -n '{agentCount:1,result:"plain words"}' > "$T/text.output"
report "$T/text.output"
expect_line "D: text result" "RESULT_TYPE=string"
expect_eq "D: text result stays valid JSON" '"plain words"' "$(cat "$(field RESULT_FILE)")"
jq -n '{agentCount:3,result:[{id:"x",verdict:"confirmed",defects:["d"]},null,{unit:{id:"y"},verify:{verdict:"reject",defects:[]}}]}' > "$T/arr.output"
report "$T/arr.output"
expect_line "D: hand-written row, string verdict" "| x | - | confirmed | unrated:1 | - |"
expect_line "D: a dead agent's null row stays in the table" "| (row 2) | null | - | - | - |"
expect_line "D: unit object, verify object" "| y | - | reject | 0 | - |"
contract D

echo "--- E: killed run"
RUN=$(mk_run S-E wf_kill-0001)
{ started e1 review:one Review; started e2 review:two Review; result e2; } > "$RUN/journal.jsonl"
mkdir -p "$P/-synthetic-project/S-E/workflows"
jq -n '{status:"killed",agentCount:2,result:null,error:"Error: aborted\n at x"}' > "$P/-synthetic-project/S-E/workflows/wf_kill-0001.json"
report wf_kill-0001
expect_eq "E: exit 0" 0 "$RC"
expect_line "E: state" "STATE=killed"
expect_line "E: WARN" "STATUS=WARN"
expect_match "E: reason" "^REASON=run_not_completed: .*killed"
expect_match "E: the unfinished agent is named" "LABEL=review:one"
contract E

echo "--- F: errors"
report wf_none-0001
expect_eq "F: unknown run exits 1" 1 "$RC"
expect_match "F: run_not_found" "^REASON=run_not_found: "
contract F
: > "$T/empty.output"
report "$T/empty.output"
expect_eq "F: empty output exits 1" 1 "$RC"
expect_match "F: an empty output file points at the run id" "^REASON=output_empty: .*run id"
echo "not json" > "$T/bad.output"
report "$T/bad.output"
expect_match "F: not a workflow output" "^REASON=output_unreadable: "
report; expect_eq "F: no argument is a usage error" 2 "$RC"
report "../nope"; expect_eq "F: a missing path is a usage error" 2 "$RC"
report wf_done-0001 --bogus; expect_eq "F: unknown flag" 2 "$RC"

echo "--- G: lookup shared with the tally"
OUT=$("$SH" "$TALLY" wf_done-0001 2>&1)
expect_line "G: the tally finds the same run" "SESSION=S-B"
RUN=$(mk_run S-B2 wf_done-0001)
result c9 > "$RUN/journal.jsonl"
report wf_done-0001
expect_eq "G: a run id found in two sessions gives two blocks" 2 "$(grep -c '^=== WORKFLOW RUN REPORT ===$' <<<"$OUT")"

echo
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
