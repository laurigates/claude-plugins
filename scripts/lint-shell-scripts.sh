#!/usr/bin/env bash
# Lint all shell scripts for compliance with shell-scripting.md standards
#
# Checks:
# 1. Shebang: must be #!/usr/bin/env bash (not #!/bin/bash)
# 2. Error handling: must have set -euo pipefail (or documented variant)
# 3. Block function: hook scripts using exit 2 should use block() function
# 4. Variable naming: TOOL_NAME not TOOL for tool name extraction
# 5. Portable in-place sed: neither the BSD-only nor the GNU-only spelling
#    of an in-place edit, since these scripts run on macOS and on CI runners
# 6. No `printf|echo "$var" | grep -q` in a pipefail test suite: grep -q exits
#    on its first match, the writer takes SIGPIPE, and pipefail reports a hit
#    as a miss (#2959). Use a here-string: grep -q PATTERN <<<"$var"
# 7. No `$(grep -c … || echo 0)`: grep -c prints 0 and exits 1 when nothing
#    matches, so the variable holds "0<newline>0" and `[ "$n" -eq 0 ]` errors.
#    Use `|| true`
#
# Usage: bash scripts/lint-shell-scripts.sh [--fix] [ROOT_DIR]
#        --fix      auto-fix shebang issues (other issues require manual fixes)
#        ROOT_DIR   optional directory to scan (default: repo root). Used by the
#                   regression test to point the linter at fixture trees.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

FIX_MODE=""
ROOT_OVERRIDE=""
for arg in "$@"; do
    case "$arg" in
        --fix) FIX_MODE="--fix" ;;
        *) ROOT_OVERRIDE="$arg" ;;
    esac
done
ROOT_DIR="${ROOT_OVERRIDE:-$(cd "$SCRIPT_DIR/.." && pwd)}"

ERRORS=0
WARNINGS=0

error() {
    echo "ERROR: $1" >&2
    ERRORS=$((ERRORS + 1))
}

warn() {
    echo "WARN:  $1" >&2
    WARNINGS=$((WARNINGS + 1))
}

info() {
    echo "INFO:  $1"
}

# Check 5 helper for test-*.sh (#2819). Reads shell source on stdin and prints,
# for every `sed` word at command position, its command segment: the text from
# `sed` up to the first unquoted `;`, `|`, `&`, closing `)`/backtick of its
# substitution, trailing `#` comment, or end of line. The Check 5 regexes then
# see commands and never fixture data, a comment, or a neighbouring command's
# arguments (PR #3050 review). A `sed` is at command position when it is
# outside single and double quotes (a "$(…)" or `…` substitution inside double
# quotes counts as outside: it runs), outside a heredoc body, and before an
# unquoted trailing `#` comment.
#
# Line scanner, not a shell parser. Known blind spots: quote state resets at
# each newline, so a `sed` on the continuation line of a multi-line quoted
# string reads as a command (a false error, never a silent pass); a `sed`
# inside a string handed to eval/bash -c is data here although it runs; and a
# case pattern's `)` inside "$(…)" (`out="$(case $x in a) sed -i '' f;; esac)"`)
# closes the substitution early, so a `sed` in that branch reads as quoted data
# and passes silently.
#
# LC_ALL=C: the scanner walks bytes. Every delimiter it looks for is ASCII, and
# no byte of a UTF-8 multibyte sequence is ASCII, so byte mode loses nothing.
# Under a UTF-8 locale, macOS awk 20200816 aborts ("towc: multibyte conversion
# failure", exit 2) when a 1- to 4-character substr() splits a multibyte char.
sed_command_view() {
    LC_ALL=C awk '
        # Print each pending `sed` at depth >= d, from its start up to (not
        # including) position stop: the end of its command-position segment.
        function close_from(d, stop,    k) {
            for (k = 1; k <= np; k++)
                if (ps[k] > 0 && pd[k] >= d) {
                    print substr(line, ps[k], stop - ps[k]); ps[k] = 0
                }
        }
        BEGIN {
            sq = sprintf("%c", 39); hd = ""
            # \042 = double quote, \047 = single quote (octal escapes keep
            # this program inside the shell single quotes).
            hdre = "^<<-?[[:space:]]*[\042\047]?[A-Za-z_][A-Za-z0-9_]*"
            hdpre = "^<<-?[[:space:]]*[\042\047]?"
        }
        hd != "" {
            body = $0
            if (hdtab) sub(/^\t+/, "", body)
            if (body == hd) hd = ""
            next
        }
        {
            line = $0; n = length(line)
            # Context stack: N = unquoted, D = double quotes, S = single
            # quotes, B = backticks. Unquoted "$(" pushes N, ")" pops it.
            depth = 1; st[1] = "N"; paren[1] = 0; np = 0
            for (i = 1; i <= n; i++) {
                c = substr(line, i, 1); top = st[depth]
                if (top == "S") { if (c == sq) depth--; continue }
                if (c == "\\") { i++; continue }
                if (top == "D") {
                    if (c == "\"") depth--
                    else if (substr(line, i, 2) == "$(") { st[++depth] = "N"; paren[depth] = 1; i++ }
                    else if (c == "`") st[++depth] = "B"
                    continue
                }
                # N or B: shell code.
                if (top == "B" && c == "`") { close_from(depth, i); depth--; continue }
                if (c == sq) { st[++depth] = "S"; continue }
                if (c == "\"") { st[++depth] = "D"; continue }
                if (c == "`") { st[++depth] = "B"; continue }
                if (c == "(") { paren[depth]++; continue }
                if (c == ")") {
                    if (paren[depth] > 0) paren[depth]--
                    if (paren[depth] == 0 && depth > 1) { close_from(depth, i); depth-- }
                    continue
                }
                if (c == ";" || c == "|" || c == "&") { close_from(depth, i); continue }
                prev = (i == 1) ? " " : substr(line, i - 1, 1)
                if (c == "#" && prev ~ /[[:space:];&|(]/) { close_from(1, i); break }
                if (c == "<" && substr(line, i, 2) == "<<" && prev != "<" \
                    && match(substr(line, i), hdre)) {
                    op = substr(line, i, RLENGTH)
                    hdtab = (substr(op, 3, 1) == "-")
                    word = op; sub(hdpre, "", word)
                    hd = word
                    i += RLENGTH - 1
                    continue
                }
                if (substr(line, i, 4) ~ /^sed[[:space:]]$/ && prev ~ /[[:space:];&|(`{!]/) {
                    ps[++np] = i; pd[np] = depth
                }
            }
            close_from(1, n + 1)
        }
    '
}

# Find all .sh files. Prune (don't descend into) .git, node_modules, vendor,
# the gitignored dist/ OpenCode export build output, and .claude/worktrees/ agent
# clones — scanning those re-lints generated output and sibling checkouts
# (the #1492/#1548 worktrees-prune lesson) and bloats a repo-wide gate. The
# dist/worktrees prunes are anchored to "$ROOT_DIR/…" (not a bare glob) so the
# linter still works when run from inside a worktree, mirroring
# check-git-sandbox-guards.sh.
#
# This linter's own regression test embeds deliberately-bad fixtures (a #!/bin/bash
# shebang, a TOOL= line) inside `cat <<EOF` heredoc bodies; scanning it would flag
# its own fixtures. Exclude it — a linter does not lint its own fixtures.
SELF_TEST="$ROOT_DIR/scripts/tests/test-lint-shell-scripts.sh"
SCRIPTS=$(find "$ROOT_DIR" \
    \( -path "*/.git/*" -o -path "*/node_modules/*" -o -path "*/vendor/*" \
       -o -path "$ROOT_DIR/dist/*" -o -path "$ROOT_DIR/.claude/worktrees/*" \
       -o -path "$SELF_TEST" \) -prune \
    -o -name "*.sh" -print \
    | sort)

for script in $SCRIPTS; do
    REL_PATH="${script#"$ROOT_DIR"/}"

    # Skip ShellSpec test files — framework manages execution environment
    if grep -qE '/spec/.*_spec\.sh$|/spec/spec_helper\.sh$' <<<"$REL_PATH"; then
        continue
    fi

    # --- Check 1: Shebang ---
    SHEBANG=$(head -1 "$script")
    if [ "$SHEBANG" = "#!/bin/bash" ]; then
        if [ "$FIX_MODE" = "--fix" ]; then
            # Suffix ATTACHED: the detached form is GNU-only and aborts on
            # macOS, so --fix never worked there (Check 5 now catches this).
            sed -i.bak '1s|^#!/bin/bash|#!/usr/bin/env bash|' "$script"
            rm -f "$script.bak"
            info "$REL_PATH: Fixed shebang"
        else
            error "$REL_PATH: Uses #!/bin/bash instead of #!/usr/bin/env bash"
        fi
    elif [ "$SHEBANG" != "#!/usr/bin/env bash" ]; then
        # Allow non-bash scripts (e.g., python, sh) — skip remaining checks
        continue
    fi

    # --- Check 2: Error handling flags ---
    if ! grep -qE '^set -[a-z]*[euo]' "$script"; then
        # Distinguish hook scripts (which must have set flags) from other scripts
        if grep -qE '/hooks/' <<<"$REL_PATH"; then
            error "$REL_PATH: Missing 'set -euo pipefail' (or documented variant)"
        else
            warn "$REL_PATH: Missing 'set -euo pipefail' (recommended)"
        fi
    fi

    # --- Check 3: Block function consistency (hook scripts only) ---
    if grep -qE '/hooks/' <<<"$REL_PATH"; then
        # Check for non-standard block function names
        if grep -qE '^block_(with_reminder|error)\(\)' "$script"; then
            FUNC_NAME=$(grep -oE 'block_(with_reminder|error)' "$script" | head -1)
            error "$REL_PATH: Uses non-standard '${FUNC_NAME}()' — rename to 'block()'"
        fi

        # Check for inline exit 2 without block() function
        if grep -qE 'exit 2' "$script" && ! grep -qE '^block\(\)' "$script"; then
            # Only flag if there's an echo >&2 + exit 2 pattern (inline blocking)
            if grep -qE 'echo .* >&2' "$script" && grep -qE '^\s*exit 2' "$script"; then
                warn "$REL_PATH: Has inline 'echo >&2; exit 2' — consider extracting block() function"
            fi
        fi
    fi

    # --- Check 4: Variable naming ---
    if grep -qE '^\s*TOOL=\$\(.*jq.*tool_name' "$script"; then
        error "$REL_PATH: Uses 'TOOL' variable — rename to 'TOOL_NAME'"
    fi

    # --- Check 5: Portable in-place sed ---
    # The two single-platform spellings of an in-place edit, each of which
    # fails on the other platform WITHOUT editing anything:
    #
    #   BSD-only   empty suffix       GNU parses it as the script, then reads
    #                                 the real script as a filename -> exit 2
    #   GNU-only   detached script    BSD consumes the script as the backup
    #                                 suffix, then reads the file as the script
    #
    # Attaching the suffix is the only form both accept. Measured on bsdtar-era
    # macOS sed and GNU sed 4.9. These scripts run on macOS AND on ubuntu CI
    # runners, so either single-platform spelling is a latent break.
    #
    # Stripped before matching: full-line comments, and any line tagged
    # portable-sed-ok — the escape hatch for a deliberate try-GNU-then-fall-
    # back-to-BSD pair, which is portable despite containing both spellings.
    #
    # test-*.sh files are narrowed, not skipped (#2819): this repo's hook tests
    # carry both spellings as fixture STRINGS, which are data rather than
    # commands, but a test that RUNS `sed -i "2i …" "$file"` breaks on macOS
    # like any other script (#2811). For test-*.sh, sed_command_view() keeps
    # only the text from each `sed` that sits at command position: outside
    # quotes (or inside a "$(…)"/`…` substitution), outside a heredoc body,
    # before a trailing comment. Other files keep the whole-line view.
    SED_CODE=$(grep -vE '^[[:space:]]*#' "$script" | grep -v 'portable-sed-ok' || true)
    if grep -qE '(^|/)test-[^/]*\.sh$' <<<"$REL_PATH"; then
        SED_CODE=$(sed_command_view <<<"$SED_CODE")
    fi
    if grep -qE "sed( +-[a-zA-Z.]+)* +-i +''" <<<"$SED_CODE"; then
        error "$REL_PATH: BSD-only in-place sed (empty suffix) — GNU sed exits 2 without editing. Attach the suffix: sed -i.bak ... then rm the backup"
    fi
    if grep -qE "sed( +-[a-zA-Z.]+)* +-i +['\"][^'\"]" <<<"$SED_CODE"; then
        error "$REL_PATH: GNU-only in-place sed (detached script) — BSD sed eats the script as a backup suffix. Attach the suffix: sed -i.bak ... then rm the backup"
    fi

    # --- Check 6: printf/echo of a variable piped into grep -q under pipefail ---
    # `printf '%s' "$out" | grep -qF "$x"` races. bash's printf/echo write a
    # large value in several chunks; grep -q exits on its first match, so the
    # next chunk hits a closed pipe (EPIPE / SIGPIPE), and pipefail reports the
    # pipeline as failed even though grep matched. A correct detection reads as
    # a miss, intermittently. Regression: test-lint-package-references.sh
    # ("line 77: printf: write error: Broken pipe", PR #2982, issue #2959).
    # The fix is a here-string, which has no writer process to kill:
    #     grep -qF "$x" <<<"$out"
    #
    # Scope: test suites, and only when the file enables pipefail. A suite is
    # any *.sh directly inside a tests/ directory at any depth (scripts/tests,
    # <plugin>/scripts/tests, <plugin>/skills/<skill>/scripts/tests,
    # experiments/<x>/[scripts/]tests) or a <plugin>/hooks/test-*.sh. Files in
    # tests/fixtures/ or tests/live/ are not suites. Heredoc bodies (fixture
    # scripts written to disk) and comment lines are skipped. A producer that
    # is a real command (`cmd | grep -q`) is left alone: only a printf/echo of
    # a quoted "$..." expansion is flagged. The -q flag must sit in grep's own
    # words: an unbalanced `)` ends them, so `"$(echo "$x" | grep -c p)" -eq 1`
    # (-c reads all input, no early exit) is not mistaken for -q, while a
    # balanced group in a pattern (`grep -E "(a)" -q`) is read through.
    #
    # Known blind spots (this is a line scanner, not a shell parser): a `<<WORD`
    # inside a multi-line quoted string is taken for a heredoc and the lines up
    # to the next WORD are skipped (plugins/hooks-plugin/hooks/bash-antipatterns.sh had
    # one); and the shape inside a string run by eval (`check "..." "printf
    # '%s' \"\$out\" | grep -q x"`) has escaped quotes and is not matched.
    if [[ "$REL_PATH" =~ (^|/)tests/[^/]+\.sh$|^plugins/[^/]+/hooks/test-[^/]+\.sh$ ]] \
        && grep -qE '^[[:space:]]*set[[:space:]].*pipefail' "$script"; then
        PIPE_GREP_Q_LINES=$(awk '
            BEGIN {
                # \042 = double quote, \047 = single quote (octal escapes keep
                # this program inside the shell single quotes).
                prod = "(^|[^[:alnum:]_-])(printf[[:space:]]+(\042[^\042]*\042[[:space:]]+)?[^|\042]*|echo[[:space:]]+)\042\\$[^|]*\\|[[:space:]]*grep[[:space:]]"
                qflag = "^([^|;&()]|\\([^()|;&]*\\))*[[:space:]](-[[:alpha:]]*q[[:alpha:]]*|--quiet|--silent)([[:space:]]|$)"
                hdre = "<<-?[[:space:]]*[\042\047]?[A-Za-z_][A-Za-z0-9_]*"
                hd = ""
            }
            hd != "" {
                body = $0
                if (hdtab) sub(/^\t+/, "", body)
                if (body == hd) hd = ""
                next
            }
            /^[[:space:]]*#/ { next }
            {
                if (match($0, prod)) {
                    rest = " " substr($0, RSTART + RLENGTH)
                    if (rest ~ qflag) print NR
                }
                s = $0
                while (match(s, hdre)) {
                    if (RSTART == 1 || substr(s, RSTART - 1, 1) != "<") {
                        tok = substr(s, RSTART, RLENGTH)
                        hdtab = (substr(tok, 3, 1) == "-")
                        sub(/^<<-?[[:space:]]*/, "", tok)
                        gsub(/[\042\047]/, "", tok)
                        hd = tok
                        break
                    }
                    s = substr(s, RSTART + RLENGTH)
                }
            }
        ' "$script")
        for lineno in $PIPE_GREP_Q_LINES; do
            error "$REL_PATH:$lineno: printf/echo of a variable piped into grep -q under pipefail — grep -q exits on its first match, the writer takes SIGPIPE, and pipefail turns a hit into a miss (#2959). Use a here-string: grep -q PATTERN <<<\"\$var\""
        done
    fi

    # --- Check 7: grep -c … || echo 0 inside a command substitution ---
    # grep -c always prints a count. On no match it prints 0 and exits 1, so the
    # fallback prints a second 0 and the variable holds two lines. Regression:
    # commit-context.sh printed "integer expression expected" and skipped its
    # UNSTAGED CHANGES block whenever nothing was staged (2026-12-23).
    # Comment lines are skipped.
    COUNT_ECHO_LINES=$(grep -nE '\$\(.*grep ([^|]* )?-[a-zA-Z]*c[a-zA-Z]* .*\|\| *echo ["'"'"']?0' "$script" | grep -vE '^[0-9]+:[[:space:]]*#' | cut -d: -f1 || true)
    for lineno in $COUNT_ECHO_LINES; do
        error "$REL_PATH:$lineno: 'grep -c … || echo 0' yields two lines (0 and 0) when nothing matches. Use '|| true': grep -c already printed the 0"
    done
done

echo ""
echo "Shell script lint: ${ERRORS} error(s), ${WARNINGS} warning(s)"

if [ "$ERRORS" -gt 0 ]; then
    echo "Run with --fix to auto-fix shebang issues."
    exit 1
fi

exit 0
