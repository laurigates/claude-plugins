#!/usr/bin/env bash
# Compare shellcheck with shuck on the given shell scripts, for the shuck trial.
#
# shuck (https://github.com/ewhauser/shuck) is a faster linter that may take
# over from the current one. During the trial the shellcheck-py pre-commit hook
# stays, and plugin-pr-checks.yml runs this script on each PR's changed scripts.
# It only reports: a difference between the linters never fails the check.
#
# Usage: compare-shell-linters.sh <file>...
#   SHUCK_VERSION=x.y.z   shuck-cli release to run (default: latest)
#
# The reference run uses the version of the shellcheck-py hook in
# .pre-commit-config.yaml. shuck runs twice: in ShellCheck-compatible mode,
# compared per file, line and SC code, and in its native mode, where only
# error-level findings are listed.
#
# Exit status: 0 when both linters ran, whatever they found; 2 when one did not.
# Differences stay STATUS=OK: the SHUCK_* counts are the result to collect.
set -uo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
shuck_version="${SHUCK_VERSION:-latest}"

fail() {
  echo "compare-shell-linters.sh: $1" >&2
  exit 2
}

if [ $# -eq 0 ]; then
  fail "no files given"
fi

shellcheck_version="$(sed -n '/shellcheck-py\/shellcheck-py/,/rev:/s/^ *rev: v//p' "$repo_root/.pre-commit-config.yaml")"
[ -n "$shellcheck_version" ] || fail "no shellcheck-py rev in .pre-commit-config.yaml"

out="$(mktemp -d)"
[ -n "$out" ] || fail "mktemp failed"
trap 'rm -rf "$out"' EXIT

# run <name> <command...>: both linters exit 1 for findings; more is a failure.
run() {
  local name="$1" status=0
  shift
  "$@" >"$out/$name.txt" 2>"$out/$name.err" || status=$?
  if [ "$status" -gt 1 ]; then
    cat "$out/$name.err" >&2
    fail "$name exited $status"
  fi
}

shuck=(uvx --from "shuck-cli@$shuck_version" shuck)
# Prove each tool starts: a uvx install failure also exits 1, like a finding.
uvx --from "shellcheck-py==$shellcheck_version" shellcheck --version >/dev/null || fail "shellcheck did not start"
"${shuck[@]}" --version >/dev/null || fail "shuck did not start"

run shellcheck uvx --from "shellcheck-py==$shellcheck_version" shellcheck -f gcc "$@"
run compat env SHUCK_SHELLCHECK_COMPAT=1 "${shuck[@]}" -f gcc "$@"
run native "${shuck[@]}" check --no-cache --output-format concise "$@"

# file:line:SCxxxx, one per finding.
keys() {
  sed -nE 's/^([^:]+):([0-9]+):[0-9]+:.*\[(SC[0-9]+)\].*/\1:\2:\3/p' "$out/$1.txt" | sort -u
}
keys shellcheck >"$out/shellcheck.keys"
keys compat >"$out/compat.keys"
comm -23 "$out/shellcheck.keys" "$out/compat.keys" >"$out/missed"
comm -13 "$out/shellcheck.keys" "$out/compat.keys" >"$out/extra"
grep 'error\[' "$out/native.txt" >"$out/errors" || true

count() { wc -l <"$1" | tr -d ' '; }

echo "=== SHELL LINTER COMPARISON ==="
echo "FILES=$#"
echo "SHELLCHECK_FINDINGS=$(count "$out/shellcheck.keys")"
echo "SHUCK_MISSED=$(count "$out/missed")"
sed 's/^/  - /' "$out/missed"
echo "SHUCK_EXTRA=$(count "$out/extra")"
sed 's/^/  - /' "$out/extra"
echo "SHUCK_NATIVE_ERRORS=$(count "$out/errors")"
sed 's/^/  - /' "$out/errors"
echo "STATUS=OK"
echo "ISSUE_COUNT=0"
echo "=== END SHELL LINTER COMPARISON ==="
