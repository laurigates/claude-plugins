#!/usr/bin/env bash
# test-prose-check-ai-tells.sh -- the AvoidAIWriting allowlist (#3823).
#
# A vale rule that never fires looks exactly like clean prose, and these rules
# come from a release Renovate bumps, where a rule can be renamed or emptied. So
# every rule the default config enables must fire on ai-tells-control.md, under
# both configs, except where the letter config says NO.
#
# Needs vale and its fetched packages. Without them prose-check.sh falls back to
# the House rules alone, and this test skips.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
STYLES="$(cd "$SKILL_DIR/../../styles" && pwd)"
CHECK="$SKILL_DIR/scripts/prose-check.sh"
CONTROL="$SKILL_DIR/fixtures/ai-tells-control.md"

if ! command -v vale >/dev/null 2>&1 && [ ! -x "$HOME/.local/bin/vale" ]; then
    echo "SKIP: vale not on PATH; the rules under test cannot run"
    exit 0
fi

pass=0
fail=0
ok() { pass=$((pass + 1)); echo "PASS: $1"; }
ko() { fail=$((fail + 1)); echo "FAIL: $1"; }

# check_config KIND INI -- each rule in INI fires on the control, or is NO.
check_config() {
    local kind="$1" ini="$2" out rule level fired=0 silent=0
    out="$(PROSE_CHECK_AUTO_INSTALL=0 bash "$CHECK" --kind "$kind" "$CONTROL" 2>/dev/null)"
    case "$out" in
        *"VALE_PACKAGES=house-only"*)
            echo "SKIP: $kind: vale packages could not be fetched"
            return ;;
    esac
    while read -r rule level; do
        case "$out" in
            *":$rule:"*)
                if [ "$level" = "NO" ]; then ko "$kind: $rule is off but fired"; else fired=$((fired + 1)); fi ;;
            *)
                if [ "$level" = "NO" ]; then silent=$((silent + 1)); else ko "$kind: $rule did not fire"; fi ;;
        esac
    done < <(sed -n 's/^\(AvoidAIWriting\.[A-Za-z0-9]*\) *= *\([A-Za-z]*\).*/\1 \2/p' "$ini")
    if [ "$fired" -gt 0 ]; then ok "$kind: $fired rules fired, $silent are off"; else ko "$kind: no rule fired"; fi
}

check_config doc "$STYLES/.vale.ini"
check_config letter "$STYLES/letter.vale.ini"

echo
echo "Passed: $pass, Failed: $fail"
[ "$fail" -eq 0 ]
