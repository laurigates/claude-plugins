#!/usr/bin/env bash
# Regression test for scripts/run-pretty.py and scripts/lib/ui.sh, the two ways a
# justfile recipe styles its output.
#
# Guards:
#   A. through a pipe the wrapped command's bytes, stderr and exit code are its own
#   B. FORCE_COLOR alone does not style a pipe (tmux sets it in every pane)
#   C. the human view keeps the exit code and ends in a verdict naming the cause
#   D. a status table shows the flagged rows and counts the rest
#      and a finding column, a 🔴 row and an unlisted ISSUE_COUNT all count
#   E. colour: NO_COLOR beats FORCE_COLOR, in both run-pretty.py and ui.sh
#   F. a missing or non-executable command exits 127 / 126
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
pretty="$repo_root/scripts/run-pretty.py"
ui="$repo_root/scripts/lib/ui.sh"
unset FORCE_COLOR NO_COLOR CLICOLOR_FORCE REPORT_VIEW

pass_count=0
fail_count=0
check() { # check <description> <expected> <actual>
  if [ "$2" = "$3" ]; then
    pass_count=$((pass_count + 1))
  else
    fail_count=$((fail_count + 1))
    printf 'FAIL: %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3" >&2
  fi
}
has() { grep -qF -- "$1" <<<"$2" && echo yes || echo no; }
esc=$'\033['

tmp="$(mktemp -d)"
[ -n "$tmp" ] || { echo "mktemp failed" >&2; exit 1; }
trap 'rm -rf "$tmp"' EXIT

cat >"$tmp/report.sh" <<'SH'
#!/usr/bin/env bash
cat <<'OUT'
=== DEMO ===
FILE_COUNT=3
STATUS=ERROR
REASON=bad_file: a.md is broken (+1 more)
ISSUE_COUNT=2
ISSUES:
  - SEVERITY=ERROR TYPE=bad_file FILE=a.md MSG=a.md is broken
  - SEVERITY=WARN TYPE=old_file MSG=b.md is old
=== END DEMO ===
OUT
echo "to stderr" >&2
exit 3
SH
cat >"$tmp/table.sh" <<'SH'
#!/usr/bin/env bash
cat <<'OUT'
## Review

| Plugin | JSON | Size | Overall |
|--------|------|------|---------|
| one | ✅ | ✅ | ✅ |
| two | ✅ | ⚠️ | ⚠️ |
| three | ❌ | ✅ | ❌ |

| Metric | Value |
|---|---|
| Total | 3 |
OUT
SH
printf '#!/usr/bin/env bash\necho STATUS=OK\n' >"$tmp/ok.sh"
printf '#!/usr/bin/env bash\nkill -TERM $$\n' >"$tmp/killed.sh"
chmod +x "$tmp"/*.sh
echo data >"$tmp/plain.txt"

echo "=== TEST A/B: piped ==="
"$tmp/report.sh" >"$tmp/raw.out" 2>"$tmp/raw.err"
"$pretty" demo -- "$tmp/report.sh" >"$tmp/piped.out" 2>"$tmp/piped.err"
check "A: exit code" 3 "$?"
check "A: stdout is byte-identical" "$(cksum <"$tmp/raw.out")" "$(cksum <"$tmp/piped.out")"
check "A: stderr stays on stderr" "to stderr" "$(cat "$tmp/piped.err")"
FORCE_COLOR=3 "$pretty" demo -- "$tmp/report.sh" >"$tmp/forced.out" 2>/dev/null
check "B: FORCE_COLOR leaves a pipe plain" "$(cksum <"$tmp/raw.out")" "$(cksum <"$tmp/forced.out")"

echo "=== TEST C: human view ==="
out="$(REPORT_VIEW=human "$pretty" demo -- "$tmp/report.sh")"
check "C: exit code" 3 "$?"
check "C: verdict" "✗ demo failed (exit 3) — bad_file: a.md is broken (+1 more)" "$(tail -n 1 <<<"$out")"
check "C: an ERROR row leads with its message" yes "$(has '✗ a.md is broken' "$out")"
check "C: a WARN row is marked" yes "$(has '! b.md is old' "$out")"
check "C: keys become labels" yes "$(has 'file count' "$out")"
check "C: summary keys are folded into the verdict" no "$(has 'ISSUE_COUNT' "$out")"
check "C: stderr is part of the view" yes "$(has 'to stderr' "$out")"
out="$(REPORT_VIEW=human "$pretty" fine -- "$tmp/ok.sh")"
check "C: OK verdict" "✓ fine ok" "$(tail -n 1 <<<"$out")"
REPORT_VIEW=human "$pretty" killed -- "$tmp/killed.sh" >/dev/null
check "C: a signal maps to 128+n" 143 "$?"

echo "=== TEST D: tables ==="
out="$(REPORT_VIEW=human "$pretty" review -- "$tmp/table.sh")"
check "D: a flagged row names its column" yes "$(has '! two    Size' "$out")"
check "D: a failed row names its column" yes "$(has '✗ three  JSON' "$out")"
check "D: good rows are counted, not listed" yes "$(has '✓ 1 of 3 rows ok' "$out")"
check "D: a table without verdicts keeps its rows" yes "$(has 'Total   3' "$out")"
check "D: verdict counts the flagged rows" "! review 2 warnings" "$(tail -n 1 <<<"$out")"

cat >"$tmp/findings.sh" <<'SH'
#!/usr/bin/env bash
case "$1" in
  issues) printf '| Plugin | README | Issues |\n|---|---|---|\n| a | ✓ | OK |\n| b | ✓ | Missing keywords |\n' ;;
  leak) printf '| Severity | File | Issue |\n|---|---|---|\n| 🔴 | x.yml | Token pattern detected |\n' ;;
  capped) printf '=== X ===\nSTATUS=WARN\nISSUE_COUNT=144\nISSUES:\n  - SEVERITY=WARN TYPE=t MSG=one\n=== END X ===\n' ;;
  skip) printf 'STATUS=SKIP\nISSUE_COUNT=0\n' ;;
esac
SH
chmod +x "$tmp/findings.sh"
finding() { REPORT_VIEW=human "$pretty" x -- "$tmp/findings.sh" "$1"; }
check "D: text in an Issues column is a finding" yes "$(has '! b  Missing keywords' "$(finding issues)")"
check "D: and is counted" "! x 1 warning" "$(finding issues | tail -n 1)"
check "D: a 🔴 row leads with its subject" yes "$(has '✗ x.yml  Token pattern detected' "$(finding leak)")"
check "D: and is counted" "! x 1 warning" "$(finding leak | tail -n 1)"
check "D: ISSUE_COUNT wins over a capped list" "! x 144 warnings" "$(finding capped | tail -n 1)"
check "D: STATUS=SKIP is not ok" "– x skipped" "$(finding skip | tail -n 1)"

echo "=== TEST E: colour ==="
view() { env "$@" REPORT_VIEW=human "$pretty" demo -- "$tmp/report.sh"; }
check "E: no terminal, no colour" no "$(has "$esc" "$(view A=1)")"
check "E: FORCE_COLOR colours the human view" yes "$(has "$esc" "$(view FORCE_COLOR=1)")"
check "E: NO_COLOR beats FORCE_COLOR" no "$(has "$esc" "$(view NO_COLOR=1 FORCE_COLOR=1)")"
# shellcheck disable=SC2016  # expanded by the inner bash
lines() { env "$@" bash -c '. "$1"; ui_ok good; ui_warn hmm; ui_skip none; ui_fail bad 2>&1' _ "$ui"; }
check "E: ui.sh prints markers without colour" $'✓ good\n! hmm\n– none\n✗ bad' "$(lines A=1)"
check "E: ui.sh honours FORCE_COLOR" yes "$(has "$esc" "$(lines FORCE_COLOR=1)")"
check "E: ui.sh: NO_COLOR beats FORCE_COLOR" no "$(has "$esc" "$(lines NO_COLOR=1 FORCE_COLOR=1)")"
# shellcheck disable=SC2016
check "E: ui_fail goes to stderr" "" "$(bash -c '. "$1"; ui_fail bad' _ "$ui" 2>/dev/null)"

echo "=== TEST F: commands that cannot run ==="
for view in human plain; do
  REPORT_VIEW=$view "$pretty" x -- "$tmp/absent" >/dev/null 2>&1
  check "F: missing command, $view" 127 "$?"
  REPORT_VIEW=$view "$pretty" x -- "$tmp/plain.txt" >/dev/null 2>&1
  check "F: not executable, $view" 126 "$?"
done
"$pretty" x "$tmp/ok.sh" >/dev/null 2>&1
check "F: missing -- is a usage error" 2 "$?"

echo ""
echo "=== SUMMARY ==="
echo "PASSED=$pass_count"
echo "FAILED=$fail_count"
if [ "$fail_count" -eq 0 ]; then
  echo "STATUS=OK"
  exit 0
fi
echo "STATUS=FAIL"
exit 1
