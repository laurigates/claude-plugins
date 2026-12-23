#!/usr/bin/env bash
# Behaviour test for land-held.sh against real local git repositories and a stub
# gh. Nothing here reaches GitHub.
#
# Pinned here:
#   - the default is a dry run: no push, no `gh pr create`;
#   - a reject, an unverified row, a moved head and a verdict given on another
#     commit are refused before anything is pushed;
#   - a failed PR lookup is `failed`, never "no PR";
#   - a unit held over its PR body needs an edited body file;
#   - the push names the SHA, never forces, and goes to the unit's own clone and
#     repository;
#   - a second run skips what the first one opened.
set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_PREFIX

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAND="$SCRIPT_DIR/../land-held.sh"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../../../../.." && pwd)"
VALIDATOR="$REPO_ROOT/scripts/check-structured-output-contract.sh"
# Run the script under the bash that runs this test (3.2 via /bin/bash on macOS).
SH="${BASH:-bash}"

for tool in jq git; do
  command -v "$tool" >/dev/null 2>&1 || { echo "SKIP: $tool not installed"; exit 0; }
done

T=$(mktemp -d) || { echo "mktemp failed" >&2; exit 1; }
if [ -z "$T" ] || [ ! -d "$T" ]; then echo "bad temp dir" >&2; exit 1; fi
T=$(cd -P -- "$T" && pwd -P) || { echo "cannot resolve temp dir" >&2; exit 1; }
trap 'rm -rf "$T"' EXIT
export TMPDIR="$T"
mkdir -p "$T/bin" "$T/state"
export HOME="$T" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com

cat > "$T/bin/gh" <<'STUB'
#!/usr/bin/env bash
# Stub gh. A PR is a file $STUB_STATE/<repo with _>__<branch with _>.json.
echo "gh $*" >> "$STUB_LOG"
args=("$@"); repo=""; head=""; body=""
for ((i = 0; i < ${#args[@]}; i++)); do
  case "${args[$i]}" in
    -R) repo="${args[$((i + 1))]}" ;;
    --head) head="${args[$((i + 1))]}" ;;
    --body-file) body="${args[$((i + 1))]}" ;;
  esac
done
f="$STUB_STATE/$(tr '/' '_' <<<"$repo")__$(tr '/' '_' <<<"$head").json"
case "$1 $2" in
  "pr list")
    [ -z "${STUB_LIST_FAIL:-}" ] || { echo "HTTP 403: API rate limit exceeded" >&2; exit 1; }
    echo "a notice on stderr" >&2
    # As the real gh does, only --state all shows a merged or closed PR.
    keep='.state == "OPEN"'
    case "$*" in *"--state all"*) keep=true ;; esac
    if [ -f "$f" ]; then jq "[.[] | select($keep)]" "$f"; else echo '[]'; fi ;;
  "pr create")
    [ -z "${STUB_CREATE_FAIL:-}" ] || { echo "could not add label: 'nope' not found" >&2; exit 1; }
    cp "$body" "$f.body"
    echo "[{\"number\":7,\"state\":\"OPEN\",\"url\":\"https://example.test/$repo/pull/7\"}]" > "$f"
    echo "https://example.test/$repo/pull/7" ;;
  *) echo "stub gh: unexpected: $*" >&2; exit 97 ;;
esac
STUB
chmod +x "$T/bin/gh"
export PATH="$T/bin:$PATH" STUB_STATE="$T/state" STUB_LOG="$T/gh.log"
[ "$(command -v gh)" = "$T/bin/gh" ] || { echo "FAIL: the stub gh is not in effect"; exit 1; }

pass=0
fail=0
ok() { pass=$((pass + 1)); echo "PASS: $1"; }
bad() { fail=$((fail + 1)); echo "FAIL: $1"; printf '%s\n' "$OUT" | sed 's/^/    /'; }
expect_eq() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1 (expected '$2', got '$3')"; fi; }
expect_match() { if grep -qE -- "$2" <<<"$OUT"; then ok "$1"; else bad "$1 (no match /$2/)"; fi; }
log_match() { if grep -qE -- "$2" "$STUB_LOG"; then ok "$1"; else bad "$1 (gh log has no /$2/)"; cat "$STUB_LOG"; fi; }
log_none() { if grep -qE -- "$2" "$STUB_LOG"; then bad "$1 (gh log has /$2/)"; else ok "$1"; fi; }
land() { : > "$STUB_LOG"; OUT=$("$SH" "$LAND" "$@" 2>&1); RC=$?; }
contract() {
  [ -f "$VALIDATOR" ] || return 0
  local v
  if v=$(bash "$VALIDATOR" --validate <<<"$OUT" 2>&1); then ok "$1: output contract"; else bad "$1: output contract: $v"; fi
}
remote_sha() { git --git-dir="$T/$1.git" rev-parse --verify --quiet "refs/heads/$2"; }

# Two repositories, one branch per unit.
mk_repo() {
  git init -q --bare -b main "$T/$1.git"
  git clone -q "$T/$1.git" "$T/$1" 2>/dev/null
  git -C "$T/$1" commit -q --allow-empty -m base
  git -C "$T/$1" push -q origin HEAD:refs/heads/main
  git -C "$T/$1" fetch -q origin
}
mk_branch() { # REPO BRANCH — echo the new tip
  git -C "$T/$1" switch -q -c "$2" origin/main 2>/dev/null
  git -C "$T/$1" commit -q --allow-empty -m "work $2"
  git -C "$T/$1" rev-parse HEAD
}
mk_repo one
mk_repo two
A=$(mk_branch one feat/a)
B=$(mk_branch one feat/b)
C=$(mk_branch one feat/c)
D=$(mk_branch one feat/d)
E=$(mk_branch two feat/a)
git -C "$T/one" switch -q --detach origin/main

row() { # UNIT STATUS REPO BRANCH SHA VERDICT WHERE
  jq -cn --arg u "$1" --arg s "$2" --arg r "$3" --arg b "$4" --arg h "$5" --arg v "$6" --arg w "$7" --arg t "$T" '
    {unit:$u, repo:("own/" + $r), root:($t + "/" + $r), base:"origin/main", branch:$b, labels:["bug"], status:$s,
     fix:{head_sha:$h, pr_title:("fix: " + $u), pr_body:("Drafted body of " + $u + ".\n\nFixes #12"), fixes_issues:[1,12], refs_issues:[3]},
     verdicts:(if $v == "" then [] else [{verdict:$v, head_sha:$h, new_defects:(if $w == "" then [] else [{severity:"minor", where:$w}] end)}] end)}'
}
{
  row held HELD_PR_BODY one feat/a "$A" pass pr_body
  row plain FIX_NEEDED one feat/b "${B:0:9}" fix-needed src/x.sh:3
  row rejected REJECTED one feat/c "$C" reject ""
  row rejverdict FIX_NEEDED one feat/c "$C" reject ""
  row dead UNVERIFIED one feat/c "$C" fix-needed ""
  row noverdict PASS one feat/c "$C" "" ""
  row moved PASS one feat/d "$C" pass ""
  row other PASS two feat/a "$E" pass scripts/pr-body.sh:12
  row stale PASS one feat/d "$D" pass "" | jq -c --arg c "$C" '.verdicts[0].head_sha = $c'
  row norepo PASS one feat/d "$D" pass "" | jq -c 'del(.repo, .root)'
} | jq -s '{summary:"s", agentCount:10, logs:[], result:({rows:., finalisePlan:[], prs:[]} | tojson)}' > "$T/run.output"

echo "--- 1: dry run is the default"
land "$T/run.output" --units held,plain,other --bodies "$T/bodies"
expect_match "1: mode" "^MODE=dry-run$"
expect_match "1: one line per unit, a plain unit would open" "^UNIT=plain ACTION=would-open .*REPO=own/one BRANCH=feat/b HEAD=${B:0:12} "
expect_match "1: the held unit needs an edited body" "^UNIT=held ACTION=needs-body "
expect_match "1: a code path named pr-body does not hold the unit" "^UNIT=other ACTION=would-open .*REPO=own/two "
expect_eq "1: exit 0" 0 "$RC"
log_none "1: opens nothing" "pr create"
expect_eq "1: pushes nothing" "" "$(remote_sha one feat/b)"
expect_eq "1: writes the draft to edit, with the references it lacks" \
  "$(printf 'Drafted body of held.\n\nFixes #12\n\nFixes #1\nRefs #3')" "$(cat "$T/bodies/held.md" 2>/dev/null)"
contract 1

echo "--- 2: refusals"
land "$T/run.output" --units rejected,rejverdict,dead,noverdict,moved,stale,norepo,ghost,held --bodies "$T/bodies" --apply
expect_eq "2: exit 1" 1 "$RC"
expect_match "2: reject" "^UNIT=rejected ACTION=refused .*reject"
expect_match "2: a reject verdict under another status" "^UNIT=rejverdict ACTION=refused .*verdict is reject"
expect_match "2: unverified after a repair" "^UNIT=dead ACTION=refused .*UNVERIFIED"
expect_match "2: no verdict is not approval" "^UNIT=noverdict ACTION=refused .*no verdict"
expect_match "2: head moved" "^UNIT=moved ACTION=refused .*head moved"
expect_match "2: the verdict was given on another commit" "^UNIT=stale ACTION=refused .*verified ${C:0:12}"
expect_match "2: a row without repo and root" "^UNIT=norepo ACTION=refused .*repo"
expect_match "2: a name not in the result" "^UNIT=ghost ACTION=refused .*not in the result"
expect_match "2: the held body is still the draft" "^UNIT=held ACTION=refused .*not edited"
log_none "2: opens nothing" "pr create"
expect_eq "2: pushes nothing" "refs/heads/main" "$(git --git-dir="$T/one.git" for-each-ref --format='%(refname)' refs/heads)"
contract 2

echo "--- 3: a failed PR lookup is not 'no PR'"
export STUB_LIST_FAIL=1
land "$T/run.output" --units plain --apply
unset STUB_LIST_FAIL
expect_match "3: failed, with gh's words" "^UNIT=plain ACTION=failed .*rate limit"
expect_eq "3: exit 1" 1 "$RC"
expect_eq "3: pushes nothing" "" "$(remote_sha one feat/b)"

echo "--- 4: land"
printf 'Corrected body.\n' > "$T/bodies/held.md"
land "$T/run.output" --units held --bodies "$T/bodies"
expect_match "4: a dry run accepts the edited body" "^UNIT=held ACTION=would-open .*BODY=$T/bodies/held.md "
expect_eq "4: and does not overwrite it" "Corrected body." "$(cat "$T/bodies/held.md")"
rm -f "$T/bodies/plain.md"
land "$T/run.output" --units held,plain,other --bodies "$T/bodies" --label wave --apply
expect_eq "4: exit 0" 0 "$RC"
expect_match "4: opened with its URL" "^UNIT=held ACTION=opened .*PR=https://example.test/own/one/pull/7( |$)"
expect_eq "4: the named SHA is on the remote" "$A" "$(remote_sha one feat/a)"
expect_eq "4: a short SHA resolves" "$B" "$(remote_sha one feat/b)"
expect_eq "4: the other unit lands in its own repository" "$E" "$(remote_sha two feat/a)"
expect_eq "4: the edited body is used as written" "Corrected body." "$(cat "$T/state/own_one__feat_a.json.body")"
expect_eq "4: no body file: the draft plus missing references" \
  "$(printf 'Drafted body of plain.\n\nFixes #12\n\nFixes #1\nRefs #3')" "$(cat "$T/state/own_one__feat_b.json.body")"
log_match "4: title, base and labels" "pr create -R own/one --base main --head feat/a --title fix: held --body-file .* -l bug -l wave"
contract 4

echo "--- 5: idempotent"
git -C "$T/one" branch -qf feat/a "$C"
land "$T/run.output" --units held,plain --bodies "$T/bodies" --apply
expect_eq "5: exit 0" 0 "$RC"
expect_match "5: skipped, even though the branch moved on since" "^UNIT=held ACTION=skipped .*#7 OPEN"
log_none "5: opens nothing" "pr create"
expect_eq "5: the remote branch is untouched" "$A" "$(remote_sha one feat/a)"
echo '[{"number":4,"state":"MERGED","url":"https://example.test/4"}]' > "$T/state/own_one__feat_d.json"
row late PASS one feat/d "$D" pass "" | jq '{rows:[.]}' > "$T/late.json"
land "$T/late.json" --units late --apply
expect_match "5: a merged PR counts too, and a result.json is read" "^UNIT=late ACTION=skipped .*#4 MERGED"
rm "$T/state/own_one__feat_d.json"

echo "--- 6: never forces, and a half-landed unit can be finished"
git -C "$T/one" push -q origin "$C:refs/heads/feat/d"
land "$T/late.json" --units late --apply
expect_eq "6: exit 1" 1 "$RC"
expect_match "6: a diverged remote branch fails" "^UNIT=late ACTION=failed .*push"
expect_eq "6: and keeps its commit" "$C" "$(remote_sha one feat/d)"
log_none "6: no PR for a failed push" "pr create"
git --git-dir="$T/one.git" update-ref -d refs/heads/feat/d
export STUB_CREATE_FAIL=1
land "$T/late.json" --units late --apply
unset STUB_CREATE_FAIL
expect_match "6: a failed create says so" "^UNIT=late ACTION=failed .*could not add label"
expect_eq "6: exit 1 there too" 1 "$RC"
land "$T/late.json" --units late --apply
expect_match "6: a second run opens the PR" "^UNIT=late ACTION=opened "

echo "--- 7: usage"
land "$T/late.json"; expect_eq "7: --units is required" 2 "$RC"
land --units late; expect_eq "7: a result is required" 2 "$RC"
land "$T/late.json" --units late --force; expect_eq "7: unknown flag" 2 "$RC"
: > "$T/empty.output"
land "$T/empty.output" --units late
expect_eq "7: an unreadable result exits 1" 1 "$RC"
expect_match "7: and says why" "^REASON=output_empty: "
contract 7

echo
echo "passed=$pass failed=$fail"
[ "$fail" -eq 0 ]
