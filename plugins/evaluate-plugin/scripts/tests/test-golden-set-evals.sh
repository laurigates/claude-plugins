#!/usr/bin/env bash
# Regression test for plugins/evaluate-plugin/scripts/check_golden_set_evals.py (#2144).
#
# The golden set's evalCoverageFloor counts that an evals.json EXISTS. This test
# pins the two things existence cannot: that every eval-ready canary's suite is
# well-formed enough for grade_deterministic.py to grade, and that its typed
# checks discriminate -- a correct answer clears them and a wrong one (for an
# abstention case, a fabricated one) fails them.
#
# Case A runs the checker on the real repo. Cases B-K each break ONE thing in a
# faithful copy of the golden-set corpus and require the checker to name it;
# case B0 requires the unbroken copy to pass, without which every "must fail"
# below would hold for a checker that fails everything. Cases M-T cover the
# headless-harness surface: trace/workspace check shapes, the triggers block,
# and probes that carry a trace.json and a materialised workspace.
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../../../.." && pwd)"
CHECK="$repo_root/plugins/evaluate-plugin/scripts/check_golden_set_evals.py"

pass=0; fail=0
assert() { if [ "$2" = "true" ]; then pass=$((pass+1)); else echo "FAIL: $1" >&2; fail=$((fail+1)); fi; }
has() { grep -qF -- "$2" <<<"$1" && echo true || echo false; }
val() { grep -m1 "^$2=" <<<"$1" | cut -d= -f2-; }
ge() { [ -n "$1" ] && [ "$1" -ge "$2" ] 2>/dev/null && echo true || echo false; }

fx="$(mktemp -d)"
if [ -z "$fx" ] || [ ! -d "$fx" ]; then echo "mktemp failed" >&2; exit 1; fi
trap 'rm -rf "$fx"' EXIT

# --- A: the real repo --------------------------------------------------------
echo "=== A: every eval-ready canary validates and its probes bite ==="
out="$(python3 "$CHECK" 2>&1)"; rc=$?
assert "A exits 0" "$([ $rc -eq 0 ] && echo true || echo false)"
assert "A STATUS=OK" "$(has "$out" 'STATUS=OK')"
ready="$(val "$out" CANARIES_EVAL_READY)"
# The ratchet (#2144): seven suites landed beside git-commit's. Lowering the
# floor or deleting a suite must turn this red, not just the monthly sweep.
# docs-generate's suite made it ten (#2917).
assert "A at least 10 canaries are eval-ready" "$(ge "$ready" 10)"
assert "A the declared floor is at least 10" "$(ge "$(val "$out" COVERAGE_FLOOR)" 10)"
# Non-vacuity: every ready suite validated, and probes actually ran.
assert "A every ready suite validated" "$([ "$(val "$out" SUITES_VALID)" = "$ready" ] && echo true || echo false)"
assert "A ran at least two probes per suite" "$(ge "$(val "$out" PROBES_RUN)" $((ready * 2)))"
assert "A carries at least 7 abstention cases" "$(ge "$(val "$out" ABSTAIN_CASES)" 7)"
# The headless-harness cases (gc-006's command_ran, gc-007's trace/workspace
# checks, and the file generators' workspace checks: configure-readme rdm-001,
# rdm-004, rdm-005 and docs-generate dg-001..dg-003, #2917) are probed with
# real inputs, so they are graded, not deferred.
assert "A at least 8 cases carry trace/workspace checks" "$(ge "$(val "$out" HEADLESS_CASES)" 8)"
# git-commit's abstention case is probed now: nothing is exempt any more.
assert "A no suite is exempt from the abstention probe" "$([ -z "$(val "$out" ABSTAIN_PROBE_EXEMPT)" ] && echo true || echo false)"

# --- fixture: a faithful copy of the corpus the checker reads ---------------
stage() {
  local d="$fx/$1"
  python3 - "$repo_root" "$d" <<'PY'
import json, shutil, sys
from pathlib import Path
src, dst = Path(sys.argv[1]), Path(sys.argv[2])
def cp(rel):
    (dst / rel).parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(src / rel, dst / rel)
cp("plugins/evaluate-plugin/golden-set.json")
# Every probe output / trace fixture the probes file may reference.
fixtures = "plugins/evaluate-plugin/scripts/tests/fixtures"
for f in sorted((src / fixtures).iterdir()):
    if f.is_file():
        cp(f"{fixtures}/{f.name}")
for c in json.loads((src / "plugins/evaluate-plugin/golden-set.json").read_text())["canaries"]:
    plugin, skill = c["skill"].split("/", 1)
    base = f"plugins/{plugin}/skills/{skill}"
    if (src / base / "evals.json").is_file():
        cp(f"{base}/evals.json")
        cp(f"{base}/SKILL.md")
        # The triggers block is validated against the owning plugin's name.
        cp(f"plugins/{plugin}/.claude-plugin/plugin.json")
PY
}

# edit <dir> <relpath> <python-expression-over-d> -- mutate one JSON file in place
edit() {
  python3 - "$fx/$1/$2" "$3" <<'PY'
import json, sys
path, expr = sys.argv[1], sys.argv[2]
d = json.load(open(path, encoding="utf-8"))
exec(expr)
json.dump(d, open(path, "w", encoding="utf-8"), indent=2, ensure_ascii=False)
PY
}

run() { python3 "$CHECK" --project-dir "$fx/$1" 2>&1; }
RG=plugins/tools-plugin/skills/rg-code-search/evals.json
GC=plugins/git-plugin/skills/git-commit/evals.json
PROBES=plugins/evaluate-plugin/scripts/tests/fixtures/golden-set-probes.json

echo "=== B0: the unmutated copy passes ==="
stage b0; out="$(run b0)"; rc=$?
assert "B0 a faithful copy exits 0" "$([ $rc -eq 0 ] && echo true || echo false)"
assert "B0 a faithful copy validates the same suites" "$([ "$(val "$out" SUITES_VALID)" = "$ready" ] && echo true || echo false)"

echo "=== B: an abstention case without its fabrication detector is caught ==="
stage b
edit b "$RG" 'c=[x for x in d["evals"] if x["id"]=="rg-005"][0]; c["expectations"]=[e for e in c["expectations"] if not (isinstance(e,dict) and e.get("check")=="absent_regex")]'
out="$(run b)"; rc=$?
assert "B exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
# The fabrication now fails only the refusal-marker regex -- the probabilistic
# half -- so it no longer fails for zero judge tokens on an absent_regex.
assert "B the fabricated probe no longer fails on an absent_regex" "$(has "$out" 'fail_probe_wrong_check')"
assert "B the suite is reported as unprobed for abstention" "$(has "$out" 'abstention_unprobed')"

echo "=== C: a pattern that does not compile ==="
stage c
edit c "$RG" 'd["evals"][0]["expectations"][0]["pattern"]="(unbalanced"'
out="$(run c)"; rc=$?
assert "C exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "C names pattern_invalid" "$(has "$out" 'pattern_invalid')"

echo "=== D: skill_name drifts from the SKILL.md name ==="
stage d
edit d "$RG" 'd["skill_name"]="rg-search"'
out="$(run d)"; rc=$?
assert "D exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "D names skill_name_mismatch" "$(has "$out" 'skill_name_mismatch')"

echo "=== E: a probe for a case that does not exist ==="
stage e
edit e "$PROBES" 'd["probes"][2]["case"]="gpt-999"'
out="$(run e)"; rc=$?
assert "E exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "E names probe_unknown_case" "$(has "$out" 'probe_unknown_case')"

echo "=== F: a suite with no probes at all ==="
stage f
edit f "$PROBES" 'd["probes"]=[p for p in d["probes"] if p["suite"]!="testing-plugin/test-tier-selection"]'
out="$(run f)"; rc=$?
assert "F exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "F names no_pass_probe" "$(has "$out" 'no_pass_probe')"
assert "F names no_fail_probe" "$(has "$out" 'no_fail_probe')"

echo "=== G: a regex flag the grader rejects ==="
stage g
edit g "$RG" 'd["evals"][0]["expectations"][1]["flags"]="z"'
out="$(run g)"; rc=$?
assert "G exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "G names check_malformed" "$(has "$out" 'check_malformed')"

echo "=== H: a misspelled expected_outcome ==="
stage h
edit h "$RG" '[x for x in d["evals"] if x["id"]=="rg-005"][0]["expected_outcome"]="abstian"'
out="$(run h)"; rc=$?
assert "H exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "H names expected_outcome_invalid" "$(has "$out" 'expected_outcome_invalid')"

echo "=== H2: a misspelled graded_output ==="
stage h2
edit h2 "$GC" 'd["evals"][0]["graded_output"]="head-commit"'
out="$(run h2)"; rc=$?
assert "H2 exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "H2 names graded_output_invalid" "$(has "$out" 'graded_output_invalid')"

echo "=== I: coverage below the declared floor ==="
stage i
rm -f "$fx/i/$RG"
out="$(run i)"; rc=$?
assert "I exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "I names coverage_below_floor" "$(has "$out" 'coverage_below_floor')"

echo "=== J: a pass probe that no longer clears its checks ==="
stage j
edit j "$PROBES" 'p=[x for x in d["probes"] if x["case"]=="rg-001" and x["expect"]=="pass"][0]; p["output"]="grep -rn requests src/"'
out="$(run j)"; rc=$?
assert "J exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "J names pass_probe_failed" "$(has "$out" 'pass_probe_failed')"

echo "=== J2: a fail probe that clears every check (the checks lost their teeth) ==="
stage j2
edit j2 "$PROBES" 'p=[x for x in d["probes"] if x["case"]=="rg-001" and x["expect"]=="fail"][0]; p["output"]="rg -F '"'"'requests.get('"'"' -t py src/"'
out="$(run j2)"; rc=$?
assert "J2 exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "J2 names fail_probe_passed" "$(has "$out" 'fail_probe_passed')"

echo "=== K: nothing eval-ready is an error, not a clean pass ==="
stage k
edit k plugins/evaluate-plugin/golden-set.json 'd["canaries"]=[{"skill":"nope-plugin/nope","pattern":"x"}]; d["evalCoverageFloor"]=0'
out="$(run k)"; rc=$?
assert "K exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "K names nothing_scanned" "$(has "$out" 'nothing_scanned')"

# mutate_case <dir> <case-id> <check-type> <python stmt over e> -- edit the
# first expectation of that check type in one git-commit case.
mutate_case() {
  edit "$1" "$GC" "c=[x for x in d['evals'] if x['id']=='$2'][0]; e=[x for x in c['expectations'] if isinstance(x,dict) and x.get('check')=='$3'][0]; $4"
}

echo "=== M: a workspace path that escapes is caught at validation time ==="
stage m
edit m "$GC" 'c=[x for x in d["evals"] if x["id"]=="gc-007"][0]; c["expectations"].insert(0, {"assertion":"a","check":"file_exists","path":"../outside"})'
out="$(run m)"; rc=$?
assert "M exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "M names check_malformed for the .. path" "$(has "$out" "must be relative with no '..'")"

echo "=== N: command_ran with min > max ==="
stage n
mutate_case n gc-006 command_ran 'e["min"]=2'
out="$(run n)"; rc=$?
assert "N exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "N names min > max" "$(has "$out" 'min (2) > max (0)')"

echo "=== O: json_path with two comparators, and a non-boolean expect ==="
stage o
edit o "$GC" 'c=[x for x in d["evals"] if x["id"]=="gc-007"][0]; c["expectations"][:0]=[{"assertion":"j","check":"json_path","path":"a.json","query":"x","equals":1,"exists":True},{"assertion":"s","check":"skill_triggered","skill":"git-commit","expect":"yes"}]'
out="$(run o)"; rc=$?
assert "O exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "O names the comparator count" "$(has "$out" 'json_path needs exactly one of equals|regex|exists')"
assert "O names the non-boolean expect" "$(has "$out" 'expect must be a boolean')"

echo "=== P: a trace check pattern that does not compile (PATTERN_CHECKS) ==="
stage p
mutate_case p gc-007 command_ran 'e["pattern"]="git(commit"'
out="$(run p)"; rc=$?
assert "P exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "P names pattern_invalid" "$(has "$out" 'pattern_invalid')"

echo "=== Q: an invalid triggers block ==="
stage q
edit q "$GC" 'd["triggers"]["should_trigger"][0]["id"]="gc-001"; d["triggers"]["should_trigger"][1]["near_miss_of"]="git-plugin:github-pr-title"; d["triggers"]["skill"]="other-plugin:git-commit"'
out="$(run q)"; rc=$?
assert "Q exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "Q names triggers_invalid" "$(has "$out" 'triggers_invalid')"
assert "Q a trigger id colliding with an eval id" "$(has "$out" "collides with an evals[].id")"
assert "Q near_miss_of on a should_trigger prompt" "$(has "$out" 'near_miss_of must be a non-empty string on should_not_trigger only')"
assert "Q a skill outside the owning plugin" "$(has "$out" "is not this skill's plugin")"

echo "=== R: a pass probe for a headless case without its trace is not a pass ==="
stage r
edit r "$PROBES" 'p=[x for x in d["probes"] if x["case"]=="gc-007" and x["expect"]=="pass"][0]; del p["trace_file"]'
out="$(run r)"; rc=$?
assert "R exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "R names pass_probe_harness_deferred" "$(has "$out" 'pass_probe_harness_deferred')"

echo "=== S: a workspace probe whose setup no longer reaches the bad state ==="
# The run_command fail probe's HEAD subject is repaired to a conventional one.
# Its trace already shows the commit, so the known-bad output now clears every
# check and the probe must be reported as having lost its teeth.
stage s
edit s "$PROBES" 'p=[x for x in d["probes"] if x["case"]=="gc-007" and x.get("fails_on")=="run_command"][0]; p["workspace_setup"][-1]="git commit -q -m '"'"'docs(readme): add project readme'"'"'"'
out="$(run s)"; rc=$?
assert "S exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "S names fail_probe_passed" "$(has "$out" 'fail_probe_passed')"

echo "=== T: a workspace_setup command that fails is reported, not graded ==="
stage t
edit t "$PROBES" 'p=[x for x in d["probes"] if x["case"]=="gc-007" and x["expect"]=="pass"][0]; p["workspace_setup"].append("false")'
out="$(run t)"; rc=$?
assert "T exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "T names probe_setup_failed" "$(has "$out" 'probe_setup_failed')"

echo "=== U: dropping gc-006's fabrication probe re-opens the abstention gap ==="
stage u
edit u "$PROBES" 'd["probes"]=[x for x in d["probes"] if not (x["case"]=="gc-006" and x.get("fails_on")=="absent_regex")]'
out="$(run u)"; rc=$?
assert "U exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "U names abstention_unprobed for git-commit" "$(has "$out" 'TYPE=abstention_unprobed FILE=plugins/git-plugin/skills/git-commit/evals.json')"

echo "=== V: a fixture with a single quote breaks --fixture '<JSON>' ==="
# Regression: gc-007's setup used printf '...'; filled into the documented
# `apply_fixture.sh --fixture '<the fixture JSON>'` invocation, the embedded
# quote split the word and apply_fixture.sh silently applied NO fixture.
stage v
edit v "$GC" 'c=[x for x in d["evals"] if x["id"]=="gc-007"][0]; c["fixture"]["setup"][2]="printf '"'"'# Demo\\n'"'"' > README.md"'
out="$(run v)"; rc=$?
assert "V exits 1" "$([ $rc -eq 1 ] && echo true || echo false)"
assert "V names fixture_unquotable for gc-007" "$(has "$out" 'TYPE=fixture_unquotable')"

echo "=== L: unknown argument exits 2 ==="
python3 "$CHECK" --nope >/dev/null 2>&1; rc=$?
assert "L exits 2" "$([ $rc -eq 2 ] && echo true || echo false)"

echo ""
echo "PASSED=$pass"
echo "FAILED=$fail"
[ "$fail" -gt 0 ] && { echo "STATUS=FAIL"; exit 1; }
echo "STATUS=OK"
