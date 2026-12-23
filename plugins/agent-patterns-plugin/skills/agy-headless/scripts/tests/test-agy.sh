#!/usr/bin/env bash
# Regression suite for agy-headless/scripts/agy.sh, run against a stub `agy`
# and, for the tmux route, a stub TUI inside a real tmux server.
#
# Load-bearing invariants:
#   - `run --resume <id>` is REFUSED (exit 2) while that conversation is listed
#     `active`: agy accepts the turn, and the open TUI's next turn overwrites it
#   - --allow-live is refused, not honoured (it used to let the resume through)
#   - a non-UUID --resume value is refused before anything else runs
#   - a title containing the word "active" does not mark an idle conversation live
#   - status SUCCESS -> exit 0 and CONVERSATION_ID=; status ERROR -> exit 1 and REASON=
#   - non-JSON output -> STATUS=ERROR, exit 1
#   - tmux-send types nothing into a busy TUI, presses no Enter when the text
#     did not land, and returns the answer when it did
#
# Run: bash plugins/agent-patterns-plugin/skills/agy-headless/scripts/tests/test-agy.sh
set -uo pipefail

here=$(cd "$(dirname "$0")" && pwd)
script="$here/../agy.sh"

sandbox=$(mktemp -d "${TMPDIR:-/tmp}/test-agy.XXXXXX") || exit 1
if [ -z "$sandbox" ] || [ ! -d "$sandbox" ]; then
  echo "FAIL: mktemp -d produced no directory" >&2
  exit 1
fi
SOCK="$sandbox/tmux.sock"
cleanup() {
  command -v tmux >/dev/null && tmux -S "$SOCK" kill-server 2>/dev/null
  rm -rf "$sandbox"
}
trap cleanup EXIT

pass=0
fail=0
ok() { printf 'PASS %s\n' "$1"; pass=$((pass + 1)); }
bad() { printf 'FAIL %s\n' "$1"; fail=$((fail + 1)); }
assert_eq() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1 (expected '$3', got '$2')"; fi; }
assert_has() { if grep -qF -- "$3" <<<"$2"; then ok "$1"; else bad "$1 (missing '$3')"; fi; }
assert_lacks() { if grep -qF -- "$3" <<<"$2"; then bad "$1 (unexpected '$3')"; else ok "$1"; fi; }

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
command -v agy >/dev/null 2>&1 || true
command -v jq >/dev/null || { echo "SKIP: jq missing"; exit 0; }

run() { PATH="$sandbox/bin:$PATH" AGY_DATA_DIR="$sandbox/data" bash "$script" "$@"; }

# --- headless route ----------------------------------------------------------
out=$(run run --resume "$LIVE" -- hello); rc=$?
assert_eq "resume of live conversation exits 2" "$rc" "2"
assert_has "resume of live conversation is REFUSED" "$out" "STATUS=REFUSED"
if [ -e "$sandbox/last-args" ]; then bad "refused resume called agy -p"; else ok "refused resume never calls agy -p"; fi

out=$(run run --resume "$LIVE" --allow-live -- hello); rc=$?
assert_eq "--allow-live is refused" "$rc" "2"
if [ -e "$sandbox/last-args" ]; then bad "--allow-live called agy -p"; else ok "--allow-live never calls agy -p"; fi

out=$(run run --resume "" -- hello); rc=$?
assert_eq "empty --resume is refused" "$rc" "2"
assert_has "empty --resume names the problem" "$out" "needs a conversation id"

out=$(run run --resume "$IDLE" --out "$sandbox/r1" -- hello); rc=$?
assert_eq "idle conversation titled 'active' resumes" "$rc" "0"
assert_has "resume passes --conversation" "$(cat "$sandbox/last-args")" "--conversation $IDLE"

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

# --- tmux route ----------------------------------------------------------------
if ! command -v tmux >/dev/null 2>&1; then
  echo "SKIP: tmux missing, tmux-route checks not run"
else
  # Stub TUI with agy's idle/busy footers. TUI_MODE: ok | busy | noecho
  cat >"$sandbox/bin/stub-tui" <<'EOF'
#!/usr/bin/env bash
rule() { printf '%s\n' '────────────────────'; }
footer() { if [ "${TUI_MODE:-ok}" = busy ]; then echo 'esc to cancel'; else echo '? for shortcuts'; fi; }
clear; echo 'stub agy'; rule; echo '>'; rule; footer
[ "${TUI_MODE:-ok}" = noecho ] && stty -echo
while IFS= read -r line; do
  printf '%s\n' "$line" >>"$TUI_LOG"
  clear; echo 'stub agy'; rule; printf '> %s\n' "$line"; printf '  ANSWER:%s\n' "$line"; rule; echo '>'; rule; footer
done
EOF
  chmod +x "$sandbox/bin/stub-tui"
  # Route the script's tmux calls to a private server.
  cat >"$sandbox/bin/tmux" <<EOF
#!/usr/bin/env bash
exec "$(command -v tmux)" -S "$SOCK" "\$@"
EOF
  chmod +x "$sandbox/bin/tmux"
  start_tui() {  # name mode
    PATH="$sandbox/bin:$PATH" tmux new-session -d -s "$1" -x 120 -y 30 \
      "TUI_MODE=$2 TUI_LOG=$sandbox/$1.log $sandbox/bin/stub-tui"
    sleep 1
  }

  start_tui ok ok
  out=$(run tmux-send ok --timeout 10 -- "what is up"); rc=$?
  assert_eq "tmux-send to idle TUI exits 0" "$rc" "0"
  assert_has "tmux-send returns the answer" "$out" "ANSWER:what is up"
  assert_eq "prompt reached the TUI once" "$(cat "$sandbox/ok.log" 2>/dev/null)" "what is up"

  start_tui busy busy
  out=$(run tmux-send busy --timeout 5 -- "typed into busy"); rc=$?
  assert_eq "tmux-send to busy TUI exits 2" "$rc" "2"
  assert_has "busy refusal names the state" "$out" "state: busy"
  sleep 1
  assert_lacks "nothing typed into busy TUI" "$(PATH="$sandbox/bin:$PATH" tmux capture-pane -p -t busy)" "typed into busy"

  start_tui noecho noecho
  out=$(run tmux-send noecho --timeout 5 -- "lost keystrokes"); rc=$?
  assert_eq "unlanded text exits 2" "$rc" "2"
  assert_has "unlanded text is reported" "$out" "did not appear"
  sleep 1
  if [ -s "$sandbox/noecho.log" ]; then bad "Enter was pressed after text failed to land"; else ok "no Enter after text failed to land"; fi

  out=$(run tmux-send nosuch -- "x"); rc=$?
  assert_eq "missing tmux target exits 2" "$rc" "2"
fi

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
