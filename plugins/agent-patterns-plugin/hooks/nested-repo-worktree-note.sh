#!/usr/bin/env bash
# Warns when a worktree would isolate the wrong repository (issue #2371).
#
# In a folder that is a git repository and also holds other repositories (a
# portfolio checkout), a worktree is made from the outer repository. The inner
# ones are absent from it, and Claude Code refuses Edit, Write and git on them
# for the whole isolated session, also in a worktree of the inner repository
# (measured on 2.1.358). The refusal comes only after the work has started.
#
# Two events, one script:
#   SessionStart       a short note, in a folder of this shape only
#   PreToolUse Agent   `isolation: "worktree"` and a prompt that names an inner
#                      repository. The target is read from prose, so this can
#                      miss or misfire; it is advice and never blocks.
#
# Silent (exit 0, no output) everywhere else: no jq or git, not a repository,
# fewer than two inner repositories. Submodules do not count: their .git is a file.
# Opt out: CLAUDE_HOOKS_DISABLE_NESTED_REPO_WORKTREE=1

# No -e: every probe below may fail and then means "nothing to say".
set -uo pipefail

[ "${CLAUDE_HOOKS_DISABLE_NESTED_REPO_WORKTREE:-}" = "1" ] && exit 0
command -v jq >/dev/null 2>&1 || exit 0
command -v git >/dev/null 2>&1 || exit 0
# An inherited GIT_DIR would answer for another repository (#1745).
# An exported CDPATH makes `cd` print the folder into the captured path.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY CDPATH

INPUT=$(cat)
EVENT=$(jq -r '.hook_event_name // empty' <<<"$INPUT" 2>/dev/null) || exit 0
CWD=$(jq -r '.cwd // empty' <<<"$INPUT" 2>/dev/null) || exit 0
[ -n "$CWD" ] && [ -d "$CWD" ] || exit 0

PROMPT=""
case "$EVENT" in
    SessionStart) ;;
    PreToolUse)
        PROMPT=$(jq -r 'select(.tool_name == "Agent" or .tool_name == "Task")
            | .tool_input | select(.isolation == "worktree")
            | "\(.description // "")\n\(.prompt // "")"' <<<"$INPUT" 2>/dev/null) || exit 0
        [ -n "$PROMPT" ] || exit 0 ;;
    *) exit 0 ;;
esac

# The outer repository's main checkout. A linked worktree does not hold the
# inner repositories, so the search always starts from the main one.
git_dir=$(cd "$CWD" && cd "$(git rev-parse --git-dir 2>/dev/null || echo /nonexistent)" 2>/dev/null && pwd -P) || exit 0
common_dir=$(cd "$CWD" && cd "$(git rev-parse --git-common-dir 2>/dev/null || echo /nonexistent)" 2>/dev/null && pwd -P) || exit 0
case "$common_dir" in */.git) outer="${common_dir%/.git}" ;; *) exit 0 ;; esac

# Inner repositories as paths relative to the outer one, at most 3 levels down
# (<org>/<repo>/.git). Dependency and dot folders hold checkouts nobody edits.
inner=$(cd "$outer" 2>/dev/null && find . -maxdepth 3 \
    \( -name node_modules -o -name vendor -o -name deps -o -path ./.git \
        -o \( -name '.?*' ! -name .git \) \) -prune -o \
    -type d -name .git -prune -print 2>/dev/null | sed 's|^\./||; s|/\.git$||' | sort)
count=$(grep -c . <<<"$inner" || true)
[ "$count" -ge 2 ] || exit 0

emit() {
    jq -n --arg e "$EVENT" --arg t "$1" \
        '{hookSpecificOutput: {hookEventName: $e, additionalContext: $t}}'
    exit 0
}

if [ "$EVENT" = "SessionStart" ]; then
    some=$(head -n 3 <<<"$inner" | paste -sd, - | sed 's/,/, /g')
    [ "$count" -le 3 ] || some="$some, …"
    if [ "$git_dir" != "$common_dir" ]; then
        emit "This session is in a worktree of $outer, which also holds $count separate git repositories ($some). They are not in this worktree, and Claude Code refuses edits and git commands on them from here. For work on one of them, leave this worktree first (ExitWorktree), or ask the user to start a session in that repository."
    fi
    emit "$outer is a git repository that also holds $count separate ones ($some). EnterWorktree and an agent with isolation: \"worktree\" make a worktree of $outer, where the inner repositories are missing and edits to them are refused. For work on an inner repository, use a worktree of that repository (git -C <repo> worktree add .claude/worktrees/<name>) without either."
fi

# Which inner repositories does the prompt name? Case does not matter, as on
# GitHub. A name that cannot be a plain word (it has a dash, underscore, dot or
# digit) counts on its own. A plain one ("research", "docs") counts only after
# its parent folder, as in acme/research.
named=$({ printf '%s\n' "$inner"; printf '\001\n%s\n' "$PROMPT"; } | awk -v outer="${outer##*/}" '
    !body && $0 == "\001" { body = 1; next }
    !body {
        path[++n] = $0; full = tolower(outer "/" $0)
        name[n] = full; sub(/.*\//, "", name[n])
        parent[n] = substr(full, 1, length(full) - length(name[n]))
        sub(/\/$/, "", parent[n]); sub(/.*\//, "", parent[n])
        next
    }
    {
        line = tolower($0)
        for (i = 1; i <= n; i++) {
            if (i in seen) continue
            want = (name[i] ~ /[-_.0-9]/ ? name[i] : parent[i] "/" name[i])
            from = 1
            while ((at = index(substr(line, from), want)) > 0) {
                at += from - 1
                before = (at > 1 ? substr(line, at - 1, 1) : "")
                after = substr(line, at + length(want))
                sub(/^\.git/, "", after)
                if (before !~ /[a-z0-9_.-]/ && after !~ /^[a-z0-9_-]/ && after !~ /^\.[a-z0-9]/) { seen[i] = 1; break }
                from = at + length(want)
            }
        }
    }
    END { for (i = 1; i <= n; i++) if (i in seen && ++shown <= 3) print path[i] }' 2>/dev/null)
[ -n "$named" ] || exit 0
first=${named%%$'\n'*}
named=$(paste -sd, - <<<"$named" | sed 's/,/, /g')

emit "This agent gets a worktree of $outer, but its prompt names $named, which is a separate repository inside it. That repository is missing from the worktree, and the agent's edits and git commands on it will be refused. If the agent has to change it, stop the agent and start it again without isolation, in a worktree of that repository: git -C '$outer/$first' worktree add .claude/worktrees/<name>. Ignore this if the prompt only mentions the repository. Details: agent-patterns-plugin:parallel-agent-dispatch, nested-repo worktree isolation."
