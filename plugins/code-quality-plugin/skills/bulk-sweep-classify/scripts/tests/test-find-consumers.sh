#!/usr/bin/env bash
# Regression tests for find-consumers.sh, bulk-sweep-classify's inventory of the
# repositories and config files that use a retired or renamed name.
#
# Every miss it pins was a consumer list that looked complete: a nested checkout
# hidden by an ignore file, an owner nobody searched, a search that had failed.
# The other half is what the output must not hold: a matching config line, which
# can carry a token, or credentials from a remote URL.
#
# Everything is a fixture under a sandbox HOME; gh and sleep are stubs, and the
# gh stub fails on a call it does not know.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FIND="$SCRIPT_DIR/../find-consumers.sh"
SKILL_DIR="$SCRIPT_DIR/../.."
CONTRACT="$SKILL_DIR/../../../../scripts/check-structured-output-contract.sh"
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
trap 'rm -rf "${SANDBOX:?}"' EXIT
SANDBOX="$(cd "$SANDBOX" && pwd -P)"
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null

# --- clones ------------------------------------------------------------------
ROOT="$SANDBOX/repos"
put() { mkdir -p "$(dirname "$1")"; printf '%s\n' "${@:2}" > "$1"; }
mkrepo() { mkdir -p "$1"; git -C "$1" init -q; [ -z "${2:-}" ] || git -C "$1" remote add origin "$2"; }
mkrepo "$ROOT/alpha" git@github.com:acme/alpha.git
put "$ROOT/alpha/.gitignore" "checkouts/" ".env"
put "$ROOT/alpha/ci.yml" "name: ci" "run: oldtool sync; oldtool push" "uses: knownthing"
put "$ROOT/alpha/.env" "KEY=ENVSECRET oldtool"
put "$ROOT/alpha/node_modules/dep/index.js" "oldtool"
put "$ROOT/alpha/.claude/worktrees/wt/ci.yml" "oldtool"
printf 'oldtool\0binary\n' > "$ROOT/alpha/blob.bin"
mkrepo "$ROOT/alpha/checkouts/beta" "https://x-access-token:REMOTESECRET@github.com/acme/beta.git"
put "$ROOT/alpha/checkouts/beta/a:12:b.md" "" "" "see oldtool"
mkrepo "$ROOT/local-only"
put "$ROOT/local-only/run.sh" "oldtool"
put "$ROOT/NOTES.md" "oldtool, at the root of no repository"
mkrepo "$ROOT/odd-remote" "https://ODDSECRET@git.example.com/odd"
put "$ROOT/odd-remote/run.sh" "oldtool"
# Links that hide nothing: to a file that is read anyway, and to nothing at all.
ln -s ../alpha/ci.yml "$ROOT/local-only/ci.yml"
ln -s /nonexistent/target "$ROOT/local-only/dangling"

# --- user-level config ---------------------------------------------------------
HOME_DIR="$SANDBOX/home"
put "$HOME_DIR/.config/app/hosts.yml" "user: me" "oauth_token: CONFIGSECRET # oldtool" "knownthing"
put "$HOME_DIR/.zshrc" "alias o=oldtool"
put "$HOME_DIR/.claude/settings.json" '{"hook": "oldtool"}'
put "$HOME_DIR/.claude/projects/p/session.jsonl" "oldtool"
put "$HOME_DIR/Library/LaunchAgents/x.plist" "oldtool"
put "$HOME_DIR/Documents/diary.md" "oldtool"
put "$SANDBOX/dotfiles/nvim/init.lua" "oldtool"
ln -s "$SANDBOX/dotfiles/nvim" "$HOME_DIR/.config/nvim"
ln -s "$HOME_DIR/.config" "$HOME_DIR/.config/app/loop"
ln -s /nonexistent/target "$HOME_DIR/.config/dangling"

# --- stubs -----------------------------------------------------------------------
BIN="$SANDBOX/bin"; mkdir -p "$BIN"
export STATE="$SANDBOX/state" GH_LOG="$SANDBOX/gh.log" SLEEP_LOG="$SANDBOX/sleep.log"
cat > "$BIN/gh" <<'GHSTUB'
#!/usr/bin/env bash
echo "$*" >> "$GH_LOG"
# The exact query matters: `gh search code -- '"term"'` escapes the quotes, and
# GitHub then answered 1 of 22 matches (observed 2026-12-23).
owner="${6##* user:}"; term="${6#q=\"}"; term="${term%\" user:*}"
[ "$#" = 10 ] && [ "$1 $2 $3 $4 $5 $7 $9" = "api -X GET search/code -f -f --jq" ] \
  && [ "$6" = "q=\"$term\" user:$owner" ] && [[ "$8" == per_page=* ]] \
  || { echo "gh stub: unexpected argv: $*" >&2; exit 1; }
if [ -f "$STATE/fail-$owner" ]; then echo "HTTP 403: API rate limit exceeded" >&2; exit 1; fi
f="$STATE/$owner.$term"
[ -f "$f" ] || f="$STATE/none"
jq -r "${10}" "$f"
GHSTUB
cat > "$BIN/sleep" <<'SLEEPSTUB'
#!/usr/bin/env bash
echo "$1" >> "$SLEEP_LOG"
SLEEPSTUB
chmod +x "$BIN/gh" "$BIN/sleep"
result() { printf '{"total_count":1,"incomplete_results":false,"items":[{"path":"%s","repository":{"full_name":"%s"}}]}' "$2" "$1"; }
reset() {
  rm -rf "${STATE:?}"; mkdir -p "$STATE"; : > "$GH_LOG"; : > "$SLEEP_LOG"
  echo '{"total_count":0,"incomplete_results":false,"items":[]}' > "$STATE/none"
  result acme/gamma .github/workflows/x.yml > "$STATE/acme.oldtool"
  result acme/gamma README.md > "$STATE/acme.knownthing"
}
if "$BIN/gh" api user >/dev/null 2>&1; then echo "FAIL: the gh stub answers an unknown call"; exit 1; fi
run() {
  PATH="$BIN:$PATH" FIND_CONSUMERS_RG_BIN="${RG:-no-such-rg}" "${UNDER:-bash}" "$FIND" --home-dir "$HOME_DIR" "$@" 2>&1
}
full() { run oldtool --owner acme --root "$ROOT" --control knownthing "$@"; }

# === A: every tier, once with grep alone and once with the rg prefilter ==========
engines="no-such-rg"
if command -v rg >/dev/null 2>&1; then engines="$engines rg"; else echo "SKIP: rg is not installed, grep only"; fi
for RG in $engines; do
  reset; OUT=$(full); rc=$?
  check_eq "A $RG exit 0" "$rc" 0
  check "A $RG status" "$OUT" "STATUS=OK"
  check "A $RG code search" "$OUT" "HIT=acme/gamma|.github/workflows/x.yml|-|code-search|oldtool"
  check "A $RG clone" "$OUT" "HIT=acme/alpha|$ROOT/alpha/ci.yml|2|clone|oldtool"
  check "A $RG nested checkout behind .gitignore, colons in the name" "$OUT" "HIT=acme/beta|$ROOT/alpha/checkouts/beta/a:12:b.md|3|clone|oldtool"
  check "A $RG ignored file" "$OUT" "HIT=acme/alpha|$ROOT/alpha/.env|1|clone|oldtool"
  check "A $RG clone without a remote" "$OUT" "HIT=local-only|$ROOT/local-only/run.sh|1|clone|oldtool"
  check "A $RG remote without an owner" "$OUT" "HIT=odd-remote|$ROOT/odd-remote/run.sh|1|clone|oldtool"
  check "A $RG file in no repository" "$OUT" "HIT=-|$ROOT/NOTES.md|1|clone|oldtool"
  check "A $RG config" "$OUT" "|$HOME_DIR/.config/app/hosts.yml|2|config|oldtool"
  check "A $RG config through a symlink" "$OUT" "|$HOME_DIR/.config/nvim/init.lua|1|config|oldtool"
  check "A $RG shell rc" "$OUT" "|$HOME_DIR/.zshrc|1|config|oldtool"
  check "A $RG launch agent" "$OUT" "|$HOME_DIR/Library/LaunchAgents/x.plist|1|config|oldtool"
  check_absent "A $RG transcripts are left out" "$OUT" "session.jsonl"
  check_absent "A $RG other home directories are left out" "$OUT" "diary.md"
  check_absent "A $RG node_modules is left out" "$OUT" "node_modules/dep"
  check_absent "A $RG worktrees of a listed repo are left out" "$OUT" "worktrees/wt"
  check_absent "A $RG binaries are left out" "$OUT" "blob.bin"
  check "A $RG says what it left out" "$OUT" "CLONES_EXCLUDED=.git node_modules .venv venv __pycache__ .claude/worktrees"
  check "A $RG says which config it left out" "$OUT" "CONFIG_EXCLUDED=.claude/projects"
  check_eq "A $RG one row per line, two matches on it" "$(grep -c 'alpha/ci.yml' <<<"$OUT")" 1
  check "A $RG hit count" "$OUT" "HIT_COUNT=$(grep -c '^HIT=' <<<"$OUT")"
  check_absent "A $RG control hits are not consumers" "$OUT" "|knownthing"
  for secret in CONFIGSECRET ENVSECRET REMOTESECRET ODDSECRET "alias o="; do
    check_absent "A $RG never prints a matching line or a credential" "$OUT" "$secret"
  done
  for tier in CODE_SEARCH CLONES CONFIG; do check "A $RG tier $tier" "$OUT" "TIER_$tier=searched"; done
done
OK_OUT="$OUT"; RG=""

# === B: the control decides whether a result can be believed ======================
reset
OUT=$(run oldtool --owner acme --root "$ROOT" --control nosuchword); rc=$?
check_eq "B exit 1" "$rc" 1
check "B every scope is named" "$OUT" "(+2 more)"
check "B reason" "$OUT" "REASON=control_missing"
check "B hits are still listed" "$OUT" "|2|clone|oldtool"
ERROR_OUT="$OUT"
# Found in two tiers and missing in the third is still not a full search.
rm "$STATE/acme.knownthing"
OUT=$(full); rc=$?
check_eq "B one blind tier exit 1" "$rc" 1
check "B one blind tier is named" "$OUT" "MSG=owner acme: "
# Each root and each owner answers for itself.
reset; mkdir -p "$SANDBOX/empty"
OUT=$(full --root "$SANDBOX/empty"); rc=$?
check_eq "B an empty root exit 1" "$rc" 1
check "B the empty root is named" "$OUT" "MSG=root $SANDBOX/empty: "
OUT=$(full --owner other-org); rc=$?
check_eq "B a blind owner exit 1" "$rc" 1
check "B the blind owner is named" "$OUT" "MSG=owner other-org: "
result other-org/x README.md > "$STATE/other-org.theirs"
OUT=$(full --owner other-org --control theirs); rc=$?
check_eq "B a second control covers the other owner" "$rc" 0

# === C: a tier that was not searched is said so ====================================
reset
OUT=$(run oldtool --root "$ROOT" --control knownthing); rc=$?
check_eq "C no owner exit 0" "$rc" 0
check "C no owner" "$OUT" "TIER_CODE_SEARCH=not_searched"
check "C no owner is a warning" "$OUT" "REASON=tier_not_searched: code search"
check_eq "C no gh call" "$(wc -l < "$GH_LOG" | tr -d ' ')" 0
WARN_OUT="$OUT"
OUT=$(run oldtool --owner acme --control knownthing)
check "C no root" "$OUT" "TIER_CLONES=not_searched"
check "C no root is a warning" "$OUT" "REASON=tier_not_searched: local clones"
mkdir -p "$SANDBOX/bare-home"
OUT=$(full --home-dir "$SANDBOX/bare-home"); rc=$?
check_eq "C no config exit 0" "$rc" 0
check "C no config directory" "$OUT" "TIER_CONFIG=not_searched"
check "C no config is a warning" "$OUT" "REASON=tier_not_searched: user-level config"

# === D: a failed search is not an empty one ==========================================
reset; touch "$STATE/fail-acme"
OUT=$(full --owner other-org); rc=$?
check_eq "D exit 1" "$rc" 1
check "D failed" "$OUT" "TIER_CODE_SEARCH=failed"
check "D reason carries gh's error" "$OUT" "REASON=tier_failed: code search stopped at owner acme: HTTP 403"
check "D the other tiers are still reported" "$OUT" "|2|clone|oldtool"
check_eq "D no more calls after a failure" "$(wc -l < "$GH_LOG" | tr -d ' ')" 1

# === E: a full page may not be the whole list ==========================================
reset
jq -n '{total_count: 140, incomplete_results: false, items: [range(100) | {path: "f\(.)", repository: {full_name: "acme/big"}}]}' > "$STATE/acme.oldtool"
OUT=$(full); rc=$?
check_eq "E exit 0" "$rc" 0
check "E truncated" "$OUT" "REASON=truncated: owner acme, oldtool: the first 100 of 140"
check_eq "E all rows" "$(grep -c '^HIT=acme/big' <<<"$OUT")" 100
echo '{"total_count":3,"incomplete_results":false,"items":[{"path":"a","repository":{"full_name":"acme/a"}}]}' > "$STATE/acme.oldtool"
check "E fewer rows than GitHub counted" "$(full)" "REASON=truncated: owner acme, oldtool: the first 1 of 3"
echo '{"total_count":3,"incomplete_results":false,"items":[]}' > "$STATE/acme.oldtool"
check "E a count without rows" "$(full)" "REASON=truncated: owner acme, oldtool: the first 0 of 3"
echo '{"total_count":0,"incomplete_results":true,"items":[]}' > "$STATE/acme.oldtool"
check "E GitHub gave up early, with no rows" "$(full)" "REASON=truncated: owner acme, oldtool: GitHub reports an incomplete search"

# === F: the search API allows ten calls a minute =======================================
reset
full >/dev/null; check_eq "F few calls, no wait" "$(wc -l < "$SLEEP_LOG" | tr -d ' ')" 0
: > "$GH_LOG"
full t1 t2 t3 t4 t5 t6 t7 t8 t9 >/dev/null
check_eq "F eleven calls" "$(wc -l < "$GH_LOG" | tr -d ' ')" 11
check_eq "F a wait before each but the first" "$(wc -l < "$SLEEP_LOG" | tr -d ' ')" 10

# === G: a path that was not read is reported, whatever its name ==========================
unread() { # label path-to-lock: one unread path, with either prefilter
  chmod 000 "$2"
  for RG in $engines; do
    reset; OUT=$(full); rc=$?
    check_eq "G $1 exit 0 ($RG)" "$rc" 0
    check "G $1 ($RG)" "$OUT" "REASON=unreadable: 1 "
  done
  RG=""; chmod 755 "$2"
}
put "$ROOT/local-only/locked" "oldtool"; chmod 000 "$ROOT/local-only/locked"
if [ -r "$ROOT/local-only/locked" ]; then echo "SKIP: G (running as root)"; else
  unread "file" "$ROOT/local-only/locked"
  # Names that look like a symlink-loop message.
  for name in event-loop lifecycle "File system loop detected; x"; do
    put "$ROOT/$name/run.sh" "oldtool"
    unread "file under $name" "$ROOT/$name/run.sh"
    unread "directory $name" "$ROOT/$name"
    rm -r "${ROOT:?}/$name"
  done
  # Its names can be listed and nothing in it can be opened. BSD find says nothing.
  put "$ROOT/listable/run.sh" "oldtool"; chmod 644 "$ROOT/listable"
  reset; check "G directory without search permission" "$(full)" "REASON=unreadable: "
  chmod 755 "$ROOT/listable"; rm -r "$ROOT/listable"
  put "$HOME_DIR/.config/loop.yml" "oldtool"
  unread "config file" "$HOME_DIR/.config/loop.yml"
  rm "$HOME_DIR/.config/loop.yml"
  put "$HOME_DIR/.local/bin/tool" "oldtool"
  unread "parent of a config entry" "$HOME_DIR/.local"
  rm -r "$HOME_DIR/.local"
  put "$SANDBOX/closed/tool.yml" "oldtool"
  ln -s "$SANDBOX/closed/tool.yml" "$HOME_DIR/.config/tool.yml"
  unread "target of a config link" "$SANDBOX/closed"
  rm "$HOME_DIR/.config/tool.yml"
  ln -s "$SANDBOX/closed/tool.yml" "$ROOT/local-only/tool.yml"
  unread "target of a link in a clone" "$SANDBOX/closed"
  rm "$ROOT/local-only/tool.yml"
fi
rm -f "$ROOT/local-only/locked"
# A file the prefilter found and the line search cannot open.
# shellcheck disable=SC2016  # expanded by the stub
printf '#!/usr/bin/env bash\nprintf "%%s\\0" "$VANISHED"\n' > "$BIN/vanishing-rg"; chmod +x "$BIN/vanishing-rg"
reset; OUT=$(VANISHED="$ROOT/vanished" RG=vanishing-rg full)
check "G a file that vanished between the passes" "$OUT" "TYPE=unreadable MSG=1 files or directories in root $ROOT"
# A link out of the root is not followed: it can lead to / or to a home directory.
put "$SANDBOX/elsewhere/delta/run.sh" "oldtool" "knownthing"
ln -s "$SANDBOX/elsewhere/delta" "$ROOT/delta"
reset; OUT=$(full); rc=$?
check_eq "G link out of the root exit 0" "$rc" 0
check "G link out of the root" "$OUT" "REASON=not_followed: 1 links in root $ROOT"
check "G the link and its target are named" "$OUT" "NOT_FOLLOWED=$ROOT/delta|$SANDBOX/elsewhere/delta"
OUT=$(full --root "$SANDBOX/elsewhere")
check "G the target given as a root" "$OUT" "STATUS=OK"
check "G and its match" "$OUT" "|$SANDBOX/elsewhere/delta/run.sh|1|clone|oldtool"
rm "$ROOT/delta"

# === H: terms and usage ===================================================================
reset; put "$ROOT/local-only/flags.sh" "x --old-flag" "a.b" "axb"
OUT=$(run --root "$ROOT" --control knownthing -- --old-flag a.b)
check "H a term that starts with a dash" "$OUT" "flags.sh|1|clone|--old-flag"
check "H a term is a literal" "$OUT" "flags.sh|2|clone|a.b"
check_absent "H a dot is not a wildcard" "$OUT" "flags.sh|3|"
usage() { # label want args...
  local label="$1" want="$2"; shift 2
  OUT=$(run "$@"); rc=$?
  check_eq "H $label exit 2" "$rc" 2
  check "H $label" "$OUT" "REASON=usage: $want"
}
usage "no term" "at least one term" --control knownthing
usage "no control" "--control" oldtool --root "$ROOT"
usage "control equals a term" "--control" oldtool --control oldtool
usage "absent root" "--root" oldtool --root "$SANDBOX/absent" --control knownthing
usage "owner is one name" "--owner" oldtool --owner acme/alpha --control knownthing
usage "empty term" "a term" "" --control knownthing
usage "quote in a term" "a term" 'a"b' --control knownthing
usage "unknown flag" "unknown argument --owners" oldtool --owners acme --control knownthing
usage "flag without a value" "--owner needs a value" oldtool --control knownthing --owner
usage "absent home" "--home-dir" oldtool --control knownthing --home-dir "$SANDBOX/absent"
# A relative home directory once sent the search for its repository into a loop.
printf '#!/usr/bin/env bash\nexec perl -e "alarm 60; exec @ARGV" bash "$@"\n' > "$BIN/bash-60s"; chmod +x "$BIN/bash-60s"
OUT=$(cd "$SANDBOX" && UNDER="$BIN/bash-60s" run oldtool --control knownthing --home-dir home)
check "H a relative home directory" "$OUT" "|$HOME_DIR/.zshrc|1|config|oldtool"
if [ -x /bin/bash ]; then # bash 3.2 on macOS
  reset; check_eq "H /bin/bash" "$(UNDER=/bin/bash full)" "$(full)"
  check "H /bin/bash, no owner and no root" "$(UNDER=/bin/bash run oldtool --control knownthing)" "|config|oldtool"
fi

# === I: structured-output contract ===========================================================
if [ -f "$CONTRACT" ]; then
  for out in "$OK_OUT" "$WARN_OUT" "$ERROR_OUT" "$(run)"; do
    V=$(bash "$CONTRACT" --validate - <<<"$out"); vrc=$?
    check_eq "I contract ($(grep -m1 '^STATUS=' <<<"$out")): $(grep -m1 '^REASON=' <<<"$V")" "$vrc" 0
  done
else
  echo "SKIP: $CONTRACT not found (contract validation runs in the marketplace repo)"
fi

# === J: the skill routes a cross-repo retirement here ==========================================
skill=$(cat "$SKILL_DIR/SKILL.md")
check "J description names the intent" "$(grep -m1 '^description:' <<<"$skill")" "retiring or renaming something other repos use"
# shellcheck disable=SC2016  # the literal text of the skill
check "J SKILL.md runs the script" "$skill" 'bash "${CLAUDE_SKILL_DIR}/scripts/find-consumers.sh"'
check "J SKILL.md links the steps" "$skill" "references/cross-repo.md"
check_eq "J the reference exists" "$([ -s "$SKILL_DIR/references/cross-repo.md" ] && echo yes)" yes

echo ""
echo "find-consumers: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
