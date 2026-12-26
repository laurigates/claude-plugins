#!/usr/bin/env bash
# shellcheck disable=SC2016  # hook fixtures are literal source text
# Regression test for scripts/check-hook-version-marker.sh (#3532).
#
# Pins: a registered hook that can block and neither uses lib/hook-block.sh nor
# sits in the baseline is an ERROR (the planted control); the same hook passes
# once it is baselined or migrated; a baseline entry that is no longer an
# unmarked emitter is an ERROR (the ratchet only goes down); a per-plugin copy
# of the helper that differs from the canonical file is an ERROR, as is a hook
# that calls the helper in a plugin that ships no copy; a hook that only
# sources the helper without calling it is still unmarked; non-blocking and
# unregistered scripts are not judged; an empty tree or a missing canonical
# helper is STATUS=ERROR, never a silent OK; every output block passes the
# structured-output contract; and the live repository passes.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
GUARD="$REPO_ROOT/scripts/check-hook-version-marker.sh"
CONTRACT="$REPO_ROOT/scripts/check-structured-output-contract.sh"
CANONICAL="$REPO_ROOT/plugins/hooks-plugin/hooks/lib/hook-block.sh"

PASS=0
FAIL=0
pass() { echo "PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "FAIL: $1"; FAIL=$((FAIL + 1)); }

TMP_ROOT="$(mktemp -d)"
if [ -z "$TMP_ROOT" ] || [ ! -d "$TMP_ROOT" ]; then
    echo "FATAL: mktemp failed" >&2
    exit 1
fi
trap 'rm -rf "$TMP_ROOT"' EXIT

run_guard() { bash "$GUARD" --project-dir "$1" 2>&1; }
field() { grep -E "^$2=" <<<"$1" | head -1 | cut -d= -f2-; }

# A fresh directory per case, seeded with the canonical helper and an empty
# baseline. (A counter incremented inside $(…) would run in a subshell and hand
# every case the same tree.)
tree() {
    local t
    t="$(mktemp -d "$TMP_ROOT/t.XXXXXX")"
    mkdir -p "$t/plugins/hooks-plugin/hooks/lib" "$t/scripts"
    cp "$CANONICAL" "$t/plugins/hooks-plugin/hooks/lib/hook-block.sh"
    printf '# baseline\n' > "$t/scripts/hook-version-marker-baseline.txt"
    printf '%s\n' "$t"
}

# register <tree> <plugin> <script-rel> [inline|file]: a PreToolUse entry
# running ${CLAUDE_PLUGIN_ROOT}/<script-rel>, inline in plugin.json or in the
# plugin's hooks.json.
register() {
    local t="$1" p="$2" rel="$3" form="${4:-inline}" hooks
    mkdir -p "$t/plugins/$p/.claude-plugin"
    hooks="$(jq -n --arg c "bash \"\${CLAUDE_PLUGIN_ROOT}/$rel\"" \
        '{PreToolUse: [{matcher: "Bash", hooks: [{type: "command", command: $c}]}]}')"
    if [ "$form" = file ]; then
        jq -n --arg n "$p" '{name: $n, version: "1.0.0", hooks: "./hooks.json"}' \
            > "$t/plugins/$p/.claude-plugin/plugin.json"
        jq -n --argjson h "$hooks" '{hooks: $h}' > "$t/plugins/$p/hooks.json"
    else
        jq -n --arg n "$p" --argjson h "$hooks" '{name: $n, version: "1.0.0", hooks: $h}' \
            > "$t/plugins/$p/.claude-plugin/plugin.json"
    fi
}

# Hook bodies.
UNMARKED='#!/usr/bin/env bash
set -euo pipefail
block() {
    echo "$1" >&2
    exit 2
}
block "BLOCKED: no."'
MARKED='#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=lib/hook-block.sh
_lib="$(dirname "${BASH_SOURCE[0]}")/lib"
if [ -r "$_lib/hook-block.sh" ]; then . "$_lib/hook-block.sh"; else hook_block_msg() { printf "%s\n" "$1"; }; fi
block() {
    hook_block_msg "$1" >&2
    exit 2
}
block "BLOCKED: no."'
SOURCED_ONLY='#!/usr/bin/env bash
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib/hook-block.sh"
block() {
    echo "$1" >&2
    exit 2
}
block "BLOCKED: no."'
JSON_DENY="$(cat <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
jq -n '{hookSpecificOutput: {permissionDecision: "deny"}}'
EOF
)"
NUDGE='#!/usr/bin/env bash
set -euo pipefail
echo "consider X" >&2
exit 0'

# put <tree> <plugin> <rel> <body>
put() { mkdir -p "$1/plugins/$2/$(dirname "$3")"; printf '%s\n' "$4" > "$1/plugins/$2/$3"; }
# copy_lib <tree> <plugin>: a per-plugin copy of the canonical helper.
copy_lib() {
    mkdir -p "$1/plugins/$2/hooks/lib"
    cp "$CANONICAL" "$1/plugins/$2/hooks/lib/hook-block.sh"
}
baseline() { printf '%s\n' "$2" >> "$1/scripts/hook-version-marker-baseline.txt"; }

# expect <label> <tree> <status> [issue-type]: also validates the block against
# the structured-output contract.
expect() {
    local out status verdict
    out="$(run_guard "$2")"; status="$(field "$out" STATUS)"
    if [ "$status" != "$3" ]; then
        fail "$1 (STATUS=$status, want $3)"
        printf '%s\n' "$out" | sed 's/^/    /'
        return
    fi
    if [ -n "${4:-}" ] && ! grep -q "TYPE=$4 " <<<"$out"; then
        fail "$1 (no TYPE=$4 in output)"
        printf '%s\n' "$out" | sed 's/^/    /'
        return
    fi
    if ! verdict="$(bash "$CONTRACT" --validate - <<<"$out" 2>&1)"; then
        fail "$1 (output breaks the structured-output contract: $verdict)"
        return
    fi
    pass "$1"
}

# ── The planted control and its fixes ────────────────────────────────────────
T=$(tree); register "$T" x-plugin hooks/guard.sh; put "$T" x-plugin hooks/guard.sh "$UNMARKED"
expect "control: unmarked blocking hook not in the baseline is flagged" "$T" ERROR unmarked_emitter

T=$(tree); register "$T" x-plugin hooks/guard.sh; put "$T" x-plugin hooks/guard.sh "$JSON_DENY"
expect "a JSON deny emitter is a blocking hook too" "$T" ERROR unmarked_emitter

T=$(tree); register "$T" x-plugin hooks/guard.sh file; put "$T" x-plugin hooks/guard.sh "$UNMARKED"
expect "hooks.json registrations are scanned" "$T" ERROR unmarked_emitter

T=$(tree); register "$T" x-plugin hooks/guard.sh; put "$T" x-plugin hooks/guard.sh "$UNMARKED"
baseline "$T" plugins/x-plugin/hooks/guard.sh
expect "a baselined unmarked emitter passes" "$T" OK

T=$(tree); register "$T" x-plugin hooks/guard.sh; put "$T" x-plugin hooks/guard.sh "$MARKED"
copy_lib "$T" x-plugin
expect "clean: a hook using the helper with an identical copy passes" "$T" OK

T=$(tree); register "$T" hooks-plugin hooks/guard.sh; put "$T" hooks-plugin hooks/guard.sh "$MARKED"
expect "clean: a hooks-plugin hook uses the canonical file itself" "$T" OK

T=$(tree); register "$T" x-plugin hooks/guard.sh; put "$T" x-plugin hooks/guard.sh "$SOURCED_ONLY"
copy_lib "$T" x-plugin
expect "sourcing the helper without calling it is still unmarked" "$T" ERROR unmarked_emitter

# ── The ratchet only goes down ───────────────────────────────────────────────
T=$(tree); register "$T" x-plugin hooks/guard.sh; put "$T" x-plugin hooks/guard.sh "$MARKED"
copy_lib "$T" x-plugin; baseline "$T" plugins/x-plugin/hooks/guard.sh
expect "a migrated hook left in the baseline is a stale entry" "$T" ERROR stale_baseline_entry

T=$(tree); baseline "$T" plugins/x-plugin/hooks/gone.sh
register "$T" y-plugin hooks/ok.sh; put "$T" y-plugin hooks/ok.sh "$NUDGE"
expect "a baseline entry for a missing file is a stale entry" "$T" ERROR stale_baseline_entry

# ── Helper copies ────────────────────────────────────────────────────────────
T=$(tree); register "$T" x-plugin hooks/guard.sh; put "$T" x-plugin hooks/guard.sh "$MARKED"
copy_lib "$T" x-plugin; printf '# local edit\n' >> "$T/plugins/x-plugin/hooks/lib/hook-block.sh"
expect "a per-plugin copy that differs from the canonical helper is flagged" "$T" ERROR helper_copy_drift

T=$(tree); register "$T" x-plugin hooks/guard.sh; put "$T" x-plugin hooks/guard.sh "$MARKED"
expect "a hook calling the helper in a plugin with no copy is flagged" "$T" ERROR helper_missing

# ── Out of scope ─────────────────────────────────────────────────────────────
T=$(tree); register "$T" x-plugin hooks/nudge.sh; put "$T" x-plugin hooks/nudge.sh "$NUDGE"
put "$T" x-plugin scripts/usage.sh "$UNMARKED"
expect "non-blocking hooks and unregistered scripts are not judged" "$T" OK

T=$(tree); register "$T" x-plugin hooks/nudge.sh
put "$T" x-plugin hooks/nudge.sh '#!/usr/bin/env bash
set -euo pipefail
# This hook nudges rather than blocking with exit 2 or {"decision": "block"}.
echo "consider X" >&2  # never exit 2
exit 0'
expect "exit 2 or \"block\" only in comments is not a blocking hook" "$T" OK

T=$(tree); register "$T" x-plugin hooks/guard.sh
put "$T" x-plugin hooks/guard.sh '#!/usr/bin/env bash
set -euo pipefail
echo "BLOCKED: see issue #42" >&2; exit 2'
expect "a # inside a quoted message does not hide a later exit 2" "$T" ERROR unmarked_emitter

ESCAPES="$(cat <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
echo "C:\\" # never exit 2
echo \"quoted\" # never exit 2
echo 'It'\''s fine' # never exit 2
exit 0
EOF
)"
T=$(tree); register "$T" x-plugin hooks/nudge.sh; put "$T" x-plugin hooks/nudge.sh "$ESCAPES"
expect "escaped quotes and backslashes do not hide or invent a comment" "$T" OK

# ── Blocking forms without a plain `exit 2` ──────────────────────────────────
HELPER_ONLY='#!/usr/bin/env bash
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/lib/hook-block.sh"
hook_block "BLOCKED: no."'
T=$(tree); register "$T" x-plugin hooks/guard.sh; put "$T" x-plugin hooks/guard.sh "$HELPER_ONLY"
expect "a hook that blocks only through hook_block needs the helper copy" "$T" ERROR helper_missing
copy_lib "$T" x-plugin
expect "a hook that blocks only through hook_block passes with the copy" "$T" OK

while IFS= read -r line; do
    T=$(tree); register "$T" x-plugin hooks/guard.sh
    put "$T" x-plugin hooks/guard.sh "#!/usr/bin/env bash
$line"
    expect "blocking form is seen: $line" "$T" ERROR unmarked_emitter
done <<'EOF'
echo "{\"decision\": \"block\"}"
exit "2"
python3 -c 'import sys; sys.exit(2)'
EOF

T=$(tree); register "$T" x-plugin hooks/guard.sh; put "$T" x-plugin hooks/guard.sh "$UNMARKED"
sed 's|{CLAUDE_PLUGIN_ROOT}/hooks/guard.sh\\"|{CLAUDE_PLUGIN_ROOT}\\"/hooks/guard.sh|' \
    "$T/plugins/x-plugin/.claude-plugin/plugin.json" > "$T/p.json"
grep -qF 'ROOT}\"/hooks' "$T/p.json" || fail "fixture: the quoted-root registration was not written"
mv "$T/p.json" "$T/plugins/x-plugin/.claude-plugin/plugin.json"
expect "a registration that quotes only the plugin root is scanned" "$T" ERROR unmarked_emitter

T=$(tree); register "$T" x-plugin hooks/guard.sh
put "$T" x-plugin hooks/guard.sh '#!/usr/bin/env bash
echo "BLOCKED: no,
see issue #42" >&2; exit 2'
expect "a # in a message that spans lines does not hide a later exit 2" "$T" ERROR unmarked_emitter

T=$(tree); register "$T" x-plugin hooks/nudge.sh
put "$T" x-plugin hooks/nudge.sh '#!/usr/bin/env bash
cat <<MSG
don'"'"'t do this
MSG
# This hook never uses exit 2.
exit 0'
expect "an apostrophe in a heredoc does not turn comments into code" "$T" OK

T=$(tree); register "$T" x-plugin hooks/guard.sh; copy_lib "$T" x-plugin
put "$T" x-plugin hooks/guard.sh "$SOURCED_ONLY # TODO hook_block_msg"
expect "naming the helper in a trailing comment is not using it" "$T" ERROR unmarked_emitter

# ── Fail closed on a tree it cannot judge ────────────────────────────────────
T=$(mktemp -d "$TMP_ROOT/empty.XXXXXX")
expect "an empty tree is an ERROR, never a silent OK" "$T" ERROR nothing_scanned

T=$(tree); register "$T" x-plugin hooks/nudge.sh; put "$T" x-plugin hooks/nudge.sh "$NUDGE"
rm "$T/plugins/hooks-plugin/hooks/lib/hook-block.sh"
expect "a missing canonical helper is an ERROR" "$T" ERROR canonical_missing

# ── Live repository ──────────────────────────────────────────────────────────
expect "the live repository passes" "$REPO_ROOT" OK

echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
