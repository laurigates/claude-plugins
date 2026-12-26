#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016  # pass/fail both exit 0; backticks are literal Markdown
# Self-test for the overlap report of scripts/audit-skill-structure.py.
#
# Clusters are formed from skill NAMES; description similarity only flags pairs
# inside them. The report once claimed every cluster held a similar pair, and
# printed an empty pair table where there was none. Each case executes a copy
# of the shipped script on a planted tree, since its root is its own location.
#
# Usage: bash scripts/tests/test-audit-skill-structure.sh
set -uo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fixture="$(mktemp -d "${TMPDIR:-/tmp}/skill-structure-XXXXXX")"
[ -n "$fixture" ] && [ -d "$fixture" ] || { echo "FAIL: mktemp -d failed" >&2; exit 1; }
trap 'rm -rf "$fixture"' EXIT

PASSED=0
FAILED=0
pass() { PASSED=$((PASSED + 1)); }
fail() { FAILED=$((FAILED + 1)); echo "FAIL: $1" >&2; }
has_text() { grep -qF -- "$2" <<<"$1"; }

mkdir -p "$fixture/scripts"
cp "$repo_root/scripts/audit-skill-structure.py" "$fixture/scripts/"

skill() {
  # skill PLUGIN NAME DESCRIPTION
  local dir="$fixture/plugins/$1/skills/$2"
  mkdir -p "$dir"
  printf -- '---\nname: %s\ndescription: %s\n---\n\n# %s\n' "$2" "$3" "$2" >"$dir/SKILL.md"
}

run_audit() {
  python3 "$fixture/scripts/audit-skill-structure.py" >"$fixture/out.txt" 2>&1
  RC=$?
  REPORT="$(cat "$fixture/tmp/skill-audit/overlap-clusters.md" 2>/dev/null)"
}

# --- A: three skills share a name part, no descriptions are alike -----------
skill alpha-plugin frob-one "Polish brass knobs. Use when knobs look dull."
skill alpha-plugin frob-two "Reticulate splines nightly. Use when splines drift."
skill alpha-plugin frob-three "Catalog antique teapots. Use when teapots arrive."
run_audit
[ "$RC" -eq 0 ] && pass || fail "A: audit exits 0 (rc=$RC): $(cat "$fixture/out.txt")"
has_text "$REPORT" '## `alpha-plugin:frob-*` (plugin-prefix)' && pass || fail "A: the name cluster is reported"
has_text "$REPORT" "Clusters with a flagged pair: 0 of 1." && pass || fail "A: header counts clusters with a flagged pair"
has_text "$REPORT" "at least one pair" && fail "A: header must not claim every cluster has a similar pair" || pass
has_text "$REPORT" "**Flagged pairs:** none" && pass || fail "A: a cluster without pairs says so"
has_text "$REPORT" "| A | B |" && fail "A: no empty pair table" || pass

# --- B: a second cluster whose descriptions do overlap ----------------------
skill beta-plugin grob-one "Launder velvet curtains. Use when velvet curtains fade."
skill beta-plugin grob-two "Launder velvet curtains. Use when velvet curtains wrinkle."
skill beta-plugin grob-three "Sharpen garden shears. Use when shears dull."
run_audit
has_text "$REPORT" "Clusters with a flagged pair: 1 of " && pass || fail "B: one cluster has a flagged pair"
has_text "$REPORT" '| `plugins/beta-plugin/skills/grob-one/SKILL.md` | `plugins/beta-plugin/skills/grob-two/SKILL.md` |' \
  && pass || fail "B: the similar pair is listed"
first="$(grep -m1 '^## ' <<<"$REPORT")"
has_text "$first" "beta-plugin:grob-*" && pass || fail "B: the cluster with a pair sorts first (got: $first)"

echo "Passed: $PASSED, Failed: $FAILED"
[ "$FAILED" -eq 0 ]
