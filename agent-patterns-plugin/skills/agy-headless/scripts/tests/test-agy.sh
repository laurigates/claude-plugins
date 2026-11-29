#!/usr/bin/env bash
# Regression suite for agy-headless/scripts/agy.sh, run against a stub `agy`.
#
# Load-bearing invariants:
#   - `run --resume <id>` is REFUSED (exit 2) while that conversation is listed
#     `active` — agy itself does not refuse, it writes into the open session
#   - a title containing the word "active" does not mark an idle conversation live
#   - --allow-live lets the resume through
#   - status SUCCESS -> exit 0 and CONVERSATION_ID=; status ERROR -> exit 1 and REASON=
#   - non-JSON output -> STATUS=ERROR, exit 1
#
# Run: bash agent-patterns-plugin/skills/agy-headless/scripts/tests/test-agy.sh
set -uo pipefail

here=$(cd "$(dirname "$0")" && pwd)
script="$here/../agy.sh"

sandbox=$(mktemp -d "${TMPDIR:-/tmp}/test-agy.XXXXXX") || exit 1
if [ -z "$sandbox" ] || [ ! -d "$sandbox" ]; then
  echo "FAIL: mktemp -d produced no directory" >&2
  exit 1
fi
cleanup() { rm -rf "$sandbox"; }
trap cleanup EXIT

pass=0
fail=0
ok() { printf 'PASS %s\n' "$1"; pass=$((pass + 1)); }
bad() { printf 'FAIL %s\n' "$1"; fail=$((fail + 1)); }
assert_eq() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1 (expected '$3', got '$2')"; fi; }
assert_has() { if grep -qF -- "$3" <<<"$2"; then ok "$1"; else bad "$1 (missing '$3')"; fi; }

LIVE=11111111-1111-1111-1111-111111111111
IDLE=22222222-2222-2222-2222-222222222222

mkdir -p "$sandbox/bin" "$sandbox/data/presence"
cat >"$sandbox/bin/agy" <<EOF
#!/usr/bin/env bash
case "\$1" in
  --version) echo 1.5.20 ;;
  conversations)
    printf 'ID                                    SIZE     MODIFIED          STATUS  TITLE\n'
    printf '%s  16.5 MB  2026-11-29 11:53  active  Live one\n' "$LIVE"
    printf '%s  1.0 MB   2026-11-28 10:00  idle    Make it active again\n' "$IDLE"
    ;;
  remote-control) echo "Daemon status: not running" ;;
  -p)
    printf '%s\n' "\$*" >"$sandbox/last-args"
    case "\${AGY_STUB_MODE:-ok}" in
      ok) echo '{"conversation_id":"abc","status":"SUCCESS","response":"PONG\n","duration_seconds":1,"usage":{"total_tokens":5}}' ;;
      err) echo '{"conversation_id":"","status":"ERROR","response":"","error":"invalid model\nmore"}'; exit 1 ;;
      junk) echo 'not json' ;;
    esac ;;
esac
EOF
chmod +x "$sandbox/bin/agy"
command -v jq >/dev/null || { echo "SKIP: jq missing"; exit 0; }

run() { PATH="$sandbox/bin:$PATH" AGY_DATA_DIR="$sandbox/data" bash "$script" "$@"; }

out=$(run run --resume "$LIVE" -- hello); rc=$?
assert_eq "resume of live conversation exits 2" "$rc" "2"
assert_has "resume of live conversation is REFUSED" "$out" "STATUS=REFUSED"
if [ -e "$sandbox/last-args" ]; then bad "refused resume called agy -p"; else ok "refused resume never calls agy -p"; fi

out=$(run run --resume "$IDLE" --out "$sandbox/r1" -- hello); rc=$?
assert_eq "idle conversation titled 'active' resumes" "$rc" "0"
assert_has "resume passes --conversation" "$(cat "$sandbox/last-args")" "--conversation $IDLE"

out=$(run run --resume "$LIVE" --allow-live --out "$sandbox/r2" -- hello); rc=$?
assert_eq "--allow-live lets the resume through" "$rc" "0"

out=$(run run --out "$sandbox/r3" -- hello); rc=$?
assert_eq "SUCCESS exits 0" "$rc" "0"
assert_has "SUCCESS reports conversation id" "$out" "CONVERSATION_ID=abc"
assert_has "response follows separator" "$out" $'---\nPONG'

out=$(AGY_STUB_MODE=err run run --out "$sandbox/r4" -- hello); rc=$?
assert_eq "ERROR exits 1" "$rc" "1"
assert_has "ERROR carries first line of reason" "$out" "REASON=invalid model"

out=$(AGY_STUB_MODE=junk run run --out "$sandbox/r5" -- hello); rc=$?
assert_eq "non-JSON exits 1" "$rc" "1"
assert_has "non-JSON reported" "$out" "REASON=non-JSON output"

out=$(run status); rc=$?
assert_eq "status exits 0" "$rc" "0"
assert_has "status counts one live conversation" "$out" "LIVE_COUNT=1"

out=$(run run); rc=$?
assert_eq "empty prompt exits 2" "$rc" "2"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
