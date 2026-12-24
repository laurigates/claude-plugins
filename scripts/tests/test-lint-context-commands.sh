#!/usr/bin/env bash
# Regression test for scripts/lint-context-commands.sh — the regex denylist of
# known-bad SKILL.md `## Context` backtick command shapes.
#
# Guards:
#   A. a Context `which <tool>` probe is reported ERROR under rule
#      `which-in-context` and the script exits 1 (issue #2145 — `which` exits 1
#      silently when the tool is absent, aborting the skill before its body runs)
#   B. `which` outside a Context command line (fenced code, prose, a table cell)
#      is NOT flagged — the rule is anchored to `^- ...!\`...\``
#   C. a clean Context block exits 0 with no findings (guard integrity: the
#      new rule does not fire on everything)
#   D. the pre-existing `command-v-in-context` rule (#1205) still fires — a
#      sibling rule was not broken by the addition
#   E. the REAL repo has no `which` left in any Context block — pins the
#      project-init fix so a revert is caught
#   F. a Context command with escaped single quotes (`-name \'file\'`) is
#      reported ERROR under rule `escaped-single-quote` and the script exits 1
#      (issue #3207 — the quote characters reach find, so it never matches;
#      promoted from WARN once the tree was clean)
#   G. the same command with plain single quotes is NOT flagged
#   H. no configure-plugin SKILL.md carries the escaped-quote shape — pins the
#      #3207 part-1 fix so a revert is caught
#   I. no SKILL.md anywhere in the tree carries the escaped-quote shape — pins
#      the #3207 part-2 fix (blueprint, component-patterns, container, rust)
#   J. a Context `find -name` whose pattern contains a slash is reported ERROR
#      under rule `find-name-slash` and the script exits 1 (issue #3438 — -name
#      matches the basename only, so a pattern with '/' never matches)
#   K. the -path rewrite and slash-free -name patterns (including a start path
#      or a later -path that contains '/') are NOT flagged
#   L. no SKILL.md anywhere carries the slash-in--name shape — pins the
#      health-plugins and project-skill-scripts fix so a revert is caught
#   O. a Context `k6 version` / `k6 --version` probe is reported ERROR under
#      rule `optional-tool-probe-in-context` (#3873 — "command not found"
#      aborts the skill on every machine without k6)
#   P. no SKILL.md anywhere carries that probe — pins the configure-load-tests
#      fix so a revert is caught
#   Q. a Context `find` with -exec, -execdir, -ok or -delete is reported ERROR
#      under rule `find-exec-in-context` on each line (#3677 — no find grant
#      covers it, so the skill does not load in the default permission mode)
#   R. a Context grep on hardcoded files without `|| true` is reported ERROR,
#      single file, several files and a bare Makefile (the single-file rule
#      never matched before #3677)
#   S. `grep -s ... || true` and a plain find are NOT flagged, while another
#      `||` fallback still is
#   T. no SKILL.md anywhere carries the find -exec shape
#   U. the taskwarrior-plugin and health-plugin rules read plugins/<name>/ (they
#      pointed at the pre-#3087 root paths and matched nothing)
#   V. a shell variable or $(...) in a `!` span is ERROR `variable-in-context`,
#      in a fence too; $ARGUMENTS, $1 and ${CLAUDE_SKILL_DIR} are not flagged
#   W. an ellipsis sample span in prose is ERROR `sample-span-in-prose`
#
# The linter greps relative to its cwd, so each fixture is exercised by running
# it from a throwaway directory containing only that fixture.
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
linter="$repo_root/scripts/lint-context-commands.sh"

pass_count=0
fail_count=0
assert() {
  if [ "$2" = "true" ]; then
    pass_count=$((pass_count + 1))
  else
    echo "FAIL: $1" >&2
    fail_count=$((fail_count + 1))
  fi
}

workdir="$(mktemp -d)"
if [ -z "$workdir" ] || [ ! -d "$workdir" ]; then
  echo "invalid workdir: '$workdir'" >&2
  exit 1
fi
trap 'rm -rf "$workdir"' EXIT

mkdir -p "$workdir/which-ctx/skills/probe" \
         "$workdir/which-body/skills/probe" \
         "$workdir/clean/skills/probe" \
         "$workdir/command-v/skills/probe" \
         "$workdir/escaped-quote/skills/probe" \
         "$workdir/plain-quote/skills/probe" \
         "$workdir/name-slash/skills/probe" \
         "$workdir/name-noslash/skills/probe" \
         "$workdir/home-ctx/skills/probe" \
         "$workdir/home-body/skills/probe" \
         "$workdir/optional-tool/skills/probe" \
         "$workdir/find-exec/skills/probe" \
         "$workdir/grep-bare/skills/probe" \
         "$workdir/grep-tolerant/skills/probe" \
         "$workdir/or-echo/skills/probe" \
         "$workdir/variable/skills/probe" \
         "$workdir/substituted/skills/probe" \
         "$workdir/sample/skills/probe" \
         "$workdir/scoped/plugins/taskwarrior-plugin/skills/probe" \
         "$workdir/scoped/plugins/health-plugin/skills/probe"

# A fixture: the #2145 shape, verbatim.
cat > "$workdir/which-ctx/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- Current directory: !`pwd`
- GitHub CLI: !`which gh`
EOF

# B fixture: `which` appears only in a fenced block, in prose, and in a table —
# never as a `- Label: !`cmd`` Context command.
cat > "$workdir/which-body/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- Current directory: !`pwd`

## GitHub CLI Availability

Run `which gh` via the Bash tool, where a non-zero exit is survivable.

```bash
which gh
```

| Command | Meaning |
|---------|---------|
| `which gh` | prints the path, exits 1 when absent |
EOF

# C fixture: a clean Context block.
cat > "$workdir/clean/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- Current directory: !`pwd`
- Workflows: !`find .github/workflows -maxdepth 1 -name '*.yml'`
EOF

# D fixture: the pre-existing #1205 shape.
cat > "$workdir/command-v/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- Task CLI: !`command -v task`
EOF

# F fixture: the #3207 shape, verbatim from configure-status.
cat > "$workdir/escaped-quote/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- Gitleaks config: !`find . -maxdepth 1 -name \'.gitleaks.toml\'`
EOF

# G fixture: the fixed forms (plain quotes, and the -path rewrite).
cat > "$workdir/plain-quote/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- Gitleaks config: !`find . -maxdepth 1 -name '.gitleaks.toml'`
- Workflows dir: !`find . -maxdepth 2 -type d -path './.github/workflows'`
EOF

# J fixture: the two #3438 shapes, verbatim from health-plugins and
# project-skill-scripts.
cat > "$workdir/name-slash/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- Project settings exists: !`find . -maxdepth 1 -name '.claude/settings.json'`
- Skills with scripts: !`find . -name 'scripts/*.sh' -type f`
EOF

# K fixture: the fixed forms, plus slash-free -name patterns next to a start
# path or a -path that does contain '/'.
cat > "$workdir/name-noslash/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- Project settings exists: !`find . -maxdepth 2 -path './.claude/settings.json'`
- Skills with scripts: !`find . -path '*/scripts/*.sh' -type f`
- Workflows: !`find .github/workflows -maxdepth 1 -name '*.yml'`
- Rules: !`find . -maxdepth 3 -name '*.md' -path './.claude/rules/*'`
EOF

# M fixture: a Context command on a home-directory path (both spellings).
# O fixture: the #3873 shape — an optional binary probed in Context aborts
# the skill when the binary is absent ("command not found").
cat > "$workdir/optional-tool/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- k6 binary: !`k6 version`
- k6 again: !`k6 --version`
EOF

cat > "$workdir/home-ctx/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- Plugins: !`find ~/.claude/plugins -maxdepth 1`
- Settings: !`jq . $HOME/.claude/settings.json`
EOF

# N fixture: $HOME/ and ~/ outside a Context command line (#3854).
cat > "$workdir/home-body/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- Branch: !`git branch --show-current`

## Layout

```
$LOCAL_PROBES_DIR/  # default $HOME/claude-probes
```

Results land in ~/claude-probes or $HOME/claude-probes by default.
EOF

# Q fixture: the #3677 shapes. The last two lines are plain finds whose operand
# contains a flag-like word; they must not count.
cat > "$workdir/find-exec/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- A: !`find . -maxdepth 1 -name package.json -exec grep -l pact {} +`
- B: !`find . -maxdepth 1 -name a -execdir basename {} \;`
- C: !`find . -maxdepth 1 -name a -ok rm {} \;`
- D: !`find . -maxdepth 1 -name a -delete`
- E: !`find . -maxdepth 1 -name 'pre-exec.sh'`
- F: !`find . -maxdepth 1 -name 'x-delete-me'`
EOF

cat > "$workdir/grep-bare/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- One: !`grep -m1 version .project-standards.yaml`
- Two: !`grep -l pact package.json pyproject.toml`
- Make: !`grep -E '^a|b:' Makefile`
EOF

cat > "$workdir/grep-tolerant/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- One: !`grep -m1 -s version .project-standards.yaml || true`
- Two: !`grep -lsE 'pact|dredd' package.json pyproject.toml || true`
- Make: !`grep -sE '^a|b:' Makefile || true`
- Find: !`find . -maxdepth 1 -name package.json`
EOF

cat > "$workdir/or-echo/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- One: !`grep -s version VERSION || echo none`
EOF

cat > "$workdir/variable/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- CI: !`echo "CI=$CI"`
- Name: !`basename $(pwd)`
- Dir: !`echo "${TARGET_DIR:-none}"`

```markdown
- PR checks: !`gh pr checks $PR`
```
EOF

cat > "$workdir/substituted/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- Script: !`bash ${CLAUDE_SKILL_DIR}/scripts/x.sh`
- First: !`find . -maxdepth 1 -name "$1"`
- All: !`find . -maxdepth 1 -name "$ARGUMENTS"`
EOF

cat > "$workdir/sample/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
Harnesses that do not execute `` !`…` `` context commands show them as text.
EOF

cat > "$workdir/scoped/plugins/taskwarrior-plugin/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- Root: !`git rev-parse --show-toplevel`
EOF
cat > "$workdir/scoped/plugins/health-plugin/skills/probe/SKILL.md" <<'EOF'
---
name: probe
---
## Context

- Settings: !`find .claude -maxdepth 1 -name settings.json`
EOF

run_lint() {
  # Run the linter with the fixture dir as cwd; capture output and exit code.
  ( cd "$workdir/$1" && bash "$linter" 2>&1 )
}
lint_rc() {
  ( cd "$workdir/$1" && bash "$linter" >/dev/null 2>&1 )
  echo $?
}

# A. Context `which` → ERROR [which-in-context], exit 1
a_out="$(run_lint which-ctx)"
a_rc="$(lint_rc which-ctx)"
grep -q 'ERROR \[which-in-context\]' <<<"$a_out" && [ "$a_rc" -eq 1 ] && a_ok=true || a_ok=false
assert "A: Context \`which gh\` is ERROR [which-in-context] and exits 1 (#2145)" "$a_ok"

# B. `which` outside a Context command → not flagged
b_out="$(run_lint which-body)"
b_rc="$(lint_rc which-body)"
grep -q 'which-in-context' <<<"$b_out" && b_ok=false || b_ok=true
[ "$b_rc" -eq 0 ] || b_ok=false
assert "B: \`which\` in fenced code / prose / a table is NOT flagged" "$b_ok"

# C. clean Context block → no findings, exit 0
c_out="$(run_lint clean)"
c_rc="$(lint_rc clean)"
grep -q 'All context commands OK' <<<"$c_out" && [ "$c_rc" -eq 0 ] && c_ok=true || c_ok=false
assert "C: a clean Context block exits 0 with no findings" "$c_ok"

# D. sibling rule still fires
d_out="$(run_lint command-v)"
grep -q 'ERROR \[command-v-in-context\]' <<<"$d_out" && d_ok=true || d_ok=false
assert "D: pre-existing command-v-in-context rule still fires (#1205)" "$d_ok"

# E. the real repo carries no Context `which` (pins the project-init fix)
e_out="$( cd "$repo_root" && bash "$linter" 2>&1 )"
grep -q 'which-in-context' <<<"$e_out" && e_ok=false || e_ok=true
assert "E: no \`which\` remains in any Context block repo-wide" "$e_ok"

# F. escaped single quotes -> ERROR [escaped-single-quote], exit 1
f_out="$(run_lint escaped-quote)"
f_rc="$(lint_rc escaped-quote)"
grep -q 'ERROR \[escaped-single-quote\]' <<<"$f_out" && [ "$f_rc" -eq 1 ] && f_ok=true || f_ok=false
assert "F: Context find with escaped single quotes is ERROR [escaped-single-quote] and exits 1 (#3207)" "$f_ok"

# G. plain single quotes -> not flagged
g_out="$(run_lint plain-quote)"
grep -q 'All context commands OK' <<<"$g_out" && g_ok=true || g_ok=false
assert "G: plain single-quoted Context find commands are NOT flagged" "$g_ok"

# H. no configure-plugin file carries the escaped-quote shape (pins #3207 part 1)
h_hits="$(grep -A0 '\[escaped-single-quote\]' <<<"$e_out" | grep -c 'plugins/configure-plugin/' || true)"
[ "$h_hits" -eq 0 ] && h_ok=true || h_ok=false
assert "H: no configure-plugin Context command carries escaped single quotes (found $h_hits)" "$h_ok"

# I. no SKILL.md anywhere carries the escaped-quote shape (pins #3207 part 2)
i_hits="$(grep -c '\[escaped-single-quote\]' <<<"$e_out" || true)"
[ "$i_hits" -eq 0 ] && i_ok=true || i_ok=false
assert "I: no Context command in any SKILL.md carries escaped single quotes (found $i_hits)" "$i_ok"

# J. -name with a slash -> ERROR [find-name-slash], exit 1, both lines reported
j_out="$(run_lint name-slash)"
j_rc="$(lint_rc name-slash)"
j_hits="$(grep -c 'ERROR \[find-name-slash\]' <<<"$j_out" || true)"
[ "$j_hits" -eq 2 ] && [ "$j_rc" -eq 1 ] && j_ok=true || j_ok=false
assert "J: Context find -name with a slash is ERROR [find-name-slash] on both lines and exits 1 (#3438; found $j_hits)" "$j_ok"

# K. -path rewrites and slash-free -name patterns -> not flagged
k_out="$(run_lint name-noslash)"
grep -q 'All context commands OK' <<<"$k_out" && k_ok=true || k_ok=false
assert "K: -path rewrites and slash-free -name patterns are NOT flagged" "$k_ok"

# L. no SKILL.md anywhere carries the slash-in--name shape (pins #3438)
l_hits="$(grep -c '\[find-name-slash\]' <<<"$e_out" || true)"
[ "$l_hits" -eq 0 ] && l_ok=true || l_ok=false
assert "L: no Context find -name pattern in any SKILL.md contains a slash (found $l_hits)" "$l_ok"

# M. Context command on ~/ or $HOME/ -> ERROR [home-dir-in-context] on both lines
m_out="$(run_lint home-ctx)"
m_rc="$(lint_rc home-ctx)"
m_hits="$(grep -c 'ERROR \[home-dir-in-context\]' <<<"$m_out" || true)"
[ "$m_hits" -eq 2 ] && [ "$m_rc" -eq 1 ] && m_ok=true || m_ok=false
assert "M: Context ~/ and \$HOME/ commands are ERROR [home-dir-in-context] (found $m_hits)" "$m_ok"

# N. $HOME/ in fenced code or prose -> not flagged (#3854: unanchored alternation)
n_out="$(run_lint home-body)"
grep -q 'All context commands OK' <<<"$n_out" && n_ok=true || n_ok=false
assert "N: \$HOME/ and ~/ outside a Context command are NOT flagged (#3854)" "$n_ok"

# O. an optional binary's version probe in Context -> ERROR
#    [optional-tool-probe-in-context] on both lines (#3873)
o_out="$(run_lint optional-tool)"
o_rc="$(lint_rc optional-tool)"
o_hits="$(grep -c 'ERROR \[optional-tool-probe-in-context\]' <<<"$o_out" || true)"
[ "$o_hits" -eq 2 ] && [ "$o_rc" -eq 1 ] && o_ok=true || o_ok=false
assert "O: Context k6 version probes are ERROR [optional-tool-probe-in-context] (#3873; found $o_hits)" "$o_ok"

# P. no SKILL.md anywhere probes an optional binary in Context (pins the
#    configure-load-tests fix, #3873)
p_hits="$(grep -c '\[optional-tool-probe-in-context\]' <<<"$e_out" || true)"
[ "$p_hits" -eq 0 ] && p_ok=true || p_ok=false
assert "P: no Context command in any SKILL.md probes an optional binary (found $p_hits)" "$p_ok"

# Q. find -exec and friends -> ERROR [find-exec-in-context], four lines, exit 1
q_out="$(run_lint find-exec)"
q_rc="$(lint_rc find-exec)"
q_hits="$(grep -c 'ERROR \[find-exec-in-context\]' <<<"$q_out" || true)"
[ "$q_hits" -eq 4 ] && [ "$q_rc" -eq 1 ] && q_ok=true || q_ok=false
assert "Q: Context find -exec/-execdir/-ok/-delete is ERROR [find-exec-in-context] (#3677; found $q_hits of 4)" "$q_ok"

# R. grep on hardcoded files with no fallback -> ERROR, one rule each
r_out="$(run_lint grep-bare)"
r_ok=true
for r_rule in grep-hardcoded-single-file grep-hardcoded-multi-file grep-hardcoded-bare-file; do
  grep -q "ERROR \[$r_rule\]" <<<"$r_out" || r_ok=false
done
assert "R: Context grep on hardcoded files without || true is ERROR, all three rules (#3677)" "$r_ok"

# S. the tolerant form is clean; any other || fallback still warns
s_out="$(run_lint grep-tolerant)"
grep -q 'All context commands OK' <<<"$s_out" && s_ok=true || s_ok=false
assert "S: grep -s ... || true in Context is NOT flagged (#3677)" "$s_ok"
s2_out="$(run_lint or-echo)"
grep -q 'WARN \[shell-operator-or\]' <<<"$s2_out" && s2_ok=true || s2_ok=false
assert "S2: a || echo fallback still WARNs [shell-operator-or]" "$s2_ok"

# T. no SKILL.md anywhere carries the find -exec shape (pins #3677)
t_hits="$(grep -c '\[find-exec-in-context\]' <<<"$e_out" || true)"
[ "$t_hits" -eq 0 ] && t_ok=true || t_ok=false
assert "T: no Context command in any SKILL.md runs find -exec (found $t_hits)" "$t_ok"

# U. the plugin-scoped rules look under plugins/
u_out="$(run_lint scoped)"
grep -q 'ERROR \[git-rev-parse-in-context\]' <<<"$u_out" \
  && grep -q 'ERROR \[find-dotclaude-start-path\]' <<<"$u_out" && u_ok=true || u_ok=false
assert "U: taskwarrior- and health-plugin rules match under plugins/ (#3677)" "$u_ok"

# V. unresolvable words -> ERROR on all four lines, substituted ones clean
v_out="$(run_lint variable)"
v_hits="$(grep -c 'ERROR \[variable-in-context\]' <<<"$v_out" || true)"
[ "$v_hits" -eq 4 ] && v_ok=true || v_ok=false
assert "V: a shell variable or \$(...) in a span is ERROR (#3677; found $v_hits of 4)" "$v_ok"
v2_out="$(run_lint substituted)"
grep -q 'All context commands OK' <<<"$v2_out" && v2_ok=true || v2_ok=false
assert "V2: \$ARGUMENTS, \$1 and \${CLAUDE_SKILL_DIR} are NOT flagged" "$v2_ok"

# W. a sample span in prose
w_out="$(run_lint sample)"
grep -q 'ERROR \[sample-span-in-prose\]' <<<"$w_out" && w_ok=true || w_ok=false
assert "W: an ellipsis sample span in prose is ERROR [sample-span-in-prose] (#3677)" "$w_ok"

# X-Z. quoting-aware rules, each row measured with probe-skill-permissions.py
# (does the skill load?) on Claude Code 2.1.358 (#3677). A row is
# RULE<TAB>LINE; `-` means the line loads and must stay clean.
mkdir -p "$workdir/spans/skills/probe"
span_ok=true
while IFS=$'\t' read -r want span; do
  [ -n "$want" ] || continue
  printf -- '---\nname: probe\narguments: [issue]\n---\n\n%s\n' "$span" > "$workdir/spans/skills/probe/SKILL.md"
  got="$(run_lint spans | sed -n 's/^ERROR \[\([a-z-]*\)\].*/\1/p' | tr '\n' ' ')"
  [ "$want" = "-" ] && want=""
  if [ "${got% }" != "$want" ]; then
    echo "  span row: want '$want', got '$got': $span" >&2; span_ok=false
  fi
done <<'ROWS'
-	- x: !`grep -sE 'foo$(a|b)' x.toml || true`
-	- x: !`echo '$HOME'`
-	- x: !`echo "$issue"`
variable-in-context	- x: !`echo "${issue}"`
variable-in-context	- x: !`echo "it's $CI"`
variable-in-context	- x: !`echo "${CLAUDE_FOO}"`
-	- x: !`echo "${CLAUDE_SKILL_DIR}" "${CLAUDE_PROJECT_DIR}"`
find-exec-in-context	Prose with !`find . -name a -exec grep b {} +` in it.
find-exec-in-context	  * !`find . -name a -delete`
glob-in-context	- x: !`grep -s x requirements*.txt || true`
glob-in-context	- x: !`grep -rs --include=*.toml x . || true`
-	- x: !`grep -rs --include="*.toml" 'a*' . || true`
grep-without-fallback	- x: !`grep -s x VERSION`
grep-without-fallback	- x: !`grep -rs x docs`
-	- x: !`grep -rs x .`
-	- x: !`grep -s x VERSION || true`
variable-in-context	- x: !`git status --short` and !`echo "$CI"`
ROWS
assert "X: each span form is flagged exactly when it does not load (#3677)" "$span_ok"

printf -- '---\nname: probe\n---\n\n```!\necho "$CI"\n```\n\n```bash\necho "$CI"\n```\n' > "$workdir/spans/skills/probe/SKILL.md"
y_hits="$(run_lint spans | grep -c 'ERROR \[variable-in-context\]' || true)"
[ "$y_hits" -eq 1 ] && y_ok=true || y_ok=false
assert "Y: a run-on-load fence is checked, a bash fence is not (found $y_hits of 1)" "$y_ok"

echo "----"
echo "PASS=$pass_count FAIL=$fail_count"
[ "$fail_count" -eq 0 ] || exit 1
