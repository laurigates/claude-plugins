#!/usr/bin/env bash
# Regression tests for nested-repo-worktree-note.sh (issue #2371).
#
# Pins: which folders get the note (a repository that holds two or more others,
# from its main checkout, a subfolder or a linked worktree), which Agent calls
# get the warning, and that every other case prints nothing and exits 0.
set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY \
    GIT_NAMESPACE GIT_PREFIX CLAUDE_HOOKS_DISABLE_NESTED_REPO_WORKTREE

HOOK="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/nested-repo-worktree-note.sh"
pass=0 fail=0
ok() { pass=$((pass + 1)); printf 'ok   - %s\n' "$1"; }
notok() { fail=$((fail + 1)); printf 'FAIL - %s\n' "$1"; }

work=$(mktemp -d) || { echo "mktemp failed" >&2; exit 1; }
if [ -z "$work" ] || [ ! -d "$work" ]; then echo "mktemp gave no directory" >&2; exit 1; fi
trap 'rm -rf "$work"' EXIT
work=$(cd -P -- "$work" && pwd -P) || exit 1

repo() {
    mkdir -p "$1"
    git -C "$1" init -q
    git -C "$1" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false \
        commit -q --allow-empty -m init
}
outer="$work/repos"
repo "$outer"
repo "$outer/acme/podio-mcp"
repo "$outer/acme/research"
repo "$outer/other/dust2"
repo "$outer/acme/research/node_modules/dep-pkg"
git -C "$outer" worktree add -q "$outer/.claude/worktrees/wt" -b wt
repo "$work/single"
repo "$work/one"; repo "$work/one/inner-repo"
repo "$work/two"; repo "$work/two/a-1"; repo "$work/two/b-2"
repo "$work/two/deps/c-3"; repo "$work/two/node_modules/d-4"; repo "$work/two/.cache/e-5"
mkdir -p "$work/plain/a" "$outer/acme/notes"
# A submodule's .git is a file, so it is not a separate checkout to protect.
repo "$work/subs"; mkdir -p "$work/subs/a-1" "$work/subs/b-2"
echo "gitdir: ../.git/modules/a" | tee "$work/subs/a-1/.git" > "$work/subs/b-2/.git"

start() { # $1 cwd
    out=$(jq -nc --arg c "$1" '{hook_event_name: "SessionStart", source: "startup", cwd: $c}' | bash "$HOOK"); rc=$?
}
agent() { # $1 cwd, $2 isolation, $3 prompt, [$4 tool]
    out=$(jq -nc --arg c "$1" --arg i "$2" --arg p "$3" --arg t "${4:-Agent}" \
        '{hook_event_name: "PreToolUse", tool_name: $t, cwd: $c, tool_input: {description: "d", prompt: $p, isolation: $i}}' \
        | bash "$HOOK"); rc=$?
}
says() { # $1 desc, $2 event, $3 needle
    local text
    text=$(jq -r --arg e "$2" 'select(.hookSpecificOutput.hookEventName == $e) | .hookSpecificOutput.additionalContext' <<<"$out" 2>/dev/null)
    if [ "$rc" -eq 0 ] && grep -qF -- "$3" <<<"$text"; then ok "$1"; else notok "$1 (rc=$rc, got: $out)"; fi
}
silent() { if [ "$rc" -eq 0 ] && [ -z "$out" ]; then ok "$1"; else notok "$1 (rc=$rc, got: $out)"; fi; }

start "$outer"; says "session in the outer repo gets the note" SessionStart "$outer is a git repository that also holds 3 separate ones"
says "the note names examples" SessionStart "acme/podio-mcp, acme/research, other/dust2"
start "$outer/acme/notes"; says "so does a session in a plain subfolder" SessionStart "holds 3 separate"
start "$outer/.claude/worktrees/wt"; says "a session in its worktree is told edits are refused" SessionStart "This session is in a worktree of $outer"
start "$outer/acme/podio-mcp"; silent "a session in an inner repo is silent"
start "$work/single"; silent "a repo without inner repos is silent"
start "$work/one"; silent "one inner repo is not a portfolio"
start "$work/two"; says "two inner repos are enough; dependency and dot folders do not count" SessionStart "holds 2 separate ones (a-1, b-2)."
start "$work/subs"; silent "submodules do not count"
start "$work/plain"; silent "a folder that is no repo is silent"
start "$work/missing"; silent "a missing cwd is silent"

agent "$outer" worktree "Fix the parser in podio-mcp and open a PR."
says "a prompt that names an inner repo warns" PreToolUse "names acme/podio-mcp"
says "the way out names that repo" PreToolUse "git -C '$outer/acme/podio-mcp' worktree add"
if grep -q 'permissionDecision' <<<"$out"; then notok "it never decides the call"; else ok "it never decides the call"; fi
agent "$outer/.claude/worktrees/wt" worktree "Edit ~/repos/acme/research/README.md"
says "a path to an inner repo warns, also from a worktree" PreToolUse "names acme/research"
agent "$outer" worktree "Sync podio-mcp with dust2."
says "two named repos are both listed" PreToolUse "names acme/podio-mcp, other/dust2"
agent "$outer" worktree "Fix podio-mcp" Task; says "the older tool name works" PreToolUse "names acme/podio-mcp"
agent "$outer" worktree "Do some research on caching."; silent "a plain word equal to a repo name is silent"
agent "$outer" worktree "Update docs/research/index.md"; silent "a plain name after another folder is silent"
agent "$outer" worktree "Clone git@github.com:acme/podio-mcp.git first"; says "a clone URL counts" PreToolUse "names acme/podio-mcp"
agent "$outer" worktree "Fix Podio-MCP"; says "case does not matter" PreToolUse "names acme/podio-mcp"
agent "$outer" worktree "Unlike podio-mcp-server, podio-mcp is ours"; says "a longer name earlier in the line does not hide a match" PreToolUse "names acme/podio-mcp"
out=$(jq -nc --arg c "$outer" '{hook_event_name: "PreToolUse", tool_name: "Agent", cwd: $c, tool_input: {description: "Fix podio-mcp", prompt: "Go.", isolation: "worktree"}}' | bash "$HOOK"); rc=$?
says "the description counts too" PreToolUse "names acme/podio-mcp"
agent "$outer" worktree "Work on podio-mcp-server, my-podio-mcp and podio-mcp.md."; silent "a longer name is not a match"
agent "$outer" "" "Fix podio-mcp"; silent "no isolation, no warning"
agent "$outer" worktree "Tidy the root README."; silent "a prompt about the outer repo is silent"
agent "$outer/acme/podio-mcp" worktree "Fix podio-mcp"; silent "a session in the inner repo itself is silent"
agent "$outer" worktree "Fix podio-mcp" Bash; silent "another tool is silent"

# Here-string: the hook exits before it reads stdin, and a pipe would then report
# the writer's SIGPIPE.
out=$(CLAUDE_HOOKS_DISABLE_NESTED_REPO_WORKTREE=1 bash "$HOOK" <<<"$(jq -nc --arg c "$outer" '{hook_event_name: "SessionStart", cwd: $c}')"); rc=$?
silent "the opt-out is honoured"
out=$(echo 'not json' | bash "$HOOK"); rc=$?; silent "unparseable input is silent"
out=$(jq -nc --arg c "$outer" '{hook_event_name: "SessionStart", cwd: $c}' | GIT_DIR="$work/single/.git" bash "$HOOK"); rc=$?
says "an inherited GIT_DIR does not redirect it" SessionStart "$outer is a git repository"
out=$(jq -nc --arg c "$outer" '{hook_event_name: "SessionStart", cwd: $c}' | CDPATH=".:$work" bash "$HOOK"); rc=$?
says "an exported CDPATH does not silence it" SessionStart "$outer is a git repository"

echo "Results: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
