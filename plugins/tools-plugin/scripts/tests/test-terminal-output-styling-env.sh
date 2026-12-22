#!/usr/bin/env bash
# Regression test for plugins/tools-plugin/skills/terminal-output-styling: the Testing
# section's colour assertions must not inherit the caller's FORCE_COLOR,
# NO_COLOR or CLICOLOR_FORCE (#3929).
#
# The defect: the three assertions (piped output is plain, FORCE_COLOR colours
# piped output, NO_COLOR beats FORCE_COLOR) ran in the caller's environment.
# With FORCE_COLOR exported (tmux sets FORCE_COLOR=3 in every pane) the
# piped-plain assertion fails; with NO_COLOR exported the FORCE_COLOR one fails.
#
# Guards:
#   A. the mechanism: an ambient FORCE_COLOR colours a gated command's piped
#      output, and `unset` in the setup restores the plain-output case
#   B. SKILL.md's Testing section tells the reader, before its assertion table,
#      to run `unset FORCE_COLOR NO_COLOR CLICOLOR_FORCE` in the test setup and
#      to set each variable explicitly per case
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skill="$script_dir/../../skills/terminal-output-styling/SKILL.md"

pass_count=0
fail_count=0

assert() {
  if [ "$2" = "true" ]; then
    pass_count=$((pass_count + 1))
  else
    echo "FAIL: $1" >&2
    fail_count=$((fail_count + 1))
  fi
}

# --- A. the mechanism ------------------------------------------------------
# A minimal colour gate in the shape the skill prescribes.
gated() {
  if [ -z "${NO_COLOR:-}" ] && { [ -n "${FORCE_COLOR:-}" ] || [ -t 1 ]; }; then
    printf '\033[32mok\033[0m\n'
  else
    printf 'ok\n'
  fi
}

out=$(unset NO_COLOR CLICOLOR_FORCE; FORCE_COLOR=3 gated)
assert "A1: an ambient FORCE_COLOR colours piped output" \
  "$(grep -q $'\033\[' <<<"$out" && echo true || echo false)"

out=$(FORCE_COLOR=3 NO_COLOR=1 bash -c "$(declare -f gated); unset FORCE_COLOR NO_COLOR CLICOLOR_FORCE; gated")
assert "A2: after unset, piped output is plain despite the caller's environment" \
  "$(! grep -q $'\033\[' <<<"$out" && echo true || echo false)"

# --- B. the skill text -----------------------------------------------------
# The Testing section up to its first table row.
preamble=$(awk '/^## Testing/{s=1; next} s && /^## /{exit} s && /^\|/{exit} s' "$skill")

assert "B1: the Testing section exists and has text before its table" \
  "$([ -n "$preamble" ] && echo true || echo false)"
assert "B2: before the table, the setup unsets all three colour variables" \
  "$(grep -Fq 'unset FORCE_COLOR NO_COLOR CLICOLOR_FORCE' <<<"$preamble" && echo true || echo false)"
assert "B3: before the table, each variable is set explicitly per case" \
  "$(grep -qi 'explicitly per case' <<<"$preamble" && echo true || echo false)"

echo "PASS=$pass_count FAIL=$fail_count"
[ "$fail_count" -eq 0 ]
