#!/usr/bin/env bash
# check-justfile-templates.sh — semantic gate for the justfile templates that
# configure-justfile and justfile-expert hand to projects.
#
# Background: configure-justfile's template set `positional-arguments` but
# forwarded `*args` as `{{args}}`, which re-splits a quoted argument; its
# Python `lint` ran `ruff check` without `ruff format --check`, so a clean
# `just lint` did not mean a green CI lint job; and its audit failed any
# justfile without a `help` recipe. An FVH comparison of org justfile schemes
# (2026-10) listed all three against the skill.
#
# Semantic invariants (.claude/rules/regression-testing.md):
#   1. In every ```just fence of the template files that sets
#      `positional-arguments`, no line interpolates `{{args}}` / `{{ ARGS }}`.
#   2. Each template file's Python `lint` recipe runs `ruff format --check`.
#   3. configure-justfile/SKILL.md does not rate a missing `help` as FAIL.
#   4. The configure-justfile universal template and justfile-expert's
#      standard recipes carry `[group(` attributes.
#
# Usage: bash scripts/check-justfile-templates.sh [--project-dir DIR]
# Output: STATUS= / ISSUE_COUNT= / REASON= per
# .claude/rules/structured-script-output.md.
# Exit: 0 OK, 1 an invariant is broken, 2 usage error.

set -uo pipefail

ROOT_DIR=""
while [ $# -gt 0 ]; do
  case "$1" in
    --project-dir) ROOT_DIR="${2:-}"; shift 2 ;;
    *) echo "Usage: check-justfile-templates.sh [--project-dir DIR]" >&2; exit 2 ;;
  esac
done
[ -n "$ROOT_DIR" ] || ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

CJ="$ROOT_DIR/plugins/configure-plugin/skills/configure-justfile"
JE="$ROOT_DIR/plugins/tools-plugin/skills/justfile-expert"
TEMPLATES=(
  "$CJ/REFERENCE.md"
  "$JE/REFERENCE.md"
  "$JE/references/standard-recipes.md"
)

issues=()
add() { issues+=("SEVERITY=ERROR TYPE=$1 MSG=$2"); }
rel() { echo "${1#"$ROOT_DIR"/}"; }

# 1. {{args}} inside a just fence that sets positional-arguments.
#    Prints "<line>:<text>" for each offending line.
args_in_positional_fences() {
  awk '
    /^```just/ { infence = 1; pos = 0; n = 0; next }
    infence && /^```/ {
      if (pos) for (i = 1; i <= n; i++) print buf[i]
      infence = 0; next
    }
    infence {
      if ($0 ~ /^set positional-arguments/) pos = 1
      if (tolower($0) ~ /\{\{ *args *\}\}/) buf[++n] = NR ":" $0
    }
  ' "$1"
}

for f in "${TEMPLATES[@]}"; do
  if [ ! -f "$f" ]; then
    add missing_file "$(rel "$f"): not found"
    continue
  fi
  while IFS= read -r hit; do
    [ -n "$hit" ] || continue
    add args_interpolated "$(rel "$f"):${hit%%:*}: {{args}} under set positional-arguments; forward \"\$@\" instead"
  done < <(args_in_positional_fences "$f")
done

# 2. Python lint includes the format check, in every file that shows one.
for f in "$CJ/REFERENCE.md" "$JE/REFERENCE.md"; do
  [ -f "$f" ] || continue
  if ! grep -qF 'uv run ruff format --check' "$f"; then
    add lint_without_format_check "$(rel "$f"): Python lint recipe does not run 'ruff format --check'"
  fi
done

# 3. help is optional in the audit.
if [ -f "$CJ/SKILL.md" ]; then
  # shellcheck disable=SC2016  # literal backticks in the pattern
  if grep -E '^\| *`help`' "$CJ/SKILL.md" | grep -q 'FAIL'; then
    add help_required "$(rel "$CJ/SKILL.md"): rates a missing help recipe as FAIL; default already lists recipes"
  fi
else
  add missing_file "$(rel "$CJ/SKILL.md"): not found"
fi

# 4. Templates group the listing.
for f in "$CJ/REFERENCE.md" "$JE/references/standard-recipes.md"; do
  [ -f "$f" ] || continue
  grep -qF '[group("' "$f" || add no_group_attributes "$(rel "$f"): template has no [group(\"...\")] attributes"
done

n=${#issues[@]}
echo "=== JUSTFILE TEMPLATES ==="
if [ "$n" -eq 0 ]; then
  echo "STATUS=OK"
  echo "ISSUE_COUNT=0"
  echo "=== END JUSTFILE TEMPLATES ==="
  exit 0
fi
first="${issues[0]#SEVERITY=ERROR TYPE=}"
reason="${first%% *}: ${first#* MSG=}"
[ "$n" -gt 1 ] && reason="${reason:0:180} (+$((n - 1)) more)"
echo "STATUS=ERROR"
echo "REASON=${reason:0:200}"
echo "ISSUE_COUNT=$n"
echo "ISSUES:"
for i in "${issues[@]}"; do echo "  - $i"; done
echo "=== END JUSTFILE TEMPLATES ==="
exit 1
