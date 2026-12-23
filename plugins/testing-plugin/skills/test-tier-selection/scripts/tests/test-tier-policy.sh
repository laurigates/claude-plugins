#!/usr/bin/env bash
# Golden test for plugins/testing-plugin/skills/test-tier-selection: the tiers its
# decision matrix picks for each change type, against an encoded pyramid policy.
#
# Pins:
#   A. golden: every matrix row's Unit / Integration / E2E verdict equals
#      ../../tier-policy.tsv, row for row, in order
#   B. policy invariants that hold whatever the TSV says, so the matrix and the
#      TSV cannot drift together away from the pyramid:
#        - Unit is Required on every row
#        - E2E is Required only on rows naming a critical journey's wiring
#          (auth, session, routing, journey), and on at least one such row
#        - logic-only changes (single function fix, logic-only feature) skip
#          integration and E2E
#   C. the escalation text keeps "E2E is never required only because it is a
#      PR" and "a high-level failure with no lower-level failure means a lower
#      test is missing"
#   D. the pre-fix matrix (E2E Required for multi-file features, API, UI and
#      database changes) fails B, so the invariants have teeth
#
# Deterministic: parses the skill's markdown table, no model run. The model-run
# counterpart is ../../evals.json (graded by grade_deterministic.py).
#
# Run: bash plugins/testing-plugin/skills/test-tier-selection/scripts/tests/test-tier-policy.sh
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
skill_dir="$(cd "$here/../.." && pwd)"
skill_md="$skill_dir/SKILL.md"
policy="$skill_dir/tier-policy.tsv"

PASS=0
FAIL=0
check() { if [ "$2" = true ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); echo "FAIL: $1" >&2; fi; }

tmp="$(mktemp -d)"
[ -n "$tmp" ] && [ -d "$tmp" ] || { echo "mktemp failed" >&2; exit 1; }
trap 'rm -rf "$tmp"' EXIT

# Prints one ISSUE line per violation; nothing when the matrix conforms.
# $1 = SKILL.md, $2 = policy TSV (or /dev/null to check invariants only).
policy_issues() {
  python3 -I - "$1" "$2" <<'PY'
import re, sys

skill, policy = sys.argv[1], sys.argv[2]
VERDICT = re.compile(r"^(Required|Skip|Optional|Run if|Only if)\b")
JOURNEY = re.compile(r"auth|session|routing|journey", re.I)
LOGIC_ONLY = re.compile(r"single function fix|logic only", re.I)

lines = open(skill, encoding="utf-8").read().splitlines()
rows, in_table = [], False
for line in lines:
    if line.startswith("| Change Type"):
        in_table = True
        continue
    if in_table:
        if not line.startswith("|"):
            break
        cells = [c.strip() for c in line.strip("|").split("|")]
        if set(cells[0]) <= set("-: "):
            continue
        if len(cells) != 4:
            print(f"ISSUE malformed_row\t{line}")
            continue
        verdicts = []
        for cell in cells[1:4]:
            m = VERDICT.match(cell)
            verdicts.append(m.group(1) if m else "UNPARSED:" + cell)
        rows.append((cells[0], *verdicts))

if not rows:
    print("ISSUE matrix_missing")
    sys.exit(0)

for change, unit, integ, e2e in rows:
    if unit != "Required":
        print(f"ISSUE unit_not_required\t{change}\t{unit}")
    if e2e == "Required" and not JOURNEY.search(change):
        print(f"ISSUE e2e_required_off_journey\t{change}")
    if LOGIC_ONLY.search(change) and (integ != "Skip" or e2e != "Skip"):
        print(f"ISSUE logic_only_escalated\t{change}\t{integ}\t{e2e}")
    for v in (unit, integ, e2e):
        if v.startswith("UNPARSED:"):
            print(f"ISSUE unparsed_cell\t{change}\t{v[9:]}")
if not any(r[3] == "Required" and JOURNEY.search(r[0]) for r in rows):
    print("ISSUE no_journey_row")

if policy != "/dev/null":
    want = [tuple(l.split("\t")) for l in open(policy, encoding="utf-8").read().splitlines()
            if l and not l.startswith("#")]
    if len(want) != len(rows):
        print(f"ISSUE row_count\twant={len(want)}\tgot={len(rows)}")
    for w, g in zip(want, rows):
        if w != g:
            print("ISSUE golden_mismatch\t" + " | ".join(g) + "\twant: " + " | ".join(w))
PY
  # A parser crash prints nothing on stdout, which would read as "no issues".
  [ "${PIPESTATUS[0]}" -eq 0 ] || echo "ISSUE parser_failed"
}

# --- A + B: the shipped skill ----------------------------------------------
echo "=== A/B: shipped matrix against tier-policy.tsv and the invariants ==="
OUT="$(policy_issues "$skill_md" "$policy")"
[ -n "$OUT" ] && printf '%s\n' "$OUT" >&2
check "shipped matrix has no policy issues" "$([ -z "$OUT" ] && echo true || echo false)"
rows="$(grep -cv '^#' "$policy")"
check "policy encodes 9 change types" "$([ "$rows" = 9 ] && echo true || echo false)"

# --- C: escalation text ----------------------------------------------------
echo "=== C: escalation text ==="
check "E2E never only because it is a PR" "$(grep -q 'Never only "because it is a PR"' "$skill_md" && echo true || echo false)"
check "high-level failure means a missing lower test" "$(grep -q 'A high-level failure with no lower-level failure' "$skill_md" && echo true || echo false)"

# --- D: the pre-fix matrix fails the invariants ----------------------------
echo "=== D: pre-fix matrix is rejected ==="
cat > "$tmp/prefix.md" <<'EOF'
| Change Type | Unit | Integration | E2E |
|-------------|------|-------------|-----|
| Single function fix | Required | Skip | Skip |
| New feature (1 file) | Required | Required | Skip |
| Multi-file feature | Required | Required | Required |
| Refactoring | Required | Required | Optional |
| API changes | Required | Required | Required |
| UI changes | Required | Optional | Required |
| Bug fix (isolated) | Required | Optional | Skip |
| Database changes | Required | Required | Required |
| Config changes | Required | Required | Optional |
EOF
OUT="$(policy_issues "$tmp/prefix.md" /dev/null)"
for change in "Multi-file feature" "API changes" "UI changes" "Database changes"; do
  check "pre-fix: E2E Required on '$change' is flagged" \
    "$(grep -qxF "ISSUE e2e_required_off_journey	$change" <<<"$OUT" && echo true || echo false)"
done
check "pre-fix: no journey row is flagged" "$(grep -qx 'ISSUE no_journey_row' <<<"$OUT" && echo true || echo false)"

# --- B: each invariant fires on its own --------------------------------------
echo "=== B: single-invariant fixtures ==="
mk() { printf '| Change Type | Unit | Integration | E2E |\n|---|---|---|---|\n%s\n| Auth / session / routing wiring | Required | Required | Required |\n' "$1" > "$tmp/$2.md"; }
mk '| Single function fix | Optional | Skip | Skip |' unit
check "Unit not Required is flagged" "$(policy_issues "$tmp/unit.md" /dev/null | grep -q '^ISSUE unit_not_required' && echo true || echo false)"
mk '| New feature, logic only | Required | Required | Skip |' logic
check "logic-only change escalated to integration is flagged" "$(policy_issues "$tmp/logic.md" /dev/null | grep -q '^ISSUE logic_only_escalated' && echo true || echo false)"
mk '| UI change | Required | Skip | Maybe |' unparsed
check "unknown verdict is flagged" "$(policy_issues "$tmp/unparsed.md" /dev/null | grep -q '^ISSUE unparsed_cell' && echo true || echo false)"
mk '| API change | Required | Required |' short
check "a row with a missing cell is flagged, not a crash" "$(policy_issues "$tmp/short.md" /dev/null | grep -q '^ISSUE malformed_row' && echo true || echo false)"
mk '| Single function fix | Required | Skip | Skip |' clean
check "a conforming matrix passes" "$([ -z "$(policy_issues "$tmp/clean.md" /dev/null)" ] && echo true || echo false)"

# --- A: golden mismatch fires ----------------------------------------------
echo "=== A: golden drift ==="
sed 's/^\(| UI change, component behaviour | Required (component test) | Skip | \)Only if/\1Optional/' "$skill_md" > "$tmp/drift.md"
check "a changed verdict is a golden mismatch" "$(policy_issues "$tmp/drift.md" "$policy" | grep -q '^ISSUE golden_mismatch' && echo true || echo false)"

echo
echo "Passed: $PASS  Failed: $FAIL"
[ "$FAIL" -eq 0 ]
