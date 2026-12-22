#!/usr/bin/env bash
# Regression test for plugins/testing-plugin/skills/contract-fixture-mirror/scripts/contract-mirrors.sh
#
# A stub `gh` (GH_BIN) serves remote files from a fixture tree, so the test
# needs no network. Pins:
#   A. matching mirrors pass, STATUS=OK, exit 0
#   B. one changed byte is mirror_drift, exit 1, REASON names the file
#   C. a failed fetch is fetch_failed, never a pass
#   D. a missing local fixture is local_missing
#   E. a manifest with no mirrors, or no manifest, is an error, never OK
#   F. the ref column defaults to main and is passed through when set
#   G. every output satisfies the structured-output contract
#   H. CRLF line endings and an inline comment after the last field still match
#   I. a flag missing its value is a usage error, exit 2
#
# Run: bash plugins/testing-plugin/skills/contract-fixture-mirror/scripts/tests/test-contract-mirrors.sh
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
script="$here/../contract-mirrors.sh"
repo_root="$(cd "$here/../../../../../.." && pwd)"
contract="$repo_root/scripts/check-structured-output-contract.sh"

PASS=0
FAIL=0
check() { if [ "$2" = true ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); echo "FAIL: $1" >&2; fi; }
has() { grep -qx -- "$2" <<<"$1" && echo true || echo false; }
contains() { grep -q -- "$2" <<<"$1" && echo true || echo false; }
valid() { printf '%s\n' "$1" | bash "$contract" --validate - >/dev/null 2>&1 && echo true || echo false; }

tmp="$(mktemp -d)"
[ -n "$tmp" ] || { echo "mktemp failed" >&2; exit 1; }
trap 'rm -rf "$tmp"' EXIT

# Stub gh: `gh api -H <hdr> repos/<owner>/<repo>/contents/<path>?ref=<ref>`
# serves $REMOTE_ROOT/<owner>/<repo>/<ref>/<path>, logs the call, fails if absent.
mkdir -p "$tmp/bin"
cat >"$tmp/bin/gh" <<'STUB'
#!/usr/bin/env bash
endpoint="${*: -1}"
echo "$endpoint" >>"$REMOTE_ROOT/calls.log"
rest="${endpoint#repos/}"
owner_repo="${rest%%/contents/*}"
path_ref="${rest#*/contents/}"
path="${path_ref%%\?ref=*}"
ref="${path_ref##*\?ref=}"
f="$REMOTE_ROOT/$owner_repo/$ref/$path"
[ -f "$f" ] || { echo "gh: Not Found (HTTP 404)" >&2; exit 1; }
cat "$f"
STUB
chmod +x "$tmp/bin/gh"
export GH_BIN="$tmp/bin/gh"
export REMOTE_ROOT="$tmp/remote"

put() { mkdir -p "$(dirname "$1")"; printf '%s\n' "$2" >"$1"; }
run() { OUT="$(bash "$script" --project-dir "$1" "${@:2}" 2>&1)"; RC=$?; }

put "$REMOTE_ROOT/acme/producer/main/tests/fixtures/expected.json" '{"title": "t", "comments": 3}'
put "$REMOTE_ROOT/acme/parser/v2/fixtures/body.md" '## Content'

# --- A + F ---------------------------------------------------------------------
echo "=== A/F: matching mirrors ==="
p="$tmp/ok"
put "$p/tests/fixtures/thread.json" '{"title": "t", "comments": 3}'
put "$p/tests/fixtures/body.md" '## Content'
printf '# local\trepo\tremote\tref\ntests/fixtures/thread.json\tacme/producer\ttests/fixtures/expected.json\ntests/fixtures/body.md\tacme/parser\tfixtures/body.md\tv2\n' >"$p/mirrors.tsv"
: >"$REMOTE_ROOT/calls.log"
run "$p" --manifest mirrors.tsv
check "matching exits 0" "$([ "$RC" -eq 0 ] && echo true || echo false)"
check "matching STATUS=OK" "$(has "$OUT" STATUS=OK)"
check "two mirrors checked" "$(has "$OUT" MIRRORS_CHECKED=2)"
check "two mirrors matched" "$(has "$OUT" MIRRORS_MATCHED=2)"
check "ref defaults to main" "$(contains "$(cat "$REMOTE_ROOT/calls.log")" 'expected.json?ref=main')"
check "explicit ref is passed" "$(contains "$(cat "$REMOTE_ROOT/calls.log")" 'body.md?ref=v2')"
check "OK output satisfies the contract" "$(valid "$OUT")"

# --- B ---------------------------------------------------------------------------
echo "=== B: drift ==="
p="$tmp/drift"
put "$p/tests/fixtures/thread.json" '{"title": "t", "comments": 4}'
mkdir -p "$p/.github"
printf 'tests/fixtures/thread.json\tacme/producer\ttests/fixtures/expected.json\n' >"$p/.github/contract-mirrors.tsv"
run "$p"
check "drift exits 1" "$([ "$RC" -eq 1 ] && echo true || echo false)"
check "drift is STATUS=ERROR" "$(has "$OUT" STATUS=ERROR)"
check "drift REASON names the file" "$(has "$OUT" 'REASON=mirror_drift: tests/fixtures/thread.json')"
check "drift names the remote" "$(contains "$OUT" 'REMOTE=acme/producer:tests/fixtures/expected.json@main')"
check "default manifest path is used" "$(has "$OUT" MANIFEST=.github/contract-mirrors.tsv)"
check "drift output satisfies the contract" "$(valid "$OUT")"

# --- C ---------------------------------------------------------------------------
echo "=== C: fetch failure is not a pass ==="
p="$tmp/fetch"
put "$p/a.json" '{}'
printf 'a.json\tacme/gone\ta.json\n' >"$p/m.tsv"
run "$p" --manifest m.tsv
check "fetch failure exits 1" "$([ "$RC" -eq 1 ] && echo true || echo false)"
check "fetch failure is typed" "$(contains "$OUT" 'TYPE=fetch_failed')"
check "fetch failure carries gh's message" "$(contains "$OUT" 'Not Found')"

# --- D ---------------------------------------------------------------------------
echo "=== D: missing local fixture ==="
p="$tmp/local"
mkdir -p "$p"
printf 'nope.json\tacme/producer\ttests/fixtures/expected.json\n' >"$p/m.tsv"
run "$p" --manifest m.tsv
check "missing local exits 1" "$([ "$RC" -eq 1 ] && echo true || echo false)"
check "missing local is typed" "$(contains "$OUT" 'TYPE=local_missing')"

# --- E ---------------------------------------------------------------------------
echo "=== E: empty or absent manifest ==="
p="$tmp/empty"
mkdir -p "$p"
printf '# nothing yet\n\n' >"$p/m.tsv"
run "$p" --manifest m.tsv
check "empty manifest exits 1" "$([ "$RC" -eq 1 ] && echo true || echo false)"
check "empty manifest is nothing_checked" "$(contains "$OUT" 'TYPE=nothing_checked')"
check "empty output satisfies the contract" "$(valid "$OUT")"
run "$p"
check "absent manifest exits 1" "$([ "$RC" -eq 1 ] && echo true || echo false)"
check "absent manifest is typed" "$(contains "$OUT" 'TYPE=manifest_missing')"

# --- H ---------------------------------------------------------------------------
echo "=== H: CRLF and inline comments ==="
p="$tmp/crlf"
put "$p/tests/fixtures/thread.json" '{"title": "t", "comments": 3}'
put "$p/tests/fixtures/body.md" '## Content'
printf 'tests/fixtures/thread.json\tacme/producer\ttests/fixtures/expected.json  # producer\r\ntests/fixtures/body.md\tacme/parser\tfixtures/body.md\tv2 # parser\r\n' >"$p/m.tsv"
: >"$REMOTE_ROOT/calls.log"
run "$p" --manifest m.tsv
check "CRLF manifest exits 0" "$([ "$RC" -eq 0 ] && echo true || echo false)"
check "CRLF manifest matches both" "$(has "$OUT" MIRRORS_MATCHED=2)"
check "inline comment leaves no blank in the ref" "$(contains "$(cat "$REMOTE_ROOT/calls.log")" 'body.md?ref=v2$')"

# --- I ---------------------------------------------------------------------------
echo "=== I: flag without a value ==="
OUT="$(bash "$script" --manifest 2>&1)"; RC=$?
check "missing flag value exits 2" "$([ "$RC" -eq 2 ] && echo true || echo false)"
check "missing flag value is named" "$(contains "$OUT" 'needs a value')"

echo ""
echo "Passed: $PASS  Failed: $FAIL"
[ "$FAIL" -eq 0 ]
