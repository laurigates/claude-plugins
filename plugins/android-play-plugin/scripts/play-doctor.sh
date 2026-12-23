#!/usr/bin/env bash
# play-doctor.sh: check every step of an app's Play lifecycle that a machine can see.
#
#   play-doctor.sh [--repo O/R] [--sa EMAIL] [--service KEYCHAIN_SERVICE] [--offline]
#
# Run from the app repository (the directory holding play.toml). Each check
# prints CHECK_<NAME>=ok|warn|error|skipped; failures are ISSUES rows naming the
# command that fixes them. Checks whose tool or login is missing are skipped,
# not failed, so the doctor runs anywhere and says what it could not see.
#
#   validate   playctl validate (listing, play.toml, opt-in link shape)
#   secrets    the four GitHub Actions secrets the release workflows read
#   keystore   the upload-key password is in the password store
#   sa_key     GOOGLE_PLAY_SA_KEY_ID is recorded, the key is enabled and young
#   drift      playctl diff: repo vs Play Console
#   access     playctl access: service-account grants (needs an admin login)
#   release    [release] status is "completed" once the app has rolled out
#   testing    every [testing.<track>] has its opt-in link
#   privacy    [policy] privacy_policy_url is set and answers 200
#   pages      the last GitHub Pages deploy succeeded
#
# Steps with no API at all are listed as CONSOLE= lines: the play-console skill
# drives them in the browser.
#
# Output: === PLAY DOCTOR === / KEY=VALUE / STATUS=OK|WARN|ERROR.
set -uo pipefail

pd_repo=""
pd_sa=""
pd_service=""
pd_offline=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --repo) pd_repo="$2"; shift 2 ;;
        --sa) pd_sa="$2"; shift 2 ;;
        --service) pd_service="$2"; shift 2 ;;
        --offline) pd_offline=true; shift ;;
        -h | --help) sed -n '2,24p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "unknown option: $1" >&2; exit 2 ;;
    esac
done

pd_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/out.sh disable=SC1091
source "$pd_dir/lib/out.sh"
out_begin "PLAY DOCTOR"

[[ -f play.toml ]] || out_fail no_config "no play.toml in $(pwd)"
playctl="${PLAYCTL:-$pd_dir/playctl.py}"

# play.toml values the checks need, as KEY<TAB>VALUE lines
toml() {
    py - <<'PY'
import sys, tomllib
d = tomllib.load(open("play.toml", "rb"))
print("package\t" + d.get("package", ""))
print("release_status\t" + d.get("release", {}).get("status", "completed"))
print("privacy\t" + d.get("policy", {}).get("privacy_policy_url", ""))
for track, spec in d.get("testing", {}).items():
    print(f"optin\t{track}={spec.get('optin_url', '')}")
for a in d.get("access", []):
    if a.get("email", "").endswith(".iam.gserviceaccount.com"):
        print("sa\t" + a["email"])
PY
}
declare -A pd_cfg=()
pd_optin=()
while IFS=$'\t' read -r k v; do
    case "$k" in
        optin) pd_optin+=("$v") ;;
        *) pd_cfg[$k]="$v" ;;
    esac
done < <(toml)
package="${pd_cfg[package]:-}"
[[ -z "$pd_sa" ]] && pd_sa="${pd_cfg[sa]:-}"
echo "PACKAGE=$package"

if [[ -z "$pd_repo" ]]; then
    url=$(git remote get-url origin 2>/dev/null || true)
    pd_repo=$(sed -E 's#(git@github.com:|https://github.com/)##; s#\.git$##' <<<"$url")
fi
echo "REPO=${pd_repo:--}"
if [[ -z "$pd_service" ]]; then
    pd_service="$(basename "$(git rev-parse --show-toplevel 2>/dev/null || pwd)" | tr '[:upper:]' '[:lower:]')-upload-keystore"
fi

check() { echo "CHECK_${1^^}=$2"; }
have() { command -v "$1" >/dev/null 2>&1; }
playctl_run() { uv run --quiet --script "$playctl" "$@" 2>/dev/null; }
field() { grep -m1 "^$1=" | cut -d= -f2-; }

# validate
if have uv; then
    v=$(playctl_run validate)
    case "$(field STATUS <<<"$v")" in
        OK) check validate ok ;;
        WARN) check validate warn; out_issue WARN validate "$(field REASON <<<"$v")" ;;
        *) check validate error; out_issue ERROR validate "$(field REASON <<<"$v")" ;;
    esac
else
    check validate skipped
fi

# secrets. A failed listing means no login or no access, not missing secrets.
pd_gh=false
if have gh && [[ -n "$pd_repo" ]] && ! $pd_offline \
    && names=$(gh secret list -R "$pd_repo" --json name -q '.[].name' 2>/dev/null); then
    pd_gh=true
fi
if $pd_gh; then
    missing=()
    for s in ANDROID_KEY_BASE64 ANDROID_KEY_ALIAS ANDROID_KEY_PASSWORD GOOGLE_PLAY_SERVICE_ACCOUNT_JSON; do
        grep -qx "$s" <<<"$names" || missing+=("$s")
    done
    if [[ ${#missing[@]} -eq 0 ]]; then
        check secrets ok
    else
        check secrets error
        out_issue ERROR missing_secrets "${missing[*]}; keystore.sh secrets / sa-key.sh rotate"
    fi
else
    check secrets skipped
fi

# keystore password
if have security; then
    if security find-generic-password -s "$pd_service" >/dev/null 2>&1; then check keystore ok; else
        check keystore warn
        out_issue WARN keystore_password "Keychain has no $pd_service; a lost password means an upload-key reset"
    fi
elif have secret-tool; then
    if secret-tool lookup service "$pd_service" >/dev/null 2>&1; then check keystore ok; else
        check keystore warn
        out_issue WARN keystore_password "libsecret has no $pd_service"
    fi
else
    check keystore skipped
fi

# service-account key
key_id=""
if $pd_gh; then
    key_id=$(gh variable get GOOGLE_PLAY_SA_KEY_ID -R "$pd_repo" 2>/dev/null || true)
fi
if [[ -z "$key_id" ]]; then
    if ! $pd_gh; then check sa_key skipped; else
        check sa_key warn
        out_issue WARN sa_key_untracked "no GOOGLE_PLAY_SA_KEY_ID variable; sa-key.sh rotate --repo $pd_repo records it"
    fi
elif have gcloud && [[ -n "$pd_sa" ]]; then
    project="${pd_sa#*@}"
    project="${project%%.iam.gserviceaccount.com}"
    row=$(gcloud --project "$project" iam service-accounts keys list --iam-account "$pd_sa" --managed-by user \
        --format 'value[separator="\t"](name.basename(),validAfterTime,disabled)' 2>/dev/null | grep "^$key_id" || true)
    if [[ -z "$row" ]]; then
        check sa_key error
        out_issue ERROR sa_key_missing "key $key_id recorded for $pd_repo does not exist on $pd_sa"
    elif [[ "$(cut -f3 <<<"$row")" == True ]]; then
        check sa_key error
        out_issue ERROR sa_key_disabled "key $key_id used by $pd_repo is disabled; sa-key.sh rotate"
    else
        age=$(py -c 'import datetime as d,sys; t=d.datetime.fromisoformat(sys.argv[1].replace("Z","+00:00")); print((d.datetime.now(d.UTC)-t).days)' "$(cut -f2 <<<"$row")")
        echo "SA_KEY_AGE_DAYS=$age"
        if [[ $age -gt 90 ]]; then
            check sa_key warn
            out_issue WARN sa_key_old "key $key_id is $age days old; sa-key.sh rotate"
        else
            check sa_key ok
        fi
    fi
else
    echo "SA_KEY_ID=$key_id"
    check sa_key skipped
fi

# drift and release status (need Play credentials)
if have uv && ! $pd_offline; then
    d=$(playctl_run diff)
    case "$(field STATUS <<<"$d")" in
        OK) check drift ok ;;
        WARN) check drift warn; out_issue WARN drift "$(field DRIFT_COUNT <<<"$d") difference(s); playctl push" ;;
        *) check drift skipped; echo "DRIFT_SKIPPED=$(field REASON <<<"$d")" ;;
    esac
    a=$(playctl_run access)
    case "$(field STATUS <<<"$a")" in
        OK) check access ok ;;
        WARN) check access warn; out_issue WARN access "$(field REASON <<<"$a")" ;;
        *) check access skipped; echo "ACCESS_SKIPPED=$(field REASON <<<"$a")" ;;
    esac
    if [[ "${pd_cfg[release_status]:-}" == draft ]]; then
        if uv run --quiet --script "$playctl" status --no-deadlines 2>/dev/null \
            | py -c 'import json,sys; r=json.load(sys.stdin); sys.exit(0 if any(x.get("status")=="completed" for t in r["play_api"]["tracks"] for x in t["releases"]) else 1)' 2>/dev/null; then
            check release warn
            out_issue WARN release_status "the app has rolled out; set [release] status = \"completed\" in play.toml"
        else
            check release ok
        fi
    else
        check release ok
    fi
else
    check drift skipped
    check access skipped
    check release skipped
fi

# testing opt-in links
if [[ ${#pd_optin[@]} -eq 0 ]]; then
    check testing warn
    out_issue WARN no_optin_url "no [testing.<track>] optin_url; copy it from Testers > Copy link (play-console skill)"
else
    t_state=ok
    for o in "${pd_optin[@]}"; do
        echo "OPTIN=$o"
        if [[ -z "${o#*=}" ]]; then
            t_state=warn
            out_issue WARN no_optin_url "[testing.${o%%=*}] has no optin_url"
        fi
    done
    check testing "$t_state"
fi

# privacy policy
privacy="${pd_cfg[privacy]:-}"
if [[ -z "$privacy" ]]; then
    check privacy warn
    out_issue WARN no_privacy_policy "[policy] privacy_policy_url not set; Play requires one for every app"
elif $pd_offline || ! have curl; then
    check privacy skipped
else
    code=$(curl -s -o /dev/null -w '%{http_code}' -L --max-time 20 "$privacy" || true)
    echo "PRIVACY_HTTP=$code"
    if [[ "$code" == 200 ]]; then check privacy ok; else
        check privacy error
        out_issue ERROR privacy_unreachable "$privacy returned ${code:-no response}"
    fi
fi

# Pages deploy
pages_wf=$(grep -l 'actions/deploy-pages' .github/workflows/*.yml 2>/dev/null | head -1)
if [[ -z "$pages_wf" ]]; then
    check pages skipped
elif have gh && ! $pd_offline; then
    concl=$(gh run list -R "$pd_repo" -w "$(basename "$pages_wf")" -L 1 --json conclusion -q '.[0].conclusion' 2>/dev/null)
    echo "PAGES_LAST_RUN=${concl:-none}"
    if [[ "$concl" == success ]]; then check pages ok; else
        check pages warn
        out_issue WARN pages_deploy "last $(basename "$pages_wf") run: ${concl:-none}; gh workflow run $(basename "$pages_wf")"
    fi
else
    check pages skipped
fi

for c in create_app developer_profile app_signing tester_lists app_content store_settings; do
    echo "CONSOLE=$c"
done
out_finish
