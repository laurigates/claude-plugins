#!/usr/bin/env bash
# Regression test for scripts/assert-audit-outcome.sh (#3773).
#
# The 2026-11-01 run of scheduled-audits.yml (run 41324183182) went green in
# all five jobs and filed no report: the duplicate guard, then in label+prefix
# mode, matched the still-open October reports (#2873, #2874, #2875) and every
# later step skipped. The job summary named the matched issue, but nothing
# marked the run as having filed nothing. The helper is each audit job's last
# step: it states which of the known outcomes happened, and fails when none
# did. This suite runs it against a stub `gh` that applies the helper's own
# `--jq` expression to fixture pages, so the endpoint and projection are
# exercised, not retyped.
#
# Cases:
#   A. the guard found this period's report open → skipped, OK
#   A2. the guard matched only last period's report (the 2026-11-01 run) →
#      nothing filed, ERROR
#   B. this period's report is open now (filed this run) → filed, OK
#   C. no report with the prefix is open → clean sweep, OK
#   D. only last period's report is open → nothing filed, ERROR, exit 1
#   E. --require-report turns the no-report case into an ERROR
#   F. a pull request titled like the report does not count
#   G. another issue under the label without the prefix is ignored
#   H. an unreadable API is ERROR/exit 2
#   I. usage errors exit 2 and make no API call
#   J. the outcome line reaches the job summary; D also emits ::error::
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
helper="$repo_root/scripts/assert-audit-outcome.sh"

pass_count=0
fail_count=0
assert() {
  if [ "$2" = "true" ]; then
    pass_count=$((pass_count + 1))
  else
    echo "FAIL: $1" >&2
    fail_count=$((fail_count + 1))
  fi
}
has_line() { grep -qxF -- "$2" <<<"$1" && echo true || echo false; }
has() { grep -qF -- "$2" <<<"$1" && echo true || echo false; }

if [ ! -f "$helper" ]; then
  echo "FAIL: $helper does not exist" >&2
  exit 1
fi

work="$(mktemp -d)"
if [ -z "$work" ] || [ ! -d "$work" ]; then echo "mktemp -d failed" >&2; exit 1; fi
trap 'rm -rf "$work"' EXIT

# Stub gh: logs argv, applies the `--jq` expression to each fixture page the
# way `gh api --paginate --jq` applies it per page. STUB_FAIL fails every call.
mkdir -p "$work/bin"
cat > "$work/bin/gh" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$STUB_LOG"
: > "$STUB_SENTINEL"
if [ -n "${STUB_FAIL:-}" ]; then
  echo "HTTP 401: Bad credentials (https://api.github.com/)" >&2
  exit 1
fi
expr=""; endpoint=""
while [ $# -gt 0 ]; do
  case "$1" in
    --jq) expr="$2"; shift 2 ;;
    api|--paginate) shift ;;
    *) endpoint="$1"; shift ;;
  esac
done
case "$endpoint" in
  repos/*/issues\?*) ;;
  *) echo "stub: unexpected endpoint $endpoint" >&2; exit 3 ;;
esac
for page in $STUB_PAGES; do
  jq -r "$expr" "$page"
done
STUB
chmod +x "$work/bin/gh"

page() { # page <file> <json-array>
  printf '%s\n' "$2" > "$work/$1"
  echo "$work/$1"
}
EMPTY=$(page empty.json '[]')

run() { # run <pages> <args...>
  local pages="$1"; shift
  : > "$work/gh.log"; rm -f "$work/sentinel"; : > "$work/summary.md"
  OUT=$(PATH="$work/bin:$PATH" STUB_LOG="$work/gh.log" STUB_SENTINEL="$work/sentinel" \
        STUB_PAGES="$pages" STUB_FAIL="${STUB_FAIL:-}" GITHUB_STEP_SUMMARY="$work/summary.md" \
        bash "$helper" "$@" 2>&1)
  RC=$?
  LOG=$(cat "$work/gh.log")
  SUMMARY=$(cat "$work/summary.md")
}

ARGS=(--repo o/r --label blueprint-health --title-prefix 'Monthly Blueprint Health:'
      --title 'Monthly Blueprint Health: 2026-12-01')

echo "=== A: skipped, this period's report already open ==="
A=$(page a.json '[{"number":3990,"title":"Monthly Blueprint Health: 2026-12-01"}]')
run "$A" "${ARGS[@]}" --exists true
assert "A exits 0" "$([ "$RC" -eq 0 ] && echo true || echo false)"
assert "A OUTCOME=skipped_open_report" "$(has_line "$OUT" 'OUTCOME=skipped_open_report')"
assert "A STATUS=OK" "$(has_line "$OUT" 'STATUS=OK')"
assert "A summary names the open report" "$(has "$SUMMARY" '#3990')"

echo "=== A2: the guard matched only last period's report (run 41324183182) ==="
A2=$(page a2.json '[{"number":2875,"title":"Monthly Blueprint Health: 2026-10-01"}]')
run "$A2" "${ARGS[@]}" --exists true
assert "A2 exits 1" "$([ "$RC" -eq 1 ] && echo true || echo false)"
assert "A2 OUTCOME=nothing_filed" "$(has_line "$OUT" 'OUTCOME=nothing_filed')"

echo "=== B: filed this run ==="
B=$(page b.json '[
  {"number":4001,"title":"Monthly Blueprint Health: 2026-12-01"},
  {"number":2875,"title":"Monthly Blueprint Health: 2026-10-01"}
]')
run "$B" "${ARGS[@]}" --exists false
assert "B stub answered" "$([ -f "$work/sentinel" ] && echo true || echo false)"
assert "B exits 0" "$([ "$RC" -eq 0 ] && echo true || echo false)"
assert "B OUTCOME=filed" "$(has_line "$OUT" 'OUTCOME=filed')"
assert "B names the filed report" "$(has_line "$OUT" 'REPORT=4001')"
assert "B queries open issues under the label" "$(has "$LOG" '--paginate repos/o/r/issues?labels=blueprint-health&state=open&per_page=100')"
assert "B summary names the filed report" "$(has "$SUMMARY" '#4001')"

echo "=== C: clean sweep ==="
run "$EMPTY" "${ARGS[@]}" --exists false
assert "C exits 0" "$([ "$RC" -eq 0 ] && echo true || echo false)"
assert "C OUTCOME=clean_sweep" "$(has_line "$OUT" 'OUTCOME=clean_sweep')"
assert "C STATUS=OK" "$(has_line "$OUT" 'STATUS=OK')"

echo "=== D: nothing filed, last period's report still open ==="
D=$(page d.json '[{"number":2875,"title":"Monthly Blueprint Health: 2026-10-01"}]')
run "$D" "${ARGS[@]}" --exists false
assert "D exits 1" "$([ "$RC" -eq 1 ] && echo true || echo false)"
assert "D OUTCOME=nothing_filed" "$(has_line "$OUT" 'OUTCOME=nothing_filed')"
assert "D STATUS=ERROR" "$(has_line "$OUT" 'STATUS=ERROR')"
assert "D REASON names the cause" "$(grep -qE '^REASON=nothing_filed: .+2875' <<<"$OUT" && echo true || echo false)"
assert "D ISSUE_COUNT=1" "$(has_line "$OUT" 'ISSUE_COUNT=1')"
assert "D emits an ::error:: annotation" "$(grep -q '^::error' <<<"$OUT" && echo true || echo false)"
assert "D summary says nothing was filed" "$(has "$SUMMARY" 'filed nothing')"

echo "=== E: --require-report ==="
run "$EMPTY" "${ARGS[@]}" --exists false --require-report
assert "E exits 1" "$([ "$RC" -eq 1 ] && echo true || echo false)"
assert "E OUTCOME=nothing_filed" "$(has_line "$OUT" 'OUTCOME=nothing_filed')"

echo "=== F: a pull request does not count ==="
F=$(page f.json '[
  {"number":4002,"title":"Monthly Blueprint Health: 2026-12-01","pull_request":{"url":"x"}},
  {"number":2875,"title":"Monthly Blueprint Health: 2026-10-01"}
]')
run "$F" "${ARGS[@]}" --exists false
assert "F exits 1" "$([ "$RC" -eq 1 ] && echo true || echo false)"
assert "F OUTCOME=nothing_filed" "$(has_line "$OUT" 'OUTCOME=nothing_filed')"

echo "=== G: an unrelated issue under the label is ignored ==="
G=$(page g.json '[{"number":3100,"title":"fix: blueprint health misses X"}]')
run "$G" "${ARGS[@]}" --exists false
assert "G exits 0" "$([ "$RC" -eq 0 ] && echo true || echo false)"
assert "G OUTCOME=clean_sweep" "$(has_line "$OUT" 'OUTCOME=clean_sweep')"

echo "=== H: unreadable API ==="
STUB_FAIL=1 run "$EMPTY" "${ARGS[@]}" --exists false
assert "H exits 2" "$([ "$RC" -eq 2 ] && echo true || echo false)"
assert "H STATUS=ERROR" "$(has_line "$OUT" 'STATUS=ERROR')"
assert "H never claims an outcome" "$(has_line "$OUT" 'OUTCOME=unknown')"

echo "=== I: usage ==="
run "$EMPTY" --repo o/r --label x --title-prefix p --title t
assert "I missing --exists exits 2" "$([ "$RC" -eq 2 ] && echo true || echo false)"
run "$EMPTY" "${ARGS[@]}" --exists maybe
assert "I bad --exists exits 2" "$([ "$RC" -eq 2 ] && echo true || echo false)"
run "$EMPTY" "${ARGS[@]}" --exists false --bogus
assert "I unknown flag exits 2" "$([ "$RC" -eq 2 ] && echo true || echo false)"
assert "I makes no API call" "$([ ! -f "$work/sentinel" ] && echo true || echo false)"

echo "=== J: a label with a colon ==="
run "$EMPTY" --repo o/r --label drift:docs-index --title-prefix 'Top-level docs drift (Layer 1):' \
  --title 'Top-level docs drift (Layer 1): 2026-12' --exists false
assert "J exits 0" "$([ "$RC" -eq 0 ] && echo true || echo false)"
assert "J queries the colon label" "$(has "$LOG" 'labels=drift:docs-index&state=open')"

echo "test-assert-audit-outcome: ${pass_count} passed, ${fail_count} failed"
[ "$fail_count" -eq 0 ]
