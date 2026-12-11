#!/usr/bin/env bash
# sa-key.sh: Play service-account keys, one per consuming repo.
#
#   sa-key.sh list   [--sa EMAIL] [--repo O/R ...] [--max-age DAYS]
#   sa-key.sh rotate [--sa EMAIL] --repo O/R [--config play.toml] [--keep-old]
#   sa-key.sh prune  [--sa EMAIL] [--repo O/R ...] [--yes]
#
# Without --sa, the service account is the first *.iam.gserviceaccount.com
# entry under [[access]] in --config (default play.toml).
#
# Each repo holds its own key in the GOOGLE_PLAY_SERVICE_ACCOUNT_JSON secret and
# records that key's id in the GOOGLE_PLAY_SA_KEY_ID Actions variable, so a key
# can be traced to the repo that uses it without reading the secret.
#
# rotate: create a key, prove it can reach Play (playctl diff against
# --config, retried while the key propagates), store it in the repo, record the
# id, then disable the previous key. Disabled, not deleted: prune deletes
# disabled keys once nothing broke (a week is plenty).
# prune: delete disabled user-managed keys. Plan only without --yes; a key a
# --repo variable still names is never deleted.
#
# The GCP project comes from the service-account address
# (name@PROJECT.iam.gserviceaccount.com). Needs gcloud and gh; rotate's check
# needs uv and playctl ($PLAYCTL, else next to this script).
#
# Output: === SA-KEY <CMD> === / KEY=VALUE / STATUS=OK|WARN|ERROR.
set -euo pipefail

sk_cmd="${1:-}"
[[ -n "$sk_cmd" ]] && shift
sk_sa=""
sk_repos=()
sk_config=""
sk_keep_old=false
sk_yes=false
sk_max_age=90
while [[ $# -gt 0 ]]; do
    case "$1" in
        --sa) sk_sa="$2"; shift 2 ;;
        --repo) sk_repos+=("$2"); shift 2 ;;
        --config) sk_config="$2"; shift 2 ;;
        --max-age) sk_max_age="$2"; shift 2 ;;
        --keep-old) sk_keep_old=true; shift ;;
        --yes) sk_yes=true; shift ;;
        *) echo "unknown option: $1" >&2; exit 2 ;;
    esac
done

SK_VAR="GOOGLE_PLAY_SA_KEY_ID"
SK_SECRET="GOOGLE_PLAY_SERVICE_ACCOUNT_JSON"
sk_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/out.sh disable=SC1091
source "$sk_dir/lib/out.sh"

out_begin "SA-KEY ${sk_cmd^^}"
case "$sk_cmd" in list | rotate | prune) ;; *)
    sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'
    exit 2
    ;;
esac
sk_toml="${sk_config:-play.toml}"
if [[ -z "$sk_sa" && -f "$sk_toml" ]]; then
    sk_sa=$(py -c 'import sys, tomllib
for a in tomllib.load(open(sys.argv[1], "rb")).get("access", []):
    if a.get("email", "").endswith(".iam.gserviceaccount.com"):
        print(a["email"]); break' "$sk_toml") || sk_sa=""
fi
[[ -n "$sk_sa" ]] || out_fail usage "--sa EMAIL is required (or a service account under [[access]] in $sk_toml)"
echo "SA=$sk_sa"
sk_project="${sk_sa#*@}"
sk_project="${sk_project%%.iam.gserviceaccount.com}"
[[ "$sk_project" != "$sk_sa" && -n "$sk_project" ]] || out_fail bad_sa "$sk_sa is not a name@PROJECT.iam.gserviceaccount.com address"
echo "SERVICE_ACCOUNT=$sk_sa"
echo "PROJECT=$sk_project"

gc() { gcloud --project "$sk_project" "$@"; }

# key id, created (RFC 3339), disabled (True/empty), one per line, tab-separated
list_keys() {
    gc iam service-accounts keys list --iam-account "$sk_sa" --managed-by user \
        --format 'value[separator="\t"](name.basename(),validAfterTime,disabled)'
}

repo_key() { gh variable get "$SK_VAR" -R "$1" 2>/dev/null || true; }

age_days() {
    py -c 'import datetime as d,sys; t=d.datetime.fromisoformat(sys.argv[1].replace("Z","+00:00")); print((d.datetime.now(d.UTC)-t).days)' "$1"
}

declare -A sk_used=()
for r in "${sk_repos[@]}"; do
    k=$(repo_key "$r")
    if [[ -n "$k" ]]; then
        sk_used[$k]="$r"
        echo "REPO_KEY=$r $k"
    elif [[ "$sk_cmd" != rotate ]]; then
        out_issue WARN untracked_repo "$r has no $SK_VAR variable; rotate once to record its key"
    fi
done

case "$sk_cmd" in
    list)
        while IFS=$'\t' read -r kid created disabled; do
            [[ -z "$kid" ]] && continue
            age=$(age_days "$created")
            state=$([[ "$disabled" == True ]] && echo disabled || echo enabled)
            echo "KEY=$kid CREATED=${created%%T*} AGE_DAYS=$age STATE=$state REPO=${sk_used[$kid]:--}"
            if [[ "$state" == enabled && $age -gt $sk_max_age ]]; then
                out_issue WARN key_too_old "$kid is $age days old (max $sk_max_age); sa-key.sh rotate"
            fi
            if [[ "$state" == enabled && ${#sk_repos[@]} -gt 0 && -z "${sk_used[$kid]:-}" ]]; then
                out_issue WARN unreferenced_key "$kid is enabled but no listed repo records it"
            fi
            if [[ "$state" == disabled ]]; then
                out_issue WARN disabled_key "$kid is disabled; sa-key.sh prune --yes deletes it"
            fi
        done < <(list_keys)
        out_finish
        ;;
    rotate)
        [[ ${#sk_repos[@]} -eq 1 ]] || out_fail usage "rotate takes exactly one --repo"
        repo="${sk_repos[0]}"
        old=$(repo_key "$repo")
        tmp=$(mktemp -d)
        trap 'rm -rf "$tmp"' EXIT
        gc iam service-accounts keys create "$tmp/key.json" --iam-account "$sk_sa" >/dev/null 2>&1 \
            || out_fail create_failed "gcloud could not create a key for $sk_sa"
        new=$(py -c 'import json,sys; print(json.load(open(sys.argv[1]))["private_key_id"])' "$tmp/key.json")
        echo "NEW_KEY=$new"
        echo "OLD_KEY=${old:--}"
        config="${sk_config:-play.toml}"
        if [[ -f "$config" ]]; then
            playctl="${PLAYCTL:-$sk_dir/playctl.py}"
            ok=false
            for attempt in 1 2 3 4 5 6; do
                if PLAY_KEY_FILE="$tmp/key.json" GOOGLE_PLAY_SERVICE_ACCOUNT_JSON="" \
                    uv run --quiet --script "$playctl" --config "$config" diff >/dev/null 2>&1; then
                    ok=true
                    break
                fi
                [[ $attempt -lt 6 ]] && sleep "${SA_KEY_RETRY_SECONDS:-10}"
            done
            if ! $ok; then
                gc iam service-accounts keys delete "$new" --iam-account "$sk_sa" --quiet >/dev/null 2>&1 || true
                out_fail verify_failed "the new key could not read Play for $config; deleted it, $repo unchanged"
            fi
            echo "VERIFIED=true"
        else
            echo "VERIFIED=false"
            out_issue WARN not_verified "no $config; the key was stored without a Play check"
        fi
        gh secret set "$SK_SECRET" -R "$repo" <"$tmp/key.json" >/dev/null
        gh variable set "$SK_VAR" -R "$repo" --body "$new" >/dev/null
        echo "STORED=$repo"
        if [[ -n "$old" && "$old" != "$new" ]] && ! $sk_keep_old; then
            if gc iam service-accounts keys disable "$old" --iam-account "$sk_sa" >/dev/null 2>&1; then
                echo "DISABLED=$old"
                echo "NEXT=sa-key.sh prune --sa $sk_sa --yes, after $(date -u -d '+7 days' +%F 2>/dev/null || date -u -v+7d +%F)"
            else
                out_issue WARN disable_failed "could not disable $old; disable it in the Cloud console"
            fi
        fi
        out_finish
        ;;
    prune)
        while IFS=$'\t' read -r kid _created disabled; do
            [[ -z "$kid" || "$disabled" != True ]] && continue
            if [[ -n "${sk_used[$kid]:-}" ]]; then
                out_issue ERROR in_use "$kid is disabled but ${sk_used[$kid]} still records it; rotate that repo"
                continue
            fi
            echo "PLAN=delete $kid"
            if $sk_yes; then
                if gc iam service-accounts keys delete "$kid" --iam-account "$sk_sa" --quiet >/dev/null 2>&1; then
                    echo "DELETED=$kid"
                else
                    out_issue ERROR delete_failed "$kid"
                fi
            fi
        done < <(list_keys)
        echo "APPLIED=$sk_yes"
        out_finish
        ;;
esac
