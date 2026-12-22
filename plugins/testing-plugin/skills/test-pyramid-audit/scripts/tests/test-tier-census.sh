#!/usr/bin/env bash
# Regression test for plugins/testing-plugin/skills/test-pyramid-audit/scripts/tier_census.py
#
# Pins:
#   A. classification by path segment, filename and import (e2e, contract,
#      integration, unit), and per-language case counting
#   B. shape names: pyramid, cone (ice-cream cone), hourglass
#   C. a Python Playwright *library* import is integration, not e2e; the
#      @playwright/test runner is e2e
#   D. pruned dirs (node_modules, .venv) are not scanned
#   E. an empty tree is STATUS=WARN SHAPE=none, and every output satisfies the
#      structured-output contract
#   F. a Rust tests/ helper with no #[test] is not counted as a test file
#   G. an unknown flag or a second path is a usage error, exit 2
#
# Run: bash plugins/testing-plugin/skills/test-pyramid-audit/scripts/tests/test-tier-census.sh
set -uo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
census="$here/../tier_census.py"
repo_root="$(cd "$here/../../../../../.." && pwd)"
contract="$repo_root/scripts/check-structured-output-contract.sh"

PASS=0
FAIL=0
check() { if [ "$2" = true ]; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); echo "FAIL: $1" >&2; fi; }
has() { grep -qx -- "$2" <<<"$1" && echo true || echo false; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
put() { mkdir -p "$(dirname "$tmp/$1")"; printf '%s\n' "$2" > "$tmp/$1"; }
run() { OUT="$(python3 -I "$census" "$1" 2>&1)"; RC=$?; }
valid() { printf '%s\n' "$1" | bash "$contract" --validate - >/dev/null 2>&1 && echo true || echo false; }

# --- A + B: a healthy pyramid --------------------------------------------------
echo "=== A/B: classification and pyramid shape ==="
put pyr/tests/unit/test_calc.py $'def test_a():\n    pass\ndef test_b():\n    pass\nasync def test_c():\n    pass'
put pyr/src/util.test.ts $'it("x", () => {})\ntest("y", () => {})\nit.each([1])("z", () => {})'
put pyr/pkg/calc_test.go $'func TestAdd(t *testing.T) {}\nfunc TestSub(t *testing.T) {}'
put pyr/tests/integration/test_db.py $'def test_roundtrip():\n    pass'
put pyr/tests/test_repo.py $'import pytest\n@pytest.mark.integration\ndef test_query():\n    pass'
put pyr/tests/contract/test_consumer.py $'from pact import Consumer\ndef test_get_user():\n    pass'
put pyr/e2e/login.spec.ts $'import { test } from "@playwright/test"\ntest("login", async () => {})'
run "$tmp/pyr"
check "pyramid exits 0" "$([ "$RC" -eq 0 ] && echo true || echo false)"
check "unit files = 3" "$(has "$OUT" UNIT_FILES=3)"
check "unit cases = 3 py + 3 ts + 2 go" "$(has "$OUT" UNIT_CASES=8)"
check "integration by segment and marker" "$(has "$OUT" INTEGRATION_FILES=2)"
check "contract by segment" "$(has "$OUT" CONTRACT_FILES=1)"
check "e2e by segment" "$(has "$OUT" E2E_FILES=1)"
check "shape pyramid" "$(has "$OUT" SHAPE=pyramid)"
check "pyramid STATUS=OK" "$(has "$OUT" STATUS=OK)"
check "pyramid output satisfies the contract" "$(valid "$OUT")"

echo "=== B: ice-cream cone ==="
put cone/tests/test_one.py $'def test_one():\n    pass'
put cone/cypress/e2e/flow.cy.ts $'import "cypress"\nit("a", () => { cy.visit("/") })\nit("b", () => {})\nit("c", () => {})'
run "$tmp/cone"
check "cone named" "$(has "$OUT" SHAPE=cone)"
check "cone is WARN" "$(has "$OUT" STATUS=WARN)"
check "cone REASON names the shape" "$(has "$OUT" 'REASON=shape is cone')"
check "cone output satisfies the contract" "$(valid "$OUT")"

echo "=== B: hourglass ==="
put hg/tests/test_u.py $'def test_1():\n    pass\ndef test_2():\n    pass\ndef test_3():\n    pass'
put hg/e2e/test_flow.py $'def test_x():\n    pass\ndef test_y():\n    pass'
run "$tmp/hg"
check "hourglass named" "$(has "$OUT" SHAPE=hourglass)"
check "hourglass is WARN" "$(has "$OUT" STATUS=WARN)"

# --- C: browser library vs browser test runner ---------------------------------
echo "=== C: Python playwright import is integration ==="
put pw/tests/test_browser.py $'from playwright.async_api import async_playwright\ndef test_fetch():\n    pass'
put pw/tests/test_unit.py $'def test_u():\n    pass\ndef test_v():\n    pass'
run "$tmp/pw"
check "python playwright is integration" "$(has "$OUT" INTEGRATION_FILES=1)"
check "python playwright is not e2e" "$(has "$OUT" E2E_FILES=0)"

# --- D: pruned dirs -------------------------------------------------------------
echo "=== D: node_modules and .venv are pruned ==="
put pr/tests/test_a.py $'def test_a():\n    pass'
put pr/node_modules/lib/x.test.js $'it("x", () => {})'
put pr/.venv/lib/test_y.py $'def test_y():\n    pass'
run "$tmp/pr"
check "only the real test file is counted" "$(has "$OUT" UNIT_FILES=1)"

# --- E: empty tree ----------------------------------------------------------------
echo "=== E: empty tree ==="
mkdir -p "$tmp/empty/src"
run "$tmp/empty"
check "empty exits 0" "$([ "$RC" -eq 0 ] && echo true || echo false)"
check "empty is SHAPE=none" "$(has "$OUT" SHAPE=none)"
check "empty is WARN" "$(has "$OUT" STATUS=WARN)"
check "empty output satisfies the contract" "$(valid "$OUT")"

echo "=== --json ==="
J="$(python3 -I "$census" "$tmp/pyr" --json)"
check "--json parses and carries shape" "$(python3 -c 'import json,sys; print(str(json.loads(sys.argv[1])["shape"]=="pyramid").lower())' "$J")"

# --- F: Rust helpers ---------------------------------------------------------------
echo "=== F: Rust tests/ helper ==="
put rs/tests/common.rs $'pub fn setup() {}'
put rs/tests/api.rs $'mod common;\n#[test]\nfn a() {}\n#[tokio::test]\nasync fn b() {}'
run "$tmp/rs"
check "helper is not a test file" "$(has "$OUT" UNIT_FILES=1)"
check "only real cases are counted" "$(has "$OUT" UNIT_CASES=2)"

# --- G: usage errors ----------------------------------------------------------------
echo "=== G: usage errors ==="
python3 -I "$census" "$tmp/pyr" --jsn >/dev/null 2>&1; RC=$?
check "unknown flag exits 2" "$([ "$RC" -eq 2 ] && echo true || echo false)"
python3 -I "$census" -h >/dev/null 2>&1; RC=$?
check "-h is not taken as a path" "$([ "$RC" -eq 2 ] && echo true || echo false)"
python3 -I "$census" "$tmp/pyr" "$tmp/pr" >/dev/null 2>&1; RC=$?
check "a second path exits 2" "$([ "$RC" -eq 2 ] && echo true || echo false)"

echo ""
echo "Passed: $PASS  Failed: $FAIL"
[ "$FAIL" -eq 0 ]
