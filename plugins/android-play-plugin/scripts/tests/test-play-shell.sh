#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016  # stub bodies are single-quoted on purpose: they expand when the stub runs
# Regression tests for keystore.sh, sa-key.sh and play-doctor.sh. gh, gcloud,
# keytool, security and uv are PATH stubs that log their argv (and stdin where a
# secret travels through it), so the tests assert on what would have reached
# GitHub and Google without touching either.
#
# The invariants that matter: a password never appears in an argv (the one
# exception is `security add-generic-password -w`, which has no stdin form); rotate
# stores a key only after it proved it can read Play, and disables the old key
# only after storing the new one; prune never deletes an enabled key or one a
# repo still records; generate never overwrites an upload key.
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
scripts="$here/.."
pass=0
fail=0
ok() { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); echo "FAIL: $1" >&2; }

sandbox=$(mktemp -d) || exit 1
[[ -n "$sandbox" && -d "$sandbox" ]] || exit 1
trap 'rm -rf "$sandbox"' EXIT
bin="$sandbox/bin"
mkdir -p "$bin"
export STUB_LOG="$sandbox/calls.log" STUB_DIR="$sandbox/state"
mkdir -p "$STUB_DIR"

stub() { printf '#!/usr/bin/env bash\n%s\n' "$2" >"$bin/$1"; chmod +x "$bin/$1"; }
stub gh '
echo "gh $*" >>"$STUB_LOG"
case "$1 $2" in
  "secret set") cat >"$STUB_DIR/secret.$3" ;;
  "secret list") cat "$STUB_DIR/secret-list" 2>/dev/null ;;
  "variable get") cat "$STUB_DIR/var.$3" 2>/dev/null || exit 1 ;;
  "variable set") shift 3; while [[ $# -gt 0 ]]; do [[ "$1" == --body ]] && echo -n "$2" >"$STUB_DIR/var.GOOGLE_PLAY_SA_KEY_ID"; shift; done; true ;;
esac'
stub gcloud '
echo "gcloud $*" >>"$STUB_LOG"
args="$*"
case "$args" in
  *"keys list"*) cat "$STUB_DIR/keys" ;;
  *"keys create"*) for a in "$@"; do [[ "$a" == *.json ]] && printf "{\"private_key_id\": \"NEW1\"}" >"$a"; done; true ;;
  *"keys disable"*|*"keys delete"*) : ;;
esac'
stub keytool '
echo "keytool $*" >>"$STUB_LOG"
case " $* " in
  *" -genkeypair "*) for ((i=1;i<=$#;i++)); do [[ "${!i}" == -keystore ]] && j=$((i+1)) && echo jks >"${!j}"; done; true ;;
  *" -list "*) [[ "$KS_PASS" == "$(cat "$STUB_DIR/pw")" ]] || exit 1
     echo "Valid from: x until: Mon Apr 01 2052"; echo "	 SHA256: AA:BB:CC" ;;
esac'
stub security '
echo "security $1" >>"$STUB_LOG"
case "$1" in
  add-generic-password) while [[ $# -gt 0 ]]; do [[ "$1" == -w ]] && echo -n "$2" >"$STUB_DIR/pw"; shift; done; true ;;
  find-generic-password) [[ -f "$STUB_DIR/pw" ]] || exit 44; [[ " $* " == *" -w "* ]] && cat "$STUB_DIR/pw" ;;
esac'
stub uv '
echo "uv $*" >>"$STUB_LOG"
if [[ " $* " == *" validate "* ]]; then printf "STATUS=OK\n"; exit 0; fi
[[ -f "$STUB_DIR/uv-fails" ]] && { echo STATUS=ERROR; exit 1; }
echo STATUS=OK'
export PATH="$bin:$PATH"

field() { grep -m1 "^$1=" <<<"$2" | cut -d= -f2-; }

# --- keystore.sh ------------------------------------------------------------
work="$sandbox/app"
mkdir -p "$work"
cd "$work" || exit 1

out=$(bash "$scripts/keystore.sh" generate --app Demo 2>&1)
[[ "$(field STATUS "$out")" != ERROR && -f upload-keystore.jks ]] && ok || bad "generate creates the keystore: $out"
pw=$(cat "$STUB_DIR/pw")
grep -q -- "-storepass:env KS_PASS" "$STUB_LOG" && ok || bad "keytool reads the password from the environment"
grep -qF -- "$pw" "$STUB_LOG" && bad "a password reached an argv log" || ok
[[ "$(field SERVICE "$out")" == demo-upload-keystore ]] && ok || bad "service derives from --app"

out=$(bash "$scripts/keystore.sh" generate --app Demo 2>&1)
[[ "$(field STATUS "$out")" == ERROR ]] && grep -q "REASON=exists" <<<"$out" && ok || bad "generate refuses to overwrite: $out"

out=$(bash "$scripts/keystore.sh" generate --app Demo --file other.jks 2>&1)
[[ "$(cat "$STUB_DIR/pw")" == "$pw" && ! -e other.jks ]] && grep -q "REASON=password_exists" <<<"$out" && ok \
    || bad "generate keeps the stored password of an existing key: $out"

out=$(bash "$scripts/keystore.sh" secrets --service demo-upload-keystore --repo o/demo 2>&1)
[[ "$(field STATUS "$out")" == OK ]] && ok || bad "secrets: $out"
[[ "$(cat "$STUB_DIR/secret.ANDROID_KEY_PASSWORD")" == "$pw" ]] && ok || bad "password secret comes from the store via stdin"
[[ "$(cat "$STUB_DIR/secret.ANDROID_KEY_ALIAS")" == upload ]] && ok || bad "alias secret"
grep -q "gh secret set ANDROID_KEY_BASE64 -R o/demo" "$STUB_LOG" && ok || bad "secrets go to --repo"
grep -qF -- "$pw" "$STUB_LOG" && bad "a password reached an argv log (secrets)" || ok

out=$(bash "$scripts/keystore.sh" verify --service demo-upload-keystore 2>&1)
[[ "$(field SHA256 "$out")" == "AA:BB:CC" ]] && ok || bad "verify prints the fingerprint: $out"

out=$(bash "$scripts/keystore.sh" backup --service demo-upload-keystore --to "$sandbox/vault" 2>&1)
cmp -s upload-keystore.jks "$sandbox/vault/demo-upload-keystore.jks" && ok || bad "backup copies the keystore: $out"

# --- sa-key.sh ---------------------------------------------------------------
SA="deploy@proj.iam.gserviceaccount.com"
export SA_KEY_RETRY_SECONDS=0
echo -n OLD1 >"$STUB_DIR/var.GOOGLE_PLAY_SA_KEY_ID"
printf 'package = "a.b"\n' >play.toml
: >"$STUB_LOG"
out=$(bash "$scripts/sa-key.sh" rotate --sa "$SA" --repo o/demo 2>&1)
[[ "$(field STATUS "$out")" == OK && "$(field DISABLED "$out")" == OLD1 ]] && ok || bad "rotate: $out"
[[ "$(cat "$STUB_DIR/var.GOOGLE_PLAY_SA_KEY_ID")" == NEW1 ]] && ok || bad "rotate records the new key id"
grep -q -- "--project proj iam service-accounts keys create" "$STUB_LOG" && ok || bad "project derives from the SA address"
order=$(grep -nE "^uv |secret set GOOGLE_PLAY|keys disable" "$STUB_LOG" | cut -d: -f1 | tr '\n' ' ')
read -r l_uv l_set l_dis <<<"$order"
[[ -n "${l_dis:-}" && $l_uv -lt $l_set && $l_set -lt $l_dis ]] && ok || bad "verify, then store, then disable (got lines $order)"

echo -n OLD1 >"$STUB_DIR/var.GOOGLE_PLAY_SA_KEY_ID"
rm -f "$STUB_DIR/secret.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON"
touch "$STUB_DIR/uv-fails"
: >"$STUB_LOG"
out=$(bash "$scripts/sa-key.sh" rotate --sa "$SA" --repo o/demo 2>&1)
rm -f "$STUB_DIR/uv-fails"
[[ "$(field STATUS "$out")" == ERROR ]] && grep -q "REASON=verify_failed" <<<"$out" && ok || bad "rotate fails when the key cannot read Play: $out"
[[ ! -f "$STUB_DIR/secret.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON" ]] && ok || bad "a failed key is never stored"
grep -q "keys delete NEW1" "$STUB_LOG" && ok || bad "a failed key is deleted"
grep -q "keys disable" "$STUB_LOG" && bad "a failed rotation disabled the old key" || ok

printf 'OLD1\t2026-01-01T00:00:00Z\tTrue\nLIVE\t2026-12-01T00:00:00Z\t\nGONE\t2026-11-01T00:00:00Z\tTrue\n' >"$STUB_DIR/keys"
echo -n LIVE >"$STUB_DIR/var.GOOGLE_PLAY_SA_KEY_ID"
: >"$STUB_LOG"
out=$(bash "$scripts/sa-key.sh" prune --sa "$SA" --repo o/demo 2>&1)
grep -q "PLAN=delete OLD1" <<<"$out" && grep -q "PLAN=delete GONE" <<<"$out" && ok || bad "prune plans disabled keys: $out"
grep -q "keys delete" "$STUB_LOG" && bad "prune without --yes deleted a key" || ok
out=$(bash "$scripts/sa-key.sh" prune --sa "$SA" --repo o/demo --yes 2>&1)
grep -q "keys delete LIVE" "$STUB_LOG" && bad "prune deleted an enabled key" || ok
grep -q "keys delete OLD1" "$STUB_LOG" && ok || bad "prune --yes deletes disabled keys"

echo -n GONE >"$STUB_DIR/var.GOOGLE_PLAY_SA_KEY_ID"
: >"$STUB_LOG"
out=$(bash "$scripts/sa-key.sh" prune --sa "$SA" --repo o/demo --yes 2>&1)
grep -q "keys delete GONE" "$STUB_LOG" && bad "prune deleted a key a repo still records" || ok
grep -q "REASON=in_use" <<<"$out" && ok || bad "prune reports the recorded key: $out"

out=$(bash "$scripts/sa-key.sh" list --sa "$SA" --max-age 5 2>&1)
grep -q "TYPE=key_too_old" <<<"$out" && ok || bad "list flags old enabled keys: $out"

printf 'package = "a.b"\n[[access]]\nemail = "lauri@example.com"\npermissions = []\n[[access]]\nemail = "%s"\npermissions = []\n' "$SA" >play.toml
out=$(bash "$scripts/sa-key.sh" list --max-age 5 2>&1)
[[ "$(field SA "$out")" == "$SA" ]] && ok || bad "list takes the SA from play.toml [[access]]: $out"
printf 'package = "a.b"\n' >play.toml
out=$(bash "$scripts/sa-key.sh" list 2>&1)
grep -q "REASON=usage" <<<"$out" && ok || bad "no --sa and no SA in play.toml is a usage error: $out"

# --- play-doctor.sh ------------------------------------------------------------
cat >play.toml <<'EOF'
package = "a.b"
[testing.internal]
groups = []
EOF
out=$(bash "$scripts/play-doctor.sh" --offline 2>&1)
[[ "$(field CHECK_VALIDATE "$out")" == ok ]] && ok || bad "doctor runs validate: $out"
grep -q "TYPE=no_optin_url" <<<"$out" && ok || bad "doctor flags a missing opt-in link"
grep -q "TYPE=no_privacy_policy" <<<"$out" && ok || bad "doctor flags a missing privacy policy"
[[ "$(field CHECK_SECRETS "$out")" == skipped ]] && ok || bad "offline doctor skips GitHub"
grep -q "CONSOLE=create_app" <<<"$out" && ok || bad "doctor lists Console-only steps"
rm -f "$STUB_DIR/secret-list" # the gh stub now fails to list, as without a login
out=$(bash "$scripts/play-doctor.sh" --repo o/demo 2>&1)
[[ "$(field CHECK_SECRETS "$out")" == skipped && "$(field CHECK_SA_KEY "$out")" == skipped ]] && ok \
    || bad "a failed gh listing is skipped, not reported as missing secrets: $out"
echo ANDROID_KEY_ALIAS >"$STUB_DIR/secret-list"
out=$(bash "$scripts/play-doctor.sh" --repo o/demo 2>&1)
[[ "$(field CHECK_SECRETS "$out")" == error ]] && grep -q "TYPE=missing_secrets" <<<"$out" && ok \
    || bad "doctor reports missing secrets: $out"

for s in keystore.sh sa-key.sh play-doctor.sh; do
    bash -n "$scripts/$s" && ok || bad "$s does not parse"
done

echo "play-shell: $pass passed, $fail failed"
[[ $fail -eq 0 ]]
