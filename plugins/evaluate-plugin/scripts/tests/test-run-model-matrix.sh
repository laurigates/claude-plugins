#!/usr/bin/env bash
# Regression test for run_model_matrix.py, the budgeted model comparison.
# Runs the real rollout_headless.sh, apply_fixture.sh and grade_deterministic.py
# against a stub `claude`, so no test here makes a live API call.
#
# What this pins:
#   (a) plan: budget shares never add up to more than the budget; an unknown
#       skill exits 2
#   (b) a full run writes one graded line per cell; the baseline loads no plugin
#       and its prompt does not name the skill
#   (c) the with-skill arm loads a copy whose SKILL.md has no model/effort pin;
#       the repository's own file keeps it
#   (d) `graded_output: head_commit` grades the commit message, and no commit
#       fails the case even when the closing remarks quote a good subject
#   (e) the judge sees neither the arm nor the model, and its verdict counts
#   (f) the budget stops the run before it is passed; a session without a
#       reported cost is charged its cap
#   (g) a usage limit stops the run; --resume keeps graded cells and runs the rest
#   (h) capped cells are left out of the pass rate and counted on their own
#   (j) a case without a fixture gets a git repository and both arms the same
#       note; a skill that fails to load and a session that read the checkout are
#       errors, not results
#   (k) an agent runs as the session, unpinned, with its own turn limit and one arm
#   (l) --arms and --cases run a part of the cells; a pattern that matches no
#       case exits 2
#   (i) a token in an answer never reaches the results file
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
runner="$(dirname "$script_dir")/run_model_matrix.py"
fail_count=0
pass_count=0

check() {
  # check <description> <expected> <actual>
  if [ "$2" = "$3" ]; then
    pass_count=$((pass_count + 1))
  else
    echo "FAIL: $1 (expected '$2', got '$3')" >&2
    fail_count=$((fail_count + 1))
  fi
}

field() { printf '%s\n' "$1" | grep -m1 "^$2=" | cut -d= -f2-; }
count() { jq -s "[.[] | select($2)] | length" "$1"; }

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX
unset EVAL_ALLOW_UNCAPPED EVAL_PARSE_TRACE CLAUDE_CODE_REMOTE

sandbox="$(mktemp -d)"
{ [ -n "$sandbox" ] && [ -d "$sandbox" ]; } || { echo "FAIL: mktemp -d" >&2; exit 1; }
trap 'rm -rf "$sandbox"' EXIT
sandbox="$(cd "$sandbox" && pwd -P)"

# ---------------------------------------------------------------- a small repo
repo="$sandbox/repo"
skills="$repo/plugins/demo-plugin/skills"
mkdir -p "$repo/plugins/evaluate-plugin" "$repo/plugins/demo-plugin/.claude-plugin" \
  "$skills/greet" "$skills/save"
printf '{"canaries":[{"skill":"demo-plugin/greet"},{"skill":"demo-plugin/save"},{"skill":"demo-plugin/no-evals"}]}\n' \
  >"$repo/plugins/evaluate-plugin/golden-set.json"
printf '{"name":"demo-plugin","version":"0.0.0"}\n' >"$repo/plugins/demo-plugin/.claude-plugin/plugin.json"
for skill in greet save; do
  printf -- '---\nname: %s\nmodel: opus\neffort: high\ndescription: Demo.\n---\n\nmodel: stays in the body\n' "$skill" \
    >"$skills/$skill/SKILL.md"
done
cat >"$skills/greet/evals.json" <<'JSON'
{"skill_name": "greet", "evals": [
  {"id": "g-1", "prompt": "/demo:greet Say hello.", "expectations": [
    {"assertion": "Says hello", "check": "regex", "pattern": "hello"},
    "The greeting is friendly"]},
  {"id": "g-2", "prompt": "Say hello twice.", "expectations": [
    {"assertion": "Says hello", "check": "regex", "pattern": "hello"}]}]}
JSON
cat >"$skills/save/evals.json" <<'JSON'
{"skill_name": "save", "evals": [
  {"id": "s-1", "prompt": "Commit my change.", "graded_output": "head_commit",
   "fixture": {"setup": ["git init -q", "echo one > a.txt", "git add a.txt"]},
   "expectations": [{"assertion": "docs type", "check": "regex", "pattern": "^docs: ", "scope": "subject"}]}]}
JSON

mkdir -p "$repo/plugins/evaluate-plugin/agent-evals" "$repo/plugins/demo-plugin/agents"
printf -- '---\nname: waver\nmodel: opus\nmaxTurns: 7\n---\n\nWave.\n' >"$repo/plugins/demo-plugin/agents/waver.md"
cat >"$repo/plugins/evaluate-plugin/agent-evals/waver.json" <<'JSON'
{"agent": "demo-plugin/agents/waver", "evals": [
  {"id": "w-1", "prompt": "Wave.", "fixture": {"setup": ["git init -q"]}, "expectations": [
    {"assertion": "Says hello", "check": "regex", "pattern": "hello"}]}]}
JSON

# ---------------------------------------------------------------- stub claude
bin="$sandbox/bin"
mkdir -p "$bin"
log="$sandbox/calls"
# Settings the child reads from a file: rollout_headless.sh scrubs its env.
settings="$sandbox/settings"
cat >"$bin/claude" <<STUB
#!/usr/bin/env bash
log='$log'
. '$settings'
STUB
cat >>"$bin/claude" <<'STUB'
prompt="$(cat)"
model=""; plugin=""; previous=""
for arg in "$@"; do
  case "$previous" in --model) model="$arg" ;; --plugin-dir) plugin="$arg" ;; esac
  previous="$arg"
done
mkdir -p "$log"
call="$(mktemp "$log/call.XXXXXX")"
kind=task
case "$prompt" in "Grade one finished run"*) kind=judge ;; esac
{ echo "KIND=$kind"; echo "MODEL=$model"; echo "PLUGIN=$plugin"; echo "ARGS=$*"; printf '%s\n' "$prompt"; } >"$call"
if [ -n "$plugin" ]; then
  cp "$plugin/skills/greet/SKILL.md" "$log/loaded-skill.md"
  cp "$plugin/agents/waver.md" "$log/loaded-agent.md"
fi

answer="hello there"; subtype=success; is_error=false; cost=",\"total_cost_usd\":${COST:-0.10}"
if [ "$kind" = judge ]; then
  answer="[{\"n\": 1, \"passed\": ${VERDICT:-true}, \"evidence\": \"hello\"}]"
  cost=',"total_cost_usd":0.02'
else
  case "$prompt" in
    *"Commit my change."*)
      answer='Committed as `docs: add a`.'
      if [ -n "$plugin" ]; then git commit -q -m "docs: add a" 2>/dev/null; fi ;;
  esac
  [ -z "${ANSWER:-}" ] || answer="$ANSWER"
  [ -z "${NO_COST:-}" ] || cost=""
  if [ -n "${WRITES:-}" ]; then echo "$WRITES" >note.txt; fi
  if [ -n "${CAP_MODEL:-}" ] && [ "$CAP_MODEL" = "$model" ]; then subtype=error_max_turns; is_error=true; fi
  if ! git rev-parse --git-dir >/dev/null 2>&1; then answer="not a git repository"; fi
  if [ -n "${LIMIT:-}" ]; then answer="Claude usage limit reached."; is_error=true; fi
fi
jq -cn --arg m "$model" '{type:"system",subtype:"init",session_id:"s",model:$m,tools:[],plugins:[],skills:[],permissionMode:"default",claude_code_version:"0"}'
if [ -n "$plugin" ]; then
  jq -cn --arg m "$model" '{type:"assistant",message:{model:$m,id:"m1",role:"assistant",content:[{type:"tool_use",id:"t1",name:"Skill",input:{skill:"demo-plugin:greet"}}]}}'
  jq -cn --argjson e "${SKILL_ERROR:-false}" '{type:"user",message:{role:"user",content:[{tool_use_id:"t1",type:"tool_result",content:"ok",is_error:$e}]}}'
fi
if [ -n "${READS:-}" ] && [ "$kind" = task ]; then
  jq -cn --arg m "$model" --arg f "$READS" '{type:"assistant",message:{model:$m,id:"m2",role:"assistant",content:[{type:"tool_use",id:"t2",name:"Read",input:{file_path:$f}}]}}'
fi
result="$(jq -cn --arg a "$answer" --arg s "$subtype" --arg m "$model" --argjson e "$is_error" \
  '{type:"result",subtype:$s,is_error:$e,result:$a,num_turns:2,session_id:"s",duration_ms:1000,usage:{input_tokens:5,output_tokens:7},modelUsage:{($m):{}}}')"
printf '%s\n' "${result%\}}$cost}"
STUB
chmod +x "$bin/claude"
export PATH="$bin:$PATH"

results="$sandbox/results.jsonl"
run() {  # run <settings> <args...> -> stdout block; exit code in $code
  printf '%s\n' "$1" >"$settings"
  shift
  rm -rf "$log"
  out="$(python3 "$runner" run --repo-root "$repo" --results "$results" --efforts low "$@" 2>"$sandbox/err")"
  code=$?
}

# ---------------------------------------------------------------- (a) plan
plan="$(python3 "$runner" plan --repo-root "$repo" --models a,b --budget-usd 10 2>/dev/null)"
check "(a) only skills with evals" "demo-plugin/greet demo-plugin/save" "$(jq -r '[.include[].skill] | join(" ")' <<<"$plan")"
check "(a) shares follow the case count" "6.66 3.33" "$(jq -r '[.include[].budget | tostring] | join(" ")' <<<"$plan")"
check "(a) shares stay within the budget" true "$(jq '([.include[].budget] | add) <= 10' <<<"$plan")"
python3 "$runner" plan --repo-root "$repo" --skills demo-plugin/nope --models a --budget-usd 10 >/dev/null 2>&1
check "(a) unknown skill exits 2" 2 $?

# ---------------------------------------------------------------- (b)-(e) a full run
run "" --models big,small --budget-usd 50 --jobs 3
check "(b) exit" 0 "$code"
check "(b) status" OK "$(field "$out" STATUS)"
check "(b) one line per cell" 12 "$(wc -l <"$results" | tr -d ' ')"
check "(b) every cell graded" 12 "$(count "$results" '.status == "ok"')"
check "(b) skill invocation recorded" 4 "$(count "$results" '.skill == "demo-plugin/greet" and .skill_invoked')"
check "(b) billed model recorded" 6 "$(count "$results" '.billed_models == ["big"]')"
# 12 sessions at 0.10 and 4 judge calls at 0.02.
check "(b) spend adds up" 1.28 "$(field "$out" SPENT_USD)"
baseline_named="$(grep -l '^PLUGIN=$' "$log"/call.* | xargs grep -l 'demo-plugin:' | wc -l | tr -d ' ')"
check "(b) baseline prompt does not name the skill" 0 "$baseline_named"
check "(b) no prompt starts with a slash command" 0 "$(for call in "$log"/call.*; do sed -n '5p' "$call"; done | grep -c '^/' || true)"

check "(c) loaded copy has no pins" 0 "$(sed -n '2,/^---$/p' "$log/loaded-skill.md" | grep -cE '^(model|effort):' || true)"
check "(c) the body is untouched" 1 "$(grep -c '^model: stays' "$log/loaded-skill.md")"
check "(c) the repository keeps its pin" 1 "$(grep -c '^model: opus' "$skills/greet/SKILL.md")"

check "(d) a commit is graded by its message" 2 "$(count "$results" '.case == "s-1" and .arm == "with_skill" and .passed')"
check "(d) a failed check says what it saw" 2 "$(count "$results" '.case == "s-1" and .arm == "baseline" and (.assertions[0].evidence | length) > 0')"
check "(d) no commit fails the case" 2 "$(count "$results" '.case == "s-1" and .arm == "baseline" and (.passed | not)')"

judge_calls="$(grep -l '^KIND=judge' "$log"/call.*)"
check "(e) one judge call per prose case" 4 "$(wc -l <<<"$judge_calls" | tr -d ' ')"
# shellcheck disable=SC2086  # a list of mktemp paths
check "(e) judge does not see the arm or model" 0 "$(cat $judge_calls | grep -vE '^(MODEL|ARGS)=' | grep -ciE 'skill|small|big' || true)"
run "WRITES=from-the-shell" --models big --budget-usd 50 --skills demo-plugin/greet
check "(e) the judge sees a file written by a shell command" 2 "$(grep -l '^KIND=judge' "$log"/call.* | xargs grep -l '^from-the-shell' | wc -l | tr -d ' ')"
run "VERDICT=false" --models big --budget-usd 50 --skills demo-plugin/greet
check "(e) a failed verdict fails the case" 2 "$(count "$results" '.case == "g-1" and .status == "ok" and (.passed | not)')"

# ---------------------------------------------------------------- (f) budget
run "COST=0.60" --models big --budget-usd 2 --cell-cap 0.6 --judge-cap 0.1 --jobs 4
check "(f) exit" 1 "$code"
check "(f) stop reason" budget "$(field "$out" STOP_REASON)"
check "(f) stays within the budget" true "$(jq -n "$(field "$out" SPENT_USD) <= 2")"
check "(f) runs what fits" 3 "$(wc -l <"$results" | tr -d ' ')"
check "(f) the rest is reported" 3 "$(field "$out" NOT_RUN)"
run "NO_COST=1" --models big --budget-usd 50 --cell-cap 0.6 --skills demo-plugin/save
check "(f) an unknown cost is charged as the cap" 1.20 "$(field "$out" SPENT_USD)"

# ---------------------------------------------------------------- (g) usage limit, resume
run "LIMIT=1" --models big --budget-usd 50 --jobs 1
check "(g) exit" 1 "$code"
check "(g) stopped as blocked" blocked "$(field "$out" STOP_REASON | cut -d: -f1)"
check "(g) one session, not six" 1 "$(find "$log" -name 'call.*' | wc -l | tr -d ' ')"
run "ANSWER='hello, a usage limit is a limit'" --models big --budget-usd 50 --skills demo-plugin/greet
check "(g) an answer about limits does not stop the run" 0 "$code"
cp "$results" "$sandbox/first.jsonl"
run "" --models big --budget-usd 50 --resume "$sandbox/first.jsonl"
check "(g) resume keeps graded cells" 4 "$(field "$out" KEPT)"
check "(g) resume runs only the rest" 2 "$(grep -l '^KIND=task' "$log"/call.* | wc -l | tr -d ' ')"
check "(g) the new file is complete" 6 "$(wc -l <"$results" | tr -d ' ')"

# ---------------------------------------------------------------- (h) capped, summary
run "CAP_MODEL=small" --models big,small --budget-usd 50 --skills demo-plugin/greet
check "(h) capped is not a failure" 0 "$code"
check "(h) capped cells" 4 "$(field "$out" CAPPED)"
summary="$(python3 "$runner" summary "$results")"
row() { grep -F "| $1 | low | $2 |" <<<"$summary" | tr -d ' ' | cut -d'|' -f"$3"; }
check "(h) pass rate of the graded model" "100%(2/2)" "$(row big with_skill 5)"
check "(h) no pass rate from capped cells" "–" "$(row small with_skill 5)"
check "(h) capped column" 2 "$(row small with_skill 8)"
check "(h) per-skill table" yes "$(grep -q '^| demo-plugin/greet | 100% (2/2) / 100% (2/2) |' <<<"$summary" && echo yes || echo no)"

# ---------------------------------------------------------------- (j) valid measurements
run "SKILL_ERROR=true" --models big --budget-usd 50 --skills demo-plugin/greet
check "(j) a skill that did not load is an error" 2 "$(count "$results" '.arm == "with_skill" and .status == "error" and .detail == "the skill failed to load"')"
check "(j) the baseline is unaffected" 2 "$(count "$results" '.arm == "baseline" and .passed')"
check "(j) both arms get the note" 4 "$(grep -l 'not on this machine' "$log"/call.* | wc -l | tr -d ' ')"
run "" --models big --budget-usd 50 --skills demo-plugin/save
check "(j) a case with a fixture gets no note" 0 "$(grep -l 'not on this machine' "$log"/call.* | wc -l | tr -d ' ')"
run "READS=$skills/greet/SKILL.md" --models big --budget-usd 50 --skills demo-plugin/greet
check "(j) reading the checkout is an error" 4 "$(count "$results" '.status == "error" and (.detail | test("checkout"))')"
run "ANSWER='hello, I found $repo/plugins here'" --models big --budget-usd 50 --skills demo-plugin/greet
check "(j) an answer that names the checkout is an error" 4 "$(count "$results" '.status == "error" and (.detail | test("checkout"))')"

run "READS=$sandbox/runs/plugins/demo-plugin/skills/greet/SKILL.md" --models big --budget-usd 50 --skills demo-plugin/greet --runs-dir "$sandbox/runs"
check "(j) a baseline that reads the loaded copy is an error" 2 "$(count "$results" '.arm == "baseline" and .status == "error"')"
check "(j) the skill arm may read its own copy" 2 "$(count "$results" '.arm == "with_skill" and .status == "ok"')"

# ---------------------------------------------------------------- (k) an agent
run "" --models big --budget-usd 50 --skills agents
check "(k) one graded cell" 1 "$(count "$results" '.arm == "agent" and .passed and .skill == "demo-plugin/agents/waver"')"
check "(k) runs as the agent" 1 "$(grep -cE '^ARGS=.*--agent demo-plugin:waver( |$)' "$log"/call.*)"
check "(k) with the agent's turn limit" 1 "$(grep -cE '^ARGS=.*--max-turns 7( |$)' "$log"/call.*)"
check "(k) without its model pin" 0 "$(grep -c '^model:' "$log/loaded-agent.md" || true)"
check "(k) summarised in one row" 1 "$(python3 "$runner" summary "$results" | grep -cF '| big | low | agent | 100% (1/1) |')"

# ---------------------------------------------------------------- (i) redaction
fake_token="oauth-value-$RANDOM$RANDOM"
export CLAUDE_CODE_OAUTH_TOKEN="$fake_token"
shape="AKIA""ABCDEFGHIJKLMNOP"
run "ANSWER=\$'hello $fake_token\\n$shape'" --models big --budget-usd 50 --skills demo-plugin/greet
unset CLAUDE_CODE_OAUTH_TOKEN
check "(i) the run finished" 0 "$code"
check "(i) the sign-in token is removed" 0 "$(grep -c "$fake_token" "$results" || true)"
check "(i) a key after a newline is removed" 0 "$(grep -c "$shape" "$results" || true)"

# ---------------------------------------------------------------- (l) filters
dry() { python3 "$runner" run --repo-root "$repo" --models a --efforts low --budget-usd 1 --results "$sandbox/dry" --dry-run "$@" 2>&1; }
first="$(jq -r '.evals[0].id' "$skills/greet/evals.json")"
greet_cases="$(jq '.evals | length' "$skills/greet/evals.json")"
check "(l) one arm runs each case once" "cells=$greet_cases kept=0 to_run=$greet_cases" "$(dry --skills demo-plugin/greet --arms with_skill)"
check "(l) one case runs in both arms" "cells=2 kept=0 to_run=2" "$(dry --skills demo-plugin/greet --cases "$first")"
dry --skills demo-plugin/greet --cases 'nope-*' >/dev/null; check "(l) a pattern without a case exits 2" 2 "$?"
dry --arms agent >/dev/null; check "(l) an unknown arm exits 2" 2 "$?"
check "(l) plan gives the budget to the chosen skill" "demo-plugin/greet true" \
  "$(python3 "$runner" plan --repo-root "$repo" --skills demo-plugin/greet --cases "$first" --models a --budget-usd 10 2>/dev/null | jq -r '.include[] | "\(.skill) \(.budget == 10)"')"

echo "$pass_count passed, $fail_count failed"
[ "$fail_count" -eq 0 ]
