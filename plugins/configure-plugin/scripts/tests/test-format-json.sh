#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016 # `cond && ok || bad` is safe: ok always succeeds; '$schema' is literal JSON
# Regression tests for format-json.sh — the helper configure-mcp and
# configure-claude-plugins run after writing .mcp.json / .claude/settings.json
# so the file matches the target repo's formatter (#3850).
#
# Covers: the built-in layout (objects expanded, a short scalar array on one
# line, a long one expanded, 80-column limit counting indent, key and comma);
# biome detection with the version resolved from node_modules first, then the
# package.json range, never the biome.json $schema (scansift: schema 2.3.8,
# resolved 2.6.3); prettier detection; a failing formatter is an ERROR; invalid
# JSON is an ERROR and the file is left alone; the structured-output contract.
# Formatters are PATH stubs that record their argv, so the suite is hermetic.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HELPER="$SCRIPT_DIR/../format-json.sh"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"
CONTRACT="$REPO_ROOT/scripts/check-structured-output-contract.sh"

pass=0
fail=0
ok() { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); printf 'FAIL: %s\n' "$1"; [ -n "${2:-}" ] && printf '%s\n' "$2"; }
check() { if grep -qF -e "$3" <<<"$2"; then ok; else bad "$1 (expected: $3)" "$2"; fi; }
check_absent() { if grep -qF -e "$3" <<<"$2"; then bad "$1 (unexpected: $3)" "$2"; else ok; fi; }

SANDBOX="$(mktemp -d)" || { echo "mktemp failed"; exit 1; }
[ -n "$SANDBOX" ] || { echo "empty sandbox path"; exit 1; }
trap 'rm -rf "$SANDBOX"' EXIT

# Stub bin: bunx and npx record their argv (and cwd) and succeed, unless
# STUB_FAIL=1. No real formatter or network is ever reached.
STUB_BIN="$SANDBOX/bin"
mkdir -p "$STUB_BIN"
for tool in bunx npx; do
  cat >"$STUB_BIN/$tool" <<EOF
#!/usr/bin/env bash
printf '%s %s\n' "$tool" "\$*" >>"\$STUB_LOG"
printf 'CWD=%s\n' "\$(pwd)" >>"\$STUB_LOG"
[ "\${STUB_FAIL:-0}" = 1 ] && { echo "formatter exploded" >&2; exit 3; }
exit 0
EOF
  chmod +x "$STUB_BIN/$tool"
done
[ -x "$STUB_BIN/bunx" ] && [ -x "$STUB_BIN/npx" ] || { echo "stubs not executable"; exit 1; }
export PATH="$STUB_BIN:$PATH"
export STUB_LOG="$SANDBOX/stub.log"

new_repo() { local d="$SANDBOX/$1"; mkdir -p "$d/.claude"; printf '%s' "$d"; }

# --- Case 1: no formatter configured -> built-in layout --------------------
r1="$(new_repo builtin)"
printf '%s' '{"mcpServers":{"context7":{"command":"npx","args":["-y","@upstash/context7-mcp"],"env":{}},"long":{"command":"uvx","args":["--from","git+https://github.com/example/some-long-server-name","server-entrypoint","--flag"]}},"empty":[]}' >"$r1/.mcp.json"
: >"$STUB_LOG"
out1="$(bash "$HELPER" --project-dir "$r1" .mcp.json)"; rc1=$?
[ "$rc1" -eq 0 ] && ok || bad "builtin: exit $rc1" "$out1"
check "builtin: formatter" "$out1" "FORMATTER=builtin"
check "builtin: status" "$out1" "STATUS=OK"
[ ! -s "$STUB_LOG" ] && ok || bad "builtin: no external formatter may run" "$(cat "$STUB_LOG")"
expected1='{
  "mcpServers": {
    "context7": {
      "command": "npx",
      "args": ["-y", "@upstash/context7-mcp"],
      "env": {}
    },
    "long": {
      "command": "uvx",
      "args": [
        "--from",
        "git+https://github.com/example/some-long-server-name",
        "server-entrypoint",
        "--flag"
      ]
    }
  },
  "empty": []
}'
actual1="$(cat "$r1/.mcp.json")"
[ "$actual1" = "$expected1" ] && ok || bad "builtin: layout" "$(diff <(printf '%s\n' "$expected1") <(printf '%s\n' "$actual1"))"
[ "$(tail -c1 "$r1/.mcp.json" | od -An -c | tr -d ' ')" = '\n' ] && ok || bad "builtin: trailing newline"

# 80-column boundary: an array whose one-line form ends exactly at column 80
# stays inline; one character more expands it. Indent 2 + "k": + [..] + no comma.
r1b="$(new_repo width)"
inline80="$(python3 -c 'import json; s="x"*(80-2-len("\"k\": ")-len("[\"\"]")); print(json.dumps({"k":[s]}))')"
printf '%s' "$inline80" >"$r1b/a.json"
bash "$HELPER" --project-dir "$r1b" a.json >/dev/null
[ "$(wc -l <"$r1b/a.json" | tr -d ' ')" = 3 ] && ok || bad "width: 80 columns stays inline" "$(cat "$r1b/a.json")"
inline81="$(python3 -c 'import json; s="x"*(81-2-len("\"k\": ")-len("[\"\"]")); print(json.dumps({"k":[s]}))')"
printf '%s' "$inline81" >"$r1b/b.json"
bash "$HELPER" --project-dir "$r1b" b.json >/dev/null
[ "$(wc -l <"$r1b/b.json" | tr -d ' ')" = 5 ] && ok || bad "width: 81 columns expands" "$(cat "$r1b/b.json")"
# A trailing comma counts toward the width.
printf '%s' "$(python3 -c 'import json; s="x"*(80-2-len("\"k\": ")-len("[\"\"]")); print(json.dumps({"k":[s],"z":1}))')" >"$r1b/c.json"
bash "$HELPER" --project-dir "$r1b" c.json >/dev/null
grep -q '^  "k": \[$' "$r1b/c.json" && ok || bad "width: trailing comma counts" "$(cat "$r1b/c.json")"

# --- Case 2: biome, version from node_modules beats package.json and schema --
r2="$(new_repo biome-nm)"
printf '{"$schema":"https://biomejs.dev/schemas/2.3.8/schema.json"}\n' >"$r2/biome.json"
printf '{"devDependencies":{"@biomejs/biome":"^2.5.0"}}\n' >"$r2/package.json"
mkdir -p "$r2/node_modules/@biomejs/biome"
printf '{"name":"@biomejs/biome","version":"2.6.3"}\n' >"$r2/node_modules/@biomejs/biome/package.json"
printf '{"a":[1,2]}' >"$r2/.claude/settings.json"
: >"$STUB_LOG"
out2="$(bash "$HELPER" --project-dir "$r2" .claude/settings.json)"; rc2=$?
[ "$rc2" -eq 0 ] && ok || bad "biome-nm: exit $rc2" "$out2"
check "biome-nm: formatter" "$out2" "FORMATTER=biome"
check "biome-nm: version" "$out2" "FORMATTER_VERSION=2.6.3"
check "biome-nm: invocation" "$(cat "$STUB_LOG")" "bunx @biomejs/biome@2.6.3 format --write --no-errors-on-unmatched .claude/settings.json"
check "biome-nm: runs in project dir" "$(cat "$STUB_LOG")" "CWD=$r2"
check_absent "biome-nm: never the schema version" "$(cat "$STUB_LOG")" "2.3.8"
# The built-in layout is applied first, so the file is sane even before biome.
grep -q '"a": \[1, 2\]' "$r2/.claude/settings.json" && ok || bad "biome-nm: built-in layout first" "$(cat "$r2/.claude/settings.json")"

# --- Case 3: biome, no node_modules -> package.json range, not the schema ---
r3="$(new_repo biome-pkg)"
printf '{"$schema":"https://biomejs.dev/schemas/2.3.8/schema.json"}\n' >"$r3/biome.jsonc"
printf '{"devDependencies":{"@biomejs/biome":"^2.6.3"}}\n' >"$r3/package.json"
printf '{}' >"$r3/.mcp.json"
: >"$STUB_LOG"
out3="$(bash "$HELPER" --project-dir "$r3" .mcp.json)"
check "biome-pkg: version from package.json" "$out3" "FORMATTER_VERSION=2.6.3"
check "biome-pkg: invocation" "$(cat "$STUB_LOG")" "bunx @biomejs/biome@2.6.3 format --write"

# --- Case 4: biome with no resolvable version -> WARN, unpinned -------------
r4="$(new_repo biome-unpinned)"
printf '{"$schema":"https://biomejs.dev/schemas/2.3.8/schema.json"}\n' >"$r4/biome.json"
printf '{}' >"$r4/.mcp.json"
: >"$STUB_LOG"
out4="$(bash "$HELPER" --project-dir "$r4" .mcp.json)"; rc4=$?
[ "$rc4" -eq 0 ] && ok || bad "biome-unpinned: WARN exits 0" "$out4"
check "biome-unpinned: status" "$out4" "STATUS=WARN"
check "biome-unpinned: reason" "$out4" "REASON=formatter_version_unresolved"
check "biome-unpinned: invocation" "$(cat "$STUB_LOG")" "bunx @biomejs/biome format --write"
check_absent "biome-unpinned: never the schema version" "$(cat "$STUB_LOG")" "2.3.8"

# --- Case 5: prettier --------------------------------------------------------
r5="$(new_repo prettier)"
printf '{}\n' >"$r5/.prettierrc"
printf '{"devDependencies":{"prettier":"~3.4.2"}}\n' >"$r5/package.json"
printf '{}' >"$r5/.mcp.json"
: >"$STUB_LOG"
out5="$(bash "$HELPER" --project-dir "$r5" .mcp.json)"
check "prettier: formatter" "$out5" "FORMATTER=prettier"
check "prettier: invocation" "$(cat "$STUB_LOG")" "npx --yes prettier@3.4.2 --write .mcp.json"
# A "prettier" key in package.json also counts as configured.
r5b="$(new_repo prettier-pkg)"
printf '{"prettier":{"semi":false}}\n' >"$r5b/package.json"
printf '{}' >"$r5b/.mcp.json"
out5b="$(bash "$HELPER" --project-dir "$r5b" .mcp.json)"
check "prettier-pkg: formatter" "$out5b" "FORMATTER=prettier"

# --- Case 6: the formatter fails -> ERROR, exit 1 ----------------------------
: >"$STUB_LOG"
out6="$(STUB_FAIL=1 bash "$HELPER" --project-dir "$r3" .mcp.json)"; rc6=$?
[ "$rc6" -eq 1 ] && ok || bad "formatter-fails: exit $rc6" "$out6"
check "formatter-fails: status" "$out6" "STATUS=ERROR"
check "formatter-fails: reason" "$out6" "REASON=formatter_failed"

# --- Case 7: invalid JSON -> ERROR, file untouched ---------------------------
r7="$(new_repo invalid)"
printf '{"a": [1,' >"$r7/.mcp.json"
out7="$(bash "$HELPER" --project-dir "$r7" .mcp.json)"; rc7=$?
[ "$rc7" -eq 1 ] && ok || bad "invalid: exit $rc7" "$out7"
check "invalid: reason" "$out7" "REASON=invalid_json"
[ "$(cat "$r7/.mcp.json")" = '{"a": [1,' ] && ok || bad "invalid: file must be untouched"

# --- Case 8: usage errors -----------------------------------------------------
out8="$(bash "$HELPER" --project-dir "$r1" 2>&1)"; rc8=$?
[ "$rc8" -eq 2 ] && ok || bad "usage: no files exits 2 (got $rc8)" "$out8"
rc8c=0; timeout 5 bash "$HELPER" --project-dir >/dev/null 2>&1 || rc8c=$?
[ "$rc8c" -eq 2 ] && ok || bad "usage: --project-dir with no value exits 2 (got $rc8c)" ""
out8b="$(bash "$HELPER" --project-dir "$r1" missing.json)"; rc8b=$?
[ "$rc8b" -eq 1 ] && ok || bad "missing file exits 1 (got $rc8b)" "$out8b"
check "missing file: reason" "$out8b" "REASON=missing_file"

# --- Contract -----------------------------------------------------------------
if [ -f "$CONTRACT" ]; then
  for o in "$out1" "$out4" "$out6" "$out7"; do
    if v="$(printf '%s\n' "$o" | bash "$CONTRACT" --validate 2>&1)"; then ok; else bad "contract" "$v"$'\n'"$o"; fi
  done
fi

echo "PASS=$pass FAIL=$fail"
[ "$fail" -eq 0 ] || exit 1
echo "ALL TESTS PASSED"
