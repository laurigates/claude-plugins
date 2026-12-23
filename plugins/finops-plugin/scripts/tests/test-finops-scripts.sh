#!/usr/bin/env bash
# Runs the finops report scripts against a stub `gh` that behaves like the real
# one where it matters: `--jq` takes one filter and no jq options, and an HTTP
# error prints the response body on stdout with exit 1. No network.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skills="$here/../../skills"
tmp="$(mktemp -d)"
if [ -z "$tmp" ] || [ ! -d "$tmp" ]; then echo "mktemp failed" >&2; exit 1; fi
trap 'rm -rf "$tmp"' EXIT

mkdir -p "$tmp/bin" "$tmp/checkout/.github/workflows"
cat > "$tmp/bin/gh" <<'STUB'
#!/usr/bin/env bash
set -euo pipefail
sub="$1"; shift
[ "$sub" = api ] || { sub="$sub $1"; shift; }
filter=.; url=""
while [ $# -gt 0 ]; do
  case "$1" in
    --jq) filter="$2"; shift 2 ;;
    --json | --limit | --repo) shift 2 ;;
    --paginate) shift ;;
    -*) echo "unknown flag: $1" >&2; exit 1 ;;
    *) [ -z "$url" ] || { echo "accepts 1 arg(s), received 2" >&2; exit 1; }; url="$1"; shift ;;
  esac
done
url=${url/Own\/Good/own\/good} # GitHub ignores the case of a repo name
now=$(date -u +%Y-%m-%dT%H:%M:%SZ)
fail() { echo '{"message":"Resource not accessible","status":"403"}'; echo "gh: HTTP 403" >&2; exit 1; }
runs() { # name conclusion count
  jq -n --arg n "$1" --arg c "$2" --arg t "$now" --argjson k "$3" '[range($k) | {name: $n, conclusion: $c,
    event: "push", run_number: ., html_url: "u", head_sha: "abcdef0123", created_at: $t, updated_at: $t,
    run_started_at: $t, triggering_actor: {type: "User", login: "u"}}]'
}
case "$sub $url" in
  "repo view "*) body='{"nameWithOwner":"own/good","owner":{"login":"own"}}' ;;
  "repo list "*) body='[{"name":"good","nameWithOwner":"own/good"},{"name":"locked","nameWithOwner":"own/locked"},{"name":"bad","nameWithOwner":"own/bad"}]' ;;
  "workflow list "*) body='[{"id":1,"name":"CI","state":"active"}]' ;;
  "api /repos/own/locked/"*) fail ;;
  "api /repos/own/good/actions/cache/usage") body='{"active_caches_count":3,"active_caches_size_in_bytes":2147483648}' ;;
  "api /repos/own/bad/actions/cache/usage") body='{"active_caches_count":0,"active_caches_size_in_bytes":0}' ;;
  "api /repos/own/good/actions/cache/storage-limit") body='{"max_cache_size_gb":20}' ;;
  "api /repos/own/bad/actions/caches"*) body='{"actions_caches":[]}' ;;
  "api /repos/own/good/actions/caches"*) body='{"actions_caches":[
    {"id":1,"key":"node-linux-a","ref":"refs/heads/main","size_in_bytes":1048576,"last_accessed_at":"2020-01-01T00:00:00Z"},
    {"id":2,"key":"node-linux-b","ref":"refs/pull/12/merge","size_in_bytes":2097152,"last_accessed_at":"2999-01-01T00:00:00Z"}]}' ;;
  "api /repos/own/good/actions/runs"*) body=$(jq -n --argjson a "$(runs CI success 40)" --argjson b "$(runs CI failure 10)" '{total_count: 156, workflow_runs: ($a + $b)}') ;;
  "api /repos/own/bad/actions/runs"*) body=$(jq -n --argjson a "$(runs CI failure 4)" '{total_count: 4, workflow_runs: $a}') ;;
  "api /users/own") body='{"type":"User"}' ;;
  "api /users/own/settings/billing/usage"*) body='{"usageItems":[{"product":"actions","unitType":"Minutes","quantity":100,"grossAmount":0.6,"netAmount":0}]}' ;;
  "api /orgs/big/actions/cache/usage") body='{"total_active_caches_count":5,"total_active_caches_size_in_bytes":3145728}' ;;
  "api /orgs/big/actions/cache/usage-by-repository"*) body='{"repository_cache_usages":[{"full_name":"big/a","active_caches_size_in_bytes":1048576,"active_caches_count":1},{"full_name":"big/b","active_caches_size_in_bytes":2097152,"active_caches_count":4}]}' ;;
  "api /orgs/"*) fail ;;
  *) echo "stub: unhandled $sub $url" >&2; exit 1 ;;
esac
jq -r "$filter" <<<"$body"
STUB
chmod +x "$tmp/bin/gh"
export PATH="$tmp/bin:$PATH"

fails=0
out=""
run() { # label script args...
  local label="$1" script="$2" rc=0
  shift 2
  out=$(cd "$tmp/checkout" && bash "$skills/$script" "$@" 2>&1) || rc=$?
  if [ "$rc" -eq 0 ]; then echo "PASS $label exits 0"; else echo "FAIL $label exits $rc: $out"; fails=$((fails + 1)); fi
}
has() { if grep -qE -- "$2" <<<"$out"; then echo "PASS $1"; else echo "FAIL $1: no /$2/ in: $out"; fails=$((fails + 1)); fi; }
hasnt() { if grep -qE -- "$2" <<<"$out"; then echo "FAIL $1: found /$2/ in: $out"; fails=$((fails + 1)); else echo "PASS $1"; fi; }

run "caches" finops-caches/scripts/cache-analysis.sh own/good
has "caches: limit is read, not assumed" '10% of 20GB limit'
has "caches: PR ref is reduced to its number" '^  PR 12: 1 caches, 2MB'
has "caches: stale uses last access" '^  1 stale caches, 1MB'
run "caches on an empty repo" finops-caches/scripts/cache-analysis.sh own/bad
has "caches: empty list sums to 0" '^  0 stale caches, 0MB'
run "caches org" finops-caches/scripts/cache-analysis.sh org:big
has "caches org: largest first" 'big/b: 4 caches, 2MB'

run "compare" finops-compare/scripts/compare-repos.sh own
has "compare: total and sample are separate" '^good +156 +50 +40 +10 +0%'
has "compare: unreadable repo is named" 'locked \(cache\)'
hasnt "compare: error body does not leak" 'not accessible|syntax error'
has "compare: cache total" 'Total cache usage: 2048MB across 3 repos'
first=$(awk '/=== Failure Rates/ { f = 1 } f && /%$/ { print $1; exit }' <<<"$out")
if [ "$first" = bad ]; then echo "PASS compare: failure rates are sorted"; else echo "FAIL compare: failure rates start with '$first'"; fails=$((fails + 1)); fi

run "overview" finops-overview/scripts/billing-summary.sh own own/good
# shellcheck disable=SC2016
has "overview: personal account billing" 'This month: 100 minutes  net \$0  gross \$0.6'
hasnt "overview: error body does not leak" 'not accessible'

run "workflows" finops-workflows/scripts/workflow-runs.sh own/good
has "workflows: rate comes from the sample's span" 'CI: 50 of the newest 100 runs \(~50/day\)'
run "workflows org" finops-workflows/scripts/workflow-runs-org.sh own
has "workflows org: unreadable repo does not abort" 'Total runs: 54'

cat > "$tmp/checkout/.github/workflows/bare.yml" <<'Y'
on:
  push:
  pull_request:
# concurrency: none
jobs: {}
Y
cat > "$tmp/checkout/.github/workflows/list.yaml" <<'Y'
on: [push]
concurrency:
  group: x
jobs:
  a:
    if: github.actor != 'x[bot]'
Y
cat > "$tmp/checkout/.github/workflows/ok.yml" <<'Y'
on:
  pull_request:
    paths: ['src/**']
concurrency:
  group: x
  cancel-in-progress: true
jobs:
  a:
    if: github.event.sender.type != 'Bot'
Y
run "waste" finops-waste/scripts/waste-analysis.sh
has "waste: bare workflow" 'bare.yml: missing-concurrency no-path-filter no-bot-filter no-cancel-in-progress'
has "waste: inline trigger list" 'list.yaml: no-path-filter *$'
has "waste: complete workflow" 'ok.yml: OK'
run "waste on another repo" finops-waste/scripts/waste-analysis.sh own/bad
has "waste: files of another checkout are not reported" 'skipped: own/bad is not the current checkout'

run "waste, repo given in another case" finops-waste/scripts/waste-analysis.sh Own/Good
has "waste: the repo name is compared without case" 'ok.yml: OK'

# macOS ships bash 3.2, where ${var,,} is a "bad substitution" that ends the script.
if grep -nE '\$\{[A-Za-z_][A-Za-z0-9_]*(,,?|\^\^?)\}' "$skills"/*/scripts/*.sh; then
  echo "FAIL: bash 4 case conversion in a finops script" >&2; fails=$((fails + 1))
else
  echo "PASS: no bash 4 case conversion"
fi

[ "$fails" -eq 0 ] || { echo "$fails check(s) failed"; exit 1; }
echo "All checks passed"
