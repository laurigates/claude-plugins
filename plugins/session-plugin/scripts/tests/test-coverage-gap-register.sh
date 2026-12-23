#!/usr/bin/env bash
# Regression tests for coverage-gap-register.sh, which session-distill uses to
# record an operation no skill covers as a comment on one standing issue.
#
# The gh stub is stateful (a posted comment is there for the next read), logs
# every call, and fails loudly on a call it does not know, so a new gh call in
# the script cannot pass unexercised. Covers: sightings and the two-run
# threshold (A-C), the privacy gate (D-G), the flood guards (H-K), the owner
# lane read from the calling repo's remotes (L), resolved gaps (M), usage
# errors (N), and the structured-output contract (O).
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REGISTER="$SCRIPT_DIR/../coverage-gap-register.sh"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../../.." && pwd)"
CONTRACT="$REPO_ROOT/scripts/check-structured-output-contract.sh"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR

pass=0
fail=0
check() {
  if grep -qF -e "$3" <<<"$2"; then pass=$((pass + 1))
  else fail=$((fail + 1)); echo "FAIL: $1"; echo "  expected to find: $3"; echo "  in: $2"; fi
}
check_absent() {
  if grep -qF -e "$3" <<<"$2"; then fail=$((fail + 1)); echo "FAIL: $1 (unexpected: $3)"
  else pass=$((pass + 1)); fi
}
check_eq() {
  if [ "$2" = "$3" ]; then pass=$((pass + 1))
  else fail=$((fail + 1)); echo "FAIL: $1 (got '$2', want '$3')"; fi
}

SANDBOX="$(mktemp -d)" || { echo "mktemp failed"; exit 1; }
[ -n "$SANDBOX" ] || { echo "empty sandbox path"; exit 1; }
trap 'rm -rf "$SANDBOX"' EXIT

HOME_DIR="$SANDBOX/home"; mkdir -p "$HOME_DIR"
export CHECK_ISSUE_DRAFT_GITLEAKS_BIN="$SANDBOX/no-such-gitleaks"

# A calling repository per remote layout. $1 = dir name, then name=url pairs.
mkrepo() {
  local dir="$SANDBOX/$1" pair; shift
  mkdir -p "$dir"
  git -C "$dir" init -q
  for pair in "$@"; do git -C "$dir" remote add "${pair%%=*}" "${pair#*=}"; done
}
mkrepo owned origin=git@github.com:laurigates/widgets.git
OWNED="$SANDBOX/owned"

# --- gh stub -----------------------------------------------------------------
export STATE="$SANDBOX/state"; mkdir -p "$STATE"
export GH_LOG="$SANDBOX/gh.log"
STUB="$SANDBOX/gh"
cat > "$STUB" <<'GHSTUB'
#!/usr/bin/env bash
printf '%s|%s\n' "${GH_HOST:-unset}" "$*" >> "$GH_LOG"
[ "$1" = api ] || { echo "gh stub: unexpected argv: $*" >&2; exit 1; }
[ ! -f "$STATE/offline" ] || { echo "gh: connect: network is unreachable" >&2; exit 1; }
R=repos/laurigates/claude-plugins
case "$*" in
  "api --paginate $R/issues?labels=epic&state=open&per_page=100") cat "$STATE/issues.json" ;;
  "api --paginate $R/issues/7/comments?per_page=100") cat "$STATE/comments.json" ;;
  "api --method POST $R/issues/7/comments -F body=@"*" --jq .html_url")
    args="$*"; body="${args#*-F body=@}"; body="${body% --jq .html_url}"
    n=$(jq length "$STATE/comments.json")
    jq --rawfile b "$body" '. + [{author_association: "OWNER", body: $b}]' "$STATE/comments.json" > "$STATE/next"
    mv "$STATE/next" "$STATE/comments.json"
    echo "https://github.com/laurigates/claude-plugins/issues/7#issuecomment-$n" ;;
  *) echo "gh stub: unexpected argv: $*" >&2; exit 1 ;;
esac
GHSTUB
chmod +x "$STUB"
[ -x "$STUB" ] || { echo "FAIL: gh stub not executable"; exit 1; }
if "$STUB" issue create >/dev/null 2>&1; then echo "FAIL: the gh stub answers an unknown call"; exit 1; fi

ONE_REGISTER='[{"number":7,"title":"Coverage gaps: operations no skill covers"},
  {"number":8,"title":"Another epic"},
  {"number":9,"title":"Coverage gaps: a pull request","pull_request":{}}]'
reset() { printf '%s' "$ONE_REGISTER" > "$STATE/issues.json"; echo '[]' > "$STATE/comments.json"; : > "$GH_LOG"; rm -f "$STATE/offline"; }
posts() { grep -c -- '--method POST' "$GH_LOG"; }
last_body() { jq -r '.[-1].body' "$STATE/comments.json"; }

DENY="$SANDBOX/deny.txt"; printf 'zephyr\n' > "$DENY"
SID1="3f2504e0-4f89-41d3-9a0c-0305e82c3301"
SID2="9c858901-8a57-4791-81fe-4c455b099bc9"
record() { printf '%s\n' "$@" > "$SANDBOX/record.md"; echo "$SANDBOX/record.md"; }
good() { record "gap: ${1:-wait-for-remote-job}" "" "Operation: wait for a remote job and report its result" \
  "Steps done by hand: poll, parse the state, print the failing step" "Nearest coverage: none" "Possible home: unknown"; }
run() { # record-file session-id [args...]
  local f="$1" sid="$2"; shift 2
  COVERAGE_GAP_GH_BIN="$STUB" bash "${SCRIPT:-$REGISTER}" --record "$f" --session-id "$sid" --deny-file "$DENY" \
    --project-dir "${PROJ:-$OWNED}" --home-dir "$HOME_DIR" "$@"
}
list() { COVERAGE_GAP_GH_BIN="$STUB" bash "$REGISTER" --list; }

# === A: the first sighting posts one comment ===================================
reset
OUT=$(run "$(good)" "$SID1"); rc=$?
check_eq "A exit 0" "$rc" 0
check "A recorded" "$OUT" "OUTCOME=RECORDED"
check "A one sighting" "$OUT" "SIGHTINGS=1"
check "A not ready" "$OUT" "PROMOTE_READY=false"
check "A comment URL" "$OUT" "COMMENT_URL=https://github.com/laurigates/claude-plugins/issues/7#issuecomment-0"
check_eq "A exactly one post" "$(posts)" 1
check_absent "A every call is pinned to github.com" "$(cat "$GH_LOG")" "unset|"

# === G: what is posted ==========================================================
body=$(last_body)
check_eq "G first line is the slug" "$(sed -n 1p <<<"$body")" "gap: wait-for-remote-job"
check_eq "G second line is a 12-character run key" "$(sed -n 2p <<<"$body" | grep -cE '^run: [0-9a-f]{12}$')" 1
check "G the record text follows" "$body" "Steps done by hand: poll"
check_absent "G never the session id" "$body" "${SID1%%-*}"

# === C: the same run again adds nothing =========================================
OUT=$(run "$(good)" "$SID1"); rc=$?
check_eq "C exit 0" "$rc" 0
check "C duplicate run" "$OUT" "OUTCOME=DUPLICATE_RUN"
check "C sightings unchanged" "$OUT" "SIGHTINGS=1"
check_eq "C no second post" "$(posts)" 1

# === B: a second run makes the gap ready =========================================
OUT=$(run "$(good)" "$SID2")
check "B recorded" "$OUT" "OUTCOME=RECORDED"
check "B two sightings" "$OUT" "SIGHTINGS=2"
check "B ready" "$OUT" "PROMOTE_READY=true"
OUT=$(run "$(good another-gap)" "$SID2")
check "B another slug counts on its own" "$OUT" "SIGHTINGS=1"
OUT=$(list); rc=$?
check_eq "B list exit 0" "$rc" 0
check "B list count" "$OUT" "GAP_COUNT=2"
check "B list row" "$OUT" "=wait-for-remote-job|2|open|wait for a remote job and report its result"

# === D: an ERROR finding is never posted, even once approved =====================
reset
for leak in "Seen in laurigates/widgets." "The zephyr cluster." "Under /home/alice/src." "Ask carol@corp.io."; do
  for flag in "" --approved; do
    OUT=$(run "$(record "gap: leaky-gap" "Operation: do a thing" "$leak")" "$SID1" ${flag:+"$flag"}); rc=$?
    check_eq "D exit 1 ($leak$flag)" "$rc" 1
    check "D blocked ($leak$flag)" "$OUT" "OUTCOME=BLOCKED"
  done
done
# private_terms: from the user's settings reach the scan as well.
mkdir -p "$HOME_DIR/.claude"
printf -- '---\nprivate_terms:\n  - quokka\n---\n' > "$HOME_DIR/.claude/session-plugin.local.md"
OUT=$(run "$(record "gap: leaky-gap" "Operation: restart quokka by hand")" "$SID1")
check "D a private_terms entry blocks" "$OUT" "OUTCOME=BLOCKED"
rm "$HOME_DIR/.claude/session-plugin.local.md"
check_eq "D no gh call at all" "$(wc -l < "$GH_LOG" | tr -d ' ')" 0
# No scan verdict, no post: a copy of the script whose scanner is missing.
mkdir -p "$SANDBOX/unscanned/scripts" "$SANDBOX/unscanned/.claude-plugin"
cp "$REGISTER" "$SANDBOX/unscanned/scripts/"
cp "$SCRIPT_DIR/../../.claude-plugin/plugin.json" "$SANDBOX/unscanned/.claude-plugin/"
OUT=$(SCRIPT="$SANDBOX/unscanned/scripts/coverage-gap-register.sh" run "$(good)" "$SID1"); rc=$?
check_eq "D without a scan exit 1" "$rc" 1
check "D without a scan failed" "$OUT" "OUTCOME=FAILED"
check "D without a scan reason" "$OUT" "REASON=scan_failed"
check_eq "D without a scan no gh call" "$(wc -l < "$GH_LOG" | tr -d ' ')" 0

# === E: a WARN finding waits for the question =====================================
REC=$(record "gap: warn-gap" "Operation: query db.internal by hand")
OUT=$(run "$REC" "$SID1"); rc=$?
check_eq "E exit 0" "$rc" 0
check "E deferred" "$OUT" "OUTCOME=DEFERRED"
check "E names the finding" "$OUT" "TYPE=internal_host"
check_eq "E no gh call" "$(wc -l < "$GH_LOG" | tr -d ' ')" 0
OUT=$(run "$REC" "$SID1" --approved)
check "E posted once approved" "$OUT" "OUTCOME=RECORDED"

# === F: no usable deny file, no post ==============================================
# An empty file is what a failed `gh repo list > file` leaves behind. The scan
# ignores comments and terms under three characters.
reset
: > "$SANDBOX/empty.txt"
printf '# private repos\n\n  \nab\n' > "$SANDBOX/no-terms.txt"
cp "$DENY" "$SANDBOX/unreadable.txt"; chmod 000 "$SANDBOX/unreadable.txt"
deny_cases=("" "--deny-file $SANDBOX/absent.txt" "--deny-file $SANDBOX/empty.txt" "--deny-file $SANDBOX/no-terms.txt")
# root reads any file, so the case would prove nothing there.
[ -r "$SANDBOX/unreadable.txt" ] || deny_cases+=("--deny-file $SANDBOX/unreadable.txt")
for args in "${deny_cases[@]}"; do
  # shellcheck disable=SC2086  # $args is a flag and its value, split on purpose
  OUT=$(COVERAGE_GAP_GH_BIN="$STUB" bash "$REGISTER" --record "$(good)" --session-id "$SID1" --project-dir "$OWNED" $args); rc=$?
  check_eq "F exit 2 ($args)" "$rc" 2
  check "F names the deny file ($args)" "$OUT" "REASON=usage: --deny-file"
done
OUT=$(COVERAGE_GAP_GH_BIN="$STUB" bash "$REGISTER" --record "$(good)" --session-id "$SID1" --project-dir "$OWNED" --deny-file <(echo zephyr))
check "F a pipe is refused" "$OUT" "REASON=usage: --deny-file"
check_eq "F no gh call" "$(wc -l < "$GH_LOG" | tr -d ' ')" 0

# === H-J: the register is found, never created ====================================
reset; echo '[]' > "$STATE/issues.json"
OUT=$(run "$(good)" "$SID1"); rc=$?
check_eq "H exit 1" "$rc" 1
check "H missing register" "$OUT" "REASON=register_missing"
check "H outcome" "$OUT" "OUTCOME=FAILED"
MISSING_OUT="$OUT"
printf '%s' '[{"number":7,"title":"Coverage gaps: a"},{"number":8,"title":"Coverage gaps: b"}]' > "$STATE/issues.json"
OUT=$(run "$(good)" "$SID1"); rc=$?
check_eq "I exit 1" "$rc" 1
check "I ambiguous register" "$OUT" "REASON=register_ambiguous"
reset; touch "$STATE/offline"
OUT=$(run "$(good)" "$SID1"); rc=$?
check_eq "J exit 1" "$rc" 1
check "J an unreachable GitHub is not a missing register" "$OUT" "REASON=register_query_failed"
check_eq "J nothing posted in H, I or J" "$(posts)" 0

reset
check "K an empty register lists zero gaps" "$(list)" "GAP_COUNT=0"
check_eq "K no blank row in an empty list" "$(list | grep -c '^$')" 0
# === K: only trusted comments count; a second page is read =========================
reset
cat > "$STATE/comments.json" <<'JSON'
[{"author_association":"CONTRIBUTOR","body":"gap: outsider-gap\nrun: aaaaaaaaaaaa\n\nOperation: x"},
 {"author_association":"NONE","body":"gap: wait-for-remote-job\nrun: bbbbbbbbbbbb\n\nOperation: x"},
 {"author_association":"OWNER","body":"See gap: wait-for-remote-job\nrun: cccccccccccc"}]
[{"author_association":"MEMBER","body":"gap: second-page\r\nrun: dddddddddddd\r\n\r\nOperation: a | b"}]
JSON
OUT=$(list)
check "K one trusted gap" "$OUT" "GAP_COUNT=1"
check "K second page, CRLF, pipe replaced" "$OUT" "GAP_1=second-page|1|open|a / b"
jq -s 'add' "$STATE/comments.json" > "$STATE/one" && mv "$STATE/one" "$STATE/comments.json"
OUT=$(run "$(good)" "$SID1")
check "K an outsider's sighting does not count" "$OUT" "SIGHTINGS=1"

# === L: the calling repo's owner decides the lane ===================================
mkrepo owned-https origin=https://github.com/LauriGates/widgets
mkrepo other origin=git@github.com:acme-corp/api.git
mkrepo no-remote
mkrepo other-host origin=git@gitlab.com:laurigates/widgets.git
mkrepo lookalike origin=https://github.com@git.example/laurigates/widgets.git
mkrepo fork origin=git@github.com:laurigates/api.git upstream=git@github.com:acme-corp/api.git
mkrepo push-elsewhere origin=git@github.com:laurigates/api.git
git -C "$SANDBOX/push-elsewhere" remote set-url --push origin git@github.com:acme-corp/api.git
mkdir -p "$SANDBOX/not-a-repo"
reset
PROJ="$SANDBOX/owned-https"
OUT=$(run "$(good)" "$SID1")
check "L owner matched without regard to case" "$OUT" "OUTCOME=RECORDED"
reset
for dir in other no-remote other-host lookalike fork push-elsewhere not-a-repo; do
  PROJ="$SANDBOX/$dir"
  OUT=$(run "$(good)" "$SID1"); rc=$?
  check_eq "L $dir exit 0" "$rc" 0
  check "L $dir deferred" "$OUT" "OUTCOME=DEFERRED"
  case "$dir" in
    other|fork|push-elsewhere) check "L $dir reason" "$OUT" "TYPE=other_owner" ;;
    *) check "L $dir reason" "$OUT" "TYPE=owner_unknown" ;;
  esac
done
DEFERRED_OUT="$OUT"
# An exported GIT_DIR (a hook's environment) must not answer for the calling repo.
PROJ="$SANDBOX/other"
OUT=$(GIT_DIR="$OWNED/.git" run "$(good)" "$SID1")
check "L exported GIT_DIR does not change the lane" "$OUT" "OUTCOME=DEFERRED"
check_eq "L a deferred record makes no gh call" "$(wc -l < "$GH_LOG" | tr -d ' ')" 0
OUT=$(run "$(good)" "$SID1" --approved)
check "L posted once approved" "$OUT" "OUTCOME=RECORDED"
PROJ=""

# A sighting from another owner's repository is the second run once approved.
reset
PROJ=""; run "$(good)" "$SID1" >/dev/null
PROJ="$SANDBOX/other"
OUT=$(run "$(good)" "$SID2")
check "L second run deferred" "$OUT" "OUTCOME=DEFERRED"
check "L the first run is listed" "$(list)" "GAP_1=wait-for-remote-job|1|open|"
OUT=$(run "$(good)" "$SID2" --approved)
check "L the approved second run is ready" "$OUT" "PROMOTE_READY=true"
PROJ=""
# The register's own owner is not a private term.
reset
OUT=$(run "$(record "gap: owner-named" "Operation: list the laurigates plugins by hand")" "$SID1")
check "L the register owner's name is allowed" "$OUT" "OUTCOME=RECORDED"

# === M: a resolved gap is not proposed again ========================================
reset
printf '%s' '[{"author_association":"OWNER","body":"gap: wait-for-remote-job\nrun: aaaaaaaaaaaa\n\nOperation: wait"},
 {"author_association":"OWNER","body":"gap: wait-for-remote-job\nresolved: declined, too narrow"}]' > "$STATE/comments.json"
OUT=$(run "$(good)" "$SID1"); rc=$?
check_eq "M exit 0" "$rc" 0
check "M resolved" "$OUT" "OUTCOME=RESOLVED"
check "M resolution" "$OUT" "RESOLUTION=declined, too narrow"
check_eq "M nothing posted" "$(posts)" 0
check "M listed as resolved" "$(list)" "GAP_1=wait-for-remote-job|1|resolved|wait"

# === N: usage errors ================================================================
reset
usage() { # label expected args...
  local label="$1" want="$2"; shift 2
  OUT=$(COVERAGE_GAP_GH_BIN="$STUB" bash "$REGISTER" "$@"); rc=$?
  check_eq "N $label exit 2" "$rc" 2
  check "N $label reason" "$OUT" "REASON=usage: $want"
}
usage "no mode" "--list or --record"
usage "absent record" "record not found" --record "$SANDBOX/nope.md" --session-id x --deny-file "$DENY"
usage "no session id" "--session-id" --record "$(good)" --session-id "" --deny-file "$DENY"
usage "misspelt flag" "unknown argument --approve" --record "$(good)" --session-id x --deny-file "$DENY" --approve
usage "flag without a value" "--record needs a value" --record
usage "bad slug" "the first line" --record "$(record "gap: Bad Slug" "Operation: x")" --session-id x --deny-file "$DENY"
usage "no operation line" "the record needs" --record "$(record "gap: fine-slug" "text")" --session-id x --deny-file "$DENY"
check_eq "N no gh call" "$(wc -l < "$GH_LOG" | tr -d ' ')" 0

# === O: structured-output contract ===================================================
if [ -f "$CONTRACT" ]; then
  BLOCKED_OUT=$(run "$(record "gap: leaky-gap" "Operation: query db.internal" "Under /home/alice/src.")" "$SID1")
  OK_OUT=$(run "$(good)" "$SID1")
  for out in "$OK_OUT" "$BLOCKED_OUT" "$DEFERRED_OUT" "$MISSING_OUT" "$(list)" \
    "$(COVERAGE_GAP_GH_BIN="$STUB" bash "$REGISTER")"; do
    V=$(bash "$CONTRACT" --validate - <<<"$out"); vrc=$?
    check_eq "O contract ($(grep -m1 '^STATUS=' <<<"$out")): $(grep -m1 '^REASON=' <<<"$V")" "$vrc" 0
  done
else
  echo "SKIP: $CONTRACT not found (contract validation runs in the marketplace repo)"
fi

echo ""
echo "coverage-gap-register: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
