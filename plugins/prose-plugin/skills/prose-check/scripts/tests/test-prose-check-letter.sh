#!/usr/bin/env bash
# test-prose-check-letter.sh -- regression test for `prose-check.sh --kind letter`.
#
# The house rubric encodes one register. Scored against it, a warm cold-contact
# letter is penalised for the words that make it warm: on three real drafts
# (genealogy repo, 2026-12-22) the clinical versions scored ISSUE_COUNT=0 and the
# warmed versions scored 6 -- write-good.So, TooWordy on "it was"/"it is", and
# House.Filler on "rather". `--kind letter` drops those terseness rules.
#
# Two halves, and the second is the one that matters:
#   1. the warm fixture is clean under `letter` and NOT clean under `doc`
#      -- without the doc control, a config that disabled every rule would pass
#   2. the three tics still fire under `letter`
#
# Only the vale layer is asserted, so unlike the email test this does not need uv.
#
# Substring tests use `case`, not `grep -q`: under `set -o pipefail` a writer
# piped into `grep -q` takes SIGPIPE when grep exits on its first match, which
# makes the pipeline's status 141 and the assertion flaky (repo hook #2715).

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
CHECK="$SKILL_DIR/scripts/prose-check.sh"
WARM="$SKILL_DIR/fixtures/letter-warm-control.txt"
TIC="$SKILL_DIR/fixtures/letter-tic-control.txt"

if ! command -v vale >/dev/null 2>&1 && [ ! -x "$HOME/.local/bin/vale" ]; then
    echo "SKIP: vale not on PATH; the rules under test cannot run"
    exit 0
fi

pass=0
fail=0
ok() { pass=$((pass + 1)); echo "PASS: $1"; }
ko() { fail=$((fail + 1)); echo "FAIL: $1"; }

# vale_issues KIND FILE -- the vale section's ISSUE_COUNT, or empty.
vale_issues() {
    bash "$CHECK" --kind "$1" "$2" 2>/dev/null | awk '
        /^=== VALE ===/ { in_vale = 1 }
        /^=== END VALE ===/ { in_vale = 0 }
        in_vale && /^ISSUE_COUNT=/ { sub(/^ISSUE_COUNT=/, ""); print; exit }
    '
}

warm_letter="$(vale_issues letter "$WARM")"
warm_doc="$(vale_issues doc "$WARM")"
tic_out="$(bash "$CHECK" --kind letter "$TIC" 2>/dev/null)"

# --- half 1: the warm draft, and the doc control that gives it meaning -------
if [ "$warm_letter" = "0" ]; then
    ok "warm letter is clean under --kind letter"
else
    ko "warm letter should be clean under --kind letter (got ${warm_letter:-none})"
fi

# The control: if this is also 0 the fixture has nothing the kind could suppress,
# so half 1 proves nothing. A regression in the fixture surfaces here, not above.
if [ -n "$warm_doc" ] && [ "$warm_doc" -gt 0 ]; then
    ok "doc control: the same draft is flagged under --kind doc ($warm_doc)"
else
    ko "doc control: warm draft should be flagged under --kind doc (got ${warm_doc:-none}); fixture no longer exercises the terseness rules"
fi

# --- half 2: the tics must survive the kind ----------------------------------
case "$tic_out" in *House.SignificanceAssertion*) found=1 ;; *) found=0 ;; esac
if [ "$found" -eq 1 ]; then
    ok "significance-assertion still fires under --kind letter"
else
    ko "significance-assertion should still fire under --kind letter"
fi

case "$tic_out" in *House.ThroatClearing*) found=1 ;; *) found=0 ;; esac
if [ "$found" -eq 1 ]; then
    ok "throat-clearing still fires under --kind letter"
else
    ko "throat-clearing should still fire under --kind letter"
fi

case "$tic_out" in "KIND=letter"*|*$'\n'"KIND=letter"*) found=1 ;; *) found=0 ;; esac
if [ "$found" -eq 1 ]; then
    ok "rollup reports KIND=letter"
else
    ko "rollup should report KIND=letter"
fi

echo "PASSED=$pass FAILED=$fail"
[ "$fail" -eq 0 ]
