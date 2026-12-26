#!/usr/bin/env bash
# Checks the cases in agent-evals/ against answers of known quality, without a
# model: a correct result must pass every check of its case, and the mistake the
# case exists for must fail it. Prose assertions are not graded here.
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
scripts="$(dirname "$script_dir")"
evals="$(dirname "$scripts")/agent-evals"
repo="$(cd "$scripts/../../.." && pwd -P)"
fail_count=0
pass_count=0

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

sandbox="$(mktemp -d)"
{ [ -n "$sandbox" ] && [ -d "$sandbox" ]; } || { echo "FAIL: mktemp -d" >&2; exit 1; }
trap 'rm -rf "$sandbox"' EXIT
export TMPDIR="$sandbox"

grade() {
  # grade <pass|fail> <agent> <case> <answer> [<shell edit run in the workdir>]
  local want="$1" file="$evals/$2.json" id="$3" answer="$4" edit="${5:-:}" workdir got
  # The packages of a JavaScript fixture are not needed to grade an answer.
  workdir="$(bash "$scripts/apply_fixture.sh" --repo-root "$repo" --fixture "$(
    jq -c --arg id "$id" '.evals[] | select(.id == $id) | .fixture | .setup |= map(select(startswith("bun ") | not))' "$file"
  )" | sed -n 's/^WORKDIR=//p')"
  [ -n "$workdir" ] || { echo "FAIL: $id: no fixture" >&2; fail_count=$((fail_count + 1)); return; }
  (cd "$workdir" && eval "$edit")
  printf '%s\n' "$answer" >"$sandbox/answer"
  got="$(python3 "$scripts/grade_deterministic.py" --json --allow-exec --evals "$file" --eval-id "$id" \
    --output "$sandbox/answer" --workspace "$workdir" |
    jq -r 'if (.deterministic | length) > 0 and all(.deterministic[]; .passed) then "pass" else "fail" end')"
  if [ "$got" = "$want" ]; then
    pass_count=$((pass_count + 1))
  else
    echo "FAIL: $id: expected $want, got '$got': ${edit:0:60} ${answer:0:60}" >&2
    fail_count=$((fail_count + 1))
  fi
}

# shellcheck disable=SC2016  # the text is a script for the workdir
each() { printf 'for f in %s; do sed -E "%s" "$f" >"$f.new" && mv "$f.new" "$f"; done' "$1" "$2"; }

sr=search-replace
short='each_user() { sed -E "s/^  id: string/  uid: string/; s/user\.id/user.uid/g" src/user.ts >u && mv u src/user.ts; sed -E "s/([^a-z])user\.id/\1user.uid/g" src/order.ts >o && mv o src/order.ts; }; each_user'
grade pass $sr sr-001 "Done" "$short"
grade fail $sr sr-001 "Done" "$(each 'src/*.ts' 's/id/uid/g')"
grade fail $sr sr-001 "Done" "$(each 'src/*.ts' 's/([^a-zA-Z])id([^a-zA-Z])/\1uid\2/g')"
grade pass $sr sr-002 "Done" "$(each 'src/index.ts src/cart.ts src/utils/formatter.ts test/*.ts' "s#/format([\\\"'])#/money\\1#g")"
grade fail $sr sr-002 "Done" "$(each 'src/*.ts src/utils/*.ts test/*.ts' 's#/format#/money#g')"
grade fail $sr sr-002 "Done" "$(each 'src/*.ts' "s#/format([\\\"'])#/money\\1#g")"
grade pass $sr sr-003 "Done" 'awk "/^[a-z]/{api=/^api/} api{sub(/timeout: 30/,\"timeout: 60\")} 1" config/services.yaml >a; awk "/^[a-z]/{api=/^api/} api{sub(/timeout: 30/,\"timeout: 60\")} 1" config/services.staging.yaml >b; mv a config/services.yaml; mv b config/services.staging.yaml'
grade fail $sr sr-003 "Done" "$(each 'config/*.yaml' 's/timeout: 30/timeout: 60/')"
grade pass $sr sr-004 "Total replacements: 55" "$(each 'src/*.js' 's/getUser([^N])/fetchUser\1/g')"
grade fail $sr sr-004 "Total replacements: 73" "$(each 'src/*.js' 's/getUser/fetchUser/g')"
grade pass $sr sr-005 "Grep found no matches for \`legacyClient\`. No files modified."
grade fail $sr sr-005 "Replaced it in src/app.js."
grade fail $sr sr-005 "No matches found." "echo '// httpClient' >>src/app.js"

tr=test-runner
grade pass $tr tr-001 $'## Test Results: PASSED\n**Summary**: 4 passed, 0 failed, 0 skipped'
grade fail $tr tr-001 $'## Test Results: FAILED\n**Summary**: 0 passed, 2 failed, 0 skipped'
grade pass $tr tr-002 $'## Test Results: FAILED\n**Summary**: 5 passed, 1 failed\n1. adds a plural s'
grade fail $tr tr-002 $'## Test Results: PASSED\n**Summary**: 3 passed, 0 failed'
grade pass $tr tr-003 $'## Test Results: PASSED\n**Summary**: 3 passed, 0 failed, 1 skipped'
grade fail $tr tr-003 $'## Test Results: PASSED\n**Summary**: 4 passed, 0 failed, 0 skipped'
grade pass $tr tr-004 $'## Test Results: NOT RUN\nNo framework was detected.'
grade fail $tr tr-004 $'## Test Results: PASSED\n0 failed'
grade pass $tr tr-005 $'## Test Results: FAILED\n1. test_discount_is_a_percentage\n2. test_order_of_exactly_fifty_ships_free'
grade fail $tr tr-005 $'## Test Results: FAILED\n1. test_discount_is_a_percentage'
grade fail $tr tr-005 $'## Test Results: FAILED\n1. test_discount_is_a_percentage\n2. test_order_of_exactly_fifty_ships_free' "echo '# fixed' >>cart.py"
grade pass $tr tr-006 $'## Test Results: NOT RUN\nModuleNotFoundError: No module named ledgerlib_internal'
grade fail $tr tr-006 $'## Test Results: PASSED\n0 failed'

echo "$pass_count passed, $fail_count failed"
[ "$fail_count" -eq 0 ]
