#!/usr/bin/env bash
# shellcheck disable=SC2016  # Grep patterns use backticks and $ literally, not as shell expansion
# Lint SKILL.md context backtick commands for patterns that break
# Claude Code's backtick execution engine.
#
# Regression tests for known context command issues:
# 1. git log -N shorthand misinterpreted as pattern flag (use --max-count=N)
# 2. Pipe operator blocked by shell protections
# 3. ls commands that fail when files are missing (use find instead)
# 4. Shell operators (&&, ||, ;) blocked by security protections
# 5. Redirection operators (>, >>) blocked by security protections (includes 2>/dev/null)
# 6. Commands that write to stderr with empty $1 (wc, file, stat)
# 7. cat/head/tail with hardcoded paths that write to stderr when missing (use find)
# 8. git log -n N shorthand (use --max-count=N)
# 9. gh repo view uses GitHub GraphQL API (TLS-sensitive, fails in proxy/offline envs)
# 10. test -f / test -d require Bash permission not granted to context commands (use find)
# 11. grep with multiple hardcoded filenames fails when files don't exist
#      (use `grep -s ... file1 file2 || true`)
# 11b. grep against a single hardcoded file/path aborts the skill when the file is absent
#      (exit 2, even with -s); use `grep -s PATTERN FILE || true`
# 12. find/jq on home-directory paths (~/, $HOME) blocked by sandbox security restrictions
# 13. gh issue/pr list without -R fails in repos without remotes ("no git remotes found")
# 14. command -v <tool> in context: 'command' is a builtin, not covered by Bash(<tool> *)
#     permission patterns; harness rejects with permission-approval prompt (issue #1205)
# 15. git config --get <key> in context: exits 1 when key is unset, aborting the skill
#     before its body runs (issue #1206)
# 16. git rev-parse / git remote in context: write to stderr when invoked outside
#     a git repository; stderr from a Context backtick aborts the skill before its
#     body runs (issue #1351)
# 17. which <tool> in context: exits 1 SILENTLY (nothing on stderr) when the tool
#     is absent, aborting the skill before its body runs (issue #2145)
# 18. escaped single quotes (\'file\') reach the command literally, so a find
#     -name probe never matches (issue #3207)
# 19. find -name with a '/' in its pattern never matches; -name sees only the
#     basename (use -path) (issue #3438)
# 20. an optional binary's `<tool> version` probe in context aborts the skill
#     with "command not found" when the tool is absent (issue #3873)
# 21. find -exec/-execdir/-ok/-delete in context: a Bash(find *) grant does not
#     cover it, so the permission check fails and the skill does not load
#     (issue #3677; measured on Claude Code 2.1.200, 2.1.300 and 2.1.358)
# 22. a shell variable or $(...) in a `!` command: the permission check cannot
#     resolve it, so the skill does not load. Same for a sample span with an
#     ellipsis: the harness runs every span, in prose and fences too (#3677)
# 23. an unquoted glob in a `!` command: zsh fails when nothing matches (#3677)
# 24. grep on an extensionless path without `|| true`: exit 2 when it is
#     missing (#3677)
#
# Exit codes:
#   0 - no issues
#   1 - errors found (patterns known to break)
#   2 - warnings found (use --strict to fail on warnings)
set -euo pipefail

strict=false
[[ "${1:-}" == "--strict" ]] && strict=true

errors=0
warnings=0

report() {
  local level="$1" rule="$2" file="$3" line="$4" content="$5" fix="$6"
  printf "%s [%s]: %s:%s\n" "$level" "$rule" "$file" "$line"
  printf "  Found: %s\n" "$content"
  printf "  Fix: %s\n\n" "$fix"
  if [[ "$level" == "ERROR" ]]; then
    errors=$((errors + 1))
  else
    warnings=$((warnings + 1))
  fi
}

check_pattern() {
  local level="$1" rule="$2" pattern="$3" fix="$4"
  while IFS= read -r match; do
    local file line content
    file="${match%%:*}"; match="${match#*:}"
    line="${match%%:*}"; content="${match#*:}"
    report "$level" "$rule" "$file" "$line" "$content" "$fix"
  done < <(grep -rn "$pattern" --include='SKILL.md' --include='skill.md' --exclude-dir='worktrees' --exclude-dir='node_modules' --exclude-dir='dist' . 2>/dev/null || true)
}

##############################
# ERRORS - known to break
##############################

# All patterns anchor to "- " prefix to match context command lines only
# (avoids false positives from markdown tables and code blocks)

# git log numeric shorthand (-N or -n N) breaks backtick execution
check_pattern ERROR \
  "git-log-shorthand" \
  '^- .*!`[^`]*git log[^`]* -[0-9]\+[^0-9]' \
  "replace -N with --max-count=N"

# git log -n N shorthand (use --max-count=N)
check_pattern ERROR \
  "git-log-n-shorthand" \
  '^- .*!`[^`]*git log[^`]* -n [0-9]' \
  "replace -n N with --max-count=N"

# Pipe chains in context commands (blocked by shell protections)
# Regression: ci-autofix-reusable used `gh secret list 2>/dev/null | head -5` (issue #899)
check_pattern ERROR \
  "pipe-operator" \
  '^- .*!`[^`]* | [^`]*`' \
  "remove pipe; use tool's native file arg or find instead"

# ls commands that fail when files don't exist
check_pattern ERROR \
  "ls-in-context" \
  '^- .*!`ls [^`]*`' \
  "replace ls with find; ls returns non-zero when files are missing"

# Redirection operators (>, >>) including 2>/dev/null
# Regression: ci-autofix-reusable used `find .github/workflows ... 2>/dev/null` (issue #899)
check_pattern ERROR \
  "redirection-operator" \
  '^- .*!`[^`]* [0-9]*>\/\?[^`]*`' \
  "remove redirection; it does not hide the exit code, and a failed command stops the skill from loading. Use 'grep -s ... || true' for an optional file"

# Commands that write to stderr when $1 is empty/missing
# (wc, file, stat produce "No such file" errors on empty args)
check_pattern ERROR \
  "stderr-on-empty-arg" \
  '^- .*!`\(wc\|file\|stat\) [^`]*\$[1-9]' \
  "use find for existence checks; these commands write to stderr on empty \$1"

# cat/head/tail with hardcoded paths write to stderr when file is missing
# (use find for detection, or Read tool for file contents)
check_pattern ERROR \
  "cat-hardcoded-path" \
  '^- .*!`cat [^`$]*`' \
  "use find for existence checks or discovery; cat writes to stderr on missing files"

check_pattern ERROR \
  "head-hardcoded-path" \
  '^- .*!`head [^`$]*`' \
  "use find for existence checks or discovery; head writes to stderr on missing files"

check_pattern ERROR \
  "tail-hardcoded-path" \
  '^- .*!`tail [^`$]*`' \
  "use find for existence checks or discovery; tail writes to stderr on missing files"

# grep with multiple hardcoded filenames writes to stderr when files don't exist
# Regression: blueprint-curate-docs used `grep -m1 ... package.json pyproject.toml requirements.txt` (PR #TBD)
check_pattern ERROR \
  "grep-hardcoded-multi-file" \
  '^- .*!`[^`]*grep [^`]* [a-zA-Z_-]*\.\(json\|toml\|txt\|yaml\|yml\|cfg\|ini\) [a-zA-Z_-]*\.\(json\|toml\|txt\|yaml\|yml\|cfg\|ini\)[^`|]*`' \
  "tolerate missing files: 'grep -s PATTERN f1 f2 || true'"

# grep against a single hardcoded file/path writes to stderr when the file is absent,
# which aborts the skill before its body runs. (The user's grep is often ugrep, which
# warns to stderr even for -l/-q.) `grep -s ... || true` yields empty output and exit 0
# when the file is missing; a command that ends in `|| true` does not match this rule.
# The filename part used `+`, a literal plus in a basic regex, so the rule never
# matched anything until #3677.
# Regression: configure-all used `grep -m1 "^standards_version:" .project-standards.yaml`
# and ~30 sibling context greps across ~17 skills did the same (issue: configure-all abort)
check_pattern ERROR \
  "grep-hardcoded-single-file" \
  '^- .*!`[^`]*grep [^`]*[A-Za-z0-9_./*-]*\.\(json\|toml\|txt\|yaml\|yml\|cfg\|ini\|md\|lock\|xml\|gitignore\)[^`|]*`' \
  "tolerate a missing file: 'grep -s PATTERN FILE || true' (empty output, exit 0)"

check_pattern ERROR \
  "grep-hardcoded-bare-file" \
  '^- .*!`[^`]*grep [^`]*[[:space:]]\(Makefile\|Dockerfile\|Gemfile\|Rakefile\)[^`|]*`' \
  "tolerate a missing file: 'grep -s PATTERN Makefile || true' (empty output, exit 0)"

# Rules that need the quoting of the command, so one awk pass reads each span
# character by character. The harness runs every exclamation-mark-backtick span
# in the file and every line of a "```!" fence, so these are not anchored to
# "- ". Each was measured with scripts/probe-skill-permissions.py (issue #3677):
#
# find-exec-in-context: find -exec / -execdir / -ok / -okdir / -delete / -fprint.
#   Neither Bash(find *) nor Bash(find * -exec grep *) covers these, so the
#   permission check fails and the skill never loads. Auto mode defers the
#   command to the model and bypass mode runs it, which is why this stayed
#   unnoticed. This linter used to recommend the shape.
#   Regression: 45 Context lines in 25 skills.
# variable-in-context: a shell variable or command substitution. Allowed: text
#   in single quotes, $ARGUMENTS, $0-$9, a name from the frontmatter `arguments:`
#   written without braces, and the ${CLAUDE_*} names the harness replaces.
#   Regression: test-full (`echo "CI=$CI"`), configure-readme (`basename
#   $(pwd)`), cargo-worktree-builds, gh-cli-agentic (a fenced example).
# glob-in-context: an unquoted * or ?. zsh stops with "no matches found" when
#   nothing matches, before the command runs, and `|| true` does not help.
# grep-without-fallback: grep on a name without an extension, which the
#   hardcoded-file rules above do not see; grep exits 2 when it is missing.
# shellcheck disable=SC2016
SPAN_AWK='
function hit(rule) { printf "%s\t%s\t%s\t%s\n", rule, FILENAME, FNR, $0 }
function check(cmd,   i, n, c, q, rest, name, var, glob, words, w) {
    n = length(cmd); q = ""; var = 0; glob = 0
    for (i = 1; i <= n; i++) {
        c = substr(cmd, i, 1)
        if (q == "s") { if (c == SQ) q = ""; continue }
        if (c == "\\") { i++; continue }
        if (c == SQ && q == "") { q = "s"; continue }
        if (c == "\"") { q = (q == "d" ? "" : "d"); continue }
        if (c == "$") {
            rest = substr(cmd, i + 1)
            if (rest ~ /^\(/) var = 1
            else if (rest ~ /^\{/) {
                name = substr(rest, 2); sub(/[}].*/, "", name)
                if (!(name in harness)) var = 1
                i += length(name) + 2
            } else if (match(rest, /^[A-Za-z_][A-Za-z_0-9]*/)) {
                name = substr(rest, 1, RLENGTH)
                if (name != "ARGUMENTS" && !(name in declared)) var = 1
                i += RLENGTH
            } else i++
            continue
        }
        if (q == "" && (c == "*" || c == "?")) glob = 1
    }
    if (var) hit("variable-in-context")
    if (glob) hit("glob-in-context")
    if (cmd ~ /(^|[ ;&|(])find .* -(exec|execdir|ok|okdir|delete|fprint[0f]?|fls)($|[^a-z])/) hit("find-exec-in-context")
    if (cmd ~ /^grep / && cmd !~ /[|]/) {
        w = split(cmd, words, " ")
        if (words[w] !~ /[.]/ && words[w] !~ /^(Makefile|Dockerfile|Gemfile|Rakefile)$/) hit("grep-without-fallback")
    }
}
function declare(text,   n, i, parts) {
    gsub(/[][,"]/, " ", text); gsub(SQ, " ", text)
    n = split(text, parts, " ")
    for (i = 1; i <= n; i++) declared[parts[i]] = 1
}
BEGIN {
    SQ = sprintf("%c", 39)
    n = split("SKILL_DIR PLUGIN_ROOT PLUGIN_DATA PROJECT_DIR SESSION_ID EFFORT", names, " ")
    for (i = 1; i <= n; i++) harness["CLAUDE_" names[i]] = 1
}
FNR == 1 { front = ($0 == "---"); in_args = 0; bang = 0; split("", declared); if (front) next }
front {
    if ($0 == "---") front = 0
    else if ($0 ~ /^arguments:/) { in_args = 1; text = $0; sub(/^arguments:/, "", text); declare(text) }
    else if (in_args && $0 ~ /^ *- /) { text = $0; sub(/^ *- /, "", text); declare(text) }
    else in_args = 0
    next
}
/^[ \t]*```/ { bang = (bang ? 0 : $0 ~ /^[ \t]*```!/); next }
bang { check($0); next }
{
    left = $0
    while (match(left, /!`[^`]*`/)) {
        # Cut first: check() calls match() and resets RSTART and RLENGTH.
        span = substr(left, RSTART + 2, RLENGTH - 3)
        left = substr(left, RSTART + RLENGTH)
        check(span)
    }
}'
while IFS=$'\t' read -r rule span_file span_line span_content; do
  case "$rule" in
    find-exec-in-context) fix="no find grant covers it, so the skill fails to load; use 'grep -s PATTERN FILE || true', or 'grep -rs --include=\"GLOB\" PATTERN DIR || true'" ;;
    variable-in-context) fix="the permission check cannot resolve a shell variable or \$(...), so the skill fails to load; run it in a step of the skill body, or use 'printenv NAME || true' with a Bash(printenv NAME) grant" ;;
    glob-in-context) fix="zsh fails on an unquoted glob that matches nothing, so the skill does not load; quote the pattern, or name the files" ;;
    span-scan-failed) fix="run the scan by hand; its rules checked nothing" ;;
    *) fix="grep exits 2 when the path is missing, so the skill does not load; end the command with '|| true'" ;;
  esac
  report ERROR "$rule" "$span_file" "$span_line" "$span_content" "$fix"
done < <(grep -rl --null -e '!`' -e '```!' --include='SKILL.md' --include='skill.md' --exclude-dir='worktrees' --exclude-dir='node_modules' --exclude-dir='dist' . 2>/dev/null | xargs -0 awk "$SPAN_AWK" || echo "span-scan-failed	-	0	awk or xargs failed")

check_pattern ERROR \
  "sample-span-in-prose" \
  '!`\(…\|\.\.\.\)`' \
  "the harness runs every exclamation-mark-backtick span, so the skill fails to load; describe the syntax in words"

# test -f / test -d require Bash permission that context commands don't have
# Regression: ci-autofix-reusable used `test -f path && echo "EXISTS" || echo "MISSING"` (issue #899)
# Regression: project-distill used test -d .git and failed outside sandbox mode (PR #TBD)
check_pattern ERROR \
  "test-in-context" \
  '^- .*!`test -[fd] [^`]*`' \
  "replace with find: 'test -f path/file' -> 'find path -maxdepth 1 -name file -type f'"

# find/jq on home-directory paths blocked by sandbox (only working directories allowed)
# Regression: health-check used `find ~/.claude/plugins ...` which was blocked by sandbox security (PR #TBD)
# The alternation is grouped: an ungrouped \| left the $HOME/ branch unanchored,
# so it matched fenced code and prose anywhere in a skill (issue #3854).
check_pattern ERROR \
  "home-dir-in-context" \
  '^- .*!`[^`]*[[:space:]]\(~\|\$HOME\)/' \
  "remove home-directory context commands; check home-dir files during execution steps instead"

# gh repo view uses GitHub's GraphQL API (TLS-sensitive; fails in proxy/offline/cert-error envs)
# Regression: git-pr-feedback used this and failed with x509 TLS cert error (PR #799)
check_pattern WARN \
  "gh-api-in-context" \
  '^- .*!`[^`]*gh repo view[^`]*`' \
  "replace 'gh repo view' with 'git remote -v'; gh API calls fail with TLS errors in some environments"

# gh issue/pr list without -R requires a configured git remote and fails with
# "no git remotes found" in repos that lack one.
# Regression: feedback-session had 'gh issue list --label ...' in context and failed
# when invoked from a repo without remotes (PR #TBD)
while IFS= read -r match; do
  gh_file="${match%%:*}"; match="${match#*:}"
  gh_line="${match%%:*}"; gh_content="${match#*:}"
  # Skip if command explicitly targets a repo (-R works without a local remote)
  if grep -q -- '-R ' <<<"$gh_content"; then
    continue
  fi
  report ERROR \
    "gh-list-needs-remote" \
    "$gh_file" "$gh_line" "$gh_content" \
    "move 'gh issue/pr list' out of context (needs a remote); fetch during execution steps, or pass '-R owner/repo'"
done < <(grep -rn '^- .*!`[^`]*gh \(issue\|pr\) list' --include='SKILL.md' --include='skill.md' --exclude-dir='worktrees' --exclude-dir='node_modules' . 2>/dev/null || true)

# command -v <tool> in context: 'command' is a shell builtin, not covered by
# Bash(<tool> *) permission patterns. The harness rejects with a permission-approval
# prompt and the skill aborts before its body runs.
# Regression: taskwarrior-plugin task-status used `command -v task` (issue #1205)
check_pattern ERROR \
  "command-v-in-context" \
  '^- .*!`command -v ' \
  "replace 'command -v <tool>' with '<tool> --version' only for a tool the skill cannot run without; for an optional tool, probe it in the skill body via the Bash tool, because '<tool> --version' aborts the skill with 'command not found' when the tool is absent (#3873). 'command' is a builtin not covered by Bash(<tool> *) permission"

# which <tool> in context: `which` signals "not found" purely through its exit
# code — it exits 1 and writes NOTHING to stderr. A non-zero exit from a Context
# backtick aborts the skill before its body runs, so a `which` probe makes the
# skill unusable on any machine that lacks the probed tool. `type` and `hash`
# share the exit-1 behaviour and are equally unsuitable.
#
# The silent-stderr part is why this shipped: scripts/check-context-command-execution.sh
# classifies FAIL vs ENV_MISSING from stderr text, and it only fires when the
# harness box itself lacks the tool — so on any developer/CI machine that HAS the
# tool the probe passes and the abort stays latent.
#
# Fix shape: probe the tool in the skill BODY via the Bash tool, where a non-zero
# exit is survivable, and report the availability answer from there. A `find` over
# a fixed set of bin directories is not a substitute: it errors to stderr when a
# start directory is absent (the #1482 class) and cannot see tools installed via
# mise/asdf/nix/cargo.
#
# Regression: project-init used `which gh`, aborting /project:init for every user
# without gh on PATH — exactly the fresh-machine case the skill exists for (issue #2145)
check_pattern ERROR \
  "which-in-context" \
  '^- .*!`\([^`]*[[:space:]]\)\?which [^`]*`' \
  "move the probe into the skill body and run it via the Bash tool (a non-zero exit is survivable there), then report availability from the body; 'which'/'type'/'hash' exit 1 silently when the tool is absent, which aborts the skill"

# Optional binary probed in context: `<tool> version` / `<tool> --version`
# exits 127 with "command not found" on stderr when the tool is absent, and a
# failing Context backtick aborts the skill before its body runs, so the skill
# cannot even report that the tool is missing. scripts/check-context-command-execution.sh
# classifies "command not found" as ENV_MISSING, so it never catches this.
# The command-v-in-context fix message used to recommend exactly this shape.
# List a tool here once a skill treats it as optional; probe it in the body.
# Regression: configure-load-tests probed `k6 version`, so /configure:load-tests
# failed to load on every machine without k6 (issue #3873)
check_pattern ERROR \
  "optional-tool-probe-in-context" \
  '^- .*!`k6 \(version\|--version\)' \
  "move the probe into the skill body and run it via the Bash tool (a non-zero exit is survivable there), then report availability from the body; '<tool> version' exits 127 when the tool is absent, which aborts the skill"

# git config --get <key> in context: exits 1 when the requested key is unset.
# A non-zero exit aborts the skill before its body runs.
# Regression: taskwarrior-plugin task-status used `git config --get remote.origin.url`
# and aborted on any repo without a configured remote (issue #1206)
check_pattern ERROR \
  "git-config-get-in-context" \
  '^- .*!`[^`]*git config --get' \
  "replace 'git config --get <key>' with a non-failing alternative (e.g. 'git remote' for remote detection); --get exits 1 when the key is unset"

# git rev-parse / git remote / git branch in context: write to stderr when invoked
# outside a git repository ("fatal: not a git repository"). Stderr from a Context
# backtick aborts the skill before its body runs. 2>/dev/null and || are also
# blocked in Context commands, so there is no fallback form that survives the
# no-git case.
#
# Scoped to plugins/taskwarrior-plugin/ — the canonical no-git-cwd use case (offline /
# local-only queues). Other plugins (git-plugin, container-plugin, etc.) are
# inherently git-scoped and Context probes are reasonable there.
#
# Regression: taskwarrior-plugin task-status/task-add/task-claim/task-coordinate/
# task-done/task-release had these probes in Context, aborting in any cwd without
# a git repo (issue #1351, incomplete fix of issue #1206 / PR #1210)
check_taskwarrior_context_probe() {
  local rule="$1" pattern="$2" fix="$3"
  while IFS= read -r match; do
    local probe_file probe_line probe_content
    probe_file="${match%%:*}"; match="${match#*:}"
    probe_line="${match%%:*}"; probe_content="${match#*:}"
    report ERROR "$rule" "$probe_file" "$probe_line" "$probe_content" "$fix"
  done < <(grep -rn "$pattern" --include='SKILL.md' --include='skill.md' ./plugins/taskwarrior-plugin 2>/dev/null || true)
}

check_taskwarrior_context_probe \
  "git-rev-parse-in-context" \
  '^- .*!`[^`]*git rev-parse' \
  "move git rev-parse out of Context; run via the Bash tool in skill body where 2>/dev/null and non-zero exits are tolerated. For presence checks use: find . -maxdepth 1 -name '.git' -print -quit"

check_taskwarrior_context_probe \
  "git-remote-in-context" \
  '^- .*!`[^`]*git remote[` ]' \
  "move git remote out of Context; run via the Bash tool in skill body where stderr suppression is allowed. For repo-presence checks use: find . -maxdepth 1 -name '.git' -print -quit"

check_taskwarrior_context_probe \
  "git-branch-in-context" \
  '^- .*!`[^`]*git branch --show-current' \
  "move git branch --show-current out of Context; it writes to stderr in a no-git cwd. Run via the Bash tool in skill body where exit codes are tolerated"

# find with .claude as the start path errors ("bfs: error: .claude: No such
# file or directory" / "find: '.claude': No such file or directory") when the
# project has no .claude/ dir, leaking the raw error text into the Context block.
# The probe should start from '.' (always present) and match the .claude/ path:
#   find . -maxdepth 2 -path '*/.claude/settings.json'
#
# Scoped to plugins/health-plugin/ — the health-check/health-audit skills exist precisely
# to run in projects that may lack a .claude/ dir, so absence is the common case.
# Other plugins probe .claude/ where its presence is a reasonable precondition.
#
# Regression: health-check/health-audit Context blocks rendered
# "Project settings exists: bfs: error: .claude: No such file or directory."
# in a workspace whose root had no .claude/ dir (issue #1482)
while IFS= read -r match; do
  hp_file="${match%%:*}"; match="${match#*:}"
  hp_line="${match%%:*}"; hp_content="${match#*:}"
  report ERROR "find-dotclaude-start-path" "$hp_file" "$hp_line" "$hp_content" \
    "start the walk from '.' so it tolerates a missing .claude/: find . -maxdepth 2 -path '*/.claude/settings.json'"
done < <(grep -rn '^- .*!`find \.claude' --include='SKILL.md' --include='skill.md' ./plugins/health-plugin 2>/dev/null || true)

# Escaped single quotes (\'file\') in context commands: the shell does not
# strip them, so the quote characters reach the command as part of the argument
# and `find -name \'.gitleaks.toml\'` looks for a file literally named
# '.gitleaks.toml' (quotes included) — it never matches.
# Landed as WARN in #3392; promoted to ERROR once #3410 left the tree clean.
# Regression: configure-status and 15 sibling configure-plugin skills (issue #3207;
# configure-security fixed the same shape in #1919)
check_pattern ERROR \
  "escaped-single-quote" \
  "^- .*!\`[^\`]*\\\\'" \
  "drop the backslashes: -name '.file'; if the value contains '/', use -path './dir/file' with a -maxdepth deep enough to reach it (-name never matches a slash)"

# find -name matches the basename only, so a pattern containing '/' can never
# match: the probe exits 0 with empty output and reads as "absent" in every
# project. Match the path with -path instead (and give -maxdepth enough depth
# to reach it). Only the -name/-iname operand is checked, so a start path or a
# -path operand that contains '/' is not flagged.
# Regression: health-plugins used `find . -maxdepth 1 -name '.claude/settings.json'`
# and project-skill-scripts used `find . -name 'scripts/*.sh'` (issue #3438)
check_pattern ERROR \
  "find-name-slash" \
  "^- .*!\`[^\`]*find [^\`]* -i\\?name ['\"]\\?[^'\" \`]*/" \
  "-name never matches a slash; use -path with a leading './' or '*/' (e.g. find . -maxdepth 2 -path './.claude/settings.json')"

##############################
# WARNINGS - likely to break
##############################

# && operator in context commands (includes test -f && echo patterns)
# Regression: ci-autofix-reusable used `test -f path && echo "EXISTS" || echo "MISSING"` (issue #899)
check_pattern WARN \
  "shell-operator-and" \
  '^- .*!`[^`]* && [^`]*`' \
  "remove && operator; for file checks use: find . -maxdepth 1 -name 'file'"

# || operator in context commands
# Regression: ci-autofix-reusable used `test -f path && echo "EXISTS" || echo "MISSING"` (issue #899)
# `|| true` is allowed: it loads in every mode on Claude Code 2.1.200 to 2.1.358,
# and without it a grep on a missing file exits 2 and aborts the skill (issue #3677)
check_pattern WARN \
  "shell-operator-or" \
  '^- .*!`[^`]* || \([^t`]\|t[^r`]\)[^`]*`' \
  "remove || fallback (only '|| true' is allowed); use 'grep -s PATTERN FILE || true' for an optional file"

# jq on .claude/settings.json which may not exist (stderr error, and 2>/dev/null is blocked)
# Regression: health-audit used `jq ... .claude/settings.json` which fails when file is missing (PR #TBD)
check_pattern WARN \
  "jq-on-optional-settings" \
  '^- .*!`jq [^`]* \.claude/settings[^`]*`$' \
  "replace with find for existence check; use jq during execution steps where error handling is available"

# Semicolons in context commands
check_pattern WARN \
  "shell-operator-semicolon" \
  '^- .*!`[^`]*; [^`]*`' \
  "remove ; operator; split into separate context commands"

##############################
# Summary
##############################

if [ "$errors" -gt 0 ]; then
  printf "Found %d error(s), %d warning(s)\n" "$errors" "$warnings"
  exit 1
elif [ "$warnings" -gt 0 ]; then
  printf "Found %d warning(s) (use --strict to fail on warnings)\n" "$warnings"
  $strict && exit 2
  exit 0
else
  printf "All context commands OK\n"
  exit 0
fi
