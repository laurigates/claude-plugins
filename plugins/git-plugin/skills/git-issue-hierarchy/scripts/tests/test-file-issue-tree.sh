#!/usr/bin/env bash
# Regression test for file-issue-tree.py: offline, against a stub `gh` that
# keeps a small issue tracker in a JSON file and logs every write.
#
# Pins the invariants a hand-written filer gets wrong:
#   A. Dry run is the default, writes nothing, and names every create and link.
#   B. --apply creates in dependency order, fills {{issue:slug}}, sets labels
#      and type, and links sub-issues and blocked_by with integer ids.
#   C. The map is written after each creation, so a re-run after a failure
#      creates only the rest; a re-run of a finished tree writes nothing.
#   D. An open issue with the same title is reused; a closed issue or a pull
#      request with that title is not.
#   E. A bad manifest fails before any gh call; an unknown label before any write.
#   F. A rate limit is retried; a create whose response was lost is not repeated;
#      a validation error is not retried.
#   G. A failed link is reported and the rest of the tree is still filed.
#   H. Creates are 70 s apart by default, links 2 s, a retry waits 130 s.
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
sut="${script_dir}/../file-issue-tree.py"
contract="${script_dir}/../../../../../../scripts/check-structured-output-contract.sh"

fail() { echo "FAIL: $1" >&2; exit 1; }
pass() { echo "PASS: $1"; }
has() { grep -qF -- "$2" <<<"$1" || fail "$3: missing [$2] in: $1"; }
eq() { [ "$1" = "$2" ] || fail "$3: expected [$2], got [$1]"; }

command -v python3 >/dev/null 2>&1 || { echo "SKIP: python3 not installed"; exit 0; }
[ -f "$sut" ] || fail "file-issue-tree.py not found at $sut"

fx="$(mktemp -d)" || { echo "mktemp failed" >&2; exit 1; }
if [ -z "$fx" ] || [ ! -d "$fx" ]; then echo "bad sandbox dir" >&2; exit 1; fi
fx="$(cd -P -- "$fx" && pwd -P)" || { echo "cannot resolve sandbox" >&2; exit 1; }
trap 'rm -rf "$fx"' EXIT
mkdir -p "$fx/bin"

# GH_FAIL_TITLE + GH_FAIL_MODE (429 | lost | 422) break the create of one title,
# GH_FAIL_TIMES times; GH_FAIL_LINK=<number> refuses links onto that issue.
cat >"$fx/bin/gh" <<'STUB'
#!/usr/bin/env python3
import json, os, sys
argv = sys.argv[1:]
with open(os.environ["GH_CALLS"], "a") as fh:
    fh.write(" ".join(argv) + "\n")
if argv[:2] == ["repo", "view"]:
    print(json.dumps({"nameWithOwner": "acme/widget"})); sys.exit(0)
assert argv[0] == "api", argv
path = next(a for a in argv[1:] if a.startswith("repos/"))
store = os.environ["GH_STORE"]
db = json.load(open(store))
def save(): json.dump(db, open(store, "w"))
def die(code, msg):
    print(json.dumps({"message": msg})); sys.stderr.write("gh: %s (HTTP %d)\n" % (msg, code)); sys.exit(1)
def get(n):
    return next((i for i in db["issues"] if i["number"] == int(n)), None)
bare, _, query = path.partition("?")
parts = bare.split("/")[3:]
assert bare.startswith("repos/acme/widget/"), bare
if "POST" not in argv:
    if parts == ["labels"]:
        print(json.dumps([{"name": n} for n in db["labels"]]))
    elif parts == ["issues"]:
        assert "state=open" in query, query
        rows = [i for i in db["issues"] if i["state"] == "open"][::-1]
        # Two concatenated pages, as an older `gh api --paginate` prints them.
        print(json.dumps(rows[:1]) + json.dumps(rows[1:]))
    elif len(parts) == 2:
        row = get(parts[1])
        print(json.dumps(row)) if row else die(404, "Not Found")
    else:
        ids = db["links"].get("/".join(parts[1:]), [])
        print(json.dumps([i for i in db["issues"] if i["id"] in ids]))
    sys.exit(0)
data = json.load(sys.stdin)
with open(os.environ["GH_WRITES"], "a") as fh:
    fh.write("%s %s\n" % ("/".join(parts), json.dumps(data, sort_keys=True)))
if parts == ["issues"]:
    broken = data["title"] == os.environ.get("GH_FAIL_TITLE") and db["failed"] < int(os.environ.get("GH_FAIL_TIMES", "99"))
    mode = os.environ.get("GH_FAIL_MODE", "422")
    if broken:
        db["failed"] += 1; save()
        if mode == "429": die(403, "You have exceeded a secondary rate limit")
        if mode == "422": die(422, "Validation Failed")
    number = max([i["number"] for i in db["issues"]] or [0]) + 1
    row = {"number": number, "id": 9000 + number, "title": data["title"], "state": "open",
           "body": data["body"], "labels": data.get("labels", []),
           "type": None if os.environ.get("GH_DROP_TYPE") or not data.get("type") else {"name": data["type"]}}
    db["issues"].append(row); save()
    if broken: die(502, "Bad Gateway")
    print(json.dumps(row)); sys.exit(0)
value = data["sub_issue_id" if parts[-1] == "sub_issues" else "issue_id"]
assert isinstance(value, int), "ids must be integers"
if parts[1] == os.environ.get("GH_FAIL_LINK"): die(422, "Validation Failed")
db["links"].setdefault("/".join(parts[1:]), []).append(value); save()
print("{}")
STUB
chmod +x "$fx/bin/gh"
export PATH="$fx/bin:$PATH"
[ "$(command -v gh)" = "$fx/bin/gh" ] || fail "stub gh is not first on PATH"

# fresh <name> [issues-json] — new tracker, manifest dir and logs for one case.
fresh() {
    dir="$fx/$1"
    mkdir -p "$dir/bodies"
    export GH_STORE="$dir/store.json" GH_CALLS="$dir/calls" GH_WRITES="$dir/writes"
    : >"$GH_CALLS"; : >"$GH_WRITES"
    printf '{"issues": %s, "links": {}, "labels": ["epic", "Bug"], "failed": 0}\n' "${2:-[]}" >"$GH_STORE"
    echo "The plan." >"$dir/bodies/epic.md"
    # shellcheck disable=SC2016 # literal template text, not an expansion
    echo 'Part of {{issue:epic}}. Keep ${{ github.ref }} as is.' >"$dir/bodies/schema.md"
    echo "Needs {{issue:schema}}." >"$dir/bodies/api.md"
    # The epic is listed last on purpose: order comes from the links.
    cat >"$dir/tree.json" <<'JSON'
[
  {"slug": "api", "title": "Add the API", "body_file": "bodies/api.md", "parent": "epic", "blocked_by": ["schema"]},
  {"slug": "schema", "title": "Add the schema", "body_file": "bodies/schema.md", "labels": ["bug"], "type": "Task", "parent": "epic"},
  {"slug": "epic", "title": "Storage rework", "body_file": "bodies/epic.md", "labels": ["epic"]}
]
JSON
}
run() { python3 "$sut" "$dir/tree.json" --pace-seconds 0 --link-pace-seconds 0 --backoff-seconds 0 "$@" 2>&1; }
query() { python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(eval(sys.argv[2]))' "$1" "$2"; }
writes() { grep -c "^$1 " "$GH_WRITES"; }
validate() { bash "$contract" --validate <<<"$1" >/dev/null || fail "$2: output breaks the KEY=VALUE contract: $1"; }

# --- A. Dry run ------------------------------------------------------------
fresh a
out="$(run)"; rc=$?
eq "$rc" 0 "A exit"
eq "$(cat "$GH_WRITES")" "" "A: dry run wrote to GitHub"
[ ! -e "$dir/tree.issues.json" ] || fail "A: dry run wrote the map"
has "$out" "DRY_RUN=true" A
has "$out" "CREATE_COUNT=3" A
has "$out" "LINK_COUNT=3" A
has "$out" "STATUS=OK" A
eq "$(grep '^  - ACTION=' <<<"$out")" "  - ACTION=create SLUG=epic TYPE= LABELS=epic BODY=$dir/bodies/epic.md TITLE=Storage rework
  - ACTION=create SLUG=schema TYPE=Task LABELS=bug BODY=$dir/bodies/schema.md TITLE=Add the schema
  - ACTION=sub_issue PARENT=epic CHILD=schema
  - ACTION=create SLUG=api TYPE= LABELS= BODY=$dir/bodies/api.md TITLE=Add the API
  - ACTION=sub_issue PARENT=epic CHILD=api
  - ACTION=blocked_by ISSUE=api BLOCKER=schema" "A plan"
validate "$out" A
pass "A: dry run is the default, writes nothing and prints the full plan"

# --- B. Apply --------------------------------------------------------------
fresh b
out="$(run --apply)"; rc=$?
eq "$rc" 0 "B exit ($out)"
eq "$(query "$GH_STORE" '[i["title"] for i in d["issues"]]')" "['Storage rework', 'Add the schema', 'Add the API']" "B order"
# shellcheck disable=SC2016 # literal template text, not an expansion
eq "$(query "$GH_STORE" 'd["issues"][1]["body"].strip()')" 'Part of #1. Keep ${{ github.ref }} as is.' "B body"
eq "$(query "$GH_STORE" 'd["issues"][2]["body"].strip()')" "Needs #2." "B later body"
eq "$(query "$GH_STORE" '(d["issues"][1]["labels"], d["issues"][1]["type"]["name"])')" "(['bug'], 'Task')" "B labels and type"
eq "$(query "$GH_STORE" 'sorted(d["links"].items())')" "[('1/sub_issues', [9002, 9003]), ('3/dependencies/blocked_by', [9002])]" "B links"
eq "$(query "$dir/tree.issues.json" '(d["repo"], sorted(d["issues"].items()))')" "('acme/widget', [('api', 3), ('epic', 1), ('schema', 2)])" "B map"
has "$out" "ACTION=create SLUG=epic(#1)" B
validate "$out" B
pass "B: creates in dependency order, fills references, labels, types and links"

# --- C. Resume -------------------------------------------------------------
: >"$GH_WRITES"
out="$(run --apply)"
eq "$(cat "$GH_WRITES")" "" "C: a finished tree was written again"
has "$out" "RESUME_COUNT=3" C
has "$out" "EXISTING_LINK_COUNT=3" C

fresh c
out="$(GH_FAIL_TITLE='Add the API' run --apply)"; rc=$?
eq "$rc" 1 "C failed create exit"
has "$out" "STATUS=ERROR" C
has "$out" "REASON=create_failed: " C
validate "$out" C
eq "$(query "$dir/tree.issues.json" 'sorted(d["issues"])')" "['epic', 'schema']" "C: map after a failed create"
# Close one filed issue: the map, not the open-issue search, must resume it.
python3 - "$GH_STORE" <<'PY'
import json, sys
d = json.load(open(sys.argv[1])); d["issues"][1]["state"] = "closed"; json.dump(d, open(sys.argv[1], "w"))
PY
out="$(run --apply)"; rc=$?
eq "$rc" 0 "C resume exit ($out)"
eq "$(query "$GH_STORE" '[i["title"] for i in d["issues"]]')" "['Storage rework', 'Add the schema', 'Add the API']" "C: resume duplicated an issue"
eq "$(query "$GH_STORE" 'sorted(d["links"].items())')" "[('1/sub_issues', [9002, 9003]), ('3/dependencies/blocked_by', [9002])]" "C links after resume"
pass "C: a re-run creates and links only what is missing"

out="$(run --apply --repo acme/other)"; rc=$?
eq "$rc" 1 "C: map of another repo"
has "$out" "TYPE=map_repo_mismatch" C
pass "C: a map written for another repository is refused"

# --- D. Reuse --------------------------------------------------------------
fresh d '[{"number": 4, "id": 9004, "title": "storage  Rework", "state": "open"},
          {"number": 5, "id": 9005, "title": "Add the schema", "state": "closed"},
          {"number": 6, "id": 9006, "title": "Add the API", "state": "open", "pull_request": {}}]'
# An entry without a body file must already exist.
python3 - "$dir/tree.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1])); del d[2]["body_file"]; json.dump(d, open(sys.argv[1], "w"))
PY
out="$(run)"
has "$out" "ACTION=reuse SLUG=epic(#4) TITLE=Storage rework" D
has "$out" "ACTION=sub_issue PARENT=epic(#4) CHILD=schema" D
out="$(run --apply)"; rc=$?
eq "$rc" 0 "D exit ($out)"
eq "$(writes issues)" 2 "D: only the closed issue and the PR title are created"
eq "$(query "$GH_STORE" 'd["issues"][3]["body"].strip()[:11]')" "Part of #4." "D: reused number reaches later bodies"
has "$out" "REUSE_COUNT=1" D
pass "D: an open issue with the same title is reused, closed ones and PRs are not"

fresh d2
sed 's/, "body_file": "bodies\/epic.md"//' "$dir/tree.json" >"$dir/t" && mv "$dir/t" "$dir/tree.json"
out="$(run --apply)"; rc=$?
eq "$rc" 1 "D2 exit"
has "$out" "TYPE=no_match" D2
eq "$(cat "$GH_WRITES")" "" "D2: wrote before failing"
pass "D: an entry without body_file and without a match is an error before any write"

# --- E. Bad manifests ------------------------------------------------------
# bad <type> <sed expression on the manifest>
bad() {
    fresh "e-$1"
    sed "$2" "$dir/tree.json" >"$dir/t" && mv "$dir/t" "$dir/tree.json"
    out="$(run --apply)"; rc=$?
    eq "$rc" 1 "E $1 exit ($out)"
    has "$out" "TYPE=$1 " "E $1"
    eq "$(cat "$GH_CALLS")" "" "E $1: called gh before validating"
    validate "$out" "E $1"
}
bad unknown_slug 's/\["schema"\]/["shcema"]/'
bad cycle 's/"slug": "epic",/"slug": "epic", "parent": "api",/'
has "$out" "api -> epic -> api" "E cycle path"
bad unknown_key 's/"blocked_by"/"blockedBy"/'
bad duplicate_title 's/Add the API/add the schema/'
bad duplicate_slug 's/"slug": "api"/"slug": "schema"/'
bad missing_body 's/bodies\/api.md/bodies\/nope.md/'
bad bad_field 's/\["bug"\]/"bug"/'
fresh e-body
echo "See {{issue:nope}}." >"$dir/bodies/epic.md"
out="$(run --apply)"
has "$out" "TYPE=unknown_slug " "E body reference"
echo "First {{issue:api}}." >"$dir/bodies/epic.md"
out="$(run --apply)"
has "$out" "TYPE=cycle " "E forward reference"
eq "$(cat "$GH_CALLS")" "" "E body: called gh before validating"
pass "E: a bad manifest fails before any gh call"

fresh e-label
sed 's/\["epic"\]/["epci"]/' "$dir/tree.json" >"$dir/t" && mv "$dir/t" "$dir/tree.json"
out="$(run --apply)"; rc=$?
eq "$rc" 1 "E label exit"
has "$out" "TYPE=unknown_label " "E label"
eq "$(cat "$GH_WRITES")" "" "E label: wrote before failing"
pass "E: an unknown label fails before any write"

# --- F. Retries ------------------------------------------------------------
fresh f1
out="$(GH_FAIL_TITLE='Storage rework' GH_FAIL_MODE=429 GH_FAIL_TIMES=2 run --apply)"; rc=$?
eq "$rc" 0 "F rate limit exit ($out)"
eq "$(writes issues)" 5 "F: two retries, then success"
fresh f2
out="$(GH_FAIL_TITLE='Storage rework' GH_FAIL_MODE=lost GH_FAIL_TIMES=1 run --apply)"; rc=$?
eq "$rc" 0 "F lost response exit ($out)"
eq "$(writes issues)" 3 "F: a lost response filed the issue twice"
fresh f3
out="$(GH_FAIL_TITLE='Storage rework' run --apply)"; rc=$?
eq "$rc" 1 "F validation exit"
eq "$(writes issues)" 1 "F: a validation error was retried, or filing went on past it"
pass "F: rate limits retry, a lost response does not duplicate, a 422 stops"

# --- G. Link failure, dropped type -----------------------------------------
fresh g
out="$(GH_FAIL_LINK=1 run --apply)"; rc=$?
eq "$rc" 1 "G exit"
eq "$(writes issues)" 3 "G: a failed link stopped the filing"
eq "$(grep -c 'TYPE=link_failed ' <<<"$out")" 2 "G rows"
has "$out" "ISSUE_COUNT=2" G
validate "$out" G
out="$(run --apply)"; rc=$?
eq "$rc" 0 "G re-run exit"
eq "$(query "$GH_STORE" 'd["links"]["1/sub_issues"]')" "[9002, 9003]" "G links after re-run"
fresh g2
out="$(GH_DROP_TYPE=1 run --apply)"; rc=$?
eq "$rc" 0 "G2 exit"
has "$out" "STATUS=WARN" G2
has "$out" "REASON=type_not_set: " G2
validate "$out" G2
pass "G: link failures are reported and retried by a re-run; a dropped type warns"

# --- H. Pacing -------------------------------------------------------------
# default_sleeps — run --apply with the default waits, recording not sleeping.
default_sleeps() {
    python3 - "$sut" "$dir/tree.json" --apply <<'PY'
import runpy, sys, time
sleeps = []
time.sleep = sleeps.append
sys.argv = sys.argv[1:]
sys.stdout, real = open("/dev/null", "w"), sys.stdout
try:
    runpy.run_path(sys.argv[0], run_name="__main__")
except SystemExit:
    pass
print([int(s) for s in sleeps], file=real)
PY
}
fresh h
eq "$(default_sleeps)" "[70, 2, 70, 2, 2]" "H default waits"
fresh h2
eq "$(GH_FAIL_TITLE='Storage rework' GH_FAIL_MODE=429 GH_FAIL_TIMES=1 default_sleeps)" "[130, 70, 2, 70, 2, 2]" "H retry wait"
pass "H: writes are paced, and a run that only reads never waits"

# --- I. Usage --------------------------------------------------------------
out="$(run --aply)"; rc=$?
eq "$rc" 2 "I unknown flag"
out="$(python3 "$sut" 2>&1)"; rc=$?
eq "$rc" 2 "I missing manifest"
fresh i
echo '[]' >"$dir/tree.json"
out="$(run)"; rc=$?
eq "$rc" 0 "I empty manifest"
has "$out" "CREATE_COUNT=0" I
pass "I: usage errors exit 2, an empty manifest is OK"

echo "ALL TESTS PASSED"
