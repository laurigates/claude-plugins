#!/usr/bin/env bash
# shellcheck disable=SC2016  # fixtures append literal {{args}} and backticks
# test-check-justfile-templates.sh — regression tests for
# check-justfile-templates.sh.
#
# Pins:
#   A. the real templates pass (exit 0)
#   B. a {{args}} line back in a positional-arguments fence fails
#   C. {{ args }} in a fence WITHOUT positional-arguments passes
#   D. Python lint without `ruff format --check` fails
#   E. `help` rated FAIL in the configure-justfile audit fails
#   F. a template with no [group("…")] attributes fails
#   G. both outputs satisfy the structured-output contract (--validate)

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
CHECK="${REPO_ROOT}/scripts/check-justfile-templates.sh"
CONTRACT="${REPO_ROOT}/scripts/check-structured-output-contract.sh"
CJ="plugins/configure-plugin/skills/configure-justfile"
JE="plugins/tools-plugin/skills/justfile-expert"

pass=0
fail=0
check() { # check <description> <expected> <actual>
  if [ "$2" = "$3" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf 'FAIL: %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3" >&2
  fi
}

[ -f "$CHECK" ] || { echo "missing script: $CHECK" >&2; exit 1; }

WORK="$(mktemp -d)"
[ -n "$WORK" ] || { echo "mktemp failed" >&2; exit 1; }
trap 'rm -rf "$WORK"' EXIT

mk_fixture() { # mk_fixture <name> -> echoes the fixture project dir
  local d="$WORK/$1"
  mkdir -p "$d/$CJ" "$d/$JE/references"
  cp "$REPO_ROOT/$CJ/SKILL.md" "$REPO_ROOT/$CJ/REFERENCE.md" "$d/$CJ/"
  cp "$REPO_ROOT/$JE/REFERENCE.md" "$d/$JE/"
  cp "$REPO_ROOT/$JE/references/standard-recipes.md" "$d/$JE/references/"
  echo "$d"
}

run() { bash "$CHECK" --project-dir "$1" >/dev/null 2>&1; echo $?; }

# A. real templates pass
d=$(mk_fixture A)
check "A: real templates exit 0" "0" "$(run "$d")"

# B. {{args}} back under set positional-arguments
d=$(mk_fixture B)
printf '\n```just\nset positional-arguments\n\ntest *args:\n    uv run pytest {{args}}\n```\n' >> "$d/$JE/references/standard-recipes.md"
check "B: {{args}} under positional-arguments exit 1" "1" "$(run "$d")"

# C. {{ args }} in a fence without the setting is plain flag passthrough
d=$(mk_fixture C)
printf '\n```just\ntest *args:\n    cargo test {{ args }}\n```\n' >> "$d/$JE/REFERENCE.md"
check "C: {{ args }} without positional-arguments exit 0" "0" "$(run "$d")"

# D. Python lint loses the format check
d=$(mk_fixture D)
f="$d/$CJ/REFERENCE.md"
grep -vF 'uv run ruff format --check' "$f" > "$f.tmp"; mv "$f.tmp" "$f"
check "D: lint without ruff format --check exit 1" "1" "$(run "$d")"

# E. help rated FAIL again
d=$(mk_fixture E)
printf '\n| `help` | Display available recipes | FAIL if missing |\n' >> "$d/$CJ/SKILL.md"
check "E: help FAIL row exit 1" "1" "$(run "$d")"

# F. groups removed from the configure-justfile template
d=$(mk_fixture F)
f="$d/$CJ/REFERENCE.md"
grep -vF '[group("' "$f" > "$f.tmp"; mv "$f.tmp" "$f"
check "F: template without [group] exit 1" "1" "$(run "$d")"

# G. structured-output contract on both the passing and failing outputs
if [ -f "$CONTRACT" ]; then
  out_ok=$(bash "$CHECK" --project-dir "$WORK/A" 2>/dev/null)
  out_err=$(bash "$CHECK" --project-dir "$WORK/B" 2>/dev/null)
  bash "$CONTRACT" --validate - >/dev/null 2>&1 <<<"$out_ok"
  check "G1: OK output satisfies contract" "0" "$?"
  bash "$CONTRACT" --validate - >/dev/null 2>&1 <<<"$out_err"
  check "G2: ERROR output satisfies contract" "0" "$?"
fi

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$pass" "$fail"
[ "$fail" -eq 0 ]
