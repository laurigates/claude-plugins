#!/usr/bin/env bash
# Regression tests for scripts/check-prose-house-style.sh.
#
# Run: bash scripts/tests/test-check-prose-house-style.sh
# Exit 0 = all tests pass, Exit 1 = failures
#
# Every invariant is PAIRED: a clean fixture that must pass beside a broken one
# that must fail. A guard that only ever sees green output is indistinguishable
# from a guard that cannot fire -- an all-green run asserts nothing on its own.
#
# The fixture is a COPY OF THE REAL ARTEFACTS, not a retyped stand-in. A
# hand-written imitation of SignificanceAssertion.yml would test the imitation;
# copying plugins/prose-plugin/ and plugins/hooks-plugin/ wholesale means these cases exercise
# the files that actually ship.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
GUARD="$SCRIPT_DIR/check-prose-house-style.sh"
PASS=0
FAIL=0

WORK=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
if [ -z "$WORK" ] || [ ! -d "$WORK" ]; then echo "bad sandbox dir" >&2; exit 1; fi
trap 'rm -rf "$WORK"' EXIT

# seed ROOT -- a pristine copy of the real artefacts the guard inspects.
seed() {
    local root="$1"
    rm -rf "$root"
    mkdir -p "$root/scripts" "$root/plugins"
    cp -R "$REPO_ROOT/plugins/prose-plugin" "$root/plugins/prose-plugin"
    cp -R "$REPO_ROOT/plugins/hooks-plugin" "$root/plugins/hooks-plugin"
    cp "$GUARD" "$root/scripts/"
}

# expect NAME EXPECTED_STATUS ROOT
expect() {
    local name="$1" want="$2" root="$3" got
    got=$("$GUARD" "$root" 2>&1 | sed -n 's/^STATUS=//p' | head -1)
    if [ "$got" = "$want" ]; then
        PASS=$((PASS + 1))
        echo "PASS: $name (STATUS=$got)"
    else
        FAIL=$((FAIL + 1))
        echo "FAIL: $name — wanted STATUS=$want, got STATUS=${got:-<none>}"
        "$GUARD" "$root" 2>&1 | sed -n '/^ISSUES:/,$p' | head -6
    fi
}

# --- baseline: the shipped tree is clean -----------------------------------
expect "shipped tree passes" OK "$REPO_ROOT"

# --- 1. a significance marker dropped from the vale rule -------------------
R="$WORK/sig"; seed "$R"
grep -v 'precisely why' "$R/plugins/prose-plugin/styles/House/SignificanceAssertion.yml" > "$R/tmp" \
    && mv "$R/tmp" "$R/plugins/prose-plugin/styles/House/SignificanceAssertion.yml"
expect "dropped significance marker is caught" ERROR "$R"

# --- 2. vale rule and script layer drift apart -----------------------------
# The rule keeps all four markers but the script loses one. Both layers encode
# the same list; a guard that only checked one would miss this.
R="$WORK/drift"; seed "$R"
sed 's/|precisely why//' "$R/plugins/prose-plugin/skills/prose-check/scripts/positional-tics.py" > "$R/tmp" \
    && mv "$R/tmp" "$R/plugins/prose-plugin/skills/prose-check/scripts/positional-tics.py"
expect "vale/script marker drift is caught" ERROR "$R"

# --- 3. E-Prime re-enabled --------------------------------------------------
R="$WORK/eprime"; seed "$R"
grep -v 'write-good.E-Prime = NO' "$R/plugins/prose-plugin/styles/.vale.ini" > "$R/tmp" \
    && mv "$R/tmp" "$R/plugins/prose-plugin/styles/.vale.ini"
expect "E-Prime disable removed is caught" ERROR "$R"

# --- 4. third-party styles loaded wholesale --------------------------------
# The measured failure this prevents: BasedOnStyles = write-good produced 37
# E-Prime alerts out of 47 on communication.md.
R="$WORK/wholesale"; seed "$R"
sed 's/^BasedOnStyles = House$/BasedOnStyles = House, write-good, proselint/' \
    "$R/plugins/prose-plugin/styles/.vale.ini" > "$R/tmp" \
    && mv "$R/tmp" "$R/plugins/prose-plugin/styles/.vale.ini"
expect "wholesale write-good load is caught" ERROR "$R"

# --- 4b. the two full configs disagree about AvoidAIWriting ------------------
R="$WORK/pkgdrift"; seed "$R"
sed '/^Packages/s#/v[0-9.]*/#/v0.0.1/#' "$R/plugins/prose-plugin/styles/letter.vale.ini" > "$R/tmp" \
    && mv "$R/tmp" "$R/plugins/prose-plugin/styles/letter.vale.ini"
expect "a package version bumped in one config only is caught" ERROR "$R"

R="$WORK/ruledrift"; seed "$R"
grep -v '^AvoidAIWriting.Sycophancy' "$R/plugins/prose-plugin/styles/letter.vale.ini" > "$R/tmp" \
    && mv "$R/tmp" "$R/plugins/prose-plugin/styles/letter.vale.ini"
expect "an AvoidAIWriting rule missing from the letter config is caught" ERROR "$R"

# --- 5. a House rule loses its link: back to the owning rule ---------------
R="$WORK/link"; seed "$R"
grep -v '^link:' "$R/plugins/prose-plugin/styles/House/Filler.yml" > "$R/tmp" \
    && mv "$R/tmp" "$R/plugins/prose-plugin/styles/House/Filler.yml"
expect "missing link: is caught" ERROR "$R"

# --- 6. the hard-wrap join removed from the script -------------------------
# Without it pysbd splits on every newline and communication.md measures 78
# sentences / 8.2 mean words instead of 46 / 15.2. Plausible, and wrong.
R="$WORK/unwrap"; seed "$R"
sed 's/join(s.strip() for s in buf)/join(buf)/' \
    "$R/plugins/prose-plugin/skills/prose-check/scripts/positional-tics.py" > "$R/tmp" \
    && mv "$R/tmp" "$R/plugins/prose-plugin/skills/prose-check/scripts/positional-tics.py"
expect "removed hard-wrap join is caught" ERROR "$R"

# --- 7. the hook turned into a blocker -------------------------------------
R="$WORK/block"; seed "$R"
printf '\nexit 2\n' >> "$R/plugins/hooks-plugin/hooks/prose-house-style-nudge.sh"
expect "hook that blocks is caught" ERROR "$R"

# --- 8. the hook deregistered from the manifest ----------------------------
R="$WORK/unreg"; seed "$R"
grep -v 'prose-house-style-nudge.sh' "$R/plugins/hooks-plugin/.claude-plugin/plugin.json" > "$R/tmp" \
    && mv "$R/tmp" "$R/plugins/hooks-plugin/.claude-plugin/plugin.json"
expect "unregistered hook is caught" ERROR "$R"

# --- 9. candidates-not-verdicts framing dropped ----------------------------
R="$WORK/verdicts"; seed "$R"
grep -v 'FINDINGS_ARE=candidates_for_judgment_not_defects' \
    "$R/plugins/prose-plugin/skills/prose-check/scripts/prose-check.sh" > "$R/tmp" \
    && mv "$R/tmp" "$R/plugins/prose-plugin/skills/prose-check/scripts/prose-check.sh"
expect "dropped candidates-not-verdicts marker is caught" ERROR "$R"

# --- 10. a House rule that fires on nothing --------------------------------
# The defect this catches actually shipped: TicketPlaceholder's five `raw:`
# entries were concatenated by vale into one impossible pattern instead of being
# OR'd, so the rule matched nothing and its output was identical to a clean
# document. Token-presence checks pass on such a rule; only running it does not.
#
# Requires vale. Without it the guard reports RULES_EXERCISED=skipped_no_vale
# and cannot fire, so asserting ERROR here would be asserting the tool's absence.
if command -v vale >/dev/null 2>&1; then
    R="$WORK/silent"; seed "$R"
    sed 's/^  - somewhat$/  - zzzzznevermatches/; /^  - arguably$/d; /^  - it could be said that$/d; /^  - in a sense$/d' \
        "$R/plugins/prose-plugin/styles/House/Hedge.yml" > "$R/tmp" \
        && mv "$R/tmp" "$R/plugins/prose-plugin/styles/House/Hedge.yml"
    expect "House rule that matches nothing is caught" ERROR "$R"
else
    echo "SKIP: House rule that matches nothing — vale not on PATH"
fi

# --- 10b. a skill-prose claim relocated into references/ -------------------
# PAIRED. The split moves reference sections into `references/*.md`; a guard
# that read only SKILL.md + REFERENCE.md went red on a relocation that lost
# nothing (moved), and the same token deleted outright must still fail (gone).
R="$WORK/moved"; seed "$R"
P="$R/plugins/prose-plugin/skills/prose-check"
mkdir -p "$P/references"
grep -i 'hard wrap' "$P/REFERENCE.md" > "$P/references/unwrapping.md"
grep -vi 'hard wrap' "$P/REFERENCE.md" > "$R/tmp" && mv "$R/tmp" "$P/REFERENCE.md"
expect "a claim relocated into references/*.md still passes" OK "$R"

R="$WORK/gone"; seed "$R"
P="$R/plugins/prose-plugin/skills/prose-check"
grep -vi 'hard wrap' "$P/REFERENCE.md" > "$R/tmp" && mv "$R/tmp" "$P/REFERENCE.md"
expect "the same claim deleted outright is caught" ERROR "$R"

# --- 11. an unmodified copy still passes -----------------------------------
# The negative control for every case above: if a pristine copy of the tree
# failed, the failures above would prove nothing about the specific break.
R="$WORK/clean"; seed "$R"
expect "pristine copy still passes" OK "$R"

# --- 12. REASON= contract (#2760) ------------------------------------------
# A failing fixture names its first finding; a passing one carries no REASON=;
# both blocks satisfy check-structured-output-contract.sh --validate.
CONTRACT="$REPO_ROOT/scripts/check-structured-output-contract.sh"
out_fail="$("$GUARD" "$WORK/sig" 2>&1)"
out_ok="$("$GUARD" "$WORK/clean" 2>&1)"
if grep -qxF 'REASON=missing_token: plugins/prose-plugin/styles/House/SignificanceAssertion.yml: significance marker dropped from the vale rule' <<<"$out_fail"; then
    PASS=$((PASS + 1)); echo "PASS: failing fixture emits REASON= naming the first finding"
else
    FAIL=$((FAIL + 1)); echo "FAIL: failing fixture REASON= missing or wrong"; grep '^REASON=' <<<"$out_fail"
fi
if grep -q '^REASON=' <<<"$out_ok"; then
    FAIL=$((FAIL + 1)); echo "FAIL: passing fixture must not emit REASON="
else
    PASS=$((PASS + 1)); echo "PASS: passing fixture carries no REASON="
fi
# Two breaks at once (a dropped marker and E-Prime re-enabled): REASON= counts the rest.
R="$WORK/two"; seed "$R"
grep -v 'precisely why' "$R/plugins/prose-plugin/styles/House/SignificanceAssertion.yml" > "$R/tmp" \
    && mv "$R/tmp" "$R/plugins/prose-plugin/styles/House/SignificanceAssertion.yml"
grep -v 'write-good.E-Prime = NO' "$R/plugins/prose-plugin/styles/.vale.ini" > "$R/tmp" \
    && mv "$R/tmp" "$R/plugins/prose-plugin/styles/.vale.ini"
out_two="$("$GUARD" "$R" 2>&1)"
if grep -q '^REASON=.* (+[1-9][0-9]* more)$' <<<"$out_two" \
   && printf '%s\n' "$out_two" | bash "$CONTRACT" --validate - >/dev/null 2>&1; then
    PASS=$((PASS + 1)); echo "PASS: two findings -> REASON= carries (+N more) and the block validates"
else
    FAIL=$((FAIL + 1)); echo "FAIL: two findings should yield a contract-valid REASON= with (+N more)"; grep '^REASON=\|^ISSUE_COUNT' <<<"$out_two"
fi
# Every ISSUES row carries a TYPE= naming its finding class, and REASON= opens
# with the first row's TYPE (#3165). One fixture per class the cases above build.
type_cases=(
    "sig:missing_token"
    "drift:marker_drift"
    "eprime:missing_token"
    "wholesale:third_party_style_loaded"
    "pkgdrift:package_drift"
    "ruledrift:allowlist_drift"
    "link:missing_rule_link"
    "block:blocking_hook"
    "gone:missing_token"
)
command -v jq >/dev/null 2>&1 && type_cases+=("unreg:unregistered_hook")
for tc in "${type_cases[@]}"; do
    fx="${tc%%:*}" want="${tc#*:}"
    out_tc="$("$GUARD" "$WORK/$fx" 2>&1)"
    if grep -q "^REASON=$want: " <<<"$out_tc" \
       && grep -q "^  - SEVERITY=ERROR TYPE=$want FILE=" <<<"$out_tc" \
       && ! grep -q '^  - SEVERITY=ERROR FILE=' <<<"$out_tc" \
       && printf '%s\n' "$out_tc" | bash "$CONTRACT" --validate - >/dev/null 2>&1; then
        PASS=$((PASS + 1)); echo "PASS: $fx fixture -> TYPE=$want row and REASON= prefix"
    else
        FAIL=$((FAIL + 1)); echo "FAIL: $fx fixture should yield TYPE=$want rows and a REASON=$want: prefix"
        grep '^REASON=\|^  - ' <<<"$out_tc" | head -4
    fi
done
# A missing file is its own class, distinct from a missing token.
R="$WORK/nofile"; seed "$R"
rm -f "$R/plugins/prose-plugin/styles/House/MeanSentenceLength.yml"
out_nf="$("$GUARD" "$R" 2>&1)"
if grep -q '^  - SEVERITY=ERROR TYPE=missing_file FILE=plugins/prose-plugin/styles/House/MeanSentenceLength.yml MSG=missing file (' <<<"$out_nf"; then
    PASS=$((PASS + 1)); echo "PASS: missing file -> TYPE=missing_file row"
else
    FAIL=$((FAIL + 1)); echo "FAIL: missing file should yield a TYPE=missing_file row"; grep '^REASON=\|^  - ' <<<"$out_nf" | head -4
fi
for pair in "failing:$out_fail" "passing:$out_ok"; do
    if printf '%s\n' "${pair#*:}" | bash "$CONTRACT" --validate - >/dev/null 2>&1; then
        PASS=$((PASS + 1)); echo "PASS: ${pair%%:*} output satisfies the structured-output contract"
    else
        FAIL=$((FAIL + 1)); echo "FAIL: ${pair%%:*} output rejected by check-structured-output-contract.sh --validate"
    fi
done

echo
echo "PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ] || exit 1
