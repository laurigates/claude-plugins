#!/usr/bin/env bash
# Regression tests for prose-house-style-nudge.sh, with a stub checker.
#
# Pins the two defects that made the nudge invisible: the sibling plugin was
# looked up at a path that did not exist, and the Write/Edit hint went into an
# extra updatedToolOutput key that the harness drops.
#
# Run: bash plugins/hooks-plugin/hooks/test-prose-house-style-nudge.sh
set -euo pipefail

HOOK="$(cd "$(dirname "$0")" && pwd)/prose-house-style-nudge.sh"
command -v jq >/dev/null 2>&1 || { echo "SKIP: jq not installed"; exit 0; }
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
PASS=0
FAIL=0
check() { # name expected actual
    if [ "$2" = "$3" ]; then PASS=$((PASS + 1)); else
        FAIL=$((FAIL + 1)); printf 'FAIL: %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3"
    fi
}

REL=skills/prose-check/scripts/prose-check.sh
for d in repo/plugins/prose-plugin cache/prose-plugin/1.0.0; do
    mkdir -p "$WORK/$d/$(dirname "$REL")"
    cat >"$WORK/$d/$REL" <<'SH'
#!/usr/bin/env bash
printf '=== PROSE CHECK ===\nISSUE_COUNT=1\n  - SEVERITY=CANDIDATE x:1:1:House.Hedge:hedge\n'
SH
    chmod +x "$WORK/$d/$REL"
done
mkdir -p "$WORK/repo/plugins/hooks-plugin" "$WORK/cache/hooks-plugin/2.0.0"
echo text >"$WORK/a.md"

run() { # plugin_root json
    CLAUDE_HOOKS_ENABLE_PROSE_CHECK=1 CLAUDE_PLUGIN_ROOT="$1" CLAUDE_PROJECT_DIR="$WORK/none" bash "$HOOK" <<<"$2"
}
write=$(jq -nc --arg f "$WORK/a.md" '{tool_name: "Write", tool_input: {file_path: $f}, tool_response: {type: "create", filePath: $f}}')

for root in repo/plugins/hooks-plugin cache/hooks-plugin/2.0.0; do
    out=$(run "$WORK/$root" "$write")
    check "$root: Write hint is additionalContext" "true" \
        "$(jq '.hookSpecificOutput.additionalContext // "" | contains("House.Hedge")' <<<"$out")"
    check "$root: Write output not replaced" "null" "$(jq '.hookSpecificOutput.updatedToolOutput' <<<"$out")"
done

bash_in=$(jq -nc --arg c "gh pr create --body-file $WORK/a.md" \
    '{tool_name: "Bash", tool_input: {command: $c}, tool_response: {stdout: "url", stderr: "", interrupted: false, isImage: false}}')
out=$(run "$WORK/repo/plugins/hooks-plugin" "$bash_in")
check "Bash hint is appended to stdout" "true" \
    "$(jq '.hookSpecificOutput.updatedToolOutput.stdout | startswith("url") and contains("House.Hedge")' <<<"$out")"
check "Bash output keeps its shape" "false" "$(jq '.hookSpecificOutput.updatedToolOutput.interrupted' <<<"$out")"

check "opt-in: silent when unset" "" \
    "$(env -u CLAUDE_HOOKS_ENABLE_PROSE_CHECK CLAUDE_PLUGIN_ROOT="$WORK/repo/plugins/hooks-plugin" bash "$HOOK" <<<"$write")"
check "no checker: silent" "" "$(run "$WORK/none" "$write")"

echo "PASS=$PASS FAIL=$FAIL"
[ "$FAIL" -eq 0 ]
