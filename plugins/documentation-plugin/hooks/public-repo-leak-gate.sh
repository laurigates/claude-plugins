#!/usr/bin/env bash
# public-repo-leak-gate.sh — PreToolUse nudge before internal identifiers are
# published to a PUBLIC GitHub repository.
#
# Problem: guidance about sanitizing internal content is always-loaded prose,
# and it applies only when the destination is public. Sessions here routinely
# write to several repos of mixed visibility, so "is this session's repo
# public?" decided once at SessionStart is wrong as soon as a second repo is
# touched. The decision belongs to each outbound write's destination.
#
# Strategy:
#   1. Fire only on outbound writes:
#        Bash  `git commit`                         destination: -C / leading cd / cwd
#        Bash  `gh pr|issue create|comment|edit|review`  destination: -R / URL / cwd
#        MCP   mcp__github__* write tools (matcher in hooks.json)  owner/repo params
#   2. Resolve the destination's visibility (repo-visibility.sh, TTL-cached).
#      private / internal / local (no origin) → silent. public → scan.
#      unknown (offline, no auth, non-GitHub remote) → scan, and say so: a leak
#      gate fails closed on uncertainty, but states it rather than guessing.
#   3. Collect the text that would be published: staged added lines (plus the
#      unstaged diff for `commit -a`, and what an earlier `git add` in the same
#      command will stage, #4072), the command text itself (commit message,
#      --body), any --body-file / -F file, or the MCP tool's string inputs.
#   4. Scan it with the public-export-sanitization skill's own scanner and
#      portfolio patterns. Clean → silent. Findings → permissionDecision "ask"
#      listing them. Never a hard deny: the same identifier is legitimate in its
#      own org's public repos, and only the user can tell.
#
# Patterns: $CLAUDE_PUBLIC_EXPORT_PATTERNS, else the nearest ancestor
#   .claude/public-export.patterns of the destination checkout (or cwd).
# Exempt owners: $CLAUDE_PUBLIC_EXPORT_EXEMPT_OWNERS (comma/space list), else
#   .claude/public-export.exempt-owners beside the patterns file, one owner per
#   line. A destination owned by an exempt owner skips the org patterns (its own
#   identifiers may be public there) but still gets the built-in shapes.
#
# Opt out: CLAUDE_HOOKS_DISABLE_PUBLIC_LEAK_GATE=1
#
# Advisory nudge: every path must exit 0, so -e is omitted (a failing probe
# must not turn into a non-zero hook exit) and the ask goes out as a JSON
# envelope rather than the block() convention.

set -uo pipefail

if [ "${CLAUDE_HOOKS_DISABLE_PUBLIC_LEAK_GATE:-0}" = "1" ]; then exit 0; fi
command -v jq >/dev/null 2>&1 || exit 0
command -v git >/dev/null 2>&1 || exit 0
command -v rg >/dev/null 2>&1 || exit 0

HOOK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RESOLVER="$HOOK_DIR/repo-visibility.sh"
SCANNER="$HOOK_DIR/../skills/public-export-sanitization/scripts/check-public-export.sh"
[ -f "$RESOLVER" ] && [ -f "$SCANNER" ] || exit 0

INPUT=$(cat)
TOOL_NAME=$(jq -r '.tool_name // empty' <<<"$INPUT")
CWD=$(jq -r '.cwd // empty' <<<"$INPUT")
[ -n "$CWD" ] || CWD="$PWD"

WORK=$(mktemp -d) || exit 0
trap 'rm -rf "$WORK" "$WORK.adds" "$WORK.new"' EXIT
CONTENT="$WORK/outbound.txt"
: >"$CONTENT"

DEST_REPO=""   # owner/repo when known up front (gh -R, URL, MCP params)
REPO_DIR=""    # checkout whose origin names the destination
ACTION=""

# git_add_args COMMAND — what every `git add` (or `git stage`) in a command
# names, one line per argument: DIR<0x1f>FLAGS<0x1f>ARG. DIR is the directory
# the add runs in, relative to the start ("." when unchanged), after `cd` and
# `git -C`. FLAGS holds `f` for -f/--force and `n` for -n/--dry-run. ARG has its
# quotes removed; an argument only the shell can resolve (a variable, a
# substitution, a brace list) is a lone `$`. An add without arguments prints an
# empty ARG. Quoted text, comments and heredoc bodies are data, never commands.
# Kept identical in hooks-plugin/hooks/bash-safety.sh and
# documentation-plugin/hooks/public-repo-leak-gate.sh (no shared file: each hook
# must work when only its own plugin is installed);
# test-public-repo-leak-gate.sh compares the two.
git_add_args() {
    printf '%s\n' "$1" | LC_ALL=C awk -v SQ="'" '
    function endword() {
        if (!inw) return
        if (skip) skip = 0
        else { nw++; W[nw] = dyn ? "$" : w; Q[nw] = quoted }
        w = ""; inw = 0; dyn = 0; quoted = 0
    }
    function join(d, x) {
        if (x ~ /^[\/~]/) return x
        return (d == ".") ? x : d "/" x
    }
    function endstmt(   i, k, d, fl, n, b, opts) {
        endword(); skip = 0; n = nw; nw = 0
        i = 1
        while (i <= n) {
            if (W[i] ~ /^[A-Za-z_][A-Za-z0-9_]*=/) { i++; continue }
            if (!Q[i] && W[i] ~ /^(\{|!|if|then|elif|else|while|until|do|time)$/) { i++; continue }
            b = W[i]; sub(/^.*\//, "", b)
            if (b ~ /^(sudo|command|env|nice|nohup|exec|builtin|time)$/) {
                i++
                while (i <= n && W[i] ~ /^-/) i += (W[i] ~ /^-[ugn]$/) ? 2 : 1
                continue
            }
            break
        }
        if (i > n) return
        if (W[i] == "cd") {
            i++; while (i <= n && W[i] ~ /^-[LPe-]/) i++
            cwd = (i <= n) ? join(cwd, W[i]) : "~"
            return
        }
        b = W[i]; sub(/^.*\//, "", b)
        if (b != "git") return
        d = cwd; i++
        while (i <= n && W[i] ~ /^-/) {
            if (W[i] == "-C") { d = join(d, W[i + 1]); i += 2 }
            else if (W[i] ~ /^(-c|--git-dir|--work-tree|--namespace|--config-env)$/) i += 2
            else i++
        }
        if (i > n || (W[i] != "add" && W[i] != "stage")) return
        fl = ""; opts = 1
        for (k = i + 1; k <= n; k++) {
            if (W[k] == "--") break
            if (W[k] == "--force" || W[k] ~ /^-[A-Za-z]*f/) fl = fl "f"
            if (W[k] == "--dry-run" || W[k] ~ /^-[A-Za-z]*n/) fl = fl "n"
        }
        if (i == n) print d US fl US
        for (k = i + 1; k <= n; k++) {
            if (opts && W[k] == "--") { opts = 0; continue }
            print d US fl US (!opts && W[k] ~ /^-/ ? "./" W[k] : W[k])
        }
    }
    # p is on the first `<` of `<<`; leaves it on the last delimiter character.
    function heredoc_open(   c) {
        p += 2; nh++; HD[nh] = 0; H[nh] = ""
        if (substr(text, p, 1) == "-") { HD[nh] = 1; p++ }
        while (substr(text, p, 1) ~ /[ \t]/) p++
        while (p <= n && (c = substr(text, p, 1)) !~ /[ \t\n;&|()<>]/) {
            if (c != SQ && c != "\"" && c != "\\") H[nh] = H[nh] c
            p++
        }
        p--
    }
    # p is on the newline that ends the line with the `<<`.
    function heredoc_skip(   h, rest, e, line) {
        for (h = 1; h <= nh; h++) {
            while (p < n) {
                rest = substr(text, p + 1); e = index(rest, "\n")
                line = substr(rest, 1, e - 1); p += e
                if (HD[h]) sub(/^\t+/, "", line)
                if (line == H[h]) break
            }
        }
        nh = 0
    }
    { text = text $0 "\n" }
    END {
        US = sprintf("%c", 31); cwd = "."; n = length(text); st = 0; depth = 0; nh = 0
        for (p = 1; p <= n; p++) {
            c = substr(text, p, 1)
            if (st == 1) { if (c == SQ) st = 0; else w = w c; continue }
            if (st == 2) {
                if (c == "\\") {
                    p++; c = substr(text, p, 1)
                    if (c != "\n") w = w (c ~ /["\\$`]/ ? "" : "\\") c
                } else if (c == "\"") st = 0
                # "$(cat <<EOF … )": the body may hold quotes of its own.
                else if (dyn && c == "<" && substr(text, p, 3) ~ /^<<[^<]/) heredoc_open()
                else if (c == "\n" && nh) heredoc_skip()
                else { if (c == "$" || c == "`") dyn = 1; w = w c }
                continue
            }
            if (c == "\\") {
                p++; c = substr(text, p, 1)
                if (c != "\n") { w = w c; inw = 1; quoted = 1 }
            } else if (c == SQ) { st = 1; inw = 1; quoted = 1 }
            else if (c == "\"") { st = 2; inw = 1; quoted = 1 }
            else if (c == " " || c == "\t") endword()
            else if (c == "#" && !inw) {
                while (p < n && substr(text, p + 1, 1) != "\n") p++
            } else if (c == "\n") {
                endstmt()
                heredoc_skip()
            } else if (c == "<" && substr(text, p, 3) == "<<<") { endword(); skip = 1; p += 2 }
            else if (c == "<" && substr(text, p + 1, 1) == "<") {
                endword(); heredoc_open()
            } else if (c == "<" || c == ">" || (c == "&" && substr(text, p + 1, 1) == ">")) {
                if (inw && !quoted && w ~ /^[0-9]+$/) { w = ""; inw = 0 }
                endword(); skip = 1
                while (substr(text, p + 1, 1) ~ /[>&|]/) p++
            } else if (c == "(") { endstmt(); depth++; D[depth] = cwd }
            else if (c == ")") { endstmt(); if (depth > 0) { cwd = D[depth]; depth-- } }
            else if (c == ";" || c == "&" || c == "|" || c == "`") endstmt()
            else {
                if (c == "$" || (c == "{" && inw) || (c == "{" && substr(text, p + 1, 1) !~ /[ \t\n]/)) dyn = 1
                w = w c; inw = 1
            }
        }
        endstmt()
    }' 2>/dev/null
}

US=$(printf '\037')
# Most bytes of not-yet-staged text one command is scanned for. The hook has 15
# seconds; past this it asks instead of scanning, and says why.
MAX_ADD_BYTES=${CLAUDE_PUBLIC_LEAK_GATE_MAX_BYTES:-5000000}
TRUNCATED=0

# The added lines of a unified diff, without their `+`. Reads hunks only, so an
# added line that itself starts with `++ ` is not taken for a file header.
added_lines() {
    awk '/^diff --git /{h = 0; next} /^@@ /{h = 1; next} h && /^\+/{print substr($0, 2)}'
}

# Append what the adds of one DIR<US>FLAGS group in $WORK.adds will stage:
# added lines of tracked files, whole untracked files. Reading too much only
# adds text to scan, so an argument that cannot be read means the whole tree.
read_adds() {
    local dir=${1%%"$US"*} flags=${1#*"$US"} base p size
    local others=(--others --exclude-standard) paths=()
    case "$flags" in *n*) return 0 ;; *f*) others=(--others) ;; esac
    base=$(abspath "$dir" "$CWD")
    # The directory is only known to the shell, or the command creates it.
    case "$dir" in *'$'*) base=$REPO_DIR; paths=(:/) ;; esac
    git -C "$base" rev-parse --git-dir >/dev/null 2>&1 || { base=$REPO_DIR; paths=(:/); }
    while IFS= read -r p; do
        case "$p" in
            '$' | --pathspec-from-file*) paths=(:/); break ;;
            '' | -*) ;;
            "~"/*) paths+=("$HOME/${p#\~/}") ;;
            *) paths+=("$p") ;;
        esac
    done < <(awk -F "$US" -v g="$1" '$1 FS $2 == g { print substr($0, length(g) + 2) }' "$WORK.adds")
    [ "${#paths[@]}" -gt 0 ] || paths=(:/)
    {
        git -C "$base" diff -U0 --no-color -- "${paths[@]}" 2>/dev/null | added_lines
        # One grep over all files, not one per file: 4,000 took 10 s.
        (cd "$base" 2>/dev/null && git ls-files -z "${others[@]}" -- "${paths[@]}" 2>/dev/null |
            xargs -0 grep -Ihs '' /dev/null 2>/dev/null)
    } | head -c "$((MAX_ADD_BYTES + 1))" >"$WORK.new"
    size=$(wc -c <"$WORK.new")
    [ "$size" -gt "$MAX_ADD_BYTES" ] && TRUNCATED=1
    cat "$WORK.new" >>"$CONTENT"
    echo >>"$CONTENT"
    rm -f "$WORK.new"
}

# Resolve a possibly-relative path against a base directory.
abspath() {
    case "$1" in
        /*) printf '%s' "$1" ;;
        "~"/*) printf '%s' "$HOME/${1#\~/}" ;;
        *) printf '%s' "$2/$1" ;;
    esac
}

unquote() {
    local v="$1"
    v=${v#\"}; v=${v%\"}; v=${v#\'}; v=${v%\'}
    printf '%s' "$v"
}

# The command text is part of what gets published (commit message, --body), but
# its path operands are not: `cd /Users/me/repo && git commit` must not flag the
# home path. Replace the operands of cd / -C / --body-file / -F / --file, and
# redirect targets, so a 12-digit scratchpad segment in
# `> /tmp/.../255529603491/x.log` does not read as a GCP project number.
scrub_command() {
    sed -E "s#(^|[[:space:];&|(])(cd|-C|--body-file|-F|--file)([[:space:]]+|=)(\"[^\"]*\"|'[^']*'|[^[:space:];&|)]+)#\\1\\2 <path>#g" <<<"$1" |
        scrub_redirects
}

# Replace a redirect target (> >> < &> and fd forms such as 2> 1>>) with <path>,
# but only outside single or double quotes and heredoc bodies, and only when the
# target starts with / ~ $ or . (a path). A > or < inside the commit message, or
# a "> /path" blockquote line in a heredoc body, is published text and stays in
# the scan. A quoted target ("/tmp/x" right after the operator) is scrubbed too.
# The target must sit on the operator's line, so a > ending a heredoc line does
# not consume the next line. fd duplications (2>&1) and here-docs/strings
# (<< <<<) never match. LC_ALL=C: macOS awk aborts on a multibyte character
# under substr() in a UTF-8 locale, and every character matched here is ASCII.
scrub_redirects() {
    LC_ALL=C awk '
    function scrub(seg,   out, m, keep) {
        out = ""
        while (match(seg, /(^|[[:space:];|(])([0-9]*>>?|&>>?|[0-9]*<)[ \t]*[\/~$.][^[:space:];&|)<>"'"'"']*/)) {
            m = substr(seg, RSTART, RLENGTH)
            out = out substr(seg, 1, RSTART - 1)
            seg = substr(seg, RSTART + RLENGTH)
            match(m, /([0-9]*>>?|&>>?|[0-9]*<)/)
            keep = substr(m, 1, RSTART + RLENGTH - 1)
            out = out keep "<path>"
        }
        return out seg
    }
    { text = (NR == 1) ? $0 : text "\n" $0 }
    END {
        n = length(text); state = 0; seg = ""; res = ""; nd = 0
        for (i = 1; i <= n; i++) {
            c = substr(text, i, 1)
            if (state == 0) {
                if (c == "\\") { seg = seg c substr(text, i + 1, 1); i++; continue }
                # <<WORD / <<-WORD / <<"WORD" / <<\WORD, or ANSI-C quoted: note the
                # whole delimiter word, quotes removed; the body that starts on the
                # next line is message text, copied unscrubbed.
                if (c == "<" && substr(text, i + 1, 1) == "<" && substr(text, i + 2, 1) != "<" &&
                    substr(text, i - 1, 1) != "<") {
                    k = i + 2; strip = 0
                    if (substr(text, k, 1) == "-") { strip = 1; k++ }
                    while (substr(text, k, 1) ~ /[ \t]/) k++
                    w = ""
                    while (k <= n && substr(text, k, 1) !~ /[ \t\n;&|<>()]/) { w = w substr(text, k, 1); k++ }
                    gsub(/\$'"'"'/, "'"'"'", w); gsub(/[\\"'"'"']/, "", w)
                    if (w != "") { nd++; delim[nd] = w; dstrip[nd] = strip }
                    seg = seg "<<"; i++; continue
                }
                if (c == "\n" && nd > 0) {
                    res = res scrub(seg) "\n"; seg = ""
                    for (d = 1; d <= nd; d++) {
                        while (i < n) {
                            rest = substr(text, i + 1); e = index(rest, "\n")
                            line = (e > 0) ? substr(rest, 1, e - 1) : rest
                            res = res line; i += length(line)
                            if (e > 0) { res = res "\n"; i++ }
                            bare = line; if (dstrip[d]) sub(/^\t+/, "", bare)
                            if (bare == delim[d]) break
                        }
                    }
                    nd = 0; continue
                }
                if (c == "'"'"'" || c == "\"") {
                    # A quote right after a redirect operator opens the target.
                    j = index(substr(text, i + 1), c)
                    if (j > 0 && seg ~ /(^|[[:space:];|(])([0-9]*>>?|&>>?|[0-9]*<)[ \t]*$/ &&
                        substr(text, i + 1, 1) ~ /[\/~$.]/) {
                        res = res scrub(seg) "<path>"; seg = ""; i = i + j; continue
                    }
                    res = res scrub(seg) c; seg = ""; state = (c == "\"") ? 2 : 1; continue
                }
                seg = seg c
            } else if (state == 1) {
                res = res c; if (c == "'"'"'") state = 0
            } else {
                if (c == "\\") { res = res c substr(text, i + 1, 1); i++; continue }
                res = res c; if (c == "\"") state = 0
            }
        }
        if (state == 0) res = res scrub(seg); else res = res seg
        printf "%s\n", res
    }'
}

# Append the content of each --body-file / -F / --file operand that is a file.
append_body_files() {
    local cmd="$1" base="$2" op f
    while IFS= read -r op; do
        [ -n "$op" ] || continue
        f=$(abspath "$(unquote "$op")" "$base")
        [ -f "$f" ] && { cat "$f"; echo; } >>"$CONTENT"
    done < <(grep -oE -- "(--body-file|-F|--file)([[:space:]]+|=)(\"[^\"]*\"|'[^']*'|[^[:space:];&|)]+)" <<<"$cmd" |
        sed -E 's/^(--body-file|-F|--file)([[:space:]]+|=)//')
}

if [ "$TOOL_NAME" = "Bash" ]; then
    COMMAND=$(jq -r '.tool_input.command // empty' <<<"$INPUT")
    [ -n "$COMMAND" ] || exit 0

    # Directory the command operates in: `git -C <dir>`, else a leading `cd <dir>`.
    target_dir="$CWD"
    c_dir=$(sed -nE 's/.*git[[:space:]]+-C[[:space:]]+("[^"]*"|'"'"'[^'"'"']*'"'"'|[^[:space:]]+).*/\1/p' <<<"$COMMAND" | head -1)
    cd_dir=$(sed -nE 's/^[[:space:]]*cd[[:space:]]+("[^"]*"|'"'"'[^'"'"']*'"'"'|[^[:space:];&|]+).*/\1/p' <<<"$COMMAND" | head -1)
    if [ -n "$c_dir" ]; then
        target_dir=$(abspath "$(unquote "$c_dir")" "$CWD")
    elif [ -n "$cd_dir" ]; then
        target_dir=$(abspath "$(unquote "$cd_dir")" "$CWD")
    fi

    if grep -qE '(^|[;&|([:space:]])git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+commit([[:space:]]|$)' <<<"$COMMAND"; then
        ACTION="git commit"
        git -C "$target_dir" rev-parse --git-dir >/dev/null 2>&1 || exit 0
        REPO_DIR="$target_dir"
        {
            git -C "$REPO_DIR" diff --cached -U0 --no-color 2>/dev/null
            if grep -qE 'commit([[:space:]]+[^;&|]*)?[[:space:]](-a|--all|-[a-zA-Z]*a[a-zA-Z]*)([[:space:]]|$)' <<<"$COMMAND"; then
                git -C "$REPO_DIR" diff -U0 --no-color 2>/dev/null
            fi
        } | added_lines >>"$CONTENT"
        # `git add f && git commit`: nothing is staged yet when this hook runs,
        # so read what the add will stage from the working tree.
        git_add_args "$COMMAND" >"$WORK.adds"
        while IFS= read -r add_group; do
            [ -n "$add_group" ] && read_adds "$add_group"
        done < <(cut -d "$US" -f 1,2 "$WORK.adds" | sort -u)
        rm -f "$WORK.adds"
    elif gh_sub=$(grep -oE '(^|[;&|([:space:]])gh[[:space:]]+(pr|issue)[[:space:]]+(create|comment|edit|review)' <<<"$COMMAND" | head -1) && [ -n "$gh_sub" ]; then
        ACTION="gh $(sed -E 's/^.*gh[[:space:]]+//; s/[[:space:]]+/ /g' <<<"$gh_sub")"
        r_flag=$(grep -oE -- '(-R|--repo)([[:space:]]+|=)[^[:space:];&|]+' <<<"$COMMAND" | head -1 | sed -E 's/^(-R|--repo)([[:space:]]+|=)//')
        r_flag=$(unquote "${r_flag:-}")
        r_flag=${r_flag#https://github.com/}
        url_slug=$(grep -oE 'https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/(pull|issues)/[0-9]+' <<<"$COMMAND" | head -1 |
            sed -E 's#https://github\.com/([^/]+)/([^/]+)/.*#\1/\2#')
        if [ -n "$r_flag" ]; then
            DEST_REPO="$r_flag"
        elif [ -n "$url_slug" ]; then
            DEST_REPO="$url_slug"
        else
            git -C "$target_dir" rev-parse --git-dir >/dev/null 2>&1 || exit 0
            REPO_DIR="$target_dir"
        fi
        append_body_files "$COMMAND" "$target_dir"
    else
        exit 0
    fi
    scrub_command "$COMMAND" >>"$CONTENT"
    PATTERN_BASE="${REPO_DIR:-$target_dir}"
else
    case "$TOOL_NAME" in
        mcp__github__*) ;;
        *) exit 0 ;;
    esac
    owner=$(jq -r '.tool_input.owner // empty' <<<"$INPUT")
    repo=$(jq -r '.tool_input.repo // empty' <<<"$INPUT")
    [ -n "$owner" ] && [ -n "$repo" ] || exit 0
    DEST_REPO="$owner/$repo"
    ACTION="${TOOL_NAME#mcp__github__}"
    jq -r '.tool_input | del(.owner, .repo) | [.. | strings] | join("\n")' <<<"$INPUT" >>"$CONTENT"
    PATTERN_BASE="$CWD"
fi

[ -s "$CONTENT" ] || exit 0

# ── Destination visibility ────────────────────────────────────────────────────
if [ -n "$DEST_REPO" ]; then
    read -r VIS SLUG < <(bash "$RESOLVER" --repo "$DEST_REPO")
else
    read -r VIS SLUG < <(bash "$RESOLVER" --dir "$REPO_DIR")
fi
case "${VIS:-unknown}" in
    public | unknown) ;;
    *) exit 0 ;;
esac
[ "${SLUG:-}" = "-" ] && SLUG="$REPO_DIR"

# ── Patterns and exempt owners ────────────────────────────────────────────────
PATTERNS_FILE="${CLAUDE_PUBLIC_EXPORT_PATTERNS:-}"
if [ -z "$PATTERNS_FILE" ]; then
    d="$PATTERN_BASE"
    while [ -n "$d" ] && [ "$d" != "/" ]; do
        if [ -f "$d/.claude/public-export.patterns" ]; then
            PATTERNS_FILE="$d/.claude/public-export.patterns"
            break
        fi
        d=$(dirname "$d")
    done
fi
[ -n "$PATTERNS_FILE" ] && [ ! -f "$PATTERNS_FILE" ] && PATTERNS_FILE=""

EXEMPT="${CLAUDE_PUBLIC_EXPORT_EXEMPT_OWNERS:-}"
if [ -z "$EXEMPT" ] && [ -n "$PATTERNS_FILE" ]; then
    owners_file="$(dirname "$PATTERNS_FILE")/public-export.exempt-owners"
    [ -f "$owners_file" ] && EXEMPT=$(grep -vE '^[[:space:]]*(#|$)' "$owners_file" | tr '\n' ' ')
fi
dest_owner=$(tr '[:upper:]' '[:lower:]' <<<"${SLUG%%/*}")
for o in $(tr ',' ' ' <<<"$EXEMPT"); do
    if [ "$(tr '[:upper:]' '[:lower:]' <<<"$o")" = "$dest_owner" ]; then
        PATTERNS_FILE=""
        break
    fi
done

# ── Scan ──────────────────────────────────────────────────────────────────────
scan_args=(--no-links)
[ -n "$PATTERNS_FILE" ] && scan_args+=(--patterns "$PATTERNS_FILE")
scan_rc=0
patterns_note=""
scan_out=$(bash "$SCANNER" "${scan_args[@]}" "$WORK" 2>/dev/null) || scan_rc=$?
# 2 = the scanner refused an input. The patterns file is the user's, so a bad
# line there must not switch the built-in shapes off too, or go unmentioned.
if [ "$scan_rc" -eq 2 ] && [ -n "$PATTERNS_FILE" ]; then
    scan_rc=0
    scan_out=$(bash "$SCANNER" --no-links "$WORK" 2>/dev/null) || scan_rc=$?
    if [ "$scan_rc" -ne 1 ]; then
        jq -n --arg f "$PATTERNS_FILE" '{systemMessage: ("Public-repo leak gate: " + $f + " has an invalid line, so only the built-in patterns were checked.")}'
        exit 0
    fi
    patterns_note="

$PATTERNS_FILE has an invalid line, so only the built-in patterns were checked."
fi
# 0 = clean; 2 = scanner usage error → fail open. Clean over a cut-off text is
# not clean, so that asks too.
[ "$scan_rc" -eq 1 ] || [ "$TRUNCATED" = 1 ] || exit 0

# Keep the per-class headers and hit lines; drop the scanner's trailing summary
# (it names the temp dir and addresses a human running the scan by hand).
findings=$(sed -e "s#$WORK/outbound.txt:#line #" -e '/^[[:space:]]*$/d' \
    -e '/potential leak(s) found in/d' -e '/(false positives:/d' -e '/Reminder: this is not a secret scan/d' \
    <<<"$scan_out" | head -20)

if [ "$VIS" = "public" ]; then
    vis_text="$SLUG is a PUBLIC repository"
else
    vis_text="the visibility of ${SLUG:-the destination} could not be determined (treated as public)"
fi

headline="this $ACTION would publish text matching internal-identifier patterns:
$findings"
[ "$scan_rc" -eq 1 ] || headline="this $ACTION could only be checked in part. Nothing was found in the part that was read."
if [ "$TRUNCATED" = 1 ]; then
    patterns_note="$patterns_note

The files this command adds hold more than $MAX_ADD_BYTES bytes of new text, and only the first part was checked. Run \`git add\` as its own command first: the commit is then checked against exactly what is staged."
fi

reason="Public-repo leak gate: $vis_text, and $headline$patterns_note

Genericize them first (/documentation-plugin:public-export-sanitization has the placeholder checklist), or approve if they are meant to be public."

jq -n --arg reason "$reason" '{
    hookSpecificOutput: {
        hookEventName: "PreToolUse",
        permissionDecision: "ask",
        permissionDecisionReason: $reason
    }
}'
exit 0
