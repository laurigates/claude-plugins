#!/usr/bin/env bash
# shellcheck disable=SC2016   # file-level: fixture strings deliberately contain literal backticks
# Regression test for check-configure-components.sh (the configure-plugin
# taxonomy drift guard). Fixtures prove each invariant fires:
#   A. clean fixture → STATUS=OK, exit 0
#   B. /configure:X literal in configure-all/SKILL.md not in the manifest →
#      skill_ref_unresolved (blocks reintroducing a hardcoded component list)
#   C. component missing from docs/flow.md mapping table → flow_missing_component
#   D. flow.md naming a skill not in the manifest → flow_dangling_skill
#   E. README missing a manifest skill → readme_missing_skill
#   F. on-disk skill absent from manifest → manifest_disk_drift (via lister)
#   G. Step 3 fan-out gated on `STATUS=OK` → fanout_gate_on_ok (#3961)
# Exit 0 on success, non-zero on failure.

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
guard="${script_dir}/../check-configure-components.sh"
contract="${script_dir}/../check-structured-output-contract.sh"
real_lister="${script_dir}/../../plugins/configure-plugin/skills/configure-all/scripts/list-components.sh"

fail() { echo "FAIL: $1" >&2; exit 1; }
pass() { echo "PASS: $1"; }

[ -f "$guard" ] || fail "check-configure-components.sh not found at $guard"
[ -f "$real_lister" ] || fail "list-components.sh not found at $real_lister"

sandbox="$(mktemp -d)"
[ -n "$sandbox" ] || fail "mktemp -d returned empty"
trap 'rm -rf "$sandbox"' EXIT

build_fixture() {
  rm -rf "${sandbox:?}/plugins/configure-plugin"
  local skills="${sandbox}/plugins/configure-plugin/skills"
  mkdir -p "${skills}/configure-all/scripts" "${sandbox}/plugins/configure-plugin/docs"
  cp "$real_lister" "${skills}/configure-all/scripts/list-components.sh"

  for s in configure-all configure-foo configure-bar foo-standards; do
    mkdir -p "${skills}/${s}"
    printf -- '---\nname: %s\n---\n# %s\n' "$s" "$s" > "${skills}/${s}/SKILL.md"
  done

  cat > "${skills}/configure-all/components.yaml" <<'YAML'
version: 1

domains:
  alpha: Alpha Domain

components:
  - name: configure-foo
    domain: alpha
    has_script: false
    types: all
  - name: configure-bar
    domain: alpha
    has_script: false
    types: all

orchestrators:
  - configure-all

advisory: []

reference_skills:
  - foo-standards
YAML

  cat > "${skills}/configure-all/SKILL.md" <<'MD'
---
name: configure-all
---
# /configure:all

Run `/configure:foo --check-only` and `/configure:bar --check-only`.
MD

  cat > "${sandbox}/plugins/configure-plugin/docs/flow.md" <<'MD'
# Flow

| Domain | Component skills | Reference skills |
|--------|------------------|------------------|
| Alpha Domain | `configure-foo`, `configure-bar` | `foo-standards` |
| Orchestration | `configure-all` | |
MD

  cat > "${sandbox}/plugins/configure-plugin/README.md" <<'MD'
# Configure Plugin

| Skill | Description |
|-------|-------------|
| `configure-all` | router |
| `configure-foo` | foo |
| `configure-bar` | bar |
| `foo-standards` | reference |
MD
}

# -----------------------------------------------------------------------------
# Case A: clean fixture → STATUS=OK, exit 0
# -----------------------------------------------------------------------------
build_fixture
outA="$(bash "$guard" --strict --root "$sandbox")" || fail "expected exit 0 on clean fixture:\n$outA"
grep -q "^STATUS=OK$" <<<"$outA" || fail "expected STATUS=OK on clean fixture:\n$outA"
pass "clean fixture passes"
grep -q "^REASON=" <<<"$outA" && fail "expected no REASON= on clean fixture:\n$outA"
printf '%s\n' "$outA" | bash "$contract" --validate - >/dev/null 2>&1 \
  || fail "clean fixture output violates the structured-output contract:\n$outA"
pass "clean fixture output carries no REASON= and satisfies the contract"

# -----------------------------------------------------------------------------
# Case B: hardcoded /configure:X not in manifest → skill_ref_unresolved
# -----------------------------------------------------------------------------
build_fixture
printf 'Also run `/configure:ghost --check-only`.\n' >> "${sandbox}/plugins/configure-plugin/skills/configure-all/SKILL.md"
outB="$(bash "$guard" --strict --root "$sandbox")" && fail "expected failure for unresolved /configure:ghost"
grep -q "TYPE=skill_ref_unresolved" <<<"$outB" || fail "expected skill_ref_unresolved issue:\n$outB"
pass "unresolved /configure: literal in configure-all/SKILL.md fails"

# -----------------------------------------------------------------------------
# Case B2: the same literal in a references/*.md sidecar → skill_ref_unresolved.
# A hardcoded list moved out of the body by the 2026-10 split is still a
# hardcoded list; reading SKILL.md alone could not see it.
# -----------------------------------------------------------------------------
build_fixture
mkdir -p "${sandbox}/plugins/configure-plugin/skills/configure-all/references"
printf 'Also run `/configure:ghost --check-only`.\n' > "${sandbox}/plugins/configure-plugin/skills/configure-all/references/flags.md"
outB2="$(bash "$guard" --strict --root "$sandbox")" && fail "expected failure for unresolved /configure:ghost in references/"
grep -q "TYPE=skill_ref_unresolved" <<<"$outB2" || fail "expected skill_ref_unresolved issue from references/:\n$outB2"
grep -q "^SKILL_FILES_READ=2$" <<<"$outB2" || fail "expected SKILL.md + 1 sidecar read:\n$outB2"
pass "unresolved /configure: literal in a configure-all references/*.md sidecar fails"

# -----------------------------------------------------------------------------
# Case C: component missing from flow.md → flow_missing_component
# -----------------------------------------------------------------------------
build_fixture
sed -i.bak 's/`configure-bar`//' "${sandbox}/plugins/configure-plugin/docs/flow.md" && rm -f "${sandbox}/plugins/configure-plugin/docs/flow.md.bak"
outC="$(bash "$guard" --strict --root "$sandbox")" && fail "expected failure when flow.md omits configure-bar"
grep -q "TYPE=flow_missing_component" <<<"$outC" || fail "expected flow_missing_component issue:\n$outC"
pass "flow.md missing a component fails"
grep -qxF "REASON=flow_missing_component: docs/flow.md mapping table does not name configure-bar" <<<"$outC" \
  || fail "expected REASON= naming the first finding (#2760):\n$outC"
printf '%s\n' "$outC" | bash "$contract" --validate - >/dev/null 2>&1 \
  || fail "failing output violates the structured-output contract:\n$outC"
pass "failing output carries REASON= and satisfies the contract"

# -----------------------------------------------------------------------------
# Case D: flow.md names a skill not in the manifest → flow_dangling_skill
# -----------------------------------------------------------------------------
build_fixture
printf '| Ghost | `configure-ghost` | |\n' >> "${sandbox}/plugins/configure-plugin/docs/flow.md"
outD="$(bash "$guard" --strict --root "$sandbox")" && fail "expected failure for dangling configure-ghost in flow.md"
grep -q "TYPE=flow_dangling_skill" <<<"$outD" || fail "expected flow_dangling_skill issue:\n$outD"
pass "flow.md dangling skill fails"

# -----------------------------------------------------------------------------
# Case E: README missing a manifest skill → readme_missing_skill
# -----------------------------------------------------------------------------
build_fixture
sed -i.bak '/configure-bar/d' "${sandbox}/plugins/configure-plugin/README.md" && rm -f "${sandbox}/plugins/configure-plugin/README.md.bak"
outE="$(bash "$guard" --strict --root "$sandbox")" && fail "expected failure when README omits configure-bar"
grep -q "TYPE=readme_missing_skill" <<<"$outE" || fail "expected readme_missing_skill issue:\n$outE"
pass "README missing a skill fails"

# -----------------------------------------------------------------------------
# Case F: on-disk skill absent from manifest → manifest_disk_drift
# -----------------------------------------------------------------------------
build_fixture
mkdir -p "${sandbox}/plugins/configure-plugin/skills/configure-orphan"
printf -- '---\nname: configure-orphan\n---\n' > "${sandbox}/plugins/configure-plugin/skills/configure-orphan/SKILL.md"
outF="$(bash "$guard" --strict --root "$sandbox")" && fail "expected failure for on-disk skill missing from manifest"
grep -q "TYPE=manifest_disk_drift" <<<"$outF" || fail "expected manifest_disk_drift issue:\n$outF"
pass "on-disk skill absent from manifest fails"

# -----------------------------------------------------------------------------
# Case G (#3961): the Step 3 fan-out gate requires `STATUS=OK`, so any detector
# WARN (unknown_project_type, STANDARDS_VERSION_MISMATCH) blocks the fan-out →
# fanout_gate_on_ok. A gate on "did not return `STATUS=ERROR`" passes.
# -----------------------------------------------------------------------------
build_fixture
printf '| The detector returned `STATUS=OK` | An empty roster has no fan-out width |\n' >> "${sandbox}/plugins/configure-plugin/skills/configure-all/SKILL.md"
outG="$(bash "$guard" --strict --root "$sandbox")" && fail "expected failure for a fan-out gate on STATUS=OK"
grep -q "TYPE=fanout_gate_on_ok" <<<"$outG" || fail "expected fanout_gate_on_ok issue:\n$outG"
pass "fan-out gate on STATUS=OK fails"
build_fixture
printf '| The detector did not return `STATUS=ERROR` | An empty roster has no fan-out width |\n' >> "${sandbox}/plugins/configure-plugin/skills/configure-all/SKILL.md"
outG2="$(bash "$guard" --strict --root "$sandbox")" || fail "expected exit 0 for a fan-out gate on not-ERROR:\n$outG2"
pass "fan-out gate on not-ERROR passes"

echo "ALL TESTS PASSED"
