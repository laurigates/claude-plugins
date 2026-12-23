#!/usr/bin/env bash
# keystore.sh: the Play upload key, from creation to CI secrets and backup.
#
#   keystore.sh generate --app NAME      new upload-keystore.jks; random password into the password store
#   keystore.sh secrets  [--repo O/R]    ANDROID_KEY_BASE64 / _ALIAS / _PASSWORD as GitHub Actions secrets
#   keystore.sh verify                   open the keystore with the stored password; print the SHA-256
#                                        fingerprint to compare with Play Console > App integrity > Upload key
#   keystore.sh backup   --to DIR        copy the keystore to DIR (password manager vault, encrypted volume)
#
# Common options: --file PATH (upload-keystore.jks), --alias A (upload),
# --service S (password store entry; default <app>-upload-keystore, else
# derived from the git repo name).
#
# Password store: macOS Keychain (`security`), else libsecret (`secret-tool`),
# else $KEYSTORE_PASSWORD. The password stays out of argv except for the one
# `security add-generic-password -w` call (no stdin form): keytool reads it
# with -storepass:env and gh reads it from stdin.
#
# Output: === KEYSTORE <CMD> === / KEY=VALUE / STATUS=OK|WARN|ERROR.
set -euo pipefail

ks_cmd="${1:-}"
[[ -n "$ks_cmd" ]] && shift
ks_file="upload-keystore.jks"
ks_alias="upload"
ks_app=""
ks_service=""
ks_repo=""
ks_to=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --file) ks_file="$2"; shift 2 ;;
        --alias) ks_alias="$2"; shift 2 ;;
        --app) ks_app="$2"; shift 2 ;;
        --service) ks_service="$2"; shift 2 ;;
        --repo) ks_repo="$2"; shift 2 ;;
        --to) ks_to="$2"; shift 2 ;;
        *) echo "unknown option: $1" >&2; exit 2 ;;
    esac
done

# shellcheck source=lib/out.sh disable=SC1091
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/out.sh"

if [[ -z "$ks_service" ]]; then
    base="$ks_app"
    if [[ -z "$base" ]]; then
        base=$(basename "$(git rev-parse --show-toplevel 2>/dev/null || pwd)")
    fi
    ks_service="$(tr '[:upper:]' '[:lower:]' <<<"$base")-upload-keystore"
fi

store_get() {
    if [[ -n "${KEYSTORE_PASSWORD:-}" ]]; then
        printf '%s' "$KEYSTORE_PASSWORD"
    elif command -v security >/dev/null 2>&1; then
        security find-generic-password -s "$ks_service" -w 2>/dev/null
    elif command -v secret-tool >/dev/null 2>&1; then
        secret-tool lookup service "$ks_service"
    else
        return 1
    fi
}

store_put() {
    if command -v security >/dev/null 2>&1; then
        security add-generic-password -U -s "$ks_service" -a "$ks_alias" -w "$1"
    elif command -v secret-tool >/dev/null 2>&1; then
        printf '%s' "$1" | secret-tool store --label "$ks_service" service "$ks_service" account "$ks_alias"
    else
        return 1
    fi
}

out_begin "KEYSTORE ${ks_cmd^^}"
echo "FILE=$ks_file"
echo "ALIAS=$ks_alias"
echo "SERVICE=$ks_service"

case "$ks_cmd" in
    generate)
        [[ -e "$ks_file" ]] && out_fail exists "$ks_file already exists; refusing to overwrite an upload key"
        # A stored password belongs to an existing keystore (another clone, a
        # backup); replacing it would make that key unusable.
        if KEYSTORE_PASSWORD="" store_get >/dev/null 2>&1; then
            out_fail password_exists "$ks_service already has a password; restore its keystore from backup, or pass another --service"
        fi
        name="${ks_app:-$(basename "$(git rev-parse --show-toplevel 2>/dev/null || pwd)")}"
        KS_PASS=$(openssl rand -base64 24 | tr -d '\n/+=' | cut -c1-28)
        export KS_PASS
        keytool -genkeypair -keystore "$ks_file" -alias "$ks_alias" \
            -keyalg RSA -keysize 4096 -validity 10000 \
            -storepass:env KS_PASS -keypass:env KS_PASS \
            -dname "CN=$name Upload, O=$name" >/dev/null 2>&1 \
            || out_fail keytool "keytool -genkeypair failed"
        if ! store_put "$KS_PASS"; then
            rm -f "$ks_file"
            out_fail no_password_store "could not store the password (needs security or secret-tool); removed $ks_file"
        fi
        echo "CREATED=$ks_file"
        echo "NEXT=keystore.sh secrets; keystore.sh backup --to <dir>"
        git check-ignore -q "$ks_file" 2>/dev/null || out_issue WARN not_ignored "$ks_file is not gitignored"
        out_finish
        ;;
    secrets)
        [[ -f "$ks_file" ]] || out_fail missing "$ks_file not found; run keystore.sh generate"
        KS_PASS=$(store_get) || out_fail no_password "$ks_service not in the password store"
        repo_args=()
        [[ -n "$ks_repo" ]] && repo_args=(-R "$ks_repo")
        base64 <"$ks_file" | tr -d '\n' | gh secret set ANDROID_KEY_BASE64 "${repo_args[@]}" >/dev/null
        printf '%s' "$ks_alias" | gh secret set ANDROID_KEY_ALIAS "${repo_args[@]}" >/dev/null
        printf '%s' "$KS_PASS" | gh secret set ANDROID_KEY_PASSWORD "${repo_args[@]}" >/dev/null
        echo "SECRETS=ANDROID_KEY_BASE64,ANDROID_KEY_ALIAS,ANDROID_KEY_PASSWORD"
        out_finish
        ;;
    verify)
        [[ -f "$ks_file" ]] || out_fail missing "$ks_file not found"
        KS_PASS=$(store_get) || out_fail no_password "$ks_service not in the password store"
        export KS_PASS
        listing=$(keytool -list -v -keystore "$ks_file" -alias "$ks_alias" -storepass:env KS_PASS 2>&1) \
            || out_fail wrong_password "the stored password does not open $ks_file"
        echo "SHA256=$(grep -m1 'SHA256:' <<<"$listing" | sed 's/.*SHA256: *//')"
        echo "VALID_UNTIL=$(grep -m1 'until:' <<<"$listing" | sed 's/.*until: *//')"
        out_finish
        ;;
    backup)
        [[ -n "$ks_to" ]] || out_fail usage "backup --to DIR"
        [[ -f "$ks_file" ]] || out_fail missing "$ks_file not found"
        mkdir -p "$ks_to"
        dest="$ks_to/$ks_service.jks"
        cp "$ks_file" "$dest"
        if cmp -s "$ks_file" "$dest"; then
            echo "BACKUP=$dest"
        else
            out_fail copy_mismatch "$dest differs from $ks_file"
        fi
        store_get >/dev/null || out_issue WARN no_password "$ks_service is not in the password store; the backup is useless without it"
        out_finish
        ;;
    *)
        sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'
        exit 2
        ;;
esac
