#!/usr/bin/env bash
# Regression test for scripts/check-agent-tool-selection.sh.
#
# Guards the read-before-edit half (issue #4073) and one row for each older rule:
#   A. the real repo passes, agents and brief templates
#   B. an agent granting Edit or Write without the line fails and is named, for
#      an inline `tools:`, a YAML list, and no `tools:` at all (inherits all)
#   C. the same agents pass with the line; a read-only agent passes without it,
#      and `Edit` in prose, in another key or inside a Bash(...) scope is no grant
#   D. brief templates without the line fail; with it they pass; a fenced template
#      that says Edit needs the line inside its own fence
#   E. a missing Tool Selection section and ancestry-based deletion still fail
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
checker="$repo_root/scripts/check-agent-tool-selection.sh"
work="$(mktemp -d "${TMPDIR:-/tmp}/agent-tool-selection.XXXXXX")"
trap 'rm -rf "$work"' EXIT

pass_count=0
fail_count=0
line='**Read before Edit/Write.** The harness tracks read-state per agent thread. Read first.'

# expect <0|1> <description> <pattern the output must hold> <agent file...>
expect() {
  local want="$1" desc="$2" pattern="$3" out rc=0
  shift 3
  out="$(bash "$checker" "$@" 2>&1)" || rc=$?
  if [ "$rc" -eq "$want" ] && grep -qF -- "$pattern" <<<"$out"; then
    pass_count=$((pass_count + 1))
  else
    echo "FAIL: $desc (rc=$rc, want $want)" >&2
    printf '%s\n' "$out" >&2
    fail_count=$((fail_count + 1))
  fi
}

# agent <name> <tools frontmatter, may be empty> <extra body line>
agent() {
  local path="$work/$1.md"
  {
    printf -- '---\nname: %s\n' "$1"
    [ -z "$2" ] || printf '%s\n' "$2"
    printf 'model: opus\n---\n\n## Tool Selection\n\nUse Glob and Grep.\n\n%s\n' "$3"
  } > "$path"
  printf '%s\n' "$path"
}

yaml_list=$'tools:\n  - Read\n  - Write'

expect 0 "A: the real repo passes" "have a Tool Selection section"

expect 1 "B: inline Edit without the line" "inline-bad.md: grants Edit or Write" "$(agent inline-bad 'tools: Read, Edit' '')"
expect 1 "B: YAML list Write without the line" "list-bad.md: grants Edit or Write" "$(agent list-bad "$yaml_list" '')"
expect 1 "B: no tools key without the line" "all-bad.md: grants Edit or Write" "$(agent all-bad '' '')"

expect 1 "B: a quoted wildcard" "star-bad.md: grants" "$(agent star-bad 'tools: "*"' '')"
expect 1 "B: NotebookEdit" "nb-bad.md: grants" "$(agent nb-bad 'tools: [Read, NotebookEdit]' '')"
expect 1 "B: only Edit disallowed leaves Write" "half-bad.md: grants" "$(agent half-bad 'disallowedTools: Edit' '')"

expect 0 "C: inline Edit with the line" "All 1 agent" "$(agent inline-ok 'tools: Read, Edit' "$line")"
expect 0 "C: YAML list Write with the line" "All 1 agent" "$(agent list-ok "$yaml_list" "$line")"
expect 0 "C: a YAML comment is no grant" "All 1 agent" "$(agent comment $'tools:\n  - Read  # never Edit\n  # - Write' '')"
expect 0 "C: every edit tool disallowed" "All 1 agent" "$(agent denied 'disallowedTools: Edit, Write, NotebookEdit' '')"
expect 0 "C: read-only agent needs no line" "All 1 agent" "$(agent reader 'tools: Read, Glob, Grep' 'Never Edit or Write.')"
expect 0 "C: Edit in another key is no grant" "All 1 agent" "$(agent other-key $'tools: Read\ndescription: Edit nothing' '')"
expect 0 "C: Edit inside a Bash scope is no grant" "All 1 agent" "$(agent scoped 'tools: Read, Bash(just Edit *)' '')"

reader="$(agent reader2 'tools: Read' '')"
printf '# Templates\n' > "$work/briefs.md"
export CHECK_AGENT_BRIEF_TEMPLATES="$work/briefs.md"
expect 1 "D: templates without the line" "briefs.md: missing the read-before-edit line" "$reader"
printf '%s\n' "$line" >> "$work/briefs.md"
expect 0 "D: templates with the line" "All 1 agent" "$reader"
printf '\n```markdown\nRead first, then Edit.\n```\n' >> "$work/briefs.md"
expect 1 "D: an editing template without the line of its own" "briefs.md:4: the brief template says Edit" "$reader"
printf '# Templates\n\n```markdown\nRead first, then Edit.\n%s\n```\n' "$line" > "$work/briefs.md"
expect 0 "D: an editing template that carries the line" "All 1 agent" "$reader"
printf '# Templates\n' > "$work/briefs.md"
expect 1 "D: a default run checks the templates" "briefs.md: missing the read-before-edit line"
unset CHECK_AGENT_BRIEF_TEMPLATES

printf -- '---\nname: bare\ntools: Read\n---\nBody.\n' > "$work/bare.md"
expect 1 "E: missing section" "missing '## Tool Selection' section" "$work/bare.md"
expect 1 "E: ancestry-based deletion" "ancestry-based branch cleanup" "$(agent prune 'tools: Read' 'git branch --merged main | xargs git branch -d')"

echo "=== RESULTS: $pass_count passed, $fail_count failed ==="
[ "$fail_count" -eq 0 ]
