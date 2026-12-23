#!/usr/bin/env bash
# Regression test: session markers and baselines are usable across Bash calls.
#
# claim-session.sh used to key its files on its own `$$`. That process is gone
# when the script returns, so the marker was reported as STALE_MARKER by every
# later check, --release never found it, and the baseline path in SKILL.md
# (`$$` of yet another shell) never existed. A baseline that was found reported
# the last status line as drift, because `$(...)` had stripped its newline.
#
# A copy of bash named `claude` stands in for the session process; each
# `bash <script>` below is a separate child, as in separate Bash tool calls.
#
# Run: bash plugins/git-plugin/skills/git-coworker-check/scripts/tests/test-session-marker.sh

set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY

scripts="$(cd "$(dirname "$0")/.." && pwd)"
pass=0
fail=0
check() {
  local label="$1" want="$2" out="$3" needle="$4" got=absent
  grep -qE -- "$needle" <<<"$out" && got=present
  if [ "$got" = "$want" ]; then
    printf 'PASS %s\n' "$label"; pass=$((pass + 1))
  else
    printf 'FAIL %s: /%s/ is %s, expected %s\n%s\n' "$label" "$needle" "$got" "$want" "$out"; fail=$((fail + 1))
  fi
}

work="$(mktemp -d)" || exit 1
[ -n "$work" ] && [ -d "$work" ] || exit 1
peer_pid=""
cleanup() {
  [ -z "$peer_pid" ] || kill "$peer_pid" 2>/dev/null
  rm -rf "$work"
}
trap cleanup EXIT

repo="$work/repo"
mkdir "$repo"
git -C "$repo" init -q -b main
touch "$repo/untracked"
cp "$(command -v bash)" "$work/claude"
export scripts repo
cd "$work" || exit 1

# --- one session: claim, check, change, check, release ---
# shellcheck disable=SC2016 # expanded by the inner shell
out="$("$work/claude" -c '
  bash "$scripts/claim-session.sh" --project-dir "$repo" >/dev/null
  echo "OWNER=$$"
  bash "$scripts/detect-coworkers.sh" --project-dir "$repo"
  echo "exit=$?"')"
owner="$(sed -n 's/^OWNER=//p' <<<"$out")"
check "marker is keyed on the session process" present "$out" "^OWN_MARKER=.*-${owner}\$"
check "own marker is not a coworker" present "$out" '^OTHER_MARKER_COUNT=0$'
check "baseline is found without flags, no false drift" present "$out" '^DRIFT_FILES=false$'
check "unchanged stash is no drift" present "$out" '^DRIFT_STASH=false$'

# shellcheck disable=SC2016
out="$("$work/claude" -c '
  bash "$scripts/claim-session.sh" --project-dir "$repo" >/dev/null
  touch "$repo/appeared"
  bash "$scripts/detect-coworkers.sh" --project-dir "$repo"
  bash "$scripts/release-session.sh" --project-dir "$repo"
  ls -A "$repo/.git" | grep "claude-.*-$$" && echo LEFTOVER
  echo done')"
check "a file that appears later is drift" present "$out" '^\? appeared$'
check "release removes the marker and baseline" absent "$out" 'LEFTOVER'

# --- a second, live session ---
# shellcheck disable=SC2016
"$work/claude" -c 'bash "$scripts/claim-session.sh" --project-dir "$repo" >/dev/null; touch claimed; while [ ! -e stop ]; do sleep 0.2; done; true' &
peer_pid=$!
for _ in $(seq 50); do [ -e "$work/claimed" ] && break; sleep 0.1; done
# shellcheck disable=SC2016
out="$("$work/claude" -c 'bash "$scripts/detect-coworkers.sh" --project-dir "$repo"; true')"
touch "$work/stop"
check "a live peer's marker is reported" present "$out" "^MARKER_PID=${peer_pid}\$"
check "a live peer raises coworker_detected" present "$out" '^VERDICT=coworker_detected$'

# --- taskwarrior claims: this session's own claim is recognised without a flag ---
# claim-identity.sh stamps claude-<first 8 of the session id>, else claude-pid<PID>.
if command -v jq >/dev/null 2>&1; then
  mkdir "$work/bin"
  # shellcheck disable=SC2016
  printf '#!/bin/sh\nprintf "[{\\"id\\":7,\\"agent\\":\\"%%s\\"}]" "$FAKE_CLAIM_AGENT"\n' > "$work/bin/task"
  chmod +x "$work/bin/task"
  claims() { env -u CLAUDE_SESSION_ID -u CLAUDE_CODE_SESSION_ID PATH="$work/bin:$PATH" "$@"; }
  # shellcheck disable=SC2016
  detect='bash "$scripts/detect-coworkers.sh" --project-dir "$repo"; true'
  out="$(claims CLAUDE_CODE_SESSION_ID=0123456789ab FAKE_CLAIM_AGENT=claude-01234567 "$work/claude" -c "$detect")"
  check "own claim by session id" present "$out" '^OWN_CLAIM_TASK=7$'
  check "own claim is not a coworker" present "$out" '^TW_CLAIM_COUNT=0$'
  # shellcheck disable=SC2016
  out="$(claims "$work/claude" -c 'export FAKE_CLAIM_AGENT="claude-pid$$"; '"$detect")"
  check "own claim by PID when no session id is set" present "$out" '^OWN_CLAIM_TASK=7$'
  out="$(claims CLAUDE_CODE_SESSION_ID=0123456789ab FAKE_CLAIM_AGENT=claude-ffffffff "$work/claude" -c "$detect")"
  check "another session's claim is a coworker" present "$out" '^TW_CLAIM_AGENT=claude-ffffffff$'
fi

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
