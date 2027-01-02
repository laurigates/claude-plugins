#!/usr/bin/env bash
# Regression test for rollout_headless.sh --harness pi|opencode and
# harness_home.py (#2916). No model and no real CLI: fixtures/fake-claude.sh is
# put on PATH as `pi` and `opencode` and replays the recorded streams.
#
# What this pins:
#   (a) argv, stdin prompt and the scrubbed env each child gets
#   (b) the fake HOME holds the tested provider's block and credential only, and
#       the adapter scoped to the --plugin-dir plugins (absent for the baseline)
#   (c) --max-turns, --max-budget-usd and --stop-on-skill cut the child off
#   (d) the usage errors: a bare model, Claude-only flags, an unknown tool, a
#       plugin dir the adapter does not index
#   (e) run_trigger_evals.py --harness scores a SKILL.md read as triggered
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
scripts_dir="$(dirname "$script_dir")"
fixtures="$script_dir/fixtures"
rollout="$scripts_dir/rollout_headless.sh"

fail_count=0
pass_count=0
check() {  # check <description> <expected> <actual>
  if [ "$2" = "$3" ]; then
    pass_count=$((pass_count + 1))
  else
    echo "FAIL: $1 (expected '$2', got '$3')" >&2
    fail_count=$((fail_count + 1))
  fi
}
field() { printf '%s\n' "$1" | grep -m1 "^$2=" | cut -d= -f2-; }
reason_has() { grep -qE -- "$1" <<<"$(field "$out" REASON)" && echo yes || echo no; }
logged() { grep -qF -- "$1" "$log" && echo yes || echo no; }

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX
unset EVAL_ALLOW_UNCAPPED EVAL_PARSE_TRACE EVAL_ROLLOUT_SCRIPT EVAL_RUNS_ROOT OPENCODE_CONFIG

sandbox="$(mktemp -d)"
if [ -z "$sandbox" ] || [ ! -d "$sandbox" ]; then echo "FAIL: mktemp -d" >&2; exit 1; fi
trap 'rm -rf "$sandbox"' EXIT
sandbox="$(cd "$sandbox" && pwd -P)"
bin="$sandbox/bin"; log="$sandbox/fake.log"; homes="$sandbox/homes"

# A marketplace checkout with two adapters and the plugin under test.
market="$sandbox/market"
plugin="$market/plugins/git-plugin"
skill="$plugin/skills/git-commit"
mkdir -p "$bin" "$market/adapters/pi" "$market/adapters/opencode" "$plugin/.claude-plugin" "$skill"
: >"$market/adapters/pi/index.ts"; : >"$market/adapters/opencode/index.ts"
printf '{"name":"git-plugin","version":"0.0.0"}\n' >"$plugin/.claude-plugin/plugin.json"
printf -- '---\nname: git-commit\n---\n' >"$skill/SKILL.md"

# The user's own setup: two providers, a credential for each.
user_home="$sandbox/user"
mkdir -p "$user_home/.pi/agent" "$user_home/.config/opencode" "$user_home/.local/share/opencode"
cat >"$user_home/.pi/agent/models.json" <<'J'
{ // local models
  "providers": {
    "stub": {"baseUrl": "http://127.0.0.1:9/v1", /* no key */ "models": [{"id": "m"}],},
    "other": {"apiKey": "OTHER-KEY"},
  }
}
J
cat >"$user_home/.config/opencode/opencode.jsonc" <<'J'
{ "plugin": ["users-own-plugin"], // stays out
  "provider": { "stub": {"options": {"baseURL": "http://127.0.0.1:9/v1"}}, "other": {"options": {"apiKey": "OTHER-KEY"}} } }
J
auth='{"stub":{"key":"STUB-SECRET"},"other":{"key":"OTHER-SECRET"}}'
printf '%s' "$auth" >"$user_home/.pi/agent/auth.json"
printf '%s' "$auth" >"$user_home/.local/share/opencode/auth.json"

make_cli() {  # make_cli <pi|opencode> KEY=VAL... -> fake CLI that also keeps its HOME
  local cli="$1" kv; shift
  {
    echo '#!/usr/bin/env bash'
    printf 'export %q\n' "FAKE_CLAUDE_LOG=$log"
    for kv in "$@"; do printf 'export %q\n' "$kv"; done
    # shellcheck disable=SC2016  # $HOME is the fake one, expanded in the wrapper
    printf 'rm -rf %q; cp -a "$HOME" %q\n' "$homes" "$homes"
    printf 'exec bash %q "$@"\n' "$fixtures/fake-claude.sh"
  } >"$bin/$cli"
  chmod +x "$bin/$cli"
}
run() {  # run <harness> <args...> -> out, rc, run_dir
  local h="$1"; shift
  rm -f "$log"
  run_dir="$(mktemp -d "$sandbox/run.XXXXXX")" || exit 1
  workdir="$(mktemp -d "$sandbox/work.XXXXXX")" || exit 1
  out="$(HOME="$user_home" PATH="$bin:$PATH" ANTHROPIC_API_KEY=parent-key PARENT_ONLY=x \
    bash "$rollout" --harness "$h" --run-dir "$run_dir" --workdir "$workdir" --prompt "--commit my notes" \
    --max-budget-usd 0.1 "$@" 2>"$sandbox/stderr.txt")"
  rc=$?
}
conf() {  # conf <harness> <jq filter> -> from the config the child saw
  case "$1" in
    pi) jq -c "$2" "$homes/.pi/agent/models.json" ;;
    opencode) jq -c "$2" "$homes/.config/opencode/opencode.json" ;;
  esac
}

for h in pi opencode; do
  echo "=== TEST: $h with the skill ==="
  make_cli "$h" "FAKE_CLAUDE_FIXTURE=$fixtures/stream-$h-skill.jsonl"
  run "$h" --model stub/m --plugin-dir "$plugin" --effort high
  check "$h: exit" "0" "$rc"
  check "$h: STATUS" "OK" "$(field "$out" STATUS)"
  check "$h: HARNESS" "$h" "$(field "$out" HARNESS)"
  check "$h: SKILLS_INVOKED" "git-plugin:git-commit" "$(field "$out" SKILLS_INVOKED)"
  check "$h: STOP_REASON" "completed" "$(field "$out" STOP_REASON)"
  check "$h: COST_USD" "0" "$(field "$out" COST_USD)"
  check "$h: prompt on stdin" "yes" "$(logged $'STDIN\t--commit\\ my\\ notes')"
  check "$h: prompt not in argv" "no" "$(logged $'ARG\t--commit')"
  check "$h: parent env scrubbed" "no no" "$(logged PARENT_ONLY=) $(logged ANTHROPIC_API_KEY=)"
  check "$h: only this provider's config" '["stub"]' "$(conf "$h" '.providers // .provider | keys')"
  check "$h: no other provider's secret in HOME" "no" "$(grep -rqE 'OTHER-(KEY|SECRET)' "$homes" && echo yes || echo no)"
  check "$h: this provider's credential" "yes" "$(grep -rqF STUB-SECRET "$homes" && echo yes || echo no)"
  check "$h: secret not in the run dir" "no" "$(grep -rqF STUB-SECRET "$run_dir" && echo yes || echo no)"
  check "$h: meta" "[\"$h\",\"$market/adapters/$h/index.ts\",null]" \
    "$(jq -c '[.harness, .adapter, .skill_listing_budget]' "$run_dir/rollout-meta.json")"
  check "$h: timing harness" "$h" "$(jq -r .harness "$run_dir/timing.json")"
  check "$h: trace model" "string" "$(jq -r '.model_id | type' "$run_dir/trace.json")"
  check "$h: snapshot" "yes" "$([ -d "$run_dir/workspace" ] && echo yes || echo no)"
  if [ "$h" = pi ]; then
    check "pi: adapter loaded" "yes yes" "$(logged $'ARG\t-e') $(logged "ARG	$market/adapters/pi/index.ts")"
    check "pi: adapter scope" '["git-plugin"]' "$(jq -c .plugins "$homes/.pi/agent/skill-discovery.json")"
    check "pi: effort" "yes yes" "$(logged $'ARG\t--thinking') $(logged $'ARG\thigh')"
    check "pi: user extensions off" "yes" "$(logged $'ARG\t--no-extensions')"
  else
    check "opencode: adapter and scope" "[[\"file://$market/adapters/opencode/index.ts\",[\"git-plugin\"]]]" \
      "$(conf opencode '[.plugin[] | [.[0], .[1].plugins]]')"
    check "opencode: bypass, adapter replaces the skill tool, no subagents" '{"*":"allow","task":"deny","skill":"deny"}' "$(conf opencode .permission)"
    check "opencode: effort" "yes yes" "$(logged $'ARG\t--variant') $(logged $'ARG\thigh')"
    check "opencode: no title request" '{"title":{"disable":true}}' "$(conf opencode .agent)"
    check "opencode: no npm install at start" "yes" "$(logged npm_config_registry=http://127.0.0.1:9)"
  fi

  echo "=== TEST: $h baseline ==="
  run "$h" --model stub/m
  check "$h baseline: exit" "0" "$rc"
  check "$h baseline: no adapter" "no" "$(grep -rqF adapters/ "$log" "$homes" && echo yes || echo no)"
  [ "$h" = opencode ] && check "opencode baseline: no subagents" '{"*":"allow","task":"deny"}' "$(conf opencode .permission)"
  check "$h baseline: meta" "null" "$(jq -c .adapter "$run_dir/rollout-meta.json")"

  echo "=== TEST: $h cut-offs ==="
  make_cli "$h" "FAKE_CLAUDE_FIXTURE=$fixtures/stream-$h-skill.jsonl" FAKE_CLAUDE_DELAY=0.05
  run "$h" --model stub/m --plugin-dir "$plugin" --max-turns 2
  check "$h max-turns" "0 WARN max_turns" "$rc $(field "$out" STATUS) $(field "$out" STOP_REASON)"
  check "$h max-turns: the third turn did not run" "0" "$(jq '[.tool_calls[] | select(.turn > 2)] | length' "$run_dir/trace.json")"
  run "$h" --model stub/m --plugin-dir "$plugin" --stop-on-skill --tools Skill
  check "$h stop-on-skill" "0 stopped_on_skill git-plugin:git-commit" "$rc $(field "$out" STOP_REASON) $(field "$out" SKILLS_INVOKED)"
  check "$h stop-on-skill: stopped before the write" "0" "$(jq '[.tool_calls[] | select(.name == "Write")] | length' "$run_dir/trace.json")"
  if [ "$h" = pi ]; then
    check "pi: --tools Skill" "yes" "$(logged $'ARG\tsearch_skills\\,read')"
  else
    # Without external_directory every read of a found SKILL.md is refused.
    check "opencode: --tools Skill" "{\"*\":\"deny\",\"search_skills\":\"allow\",\"read\":\"allow\",\"external_directory\":{\"$market/**\":\"allow\"},\"skill\":\"deny\"}" "$(conf opencode .permission)"
  fi
  # The same stream from a paid model: 0.06 a turn against a cap of 0.1.
  sed 's/"total":0,"totalFromProvider"/"total":0.06,"totalFromProvider"/; s/"cost":0}/"cost":0.06}/' \
    "$fixtures/stream-$h-skill.jsonl" >"$sandbox/paid.jsonl"
  make_cli "$h" "FAKE_CLAUDE_FIXTURE=$sandbox/paid.jsonl" FAKE_CLAUDE_DELAY=0.05
  run "$h" --model stub/m --plugin-dir "$plugin"
  check "$h budget" "0 budget 0.12" "$rc $(field "$out" STOP_REASON) $(field "$out" COST_USD)"

  echo "=== TEST: $h model error ==="
  make_cli "$h" "FAKE_CLAUDE_FIXTURE=$fixtures/stream-$h-error.jsonl"
  run "$h" --model stub/m
  check "$h error" "1 ERROR error" "$rc $(field "$out" STATUS) $(field "$out" STOP_REASON)"
  check "$h error names the cause" "yes" "$(reason_has 'model exploded')"
done

echo "=== TEST: OpenCode's own permission defaults ==="
make_cli opencode "FAKE_CLAUDE_FIXTURE=$fixtures/stream-opencode-skill.jsonl"
run opencode --model stub/m --plugin-dir "$plugin" --permission default
check "default: the checkout is readable, --auto is off" "{\"external_directory\":{\"$market/**\":\"allow\"},\"task\":\"deny\",\"skill\":\"deny\"} no" \
  "$(conf opencode .permission) $(logged $'ARG\t--auto')"

echo "=== TEST: usage errors ==="
usage() {  # usage <description> <REASON pattern> <run args...>
  local d="$1" pat="$2"; shift 2
  run "$@"
  check "$d: exit 2 before the child ran" "2 no" "$rc $([ -e "$log" ] && echo yes || echo no)"
  check "$d: reason" "yes" "$(reason_has "$pat")"
}
usage "no model" "needs --model" pi
usage "bare model" "<provider>/<id>, got: haiku" pi --model haiku
usage "unknown harness" "must be claude-code, pi or opencode" codex --model a/b
usage "--agent" "claude-code only" pi --model a/b --agent x:y
usage "inherit" "claude-code only" opencode --model a/b --env-mode inherit
usage "listing budget" "claude-code only" pi --model a/b --skill-listing-budget 5
usage "tool without an equivalent" "NotebookEdit has no pi equivalent" pi --model a/b --tools NotebookEdit
mkdir -p "$sandbox/elsewhere/git-plugin"
usage "plugin outside the checkout" "not in the checkout the adapter indexes" \
  pi --model a/b --adapter "$market/adapters/pi/index.ts" --plugin-dir "$sandbox/elsewhere/git-plugin"
printf '{ nope' >"$sandbox/bad.json"
usage "broken provider config" "bad.json" pi --model a/b --harness-config "$sandbox/bad.json"

echo "=== TEST: trigger evals ==="
printf '{"skill_name":"git-commit","evals":[],"triggers":{"skill":"git-plugin:git-commit","should_trigger":[{"id":"t1","prompt":"commit"}],"should_not_trigger":[],"max_turns":3}}' >"$skill/evals.json"
for h in pi opencode; do
  make_cli "$h" "FAKE_CLAUDE_FIXTURE=$fixtures/stream-$h-skill.jsonl" FAKE_CLAUDE_DELAY=0.02
  out="$(HOME="$user_home" PATH="$bin:$PATH" python3 "$scripts_dir/run_trigger_evals.py" --skill-dir "$skill" \
    --harness "$h" --model stub/m --no-copy --output "$sandbox/$h-triggers.json" 2>&1)"
  check "$h triggers: exit" "0" "$?"
  check "$h triggers: result" "[\"$h\",true,\"stub/m\"]" "$(jq -c '[.harness, .summary.recall == 1, .model]' "$sandbox/$h-triggers.json")"
done
out="$(python3 "$scripts_dir/run_trigger_evals.py" --skill-dir "$skill" --harness pi --dry-run)"
check "triggers: a model is required" "2" "$?"

echo ""
echo "=== SUMMARY ==="
echo "PASSED=$pass_count"
echo "FAILED=$fail_count"
if [ "$fail_count" -gt 0 ]; then
  echo "STATUS=FAIL"
  exit 1
fi
echo "STATUS=OK"
