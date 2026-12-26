#!/usr/bin/env bash
# shellcheck disable=SC2016  # snippets are expanded by the child bash, not here
# Regression tests for lib/hook-block.sh (#3532).
#
# Since Claude Code 2.1.317 the harness labels plugin hook output
# "[command hook N]" with no script path, so friction_parse.py cannot tell
# which plugin build produced a block. A blocking hook sources
# lib/hook-block.sh and appends "[<plugin>@<version>]", read from its own
# .claude-plugin/plugin.json, to the block message. Verifies:
#  - the marker comes from CLAUDE_PLUGIN_ROOT when that root has a manifest,
#    and from the library's own location otherwise;
#  - hook_block_msg appends the marker as the message's last line, and
#    hook_block writes it to stderr and exits 2;
#  - fail safe: an unreadable, invalid or partial manifest, or no jq on PATH,
#    still blocks with exit 2 and the original message; the marker is dropped
#    (no name) or reads @unknown (no usable version), never a crash;
#  - the helpers work under `set -euo pipefail`, which most hooks enable.
#
# Run: bash plugins/hooks-plugin/hooks/test-hook-block-lib.sh
# Exit 0 = all tests pass, Exit 1 = failures
set -uo pipefail

LIB="$(cd "$(dirname "$0")" && pwd)/lib/hook-block.sh"
PASS=0
FAIL=0

WORK="$(mktemp -d)" || { echo "mktemp -d failed" >&2; exit 1; }
if [ -z "$WORK" ] || [ ! -d "$WORK" ]; then echo "mktemp -d failed" >&2; exit 1; fi
trap 'rm -rf "$WORK"' EXIT

ok() { PASS=$((PASS + 1)); echo "  PASS: $1"; }
ko() { FAIL=$((FAIL + 1)); echo "  FAIL: $1"; [ $# -gt 1 ] && printf '        %s\n' "$2"; }

assert_eq() { # assert_eq <label> <expected> <actual>
  if [ "$2" = "$3" ]; then ok "$1"; else ko "$1" "expected [$2] got [$3]"; fi
}

# make_plugin <dir> <plugin.json content|-> : a plugin tree holding a copy of
# the library at hooks/lib/hook-block.sh, as a per-plugin copy would sit.
make_plugin() {
  local dir="$1" manifest="$2"
  mkdir -p "$dir/.claude-plugin" "$dir/hooks/lib"
  cp "$LIB" "$dir/hooks/lib/hook-block.sh"
  if [ "$manifest" != "-" ]; then
    printf '%s\n' "$manifest" > "$dir/.claude-plugin/plugin.json"
  fi
}

# run_lib <plugin-dir> <bash snippet> [env assignments...]: sources the copy
# in <plugin-dir> under set -euo pipefail and runs the snippet. stdout and
# stderr go to $WORK/out and $WORK/err; the exit code is echoed.
run_lib() {
  local dir="$1" snippet="$2"; shift 2
  env -u CLAUDE_PLUGIN_ROOT "$@" bash -c "set -euo pipefail; . \"$dir/hooks/lib/hook-block.sh\"; $snippet" \
    >"$WORK/out" 2>"$WORK/err"
  echo $?
}

echo "=== hook-block.sh library ==="

[ -f "$LIB" ] || { echo "  FAIL: library not found at $LIB"; exit 1; }

GOOD='{"name": "demo-plugin", "version": "1.42.0", "author": {"name": "Someone"}}'
make_plugin "$WORK/good" "$GOOD"

echo "-- marker from the library's own plugin.json"
rc="$(run_lib "$WORK/good" 'hook_version_marker')"
assert_eq "hook_version_marker exits 0" 0 "$rc"
assert_eq "marker reads [name@version]" "[demo-plugin@1.42.0]" "$(cat "$WORK/out")"

echo "-- CLAUDE_PLUGIN_ROOT wins when it has a manifest"
make_plugin "$WORK/other" '{"name": "other-plugin", "version": "2.0.1"}'
rc="$(run_lib "$WORK/good" 'hook_version_marker' CLAUDE_PLUGIN_ROOT="$WORK/other")"
assert_eq "marker from CLAUDE_PLUGIN_ROOT" "[other-plugin@2.0.1]" "$(cat "$WORK/out")"
rc="$(run_lib "$WORK/good" 'hook_version_marker' CLAUDE_PLUGIN_ROOT="$WORK/missing-root")"
assert_eq "CLAUDE_PLUGIN_ROOT without a manifest falls back to the lib's plugin" \
  "[demo-plugin@1.42.0]" "$(cat "$WORK/out")"

echo "-- hook_block_msg appends the marker as the last line"
rc="$(run_lib "$WORK/good" 'hook_block_msg "BLOCKED: no."')"
assert_eq "hook_block_msg exits 0" 0 "$rc"
assert_eq "message then marker" "$(printf 'BLOCKED: no.\n[demo-plugin@1.42.0]')" "$(cat "$WORK/out")"
rc="$(run_lib "$WORK/good" 'hook_block_msg "$(printf "line one\nline two")"')"
assert_eq "multi-line message keeps its lines" \
  "$(printf 'line one\nline two\n[demo-plugin@1.42.0]')" "$(cat "$WORK/out")"

echo "-- hook_block writes to stderr and exits 2"
rc="$(run_lib "$WORK/good" 'hook_block "BLOCKED: stop."; echo unreachable')"
assert_eq "hook_block exits 2" 2 "$rc"
assert_eq "hook_block stderr" "$(printf 'BLOCKED: stop.\n[demo-plugin@1.42.0]')" "$(cat "$WORK/err")"
assert_eq "hook_block prints nothing on stdout" "" "$(cat "$WORK/out")"

echo "-- a block() built on the helper, as hooks define it"
rc="$(run_lib "$WORK/good" 'block() { hook_block "$1"; }; block "KUBECTL SAFETY: x"')"
assert_eq "block() exits 2" 2 "$rc"
assert_eq "block() stderr carries the marker" \
  "$(printf 'KUBECTL SAFETY: x\n[demo-plugin@1.42.0]')" "$(cat "$WORK/err")"

echo "-- fail safe: the hook still blocks"
make_plugin "$WORK/nomanifest" "-"
rc="$(run_lib "$WORK/nomanifest" 'hook_block "BLOCKED: a."')"
assert_eq "missing plugin.json: exit 2" 2 "$rc"
assert_eq "missing plugin.json: message without marker" "BLOCKED: a." "$(cat "$WORK/err")"

make_plugin "$WORK/invalid" '{"name": "demo-plugin", "version": '
rc="$(run_lib "$WORK/invalid" 'hook_block "BLOCKED: b."')"
assert_eq "invalid JSON: exit 2" 2 "$rc"
assert_eq "invalid JSON: message without marker" "BLOCKED: b." "$(cat "$WORK/err")"

make_plugin "$WORK/noversion" '{"name": "demo-plugin"}'
rc="$(run_lib "$WORK/noversion" 'hook_block "BLOCKED: c."')"
assert_eq "no version: exit 2" 2 "$rc"
assert_eq "no version: marker reads @unknown" "$(printf 'BLOCKED: c.\n[demo-plugin@unknown]')" "$(cat "$WORK/err")"

make_plugin "$WORK/badversion" '{"name": "demo-plugin", "version": "1.2.3]x"}'
rc="$(run_lib "$WORK/badversion" 'hook_version_marker')"
assert_eq "non-semver version reads @unknown" "[demo-plugin@unknown]" "$(cat "$WORK/out")"

make_plugin "$WORK/noname" '{"version": "1.0.0"}'
rc="$(run_lib "$WORK/noname" 'hook_block "BLOCKED: d."')"
assert_eq "no name: exit 2" 2 "$rc"
assert_eq "no name: marker dropped" "BLOCKED: d." "$(cat "$WORK/err")"

make_plugin "$WORK/unreadable" "$GOOD"
chmod 000 "$WORK/unreadable/.claude-plugin/plugin.json"
if [ -r "$WORK/unreadable/.claude-plugin/plugin.json" ]; then
  echo "  SKIP: unreadable manifest (running as root, chmod 000 does not deny reads)"
else
  rc="$(run_lib "$WORK/unreadable" 'hook_block "BLOCKED: e."')"
  assert_eq "unreadable plugin.json: exit 2" 2 "$rc"
  assert_eq "unreadable plugin.json: message without marker" "BLOCKED: e." "$(cat "$WORK/err")"
fi
chmod 644 "$WORK/unreadable/.claude-plugin/plugin.json"

echo "-- the documented sourcing lines, without the library"
# The lines come from the library header, so the recipe that hooks copy is the
# one tested. bash 3.2 (macOS) runs this suite too, where `. missing || …`
# under set -e exits 1.
recipe="$(sed -n -e 's/^#   \(_lib=.*\)/\1/p' -e 's/^#   \(if \[ -r .*\)/\1/p' "$LIB")"
assert_eq "the header carries both sourcing lines" 2 "$(printf '%s\n' "$recipe" | wc -l | tr -d ' ')"
mkdir -p "$WORK/copied"
printf '%s\n' 'set -euo pipefail' "$recipe" 'hook_block_msg "BLOCKED: g." >&2' 'exit 2' > "$WORK/copied/guard.sh"
rc=0; "$BASH" "$WORK/copied/guard.sh" >"$WORK/out" 2>"$WORK/err" || rc=$?
assert_eq "no library: exit 2" 2 "$rc"
assert_eq "no library: message without marker" "BLOCKED: g." "$(cat "$WORK/err")"
make_plugin "$WORK/copied-lib" "$GOOD"
cp "$WORK/copied/guard.sh" "$WORK/copied-lib/hooks/guard.sh"
rc=0; env -u CLAUDE_PLUGIN_ROOT "$BASH" "$WORK/copied-lib/hooks/guard.sh" >"$WORK/out" 2>"$WORK/err" || rc=$?
assert_eq "library present: exit 2" 2 "$rc"
assert_eq "library present: message then marker" "$(printf 'BLOCKED: g.\n[demo-plugin@1.42.0]')" "$(cat "$WORK/err")"

echo "-- no jq on PATH: the manifest is read without it"
mkdir -p "$WORK/bin-nojq"
for t in bash cat dirname env; do
  p="$(command -v "$t")" && ln -sf "$p" "$WORK/bin-nojq/$t"
done
rc="$(run_lib "$WORK/good" 'hook_block "BLOCKED: f."' PATH="$WORK/bin-nojq")"
assert_eq "no jq: exit 2" 2 "$rc"
assert_eq "no jq: marker still read" "$(printf 'BLOCKED: f.\n[demo-plugin@1.42.0]')" "$(cat "$WORK/err")"

echo "-- the shipped library reads hooks-plugin's own manifest"
want_version="$(jq -r .version "$(dirname "$LIB")/../../.claude-plugin/plugin.json")"
got="$(env -u CLAUDE_PLUGIN_ROOT bash -c ". \"$LIB\"; hook_version_marker")"
assert_eq "canonical lib marker" "[hooks-plugin@$want_version]" "$got"

echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
