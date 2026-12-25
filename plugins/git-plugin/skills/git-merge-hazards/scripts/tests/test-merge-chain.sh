#!/usr/bin/env bash
# test-merge-chain.sh — behaviour test for scripts/merge-chain.sh.
#
# Runs the real script against a stub `gh` on PATH that keeps per-PR state in
# JSON files, so every STATUS the script can emit is driven end to end:
# MERGED, SKIPPED (merged, closed, draft, stranger, release-please, Renovate),
# CONFLICT (update-branch and DIRTY), CI_RED (failed check, timeout, UNSTABLE),
# GUARD_LATE_COMMIT, DENIED (merge 403, BLOCKED) and the fail-closed ERROR.
#
# The §6 guard reads the commit list through `gh api graphql` (the parent count
# decides what a merge commit is), and the merge method comes from a stub
# standing in for pr-merge-method.py (MERGE_CHAIN_METHOD_CMD).
#
# Regressions pinned here:
#   - the merge is pinned with the FULL 40-character head SHA. GitHub rejects a
#     short one ("Could not coerce value to GitObjectID"); the stub does the
#     same, and a control proves the stub enforces it.
#   - a failed commit-list read stops the PR instead of reading as "no late
#     commits" (the first version of the §6 guard silently did nothing).
#   - a stopping status ends the chain: no later PR is updated or merged.
#   - a single-parent commit whose subject starts with "Merge" is not exempt
#     from the guard, and neither is a two-parent merge committed by anyone but
#     GitHub (noreply@github.com): a conflict agent's merge of main is new code.
#   - a head that moves after CI settled stops the PR (head_moved).
#   - an unevaluable check rollup is ERROR, not "no failed checks".
#   - a CANCELLED run superseded by a newer run of the same check is not a
#     failure; a CANCELLED run that is the latest still is (PR #104 shape).
#   - CI is settled only after two agreeing reads, and an empty rollup only
#     after MC_MIN_EMPTY_POLLS reads; UNSTABLE is CI_RED; a draft is skipped.
#   - a --review-ts more than 60 s in the future is a usage error (#3400).
#   - a PR GitHub auto-merges during the CI wait is MERGED, not SKIPPED/WARN;
#     one merged during the wait without auto-merge stays SKIPPED (#3401).
#   - after update-branch reports an update, reads that still show the
#     pre-update head are not judged: that head's failed run does not stop the
#     PR, and a head that never moves is ERROR head_not_updated (#3421).
#   - a completed CheckRun passes only on SUCCESS, NEUTRAL or SKIPPED: a null
#     or unknown conclusion is CI_RED, not green (#3771).
#   - in a fork, a PR whose base branch is the head of an open PR against the
#     parent is SKIPPED (merging it would push into that PR), and a failed
#     lookup is ERROR; a same-repo stacked base is not checked (#3445).
#   - a failed check whose job ran zero steps is REFUSED, not CI_RED; a job that
#     cannot be read is red; --rerun-refused re-runs only such jobs (#4113).
#   - --advisory-check ignores a red or pending check by exact name, never a
#     required one, and never when that cannot be determined (#4234).
#     A red run of another check, hidden by a newer green run of it, still stops
#     UNSTABLE; an ignored pending check alone does not end the CI wait.
#   - --no-update-branch still updates a branch GitHub calls BEHIND (#4234).
#   - the merge guard knows every flag this script accepts.
#
# Needs bash and jq.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHAIN="${SCRIPT_DIR}/../merge-chain.sh"
SKILL_DIR="${SCRIPT_DIR}/../.."
REPO_ROOT="$(cd "${SKILL_DIR}/../../../.." && pwd)"
VALIDATOR="${REPO_ROOT}/scripts/check-structured-output-contract.sh"

if ! command -v jq >/dev/null 2>&1; then
  echo "SKIP: jq not installed"
  exit 0
fi

pass=0
fail=0
ok() { pass=$((pass + 1)); echo "  ok  $1"; }
bad() { fail=$((fail + 1)); echo "  FAIL $1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | sed 's/^/       /'; }
expect_line() { # expect_line <desc> <output> <exact line>
  if grep -qxF -- "$3" <<<"$2"; then ok "$1"; else bad "$1 (missing line: $3)" "$2"; fi
}
expect_no() { # expect_no <desc> <haystack> <ERE>
  if grep -qE -- "$3" <<<"$2"; then bad "$1 (unexpected match: $3)" "$2"; else ok "$1"; fi
}
expect_has() { # expect_has <desc> <haystack> <ERE>
  if grep -qE -- "$3" <<<"$2"; then ok "$1"; else bad "$1 (no match: $3)" "$2"; fi
}

T=$(mktemp -d) || { echo "mktemp failed" >&2; exit 1; }
if [ -z "$T" ] || [ ! -d "$T" ]; then echo "bad temp dir" >&2; exit 1; fi
T=$(cd -P -- "$T" && pwd -P) || { echo "cannot resolve" >&2; exit 1; }
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/state"

# ---- stub gh ----------------------------------------------------------------
cat >"$T/bin/gh" <<'STUB'
#!/usr/bin/env bash
# Stub gh for test-merge-chain.sh. State: $STUB_STATE/pr-<n>.json.
echo "STUB_GH $*" >>"$STUB_LOG"
f() { echo "$STUB_STATE/pr-$1.json"; }
save() { local tmp; tmp=$(mktemp); jq "$2" "$(f "$1")" >"$tmp" && mv "$tmp" "$(f "$1")"; }
case "$1 $2" in
  "api user")
    [ -n "${STUB_SELF_FAIL:-}" ] && { echo "HTTP 401: Bad credentials" >&2; exit 1; }
    echo "${STUB_SELF:-me}"; exit 0 ;;
  "api repos/"*/pulls\?*)
    # Open PRs in another repo (the fork parent), filtered by ?head=<owner:branch,
    # URI-encoded> against $STUB_STATE/upstream-pulls.json ([{number, head: {label}}]).
    [ -n "${STUB_UPSTREAM_FAIL:-}" ] && { echo "HTTP 502: Bad Gateway" >&2; exit 1; }
    head=$(sed -n 's/.*[?&]head=\([^&]*\).*/\1/p' <<<"$2")
    jq --arg h "$head" '[.[] | select((.head.label | @uri) == $h)]' "$STUB_STATE/upstream-pulls.json" 2>/dev/null || echo '[]'
    exit 0 ;;
  "api repos/"*/actions/jobs/*)
    # One Actions job ($STUB_STATE/job-<id>.json); a missing file is a failed read.
    cat "$STUB_STATE/job-${2##*/}.json" 2>/dev/null || { echo "HTTP 404: Not Found" >&2; exit 1; }
    exit 0 ;;
  "api repos/"*/annotations)
    echo '[{"message": "The job was not started because an Actions budget is preventing further use."}]'
    exit 0 ;;
  "run rerun")
    # $STUB_STATE/rerun-<run>.json: {pr, rollups}, the check rollups that PR
    # serves after the re-run. A missing file is a refused re-run.
    r="$STUB_STATE/rerun-$3.json"
    [ -f "$r" ] || { echo "run $3 cannot be rerun; its workflow file may be broken" >&2; exit 1; }
    save "$(jq -r .pr "$r")" "._rollup_seq = $(jq -c .rollups "$r")"
    exit 0 ;;
  "api repos/"*)
    # The repo itself: default branch and fork parent ($STUB_STATE/repo.json).
    [ -n "${STUB_REPO_FAIL:-}" ] && { echo "HTTP 502: Bad Gateway" >&2; exit 1; }
    cat "$STUB_STATE/repo.json" 2>/dev/null || echo '{"default_branch": "main", "fork": false}'
    exit 0 ;;
  "pr view")
    n="$3"; [ -f "$(f "$n")" ] || { echo "no pull requests found" >&2; exit 1; }
    # _rollup_seq: the check rollup each successive checks read returns; the
    # last one sticks. Only reads that ask for statusCheckRollup consume it.
    fields=""; prev=""
    for a in "$@"; do [ "$prev" = "--json" ] && fields="$a"; prev="$a"; done
    # _head_lag: update-branch reported "updated", but the next N checks reads
    # still return the pre-update head and its rollup; then ._pending applies.
    if [[ "$fields" == *statusCheckRollup* ]]; then
      save "$n" 'if (._head_lag // 0) > 0 then ._head_lag -= 1 elif ._pending then ._pending else . end'
    fi
    if [[ "$fields" == *statusCheckRollup* ]] && [ "$(jq '(._rollup_seq // []) | length' "$(f "$n")")" -gt 0 ]; then
      save "$n" '.statusCheckRollup = ._rollup_seq[0] | ._rollup_seq = ._rollup_seq[1:]'
    fi
    # _merge_on_ci_read: GitHub (auto-merge, or a third party) merges the PR
    # before the first checks read returns.
    if [[ "$fields" == *statusCheckRollup* ]] && [ "$(jq -r '._merge_on_ci_read // false' "$(f "$n")")" = true ]; then
      save "$n" "._merge_on_ci_read = false | .state = \"MERGED\" | .autoMergeRequest = null
        | .mergeCommit = {oid: \"$(printf 'e%039d' "$n")\"}"
    fi
    jq 'with_entries(select(.key | startswith("_") | not))' "$(f "$n")"; exit 0 ;;
  "api graphql")
    # The GraphQL probe ({viewer{login}}) merge-chain.sh runs before any PR.
    # STUB_GRAPHQL_BLOCKED: the cloud proxy's refusal, verbatim in shape (#3757);
    # STUB_GRAPHQL_403: a bare 403 with no proxy wording.
    if [[ "$*" == *viewer* ]]; then
      if [ -n "${STUB_GRAPHQL_BLOCKED:-}" ]; then
        echo "gh: GitHub GraphQL is not available from Claude Code sessions; use the REST API (gh api repos/{owner}/{repo}/...). (HTTP 403)" >&2; exit 1
      fi
      [ -n "${STUB_GRAPHQL_403:-}" ] && { echo "gh: Forbidden (HTTP 403)" >&2; exit 1; }
      echo '{"data":{"viewer":{"login":"me"}}}'; exit 0
    fi
    n=""; for a in "$@"; do case "$a" in number=*) n="${a#number=}" ;; esac; done
    [ -f "$(f "$n")" ] || { echo "GraphQL: Could not resolve to a PullRequest" >&2; exit 1; }
    # The --advisory-check read: which contexts of the head are required.
    # _required: names of the required ones; _required_read: how the read fails.
    if [[ "$*" == *isRequired* ]]; then
      case "$(jq -r '._required_read // "ok"' "$(f "$n")")" in
        fail) echo "HTTP 502: Bad Gateway" >&2; exit 1 ;;
        partial) rq='null'; more=false; oid=.headRefOid ;;
        truncated) rq='false'; more=true; oid=.headRefOid ;;
        other_head) rq='false'; more=false; oid='"0000"' ;;
        absent) echo '{"data": {"repository": {"pullRequest": {"commits": {"nodes": []}}}}}'; exit 0 ;;
        *) rq='((.name // .context) as $c | $req | index($c) != null)'; more=false; oid=.headRefOid ;;
      esac
      jq "(._required // []) as \$req | {data: {repository: {pullRequest: {commits: {nodes: [{commit: {oid: $oid,
          statusCheckRollup: {contexts: {pageInfo: {hasNextPage: $more},
            nodes: [.statusCheckRollup[] | {name, context, isRequired: $rq}]}}}}]}}}}}" "$(f "$n")"
      exit 0
    fi
    if [ "$(jq -r '._fail_commits_read // false' "$(f "$n")")" = true ]; then
      echo "HTTP 502: Bad Gateway" >&2; exit 1
    fi
    # _move_on_guard_read: a merge commit lands between CI settling and this read.
    if [ "$(jq -r '._move_on_guard_read // false' "$(f "$n")")" = true ]; then
      moved=$(printf 'b%039d' "$n")
      save "$n" "._move_on_guard_read = false | .headRefOid = \"$moved\"
        | .commits += [{oid: \"$moved\", committedDate: \"2026-10-27T09:10:00Z\", messageHeadline: \"Merge branch 'main' into \\(.headRefName)\", parents: 2, committer: \"noreply@github.com\"}]"
    fi
    jq '{data: {repository: {pullRequest: {headRefOid,
          commits: {totalCount: ((.commits | length) + (._extra_commits // 0)),
                    nodes: [.commits[] | {commit: {oid, committedDate, messageHeadline,
                      parents: (if .parents == "absent" then null else {totalCount: (.parents // 1)} end),
                      committer: (if .committer == "absent" then null else {email: (.committer // "me@example.com")} end)}}]}}}}}' "$(f "$n")"
    exit 0 ;;
  "pr update-branch")
    n="$3"; beh=$(jq -r '._update // "ok"' "$(f "$n")")
    case "$beh" in
      conflict) echo "X Cannot update PR branch due to conflicts" >&2; exit 1 ;;
      denied) echo "HTTP 403: Resource not accessible by integration" >&2; exit 1 ;;
      # gh's own wording (cli/cli pkg/cmd/pr/update-branch: BehindBy == 0).
      noop) echo "✓ PR branch already up-to-date"; exit 0 ;;
    esac
    cp "$(f "$n")" "$STUB_STATE/.pre-update-$n.json"
    # Each real update makes a new merge commit, so a repeat update (BEHIND
    # again) must not reuse the head it replaces: alternate a… and 9….
    new=$(printf 'a%039d' "$n")
    [ "$new" = "$(jq -r .headRefOid "$(f "$n")")" ] && new=$(printf '9%039d' "$n")
    # _ms_seq: mergeStateStatus after each successive update, then _ms_after.
    save "$n" ".headRefOid = \"$new\"
      | .mergeStateStatus = (if (._ms_seq // []) | length > 0 then ._ms_seq[0] else (._ms_after // \"CLEAN\") end)
      | ._ms_seq = ((._ms_seq // [])[1:])
      | .commits += [{oid: \"$new\", committedDate: \"2026-10-27T09:00:00Z\", messageHeadline: \"Merge branch 'main' into \(.headRefName)\", parents: 2, committer: \"noreply@github.com\"}]"
    if [ "$(jq -r '._late // false' "$(f "$n")")" = true ]; then
      late=$(printf 'c%039d' "$n")
      save "$n" ".headRefOid = \"$late\"
        | .commits += [{oid: \"$late\", committedDate: \"2026-10-27T09:05:00Z\", messageHeadline: \"style: bot auto-fix\"}]"
    fi
    # _head_lag: keep serving the pre-update state (with _stale_rollup as its
    # checks) and park the updated state in ._pending until the lag runs out.
    if [ "$(jq -r '._head_lag // 0' "$(f "$n")")" -gt 0 ]; then
      tmp=$(mktemp)
      jq --slurpfile new "$(f "$n")" '._pending = ($new[0] | del(._head_lag, ._stale_rollup, ._pending))
        | .statusCheckRollup = (._stale_rollup // .statusCheckRollup)' "$STUB_STATE/.pre-update-$n.json" >"$tmp" &&
        mv "$tmp" "$(f "$n")"
    fi
    echo "✓ PR branch updated"; exit 0 ;;
  "pr merge")
    n="$3"; sha=""; prev=""
    for a in "$@"; do [ "$prev" = "--match-head-commit" ] && sha="$a"; prev="$a"; done
    if ! [[ "$sha" =~ ^[0-9a-f]{40}$ ]]; then
      echo "GraphQL: Could not coerce value \"$sha\" to GitObjectID (mergePullRequest.input.expectedHeadOid)" >&2; exit 1
    fi
    if [ "$sha" != "$(jq -r .headRefOid "$(f "$n")")" ]; then
      echo "Head branch was modified. Review and try the merge again." >&2; exit 1
    fi
    case "$(jq -r '._merge // "ok"' "$(f "$n")")" in
      denied) echo "HTTP 403: Resource not accessible by integration" >&2; exit 1 ;;
      queued) exit 0 ;;   # accepted, but the PR stays OPEN (merge queue)
    esac
    save "$n" ".state = \"MERGED\" | .mergeCommit = {oid: \"$(printf 'e%039d' "$n")\"}"
    exit 0 ;;
esac
echo "stub gh: unhandled: $*" >&2
exit 64
STUB
chmod +x "$T/bin/gh"

# Stub for pr-merge-method.py: METHOD= from the PR's _method (default squash).
cat >"$T/bin/method-stub" <<'STUB'
#!/usr/bin/env bash
echo "STUB_METHOD $*" >>"$STUB_LOG"
n=""; prev=""
for a in "$@"; do [ "$prev" = "--pr" ] && n="$a"; prev="$a"; done
m=$(jq -r '._method // "squash"' "$STUB_STATE/pr-$n.json")
if [ "$m" = fail ]; then
  printf '%s\n' "=== PR MERGE METHOD ===" "STATUS=ERROR" "REASON=fetch_failed: gh api failed" "=== END PR MERGE METHOD ==="
  exit 1
fi
printf '%s\n' "=== PR MERGE METHOD ===" "METHOD=$m" "STATUS=OK" "=== END PR MERGE METHOD ==="
STUB
chmod +x "$T/bin/method-stub"

export PATH="$T/bin:$PATH"
# A cloud session exports CLAUDE_CODE_REMOTE=true; the cases below set it
# themselves, so the run does not depend on where the test runs (#3757).
unset CLAUDE_CODE_REMOTE
export STUB_STATE="$T/state" STUB_LOG="$T/gh.log" STUB_SELF=me
export MERGE_CHAIN_POLL_SECONDS=0
export MERGE_CHAIN_METHOD_CMD="$T/bin/method-stub"

# mkpr <n> [jq-overrides]
mkpr() {
  jq -n --argjson n "$1" --arg oid "$(printf 'f%039d' "$1")" '{
      number: $n, state: "OPEN", isDraft: false,
      author: {login: "me", is_bot: false},
      headRefName: "feat/x-\($n)", headRefOid: $oid, baseRefName: "main",
      mergeStateStatus: "BEHIND",
      statusCheckRollup: [{__typename: "CheckRun", name: "test", status: "COMPLETED", conclusion: "SUCCESS"}],
      commits: [{oid: "f0", committedDate: "2026-10-27T06:00:00Z", messageHeadline: "feat: work"}],
      mergeCommit: null, autoMergeRequest: null
    }' | jq "${2:-.}" >"$STUB_STATE/pr-$1.json"
}

TS=2026-10-27T08:00:00Z
run_chain() { # run_chain <prs> [extra args]; sets OUT, RC
  : >"$STUB_LOG"
  local prs="$1"; shift
  OUT=$(bash "$CHAIN" --repo o/r --prs "$prs" --review-ts "$TS" "$@" 2>&1); RC=$?
  LOG=$(cat "$STUB_LOG")
}
summary() { sed -n '/^=== MERGE CHAIN ===$/,/^=== END MERGE CHAIN ===$/p' <<<"$OUT"; }
section() { sed -n "/^=== PR $1 ===\$/,/^=== END PR $1 ===\$/p" <<<"$OUT"; }
validate_summary() { # validate_summary <desc>
  [ -f "$VALIDATOR" ] || { ok "$1 (validator absent, skipped)"; return; }
  local v
  if v=$(summary | bash "$VALIDATOR" --validate - 2>&1); then ok "$1"; else bad "$1" "$v"; fi
}

# ---- 0. the stub is the gh in use, and it enforces the full-SHA rule --------
echo "stub"
if [ "$(command -v gh)" = "$T/bin/gh" ] && [ -x "$T/bin/gh" ]; then ok "gh resolves to the executable stub"; else bad "gh resolves to $(command -v gh)"; fi
mkpr 900 '.mergeStateStatus = "CLEAN"'
ctl=$(gh pr merge 900 -R o/r --squash --match-head-commit f0000000 2>&1); ctl_rc=$?
if [ "$ctl_rc" -ne 0 ] && grep -q 'Could not coerce value' <<<"$ctl"; then ok "control: stub rejects a short SHA like GitHub"; else bad "control: stub accepted a short SHA" "$ctl"; fi

# ---- 1. happy chain: self PR, bot PR, already-merged PR --------------------
echo "MERGED / SKIPPED chain"
mkpr 101
mkpr 102 '.author = {login: "app/some-bot", is_bot: true}'
mkpr 103 '.state = "MERGED"'
run_chain 101,102,103 --fetch-dir "$T/no-such-clone"
expect_line "exit 0 when nothing stopped" "$RC" "0"
expect_line "#101 merged" "$(section 101)" "STATUS=MERGED"
expect_line "#101 reports its merge commit" "$(section 101)" "MERGE_COMMIT=e000000000000000000000000000000000000101"
expect_line "#102 (bot author) merged" "$(section 102)" "STATUS=MERGED"
expect_line "#103 already merged is skipped" "$(section 103)" "STATUS=SKIPPED"
expect_has "merge pinned to the FULL 40-char updated head" "$LOG" "^STUB_GH pr merge 101 -R o/r --squash --delete-branch --match-head-commit a000000000000000000000000000000000000101$"
expect_no "no merge call for the already-merged PR" "$LOG" "pr merge 103"
expect_line "summary STATUS=WARN for a skip" "$(summary)" "STATUS=WARN"
expect_line "summary MERGED list" "$(summary)" "MERGED=101,102"
expect_line "nothing remains" "$(summary)" "REMAINING="
expect_line "a failed fetch is reported, not fatal" "$(section 101)" "FETCH=failed"
validate_summary "WARN summary passes the structured-output validator"

mkpr 104
run_chain 104
expect_line "single clean PR: STATUS=OK" "$(summary)" "STATUS=OK"
expect_no "OK summary has no REASON" "$(summary)" "^REASON="
validate_summary "OK summary passes the structured-output validator"

# The method comes from pr-merge-method.py, asked after update-branch (which
# adds the merge commit that rule 4 squashes); --method overrides it.
mkpr 105 '._method = "rebase"'
run_chain 105
expect_line "#105 merged" "$(section 105)" "STATUS=MERGED"
expect_has "the per-PR METHOD= is the merge flag" "$LOG" "^STUB_GH pr merge 105 -R o/r --rebase --delete-branch --match-head-commit a000000000000000000000000000000000000105$"
expect_line "method asked after update-branch, before the merge" \
  "$(grep -oE 'update-branch 105|STUB_METHOD --repo o/r --pr 105|pr merge 105' <<<"$LOG" | tr '\n' '|')" \
  "update-branch 105|STUB_METHOD --repo o/r --pr 105|pr merge 105|"
mkpr 106 '._method = "rebase"'
run_chain 106 --method merge
expect_has "--method overrides the per-PR method" "$LOG" "^STUB_GH pr merge 106 -R o/r --merge "
expect_no "--method skips pr-merge-method.py" "$LOG" "STUB_METHOD"
if [ -x "$SKILL_DIR/../../scripts/pr-merge-method.py" ]; then ok "default method command plugins/git-plugin/scripts/pr-merge-method.py exists and is executable"; else bad "plugins/git-plugin/scripts/pr-merge-method.py missing or not executable"; fi

# ---- 2. SKIPPED: stranger, release-please, Renovate, closed ----------------
echo "SKIPPED"
mkpr 111 '.author = {login: "stranger", is_bot: false}'
mkpr 112 '.author = {login: "app/example-release-please", is_bot: true} | .headRefName = "release-please--branches--main"'
mkpr 113 '.author = {login: "app/renovate", is_bot: true} | .headRefName = "renovate/foo-1.x"'
mkpr 114 '.state = "CLOSED"'
mkpr 115
run_chain 111,112,113,114,115
expect_has "stranger skipped as non_self_author" "$(section 111)" "^REASON=non_self_author: author 'stranger'"
expect_has "release-please skipped" "$(section 112)" "^REASON=release_please:"
expect_has "release-please skip names its merge flow" "$(section 112)" "^REASON=release_please: .*git-plugin:release-please-pr-workflow"
expect_has "renovate skipped" "$(section 113)" "^REASON=renovate:"
expect_has "closed skipped" "$(section 114)" "^REASON=closed:"
expect_no "a skipped PR is never updated or merged" "$LOG" "pr (update-branch|merge) 11[1-4] "
expect_line "the chain continues past skips" "$(section 115)" "STATUS=MERGED"
expect_line "summary lists skips" "$(summary)" "SKIPPED=111,112,113,114"
expect_line "four skip rows" "$(summary)" "ISSUE_COUNT=4"
validate_summary "multi-skip summary passes the validator"

# ---- 2b. --include-bot-deps (#4113) ------------------------------------------
echo "--include-bot-deps"
REN='.author = {login: "app/renovate", is_bot: true} | .headRefName = "renovate/dep-\(.number)"'
RED_CHECK='.statusCheckRollup = [{__typename: "CheckRun", name: "test", status: "COMPLETED", conclusion: "FAILURE"}]'
mkpr 1301 "$REN"
mkpr 1302 "$REN | $RED_CHECK"
mkpr 1303 "$REN | ._update = \"conflict\""
mkpr 1304 "$REN | .commits += [{oid: \"f1\", committedDate: \"2026-10-27T09:00:00Z\", messageHeadline: \"chore(deps): newer version\"}]"
mkpr 1305 "$RED_CHECK | .author = {login: \"app/dependabot\", is_bot: true} | .headRefName = \"dependabot/npm/x\""
mkpr 1306 '.author = {login: "stranger", is_bot: false} | .headRefName = "renovate/lookalike"'
mkpr 1307 '.author = {login: "app/example-release-please", is_bot: true} | .headRefName = "release-please--branches--main"'
mkpr 1308 "$REN"
run_chain 1301,1302,1303,1304,1305,1306,1307,1308 --include-bot-deps
expect_line "renovate PR merged with the flag" "$(section 1301)" "STATUS=MERGED"
expect_has "its merge is pinned to the updated head" "$LOG" "^STUB_GH pr merge 1301 -R o/r --squash --delete-branch --match-head-commit a[0-9]{35}1301$"
expect_line "red renovate PR reported" "$(section 1302)" "STATUS=CI_RED"
expect_line "conflicting renovate PR reported" "$(section 1303)" "STATUS=CONFLICT"
expect_line "a post-review renovate commit is still refused" "$(section 1304)" "STATUS=GUARD_LATE_COMMIT"
expect_line "red dependabot PR reported" "$(section 1305)" "STATUS=CI_RED"
expect_has "a stranger's renovate/ branch is still skipped" "$(section 1306)" "^REASON=non_self_author:"
expect_has "release-please is still skipped" "$(section 1307)" "^REASON=release_please:"
expect_line "the chain reaches the last PR" "$(section 1308)" "STATUS=MERGED"
expect_no "no refused PR is merged" "$LOG" "pr merge 130[2-7] "
expect_line "summary merged" "$(summary)" "MERGED=1301,1308"
expect_line "summary left open" "$(summary)" "LEFT_OPEN=1302,1303,1304,1305"
expect_line "nothing stopped" "$(summary)" "STOPPED_AT="
expect_line "left-open PRs roll up to WARN" "$(summary)" "STATUS=WARN"
expect_line "exit 0" "$RC" "0"
validate_summary "left-open summary passes the validator"
# An ordinary PR that goes red still stops the chain, flag or not, and so does a
# dependency PR the caller may not merge.
mkpr 1311 "$RED_CHECK"
mkpr 1312 "$REN"
run_chain 1311,1312 --include-bot-deps
expect_line "an ordinary red PR still stops the chain" "$(summary)" "STOPPED_AT=1311"
expect_line "the renovate PR after it remains" "$(summary)" "REMAINING=1311,1312"
# A PR stacked on a left-open branch would merge into that branch.
mkpr 1321 "$REN | $RED_CHECK"
mkpr 1322 '.baseRefName = "renovate/dep-1321" | .headRefName = "feat/on-dep"'
mkpr 1323 '.baseRefName = "feat/on-dep"'
mkpr 1324
run_chain 1321,1322,1323,1324 --include-bot-deps
expect_has "a PR based on a left-open branch is skipped" "$(section 1322)" "^REASON=base_left_open:"
expect_has "so is one stacked on that PR" "$(section 1323)" "^REASON=base_left_open:"
expect_no "neither is updated or merged" "$LOG" "pr (update-branch|merge) 132[23] "
expect_line "an unrelated PR after them still merges" "$(section 1324)" "STATUS=MERGED"
mkpr 1313 "$REN | ._ms_after = \"BLOCKED\""
mkpr 1314 "$REN"
run_chain 1313,1314 --include-bot-deps
expect_line "a denied renovate PR stops the chain" "$(summary)" "STOPPED_AT=1313"
mkpr 1315 "$RED_CHECK | .author = {login: \"app/dependabot\", is_bot: true} | .headRefName = \"dependabot/npm/x\""
mkpr 1316
run_chain 1315,1316
expect_line "without the flag a red dependabot PR stops the chain" "$(summary)" "STOPPED_AT=1315"
expect_no "without the flag the summary has no LEFT_OPEN" "$(summary)" "^LEFT_OPEN="

mkpr 116 '.isDraft = true'
run_chain 116
expect_has "draft skipped" "$(section 116)" "^REASON=draft:"
expect_no "a draft is never updated or merged" "$LOG" "pr (update-branch|merge) 116"

# A PR with auto-merge enabled merges itself once update-branch's CI goes
# green, before this script's merge step. That is the intended outcome, not a
# skip: MERGED, out of the WARN rollup, and the reason says the §6 guard did not
# run (#3401). Without auto-merge, a merge during the wait stays SKIPPED/WARN.
mkpr 117 '.autoMergeRequest = {enabledAt: "2026-10-27T07:00:00Z", mergeMethod: "SQUASH"} | ._merge_on_ci_read = true'
mkpr 118
run_chain 117,118 --fetch-dir "$T/no-such-clone"
expect_line "auto-merged during the CI wait -> MERGED" "$(section 117)" "STATUS=MERGED"
expect_has "REASON says auto-merge and that the guard did not run" "$(section 117)" "^REASON=auto-merge: .*§6 guard not applied"
expect_line "the auto-merge commit is reported" "$(section 117)" "MERGE_COMMIT=e000000000000000000000000000000000000117"
expect_line "the clone is fetched after an auto-merge too" "$(section 117)" "FETCH=failed"
expect_no "no merge call for an auto-merged PR" "$LOG" "pr merge 117"
expect_line "the chain continues past an auto-merge" "$(section 118)" "STATUS=MERGED"
expect_line "auto-merge is in the MERGED list" "$(summary)" "MERGED=117,118"
expect_line "auto-merge alone keeps the chain OK" "$(summary)" "STATUS=OK"
validate_summary "auto-merge summary passes the validator"
mkpr 119 '._merge_on_ci_read = true'
run_chain 119
expect_line "merged during the wait without auto-merge -> SKIPPED" "$(section 119)" "STATUS=SKIPPED"
expect_has "REASON=already_merged" "$(section 119)" "^REASON=already_merged: merged while waiting for CI"
expect_line "a third-party merge still rolls up to WARN" "$(summary)" "STATUS=WARN"

# A fork PR whose base branch is also the head of an open PR against the fork's
# parent: merging it pushes its commits into that upstream PR (#3445,
# laurigates/dust#2 into bootandy/dust#645). Skipped, never merged unattended.
echo '{"default_branch": "main", "fork": true, "parent": {"full_name": "up/stream"}}' >"$STUB_STATE/repo.json"
echo '[{"number": 645, "head": {"label": "o:feat/shared"}}]' >"$STUB_STATE/upstream-pulls.json"
mkpr 120 '.baseRefName = "feat/shared"'
mkpr 121 '.baseRefName = "feat/other"'
mkpr 122
run_chain 120,121,122
expect_line "base is an open upstream PR's head -> SKIPPED" "$(section 120)" "STATUS=SKIPPED"
expect_has "REASON names the upstream PR the merge would update" "$(section 120)" "^REASON=base_is_upstream_pr_head: .*feat/shared.*up/stream#645"
expect_no "the PR feeding an upstream PR is never updated or merged" "$LOG" "pr (update-branch|merge) 120"
expect_has "the upstream lookup asks for owner:base, URI-encoded" "$LOG" "api repos/up/stream/pulls\\?.*head=o%3Afeat%2Fshared"
expect_line "a non-default base no upstream PR uses merges" "$(section 121)" "STATUS=MERGED"
expect_line "a default-branch base merges" "$(section 122)" "STATUS=MERGED"
expect_no "no upstream lookup for a default-branch base" "$LOG" "head=o%3Amain"
expect_line "repository metadata is read once per run" "$(grep -c 'api repos/o/r$' <<<"$LOG")" "1"
expect_line "the skip rolls up to WARN" "$(summary)" "STATUS=WARN"
mkpr 123 '.baseRefName = "feat/shared"'
export STUB_UPSTREAM_FAIL=1; run_chain 123; unset STUB_UPSTREAM_FAIL
expect_line "unreadable upstream PR list -> ERROR, not clean" "$(section 123)" "STATUS=ERROR"
expect_has "REASON=read_failed for the upstream lookup" "$(section 123)" "^REASON=read_failed: .*up/stream"
expect_no "no merge after a failed upstream lookup" "$LOG" "pr merge"
# Not a fork: a non-default base is an ordinary same-repo stack.
echo '{"default_branch": "main", "fork": false}' >"$STUB_STATE/repo.json"
mkpr 124 '.baseRefName = "feat/shared"'
run_chain 124
expect_line "same-repo stacked base merges" "$(section 124)" "STATUS=MERGED"
expect_no "no upstream lookup outside a fork" "$LOG" "/pulls\\?"
mkpr 125
export STUB_REPO_FAIL=1; run_chain 125; unset STUB_REPO_FAIL
expect_line "unreadable repository metadata -> ERROR" "$(section 125)" "STATUS=ERROR"
expect_no "no merge without the repository's default branch" "$LOG" "pr merge"
rm -f "$STUB_STATE/repo.json" "$STUB_STATE/upstream-pulls.json"

# ---- 3. CONFLICT ------------------------------------------------------------
echo "CONFLICT"
mkpr 201 '._update = "conflict"'
mkpr 202
run_chain 201,202
expect_line "update-branch conflict -> CONFLICT" "$(section 201)" "STATUS=CONFLICT"
expect_line "exit 1 when the chain stops" "$RC" "1"
expect_no "the next PR is not touched" "$LOG" "202"
expect_line "REMAINING starts at the stopped PR" "$(summary)" "REMAINING=201,202"
expect_line "STOPPED_AT names it" "$(summary)" "STOPPED_AT=201"
expect_has "summary REASON names the conflict" "$(summary)" "^REASON=CONFLICT: #201 update_branch_conflict"
validate_summary "ERROR summary passes the validator"

# A skip before the stop: the summary REASON must name the stop, not the skip.
mkpr 204 '.author = {login: "stranger", is_bot: false}'
mkpr 205 '._update = "conflict"'
run_chain 204,205
expect_has "summary REASON names the stopping PR, not the earlier skip" "$(summary)" "^REASON=CONFLICT: #205 update_branch_conflict.* \\(\\+1 more\\)$"
expect_line "skip and stop both counted" "$(summary)" "ISSUE_COUNT=2"

mkpr 203 '._update = "noop" | .mergeStateStatus = "DIRTY"'
run_chain 203
expect_has "DIRTY mergeStateStatus -> CONFLICT" "$(section 203)" "^STATUS=CONFLICT$"
expect_no "no merge on DIRTY" "$LOG" "pr merge"

# ---- 4. CI_RED --------------------------------------------------------------
echo "CI_RED"
mkpr 301 '.statusCheckRollup = [{__typename: "CheckRun", name: "lint", status: "COMPLETED", conclusion: "FAILURE"},
                                {__typename: "StatusContext", context: "ci/legacy", state: "SUCCESS"}]'
mkpr 302
run_chain 301,302
expect_line "failed check -> CI_RED" "$(section 301)" "STATUS=CI_RED"
expect_has "REASON names the failed check" "$(section 301)" "^REASON=check_failed: lint$"
expect_no "no merge, next PR untouched" "$LOG" "pr merge|302"
expect_line "HEAD_SHA is the post-update head whose checks failed" "$(section 301)" "HEAD_SHA=a000000000000000000000000000000000000301"

mkpr 303 '.statusCheckRollup = [{__typename: "CheckRun", name: "slow", status: "IN_PROGRESS", conclusion: null}]'
run_chain 303 --timeout 0
expect_has "pending forever -> CI_RED ci_timeout" "$(section 303)" "^REASON=ci_timeout:"

mkpr 304 '.statusCheckRollup = [{__typename: "StatusContext", context: "ci/legacy", state: "ERROR"}]'
run_chain 304
expect_has "failed StatusContext -> CI_RED" "$(section 304)" "^REASON=check_failed: ci/legacy$"

mkpr 305 '.statusCheckRollup = ["not-a-check"]'
run_chain 305 --timeout 0
expect_line "unevaluable check rollup -> ERROR" "$(section 305)" "STATUS=ERROR"
expect_has "REASON says the checks could not be read" "$(section 305)" "^REASON=read_failed: could not evaluate"
# Only the failed-check read breaks here (join() cannot join an object), so the
# pending read says "nothing pending"; without a fallback the PR would merge.
mkpr 308 '.statusCheckRollup = [{__typename: "CheckRun", name: {bad: 1}, status: "COMPLETED", conclusion: "FAILURE"}]'
run_chain 308
expect_line "unevaluable failed-check read -> ERROR" "$(section 308)" "REASON=read_failed: could not evaluate failed status checks"
expect_no "no merge over an unread failed check" "$LOG" "pr merge"

mkpr 309 '._ms_after = "UNSTABLE"'
run_chain 309
expect_line "UNSTABLE -> CI_RED" "$(section 309)" "STATUS=CI_RED"
expect_has "REASON=unstable" "$(section 309)" "^REASON=unstable:"
expect_no "no merge over UNSTABLE" "$LOG" "pr merge"

# CI is settled only when two consecutive reads agree: here the first read is
# all green and the second shows a check that registered late and failed.
mkpr 310 '._rollup_seq = [[{__typename: "CheckRun", name: "test", status: "COMPLETED", conclusion: "SUCCESS"}],
                          [{__typename: "CheckRun", name: "test", status: "COMPLETED", conclusion: "SUCCESS"},
                           {__typename: "CheckRun", name: "late", status: "COMPLETED", conclusion: "FAILURE"}]]'
run_chain 310
expect_line "a check that appears on the second read -> CI_RED" "$(section 310)" "STATUS=CI_RED"
expect_has "REASON names the late check" "$(section 310)" "^REASON=check_failed: late$"
expect_no "no merge on one green read" "$LOG" "pr merge"

# Zero checks: wait MC_MIN_EMPTY_POLLS (3) reads before believing the repo has
# no CI, so a check that registers on the third read is still seen.
mkpr 311 '.statusCheckRollup = [] | ._rollup_seq = [[], [],
                          [{__typename: "CheckRun", name: "slow-start", status: "COMPLETED", conclusion: "FAILURE"}]]'
run_chain 311
expect_line "a check registering on read 3 after two empty reads -> CI_RED" "$(section 311)" "STATUS=CI_RED"
expect_no "no merge before the empty-poll wait ends" "$LOG" "pr merge"
mkpr 312 '.statusCheckRollup = []'
run_chain 312
expect_line "no checks at all merges after the wait" "$(section 312)" "STATUS=MERGED"
expect_line "four checks reads: three to trust the empty set, one to agree" \
  "$(grep -c 'pr view 312 .*statusCheckRollup' <<<"$LOG")" "4"

# A check run cancelled by workflow concurrency and superseded by a newer run of
# the same check on the same head is not a failure: GitHub's rollup counts only
# the latest run (laurigates/repos-claude-config #104, 2026-11-02: CANCELLED at
# 19:28:19Z, SUCCESS at 19:28:23Z, mergeStateStatus CLEAN, yet CI_RED here).
mkpr 313 '.statusCheckRollup = [
    {__typename: "CheckRun", workflowName: "Merge Method", name: "merge-method / Classify merge method",
     status: "COMPLETED", conclusion: "CANCELLED", startedAt: "2026-11-02T19:28:19Z"},
    {__typename: "CheckRun", workflowName: "Merge Method", name: "merge-method / Classify merge method",
     status: "COMPLETED", conclusion: "SUCCESS", startedAt: "2026-11-02T19:28:23Z"},
    {__typename: "CheckRun", workflowName: "Rules drift", name: "drift",
     status: "COMPLETED", conclusion: "SUCCESS", startedAt: "2026-11-02T19:28:22Z"},
    {__typename: "CheckRun", workflowName: "Merge Method", name: "merge-method",
     status: "COMPLETED", conclusion: "NEUTRAL", startedAt: "2026-11-02T19:28:29Z"}]'
run_chain 313
expect_line "cancelled run superseded by a newer success -> MERGED" "$(section 313)" "STATUS=MERGED"
# The latest run being the cancelled one still fails (order reversed in the array
# so the test does not depend on rollup order).
mkpr 314 '.statusCheckRollup = [
    {__typename: "CheckRun", workflowName: "Merge Method", name: "merge-method / Classify merge method",
     status: "COMPLETED", conclusion: "CANCELLED", startedAt: "2026-11-02T19:28:23Z"},
    {__typename: "CheckRun", workflowName: "Merge Method", name: "merge-method / Classify merge method",
     status: "COMPLETED", conclusion: "SUCCESS", startedAt: "2026-11-02T19:28:19Z"}]'
run_chain 314
expect_line "latest run cancelled -> CI_RED" "$(section 314)" "STATUS=CI_RED"
expect_has "REASON names the cancelled check" "$(section 314)" "^REASON=check_failed: merge-method / Classify merge method$"
expect_no "no merge over a latest-cancelled run" "$LOG" "pr merge"
# A run cancelled before it started has no startedAt. It must sort as oldest, not
# newest, or it would mask the later success (array order puts it last).
mkpr 315 '.statusCheckRollup = [
    {__typename: "CheckRun", workflowName: "Merge Method", name: "merge-method / Classify merge method",
     status: "COMPLETED", conclusion: "SUCCESS", startedAt: "2026-11-02T19:28:23Z", completedAt: "2026-11-02T19:28:36Z"},
    {__typename: "CheckRun", workflowName: "Merge Method", name: "merge-method / Classify merge method",
     status: "COMPLETED", conclusion: "CANCELLED", startedAt: null, completedAt: "2026-11-02T19:28:20Z"}]'
run_chain 315
expect_line "never-started cancelled run does not mask a success -> MERGED" "$(section 315)" "STATUS=MERGED"
# startedAt has one-second resolution; on a tie completedAt decides, independent
# of array order.
mkpr 316 '.statusCheckRollup = [
    {__typename: "CheckRun", workflowName: "Merge Method", name: "merge-method / Classify merge method",
     status: "COMPLETED", conclusion: "SUCCESS", startedAt: "2026-11-02T19:28:23Z", completedAt: "2026-11-02T19:28:36Z"},
    {__typename: "CheckRun", workflowName: "Merge Method", name: "merge-method / Classify merge method",
     status: "COMPLETED", conclusion: "CANCELLED", startedAt: "2026-11-02T19:28:23Z", completedAt: "2026-11-02T19:28:24Z"}]'
run_chain 316
expect_line "startedAt tie decided by completedAt -> MERGED" "$(section 316)" "STATUS=MERGED"

# A completed CheckRun passes only on SUCCESS, NEUTRAL or SKIPPED (#3771). A
# blocklist read a null conclusion, or a value GitHub adds later, as green.
mkpr 320 '.statusCheckRollup = [{__typename: "CheckRun", name: "nullcheck", status: "COMPLETED", conclusion: null}]'
run_chain 320
expect_line "completed run with a null conclusion -> CI_RED" "$(section 320)" "STATUS=CI_RED"
expect_has "REASON names the null-conclusion check" "$(section 320)" "^REASON=check_failed: nullcheck$"
expect_no "no merge over a null conclusion" "$LOG" "pr merge"
mkpr 321 '.statusCheckRollup = [{__typename: "CheckRun", name: "future", status: "COMPLETED", conclusion: "SOME_FUTURE_VALUE"}]'
run_chain 321
expect_line "completed run with an unknown conclusion -> CI_RED" "$(section 321)" "STATUS=CI_RED"
expect_has "REASON names the unknown-conclusion check" "$(section 321)" "^REASON=check_failed: future$"
expect_no "no merge over an unknown conclusion" "$LOG" "pr merge"
mkpr 322 '.statusCheckRollup = [{__typename: "CheckRun", name: "a", status: "COMPLETED", conclusion: "SUCCESS"},
                                {__typename: "CheckRun", name: "b", status: "COMPLETED", conclusion: "NEUTRAL"},
                                {__typename: "CheckRun", name: "c", status: "COMPLETED", conclusion: "SKIPPED"}]'
run_chain 322
expect_line "control: SUCCESS, NEUTRAL and SKIPPED all pass -> MERGED" "$(section 322)" "STATUS=MERGED"

# update-branch said "updated", but the first checks read still returns the
# pre-update head and that head's failed run (#3421: gitleaks failed on
# 7b8eb86c for a DNS error, passed on the post-update 71093960, and the chain
# stopped CI_RED anyway). Failures count only once the head has moved.
mkpr 317 '._head_lag = 1 | ._stale_rollup = [{__typename: "CheckRun", name: "scan-secrets / gitleaks", status: "COMPLETED", conclusion: "FAILURE"}]'
run_chain 317
expect_line "the pre-update head's failed run does not stop the PR -> MERGED" "$(section 317)" "STATUS=MERGED"
expect_has "merged on the post-update head" "$LOG" "^STUB_GH pr merge 317 -R o/r --squash --delete-branch --match-head-commit a000000000000000000000000000000000000317$"
# A head that never moves after a reported update is not judged on the old
# head's checks either: it fails closed with its own reason.
mkpr 318 '._head_lag = 1000 | ._stale_rollup = [{__typename: "CheckRun", name: "scan-secrets / gitleaks", status: "COMPLETED", conclusion: "FAILURE"}]'
run_chain 318 --timeout 0
expect_line "head never moves after update-branch -> ERROR" "$(section 318)" "STATUS=ERROR"
expect_has "REASON=head_not_updated names the stale head" "$(section 318)" "^REASON=head_not_updated: .*f0000000"
expect_no "no merge while the head is still the pre-update one" "$LOG" "pr merge"
# Control: a no-op update leaves the head where it was, so its failed check
# is judged at once.
mkpr 319 '._update = "noop" | .mergeStateStatus = "CLEAN" | .statusCheckRollup = [{__typename: "CheckRun", name: "lint", status: "COMPLETED", conclusion: "FAILURE"}]'
run_chain 319 --timeout 0
expect_line "no-op update: the unchanged head's failed check -> CI_RED" "$(section 319)" "STATUS=CI_RED"
expect_has "REASON names it" "$(section 319)" "^REASON=check_failed: lint$"

# BEHIND after CI settled: update again, at most MC_MAX_UPDATES (3) times.
mkpr 306 '._ms_seq = ["BEHIND"]'
run_chain 306
expect_line "BEHIND once, then CLEAN -> merged" "$(section 306)" "STATUS=MERGED"
expect_line "two update-branch calls" "$(grep -c 'pr update-branch 306' <<<"$LOG")" "2"
mkpr 307 '._ms_after = "BEHIND"'
run_chain 307
expect_line "always BEHIND -> CI_RED" "$(section 307)" "STATUS=CI_RED"
expect_line "REASON=still_behind after three updates" "$(section 307)" "REASON=still_behind: base moved during CI 3 times"
expect_line "exactly three update-branch calls" "$(grep -c 'pr update-branch 307' <<<"$LOG")" "3"
expect_no "no merge while still behind" "$LOG" "pr merge"

# ---- 5. GUARD_LATE_COMMIT ---------------------------------------------------
echo "GUARD_LATE_COMMIT"
mkpr 401 '._late = true'
run_chain 401
expect_line "bot commit after review -> GUARD_LATE_COMMIT" "$(section 401)" "STATUS=GUARD_LATE_COMMIT"
expect_has "REASON names the late commit" "$(section 401)" "^REASON=late_commits: c0000000 style: bot auto-fix$"
expect_no "no merge when the guard fires" "$LOG" "pr merge"

mkpr 402 '.commits += [{oid: "d1", committedDate: "2026-10-27T07:59:59Z", messageHeadline: "fix: reviewed"}]'
run_chain 402
expect_line "a commit before the review timestamp merges" "$(section 402)" "STATUS=MERGED"

mkpr 403 '.commits += [{oid: "d2", committedDate: "2026-10-27T08:30:00Z", messageHeadline: "Merge the reviewed fix", parents: 1}]'
run_chain 403
expect_line "a single-parent 'Merge…' subject is not exempt" "$(section 403)" "STATUS=GUARD_LATE_COMMIT"
expect_has "REASON names it" "$(section 403)" "^REASON=late_commits: d2 Merge the reviewed fix$"

mkpr 404 '.commits += [{oid: "d3", committedDate: "2026-10-27T08:30:00Z", messageHeadline: "Merge branch main", parents: "absent"}]'
run_chain 404
expect_line "an unreadable parent count is not a merge commit" "$(section 404)" "STATUS=GUARD_LATE_COMMIT"

# A two-parent merge is exempt only when GitHub committed it (update-branch).
# A conflict agent that merges main into the branch commits it itself, and its
# resolution is unreviewed code.
mkpr 407 '.commits += [{oid: "d4", committedDate: "2026-10-27T08:30:00Z", messageHeadline: "Merge branch main into feat/x-407", parents: 2, committer: "agent@example.com"}]'
run_chain 407
expect_line "a late two-parent merge by another committer -> GUARD_LATE_COMMIT" "$(section 407)" "STATUS=GUARD_LATE_COMMIT"
expect_has "REASON names the agent's merge" "$(section 407)" "^REASON=late_commits: d4 Merge branch main into feat/x-407$"
expect_no "no merge over an agent's merge commit" "$LOG" "pr merge"
mkpr 408 '.commits += [{oid: "d5", committedDate: "2026-10-27T08:30:00Z", messageHeadline: "Merge branch main", parents: 2, committer: "absent"}]'
run_chain 408
expect_line "a two-parent merge with no readable committer is not exempt" "$(section 408)" "STATUS=GUARD_LATE_COMMIT"

mkpr 405 '._move_on_guard_read = true'
run_chain 405
expect_line "head moved after CI settled -> GUARD_LATE_COMMIT" "$(section 405)" "STATUS=GUARD_LATE_COMMIT"
expect_line "REASON=head_moved, naming both heads" "$(section 405)" "REASON=head_moved: head changed from a0000000 to b0000000 after CI settled"
expect_line "HEAD_SHA is the moved head" "$(section 405)" "HEAD_SHA=b000000000000000000000000000000000000405"
expect_no "no merge when the head moved" "$LOG" "pr merge"

mkpr 406 '._extra_commits = 1'
run_chain 406
expect_has "commits past the read window -> ERROR" "$(section 406)" "^REASON=commits_truncated:"
expect_no "no merge over unread commits" "$LOG" "pr merge"

# ---- 6. DENIED --------------------------------------------------------------
echo "DENIED"
mkpr 501 '._merge = "denied"'
mkpr 502
run_chain 501,502
expect_line "merge 403 -> DENIED" "$(section 501)" "STATUS=DENIED"
expect_line "exactly one merge attempt, no retry" "$(grep -c 'pr merge 501' <<<"$LOG")" "1"
expect_no "no --admin route" "$LOG" "--admin"
expect_line "chain stops at the denial" "$(summary)" "REMAINING=501,502"

mkpr 503 '._ms_after = "BLOCKED"'
run_chain 503
expect_line "green but BLOCKED -> DENIED" "$(section 503)" "STATUS=DENIED"
expect_has "REASON names branch protection" "$(section 503)" "^REASON=blocked_by_protection:"

# ---- 7. fail closed ---------------------------------------------------------
echo "fail closed"
mkpr 601 '._fail_commits_read = true'
run_chain 601
expect_line "unreadable commit list -> ERROR, not clean" "$(section 601)" "STATUS=ERROR"
expect_no "no merge after a failed guard read" "$LOG" "pr merge"

mkpr 603 '._merge = "queued"'
run_chain 603
expect_line "merge exits 0 but the PR stays OPEN -> ERROR" "$(section 603)" "STATUS=ERROR"
expect_has "REASON=not_merged_after_merge" "$(section 603)" "^REASON=not_merged_after_merge:"

mkpr 604 '._method = "fail"'
run_chain 604
expect_line "unresolvable merge method -> ERROR" "$(section 604)" "STATUS=ERROR"
expect_line "REASON carries the method script's reason" "$(section 604)" "REASON=method_unresolved: fetch_failed: gh api failed"
expect_no "no merge without a method" "$LOG" "pr merge"

mkpr 602
export STUB_SELF_FAIL=1
run_chain 602
unset STUB_SELF_FAIL
expect_has "unknown self -> ERROR before any PR" "$(summary)" "^REASON=ERROR: #602 self_unknown"
expect_no "no PR touched without a self login" "$LOG" "pr (view|update-branch|merge)"

# #3757: in a Claude Code cloud session gh reaches REST only; the proxy refuses
# GraphQL, which gh pr view / update-branch / merge and the §6 guard all use.
# The script probes once before any PR and stops with a pointer to the MCP
# route, instead of reading the first refusal as a per-PR read_failed.
SHEP="$SKILL_DIR/references/merge-shepherd.md"
mkpr 801
mkpr 802
export STUB_GRAPHQL_BLOCKED=1
run_chain 801,802
unset STUB_GRAPHQL_BLOCKED
expect_line "cloud-restricted gh -> exit 1" "$RC" "1"
expect_line "cloud-restricted gh -> STATUS=ERROR" "$(summary)" "STATUS=ERROR"
expect_has "REASON names CLOUD_RESTRICTED and the merge-shepherd subsection" "$(summary)" \
  "^REASON=CLOUD_RESTRICTED: #801 .*references/merge-shepherd\.md#no-gh-cloud-session"
expect_line "every PR remains" "$(summary)" "REMAINING=801,802"
expect_line "the stop is the first PR" "$(summary)" "STOPPED_AT=801"
expect_line "nothing merged" "$(summary)" "MERGED="
expect_has "the probe ran" "$LOG" "^STUB_GH api graphql .*viewer"
expect_no "no PR read, updated or merged under a refused GraphQL" "$LOG" "pr (view|update-branch|merge)"
expect_no "no per-PR section for an unread PR" "$OUT" "^=== PR 80[12] ===$"
validate_summary "cloud-restricted summary passes the validator"

# A bare 403 on the probe is the proxy only in a remote session, as
# session-survey.sh reads it (#3488); locally it is not called cloud-restricted.
export STUB_GRAPHQL_403=1
mkpr 803
CLAUDE_CODE_REMOTE=true run_chain 803
expect_has "remote session + 403 on the probe -> CLOUD_RESTRICTED" "$(summary)" "^REASON=CLOUD_RESTRICTED: #803 "
mkpr 804
run_chain 804
unset STUB_GRAPHQL_403
expect_no "local 403 on the probe is not called cloud-restricted" "$OUT" "CLOUD_RESTRICTED"
expect_line "local 403 on the probe leaves the per-PR paths to decide" "$(section 804)" "STATUS=MERGED"

# Control: a working GraphQL probe runs before the first PR read and changes nothing.
mkpr 805
run_chain 805
expect_line "working probe: the PR merges" "$(section 805)" "STATUS=MERGED"
expect_line "the probe precedes the first PR read" \
  "$(grep -oE 'api graphql -f query=\{viewer|pr view 805' <<<"$LOG" | head -n 2 | tr '\n' '|')" \
  "api graphql -f query={viewer|pr view 805|"
# The pointer resolves: merge-shepherd.md carries the heading the anchor names,
# and that subsection names the MCP route and its gaps.
# shellcheck disable=SC2016 # the backticks are literal markdown, not expansions
if grep -qxF '## No `gh` (cloud session)' "$SHEP"; then ok "merge-shepherd.md has the 'No gh (cloud session)' heading the anchor points at"; else bad "merge-shepherd.md lacks the '## No \`gh\` (cloud session)' heading"; fi
cloud_sec=$(awk '/^## No `gh` \(cloud session\)/{on=1; next} /^## /{on=0} on' "$SHEP")
for want in 'mcp__github__update_pull_request_branch' 'expectedHeadSha' 'mcp__github__enable_pr_auto_merge' \
  'git ls-remote origin refs/heads/main' '§6' 'squash'; do
  if grep -qF -- "$want" <<<"$cloud_sec"; then ok "cloud subsection names $want"; else bad "cloud subsection does not name $want"; fi
done
if grep -qF '#no-gh-cloud-session' "$CHAIN"; then ok "merge-chain.sh carries the anchor"; else bad "merge-chain.sh does not point at #no-gh-cloud-session"; fi

# ---- 7b. REFUSED: a failed check whose job never ran (#4113) ----------------
echo "REFUSED"
# acheck <name> <run> <job> [conclusion] [status]: an Actions CheckRun.
acheck() {
  jq -nc --arg n "$1" --arg u "https://github.com/o/r/actions/runs/$2/job/$3" --arg c "${4:-FAILURE}" --arg s "${5:-COMPLETED}" \
    '{__typename: "CheckRun", workflowName: "CI", name: $n, status: $s, conclusion: (if $c == "null" then null else $c end), detailsUrl: $u}'
}
job() { # job <id> <number of steps>
  jq -n --argjson s "$2" '{status: "completed", conclusion: "failure", steps: [range($s) | {name: "s\(.)"}]}' >"$STUB_STATE/job-$1.json"
}
job 9001 0; job 9002 0; job 9003 4
mkpr 1001 ".statusCheckRollup = [$(acheck build 81 9001), $(acheck lint 81 9002)]"
mkpr 1002
run_chain 1001,1002
expect_line "every failed job has zero steps -> REFUSED, not CI_RED" "$(section 1001)" "STATUS=REFUSED"
expect_has "REASON names the checks" "$(section 1001)" "^REASON=job_never_ran: build, lint "
expect_has "REASON carries the annotation" "$(section 1001)" "budget is preventing further use"
expect_line "it stops the chain: the cause is usually account-wide" "$(summary)" "REMAINING=1001,1002"
expect_no "nothing merged over a refused job" "$LOG" "pr merge"
expect_no "no re-run without --rerun-refused" "$LOG" "run rerun"
validate_summary "REFUSED summary passes the validator"

# --include-bot-deps carries on past a red dependency PR, never past a refused one.
mkpr 1012 "$REN | $RED_CHECK"
mkpr 1013 "$REN | .statusCheckRollup = [$(acheck build 81 9001)]"
mkpr 1014 "$REN"
run_chain 1012,1013,1014 --include-bot-deps
expect_line "a refused dependency PR stops the chain" "$(summary)" "STOPPED_AT=1013"
expect_line "the red one before it did not" "$(summary)" "LEFT_OPEN=1012"
expect_line "REMAINING starts at the refused PR" "$(summary)" "REMAINING=1013,1014"
expect_has "REASON names the stop, not the PR left open" "$(summary)" "^REASON=REFUSED: #1013 "

mkpr 1003 ".statusCheckRollup = [$(acheck build 81 9001), $(acheck unit 82 9003)]"
run_chain 1003 --rerun-refused 1
expect_line "one job that ran and failed makes it CI_RED" "$(section 1003)" "STATUS=CI_RED"
expect_has "REASON names only the real failure as failed" "$(section 1003)" "^REASON=check_failed: unit \\(never ran: build\\)$"
expect_no "a red PR gets no re-run" "$LOG" "run rerun"

mkpr 1004 ".statusCheckRollup = [$(acheck build 81 9999)]"
run_chain 1004
expect_line "an unreadable job is red, not REFUSED" "$(section 1004)" "STATUS=CI_RED"
echo '{"status": "completed"}' >"$STUB_STATE/job-9004.json"
mkpr 1005 ".statusCheckRollup = [$(acheck build 81 9004)]"
run_chain 1005
expect_line "a job without a steps list is red, not REFUSED" "$(section 1005)" "STATUS=CI_RED"
mkpr 1006 '.statusCheckRollup = [{__typename: "StatusContext", context: "ci/legacy", state: "FAILURE", targetUrl: "https://github.com/o/r/actions/runs/81/job/9001"}]'
run_chain 1006
expect_line "a failed status context is red" "$(section 1006)" "STATUS=CI_RED"

# --rerun-refused: two jobs of one run take one `gh run rerun --failed`. The
# first read afterwards still shows the old failed entries; they are not judged.
jq -n --argjson old "[$(acheck build 83 9001), $(acheck lint 83 9002)]" \
  --argjson new "[$(acheck build 83 9101 SUCCESS), $(acheck lint 83 9102 SUCCESS)]" '{pr: 1007, rollups: [$old, $new]}' >"$STUB_STATE/rerun-83.json"
mkpr 1007 ".statusCheckRollup = [$(acheck build 83 9001), $(acheck lint 83 9002)]"
run_chain 1007 --rerun-refused 1
expect_line "re-run, then green -> MERGED" "$(section 1007)" "STATUS=MERGED"
expect_line "the re-run is reported" "$(section 1007)" "RERUNS=1"
expect_line "one re-run call for the two jobs" "$(grep -c '^STUB_GH run rerun 83 -R o/r --failed$' <<<"$LOG")" "1"

job 9201 0
jq -n --argjson new "[$(acheck build 84 9201)]" '{pr: 1008, rollups: [$new]}' >"$STUB_STATE/rerun-84.json"
mkpr 1008 ".statusCheckRollup = [$(acheck build 84 9001)]"
run_chain 1008 --rerun-refused 1
expect_line "refused again after the last re-run -> REFUSED" "$(section 1008)" "STATUS=REFUSED"
expect_line "no more re-runs than asked for" "$(grep -c 'run rerun' <<<"$LOG")" "1"

mkpr 1009 ".statusCheckRollup = [$(acheck build 85 9001)]"
run_chain 1009 --rerun-refused 2
expect_has "a re-run gh refuses -> REFUSED rerun_failed" "$(section 1009)" "^REASON=rerun_failed: "
expect_line "and is not retried" "$(grep -c 'run rerun' <<<"$LOG")" "1"

jq -n --argjson old "[$(acheck build 86 9001)]" '{pr: 1010, rollups: [$old]}' >"$STUB_STATE/rerun-86.json"
mkpr 1010 ".statusCheckRollup = [$(acheck build 86 9001)]"
run_chain 1010 --rerun-refused 1 --timeout 0
expect_has "a re-run that never replaces the old entry times out as REFUSED" "$(section 1010)" "^REASON=rerun_not_started: "

# GitHub refuses to re-run a run that is still going, so wait for it to finish.
jq -n --argjson new "[$(acheck build 87 9101 SUCCESS), $(acheck slow 87 9103 SUCCESS)]" '{pr: 1011, rollups: [$new]}' >"$STUB_STATE/rerun-87.json"
mkpr 1011 "._rollup_seq = [[$(acheck build 87 9001), $(acheck slow 87 9103 null IN_PROGRESS)], [$(acheck build 87 9001), $(acheck slow 87 9103 SUCCESS)]]"
run_chain 1011 --rerun-refused 1
expect_line "re-run after the rest of the run finished -> MERGED" "$(section 1011)" "STATUS=MERGED"
expect_line "two checks reads come before the re-run" \
  "$(sed '/run rerun/,$d' <<<"$LOG" | grep -c 'pr view 1011 .*statusCheckRollup')" "2"

# ---- 7c. --advisory-check (#4234) --------------------------------------------
echo "--advisory-check"
# check <name> <conclusion|null> [status]
check() { jq -nc --arg n "$1" --arg c "$2" --arg s "${3:-COMPLETED}" '{__typename: "CheckRun", name: $n, status: $s, conclusion: (if $c == "null" then null else $c end)}'; }
GREEN=$(check test SUCCESS)
AI="claude-review / review (opus)"
RED_AI=".statusCheckRollup = [$GREEN, $(check "$AI" FAILURE)] | ._ms_after = \"UNSTABLE\""
mkpr 1401 "$RED_AI"
run_chain 1401
expect_has "control: without the flag the red review check stops the PR" "$(section 1401)" "^REASON=check_failed: claude-review / review"
mkpr 1401 "$RED_AI"
mkpr 1402
run_chain 1401,1402 --advisory-check "$AI"
expect_line "a red advisory check does not stop the PR" "$(section 1401)" "STATUS=MERGED"
expect_line "it is printed in the PR's section" "$(section 1401)" "ADVISORY=$AI (FAILURE)"
expect_line "the chain goes on" "$(summary)" "MERGED=1401,1402"
expect_no "a PR where nothing was ignored prints no ADVISORY" "$(section 1402)" "^ADVISORY="
# Two required reads for #1401 (one per checks read), one late-commit read each.
expect_line "the required read runs only when a check is to be ignored" "$(grep -c 'number=140[12]$' <<<"$LOG")" "4"
validate_summary "summary with an ignored check passes the validator"

mkpr 1403 ".statusCheckRollup = [$GREEN, $(check "$AI" null IN_PROGRESS)] | ._ms_after = \"UNSTABLE\""
run_chain 1403 --timeout 30 --advisory-check "$AI"
expect_line "a pending advisory check is not waited for" "$(section 1403)" "STATUS=MERGED"
expect_line "and is printed as pending" "$(section 1403)" "ADVISORY=$AI (IN_PROGRESS)"
mkpr 1404 ".statusCheckRollup = [$GREEN, {__typename: \"StatusContext\", context: \"bot/review\", state: \"ERROR\"}, $(check slow FAILURE)] | ._ms_after = \"UNSTABLE\""
run_chain 1404 --advisory-check bot/review --advisory-check slow
expect_line "the flag repeats, and covers a status context" "$(section 1404)" "STATUS=MERGED"
expect_line "both are printed" "$(section 1404)" "ADVISORY=bot/review (ERROR), slow (FAILURE)"

mkpr 1405 ".statusCheckRollup = [$(check test FAILURE), $(check "$AI" FAILURE)] | ._ms_after = \"UNSTABLE\""
run_chain 1405 --advisory-check "$AI"
expect_line "another red check still stops the PR" "$(section 1405)" "REASON=check_failed: test"
for near in review "claude-review / review" "CLAUDE-REVIEW / REVIEW (OPUS)" 'claude-review / review (.*)'; do
  mkpr 1406 "$RED_AI"
  run_chain 1406 --advisory-check "$near"
  expect_line "only the exact name counts, not '$near'" "$(section 1406)" "STATUS=CI_RED"
done
mkpr 1407 '._ms_after = "UNSTABLE"'
run_chain 1407 --advisory-check "$AI"
expect_has "UNSTABLE that no ignored check explains still stops" "$(section 1407)" "^REASON=unstable:"

# The per-check dedupe keeps one run per (workflow, name), so a push run's red can
# hide behind the pull_request run's green. The ignored check then does not
# account for UNSTABLE on its own.
# wfrun <name> <conclusion> <startedAt seconds> [job id]
wfrun() { jq -nc --arg n "$1" --arg c "$2" --arg t "2026-10-27T09:00:$3Z" --arg j "${4:-1}" '{__typename: "CheckRun", workflowName: "CI", name: $n, status: "COMPLETED", conclusion: $c, startedAt: $t, completedAt: $t, detailsUrl: "https://github.com/o/r/actions/runs/7/job/\($j)"}'; }
for hidden in FAILURE CANCELLED; do
  mkpr 1408 ".statusCheckRollup = [$(wfrun test "$hidden" 01), $(wfrun test SUCCESS 02), $(wfrun review FAILURE 01)] | ._ms_after = \"UNSTABLE\""
  run_chain 1408 --advisory-check review
  expect_line "a red run hidden by a newer green one stops UNSTABLE ($hidden)" "$(section 1408)" "STATUS=CI_RED"
  expect_has "the reason names it ($hidden)" "$(section 1408)" "^REASON=unstable: .*: test \($hidden\)$"
  expect_no "and nothing is merged ($hidden)" "$LOG" "pr merge"
done
mkpr 1409 ".statusCheckRollup = [$(wfrun review FAILURE 01), $(wfrun review CANCELLED 02), $(wfrun test SUCCESS 02)] | ._ms_after = \"UNSTABLE\""
run_chain 1409 --advisory-check review
expect_line "several red runs of the ignored check are still ignored" "$(section 1409)" "STATUS=MERGED"
# The old entry of a job this run re-ran is known to be superseded.
echo '{"status": "completed", "steps": []}' >"$STUB_STATE/job-8101.json"
mkpr 1416 ".statusCheckRollup = [$(wfrun test FAILURE 01 8101), $(wfrun review FAILURE 01 8102)] | ._ms_after = \"UNSTABLE\""
jq -nc --argjson r "[$(wfrun test FAILURE 01 8101), $(wfrun test SUCCESS 09 8103), $(wfrun review FAILURE 01 8102)]" '{pr: 1416, rollups: [$r]}' >"$STUB_STATE/rerun-7.json"
run_chain 1416 --advisory-check review --rerun-refused 1
expect_line "the old entry of a re-run job does not stop UNSTABLE" "$(section 1416)" "STATUS=MERGED"
expect_line "it was re-run once" "$(section 1416)" "RERUNS=1"

# While only the ignored check has registered, its pending state holds the wait
# open as it does without the flag: a check that registers late is still judged.
ONLY_AI="[$(check "$AI" null IN_PROGRESS)]"
mkpr 1417 "._rollup_seq = [$ONLY_AI, $ONLY_AI, $ONLY_AI, $ONLY_AI, $ONLY_AI, [$(check late FAILURE), $(check "$AI" null IN_PROGRESS)]] | ._ms_after = \"UNSTABLE\""
run_chain 1417 --timeout 30 --advisory-check "$AI"
expect_line "a check that registers after the ignored one is judged" "$(section 1417)" "REASON=check_failed: late"
expect_no "and not merged over" "$LOG" "pr merge"
mkpr 1418 ".statusCheckRollup = $ONLY_AI | ._ms_after = \"UNSTABLE\""
run_chain 1418 --timeout 0 --advisory-check "$AI"
expect_has "an ignored check alone and pending times out" "$(section 1418)" "^REASON=ci_timeout: 1 of 1 "
mkpr 1419 ".statusCheckRollup = [$(check "$AI" FAILURE)] | ._ms_after = \"UNSTABLE\""
run_chain 1419 --timeout 30 --advisory-check "$AI"
expect_line "an ignored check alone and red is a PR without CI" "$(section 1419)" "STATUS=MERGED"

# A required check blocks, whatever the flag says.
mkpr 1410 "$RED_AI | ._required = [\"$AI\"]"
run_chain 1410 --advisory-check "$AI"
expect_line "a required red check -> CI_RED" "$(section 1410)" "STATUS=CI_RED"
expect_line "the section says why the flag did not apply" "$(section 1410)" "ADVISORY_BLOCKING=$AI (FAILURE): required"
expect_no "no merge over a required check" "$LOG" "pr merge"
mkpr 1411 ".statusCheckRollup = [$GREEN, $(check "$AI" null QUEUED)] | ._required = [\"$AI\"]"
run_chain 1411 --timeout 0 --advisory-check "$AI"
expect_has "a required pending check is waited for" "$(section 1411)" "^REASON=ci_timeout: 1 of 2 "
expect_no "and not merged" "$LOG" "pr merge"
# Not proven optional blocks too: a failed read, a null isRequired, a cut list,
# another head's list, and a reply without the commit.
for how in fail partial truncated other_head absent; do
  mkpr 1412 "$RED_AI | ._required_read = \"$how\""
  run_chain 1412 --advisory-check "$AI"
  expect_line "required unknown ($how) -> CI_RED" "$(section 1412)" "STATUS=CI_RED"
  expect_line "the section says so ($how)" "$(section 1412)" "ADVISORY_BLOCKING=$AI (FAILURE): whether it is required could not be determined"
  expect_no "no merge ($how)" "$LOG" "pr merge"
done
# GitHub has the last word: BLOCKED is never overridden.
mkpr 1413 "$RED_AI | ._ms_after = \"BLOCKED\""
run_chain 1413 --advisory-check "$AI"
expect_line "BLOCKED stays DENIED" "$(section 1413)" "STATUS=DENIED"
mkpr 1414 "$RED_AI | ._late = true"
run_chain 1414 --advisory-check "$AI"
expect_line "the late-commit guard still applies" "$(section 1414)" "STATUS=GUARD_LATE_COMMIT"
mkpr 1415 ".statusCheckRollup = [$GREEN, $(acheck "$AI" 81 9001)] | ._ms_after = \"UNSTABLE\""
run_chain 1415 --advisory-check "$AI" --rerun-refused 1
expect_line "an advisory job that never ran is not REFUSED" "$(section 1415)" "STATUS=MERGED"
expect_no "nor re-run" "$LOG" "run rerun"

# ---- 7d. --no-update-branch (#4234) --------------------------------------------
echo "--no-update-branch"
mkpr 1501 '.mergeStateStatus = "CLEAN" | ._method = "rebase"'
mkpr 1502 '.mergeStateStatus = "UNSTABLE"'"| .statusCheckRollup = [$GREEN, $(check "$AI" FAILURE)]"
run_chain 1501,1502 --no-update-branch --advisory-check "$AI"
expect_line "a PR GitHub does not call BEHIND merges as it is" "$(summary)" "MERGED=1501,1502"
expect_no "no update-branch, so no CI is started again" "$LOG" "update-branch"
expect_has "the merge is pinned to the unchanged head" "$LOG" "^STUB_GH pr merge 1501 -R o/r --rebase --delete-branch --match-head-commit f0+1501$"
# BEHIND is GitHub's own statement that the base requires up-to-date branches.
mkpr 1503
run_chain 1503 --no-update-branch
expect_line "a BEHIND PR is updated after all, then merged" "$(section 1503)" "STATUS=MERGED"
expect_line "with one update" "$(grep -c 'pr update-branch 1503' <<<"$LOG")" "1"
mkpr 1504 '._ms_after = "BEHIND"'
run_chain 1504 --no-update-branch
expect_has "always BEHIND still gives up" "$(section 1504)" "^REASON=still_behind: base moved during CI 3 times"
mkpr 1505 '.mergeStateStatus = "DIRTY"'
run_chain 1505 --no-update-branch
expect_line "a conflict is still CONFLICT" "$(section 1505)" "STATUS=CONFLICT"
mkpr 1506 '.mergeStateStatus = "CLEAN" | .commits += [{oid: "d6", committedDate: "2026-10-27T08:30:00Z", messageHeadline: "fix: late"}]'
run_chain 1506 --no-update-branch
expect_line "the late-commit guard still applies" "$(section 1506)" "STATUS=GUARD_LATE_COMMIT"

# ---- 8. usage ---------------------------------------------------------------
echo "usage"
: >"$STUB_LOG"
OUT=$(bash "$CHAIN" --repo o/r --prs 1 2>&1); RC=$?
expect_line "missing --review-ts exits 2" "$RC" "2"
OUT=$(bash "$CHAIN" --repo o/r --prs 1 --review-ts 2026-10-27 2>&1); RC=$?
expect_line "date-only --review-ts exits 2" "$RC" "2"
OUT=$(bash "$CHAIN" --repo o/r --prs 1 --review-ts 2>&1); RC=$?
expect_line "flag without a value exits 2" "$RC" "2"
OUT=$(bash "$CHAIN" --repo o/r --prs '#1,x' --review-ts "$TS" 2>&1); RC=$?
expect_line "non-numeric PR exits 2" "$RC" "2"
OUT=$(MERGE_CHAIN_METHOD_CMD="$T/no-such-method-cmd" bash "$CHAIN" --repo o/r --prs 1 --review-ts "$TS" 2>&1); RC=$?
expect_line "no --method and no method command exits 2" "$RC" "2"

OUT=$(bash "$CHAIN" --repo o/r --prs 1 --review-ts "$TS" --rerun-refused yes 2>&1); RC=$?
expect_line "a non-numeric --rerun-refused exits 2" "$RC" "2"

OUT=$(bash "$CHAIN" --repo o/r --prs 1 --review-ts "$TS" --advisory-check "" 2>&1); RC=$?
expect_line "an empty --advisory-check exits 2" "$RC" "2"
OUT=$(bash "$CHAIN" --repo o/r --prs 1 --review-ts "$TS" --advisory-check 2>&1); RC=$?
expect_line "--advisory-check without a name exits 2" "$RC" "2"

# A future --review-ts marks commits pushed after the run starts as reviewed,
# switching the §6 guard off (#3400). It is refused before any gh call; up to
# 60 s ahead is accepted as clock skew.
ts_in() { # ts_in <seconds from now> -> UTC timestamp
  local e=$(( $(date -u +%s) + $1 ))
  date -u -d "@$e" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -r "$e" +%Y-%m-%dT%H:%M:%SZ
}
: >"$STUB_LOG"
OUT=$(bash "$CHAIN" --repo o/r --prs 1 --review-ts "$(ts_in 3600)" 2>&1); RC=$?
expect_line "future --review-ts exits 2" "$RC" "2"
expect_has "future --review-ts is a usage error" "$OUT" "TYPE=usage MSG=--review-ts .* is in the future"
expect_has "the refusal names the current UTC time" "$OUT" "current UTC time is [0-9]{4}-[0-9]{2}-[0-9]{2}T"
expect_no "no gh call before the refusal" "$(cat "$STUB_LOG")" "."
mkpr 701
TS_SAVED=$TS; TS=$(ts_in 30)
run_chain 701
TS=$TS_SAVED
expect_no "--review-ts 30 s ahead is not refused (skew)" "$OUT" "in the future"
expect_line "--review-ts 30 s ahead still merges" "$(section 701)" "STATUS=MERGED"

# ---- 9. the skill points at the script --------------------------------------
echo "skill"
if grep -q 'scripts/merge-chain.sh' "$SKILL_DIR/SKILL.md"; then ok "SKILL.md names scripts/merge-chain.sh"; else bad "SKILL.md does not name scripts/merge-chain.sh"; fi
# #3445: the fork/upstream-head hazard stays reachable from SKILL.md, and its
# reference keeps the check a reader runs by hand.
if grep -qF '(references/fork-upstream-base.md)' "$SKILL_DIR/SKILL.md"; then ok "SKILL.md links references/fork-upstream-base.md"; else bad "SKILL.md does not link references/fork-upstream-base.md"; fi
if grep -qF -- '--head "OWNER:BASE_BRANCH" --state open' "$SKILL_DIR/references/fork-upstream-base.md" 2>/dev/null; then ok "fork-upstream-base.md carries the upstream-PR lookup"; else bad "fork-upstream-base.md lacks the upstream-PR lookup"; fi
# external-pr-trust forbids helpers that hide a PR number from the merge guard;
# it must say why this script is not one, or the two skills contradict.
TRUST="$SKILL_DIR/../external-pr-trust/SKILL.md"
if grep -q 'scripts/merge-chain.sh' "$TRUST"; then ok "external-pr-trust explains merge-chain.sh"; else bad "external-pr-trust does not name scripts/merge-chain.sh"; fi
# The guard, not this script, is the authority: the hook must recognise the script.
GUARD="$SKILL_DIR/../../../hooks-plugin/hooks/external-pr-merge-guard.sh"
if [ ! -f "$GUARD" ] || grep -q 'merge-chain' "$GUARD"; then ok "external-pr-merge-guard recognises merge-chain.sh (or is absent in this tree)"; else bad "external-pr-merge-guard does not recognise merge-chain.sh"; fi

# The guard denies an argument it does not know, and must read each value-taking
# flag's value as a value, or it would misread --prs. Both lists stay equal.
if [ -f "$GUARD" ]; then
  # shellcheck disable=SC2016
  chain_flags=$(grep -oE '^    --[a-z-]+(\|--[a-z-]+)+\)$' "$CHAIN" | head -n 1 | tr -d ' )' | tr '|' '\n' | sort)
  guard_flags=$(sed -n 's/.*split("\([^"]*\)", cv, " ").*/\1/p' "$GUARD" | tr ' ' '\n' | sort)
  if [ -n "$chain_flags" ] && [ "$chain_flags" = "$guard_flags" ]; then ok "the merge guard knows exactly the script's value-taking flags"; else bad "merge-chain.sh and external-pr-merge-guard.sh disagree on the flags" "script: $chain_flags
guard: $guard_flags"; fi
  for flag in --include-bot-deps --no-update-branch; do
    if grep -qF "    $flag)" "$CHAIN" && grep -qF "f == \"$flag\"" "$GUARD"; then ok "script and guard both know the bare $flag"; else bad "merge-chain.sh and external-pr-merge-guard.sh disagree on $flag"; fi
  done
fi
# #4113: the triage reference asked for the same *check* red on main, SKILL.md §4
# for the same *tests*. A check can be red on both for different reasons.
TRIAGE="$SKILL_DIR/references/merge-over-red-triage.md"
if grep -qF 'the same check already fails' "$TRIAGE"; then bad "merge-over-red-triage.md §4 still accepts the same check"; else ok "merge-over-red-triage.md §4 does not accept the same check"; fi
# shellcheck disable=SC2016 # the backticks are literal markdown
if tr '\n' ' ' <"$TRIAGE" | grep -qF 'the same tests already fail on `main`'; then ok "merge-over-red-triage.md §4 asks for the same failing tests"; else bad "merge-over-red-triage.md §4 does not ask for the same failing tests"; fi

# ---- 10. the docs state the script's exemption (#3254) ----------------------
# The docs once exempted any commit whose subject starts with "Merge" and told
# readers to refuse "any non-merge commit". The script exempts only a commit
# with 2+ parents AND committer noreply@github.com, so a conflict agent's own
# merge of main is refused. Run the hand-run snippet itself, not a grep of it.
echo "docs"
SMC="$SKILL_DIR/references/serial-merge-chain.md"
stale=$(grep -rlE 'startswith\("Merge"\)|any non-merge commit|a non-merge commit after review' \
  "$SKILL_DIR/SKILL.md" "$SKILL_DIR/references" 2>/dev/null)
if [ -z "$stale" ]; then ok "no doc restates the subject-'Merge' / non-merge exemption"; else bad "stale exemption wording in: $stale"; fi
mkdir -p "$T/snip/bin"
awk '/^## The guard/{g=1} g&&/^```bash/{f=1;next} f&&/^```/{exit} f' "$SMC" |
  sed 's/^START=.*/START=2026-10-27T08:00:00Z/' >"$T/snip/guard.sh"
if bash -n "$T/snip/guard.sh" 2>/dev/null && [ -s "$T/snip/guard.sh" ]; then ok "the serial-merge-chain.md guard snippet parses"; else bad "the serial-merge-chain.md guard snippet is missing or does not parse"; fi
cat >"$T/snip/bin/gh" <<'SNIPSTUB'
#!/usr/bin/env bash
if [ "$1 $2" = "api graphql" ]; then cat "$SNIP_JSON"; exit 0; fi
echo "MERGED_BY_SNIPPET"
SNIPSTUB
chmod +x "$T/snip/bin/gh"
snip_run() { # snip_run <parents> <committer email>: one commit after START
  printf '{"data":{"repository":{"pullRequest":{"headRefOid":"%s","commits":{"totalCount":1,"nodes":[{"commit":{"oid":"d5d5d5d5d5","committedDate":"2026-10-27T09:00:00Z","messageHeadline":"Merge branch main into feat/x","parents":{"totalCount":%s},"committer":{"email":"%s"}}}]}}}}}' \
    "$(printf 'a%.0s' $(seq 40))" "$1" "$2" >"$T/snip/pr.json"
  PATH="$T/snip/bin:$PATH" SNIP_JSON="$T/snip/pr.json" owner=o name=r n=9 \
    bash "$T/snip/guard.sh" 2>&1 | tail -n 1
}
expect_line "snippet: GitHub's update-branch merge is exempt" "$(snip_run 2 noreply@github.com)" "MERGED_BY_SNIPPET"
expect_has "snippet: an agent's own merge of main is refused" "$(snip_run 2 agent@example.com)" "^STOP #9: unverified commits: d5d5d5d5 Merge branch main"
expect_has "snippet: a single-parent 'Merge …' commit is refused" "$(snip_run 1 noreply@github.com)" "^STOP #9: unverified commits:"

echo
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
