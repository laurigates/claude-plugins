#!/usr/bin/env bash
# shellcheck disable=SC2016   # file-level: fixture bodies hold literal backticks
# Regression test for scripts/check-ask-user-fallback.sh (#4006).
# Runs the lint against planted skills and reads its structured output. Every
# "not a finding" case sits beside a skill that is one, so a lint that parsed
# nothing fails here.
set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
CHECK="$repo_root/scripts/check-ask-user-fallback.sh"
CONTRACT="$repo_root/scripts/check-structured-output-contract.sh"

pass_count=0
fail_count=0
is() {
  if [ "$2" = "$3" ]; then
    pass_count=$((pass_count + 1))
  else
    echo "FAIL: $1 (got '$2', want '$3')" >&2
    fail_count=$((fail_count + 1))
  fi
}

sandbox=$(mktemp -d) || exit 1
trap 'rm -rf "$sandbox"' EXIT

# make_skill <root> <name> <body>
make_skill() {
  mkdir -p "$1/plugins/x-plugin/skills/$2"
  printf -- '---\nname: %s\ndescription: Fixture.\nallowed-tools: Read, AskUserQuestion\n---\n\n# Fixture\n\n%s\n' \
    "$2" "$3" > "$1/plugins/x-plugin/skills/$2/SKILL.md"
}
OUT=""; RC=0
run_check() {
  local root="$1"; shift
  OUT="$(bash "$CHECK" --project-dir "$root" "$@" 2>/dev/null)"
  RC=$?
}
field() { grep -m1 "^$1=" <<<"$OUT" | cut -d= -f2-; }
finding() { grep -oE "TYPE=[a-z_]+ SKILL=plugins/x-plugin/skills/$1/" <<<"$OUT" | sed 's/^TYPE=\([a-z_]*\).*/\1/'; }
validates() { printf '%s\n' "$OUT" | bash "$CONTRACT" --validate - >/dev/null 2>&1; echo $?; }

none="$sandbox/none.txt"

mkdir -p "$sandbox/empty"
run_check "$sandbox/empty"
is "empty corpus is OK" "$RC/$(field STATUS)/$(field SCANNED_EMPTY)" "0/OK/true"
is "OK output meets the contract" "$(validates)" 0
mkdir -p "$sandbox/noskills/plugins/x-plugin"
run_check "$sandbox/noskills"
is "a plugin with no skill found is an error" "$RC/$(grep -c TYPE=nothing_scanned <<<"$OUT")" "1/1"
bash "$CHECK" --bogus >/dev/null 2>&1
is "unknown argument exits 2" "$?" 2

c="$sandbox/c"
make_skill "$c" plain 'Confirm with AskUserQuestion before writing.'
make_skill "$c" bold 'Confirm with **AskUserQuestion**.'
make_skill "$c" grant-only 'Print a table.'
make_skill "$c" qualified 'Confirm with `AskUserQuestion`. Where `AskUserQuestion` is unavailable, ask in plain text and end the turn.'
make_skill "$c" wrapped 'Confirm with `AskUserQuestion`. Where `AskUserQuestion`
is unavailable, ask in plain text and end the turn.'
make_skill "$c" prohibited 'Never `AskUserQuestion`; file it without any
`AskUserQuestion`.'
make_skill "$c" mixed 'Never call `AskUserQuestion` in CI. Otherwise use `AskUserQuestion`.'
make_skill "$c" skip-is-use 'Never skip AskUserQuestion.'
make_skill "$c" other-tool 'Ask with AskUserQuestion. Where `gh` is unavailable, stop.'
run_check "$c" --baseline "$none"
is "new findings exit 1" "$RC/$(field STATUS)" "1/ERROR"
for s in plain bold mixed skip-is-use other-tool; do is "$s is a finding" "$(finding "$s")" new_hit; done
for s in grant-only qualified wrapped prohibited; do is "$s is not a finding" "$(finding "$s")" ""; done
is "exactly five findings over nine skills" "$(field HITS)/$(field SKILLS_SCANNED)" "5/9"
is "ERROR output meets the contract" "$(validates)" 0

b="$sandbox/baseline.txt"
run_check "$c" --baseline "$b" --update-baseline
is "seeding holds every finding as WARN" "$RC/$(field STATUS)/$(field BASELINE_ENTRIES)" "0/WARN/5"
is "WARN output meets the contract" "$(validates)" 0
make_skill "$c" added 'Use AskUserQuestion.'
run_check "$c" --baseline "$b"
is "a skill added after seeding fails" "$RC/$(finding added)/$(finding plain)" "1/new_hit/held"
run_check "$c" --baseline "$b" --update-baseline
is "--update-baseline never adds an entry" "$RC/$(finding added)/$(grep -c added "$b")" "1/new_hit/0"
rm -r "$c/plugins/x-plugin/skills/added"
make_skill "$c" plain 'Where `AskUserQuestion` is unavailable, ask in plain text. Else use it.'
run_check "$c" --baseline "$b"
is "a fixed skill leaves a stale entry" "$RC/$(finding plain)" "1/stale_baseline"
run_check "$c" --baseline "$b" --update-baseline
is "--update-baseline drops it" "$RC/$(field BASELINE_ENTRIES)" "0/4"

echo "Passed: $pass_count, Failed: $fail_count"
[ "$fail_count" -eq 0 ]
