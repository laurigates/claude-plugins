#!/usr/bin/env bash
# Regression test for scripts/check-docs-index.sh (Layer 1 docs-drift audit, #1460).
#
# Guards three things:
#   A. the real repo stays clean — every new rule must be added to the CLAUDE.md
#      Rules table (this is the recurring invariant the audit enforces)
#   B. an unindexed rule is flagged (WARN rule_not_indexed)
#   C. a plugin present in marketplace.json but missing on disk is flagged
#      (ERROR plugin_map_drift) and --strict exits non-zero
#   D. a README table row stating the wrong skill count is flagged
#      (WARN doc_count_drift); a correct row is NOT flagged (zero false positive)
#   E. a plugin-relationships.d2 node naming a non-existent plugin is flagged
#      (ERROR diagram_node_dangling) and a wrong stated count is flagged
#      (WARN diagram_count_drift); a correct node is NOT flagged (#1523)
#   F. a rule file missing `reviewed:` is flagged (WARN rule_reviewed_missing);
#      a rule file whose `reviewed:` is the `YYYY-MM-DD` placeholder is flagged
#      (WARN rule_reviewed_placeholder); a rule with a real reviewed: date is NOT
#      flagged, and a `YYYY-MM-DD` in a body example is NOT flagged (#1851)
#   G. a PLUGIN-MAP.md header stating the wrong plugin count vs marketplace, or a
#      skill floor exceeding disk, is flagged (WARN doc_count_drift); a header
#      matching disk is NOT flagged (zero false positive) (#1948)
#   H. the COMMITTED plugin-relationships.svg is compared against the .d2: a
#      disagreeing label is flagged (ERROR diagram_svg_stale), a .d2 node absent
#      from the .svg is flagged (ERROR diagram_svg_node_missing), a matching
#      label is NOT flagged, and --strict exits 1 when a stale .svg is the ONLY
#      drift — the #2450 shape that used to merge green (#2453)
#   I. a plugin README leading-cell `/<ns>:<name>` row that resolves to no skill
#      directory is flagged (ERROR readme_row_dangling); resolution is EXACT (a
#      longer directory sharing the prefix is not a match) and namespace-aware (a
#      legitimate cross-plugin row is NOT flagged) (#2453)
#   J. only first-cell rows inside CLAUDE.md's `## Rules` section index a rule:
#      a row stranded under another heading is flagged rule_not_indexed, and a
#      prose mention elsewhere is NOT flagged rule_table_dangling (#2838 A-5)
#   K. a plugin README skill table whose bare-name leading cell names no skill
#      directory is flagged (ERROR readme_table_row_dangling); a row that
#      resolves, a row under a "Planned" heading, and a non-skill table (Agent
#      header) are NOT flagged (#3149)
#   L. a repo-local `.claude/skills/<dir>` whose directory or frontmatter `name:`
#      is a skill name Claude Code bundles is flagged (ERROR
#      local_skill_name_collision), and a backticked `/<bundled-name>` pointer in
#      CLAUDE.md, a rule or a local skill is flagged (ERROR bundled_skill_pointer);
#      a non-colliding local skill and a prose mention of the bundled name without
#      the slash are NOT flagged (#3185)
#   M. the check-docs-index pre-commit `files:` trigger selects a plugin
#      README.md, the surface Checks 7 and 8 audit, and no nested README (#3164)
#   N. a skill directory named nowhere in its plugin README is flagged (WARN
#      readme_skill_missing) — a name that only prefixes a longer one does not
#      count; a skill named plainly or by its `/<ns>:<name>` invocation is NOT
#      flagged; a baselined omission is skipped, and a baseline entry that is now
#      mentioned or whose directory is gone is flagged (WARN
#      readme_baseline_stale) (#3164)
#   O. a checkout whose root directory itself matches `*-plugin` (a worktree
#      named `x-plugin`) is NOT counted as a plugin dir on disk, so no
#      plugin_map_drift names the root (#3724)
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
checker="$repo_root/scripts/check-docs-index.sh"

pass_count=0
fail_count=0

assert() {
  # assert <description> <condition-result-string "true"/"false">
  if [ "$2" = "true" ]; then
    pass_count=$((pass_count + 1))
  else
    echo "FAIL: $1" >&2
    fail_count=$((fail_count + 1))
  fi
}

field() { printf '%s\n' "$1" | grep -m1 "^$2=" | cut -d= -f2; }
contains() { grep -q "$2" <<<"$1" && echo true || echo false; }

echo "=== TEST A: real repo is clean ==="
real_out="$(bash "$checker" --project-dir "$repo_root")"
assert "real repo STATUS should be OK" "$([ "$(field "$real_out" STATUS)" = "OK" ] && echo true || echo false)"
assert "real repo ISSUE_COUNT should be 0" "$([ "$(field "$real_out" ISSUE_COUNT)" = "0" ] && echo true || echo false)"

# --- Build a synthetic fixture repo with deliberate drift ---------------------
fixture="$(mktemp -d)"
trap 'rm -rf "$fixture"' EXIT
mkdir -p "$fixture/.claude/rules" "$fixture/.claude-plugin" "$fixture/docs" \
  "$fixture/plugins/alpha-plugin" "$fixture/plugins/beta-plugin"

printf '# Indexed rule\n' > "$fixture/.claude/rules/indexed.md"
printf '# Orphan rule (intentionally not in the table)\n' > "$fixture/.claude/rules/orphan.md"

# reviewed: frontmatter fixtures (#1851). All three are indexed in CLAUDE.md so
# they add no rule_not_indexed noise; TEST F asserts only the reviewed checks.
#   - rev-missing.md: no reviewed: field       → rule_reviewed_missing
#   - rev-placeholder.md: reviewed: YYYY-MM-DD  → rule_reviewed_placeholder
#   - rev-ok.md: real reviewed: date + a body YYYY-MM-DD example → NOT flagged
printf '# Rule missing reviewed\n' > "$fixture/.claude/rules/rev-missing.md"
cat > "$fixture/.claude/rules/rev-placeholder.md" <<'EOF'
---
created: 2026-07-04
modified: 2026-07-04
reviewed: YYYY-MM-DD
---

# Rule with placeholder reviewed
EOF
cat > "$fixture/.claude/rules/rev-ok.md" <<'EOF'
---
created: 2026-07-04
modified: 2026-07-04
reviewed: 2026-07-04
---

# Rule with a real reviewed date

A body example that documents the template placeholder must NOT be flagged:

```yaml
reviewed: YYYY-MM-DD
```
EOF

cat > "$fixture/CLAUDE.md" <<'EOF'
## Rules
| Rule | Purpose |
|------|---------|
| `.claude/rules/indexed.md` | listed |
| `.claude/rules/rev-missing.md` | reviewed fixture |
| `.claude/rules/rev-placeholder.md` | reviewed fixture |
| `.claude/rules/rev-ok.md` | reviewed fixture |
EOF

# marketplace has a ghost plugin (gamma) that has no dir on disk
cat > "$fixture/.claude-plugin/marketplace.json" <<'EOF'
{ "name": "m", "plugins": [
  {"name": "alpha-plugin"}, {"name": "beta-plugin"}, {"name": "gamma-plugin"} ] }
EOF
cat > "$fixture/release-please-config.json" <<'EOF'
{ "packages": { "alpha-plugin": {}, "beta-plugin": {}, "gamma-plugin": {} } }
EOF
cat > "$fixture/.release-please-manifest.json" <<'EOF'
{ "alpha-plugin": "1.0.0", "beta-plugin": "1.0.0", "gamma-plugin": "1.0.0" }
EOF
# PLUGIN-MAP.md header states a WRONG plugin count (2, actual marketplace 3) and
# a skill floor EXCEEDING disk (300+, actual 3). The body lists all plugins so
# Check 2's presence check stays clean; TEST G asserts only the header checks.
printf 'Navigation guide for 2 plugins and 300+ skills. Start here.\n\nalpha-plugin, beta-plugin, gamma-plugin\n' > "$fixture/docs/PLUGIN-MAP.md"

# alpha-plugin: 2 skills (mixed SKILL.md / skill.md) + 1 agent; beta-plugin: 1 skill, 0 agents
mkdir -p "$fixture/plugins/alpha-plugin/skills/s1" "$fixture/plugins/alpha-plugin/skills/s2" \
  "$fixture/plugins/alpha-plugin/agents" "$fixture/plugins/beta-plugin/skills/s1"
printf '# s\n' > "$fixture/plugins/alpha-plugin/skills/s1/SKILL.md"
printf '# s\n' > "$fixture/plugins/alpha-plugin/skills/s2/skill.md"
printf '# a\n' > "$fixture/plugins/alpha-plugin/agents/a1.md"
printf '# s\n' > "$fixture/plugins/beta-plugin/skills/s1/skill.md"

# README states a wrong count for alpha (5, actual 2), a correct one for beta (1),
# and wrong headline totals (2 plugins / 21 agents; actual 3 / 1).
cat > "$fixture/README.md" <<'EOF'
A curated collection of 2 Claude Code plugins providing 300+ skills and 21 agents for development workflows.

| Plugin | Skills | Description |
|--------|--------|-------------|
| **alpha-plugin** | 5 | wrong skill count |
| **beta-plugin** | 1 | correct skill count |
EOF

# Diagram: alpha node correct (2 skills + 1 agent), beta node wrong (5 skills),
# and a command-analytics node naming a plugin dir that does not exist.
mkdir -p "$fixture/docs/diagrams"
cat > "$fixture/docs/diagrams/plugin-relationships.d2" <<'EOF'
title: "Fixture" {
  shape: text
}
alpha: {
  label: "alpha\n2 skills + 1 agent"
}
beta: {
  label: "beta\n5 skills"
}
analytics: {
  label: "command-analytics\n4 skills"
}
EOF

# --- Check 6 fixture: a COMMITTED .svg that disagrees with the .d2 (#2453) ----
# Mimics the d2-emitted tspan pair, one node per state:
#   alpha     — label matches the .d2 exactly        → must NOT be flagged
#   beta      — label disagrees ("1 skills" vs "5")  → diagram_svg_stale
#   analytics — absent from the .svg entirely        → diagram_svg_node_missing
# A check hardwired to flag every node would fail the alpha control; a check
# that silently found nothing would fail the DIAGRAM_SVG_NODES=3 assertion.
cat > "$fixture/docs/diagrams/plugin-relationships.svg" <<'EOF'
<?xml version="1.0" encoding="utf-8"?><svg xmlns="http://www.w3.org/2000/svg" data-d2-version="v0.7.1"><text><tspan x="1.0" y="1.0">alpha</tspan><tspan x="1.0" dy="18.5">2 skills + 1 agent</tspan></text><text><tspan x="2.0" y="2.0">beta</tspan><tspan x="2.0" dy="18.5">1 skills</tspan></text></svg>
EOF

# --- Check 7 fixture: plugin README `/<ns>:<name>` leading-cell rows (#2453) ---
# plugins/alpha-plugin/skills/ holds s1/ and s2/; the extra `longname-suffix/` directory
# carries no skill.md, so it is invisible to skill_count() and cannot disturb
# TEST D / TEST E counts — it exists only to prove resolution is EXACT.
#   /alpha:s1        → resolves via the bare `<name>/` form   → NOT flagged
#   /alpha:ghost     → resolves to nothing                    → readme_row_dangling
#   /alpha:longname  → only a LONGER dir shares the prefix    → readme_row_dangling
#                      (the pre-review prefix-tolerant rule would have hidden it)
# beta-plugin's README cites a skill owned by ANOTHER plugin — the cross-plugin
# shape that a namespace-blind resolver would hard-ERROR on a required gate:
#   /alpha:s2 in plugins/beta-plugin/README.md → resolves in alpha-plugin → NOT flagged
mkdir -p "$fixture/plugins/alpha-plugin/skills/longname-suffix"
cat > "$fixture/plugins/alpha-plugin/README.md" <<'EOF'
# alpha-plugin

| Skill | Description |
|-------|-------------|
| `/alpha:s1` | resolves via the bare name |
| `/alpha:ghost` | phantom row — no directory |
| `/alpha:longname` | prefix-only match against longname-suffix/ |
EOF
cat > "$fixture/plugins/beta-plugin/README.md" <<'EOF'
# beta-plugin

| Skill | Description |
|-------|-------------|
| `/alpha:s2` | legitimate cross-plugin row |
EOF

echo "=== TEST B: unindexed rule flagged ==="
fx_out="$(bash "$checker" --project-dir "$fixture")"
assert "orphan.md should be flagged rule_not_indexed" "$(contains "$fx_out" "rule_not_indexed.*orphan.md")"

echo "=== TEST C: ghost plugin flagged + --strict exit code ==="
assert "gamma-plugin should be flagged plugin_map_drift" "$(contains "$fx_out" "plugin_map_drift.*gamma-plugin")"
assert "fixture STATUS should be ERROR" "$([ "$(field "$fx_out" STATUS)" = "ERROR" ] && echo true || echo false)"

strict_rc=0
bash "$checker" --project-dir "$fixture" --strict >/dev/null || strict_rc=$?
assert "--strict should exit 1 on ERROR drift" "$([ "$strict_rc" -eq 1 ] && echo true || echo false)"

clean_rc=0
bash "$checker" --project-dir "$repo_root" --strict >/dev/null || clean_rc=$?
assert "--strict should exit 0 on clean repo" "$([ "$clean_rc" -eq 0 ] && echo true || echo false)"

echo "=== TEST D: per-plugin count drift flagged, correct row not flagged ==="
assert "alpha-plugin wrong skill count should be flagged doc_count_drift" \
  "$(contains "$fx_out" "doc_count_drift.*alpha-plugin has 5 skills but 2")"
assert "beta-plugin correct count should NOT be flagged" \
  "$([ "$(contains "$fx_out" "doc_count_drift.*beta-plugin")" = "false" ] && echo true || echo false)"
assert "README headline plugin-count drift should be flagged" \
  "$(contains "$fx_out" "doc_count_drift.*headline states 2 plugins")"
assert "README headline agent-count drift should be flagged" \
  "$(contains "$fx_out" "doc_count_drift.*headline states 21 agents")"

echo "=== TEST E: diagram node drift flagged, correct node not flagged (#1523) ==="
assert "command-analytics dangling node should be flagged diagram_node_dangling" \
  "$(contains "$fx_out" "diagram_node_dangling.*command-analytics")"
assert "beta diagram node wrong count should be flagged diagram_count_drift" \
  "$(contains "$fx_out" "diagram_count_drift.*beta has 5 skills but 1")"
assert "alpha diagram node correct count should NOT be flagged" \
  "$([ "$(contains "$fx_out" "diagram_count_drift.*alpha")" = "false" ] && echo true || echo false)"

echo "=== TEST F: rule reviewed: frontmatter presence + placeholder (#1851) ==="
assert "rev-missing.md should be flagged rule_reviewed_missing" \
  "$(contains "$fx_out" "rule_reviewed_missing.*rev-missing.md")"
assert "rev-placeholder.md should be flagged rule_reviewed_placeholder" \
  "$(contains "$fx_out" "rule_reviewed_placeholder.*rev-placeholder.md")"
assert "rev-ok.md (real date) should NOT be flagged missing" \
  "$([ "$(contains "$fx_out" "rule_reviewed_missing.*rev-ok.md")" = "false" ] && echo true || echo false)"
assert "rev-ok.md (body YYYY example) should NOT be flagged placeholder" \
  "$([ "$(contains "$fx_out" "rule_reviewed_placeholder.*rev-ok.md")" = "false" ] && echo true || echo false)"

echo "=== TEST G: PLUGIN-MAP.md header total drift flagged, correct header not flagged (#1948) ==="
assert "PLUGIN-MAP header wrong plugin-count should be flagged doc_count_drift" \
  "$(contains "$fx_out" "doc_count_drift.*PLUGIN-MAP.md header states 2 plugins")"
assert "PLUGIN-MAP header skill-floor exceeding disk should be flagged doc_count_drift" \
  "$(contains "$fx_out" "doc_count_drift.*PLUGIN-MAP.md header claims 300+ skills")"

# Correct-header sub-case: rewrite the header to match disk (3 plugins, floor 3)
# and assert the PLUGIN-MAP header checks produce no drift.
printf 'Navigation guide for 3 plugins and 3+ skills. Start here.\n\nalpha-plugin, beta-plugin, gamma-plugin\n' > "$fixture/docs/PLUGIN-MAP.md"
fx_ok_out="$(bash "$checker" --project-dir "$fixture")"
assert "PLUGIN-MAP correct header should NOT be flagged for plugin count" \
  "$([ "$(contains "$fx_ok_out" "PLUGIN-MAP.md header states")" = "false" ] && echo true || echo false)"
assert "PLUGIN-MAP correct header should NOT be flagged for skill floor" \
  "$([ "$(contains "$fx_ok_out" "PLUGIN-MAP.md header claims")" = "false" ] && echo true || echo false)"

echo "=== TEST H: committed .svg vs .d2 source, and --strict gates on it (#2453) ==="
assert "beta .svg label disagreeing with the .d2 should be flagged diagram_svg_stale" \
  "$(contains "$fx_out" "diagram_svg_stale.*renders beta as '1 skills'")"
assert "a .d2 node absent from the .svg should be flagged diagram_svg_node_missing" \
  "$(contains "$fx_out" "diagram_svg_node_missing.*command-analytics")"
assert "alpha .svg label matching the .d2 should NOT be flagged" \
  "$([ "$(contains "$fx_out" "diagram_svg_stale.*renders alpha")" = "false" ] && echo true || echo false)"
assert "DIAGRAM_SVG_NODES should count the .d2 nodes compared (3)" \
  "$([ "$(field "$fx_out" DIAGRAM_SVG_NODES)" = "3" ] && echo true || echo false)"
assert "diagram_svg_stale names the docs-refresh install path for sessions without d2 (#3487)" \
  "$(contains "$fx_out" "diagram_svg_stale.*no d2 installed: .claude/skills/docs-refresh/SKILL.md § Cloud sessions")"
assert "diagram_svg_node_missing names the same install path (#3487)" \
  "$(contains "$fx_out" "diagram_svg_node_missing.*no d2 installed: .claude/skills/docs-refresh/SKILL.md § Cloud sessions")"
assert "diagram_svg_stale must be ERROR, not WARN, so --strict can gate it" \
  "$(contains "$fx_out" "SEVERITY=ERROR TYPE=diagram_svg_stale")"

# The #2450 shape end-to-end: a repo whose ONLY drift is a stale .svg must exit
# non-zero under --strict. Before this check the same repo exited 0 (WARN-free
# STATUS=OK), so a .d2 edit landed without re-rendering merged green.
svg_fx="$(mktemp -d)"
mkdir -p "$svg_fx/.claude/rules" "$svg_fx/.claude-plugin" "$svg_fx/docs/diagrams" \
  "$svg_fx/plugins/alpha-plugin/skills/s1" "$svg_fx/plugins/alpha-plugin/agents" \
  "$svg_fx/plugins/beta-plugin/skills/s1"
printf '# s\n' > "$svg_fx/plugins/alpha-plugin/skills/s1/SKILL.md"
printf '# a\n' > "$svg_fx/plugins/alpha-plugin/agents/a1.md"
printf '# s\n' > "$svg_fx/plugins/beta-plugin/skills/s1/skill.md"
cat > "$svg_fx/.claude/rules/indexed.md" <<'EOF'
---
created: 2026-08-21
modified: 2026-08-21
reviewed: 2026-08-21
---

# Indexed rule
EOF
cat > "$svg_fx/CLAUDE.md" <<'EOF'
## Rules
| Rule | Purpose |
|------|---------|
| `.claude/rules/indexed.md` | listed |
EOF
printf '{ "name": "m", "plugins": [ {"name": "alpha-plugin"}, {"name": "beta-plugin"} ] }\n' \
  > "$svg_fx/.claude-plugin/marketplace.json"
printf '{ "packages": { "alpha-plugin": {}, "beta-plugin": {} } }\n' > "$svg_fx/release-please-config.json"
printf '{ "alpha-plugin": "1.0.0", "beta-plugin": "1.0.0" }\n' > "$svg_fx/.release-please-manifest.json"
printf 'Navigation guide for 2 plugins and 2+ skills. Start here.\n\nalpha-plugin, beta-plugin\n' \
  > "$svg_fx/docs/PLUGIN-MAP.md"
cat > "$svg_fx/README.md" <<'EOF'
A curated collection of 2 Claude Code plugins providing 2+ skills and 1 agents for development workflows.

| Plugin | Skills | Description |
|--------|--------|-------------|
| **alpha-plugin** | 1 | correct |
| **beta-plugin** | 1 | correct |
EOF
cat > "$svg_fx/docs/diagrams/plugin-relationships.d2" <<'EOF'
alpha: {
  label: "alpha\n1 skills + 1 agent"
}
beta: {
  label: "beta\n1 skills"
}
EOF
cat > "$svg_fx/docs/diagrams/plugin-relationships.svg" <<'EOF'
<?xml version="1.0" encoding="utf-8"?><svg xmlns="http://www.w3.org/2000/svg" data-d2-version="v0.7.1"><text><tspan x="1.0" y="1.0">alpha</tspan><tspan x="1.0" dy="18.5">1 skills + 1 agent</tspan></text><text><tspan x="2.0" y="2.0">beta</tspan><tspan x="2.0" dy="18.5">1 skills</tspan></text></svg>
EOF
# Confirm the fixture is green FIRST, so the red below is attributable to the
# .d2 edit alone.
healed_rc=0
bash "$checker" --project-dir "$svg_fx" --strict >/dev/null || healed_rc=$?
assert "fixture whose .svg agrees with its .d2 should exit 0 under --strict" \
  "$([ "$healed_rc" -eq 0 ] && echo true || echo false)"

# Now the #2450 move: grow a skill, bump the .d2 count and the README /
# PLUGIN-MAP totals that track it, but do NOT re-render the .svg.
mkdir -p "$svg_fx/plugins/beta-plugin/skills/s2"
printf '# s\n' > "$svg_fx/plugins/beta-plugin/skills/s2/skill.md"
cat > "$svg_fx/docs/diagrams/plugin-relationships.d2" <<'EOF'
alpha: {
  label: "alpha\n1 skills + 1 agent"
}
beta: {
  label: "beta\n2 skills"
}
EOF
cat > "$svg_fx/README.md" <<'EOF'
A curated collection of 2 Claude Code plugins providing 3+ skills and 1 agents for development workflows.

| Plugin | Skills | Description |
|--------|--------|-------------|
| **alpha-plugin** | 1 | correct |
| **beta-plugin** | 2 | correct |
EOF
printf 'Navigation guide for 2 plugins and 3+ skills. Start here.\n\nalpha-plugin, beta-plugin\n' \
  > "$svg_fx/docs/PLUGIN-MAP.md"
stale_out="$(bash "$checker" --project-dir "$svg_fx")"
stale_rc=0
bash "$checker" --project-dir "$svg_fx" --strict >/dev/null || stale_rc=$?
assert "a .d2 edit committed without re-rendering should be flagged diagram_svg_stale" \
  "$(contains "$stale_out" "diagram_svg_stale.*renders beta as '1 skills'")"
assert "--strict must exit 1 when the ONLY drift is a stale .svg (the #2450 shape)" \
  "$([ "$stale_rc" -eq 1 ] && echo true || echo false)"
assert "the stale .svg must be the SOLE finding (no collateral fixture drift)" \
  "$([ "$(field "$stale_out" ISSUE_COUNT)" = "1" ] && echo true || echo false)"
rm -rf "$svg_fx"

echo "=== TEST I: README /<ns>:<name> rows resolve to a skill directory (#2453) ==="
assert "a row naming no directory should be flagged readme_row_dangling" \
  "$(contains "$fx_out" "readme_row_dangling.*lists /alpha:ghost")"
assert "resolution must be EXACT — a longer directory sharing the prefix is not a match" \
  "$(contains "$fx_out" "readme_row_dangling.*lists /alpha:longname")"
assert "a row resolving via the bare <name>/ form should NOT be flagged" \
  "$([ "$(contains "$fx_out" "readme_row_dangling.*lists /alpha:s1")" = "false" ] && echo true || echo false)"
assert "a legitimate CROSS-PLUGIN row should NOT be flagged (namespace-aware)" \
  "$([ "$(contains "$fx_out" "readme_row_dangling.*lists /alpha:s2")" = "false" ] && echo true || echo false)"
assert "readme_row_dangling must be ERROR so --strict gates it" \
  "$(contains "$fx_out" "SEVERITY=ERROR TYPE=readme_row_dangling")"
assert "README_SKILL_ROWS should count every leading-cell row scanned (4)" \
  "$([ "$(field "$fx_out" README_SKILL_ROWS)" = "4" ] && echo true || echo false)"
assert "README_ROW_PLUGINS should count the plugin READMEs contributing rows (2)" \
  "$([ "$(field "$fx_out" README_ROW_PLUGINS)" = "2" ] && echo true || echo false)"

echo "=== TEST J: rule rows count only inside the ## Rules section (#2838 A-5) ==="
# A rule row appended AFTER the Rules table (CLAUDE.md:178-179 before #2838 put
# two rows under ## Conventions) renders as stray text, not a table row. The old
# whole-file grep let it satisfy the index; Check 1 must now report it missing.
# A prose mention of a non-existent rule outside the section is likewise not a
# table entry, so it must NOT be reported as rule_table_dangling.
rules_fx="$(mktemp -d)"
mkdir -p "$rules_fx/.claude/rules"
for r in in-table stray; do
  printf -- '---\nreviewed: 2026-10-16\n---\n# %s\n' "$r" > "$rules_fx/.claude/rules/$r.md"
done
cat > "$rules_fx/CLAUDE.md" <<'EOF'
# fixture

## Rules

| Rule | Purpose |
|------|---------|
| `.claude/rules/in-table.md` | indexed in the table |

See `.claude/rules/prose-only.md` for nothing in particular.

## Conventions

- a list item
| `.claude/rules/stray.md` | stray row outside the Rules table |
EOF
rules_fx_out="$(bash "$checker" --project-dir "$rules_fx")"
assert "a rule row outside the ## Rules section should be flagged rule_not_indexed" \
  "$(contains "$rules_fx_out" "rule_not_indexed.*stray.md")"
assert "a rule row inside the ## Rules table should NOT be flagged" \
  "$([ "$(contains "$rules_fx_out" "rule_not_indexed.*in-table.md")" = "false" ] && echo true || echo false)"
assert "a prose mention outside the Rules table should NOT be flagged rule_table_dangling" \
  "$([ "$(contains "$rules_fx_out" "rule_table_dangling.*prose-only.md")" = "false" ] && echo true || echo false)"
assert "RULES_IN_TABLE should count only the in-section row (1)" \
  "$([ "$(field "$rules_fx_out" RULES_IN_TABLE)" = "1" ] && echo true || echo false)"
rm -rf "$rules_fx"

echo "=== TEST K: README skill-table leading cells resolve to a directory (#3149) ==="
tbl_fx="$(mktemp -d)"
mkdir -p "$tbl_fx/.claude/rules" "$tbl_fx/plugins/zeta-plugin/skills/zeta-real" \
  "$tbl_fx/plugins/zeta-plugin/skills/zeta-ground-short"
printf '# stub\n' > "$tbl_fx/plugins/zeta-plugin/skills/zeta-real/SKILL.md"
printf '# stub\n' > "$tbl_fx/plugins/zeta-plugin/skills/zeta-ground-short/SKILL.md"
cat > "$tbl_fx/plugins/zeta-plugin/README.md" <<'EOF2'
# zeta-plugin

## Skills

| Skill | Command | Description |
|-------|---------|-------------|
| zeta-real | `/zeta:real` | exists |
| `zeta-phantom` | `/zeta:phantom` | no directory |
| zeta-short | — | shorthand for nothing |
| ground-short | — | shorthand for the longer zeta-ground-short dir |
| zeta-ground-short | `/zeta:ground-short` | exists |

## Planned Skills

| Skill | Purpose |
|-------|---------|
| `zeta-future` | declared intent, not presence |

## Agents

| Agent | Description |
|-------|-------------|
| `zeta-agent` | not a skill table |
EOF2
tbl_out="$(bash "$checker" --project-dir "$tbl_fx")"
assert "a phantom skill-table row should be flagged readme_table_row_dangling" \
  "$(contains "$tbl_out" "readme_table_row_dangling.*zeta-phantom")"
assert "a shorthand skill-table row should be flagged" \
  "$(contains "$tbl_out" "readme_table_row_dangling.*zeta-short")"
assert "a shorthand whose longer-named dir exists should be flagged (exact match, not suffix)" \
  "$(contains "$tbl_out" "readme_table_row_dangling.*lists ground-short ")"
assert "the full-name row for that dir should NOT be flagged" \
  "$([ "$(contains "$tbl_out" "readme_table_row_dangling.*lists zeta-ground-short ")" = "false" ] && echo true || echo false)"
assert "a resolving row should NOT be flagged" \
  "$([ "$(contains "$tbl_out" "readme_table_row_dangling.*zeta-real")" = "false" ] && echo true || echo false)"
assert "a row under a Planned heading should NOT be flagged" \
  "$([ "$(contains "$tbl_out" "zeta-future")" = "false" ] && echo true || echo false)"
assert "an Agent table should NOT be flagged" \
  "$([ "$(contains "$tbl_out" "zeta-agent")" = "false" ] && echo true || echo false)"
assert "readme_table_row_dangling must be ERROR so --strict gates it" \
  "$(contains "$tbl_out" "SEVERITY=ERROR TYPE=readme_table_row_dangling")"
assert "README_TABLE_ROWS should count the 5 scanned rows" \
  "$([ "$(field "$tbl_out" README_TABLE_ROWS)" = "5" ] && echo true || echo false)"
bash "$checker" --project-dir "$tbl_fx" --strict >/dev/null 2>&1
strict_rc=$?
assert "--strict should exit 1 on a phantom skill-table row" \
  "$([ "$strict_rc" = "1" ] && echo true || echo false)"
rm -rf "$tbl_fx"

echo "=== TEST L: local skill names vs Claude Code bundled skills (#3185) ==="
bs_fx="$(mktemp -d)"
if [ -z "$bs_fx" ] || [ ! -d "$bs_fx" ]; then echo "mktemp failed" >&2; exit 1; fi
mkdir -p "$bs_fx/.claude/rules" "$bs_fx/.claude/skills/plugin-authoring" \
  "$bs_fx/.claude/skills/renamed-dir" "$bs_fx/.claude/skills/marketplace-authoring"
printf -- '---\nname: plugin-authoring\n---\n# x\n' > "$bs_fx/.claude/skills/plugin-authoring/SKILL.md"
printf -- '---\nname: plugin-authoring\n---\n# x\n' > "$bs_fx/.claude/skills/renamed-dir/SKILL.md"
printf -- '---\nname: marketplace-authoring\n---\n# x\n' > "$bs_fx/.claude/skills/marketplace-authoring/SKILL.md"
# shellcheck disable=SC2016  # the backticks are literal markdown, not expansions
printf -- '---\nreviewed: 2026-11-02\n---\n# r\nFollow `/plugin-authoring` here.\nClaude Code bundles a skill named `plugin-authoring`.\n' \
  > "$bs_fx/.claude/rules/r.md"
# shellcheck disable=SC2016  # the backticks are literal markdown, not expansions
printf '## Authoring\n\nInvoke `/plugin-authoring` for the checklist.\n\n## Rules\n| Rule | Purpose |\n|------|---------|\n| `.claude/rules/r.md` | r |\n' \
  > "$bs_fx/CLAUDE.md"
bs_out="$(bash "$checker" --project-dir "$bs_fx")"
assert "a local skill dir named after a bundled skill should be flagged local_skill_name_collision" \
  "$(contains "$bs_out" "SEVERITY=ERROR TYPE=local_skill_name_collision MSG=.claude/skills/plugin-authoring ")"
assert "a local skill whose frontmatter name collides should be flagged even under another dir" \
  "$(contains "$bs_out" "TYPE=local_skill_name_collision MSG=.claude/skills/renamed-dir ")"
assert "a non-colliding local skill should NOT be flagged" \
  "$([ "$(contains "$bs_out" "local_skill_name_collision MSG=.claude/skills/marketplace-authoring")" = "false" ] && echo true || echo false)"
assert "a CLAUDE.md /plugin-authoring pointer should be flagged bundled_skill_pointer" \
  "$(contains "$bs_out" "SEVERITY=ERROR TYPE=bundled_skill_pointer MSG=CLAUDE.md:3:")"
assert "a rule /plugin-authoring pointer should be flagged bundled_skill_pointer" \
  "$(contains "$bs_out" "TYPE=bundled_skill_pointer MSG=.claude/rules/r.md:5:")"
assert "a prose mention of the bundled name without the slash should NOT be flagged" \
  "$([ "$(contains "$bs_out" "bundled_skill_pointer MSG=.claude/rules/r.md:6:")" = "false" ] && echo true || echo false)"
assert "LOCAL_SKILLS should count the 3 local skills" \
  "$([ "$(field "$bs_out" LOCAL_SKILLS)" = "3" ] && echo true || echo false)"
bash "$checker" --project-dir "$bs_fx" --strict >/dev/null 2>&1
strict_rc=$?
assert "--strict should exit 1 on a bundled-name collision" \
  "$([ "$strict_rc" = "1" ] && echo true || echo false)"
rm -rf "$bs_fx"

echo "=== TEST M: the check-docs-index pre-commit trigger fires on a plugin README (#3164) ==="
# Checks 7 and 8 audit <plugin>/README.md, but before #3164 the hook's `files:`
# pattern did not match that path, so a README-only commit got no local signal.
precommit_match() {
  # precommit_match <candidate-path> — "true" when the check-docs-index hook selects it
  python3 - "$repo_root/.pre-commit-config.yaml" "$1" <<'PY'
import re, sys, yaml
cfg_path, candidate = sys.argv[1], sys.argv[2]
cfg = yaml.safe_load(open(cfg_path))
hooks = [h for r in cfg["repos"] for h in r.get("hooks") or [] if h.get("id") == "check-docs-index"]
if len(hooks) != 1:
    print("ERROR: expected exactly 1 check-docs-index hook, found %d" % len(hooks))
    raise SystemExit(0)
include = hooks[0].get("files", "")
exclude = hooks[0].get("exclude") or cfg.get("exclude") or "^$"
try:
    from pre_commit.commands.run import filter_by_include_exclude as filt
    hit = bool(list(filt([candidate], include, exclude)))
except Exception:
    hit = bool(re.search(include, candidate)) and not re.search(exclude, candidate)
print("true" if hit else "false")
PY
}
not_true() { [ "$1" = "false" ] && echo true || echo false; }
assert "pre-commit selects a plugin README (the Check 7/8 surface)" \
  "$(precommit_match 'plugins/git-plugin/README.md')"
# Guard integrity: the pattern must not widen to every README or every file.
assert "pre-commit still selects a plugin skill (existing trigger kept)" \
  "$(precommit_match 'plugins/git-plugin/skills/git-commit/SKILL.md')"
assert "pre-commit still selects the root README.md" "$(precommit_match 'README.md')"
assert "pre-commit selects the Check 10 README baseline" \
  "$(precommit_match 'scripts/docs-index-readme-baseline.txt')"
assert "pre-commit ignores a README nested in a plugin's non-catalogue directory" \
  "$(not_true "$(precommit_match 'plugins/git-plugin/hooks/README.md')")"
assert "pre-commit ignores a README in a non-plugin directory" \
  "$(not_true "$(precommit_match 'docs/README.md')")"

echo "=== TEST N: every skill directory is named in its plugin README (#3164) ==="
rv_fx="$(mktemp -d)"
if [ -z "$rv_fx" ] || [ ! -d "$rv_fx" ]; then echo "mktemp failed" >&2; exit 1; fi
for rv_s in listed-skill gamma-thing missing-skill alpha-one based-skill; do
  mkdir -p "$rv_fx/plugins/gamma-plugin/skills/$rv_s"
  printf -- '---\nname: %s\n---\n# x\n' "$rv_s" > "$rv_fx/plugins/gamma-plugin/skills/$rv_s/SKILL.md"
done
# shellcheck disable=SC2016  # the backticks are literal markdown, not expansions
printf '# gamma-plugin\n\n| Skill | What |\n|---|---|\n| `listed-skill` | plain name |\n| `/gamma:thing` | invocation form |\n\nSee also `alpha-one-two`, a longer name.\n' \
  > "$rv_fx/plugins/gamma-plugin/README.md"
mkdir -p "$rv_fx/scripts"
printf '# baseline\ngamma-plugin/based-skill\ngamma-plugin/listed-skill\ngamma-plugin/ghost\n' \
  > "$rv_fx/scripts/docs-index-readme-baseline.txt"
rv_out="$(bash "$checker" --project-dir "$rv_fx")"
assert "a skill named nowhere in its README should be flagged readme_skill_missing" \
  "$(contains "$rv_out" "SEVERITY=WARN TYPE=readme_skill_missing MSG=plugins/gamma-plugin/skills/missing-skill/ ")"
assert "a name that only prefixes a longer README mention should still be flagged" \
  "$(contains "$rv_out" "TYPE=readme_skill_missing MSG=plugins/gamma-plugin/skills/alpha-one/ ")"
assert "a skill named plainly should NOT be flagged" \
  "$(not_true "$(contains "$rv_out" "readme_skill_missing MSG=plugins/gamma-plugin/skills/listed-skill/")")"
assert "a skill named by its /<ns>:<name> invocation should NOT be flagged" \
  "$(not_true "$(contains "$rv_out" "readme_skill_missing MSG=plugins/gamma-plugin/skills/gamma-thing/")")"
assert "a baselined omission should NOT be flagged" \
  "$(not_true "$(contains "$rv_out" "readme_skill_missing MSG=plugins/gamma-plugin/skills/based-skill/")")"
assert "a baseline entry that is now mentioned should be flagged readme_baseline_stale" \
  "$(contains "$rv_out" "SEVERITY=WARN TYPE=readme_baseline_stale MSG=gamma-plugin/listed-skill ")"
assert "a baseline entry whose directory is gone should be flagged readme_baseline_stale" \
  "$(contains "$rv_out" "TYPE=readme_baseline_stale MSG=gamma-plugin/ghost ")"
assert "README_SKILLS_CHECKED should count the 5 skill directories" \
  "$([ "$(field "$rv_out" README_SKILLS_CHECKED)" = "5" ] && echo true || echo false)"
rm -rf "$rv_fx"

echo "=== TEST O: a checkout root named *-plugin is not a plugin dir (#3724) ==="
wt_parent="$(mktemp -d)"
if [ -z "$wt_parent" ] || [ ! -d "$wt_parent" ]; then echo "mktemp failed" >&2; exit 1; fi
wt_root="$wt_parent/x-plugin"
mkdir -p "$wt_root/.claude-plugin" "$wt_root/plugins/alpha-plugin"
printf '{ "plugins": [ { "name": "alpha-plugin" } ] }\n' > "$wt_root/.claude-plugin/marketplace.json"
printf '{ "packages": { "alpha-plugin": {} } }\n' > "$wt_root/release-please-config.json"
printf '{ "alpha-plugin": "1.0.0" }\n' > "$wt_root/.release-please-manifest.json"
wt_out="$(bash "$checker" --project-dir "$wt_root")"
assert "the checkout root should not be flagged plugin_map_drift" \
  "$(not_true "$(contains "$wt_out" "plugin_map_drift MSG=$wt_root ")")"
assert "no plugin_map_drift at all when the maps agree" \
  "$(not_true "$(contains "$wt_out" "plugin_map_drift")")"
rm -rf "$wt_parent"

echo "=== TEST R: REASON= on the non-OK path (#2760) ==="
contract="$repo_root/scripts/check-structured-output-contract.sh"
valid() { printf '%s\n' "$1" | bash "$contract" --validate - >/dev/null 2>&1 && echo true || echo false; }
assert "OK output carries no REASON=" "$([ "$(contains "$real_out" "^REASON=")" = false ] && echo true || echo false)"
assert "OK output satisfies the contract" "$(valid "$real_out")"
assert "ERROR REASON= is the first ERROR finding as TYPE: MSG" \
  "$(contains "$fx_out" "^REASON=[a-z_]*: ")"
assert "ERROR REASON= names an ERROR-severity type, not a WARN one" \
  "$(contains "$fx_out" "^REASON=\(plugin_map_drift\|rule_table_dangling\|diagram_node_dangling\|diagram_svg_node_missing\|diagram_svg_stale\|readme_row_dangling\): ")"
assert "ERROR REASON= counts the other findings" "$(contains "$fx_out" "^REASON=.* (+[0-9]* more)$")"
assert "ERROR output satisfies the contract" "$(valid "$fx_out")"
warn_fx="$(mktemp -d)"
mkdir -p "$warn_fx/.claude/rules"
printf -- '---\nreviewed: 2026-07-04\n---\n# a\n' > "$warn_fx/.claude/rules/a.md"
printf '## Rules\n| Rule | Purpose |\n|------|---------|\n' > "$warn_fx/CLAUDE.md"
warn_out="$(bash "$checker" --project-dir "$warn_fx")"
assert "WARN fixture reports STATUS=WARN" "$([ "$(field "$warn_out" STATUS)" = "WARN" ] && echo true || echo false)"
assert "WARN REASON= names the first WARN finding" "$(contains "$warn_out" "^REASON=rule_not_indexed: a.md exists")"
assert "WARN output satisfies the contract" "$(valid "$warn_out")"
rm -rf "$warn_fx"

echo ""
echo "=== SUMMARY ==="
echo "PASSED=$pass_count"
echo "FAILED=$fail_count"
if [ "$fail_count" -gt 0 ]; then echo "STATUS=FAIL"; exit 1; fi
echo "STATUS=OK"
