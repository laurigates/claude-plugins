#!/usr/bin/env bash
# shellcheck disable=SC2016  # fixtures are the LITERAL, unexpanded command text a hook receives
# Regression tests for public-repo-leak-gate.sh and repo-visibility.sh
#
# Run: bash plugins/documentation-plugin/hooks/test-public-repo-leak-gate.sh
# Exit 0 = all tests pass, Exit 1 = failures
#
# The hook always exits 0 and signals a nudge with a PreToolUse
# permissionDecision:"ask" envelope on stdout, so tests assert on stdout. Every
# behaviour is paired: an ask where a leak reaches a public destination, and
# silence for the private / clean / exempt / opted-out counterpart, so the suite
# fails both an over-firing gate and a permanently silent one. gh is mocked.
set -uo pipefail

# Neutralize any inherited git context before building sandbox repos (issues #1745, #3080).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY \
  GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

for dep in jq git rg; do
    command -v "$dep" >/dev/null 2>&1 || { echo "SKIP: $dep not installed"; exit 0; }
done

HOOK="$(cd "$(dirname "$0")" && pwd)/public-repo-leak-gate.sh"
RESOLVER="$(cd "$(dirname "$0")" && pwd)/repo-visibility.sh"
PASS=0
FAIL=0

ROOT=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
[ -d "$ROOT" ] || { echo "mktemp -d returned no dir" >&2; exit 1; }
trap 'rm -rf "$ROOT"' EXIT

MOCK_BIN="$ROOT/bin"
VIS_DIR="$ROOT/vis"          # one file per owner__repo holding the mocked visibility
CALLS="$ROOT/gh-calls"       # one line per mocked gh invocation
CACHE="$ROOT/cache"
PORTFOLIO="$ROOT/portfolio"
mkdir -p "$MOCK_BIN" "$VIS_DIR" "$CACHE" "$PORTFOLIO/.claude"
: >"$CALLS"

cat >"$MOCK_BIN/gh" <<'MOCK_EOF'
#!/usr/bin/env bash
# gh api repos/<owner>/<repo> --jq .visibility  →  contents of $VIS_DIR/<owner>__<repo>
echo "$*" >>"$CALLS"
if [ "${1:-}" = "api" ]; then
    slug=${2#repos/}
    f="$VIS_DIR/${slug%%/*}__${slug#*/}"
    [ -f "$f" ] && { cat "$f"; exit 0; }
    echo "HTTP 404" >&2
    exit 1
fi
exit 0
MOCK_EOF
chmod +x "$MOCK_BIN/gh"
[ -x "$MOCK_BIN/gh" ] || { echo "mock gh not executable" >&2; exit 1; }

printf '%s\n' 'Acme project id::\bacme-[a-z][a-z0-9-]{2,}\b' >"$PORTFOLIO/.claude/public-export.patterns"
printf '%s\n' '# owners whose own public repos may carry the org identifiers' 'exemptco' \
    >"$PORTFOLIO/.claude/public-export.exempt-owners"

echo public >"$VIS_DIR/octo__pub"
echo private >"$VIS_DIR/octo__priv"
echo public >"$VIS_DIR/exemptco__pub2"
# octo/flaky has no file: the lookup fails → visibility unknown

make_repo() {   # make_repo <dir> [origin-url]
    git init -q "$1"
    git -C "$1" config commit.gpgsign false
    git -C "$1" config user.email t@example.com
    git -C "$1" config user.name Test
    git -C "$1" config core.hooksPath /dev/null   # keep the host's global commit hooks out
    [ -n "${2:-}" ] && git -C "$1" remote add origin "$2"
    printf 'seed\n' >"$1/tracked.txt"
    git -C "$1" add tracked.txt
    git -C "$1" commit -q -m init
}
PUB="$PORTFOLIO/pub";     make_repo "$PUB" "https://github.com/octo/pub.git"
PRIV="$PORTFOLIO/priv";   make_repo "$PRIV" "git@github.com:octo/priv.git"
FLAKY="$PORTFOLIO/flaky"; make_repo "$FLAKY" "https://github.com/octo/flaky"
EXEMPT="$PORTFOLIO/pub2"; make_repo "$EXEMPT" "https://github.com/exemptco/pub2.git"
LOCAL="$PORTFOLIO/local"; make_repo "$LOCAL"

bash_json() {   # bash_json <command> <cwd>
    jq -n --arg c "$1" --arg d "$2" '{tool_name:"Bash",tool_input:{command:$c},cwd:$d,session_id:"t"}'
}
mcp_json() {    # mcp_json <tool> <owner> <repo> <body> <cwd>
    jq -n --arg t "$1" --arg o "$2" --arg r "$3" --arg b "$4" --arg d "$5" \
        '{tool_name:$t,tool_input:{owner:$o,repo:$r,issue_number:1,body:$b},cwd:$d,session_id:"t"}'
}
run_hook() {
    printf '%s' "$1" | PATH="$MOCK_BIN:$PATH" VIS_DIR="$VIS_DIR" CALLS="$CALLS" \
        XDG_CACHE_HOME="$CACHE" CLAUDE_PUBLIC_EXPORT_PATTERNS="" CLAUDE_PUBLIC_EXPORT_EXEMPT_OWNERS="" \
        bash "$HOOK" 2>/dev/null
}
stage() {       # stage <repo> <content> — replaces the staged change with one new file
    git -C "$1" reset -q
    git -C "$1" checkout -q -- tracked.txt
    rm -f "$1/new.txt"
    printf '%s\n' "$2" >"$1/new.txt"
    git -C "$1" add new.txt
}

expect_ask() {  # expect_ask <name> <output> <substring>
    local decision
    decision=$(jq -r '.hookSpecificOutput.permissionDecision // empty' <<<"$2" 2>/dev/null)
    if [ "$decision" = ask ] && grep -qF -- "$3" <<<"$2"; then
        PASS=$((PASS + 1)); echo "PASS: $1"
    else
        FAIL=$((FAIL + 1)); echo "FAIL: $1 — expected ask containing '$3', got: ${2:-<empty>}"
    fi
}
expect_silent() {
    if [ -z "$2" ]; then
        PASS=$((PASS + 1)); echo "PASS: $1"
    else
        FAIL=$((FAIL + 1)); echo "FAIL: $1 — expected no output, got: $2"
    fi
}

# ── Trigger scope ─────────────────────────────────────────────────────────────
stage "$PUB" "db: acme-prod-db"
expect_silent "non-write command is ignored" "$(run_hook "$(bash_json 'git status' "$PUB")")"

# ── git commit: destination visibility decides ────────────────────────────────
out=$(run_hook "$(bash_json 'git commit -m "add config"' "$PUB")")
expect_ask "public repo + staged org id → ask" "$out" "octo/pub is a PUBLIC repository"
expect_ask "ask names the matched pattern" "$out" "Acme project id"

stage "$PRIV" "db: acme-prod-db"
expect_silent "private repo + staged org id → silent" "$(run_hook "$(bash_json 'git commit -m x' "$PRIV")")"

stage "$PUB" "nothing internal here"
expect_silent "public repo + clean diff → silent" "$(run_hook "$(bash_json 'git commit -m x' "$PUB")")"

stage "$FLAKY" "db: acme-prod-db"
expect_ask "unknown visibility fails closed and says so" \
    "$(run_hook "$(bash_json 'git commit -m x' "$FLAKY")")" "could not be determined"

stage "$LOCAL" "db: acme-prod-db"
expect_silent "no origin remote (local-only) → silent" "$(run_hook "$(bash_json 'git commit -m x' "$LOCAL")")"

stage "$PUB" "nothing internal here"
expect_ask "commit message carrying an org id → ask" \
    "$(run_hook "$(bash_json 'git commit -m "migrate acme-prod-db"' "$PUB")")" "Acme project id"

# `git add f && git commit` runs as one command (#4072), so at PreToolUse time
# the index is still empty and the text is only in the working tree.
unstage() { stage "$1" "$2"; git -C "$1" reset -q; }
unstage "$PUB" "db: acme-prod-db"
expect_ask "chained add of an untracked file → ask" \
    "$(run_hook "$(bash_json 'git add new.txt && git commit -m x' "$PUB")")" "Acme project id"
expect_ask "chained add with a quoted path, via cd → ask" \
    "$(run_hook "$(bash_json "cd \"$PUB\" && git add -- \"new.txt\" && git commit -m x" "$ROOT")")" "Acme project id"
expect_ask "chained add of a path in a variable reads the whole tree" \
    "$(run_hook "$(bash_json 'git add "$F" && git commit -m x' "$PUB")")" "Acme project id"
expect_silent "chained add of another file does not read this one" \
    "$(run_hook "$(bash_json 'git add tracked.txt && git commit -m x' "$PUB")")"
expect_silent "commit without an add ignores the untracked file" \
    "$(run_hook "$(bash_json 'git commit -m x' "$PUB")")"
mkdir -p "$PUB/.git/info"; echo new.txt >"$PUB/.git/info/exclude"
expect_ask "chained add -f of an ignored file → ask" \
    "$(run_hook "$(bash_json 'git add -f new.txt && git commit -m x' "$PUB")")" "Acme project id"
expect_ask "chained add --force after the path → ask" \
    "$(run_hook "$(bash_json 'git add new.txt --force && git commit -m x' "$PUB")")" "Acme project id"
expect_silent "chained add of an ignored file without -f stages nothing" \
    "$(run_hook "$(bash_json 'git add new.txt && git commit -m x' "$PUB")")"
: >"$PUB/.git/info/exclude"
rm -f "$PUB/new.txt"; printf 'db: acme-prod-db\n' >>"$PUB/tracked.txt"
expect_ask "chained add of a modified tracked file → ask" \
    "$(run_hook "$(bash_json 'git add tracked.txt && git commit -m x' "$PUB")")" "Acme project id"
expect_ask "chained add -u → ask" \
    "$(run_hook "$(bash_json 'git add -u && git commit -m x' "$PUB")")" "Acme project id"
mkdir -p "$PUB/sub"
expect_ask "add -u without a path in a subdirectory reads the whole tree" \
    "$(run_hook "$(bash_json 'cd sub && git add -u && git commit -m x' "$PUB")")" "Acme project id"

# The forms of `git add` a shell accepts, one row each; new.txt holds the id.
unstage "$PUB" "db: acme-prod-db"
echo new.txt >"$ROOT/addlist"
add_rows=(
    $'git add \\\n  tracked.txt \\\n  new.txt && git commit -m x'
    '(cd sub && git add ../new.txt) && git commit -m x'
    'cd sub; cd ..; git add new.txt; git commit -m x'
    'cd sub && git add "$F" && git commit -m x'
    'git add {new,old}.txt && git commit -m x'
    'git -c core.safecrlf=false add new.txt && git commit -m x'
    'git --no-pager add new.txt && git commit -m x'
    'git stage new.txt && git commit -m x'
    "git add --pathspec-from-file=$ROOT/addlist && git commit -m x"
    'if true; then git add new.txt; fi; git commit -m x'
    'git add n*.txt&&git commit -m x'
    $'N=$((1 << 2))\ngit add new.txt && git commit -m x'
    'timeout 60 git add new.txt && git commit -m x'
    'ls *.txt | xargs git add && git commit -m x'
    "bash -c 'git add new.txt && git commit -m x'"
    '(git add new.txt && git commit)'
    'FOO=$(date) git add new.txt && git commit -m x'
    'git add `echo x` new.txt && git commit -m x'
    'git add new.txt && git -c user.name=x commit;true'
)
for row in "${add_rows[@]}"; do
    expect_ask "add form is read: ${row//$'\n'/ }" "$(run_hook "$(bash_json "$row" "$PUB")")" "Acme project id"
done
# A `git add` that is only text stages nothing, so the tree is not read.
text_rows=(
    'git commit -m "run git add . first"'
    $'git commit -m "docs\n\ngit add new.txt"'
    $'git commit -F - <<\'EOF\'\nuse it\ngit add .\nEOF'
    $'git commit -m "$(cat <<\'EOF\'\nsay "hi"\ngit add .\nEOF\n)"'
    'git commit -m x # git add .'
    'git remote add new.txt && git commit -m x'
    'git add -n . && git commit -m x'
    'git add -u && git commit -m x'
)
for row in "${text_rows[@]}"; do
    expect_silent "not an add: ${row//$'\n'/ }" "$(run_hook "$(bash_json "$row" "$PUB")")"
done
unstage "$PUB" "++ acme-prod-db"
expect_ask "an added line starting with ++ is read" \
    "$(run_hook "$(bash_json 'git add new.txt && git commit -m x' "$PUB")")" "Acme project id"
git -C "$PUB" add new.txt
expect_ask "a staged line starting with ++ is read" \
    "$(run_hook "$(bash_json 'git commit -m x' "$PUB")")" "Acme project id"

# A file named like a grep option must not switch the scan off.
echo x >"$PUB/-z.txt"
unstage "$PUB" "db: acme-prod-db"
expect_ask "an untracked -z.txt does not hide the other files" \
    "$(run_hook "$(bash_json 'git add . && git commit -m x' "$PUB")")" "Acme project id"
rm -f "$PUB/-z.txt"
git -C "$PUB" config diff.external true
git -C "$PUB" add new.txt
expect_ask "a configured external diff does not hide staged text" \
    "$(run_hook "$(bash_json 'git commit -m x' "$PUB")")" "Acme project id"
git -C "$PUB" config --unset diff.external
# Git stores a link's path, not what it points to; a FIFO would block a reader.
unstage "$PUB" "nothing internal here"
echo "db: acme-prod-db" >"$ROOT/target.txt"; ln -s "$ROOT/target.txt" "$PUB/lnk"
mkfifo "$ROOT/fifo"; ln -s "$ROOT/fifo" "$PUB/lnk2"
expect_silent "symlinks are not followed" "$(run_hook "$(bash_json 'git add . && git commit -m x' "$PUB")")"
rm -f "$PUB/lnk" "$PUB/lnk2"
# A resolved conflict gives a combined diff until it is added.
MRG="$PORTFOLIO/mrg"; make_repo "$MRG" "https://github.com/octo/pub.git"
main_br=$(git -C "$MRG" symbolic-ref --short HEAD)
git -C "$MRG" checkout -q -b side; echo side >"$MRG/tracked.txt"; git -C "$MRG" commit -qam side
git -C "$MRG" checkout -q "$main_br"; echo main >"$MRG/tracked.txt"; git -C "$MRG" commit -qam main
git -C "$MRG" merge -q side >/dev/null 2>&1
echo "db: acme-prod-db" >"$MRG/tracked.txt"
expect_ask "text typed while resolving a conflict is read" \
    "$(run_hook "$(bash_json 'git add tracked.txt && git commit --no-edit' "$MRG")")" "Acme project id"

# More new text than the limit: ask, and say that only part was read.
unstage "$PUB" "nothing internal here"
expect_ask "text past the size limit asks instead of passing as clean" \
    "$(CLAUDE_PUBLIC_LEAK_GATE_MAX_BYTES=10 run_hook "$(bash_json 'git add new.txt && git commit -m x' "$PUB")")" "only be checked in part"

# One process reads all files: one grep per file took 10 s for 4,000.
mkdir -p "$PUB/many"
(cd "$PUB/many" && for i in $(seq 1 2000); do echo "line $i" >"f$i.txt"; done)
SECONDS=0
expect_silent "2,000 clean untracked files → silent" \
    "$(run_hook "$(bash_json 'git add many && git commit -m x' "$PUB")")"
if [ "$SECONDS" -le 4 ]; then PASS=$((PASS + 1)); echo "PASS: 2,000 files are read in ${SECONDS}s"
else FAIL=$((FAIL + 1)); echo "FAIL: 2,000 files took ${SECONDS}s"; fi
rm -rf "$PUB/many" "$PUB/sub"
stage "$PUB" "nothing internal here"

# git_add_args is copied into bash-safety.sh; the copies must not drift.
OTHER="$(dirname "$HOOK")/../../hooks-plugin/hooks/bash-safety.sh"
if [ -f "$OTHER" ]; then
    fn_of() { sed -n '/^# git_add_args COMMAND/,/^}$/p' "$1"; }
    if [ -n "$(fn_of "$HOOK")" ] && [ "$(fn_of "$HOOK")" = "$(fn_of "$OTHER")" ]; then
        PASS=$((PASS + 1)); echo "PASS: git_add_args matches bash-safety.sh"
    else
        FAIL=$((FAIL + 1)); echo "FAIL: git_add_args differs from bash-safety.sh"
    fi
fi

# The cd / -C operands are paths, not published text: a home path there must not flag.
expect_silent "cd/-C path operands are not scanned" \
    "$(run_hook "$(bash_json "cd /Users/nobody/x && git -C \"$PUB\" commit -m ok" "$ROOT")")"
expect_ask "home path in the commit message itself still flags" \
    "$(run_hook "$(bash_json 'git commit -m "see /Users/nobody/notes"' "$PUB")")" "Absolute home path"

# Redirect targets are paths, not published text: a 12-digit scratchpad segment
# there must not read as a GCP project number (#4040).
expect_silent "redirect target (>) is not scanned" \
    "$(run_hook "$(bash_json 'git commit -q -m "x" > /private/tmp/claude-502/s/255529603491/scratchpad/c.log 2>&1' "$PUB")")"
expect_silent "redirect target (>>) is not scanned" \
    "$(run_hook "$(bash_json 'git commit -m x >> /private/tmp/claude-502/s/255529603491/scratchpad/c.log' "$PUB")")"
expect_silent "redirect target (2>) is not scanned" \
    "$(run_hook "$(bash_json 'git commit -m x 2>/private/tmp/claude-502/s/255529603491/scratchpad/err.log' "$PUB")")"
expect_ask "12-digit number in the commit message still flags" \
    "$(run_hook "$(bash_json 'git commit -m "project 255529603491"' "$PUB")")" "GCP project number"
expect_ask "12-digit number in the message flags beside a redirect" \
    "$(run_hook "$(bash_json 'git commit -m "project 255529603491" > /tmp/c.log 2>&1' "$PUB")")" "GCP project number"
# A > or < inside the quoted message is text, not a redirect: the word after it
# is still scanned (PR #4044 review).
expect_ask "word after > inside a double-quoted message still flags" \
    "$(run_hook "$(bash_json 'git commit -m "migrate from old > acme-prod-db"' "$PUB")")" "Acme project id"
expect_ask "word after < inside a single-quoted message still flags" \
    "$(run_hook "$(bash_json "git commit -m 'see <acme-prod-db>'" "$PUB")")" "Acme project id"
expect_silent "double-quoted redirect target is not scanned" \
    "$(run_hook "$(bash_json 'git commit -m x > "/private/tmp/claude-502/s/255529603491/scratchpad/c.log" 2>&1' "$PUB")")"
expect_silent "single-quoted redirect target is not scanned" \
    "$(run_hook "$(bash_json "git commit -m x 2>'/private/tmp/claude-502/s/255529603491/scratchpad/e.log'" "$PUB")")"
expect_ask "a > at a line end does not swallow the next heredoc line" \
    "$(run_hook "$(bash_json "git commit -F - <<EOF
The path is >
/Users/nobody/secret
EOF" "$PUB")")" "Absolute home path"
expect_ask "quoted path on a heredoc blockquote line still flags" \
    "$(run_hook "$(bash_json "git commit -F - <<EOF
subject

> \"/Users/nobody/secret\"
EOF" "$PUB")")" "Absolute home path"
expect_ask "unquoted path on a heredoc blockquote line still flags" \
    "$(run_hook "$(bash_json "git commit -F - <<'EOF'
subject

> /Users/nobody/secret
EOF" "$PUB")")" "Absolute home path"
expect_ask "backslash-quoted heredoc delimiter keeps its body scanned" \
    "$(run_hook "$(bash_json 'git commit -F - <<\EOF
subject

> /Users/nobody/secret
EOF' "$PUB")")" "Absolute home path"
expect_ask "punctuated heredoc delimiter is read whole" \
    "$(run_hook "$(bash_json "git commit -F - <<END-OF-MSG
subject
END
> /Users/nobody/secret
END-OF-MSG" "$PUB")")" "Absolute home path"
expect_silent "redirect on the heredoc command line is still scrubbed" \
    "$(run_hook "$(bash_json "git commit -F - <<EOF > /private/tmp/claude-502/s/255529603491/scratchpad/c.log
subject
EOF" "$PUB")")"
expect_ask "non-ASCII message text is still scanned" \
    "$(run_hook "$(bash_json 'git commit -m "café — migrate acme-prod-db"' "$PUB")")" "Acme project id"
expect_ask "unquoted heredoc blockquote line still flags" \
    "$(run_hook "$(bash_json "git commit -F - <<EOF
subject

> acme-prod-db
EOF" "$PUB")")" "Acme project id"

git -C "$PUB" reset -q
rm -f "$PUB/new.txt"
printf 'acme-prod-db\n' >>"$PUB/tracked.txt"
expect_ask "commit -a scans the unstaged tracked change" \
    "$(run_hook "$(bash_json 'git commit -am x' "$PUB")")" "Acme project id"
expect_silent "plain commit does not scan unstaged changes" \
    "$(run_hook "$(bash_json 'git commit -m x' "$PUB")")"
git -C "$PUB" checkout -q -- tracked.txt

# ── Exempt owners skip org patterns, keep the built-ins ──────────────────────
stage "$EXEMPT" "db: acme-prod-db"
expect_silent "exempt owner + org id → silent" "$(run_hook "$(bash_json 'git commit -m x' "$EXEMPT")")"
stage "$EXEMPT" "sa: deployer@proj-123.iam.gserviceaccount.com"
expect_ask "exempt owner still gets built-in patterns" \
    "$(run_hook "$(bash_json 'git commit -m x' "$EXEMPT")")" "GCP service-account email"

# ── Cache: a hit within the TTL skips the network ─────────────────────────────
stage "$PUB" "db: acme-prod-db"
before=$(grep -c '' "$CALLS")
rm -f "$VIS_DIR/octo__pub"   # the network would now say "unknown"
out=$(run_hook "$(bash_json 'git commit -m x' "$PUB")")
after=$(grep -c '' "$CALLS")
expect_ask "cached visibility is used" "$out" "octo/pub is a PUBLIC repository"
if [ "$before" = "$after" ]; then
    PASS=$((PASS + 1)); echo "PASS: cache hit makes no gh call"
else
    FAIL=$((FAIL + 1)); echo "FAIL: cache hit made $((after - before)) gh call(s)"
fi
echo public >"$VIS_DIR/octo__pub"
rv=$(PATH="$MOCK_BIN:$PATH" VIS_DIR="$VIS_DIR" CALLS="$CALLS" XDG_CACHE_HOME="$CACHE" bash "$RESOLVER" --repo octo/flaky)
if [ "$rv" = "unknown octo/flaky" ] && [ ! -f "$CACHE/claude-repo-visibility/octo__flaky" ]; then
    PASS=$((PASS + 1)); echo "PASS: unknown is reported and never cached"
else
    FAIL=$((FAIL + 1)); echo "FAIL: resolver gave '$rv' or cached an unknown"
fi

# ── gh pr / issue ─────────────────────────────────────────────────────────────
expect_ask "gh pr comment -R public + body id → ask" \
    "$(run_hook "$(bash_json 'gh pr comment 5 -R octo/pub --body "see acme-prod-db"' "$PORTFOLIO")")" "octo/pub"
expect_silent "gh pr comment -R private → silent" \
    "$(run_hook "$(bash_json 'gh pr comment 5 -R octo/priv --body "see acme-prod-db"' "$PORTFOLIO")")"
expect_ask "gh issue comment by URL resolves the destination" \
    "$(run_hook "$(bash_json 'gh issue comment https://github.com/octo/pub/issues/9 --body "acme-prod-db"' "$PORTFOLIO")")" "octo/pub"
printf 'Rolls out acme-prod-db\n' >"$ROOT/body.md"
expect_ask "gh pr create --body-file content is scanned" \
    "$(run_hook "$(bash_json "gh pr create --title t --body-file $ROOT/body.md" "$PUB")")" "Acme project id"

# ── GitHub MCP writes ─────────────────────────────────────────────────────────
expect_ask "MCP comment to public repo + id → ask" \
    "$(run_hook "$(mcp_json mcp__github__add_issue_comment octo pub 'see acme-prod-db' "$PORTFOLIO")")" "octo/pub"
expect_silent "MCP comment to private repo → silent" \
    "$(run_hook "$(mcp_json mcp__github__add_issue_comment octo priv 'see acme-prod-db' "$PORTFOLIO")")"
expect_silent "non-GitHub MCP tool is ignored" \
    "$(run_hook "$(mcp_json mcp__other__write octo pub 'see acme-prod-db' "$PORTFOLIO")")"

# ── Invalid patterns file ─────────────────────────────────────────────────────
BADP="$ROOT/badpatterns"
mkdir -p "$BADP/.claude"
printf '%s\n' 'Broken::[unclosed' >"$BADP/.claude/public-export.patterns"
expect_ask "invalid patterns line keeps the built-in shapes on" \
    "$(run_hook "$(bash_json 'gh pr comment 5 -R octo/pub --body "owner 123456789012 here"' "$BADP")")" "GCP project number"
expect_ask "a finding does not hide the invalid patterns file" \
    "$(run_hook "$(bash_json 'gh pr comment 5 -R octo/pub --body "owner 123456789012 here"' "$BADP")")" "invalid line"
out=$(run_hook "$(bash_json 'gh pr comment 5 -R octo/pub --body "all fine"' "$BADP")")
if jq -e '.systemMessage | test("invalid line")' <<<"$out" >/dev/null 2>&1; then
    PASS=$((PASS + 1)); echo "PASS: invalid patterns line is reported"
else
    FAIL=$((FAIL + 1)); echo "FAIL: invalid patterns line went unreported: $out"
fi

# ── Opt-out ───────────────────────────────────────────────────────────────────
stage "$PUB" "db: acme-prod-db"
out=$(printf '%s' "$(bash_json 'git commit -m x' "$PUB")" | CLAUDE_HOOKS_DISABLE_PUBLIC_LEAK_GATE=1 \
    PATH="$MOCK_BIN:$PATH" VIS_DIR="$VIS_DIR" CALLS="$CALLS" XDG_CACHE_HOME="$CACHE" bash "$HOOK" 2>/dev/null)
expect_silent "opt-out env disables the gate" "$out"

echo
echo "PASSED=$PASS FAILED=$FAIL"
[ "$FAIL" -eq 0 ]
