#!/usr/bin/env bash
# shellcheck disable=SC2015 # `cond && ok || bad` is safe: ok always succeeds
# Regression tests for plugins/configure-plugin/hooks/configure-drift-probe.sh.
#
# Runs the real probe (resolving hooks-plugin's drift-protocol.sh from this
# checkout) against fixture repos and asserts on the signal file it writes.
#
# Covers: no-op without .project-standards.yaml; last_configured staleness;
# per-component `checked:` staleness naming only the stale components; an
# undated standards file; project_type "typescript"/"frontend" accepted for a
# package.json repo (it used to report drift against the detected "node");
# project plugins: missing settings, a policy stack whose plugins are absent,
# an explicit `false` treated as an opt-out, a cargoDependency stack (bevy)
# matched only when Cargo.toml depends on it, and a glob stack (*.tf).
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROBE="$SCRIPT_DIR/../../hooks/configure-drift-probe.sh"

pass=0
fail=0
ok() { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); printf 'FAIL: %s\n' "$1"; [ -n "${2:-}" ] && printf '%s\n' "$2"; }
check() { if grep -qF -e "$3" <<<"$2"; then ok; else bad "$1 (expected: $3)" "$2"; fi; }
check_absent() { if grep -qF -e "$3" <<<"$2"; then bad "$1 (unexpected: $3)" "$2"; else ok; fi; }

command -v jq >/dev/null 2>&1 || { echo "SKIP: jq not installed"; exit 0; }

SANDBOX="$(mktemp -d)" || { echo "mktemp failed"; exit 1; }
[ -n "$SANDBOX" ] || { echo "empty sandbox path"; exit 1; }
trap 'rm -rf "$SANDBOX"' EXIT
export CLAUDE_DRIFT_SIGNALS_DIR="$SANDBOX/signals"
export HOME="$SANDBOX/home"
mkdir -p "$HOME"

today=$(date -u +%Y-%m-%d)
old="2020-01-01"

n=0
# run_probe <repo dir> — prints the findings as "kind<TAB>summary" lines.
run_probe() {
  n=$((n + 1))
  local sid="t${n}"
  jq -n --arg s "$sid" --arg c "$1" '{session_id: $s, cwd: $c}' | bash "$PROBE" >/dev/null 2>&1
  jq -r '.findings[] | "\(.kind)\t\(.summary)"' "$CLAUDE_DRIFT_SIGNALS_DIR/$sid/configure-plugin.json" 2>/dev/null
}

mkrepo() { local d="$SANDBOX/$1"; mkdir -p "$d/.claude"; printf '%s' "$d"; }
settings() { printf '{"enabledPlugins": %s}\n' "$2" >"$1/.claude/settings.json"; }

# --- 1: no standards file → no findings --------------------------------------
r=$(mkrepo none)
out=$(run_probe "$r")
[ -z "$out" ] && ok || bad "no standards file: expected no findings" "$out"

# --- 2: undated standards, no project settings --------------------------------
r=$(mkrepo undated)
printf 'components:\n  readme: "2025.1"\n' >"$r/.project-standards.yaml"
out=$(run_probe "$r")
check "undated: standards_undated" "$out" "standards_undated"
check "undated: no settings → unconfigured" "$out" "project_plugins_unconfigured"

# --- 3: stale and fresh components -------------------------------------------
r=$(mkrepo checked)
cat >"$r/.project-standards.yaml" <<EOF
last_configured: "$old"
components:
  pre-commit: "2025.1"
  tests: "2025.1"
checked:
  pre-commit: "$old"
  tests: "$today"
  # a comment line is ignored
deviations: []
EOF
settings "$r" '{"git-plugin@laurigates-claude-plugins": true}'
out=$(run_probe "$r")
check "checked: last_configured stale" "$out" "last_configured_stale"
check "checked: components_stale" "$out" "components_stale"
check "checked: names the stale component" "$out" "pre-commit ("
check_absent "checked: fresh component not named" "$out" "tests ("
check_absent "checked: dated file is not undated" "$out" "standards_undated"
check_absent "checked: settings present" "$out" "project_plugins_unconfigured"

# CONFIGURE_DRIFT_STALE_DAYS widens the window
out=$(CONFIGURE_DRIFT_STALE_DAYS=100000 run_probe "$r")
check_absent "stale days override: nothing stale" "$out" "components_stale"

# --- 4: project_type for a package.json repo ---------------------------------
for t in typescript frontend node; do
  r=$(mkrepo "type-$t")
  printf 'project_type: "%s"\nchecked:\n  tests: "%s"\n' "$t" "$today" >"$r/.project-standards.yaml"
  echo '{}' >"$r/package.json"
  settings "$r" '{"typescript-plugin@laurigates-claude-plugins": true}'
  out=$(run_probe "$r")
  check_absent "project_type $t accepted for package.json" "$out" "project_type_drift"
done
r=$(mkrepo type-python)
printf 'project_type: python\nchecked:\n  tests: "%s"\n' "$today" >"$r/.project-standards.yaml"
echo '{}' >"$r/package.json"
out=$(run_probe "$r")
check "project_type python vs package.json drifts" "$out" "project_type_drift"

# Two stacks: only the first match used to count, so a TypeScript repo with a
# Python helper was told its type had drifted.
printf '[project]\nname = "x"\n' >"$r/pyproject.toml"
printf 'project_type: typescript\nchecked:\n  tests: "%s"\n' "$today" >"$r/.project-standards.yaml"
out=$(run_probe "$r")
check_absent "typescript accepted when pyproject.toml is also present" "$out" "project_type_drift"
printf 'project_type: rust\nchecked:\n  tests: "%s"\n' "$today" >"$r/.project-standards.yaml"
out=$(run_probe "$r")
check "rust vs python+node drifts, naming both" "$out" "'python, node'"
printf 'project_type: infrastructure\nchecked:\n  tests: "%s"\n' "$today" >"$r/.project-standards.yaml"
out=$(run_probe "$r")
check "infrastructure without any marker drifts" "$out" "project_type_drift"
mkdir -p "$r/terraform"
out=$(run_probe "$r")
check_absent "infrastructure accepted with a terraform dir" "$out" "project_type_drift"

# --- 5: policy stack plugins --------------------------------------------------
r=$(mkrepo stack-py)
printf 'checked:\n  tests: "%s"\n' "$today" >"$r/.project-standards.yaml"
touch "$r/pyproject.toml" "$r/main.tf"
settings "$r" '{"git-plugin@laurigates-claude-plugins": true}'
out=$(run_probe "$r")
check "stack: python plugin missing" "$out" "python-plugin"
check "stack: glob *.tf → terraform plugin missing" "$out" "terraform-plugin"
check_absent "stack: no Cargo.toml → no rust" "$out" "rust-plugin"

settings "$r" '{"python-plugin@laurigates-claude-plugins": false, "terraform-plugin@laurigates-claude-plugins": true}'
out=$(run_probe "$r")
check_absent "stack: explicit false is an opt-out" "$out" "project_plugins_missing"

# --- 6: cargoDependency ------------------------------------------------------
r=$(mkrepo stack-rust)
printf 'checked:\n  tests: "%s"\n' "$today" >"$r/.project-standards.yaml"
printf '[dependencies]\nserde = "1"\n' >"$r/Cargo.toml"
settings "$r" '{"rust-plugin@laurigates-claude-plugins": true, "rust-analyzer-lsp@claude-plugins-official": true}'
out=$(run_probe "$r")
check_absent "rust without bevy: nothing missing" "$out" "project_plugins_missing"
printf '[dependencies]\nbevy = "0.15"\n' >"$r/Cargo.toml"
out=$(run_probe "$r")
check "rust with bevy: bevy plugin missing" "$out" "bevy-plugin"
check_absent "rust with bevy: rust plugin set" "$out" "rust-plugin,"

echo "PASS=$pass FAIL=$fail"
[ "$fail" -eq 0 ] || exit 1
echo "ALL TESTS PASSED"
