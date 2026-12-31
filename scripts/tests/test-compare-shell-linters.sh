#!/usr/bin/env bash
# Regression test for scripts/compare-shell-linters.sh, with a stub uvx.
#
# The script reports differences without failing, so a linter that never ran
# would read as "no differences". TESTS C and D hold that line: a linter that
# does not start, or exits above 1, must exit 2.
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$script_dir/../compare-shell-linters.sh"

pass_count=0
fail_count=0
assert_eq() {
  if [ "$2" = "$3" ]; then
    pass_count=$((pass_count + 1))
  else
    echo "FAIL: $1: expected '$2', got '$3'" >&2
    fail_count=$((fail_count + 1))
  fi
}

fx="$(mktemp -d)"
[ -n "$fx" ] || { echo "mktemp failed" >&2; exit 1; }
trap 'rm -rf "$fx"' EXIT

cat >"$fx/uvx" <<'EOF'
#!/usr/bin/env bash
case "$*" in
  *shuck*--version*) exit "${STUB_SHUCK_START:-0}" ;;
  *--version*) exit 0 ;;
  *shellcheck-py==*) printf '%s\n' "${STUB_SHELLCHECK:-}"; exit 1 ;;
  *" check "*) printf '%s\n' "${STUB_NATIVE:-}"; exit "${STUB_NATIVE_EXIT:-0}" ;;
  *) [ "${SHUCK_SHELLCHECK_COMPAT:-}" = 1 ] || exit 3
     printf '%s\n' "${STUB_COMPAT:-}"; exit 1 ;;
esac
EOF
chmod +x "$fx/uvx"

compare() { env PATH="$fx:$PATH" "$@" bash "$script" a.sh 2>/dev/null; }
value() { sed -n "s/^$1=//p" <<<"$2"; }

one='a.sh:1:2: note: quote it [SC2086]'
two='a.sh:9:1: warning: unused [SC2034]'

# TEST A: agreement.
out="$(compare STUB_SHELLCHECK="$one" STUB_COMPAT="$one")"
assert_eq "A exit" 0 $?
assert_eq "A findings" 1 "$(value SHELLCHECK_FINDINGS "$out")"
assert_eq "A missed" 0 "$(value SHUCK_MISSED "$out")"
assert_eq "A extra" 0 "$(value SHUCK_EXTRA "$out")"

# TEST B: each kind of difference is counted and named, and still exits 0.
out="$(compare STUB_SHELLCHECK="$one" STUB_COMPAT="$two" STUB_NATIVE='a.sh:3:1: error[C001] bad' STUB_NATIVE_EXIT=1)"
assert_eq "B exit" 0 $?
assert_eq "B missed" 1 "$(value SHUCK_MISSED "$out")"
assert_eq "B extra" 1 "$(value SHUCK_EXTRA "$out")"
assert_eq "B native errors" 1 "$(value SHUCK_NATIVE_ERRORS "$out")"
assert_eq "B names the missed finding" 1 "$(grep -c '^  - a.sh:1:SC2086$' <<<"$out")"

# TEST C: shuck does not start.
compare STUB_SHUCK_START=1 >/dev/null
assert_eq "C exit" 2 $?

# TEST D: a linter crashes.
compare STUB_NATIVE_EXIT=101 >/dev/null
assert_eq "D exit" 2 $?

# TEST E: no files.
bash "$script" 2>/dev/null
assert_eq "E exit" 2 $?

echo "compare-shell-linters: $pass_count passed, $fail_count failed"
[ "$fail_count" -eq 0 ]
