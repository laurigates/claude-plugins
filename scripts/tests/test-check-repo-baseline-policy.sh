#!/usr/bin/env bash
# shellcheck disable=SC2016  # file-level: backticked plugin names in the planted docs are literal markdown, not command substitution
# Regression test for scripts/check-repo-baseline-policy.sh
#
# Per .claude/rules/regression-testing.md: the policy guard ships with a test
# proving it (a) passes on the real plugins/configure-plugin/policy/repo-baseline.json
# against the real marketplace and skill docs, and (b) flags each defect class.
# The load-bearing case is the seeded `pyright@claude-plugins-official`: the
# configure-claude-plugins exhaustive-mode reference shipped six official LSP
# names without their `-lsp` suffix, and Claude Code silently ignores an
# enabledPlugins key that names no plugin. Fixtures live in a temp dir so the
# test never touches the real repo state.
set -uo pipefail

script_dir="$(cd "$(dirname "$0")/.." && pwd)"
repo_root="$(cd "$script_dir/.." && pwd)"
check="$script_dir/check-repo-baseline-policy.sh"
contract="$script_dir/check-structured-output-contract.sh"
real_policy="$repo_root/plugins/configure-plugin/policy/repo-baseline.json"
real_marketplace="$repo_root/.claude-plugin/marketplace.json"
real_upgrade="$repo_root/plugins/blueprint-plugin/skills/blueprint-upgrade/SKILL.md"

pass=0
fail=0

ok() { echo "PASS: $1"; pass=$((pass + 1)); }
ko() { echo "FAIL: $1"; fail=$((fail + 1)); }

# Here-string, not `printf … | grep -q`: under pipefail a matching grep -q can
# SIGPIPE the producer and report a hit as a miss (shell-scripting.md).
assert_has() {
  if grep -q -- "$3" <<<"$2"; then ok "$1"; else ko "$1"; printf '%s\n' "$2"; fi
}
assert_lacks() {
  if grep -q -- "$3" <<<"$2"; then ko "$1"; printf '%s\n' "$2"; else ok "$1"; fi
}
assert_strict_ok() {
  if bash "$check" --project-dir "$2" --strict >/dev/null 2>&1; then ok "$1"; else ko "$1"; fi
}
assert_strict_fails() {
  if bash "$check" --project-dir "$2" --strict >/dev/null 2>&1; then ko "$1"; else ok "$1"; fi
}
valid() { printf '%s\n' "$1" | bash "$contract" --validate - >/dev/null 2>&1 && echo true || echo false; }

tmp_root="$(mktemp -d)"
[ -n "$tmp_root" ] && [ -d "$tmp_root" ] || { echo "mktemp -d failed" >&2; exit 1; }
tmp_root=$(cd -P -- "$tmp_root" && pwd -P) || { echo "cannot resolve temp dir" >&2; exit 1; }
trap 'rm -rf "$tmp_root"' EXIT

# make_fixture <dir> <policy-json> [<skill-doc-text>]
# Writes the real marketplace, the real blueprint-upgrade skill, the given
# policy and one skill doc.
make_fixture() {
  mkdir -p "$1/.claude-plugin" "$1/plugins/configure-plugin/policy" "$1/plugins/configure-plugin/skills/demo/references" \
    "$1/plugins/blueprint-plugin/skills/blueprint-upgrade"
  cp "$real_marketplace" "$1/.claude-plugin/marketplace.json"
  cp "$real_upgrade" "$1/plugins/blueprint-plugin/skills/blueprint-upgrade/SKILL.md"
  printf '%s\n' "$2" > "$1/plugins/configure-plugin/policy/repo-baseline.json"
  printf '%s\n' "${3:-Enable \`typescript-lsp@claude-plugins-official\` for TypeScript.}" \
    > "$1/plugins/configure-plugin/skills/demo/references/notes.md"
}

# policy_with <jq-filter>  — the real policy transformed by a jq filter
policy_with() { jq "$1" "$real_policy"; }

# --- TEST A: the real repo passes ---------------------------------------------
out_a="$(bash "$check" --project-dir "$repo_root")"
assert_has "real policy reports STATUS=OK" "$out_a" "^STATUS=OK$"
assert_has "real policy reports ISSUE_COUNT=0" "$out_a" "^ISSUE_COUNT=0$"
assert_has "real policy is read as version 1" "$out_a" "^POLICY_VERSION=1$"
assert_lacks "real run scanned at least one skill doc" "$out_a" "^DOCS_SCANNED=0$"
assert_strict_ok "real repo passes --strict (exit 0)" "$repo_root"

# --- TEST B: seeded bad official name (the #3318 defect) ----------------------
b="$tmp_root/b"
make_fixture "$b" "$(policy_with '.stacks[0].plugins += ["pyright@claude-plugins-official"]')"
out_b="$(bash "$check" --project-dir "$b")"
assert_has "pyright@claude-plugins-official flagged unknown_official_plugin" "$out_b" "TYPE=unknown_official_plugin MSG=pyright@claude-plugins-official"
assert_has "seeded bad name yields STATUS=ERROR" "$out_b" "^STATUS=ERROR$"
assert_strict_fails "seeded bad name fails --strict (exit 1)" "$b"

# --- TEST C: a laurigates plugin the marketplace does not publish -------------
c="$tmp_root/c"
make_fixture "$c" "$(policy_with '.stacks[0].plugins += ["go-plugin@laurigates-claude-plugins"]')"
out_c="$(bash "$check" --project-dir "$c")"
assert_has "go-plugin@laurigates-claude-plugins flagged unknown_marketplace_plugin" "$out_c" "TYPE=unknown_marketplace_plugin MSG=go-plugin@laurigates-claude-plugins"

# --- TEST D: a suffix that is neither marketplace -----------------------------
d="$tmp_root/d"
make_fixture "$d" "$(policy_with '.stacks[0].plugins += ["rust-plugin@claude-plugins"]')"
out_d="$(bash "$check" --project-dir "$d")"
assert_has "legacy @claude-plugins suffix flagged unknown_marketplace_suffix" "$out_d" "TYPE=unknown_marketplace_suffix MSG=rust-plugin@claude-plugins"

# --- TEST E: a skill doc names a non-existent official plugin -----------------
e="$tmp_root/e"
make_fixture "$e" "$(policy_with '.')" \
  '| `CMakeLists.txt` | `tools-plugin` + `clangd@claude-plugins-official` (LSP) |'
out_e="$(bash "$check" --project-dir "$e")"
assert_has "clangd@claude-plugins-official in a skill doc flagged doc_unknown_official_plugin" "$out_e" "TYPE=doc_unknown_official_plugin MSG=plugins/configure-plugin/skills/demo/references/notes.md:1"
assert_strict_fails "bad doc name fails --strict (exit 1)" "$e"
e2="$tmp_root/e2"
make_fixture "$e2" "$(policy_with '.')" \
  'Use `clangd-lsp@claude-plugins-official`; a `<name>@claude-plugins-official` key is a placeholder.'
out_e2="$(bash "$check" --project-dir "$e2")"
assert_has "correct -lsp name and a <placeholder> in a skill doc pass" "$out_e2" "^STATUS=OK$"
assert_has "the correct doc reference is counted" "$out_e2" "^DOC_OFFICIAL_REFS=1$"

# --- TEST F: policy is not valid JSON -----------------------------------------
f="$tmp_root/f"
make_fixture "$f" '{"version": 1,'
out_f="$(bash "$check" --project-dir "$f")"
assert_has "unparseable policy flagged policy_invalid_json" "$out_f" "TYPE=policy_invalid_json"
assert_strict_fails "unparseable policy fails --strict" "$f"

# --- TEST G: policy file missing ----------------------------------------------
g="$tmp_root/g"
make_fixture "$g" '{}'
rm "$g/plugins/configure-plugin/policy/repo-baseline.json"
out_g="$(bash "$check" --project-dir "$g")"
assert_has "absent policy flagged missing_policy" "$out_g" "TYPE=missing_policy"

# --- TEST H: marketplace key in the floor differs from marketplace .name ------
h="$tmp_root/h"
make_fixture "$h" "$(policy_with '.settings.floor.extraKnownMarketplaces |= with_entries(.key = "claude-plugins")')"
out_h="$(bash "$check" --project-dir "$h")"
assert_has "floor marketplace key != marketplace name flagged marketplace_key_mismatch" "$out_h" "TYPE=marketplace_key_mismatch"

# --- TEST I: no skill docs to scan is an ERROR, not a silent OK ---------------
i="$tmp_root/i"
make_fixture "$i" "$(policy_with '.')"
rm -rf "$i/plugins/configure-plugin/skills"
out_i="$(bash "$check" --project-dir "$i")"
assert_has "missing skill docs flagged nothing_scanned" "$out_i" "TYPE=nothing_scanned"

# --- TEST J: unknown flags are rejected, never swallowed (#2057) --------------
if bash "$check" --project-dir "$repo_root" --stirct >/dev/null 2>&1; then
  ko "an unknown flag is rejected"
else
  rc=$?
  if [ "$rc" -eq 2 ]; then ok "an unknown flag is rejected (exit 2)"; else ko "an unknown flag is rejected (exit 2, got $rc)"; fi
fi

# --- TEST K: structured-output contract on ERROR and OK -----------------------
assert_has "ERROR output names the first finding in REASON=" "$out_b" "^REASON=unknown_official_plugin: pyright@claude-plugins-official"
assert_has "ERROR output satisfies the structured-output contract" "$(valid "$out_b")" "^true$"
k="$tmp_root/k"
make_fixture "$k" "$(policy_with '.stacks[0].plugins += ["pyright@claude-plugins-official", "go-plugin@laurigates-claude-plugins"]')"
out_k="$(bash "$check" --project-dir "$k")"
assert_has "two findings yield a (+1 more) suffix" "$out_k" "^REASON=unknown_official_plugin: .* (+1 more)$"
assert_has "two-finding output satisfies the structured-output contract" "$(valid "$out_k")" "^true$"
assert_has "OK output satisfies the structured-output contract" "$(valid "$out_a")" "^true$"
assert_lacks "OK output carries no REASON=" "$out_a" "^REASON="

# --- TEST L: a skill doc outside configure-plugin restates a policy server (#3321)
# mcp-management copied the context7/sequential-thinking entries and showed
# pal in the git+ form the policy replaced; such copies drift with the policy.
l="$tmp_root/l"
make_fixture "$l" "$(policy_with '.')"
mkdir -p "$l/plugins/agent-patterns-plugin/skills/mcp-demo"
printf '%s\n' '```json' '{"mcpServers": {' '  "context7": {' '    "command": "bunx"' '  }' '}}' '```' \
  > "$l/plugins/agent-patterns-plugin/skills/mcp-demo/REFERENCE.md"
out_l="$(bash "$check" --project-dir "$l")"
assert_has "a policy server key restated outside configure-plugin flagged doc_restates_policy_server" "$out_l" "TYPE=doc_restates_policy_server MSG=plugins/agent-patterns-plugin/skills/mcp-demo/REFERENCE.md:3"
assert_strict_fails "a restated policy server fails --strict" "$l"
l2="$tmp_root/l2"
make_fixture "$l2" "$(policy_with '.')"
mkdir -p "$l2/plugins/agent-patterns-plugin/skills/mcp-demo"
printf '%s\n' '"args": ["--from", "git+https://github.com/owner/repo.git", "palaver-mcp-server"]' \
  > "$l2/plugins/agent-patterns-plugin/skills/mcp-demo/SKILL.md"
out_l2="$(bash "$check" --project-dir "$l2")"
assert_has "a policy server package in a git+ registration flagged doc_restates_policy_server" "$out_l2" "TYPE=doc_restates_policy_server MSG=plugins/agent-patterns-plugin/skills/mcp-demo/SKILL.md:1"
# The pre-rename name (#3826): a git+ registration under `pal-mcp-server`
# restates the policy's pal entry just as much as one under the current name.
l4="$tmp_root/l4"
make_fixture "$l4" "$(policy_with '.')"
mkdir -p "$l4/plugins/agent-patterns-plugin/skills/mcp-demo"
printf '%s\n' '"args": ["--from", "git+https://github.com/owner/repo.git", "pal-mcp-server"]' \
  > "$l4/plugins/agent-patterns-plugin/skills/mcp-demo/SKILL.md"
out_l4="$(bash "$check" --project-dir "$l4")"
assert_has "the pre-rename pal-mcp-server in a git+ registration flagged doc_restates_policy_server" "$out_l4" "TYPE=doc_restates_policy_server MSG=plugins/agent-patterns-plugin/skills/mcp-demo/SKILL.md:1 registers pal-mcp-server"
assert_strict_fails "a git+ pal-mcp-server registration fails --strict" "$l4"
l3="$tmp_root/l3"
make_fixture "$l3" "$(policy_with '.')"
mkdir -p "$l3/plugins/agent-patterns-plugin/skills/mcp-demo"
printf '%s\n' '"my-local-server": {' 'bunx -y @upstash/context7-mcp  # manual start' 'PAL registers as `uvx palaver-mcp-server@latest`.' \
  > "$l3/plugins/agent-patterns-plugin/skills/mcp-demo/SKILL.md"
out_l3="$(bash "$check" --project-dir "$l3")"
assert_has "a placeholder server, a manual start line and a prose mention pass" "$out_l3" "^STATUS=OK$"
# 2: the planted doc plus the blueprint-upgrade SKILL.md every fixture carries.
assert_has "the outside-configure-plugin skill doc is counted" "$out_l3" "^MCP_DOCS_SCANNED=2$"

# --- TEST M: the policy's pal entry injects provider keys through fnox (#3797)
# A `${VAR}` env value expands only a variable Claude Code itself exports; a
# workstation that keeps API tokens in the OS keychain exports none, so pal got
# the literal text. The entry launches through `fnox exec --only … --replace`
# when fnox is on PATH and falls back to a plain launch, which inherits an
# exported key in CI.
pal_env_refs="$(jq -r '[.mcpServers.pal.env // {} | to_entries[] | select(.value | test("\\$\\{")) | .key] | join(",")' "$real_policy")"
assert_has "the policy's pal env carries no \${VAR} secret reference (found: ${pal_env_refs:-none})" "${pal_env_refs:-none}" "^none$"
pal_launch="$(jq -r '[.mcpServers.pal.command] + (.mcpServers.pal.args // []) | join(" ")' "$real_policy")"
assert_has "the policy's pal launches through fnox exec --only --replace" "$pal_launch" 'fnox exec --only "$k" --replace -- uvx palaver-mcp-server@latest'
assert_has "the policy's pal falls back to a plain launch" "$pal_launch" "fi; exec uvx palaver-mcp-server@latest"

# --- TEST M2: the pal launch survives fnox configs that lack the keys -------
# `fnox exec --only X` exits non-zero when no loaded fnox config declares X, and
# the wrapper `exec`s fnox, so before this guard pal did not start at all on a
# machine with fnox on PATH but neither key declared. The wrapper passes --only
# just the declared provider keys, and launches without fnox when none is.
# Runs the real policy script against stub fnox/uvx binaries.
pal_cmd="$(jq -r '.mcpServers.pal.command' "$real_policy")"
mapfile -t pal_args < <(jq -r '.mcpServers.pal.args[]' "$real_policy")
m2="$tmp_root/m2"
mkdir -p "$m2/with-fnox" "$m2/base"
for tool in sh grep paste tr cat; do ln -s "$(command -v "$tool")" "$m2/base/$tool"; done
cat >"$m2/base/uvx" <<'EOF'
#!/bin/sh
echo "UVX $* GEMINI=${GEMINI_API_KEY-unset}"
EOF
# Emulates fnox: `list --complete` prints declared keys, `exec --only` errors on
# an undeclared name the way the real CLI does.
cat >"$m2/with-fnox/fnox" <<'EOF'
#!/bin/sh
[ "${STUB_FNOX_LIST_FAILS:-}" = 1 ] && [ "$1" = list ] && exit 1
case "$1" in
  list) [ "$2" = --complete ] || exit 2; printf '%s\n' $STUB_FNOX_KEYS; exit 0 ;;
  exec) shift; [ "$1" = --only ] || exit 2
        for k in $(printf '%s' "$2" | tr , ' '); do
          case " $STUB_FNOX_KEYS " in *" $k "*) ;; *) echo "fnox: unknown secret $k" >&2; exit 1 ;; esac
        done
        echo "FNOX --only $2"; exit 0 ;;
esac
exit 2
EOF
chmod +x "$m2/base/uvx" "$m2/with-fnox/fnox"
run_pal() { (cd "$m2" && env -i PATH="$1" STUB_FNOX_KEYS="$2" STUB_FNOX_LIST_FAILS="${3:-}" "$pal_cmd" "${pal_args[@]}" 2>&1); }
out_m2="$(run_pal "$m2/base" "")"
assert_has "pal without fnox launches plain uvx" "$out_m2" "^UVX palaver-mcp-server@latest"
out_m2="$(run_pal "$m2/with-fnox:$m2/base" "GEMINI_API_KEY OPENAI_API_KEY OTHER")"
assert_has "pal with both keys declared runs fnox --only both" "$out_m2" "^FNOX --only GEMINI_API_KEY,OPENAI_API_KEY$"
out_m2="$(run_pal "$m2/with-fnox:$m2/base" "OPENAI_API_KEY")"
assert_has "pal with one key declared runs fnox --only that key" "$out_m2" "^FNOX --only OPENAI_API_KEY$"
out_m2="$(run_pal "$m2/with-fnox:$m2/base" "OTHER")"
assert_has "pal with fnox but no provider key declared launches plain uvx" "$out_m2" "^UVX palaver-mcp-server@latest"
out_m2="$(run_pal "$m2/with-fnox:$m2/base" "GEMINI_API_KEY" 1)"
assert_has "pal whose fnox list fails launches plain uvx" "$out_m2" "^UVX palaver-mcp-server@latest"
# Check 6 must still find pal's package inside the shell-wrapped args: the git+
# registration in TEST L2 is flagged only if it does.
assert_has "check 6 still flags a git+ palaver-mcp-server registration under the wrapped policy" "$out_l2" "registers palaver-mcp-server from a git+ source"

# --- TEST N: blueprint.formatVersion tracks the upgrade skill's target ---------
# The gitops reconciler reports repos whose manifest format_version is below
# this value; a value behind the skill hides drift, one ahead invents it.
assert_has "real policy reports the blueprint format version" "$out_a" "^BLUEPRINT_FORMAT_VERSION=[0-9]*\.[0-9]*\.[0-9]*$"
n="$tmp_root/n"
make_fixture "$n" "$(policy_with '.blueprint.formatVersion = "3.4.0"')"
out_n="$(bash "$check" --project-dir "$n")"
assert_has "a formatVersion behind the upgrade skill flagged blueprint_format_mismatch" "$out_n" "TYPE=blueprint_format_mismatch MSG=.*'3.4.0'"
assert_strict_fails "a stale formatVersion fails --strict" "$n"
n2="$tmp_root/n2"
make_fixture "$n2" "$(policy_with '.blueprint.formatVersion = "3.5"')"
out_n2="$(bash "$check" --project-dir "$n2")"
assert_has "a formatVersion that is not X.Y.Z flagged blueprint_format_invalid" "$out_n2" "TYPE=blueprint_format_invalid"
n3="$tmp_root/n3"
make_fixture "$n3" "$(policy_with '.')"
rm "$n3/plugins/blueprint-plugin/skills/blueprint-upgrade/SKILL.md"
out_n3="$(bash "$check" --project-dir "$n3")"
assert_has "a missing upgrade skill flagged blueprint_upgrade_missing" "$out_n3" "TYPE=blueprint_upgrade_missing"
n4="$tmp_root/n4"
make_fixture "$n4" "$(policy_with 'del(.blueprint)')"
out_n4="$(bash "$check" --project-dir "$n4")"
assert_has "a policy without a blueprint block passes" "$out_n4" "^STATUS=OK$"
n5="$tmp_root/n5"
make_fixture "$n5" "$(policy_with 'del(.blueprint.manifest)')"
out_n5="$(bash "$check" --project-dir "$n5")"
assert_has "a blueprint block without manifest flagged blueprint_manifest_missing" "$out_n5" "TYPE=blueprint_manifest_missing"

echo ""
echo "RESULTS: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
