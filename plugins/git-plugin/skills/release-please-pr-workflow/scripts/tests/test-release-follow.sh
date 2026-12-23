#!/usr/bin/env bash
# test-release-follow.sh — behaviour test for scripts/release-follow.sh.
#
# Runs the real script against stub `gh` and `curl` on PATH, so no request
# leaves the machine and nothing on GitHub changes. Every RESULT is driven:
# RELEASE_PR_READY, SHIPPED, RELEASED, STILL_RUNNING, MISSING, FAILED, REFUSED,
# UNREADABLE.
#
# Pinned here:
#   - without --merge no `gh pr merge` and no `gh pr update-branch` runs, and
#     NEXT= is a command that, executed as printed, merges and verifies.
#   - the merge is a squash pinned to the full SHA of the head whose checks were
#     read, also after update-branch moved it.
#   - only the release bot's PR, from this repository, with only release files
#     is merged; the external-pr-merge-guard hook cannot see this merge.
#   - a deadline that passes over a running run is STILL_RUNNING, never MISSING.
#   - a green release run with no release is FAILED.
#   - an OpenTofu provider that is listed but has a platform without a download
#     is MISSING.
#
# Needs bash and jq. RELEASE_FOLLOW_BASH picks the bash that runs the script
# (default: /bin/bash, which is 3.2 on macOS).

# shellcheck disable=SC2015,SC2016  # `cond && ok || bad`: ok cannot fail; jq programs
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FOLLOW="$(cd "${SCRIPT_DIR}/.." && pwd)/release-follow.sh"
SKILL_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
REPO_ROOT="$(cd "${SKILL_DIR}/../../../.." && pwd)"
VALIDATOR="${REPO_ROOT}/scripts/check-structured-output-contract.sh"
GUARD="${REPO_ROOT}/plugins/hooks-plugin/hooks/external-pr-merge-guard.sh"
RUN_BASH="${RELEASE_FOLLOW_BASH:-/bin/bash}"
[ -x "$RUN_BASH" ] || RUN_BASH=bash

command -v jq >/dev/null 2>&1 || { echo "SKIP: jq not installed"; exit 0; }

pass=0
fail=0
ok() { pass=$((pass + 1)); echo "  ok  $1"; }
bad() { fail=$((fail + 1)); echo "  FAIL $1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | sed 's/^/       /'; }
line() { if grep -qxF -- "$2" <<<"$OUT"; then ok "$1"; else bad "$1 (missing line: $2)" "$OUT"; fi; }
has() { if grep -qE -- "$2" <<<"$OUT"; then ok "$1"; else bad "$1 (no match: $2)" "$OUT"; fi; }
hasnt() { if grep -qE -- "$2" <<<"$OUT"; then bad "$1 (unexpected match: $2)" "$OUT"; else ok "$1"; fi; }
logged() { if grep -qE -- "$2" "$STUB_LOG"; then ok "$1"; else bad "$1 (not called: $2)" "$(cat "$STUB_LOG")"; fi; }
unlogged() { if grep -qE -- "$2" "$STUB_LOG"; then bad "$1 (was called: $2)" "$(cat "$STUB_LOG")"; else ok "$1"; fi; }

T=$(mktemp -d) || { echo "mktemp failed" >&2; exit 1; }
[ -n "$T" ] && [ -d "$T" ] || { echo "bad temp dir" >&2; exit 1; }
T=$(cd -P -- "$T" && pwd -P) || { echo "cannot resolve the temp dir" >&2; exit 1; }
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin"
export STUB_STATE="$T/state" STUB_LOG="$T/log"

# ---- stub gh ------------------------------------------------------------------
# Serves $STUB_STATE/<key>.json. While <key>.1.json, .2.json … exist, each read
# takes the lowest one instead, so a fixture can change between polls.
cat >"$T/bin/gh" <<'STUB'
#!/usr/bin/env bash
echo "gh $*" >>"$STUB_LOG"
S="$STUB_STATE"
serve() { # serve <key>
  local n
  for n in 1 2 3 4 5; do
    if [ -f "$S/$1.$n.json" ]; then cat "$S/$1.$n.json"; rm -f "$S/$1.$n.json"; exit 0; fi
  done
  [ -f "$S/$1.json" ] && { cat "$S/$1.json"; exit 0; }
  echo "gh: Not Found (HTTP 404)" >&2; exit 1
}
edit() { local t; t=$(mktemp); jq "${@:2}" "$S/$1.json" >"$t" && mv "$t" "$S/$1.json"; }
[ -n "${STUB_GH_DOWN:-}" ] && { echo "HTTP 502: Bad Gateway" >&2; exit 1; }
case "$1 $2" in
  "api user") echo "me"; exit 0 ;;
  "api repos/o/r/pulls?state=open"*) jq -s '[.[] | select(.state == "open")]' "$S"/pr-?.json "$S"/pr-??.json 2>/dev/null; exit 0 ;;
  "api repos/o/r/pulls?state=closed"*) jq -s '[.[] | select(.state == "closed")]' "$S"/pr-?.json "$S"/pr-??.json 2>/dev/null; exit 0 ;;
  "api repos/o/r/pulls/"*/files*) p="${2#*/pulls/}"; serve "files-${p%%/*}" ;;
  "api repos/o/r/pulls/"*) serve "pr-${2##*/}" ;;
  "api repos/o/r/actions/runs"*) p="${2#*head_sha=}"; serve "runs-${p%%&*}" ;;
  "api repos/o/r/contents/release-please-config.json"*) serve config ;;
  "api repos/o/r/commits/"*/check-runs*) p="${2#*/commits/}"; serve "checks-${p%%/*}" ;;
  "api repos/o/r/commits/"*/status*) echo '{"state":"pending","statuses":[]}'; exit 0 ;;
  "api repos/o/r/commits/"*) serve "commit-${2##*/}" ;;
  "api repos/o/r/releases"*) serve releases ;;
  "pr view") jq -n '{author: {login: "stranger", is_bot: false}, authorAssociation: "NONE", number: 5, title: "x", url: "u", files: []}'; exit 0 ;;
  "pr update-branch")
    [ -n "${STUB_UPDATE_FAIL:-}" ] && { echo "Cannot update PR branch due to conflicts" >&2; exit 1; }
    # The next read still shows the old head, with its state being recomputed.
    jq '.mergeable_state = "unknown"' "$S/pr-$3.json" >"$S/pr-$3.1.json"
    edit "pr-$3" --arg h "$STUB_NEW_HEAD" '.head.sha = $h | .mergeable_state = "clean"'
    echo "PR branch updated"; exit 0 ;;
  "pr merge")
    n="$3" pin="" prev=""
    for a in "$@"; do [ "$prev" = --match-head-commit ] && pin="$a"; prev="$a"; done
    [ -n "${STUB_MOVE_ON_MERGE:-}" ] && edit "pr-$n" --arg h "$STUB_NEW_HEAD" '.head.sha = $h'
    if [ "$pin" != "$(jq -r .head.sha "$S/pr-$n.json")" ]; then
      echo "GraphQL: Head branch was modified. Review and try the merge again." >&2; exit 1
    fi
    edit "pr-$n" --arg s "$STUB_REL_SHA" '.state = "closed" | .merged = true | .merged_at = "2026-01-02T00:00:00Z" | .merge_commit_sha = $s'
    exit 0 ;;
esac
echo "stub gh: unhandled: $*" >&2; exit 1
STUB

# ---- stub curl ------------------------------------------------------------------
# $STUB_STATE/http holds `URL|CODE|BODY` lines; http.once lines are used first,
# once each. Any other URL is a 404.
cat >"$T/bin/curl" <<'STUB'
#!/usr/bin/env bash
out="" url="" prev=""
for a in "$@"; do
  [ "$prev" = -o ] && out="$a"
  case "$a" in https://*) url="$a" ;; esac
  prev="$a"
done
echo "curl $url" >>"$STUB_LOG"
pick() { awk -v u="$url" 'index($0, u "|") == 1 { print; exit }' "$1" 2>/dev/null; }
hit=$(pick "$STUB_STATE/http.once")
if [ -n "$hit" ]; then
  awk -v h="$hit" 'done || $0 != h { print } $0 == h { done = 1 }' "$STUB_STATE/http.once" >"$STUB_STATE/http.tmp"
  mv "$STUB_STATE/http.tmp" "$STUB_STATE/http.once"
else
  hit=$(pick "$STUB_STATE/http")
fi
rest="${hit#"$url"|}"
[ -n "$hit" ] || rest="404|"
[ "${rest%%|*}" = 000 ] && { printf 000; exit 6; }
printf '%s' "${rest#*|}" >"$out"
printf '%s' "${rest%%|*}"
STUB
chmod +x "$T/bin/gh" "$T/bin/curl"
export PATH="$T/bin:$PATH"
[ "$(command -v gh)" = "$T/bin/gh" ] && [ "$(command -v curl)" = "$T/bin/curl" ] ||
  { echo "stubs are not first on PATH" >&2; exit 1; }

# ---- fixtures ---------------------------------------------------------------------
CHANGE_SHA=$(printf 'a%039d' 1)
export STUB_REL_SHA STUB_NEW_HEAD
STUB_REL_SHA=$(printf 'b%039d' 2)
STUB_NEW_HEAD=$(printf 'd%039d' 4)
HEAD_SHA=$(printf 'c%039d' 3)
put() { cat >"$STUB_STATE/$1.json"; }
edit() { local t; t=$(mktemp); jq "${@:2}" "$STUB_STATE/$1.json" >"$t" && mv "$t" "$STUB_STATE/$1.json"; }
http_ok() { printf '%s|%s|%s\n' "$1" "${2:-200}" "${3:-}" >>"$STUB_STATE/http"; }
run_json() { # run_json <status> <conclusion> [name] [event]
  local c="\"$2\""; [ -z "$2" ] && c=null
  printf '{"workflow_runs":[{"id":1,"name":"%s","path":".github/workflows/x.yml","event":"%s","status":"%s","conclusion":%s,"html_url":"https://run/1","workflow_id":7,"head_branch":"main"}]}' \
    "${3:-Release}" "${4:-push}" "$1" "$c"
}

# reset: #7 is merged, its release run is green, release PR #8 lists it and is
# clean; once merged, the release v1.2.0 with one asset exists and is public.
reset() {
  rm -rf "$STUB_STATE"; mkdir -p "$STUB_STATE"; : >"$STUB_LOG"
  unset STUB_GH_DOWN STUB_UPDATE_FAIL STUB_MOVE_ON_MERGE
  put pr-7 <<J
{"number":7,"title":"feat: x","state":"closed","merged":true,"merged_at":"2026-01-01T00:00:00Z","merge_commit_sha":"$CHANGE_SHA","mergeable_state":"unknown","user":{"login":"me","type":"User"},"head":{"sha":"$HEAD_SHA","ref":"feat/x","repo":{"full_name":"o/r"}},"base":{"ref":"main","repo":{"private":false}},"labels":[],"body":""}
J
  put pr-8 <<J
{"number":8,"title":"chore(main): release 1.2.0","state":"open","merged":false,"merged_at":null,"merge_commit_sha":null,"mergeable_state":"clean","user":{"login":"acme-release-please[bot]","type":"Bot"},"head":{"sha":"$HEAD_SHA","ref":"release-please--branches--main","repo":{"full_name":"o/r"}},"base":{"ref":"main","repo":{"private":false}},"labels":[{"name":"autorelease: pending"}],"body":"* x ([aaa](https://github.com/o/r/commit/$CHANGE_SHA))"}
J
  put files-8 <<'J'
[{"filename":"CHANGELOG.md","status":"modified","additions":9,"deletions":0},{"filename":".release-please-manifest.json","status":"modified","additions":1,"deletions":1},{"filename":"package.json","status":"modified","additions":1,"deletions":1}]
J
  local h
  for h in "$HEAD_SHA" "$STUB_NEW_HEAD"; do
    put "checks-$h" <<<'{"check_runs":[{"name":"test","status":"completed","conclusion":"success","app":{"id":1}}]}'
  done
  run_json completed success >"$STUB_STATE/runs-$CHANGE_SHA.json"
  run_json completed success >"$STUB_STATE/runs-$STUB_REL_SHA.json"
  put releases <<J
[{"tag_name":"v1.2.0","target_commitish":"$STUB_REL_SHA","draft":false,"published_at":"2026-01-02T00:01:00Z","assets":[{"name":"tool.zip","browser_download_url":"https://github.com/o/r/releases/download/v1.2.0/tool.zip"}]},
 {"tag_name":"v1.1.0","target_commitish":"main","draft":false,"published_at":"2025-12-01T00:00:00Z","assets":[]}]
J
  http_ok https://github.com/o/r/releases/download/v1.2.0/tool.zip 206
}
# released: #8 is already merged.
released() { edit pr-8 --arg s "$STUB_REL_SHA" '.state="closed"|.merged=true|.merged_at="2026-01-02T00:00:00Z"|.merge_commit_sha=$s'; }

OUT="" RC=0 LIMIT=0
follow() {
  OUT=$(RELEASE_FOLLOW_POLL_SECONDS="0" "$RUN_BASH" "$FOLLOW" --repo o/r --timeout "$LIMIT" "$@" 2>"$T/err"); RC=$?
  if [ "$RC" -ne 2 ]; then
    bash "$VALIDATOR" --validate - <<<"$OUT" >"$T/contract" 2>&1 || bad "output contract: $*" "$(cat "$T/contract"; echo "$OUT")"
  fi
  grep -qE 'unbound variable|syntax error|command not found|unhandled' "$T/err" && bad "clean stderr: $*" "$(cat "$T/err")"
  return 0
}
rc() { [ "$RC" -eq "$2" ] && ok "$1" || bad "$1 (exit $RC, want $2)" "$OUT"; }

echo "=== stops at the release PR without --merge ==="
reset; follow --pr 7 --artifact npm:@acme/tool
rc "exit 0" 0
line "RESULT is RELEASE_PR_READY" "RESULT=RELEASE_PR_READY"
line "names the release PR" "RELEASE_PR=8"
line "names its head" "RELEASE_PR_HEAD=$HEAD_SHA"
unlogged "nothing merged or updated" '^gh pr (merge|update-branch)'
has "NEXT carries --merge and the options" "^NEXT=bash .*release-follow.sh --repo o/r --pr 8 --merge --timeout 0 --artifact npm:@acme/tool$"
next=$(sed -n 's/^NEXT=//p' <<<"$OUT")
http_ok https://registry.npmjs.org/@acme%2Ftool/1.2.0 200 '{"version":"1.2.0"}'
OUT=$(RELEASE_FOLLOW_POLL_SECONDS=0 "$RUN_BASH" -c "$next" 2>/dev/null)
line "NEXT, run as printed, ships" "RESULT=SHIPPED"

reset; edit pr-8 '.mergeable_state="behind"'; follow --pr 7
line "a behind PR is reported, not updated" "RELEASE_PR_MERGE_STATE=behind"
unlogged "no update-branch without --merge" 'update-branch'

reset; follow --pr 8
line "an open release PR can be the starting point" "RESULT=RELEASE_PR_READY"

echo "=== merge ==="
reset; follow --pr 7 --merge
rc "exit 0" 0
line "RESULT is SHIPPED" "RESULT=SHIPPED"
line "STATUS is OK" "STATUS=OK"
line "the release is named" "RELEASES=v1.2.0"
has "the default is every release asset" "^ARTIFACT=asset:tool.zip FOUND "
logged "squash merge pinned to the checked head" "^gh pr merge 8 -R o/r --squash --delete-branch --match-head-commit $HEAD_SHA\$"
hasnt "no NEXT after shipping" "^NEXT="

reset; edit pr-8 '.mergeable_state="behind"'; follow --pr 7 --merge
line "a behind PR is updated and merged" "RESULT=SHIPPED"
logged "the merge is pinned to the new head" "--match-head-commit $STUB_NEW_HEAD\$"

reset; edit pr-8 '.mergeable_state="behind"'
put "checks-$HEAD_SHA" <<<'{"check_runs":[{"name":"test","status":"completed","conclusion":"failure","app":{"id":1}}]}'
follow --pr 7 --merge
line "a red check on the head before the update does not count" "RESULT=SHIPPED"

reset; export STUB_MOVE_ON_MERGE=1; follow --pr 7 --merge
line "a head that moves before the merge is not merged" "RESULT=FAILED"
has "the reason is GitHub's" "^REASON=merge_failed: .*Head branch was modified"

reset; edit pr-8 '.mergeable_state="dirty"'; follow --pr 7 --merge
has "a conflicting release PR" "^REASON=release_pr_conflict"
reset; edit pr-8 '.mergeable_state="blocked"'; follow --pr 7 --merge
line "a blocked release PR is refused" "RESULT=REFUSED"
unlogged "and not merged" '^gh pr merge'

reset; put "checks-$HEAD_SHA" <<<'{"check_runs":[{"name":"test","status":"completed","conclusion":"failure","app":{"id":1}}]}'
follow --pr 7 --merge
has "a red release PR is not merged" "^REASON=release_pr_ci_red: checks of #8 failed: test"
unlogged "no merge call" '^gh pr merge'

reset; put "checks-$HEAD_SHA" <<<'{"check_runs":[{"name":"test","status":"completed","conclusion":"cancelled","app":{"id":1}},{"name":"test","status":"completed","conclusion":"success","app":{"id":1}}]}'
follow --pr 7 --merge
line "a superseded cancelled check is not a failure" "RESULT=SHIPPED"

reset; put "checks-$HEAD_SHA" <<<'{"check_runs":[{"name":"test","status":"in_progress","conclusion":null,"app":{"id":1}}]}'
follow --pr 7 --merge
rc "exit 0 on a deadline" 0
line "a pending check at the deadline is STILL_RUNNING" "RESULT=STILL_RUNNING"
has "NEXT merges" "^NEXT=.* --pr 8 --merge"
unlogged "no merge call" '^gh pr merge'

reset; put "checks-$HEAD_SHA" <<<'{"check_runs":[]}'
follow --pr 7 --merge
line "a release PR with no checks merges after repeated empty reads" "RESULT=SHIPPED"

echo "=== refuses what is not a release PR ==="
reset; edit pr-8 '.user={"login":"stranger","type":"User"}'; follow --pr 7 --merge
rc "exit 1" 1
line "a person's PR is refused" "RESULT=REFUSED"
has "the author is named" "^REASON=unexpected_author: .*'stranger'"
reset; edit pr-8 '.user={"login":"acme-release-please","type":"User"}'; follow --pr 8 --merge
has "a person with a bot-like name is refused" "^REASON=unexpected_author"
reset; edit pr-8 '.user.login="acme-ci[bot]"'; follow --pr 7 --merge
has "an unknown bot is refused" "^REASON=unexpected_author"
follow --pr 7 --merge --release-bot 'acme-ci[bot]'
line "--release-bot names it" "RESULT=SHIPPED"
reset; edit pr-8 '.head.repo.full_name="evil/r"'; follow --pr 8 --merge
has "a fork's branch is refused" "^REASON=unexpected_head"
reset; edit files-8 '. + [{"filename":"src/main.js","status":"modified","additions":1,"deletions":1}]'; follow --pr 7 --merge
has "a source file is refused" "^REASON=unexpected_files: .*src/main.js"
unlogged "none of these merged" '^gh pr merge'
reset; put config <<<'{"packages":{"pkg":{"extra-files":[{"type":"generic","path":"src/v.js"},"/docs/v.md",{"type":"generic","path":"k8s/*.yaml","glob":true}]}}}'
edit files-8 '. + [{"filename":"pkg/src/v.js","status":"modified"},{"filename":"docs/v.md","status":"modified"},{"filename":"pkg/k8s/a.yaml","status":"modified"}]'; follow --pr 7 --merge
line "configured extra-files are release files" "RESULT=SHIPPED"
reset; put config <<<'{"packages":{"pkg":{"extra-files":[{"type":"generic","path":"k8s/*.yaml","glob":true}]}}}'
edit files-8 '. + [{"filename":"pkg/k8s/x/a.yaml","status":"modified"},{"filename":"k8s/a.yaml","status":"modified"}]'; follow --pr 7
has "a glob covers its own directory only" "^REASON=unexpected_files: .*pkg/k8s/x/a.yaml, k8s/a.yaml"
reset; edit files-8 '. + [{"filename":"pkg/__init__.py","status":"modified","additions":1,"deletions":1}]'; follow --pr 7
line "a one-line __init__.py version bump is a release file" "RESULT=RELEASE_PR_READY"
edit files-8 '.[-1].additions = 20'; follow --pr 7
has "a larger __init__.py change is not" "^REASON=unexpected_files"
reset; edit files-8 '.[2].status="removed"'; follow --pr 7
has "a removed manifest is not a version bump" "^REASON=unexpected_files"

echo "=== finding the release PR ==="
reset; edit pr-8 '.state="closed"'; follow --pr 7
line "a green run with no release PR" "RESULT=MISSING"
has "asks about releasable commits" "^REASON=release_pr_missing"
reset; edit pr-8 '.state="closed"'; run_json in_progress "" >"$STUB_STATE/runs-$CHANGE_SHA.json"; follow --pr 7
line "a run still going is STILL_RUNNING" "RESULT=STILL_RUNNING"
line "and the run is linked" "RELEASE_RUN_URL=https://run/1"
reset; edit pr-8 '.body="nothing"'; run_json in_progress "" >"$STUB_STATE/runs-$CHANGE_SHA.1.json"; follow --pr 7
line "a PR that does not list the change is used once the run is done" "RESULT=RELEASE_PR_READY"
has "with a warning" "TYPE=change_not_listed"
reset; edit pr-8 '.body="nothing"'; run_json completed cancelled >"$STUB_STATE/runs-$CHANGE_SHA.json"; follow --pr 7
line "a cancelled run proves nothing about a stale PR" "RESULT=MISSING"
has "the cancelled run is named" "^REASON=release_run_missing: .*cancelled"
reset; edit pr-8 '.state="closed"'; run_json completed failure >"$STUB_STATE/runs-$CHANGE_SHA.json"; follow --pr 7
has "a failed release run" "^REASON=release_run_failed"
reset; edit pr-8 '.body="nothing"'; run_json completed success CI >"$STUB_STATE/runs-$CHANGE_SHA.json"; follow --pr 7
line "a CI run is not a release run" "RESULT=MISSING"
follow --pr 7 --workflow '^ci'
line "--workflow names it" "RESULT=RELEASE_PR_READY"
reset; jq '.number=9' "$STUB_STATE/pr-8.json" | put pr-9; follow --pr 7
has "two candidates are listed, not guessed" "^REASON=several_release_prs: #8,#9"
edit pr-9 '.body="other"'; follow --pr 7
line "the one that lists the change wins" "RELEASE_PR=8"
reset; released; follow --pr 7
line "a release PR merged in the meantime is verified" "RESULT=SHIPPED"
unlogged "without a second merge" '^gh pr merge'
reset; edit pr-7 '.merged=false|.state="open"'; follow --pr 7
has "an unmerged change" "^REASON=pr_not_merged"

echo "=== the release ==="
reset; released; put releases <<<'[]'; follow --pr 8
rc "exit 1" 1
line "a green release run with no release is FAILED" "RESULT=FAILED"
has "and says so" "^REASON=green_without_release: .*https://run/1"
reset; released; edit releases '.[0].draft=true'; follow --pr 8
has "a draft is not a release" "^REASON=green_without_release: .*draft \(v1.2.0\)"
reset; released; put releases <<<'[]'; run_json in_progress "" >"$STUB_STATE/runs-$STUB_REL_SHA.json"; follow --pr 8
line "a running release run at the deadline is STILL_RUNNING" "RESULT=STILL_RUNNING"
has "NEXT resumes the check without --merge" "^NEXT=.* --pr 8 --timeout 0$"
reset; released; put releases <<<'[]'; put "runs-$STUB_REL_SHA" <<<'{"workflow_runs":[]}'; follow --pr 8
line "no run and no release is MISSING" "RESULT=MISSING"
reset; released; run_json in_progress "" "Build image" push | jq '.workflow_runs[0].head_branch="v1.2.0"' >"$STUB_STATE/runs-$STUB_REL_SHA.json"; follow --pr 8
line "a run on the release's tag counts as a publish run" "RESULT=STILL_RUNNING"
reset; released; edit releases '.[0].target_commitish="main"'; put commit-v1.2.0 <<<"{\"sha\":\"$STUB_REL_SHA\"}"; follow --pr 8
line "a release that targets a branch is matched by its tag's commit" "RESULT=SHIPPED"
put commit-v1.2.0 <<<"{\"sha\":\"$CHANGE_SHA\"}"; follow --pr 8
has "another commit's release is not this one" "^REASON=green_without_release"
reset; released; run_json completed failure >"$STUB_STATE/runs-$STUB_REL_SHA.json"; follow --pr 8
line "a red run whose artifacts are public still shipped" "RESULT=SHIPPED"
line "with a warning" "STATUS=WARN"
follow --pr 8 --artifact npm:tool
line "a red run with a missing artifact failed" "RESULT=FAILED"

echo "=== public addresses ==="
reset; released; edit releases '.[0].assets=[]'; follow --pr 8
line "nothing to check is RELEASED, not SHIPPED" "RESULT=RELEASED"
line "as a warning" "STATUS=WARN"
reset; released; edit pr-8 '.base.repo.private=true'; follow --pr 8
has "a private repository's assets are not public" "TYPE=private_repository"
unlogged "and not requested" "^curl"

reset; released
http_ok https://github.com/o/r/releases/download/v1.2.0/tool_1.2.0.tgz 206
http_ok https://pypi.org/simple/my-tool/ 200 '{"versions":["1.1.0","1.2.0"]}'
http_ok "https://ghcr.io/token?scope=repository:acme/tool:pull" 200 '{"token":"t"}'
http_ok https://ghcr.io/v2/acme/tool/manifests/1.2.0
http_ok https://ghcr.io/v2/acme/tool/manifests/v1.2.0
follow --pr 8 --artifact 'asset:tool_{version}.tgz' --artifact pypi:My_Tool --artifact ghcr:Acme/tool --artifact 'ghcr:acme/tool@{tag}'
line "asset, PyPI and GHCR addresses" "RESULT=SHIPPED"
line "all four were found" "ARTIFACTS_FOUND=4"
reset; released; http_ok https://pypi.org/simple/tool/ 200 '{"versions":["1.1.0"]}'; follow --pr 8 --artifact pypi:tool
line "an index without the version is MISSING" "RESULT=MISSING"
has "and the version is named" "^ARTIFACT=pypi:tool MISSING .*1.2.0 is not in the index"
reset; released; http_ok "https://ghcr.io/token?scope=repository:acme/tool:pull" 403; follow --pr 8 --artifact ghcr:acme/tool
has "a private image is not public" "^ARTIFACT=ghcr:acme/tool MISSING .*private or absent"
reset; released; http_ok https://registry.npmjs.org/tool/1.2.0 503; follow --pr 8 --artifact npm:tool
line "a registry outage is UNREADABLE, not MISSING" "RESULT=UNREADABLE"
reset; released; http_ok https://registry.npmjs.org/tool/1.2.0; echo 'https://registry.npmjs.org/tool/1.2.0|404|' >"$STUB_STATE/http.once"; LIMIT=30; follow --pr 8 --artifact npm:tool; LIMIT=0
line "a registry that lags is polled" "RESULT=SHIPPED"
reset; released
run_json in_progress "" "Publish" release >"$T/publishing"
cp "$STUB_STATE/runs-$STUB_REL_SHA.json" "$STUB_STATE/runs-$STUB_REL_SHA.1.json"
cp "$STUB_STATE/runs-$STUB_REL_SHA.json" "$STUB_STATE/runs-$STUB_REL_SHA.2.json"
cp "$T/publishing" "$STUB_STATE/runs-$STUB_REL_SHA.json"
follow --pr 8 --artifact npm:tool
line "an absent artifact while a publish run goes on is STILL_RUNNING" "RESULT=STILL_RUNNING"

tofu=https://registry.opentofu.org/v1/providers/acme/tool
listed='{"versions":[{"version":"1.2.0","platforms":[{"os":"linux","arch":"amd64"},{"os":"darwin","arch":"arm64"}]}]}'
reset; released; http_ok "$tofu/versions" 200 "$listed"
http_ok "$tofu/1.2.0/download/linux/amd64"
follow --pr 8 --artifact tofu:acme/tool
line "a listed provider with a platform 404 is MISSING" "RESULT=MISSING"
has "the lagging platform is named" "^ARTIFACT=tofu:acme/tool MISSING .*no download for: darwin/arm64"
http_ok "$tofu/1.2.0/download/darwin/arm64"; follow --pr 8 --artifact tofu:acme/tool
has "every platform served" "^ARTIFACT=tofu:acme/tool FOUND .*2 platforms"
edit releases '.[0].assets=[{"name":"terraform-provider-tool_1.2.0_windows_amd64.zip"}]'; follow --pr 8 --artifact tofu:acme/tool
has "a released platform the registry does not list is missing" "no download for: windows/amd64"
reset; released; http_ok "$tofu/versions" 200 '{"versions":[{"version":"1.1.0","platforms":[]}]}'; follow --pr 8 --artifact tofu:acme/tool
has "an unlisted version is missing" "1.2.0 is not in the version list"

reset; released
edit releases '[.[0] | .tag_name="tool-v1.2.0" , (.tag_name="other-v3.0.0")]'
http_ok https://registry.npmjs.org/@acme%2Ftool/1.2.0; follow --pr 8 --artifact npm:@acme/tool
line "with several releases the component picks the version" "RESULT=SHIPPED"
follow --pr 8 --artifact npm:third
has "no match is an error" "^REASON=version_ambiguous"
http_ok https://registry.npmjs.org/third/9.0.0; follow --pr 8 --artifact npm:third@9.0.0
line "@VERSION settles it" "RESULT=SHIPPED"

echo "=== unreadable and usage ==="
reset; export STUB_GH_DOWN=1; follow --pr 7
line "GitHub down is UNREADABLE" "RESULT=UNREADABLE"
rc "exit 1" 1
reset
for args in "" "--pr x" "--pr 7 --artifact cargo:x" "--pr 7 --artifact npm:a/b" "--pr 7 --nope" "--pr 7 --workflow (" "--pr"; do
  # shellcheck disable=SC2086
  follow $args; rc "usage error: '$args'" 2
done
unlogged "a usage error calls nothing" .

echo "=== external-pr-merge-guard ==="
if [ -f "$GUARD" ]; then
  guard() { jq -n --arg c "$1" --arg d "$T" '{tool_name: "Bash", tool_input: {command: $c}, cwd: $d}' | bash "$GUARD" 2>&1; }
  reset
  OUT=$(guard "gh pr merge 5 -R o/r --squash"); has "control: the guard denies a stranger's PR" '"permissionDecision":"deny"'
  OUT=$(guard "$next"); hasnt "the printed NEXT command passes the guard" 'deny'
else
  echo "  skip: hooks-plugin is not in this checkout"
fi

echo "=== skill ==="
OUT=$(cat "$SKILL_DIR/SKILL.md")
has "SKILL.md grants the script" '^allowed-tools: .*Bash\(bash \$\{CLAUDE_SKILL_DIR\}/scripts/release-follow.sh \*\)'
has "SKILL.md links the reference" '\]\(references/release-follow\.md\)'
OUT=$(sed -n 's/^description: //p' "$SKILL_DIR/SKILL.md")
has "description: merge the release" 'merge the release'
has "description: ship this version" 'ship this version'
for r in RELEASE_PR_READY SHIPPED RELEASED STILL_RUNNING MISSING FAILED REFUSED UNREADABLE; do
  OUT=$(cat "$SKILL_DIR/references/release-follow.md" 2>/dev/null); has "the reference explains $r" "\`$r\`"
done

echo
echo "PASS=$pass FAIL=$fail"
[ "$fail" -eq 0 ]
