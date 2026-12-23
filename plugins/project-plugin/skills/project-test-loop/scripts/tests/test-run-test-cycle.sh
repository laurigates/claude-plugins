#!/usr/bin/env bash
# shellcheck disable=SC2016   # file-level: the SKILL.md guards grep for the LITERAL '$ARGUMENTS' string
# Regression test for run-test-cycle.sh — the deterministic per-cycle driver
# added for issue #1920 (project-test-loop scored 2.5/5 on determinism offload
# because the loop was prose the model re-derived every invocation).
#
# Asserts the mechanical verdicts the model branches on:
#   GREEN        — suite passes (exit 0)
#   CONTINUE     — suite failing, ceiling not hit
#   CAP_REACHED  — cycle count reached --max-cycles
#   STUCK        — same failing signature N cycles running (no progress)
#   SETUP_ERROR  — no test command could be detected
# Plus a semantic guard that SKILL.md keeps wiring its declared arguments
# ($ARGUMENTS parse, --max-cycles, the driver-script reference) so a future
# bulk edit can't silently revert the skill to argument-less prose.
#
# Exit 0 on success, non-zero on failure.

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
driver="${script_dir}/../run-test-cycle.sh"
skill_md="${script_dir}/../../SKILL.md"

fail() { echo "FAIL: $1" >&2; exit 1; }
pass() { echo "PASS: $1"; }

[ -f "$driver" ] || fail "run-test-cycle.sh not found at $driver"

verdict_of() { echo "$1" | grep -E '^VERDICT=' | head -n1 | cut -d= -f2; }

proj="$(mktemp -d)"
trap 'rm -rf "$proj"' EXIT

# -----------------------------------------------------------------------------
# Case 1: green suite → VERDICT=GREEN, STATUS=OK
# -----------------------------------------------------------------------------
sf="$(mktemp -u)"
out="$(bash "$driver" --test-cmd "true" --project-dir "$proj" --state-file "$sf")"
[ "$(verdict_of "$out")" = "GREEN" ] || fail "green suite should yield GREEN, got:\n$out"
grep -q "^STATUS=OK$" <<<"$out" || fail "green suite should be STATUS=OK, got:\n$out"
[ -f "$sf" ] && fail "green suite must reset state file, but it still exists"
pass "green suite → GREEN and resets state"

# -----------------------------------------------------------------------------
# Case 2: failing suite below the cap → VERDICT=CONTINUE
# -----------------------------------------------------------------------------
sf="$(mktemp -u)"
out="$(bash "$driver" --test-cmd "echo fail-A; false" --project-dir "$proj" --state-file "$sf" --max-cycles 5)"
[ "$(verdict_of "$out")" = "CONTINUE" ] || fail "first failing cycle under cap should be CONTINUE, got:\n$out"
grep -q "^CYCLE=1$" <<<"$out" || fail "first cycle should report CYCLE=1, got:\n$out"
rm -f "$sf"
pass "failing suite under cap → CONTINUE"

# -----------------------------------------------------------------------------
# Case 3: cycle count reaches --max-cycles → VERDICT=CAP_REACHED
# Vary output each cycle so STUCK does not pre-empt the cap.
# -----------------------------------------------------------------------------
sf="$(mktemp -u)"
v=""
for n in 1 2 3; do
  out="$(bash "$driver" --test-cmd "echo attempt-$n; false" --project-dir "$proj" --state-file "$sf" --max-cycles 3)"
  v="$(verdict_of "$out")"
done
[ "$v" = "CAP_REACHED" ] || fail "3rd cycle at --max-cycles 3 should be CAP_REACHED, got:\n$out"
grep -q "^CYCLE=3$" <<<"$out" || fail "cap verdict should report CYCLE=3, got:\n$out"
rm -f "$sf"
pass "cycle == --max-cycles → CAP_REACHED"

# -----------------------------------------------------------------------------
# Case 4: identical failure 3× → VERDICT=STUCK (before the cap)
# Same output every cycle → same signature → no-progress detection fires.
# High cap so CAP_REACHED cannot pre-empt STUCK.
# -----------------------------------------------------------------------------
sf="$(mktemp -u)"
v=""
for n in 1 2 3; do
  out="$(bash "$driver" --test-cmd "echo always-the-same-failure; false" --project-dir "$proj" --state-file "$sf" --max-cycles 20 --stuck-threshold 3)"
  v="$(verdict_of "$out")"
done
[ "$v" = "STUCK" ] || fail "identical failure 3× should be STUCK, got:\n$out"
rm -f "$sf"
pass "same failure 3× → STUCK"

# -----------------------------------------------------------------------------
# Case 5: no detectable test command → VERDICT=SETUP_ERROR, exit 1
# -----------------------------------------------------------------------------
empty="$(mktemp -d)"
sf="$(mktemp -u)"
if out="$(bash "$driver" --project-dir "$empty" --state-file "$sf")"; then
  fail "undetectable test command should exit non-zero, but exit was 0:\n$out"
fi
[ "$(verdict_of "$out")" = "SETUP_ERROR" ] || fail "undetectable test command should be SETUP_ERROR, got:\n$out"
rm -rf "$empty"; rm -f "$sf"
pass "no test command detected → SETUP_ERROR (exit 1)"

# -----------------------------------------------------------------------------
# Case 6: detection picks up a Makefile test target
# -----------------------------------------------------------------------------
mk="$(mktemp -d)"
printf 'test:\n\t@true\n' > "$mk/Makefile"
sf="$(mktemp -u)"
out="$(bash "$driver" --project-dir "$mk" --state-file "$sf")"
grep -q "^TEST_COMMAND=make test$" <<<"$out" || fail "Makefile test target should detect 'make test', got:\n$out"
rm -rf "$mk"; rm -f "$sf"
pass "Makefile test target detected as 'make test'"

# -----------------------------------------------------------------------------
# Case 6a: the pattern reaches each detected runner in the form it filters by.
# `go test ./... TestFoo` and `pytest foo` read a name as a package or a file and
# failed; `make test foo` asked for a second target. Runners are stubbed.
# -----------------------------------------------------------------------------
rn="$(mktemp -d)"
mkdir "$rn/bin" "$rn/go" "$rn/py" "$rn/mk"
for tool in go pytest; do
  printf '#!/bin/sh\nexit 0\n' > "$rn/bin/$tool"; chmod +x "$rn/bin/$tool"
done
echo 'module x' > "$rn/go/go.mod"; : > "$rn/py/pytest.ini"; printf 'test:\n\t@true\n' > "$rn/mk/Makefile"
cmd_for() { PATH="$rn/bin:$PATH" bash "$driver" --project-dir "$rn/$1" --state-file "$rn/state" --pattern "$2" | sed -n 's/^TEST_COMMAND=//p'; }
[ "$(cmd_for go TestFoo)" = "go test ./... -run TestFoo" ] || fail "go name filter, got: $(cmd_for go TestFoo)"
[ "$(cmd_for go ./pkg)" = "go test ./pkg" ] || fail "go package, got: $(cmd_for go ./pkg)"
[ "$(cmd_for py foo)" = "pytest -k foo" ] || fail "pytest name filter, got: $(cmd_for py foo)"
[ "$(cmd_for py tests/test_a.py)" = "pytest tests/test_a.py" ] || fail "pytest path, got: $(cmd_for py tests/test_a.py)"
out="$(bash "$driver" --project-dir "$rn/mk" --state-file "$rn/state" --pattern foo)" && fail "make test with a pattern should exit non-zero"
[ "$(verdict_of "$out")" = "SETUP_ERROR" ] || fail "make test with a pattern should be SETUP_ERROR, got:\n$out"
out="$(bash "$driver" --project-dir "$rn/mk" --state-file "$rn/state" --test-cmd no-such-runner-xyz)" && fail "a missing runner should exit non-zero"
[ "$(verdict_of "$out")" = "SETUP_ERROR" ] || fail "a missing runner should be SETUP_ERROR, got:\n$out"
rm -rf "$rn"
pass "pattern fits the detected runner; a runner that cannot start → SETUP_ERROR"

# -----------------------------------------------------------------------------
# Case 6b: --pattern is data, never shell (issue #3676). The pattern used to be
# appended to the command string and eval'd, so `x; touch <marker>` ran touch.
# Checked against a detected runner (Makefile) and against --test-cmd, plus a
# check that the pattern reaches the command as exactly one argument.
# -----------------------------------------------------------------------------
inj="$(mktemp -d)"
printf 'test:\n\t@true\n' > "$inj/Makefile"
marker_dir="$(mktemp -d)"
sf="$(mktemp -u)"
bash "$driver" --project-dir "$inj" --state-file "$sf" \
  --pattern "x; touch $marker_dir/pwned-detected" >/dev/null 2>&1
[ -e "$marker_dir/pwned-detected" ] && fail "--pattern with ';' ran a command against the detected runner (eval injection, #3676)"
rm -f "$sf"
bash "$driver" --test-cmd "true" --project-dir "$inj" --state-file "$sf" \
  --pattern "x; touch $marker_dir/pwned-testcmd" >/dev/null 2>&1
[ -e "$marker_dir/pwned-testcmd" ] && fail "--pattern with ';' ran a command when combined with --test-cmd (#3676)"
rm -f "$sf"
bash "$driver" --test-cmd "true" --project-dir "$inj" --state-file "$sf" \
  --pattern "\$(touch $marker_dir/pwned-subst)" >/dev/null 2>&1
[ -e "$marker_dir/pwned-subst" ] && fail "--pattern with \$(...) ran a command (#3676)"
rm -f "$sf"
out="$(bash "$driver" --test-cmd 'printf "[%s]\n"' --project-dir "$inj" --state-file "$sf" --pattern 'a b; c')"
grep -qxF '[a b; c]' <<<"$out" || fail "--pattern must reach the command as exactly one argument, got:\n$out"
rm -f "$sf"
# Control: a normal run with a pattern still goes GREEN.
out="$(bash "$driver" --test-cmd "true" --project-dir "$inj" --state-file "$sf" --pattern "some_test")"
[ "$(verdict_of "$out")" = "GREEN" ] || fail "control: --test-cmd true with a pattern should be GREEN, got:\n$out"
rm -rf "$inj" "$marker_dir"; rm -f "$sf"
pass "--pattern is passed as one argument, never evaluated (#3676)"

# -----------------------------------------------------------------------------
# Case 7: SKILL.md semantic guard — the declared args stay wired into the body.
# Protects against a bulk edit reverting to argument-less prose (the #1920 gap).
# -----------------------------------------------------------------------------
if [ -f "$skill_md" ]; then
  grep -qF '$ARGUMENTS' "$skill_md" || fail "SKILL.md must parse \$ARGUMENTS (declared args were unused before #1920)"
  grep -qF -- '--max-cycles' "$skill_md" || fail "SKILL.md must reference --max-cycles (the runaway ceiling)"
  grep -qF 'run-test-cycle.sh' "$skill_md" || fail "SKILL.md must invoke the run-test-cycle.sh driver (determinism offload)"
  grep -qF 'loop-integrity.md' "$skill_md" || fail "SKILL.md must keep its loop-integrity.md cross-reference"
  pass "SKILL.md keeps \$ARGUMENTS parse, --max-cycles, driver reference, loop-integrity link"
else
  echo "SKIP: SKILL.md not found at $skill_md"
fi

echo "ALL PASS"
