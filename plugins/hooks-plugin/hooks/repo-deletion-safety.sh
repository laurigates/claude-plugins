#!/usr/bin/env bash
# shellcheck disable=SC1003,SC2088  # file-level: '\' is a literal backslash in
#   the quote scanner, and '~'/'~/'* match a literal leading tilde before it is
#   expanded by hand (see shell-scripting.md § Suppressing shellcheck findings)
# PreToolUse hook for the Bash tool — blocks `rm -rf` on a git repository whose
# history exists nowhere else.
#
# Problem it prevents: `rm -rf` on a checkout with no remote (or with a remote
# that has never been pushed to) destroys committed history, the working tree,
# every stash and every unpushed branch in one stroke. There is no reflog, no
# `git fsck --lost-found`, no PR and no coworker's clone to recover from — this
# is the one failure mode with a strictly empty recovery path, which is why it
# is a hard block rather than a nudge (source: `git-plugin:git-repo-delete-check`,
# "the failure mode of skipping it is silent permanent data loss, with no way
# to recover" — that skill is the deliberate, invoke-before-deleting half of
# this guard; the `~/.claude/rules/repo-deletion-safety.md` user rule it was
# promoted out of is now a pointer stub, dotfiles #353).
#
# Strategy:
#   1. Guard: opt-out env var, jq/git availability, tool_name == Bash.
#   2. Suppress remote-exec commands (ssh/scp/rsync/docker/podman/kubectl/
#      nerdctl) — they target a filesystem this hook cannot inspect (#1900).
#   3. Cheap regex pre-filter for an `rm -<flags>` invocation; bail when absent.
#   4. Authoritative parse: split the command into statements on *unquoted*
#      `&&`, `||`, `;`, `|` and newlines; per statement strip leading
#      `VAR=value` assignments plus sudo/command/env/nice, require the command
#      word to be exactly `rm`, and require at least one recursion flag
#      (-r/-R/-rf/-fr/--recursive). Safety blocks deliberately fire inside
#      compound commands and pipelines — only the context-budget read-blocks
#      were narrowed to whole-command scope (#2148). Statements are walked in
#      order, recording each literal assignment (`B=/abs/path`, `export B=…`,
#      no `$` or backtick in the value) so a later `rm -rf "$B"` operand is
#      substituted and checked like a literal one (#3801).
#   5. Per operand that resolves to a real directory, decide whether deleting it
#      destroys history: it must be a repo ROOT, i.e.
#      `git rev-parse --absolute-git-dir` equals "<dir>/.git" or "<dir>". That
#      one predicate excludes subdirectories, linked worktrees and submodules
#      (whose `.git` is a gitfile pointing into the parent). An operand that is
#      a *parent* of repos is scanned to depth 3, capped at 20 hits.
#   6. Tier 1 (exit 2): the repo has no remote (1a), or a remote that has never
#      been pushed to (1b). The message reports what the preflight FOUND
#      (commits / uncommitted / stashes / local branches, every probe CAPPED —
#      see FINDINGS_CAP) and points at `git-plugin:git-repo-delete-check` for the
#      remediation options; that skill is their single authority and the message
#      does not restate them (#2454). The one option it keeps verbatim is the tar
#      backup, because that command is what makes the block SELF-EXTINGUISHING:
#      writing the tarball (like pushing) changes the world state this hook
#      reads, so the retried `rm -rf` succeeds on the next attempt with no
#      override. That property is what keeps the same-session repeat-block rate
#      near zero.
#   7. Never-pushed tier (default on, `ask`): a remote-backed repo with a local
#      branch that was never pushed and holds commits no other ref carries
#      (Lauri's decision on #3992). Evidence that a branch WAS pushed is a
#      remote-tracking ref of its name, an upstream of its own name, or an
#      upstream whose tracking ref is gone; commits on such a branch do not
#      count, because after a squash merge they sit on no remote either and
#      asking about every merged branch would be pure tax. An ask is held until
#      all operands are checked, so it never masks a later operand's block.
#   8. Tier 2 (opt-in, `ask`): a remote-backed repo that still carries
#      uncommitted / unpushed / stashed work, where unpushed means a commit on
#      HEAD or any local branch that no remote-tracking ref reaches, so a branch
#      whose upstream is gone counts (#3801). Off by default — agents delete
#      dirty clones and worktrees constantly, so a default-on prompt for all of
#      it would be pure tax.
#
# Fails OPEN by design. Never blocked: unresolvable operands — a $VAR that is
# not assigned a literal earlier in the same command (inherited variables, a
# value holding $(...) or another $VAR, an assignment made in a subshell, a
# pipeline stage or after the rm, a `${VAR:-…}` operator), $(...), globs, `{}`
# from `find -exec` — symlinks (rm removes the link, not the
# target), non-directories, and — by default — anything under a temp directory
# (this repo's own fixtures create remote-less repos under mktemp -d and clean
# them up with `rm -rf`). Sibling deletion verbs (`git clean -xdff`, `trash`,
# `mv`, `rmdir`, `shred`, `find … -delete`) are out of scope. Scope tracking
# is not paren-aware, so a few subshell shapes over-block instead (a `$(` in
# the statement that closes a `( … )`, statements split inside `$( … )`). See
# hooks/README.md for the full enumerated gap list and those over-blocks.
#
# Opt out: CLAUDE_HOOKS_DISABLE_REPO_DELETION_SAFETY=1 — honored only when the
#   human operator has it in the *process* environment. An inline
#   `CLAUDE_HOOKS_DISABLE_REPO_DELETION_SAFETY=1 rm -rf …` prefix sets it for
#   the child command, never for this hook process, and the statement parser
#   strips leading `VAR=value` assignments so the bypass attempt is still
#   classified as an `rm`. Do not self-serve it.
# Tuning:
#   CLAUDE_REPO_BACKUP_DIR                 (default "$HOME/Backups") — where an
#       existing `<basename>-*.tar.*` clears the block, and the directory named
#       in the block message.
#   CLAUDE_HOOKS_REPO_DELETION_TMP_EXEMPT  (default 1) — 0 also guards repos
#       under /tmp, /private/tmp, /var/folders, /private/var/folders and
#       $TMPDIR (both as spelled and as `pwd -P` resolves it).
#   CLAUDE_HOOKS_REPO_DELETION_WARN_DIRTY  (default 0) — 1 enables the tier-2
#       `ask` on a remote-backed repo carrying uncommitted/unpushed/stashed work.
#       It does not affect the never-pushed ask, which is always on.
#
# Matches: Bash
# Exit codes: 0 = allow (or an `ask` envelope printed), 2 = block.
# Tier 1 blocks through the standard block() convention. The two `ask` tiers
# instead print a PreToolUse permissionDecision:"ask" JSON envelope and exit 0,
# so that path deliberately does not use the block() convention.

# Not `set -e`: git probes exit non-zero routinely (rev-parse on a non-repo,
# remote/for-each-ref on an unrelated dir) and every substitution below is
# individually guarded with `|| true` / `|| return 0`.
set -uo pipefail

# Block messages end with this plugin's version marker (#3532). Without the
# library the fallback prints the message alone, and the hook still blocks.
_lib="$(dirname "${BASH_SOURCE[0]}")/lib"
# shellcheck source=lib/hook-block.sh
# shellcheck disable=SC1091  # path resolves at runtime, relative to this hook
if [ -r "$_lib/hook-block.sh" ]; then . "$_lib/hook-block.sh"; else hook_block_msg() { printf '%s\n' "$1"; }; fi

# An inherited GIT_DIR would answer every probe for another repository.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY GIT_NAMESPACE

# Human-operator escape hatch. Only honored from the exported shell
# environment; see the header for why an inline prefix cannot reach it.
[ "${CLAUDE_HOOKS_DISABLE_REPO_DELETION_SAFETY:-}" = "1" ] && exit 0

# Degrade silently when a dependency is missing — never fail a user's command
# because the hook's toolchain is incomplete. The registration sets
# `"onFailure": "block"` (Claude Code 2.1.295+), so a crash here would block
# every Bash call; scripts/check-hook-fail-closed.sh runs these exits.
command -v jq >/dev/null 2>&1 || exit 0
command -v git >/dev/null 2>&1 || exit 0

INPUT=$(cat)

TOOL_NAME=$(printf '%s' "$INPUT" | jq -r '.tool_name // empty' 2>/dev/null || echo "")
[ "$TOOL_NAME" = "Bash" ] || exit 0

COMMAND=$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null || echo "")
[ -n "$COMMAND" ] || exit 0

# The directory the Bash command actually runs in — relative operands resolve
# against it, not against the hook process's own cwd (#1695).
HOOK_CWD=$(printf '%s' "$INPUT" | jq -r '.cwd // empty' 2>/dev/null || echo "")

# Remote-exec suppression (#1900): the deletion happens on another filesystem,
# where a coincidentally-named local path must not be consulted.
FIRST_TOKEN=$(printf '%s' "$COMMAND" | awk 'NF{print $1; exit}' 2>/dev/null || echo "")
case "$FIRST_TOKEN" in
    ssh|scp|rsync|docker|podman|kubectl|nerdctl) exit 0 ;;
esac

# Cheap pre-filter: an `rm` with at least one flag, optionally behind
# sudo/command or leading VAR=value assignments, at a statement boundary.
PREFILTER_RE='(^|[;&|(]|&&|\|\||[[:space:]])(sudo[[:space:]]+|command[[:space:]]+|[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*rm[[:space:]]+-'
grep -Eq "$PREFILTER_RE" <<<"$COMMAND" || exit 0

block() {
    hook_block_msg "$1" >&2
    exit 2
}

ask() {
    local reason="$1" json_reason
    json_reason=$(printf '%s' "$reason" | jq -Rs .)
    printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"ask","permissionDecisionReason":%s}}\n' "$json_reason"
    exit 0
}

BACKUP_DIR="${CLAUDE_REPO_BACKUP_DIR:-${HOME:-/tmp}/Backups}"
TMP_EXEMPT="${CLAUDE_HOOKS_REPO_DELETION_TMP_EXEMPT:-1}"
WARN_DIRTY="${CLAUDE_HOOKS_REPO_DELETION_WARN_DIRTY:-0}"
TMPROOT="${TMPDIR:-/tmp}"
TMPROOT="${TMPROOT%/}"
[ -n "$TMPROOT" ] || TMPROOT="/tmp"
# Operands are compared AFTER `pwd -P` resolves them, so $TMPDIR needs the same
# resolution or its prefix can never match: on macOS $TMPDIR is /var/folders/…
# and /var is a symlink to /private/var, so every real `mktemp -d` path resolves
# to /private/var/folders/… (#2465). Both spellings stay in the case below — the
# unresolved one still matches when the path holds no symlinks.
TMPROOT_REAL=$(cd "$TMPROOT" 2>/dev/null && pwd -P) || TMPROOT_REAL=""
[ -n "$TMPROOT_REAL" ] || TMPROOT_REAL="$TMPROOT"

# ── Command parsing ───────────────────────────────────────────────────────────

# Split $1 into statements on unquoted `;`, `&`, `|` runs and newlines.
# Quote- and backslash-aware so that a separator inside a quoted argument
# (`git commit -m "cleanup; rm -rf old"`) never manufactures a statement.
# Result lands in the global array STATEMENTS; SEPS[k] holds the separator run
# that followed STATEMENTS[k] ("" after the last), which the literal-assignment
# tracker reads to tell a sequential statement from a pipeline or `&` stage.
split_statements() {
    local s="$1" cur="" i=0 n c q="" sep
    n=${#s}
    STATEMENTS=()
    SEPS=()
    while [ "$i" -lt "$n" ]; do
        c="${s:$i:1}"
        if [ -n "$q" ]; then
            if [ "$c" = '\' ] && [ "$q" = '"' ]; then
                cur+="$c"
                i=$((i + 1))
                [ "$i" -lt "$n" ] && { cur+="${s:$i:1}"; i=$((i + 1)); }
                continue
            fi
            cur+="$c"
            [ "$c" = "$q" ] && q=""
            i=$((i + 1))
            continue
        fi
        case "$c" in
            "'"|'"')
                q="$c"; cur+="$c"; i=$((i + 1)) ;;
            '\')
                cur+="$c"; i=$((i + 1))
                [ "$i" -lt "$n" ] && { cur+="${s:$i:1}"; i=$((i + 1)); } ;;
            ';'|'&'|'|'|$'\n')
                STATEMENTS+=("$cur"); cur=""; sep=""
                while [ "$i" -lt "$n" ]; do
                    case "${s:$i:1}" in
                        ';'|'&'|'|'|$'\n') sep+="${s:$i:1}"; i=$((i + 1)) ;;
                        *) break ;;
                    esac
                done
                SEPS+=("$sep") ;;
            *)
                cur+="$c"; i=$((i + 1)) ;;
        esac
    done
    STATEMENTS+=("$cur")
    SEPS+=("")
}

# Split one statement into shell words, honoring quotes and backslashes and
# stripping the quote characters. Result lands in the global array TOKENS.
tokenize() {
    local s="$1" cur="" i=0 n c q="" started=0
    n=${#s}
    TOKENS=()
    while [ "$i" -lt "$n" ]; do
        c="${s:$i:1}"
        if [ -n "$q" ]; then
            if [ "$c" = '\' ] && [ "$q" = '"' ]; then
                i=$((i + 1))
                [ "$i" -lt "$n" ] && { cur+="${s:$i:1}"; i=$((i + 1)); }
                continue
            fi
            if [ "$c" = "$q" ]; then q=""; else cur+="$c"; fi
            i=$((i + 1))
            continue
        fi
        case "$c" in
            "'"|'"')
                q="$c"; started=1; i=$((i + 1)) ;;
            '\')
                i=$((i + 1))
                [ "$i" -lt "$n" ] && { cur+="${s:$i:1}"; started=1; i=$((i + 1)); } ;;
            ' '|$'\t')
                [ "$started" -eq 1 ] && { TOKENS+=("$cur"); cur=""; started=0; }
                i=$((i + 1)) ;;
            *)
                cur+="$c"; started=1; i=$((i + 1)) ;;
        esac
    done
    [ "$started" -eq 1 ] && TOKENS+=("$cur")
    return 0
}

# ── Literal variable assignments (#3801) ──────────────────────────────────────
#
# `B=/abs/path; …; rm -rf "$B"` names its target in the command text itself, so
# the hook substitutes it instead of failing open. Only a value with no `$` and
# no backtick counts as literal. The record is append-only: the newest entry for
# a name wins, and an entry with VAR_SET=0 (a non-literal assignment, `unset`,
# `read`, …) hides every older literal one, so the operand fails open again.
# Parallel indexed arrays, not an associative one: macOS /bin/bash is 3.2.
VAR_NAMES=()
VAR_VALUES=()
VAR_SET=()
SCOPE_MARKS=()

record_var() { # $1 name, $2 value, $3 1 = literal | 0 = unknown
    VAR_NAMES+=("$1"); VAR_VALUES+=("$2"); VAR_SET+=("$3")
}

is_identifier() {
    case "$1" in ''|[0-9]*|*[!A-Za-z0-9_]*) return 1 ;; esac
    return 0
}

# Record one `NAME=value` / `NAME+=value` word. An append is never literal.
record_assignment() { # $1 word
    local name="${1%%=*}" value="${1#*=}"
    case "$name" in
        *+) name="${name%+}"; is_identifier "$name" && record_var "$name" "" 0; return 0 ;;
    esac
    is_identifier "$name" || return 0
    case "$value" in
        *'$'*|*'`'*) record_var "$name" "" 0 ;;
        *) record_var "$name" "$value" 1 ;;
    esac
}

# Set LOOKUP to the literal value bound to $1, or return 1.
lookup_var() { # $1 name
    local i=${#VAR_NAMES[@]}
    while [ "$i" -gt 0 ]; do
        i=$((i - 1))
        if [ "${VAR_NAMES[$i]}" = "$1" ]; then
            [ "${VAR_SET[$i]}" = "1" ] || return 1
            LOOKUP="${VAR_VALUES[$i]}"
            return 0
        fi
    done
    return 1
}

# A `(` subshell scope: assignments made inside it vanish when it closes.
open_scope() { SCOPE_MARKS+=("${#VAR_NAMES[@]}"); }
close_scope() {
    local n=${#SCOPE_MARKS[@]} mark
    [ "$n" -gt 0 ] || return 0
    mark="${SCOPE_MARKS[$((n - 1))]}"
    SCOPE_MARKS=(${SCOPE_MARKS[@]+"${SCOPE_MARKS[@]:0:$((n - 1))}"})
    VAR_NAMES=(${VAR_NAMES[@]+"${VAR_NAMES[@]:0:$mark}"})
    VAR_VALUES=(${VAR_VALUES[@]+"${VAR_VALUES[@]:0:$mark}"})
    VAR_SET=(${VAR_SET[@]+"${VAR_SET[@]:0:$mark}"})
}

# True when separator run $1 sequences statements in the current shell (`;`,
# `&&`, `||`, newline). A `|` or lone `&` puts the neighbour in a subshell,
# where an assignment never reaches the next statement.
is_seq_sep() { # $1 separator run
    local s="${1//$'\n'/}"
    s="${s//;/}"
    case "$s" in ''|'&&'|'||') return 0 ;; esac
    return 1
}

# Substitute every `$NAME` / `${NAME}` in $1 that has a literal binding. On any
# other `$` form, or an unbound name, return 1 with EXPANDED set to $1
# unchanged, so check_path still sees the `$` and fails open. Quote removal ran
# before this, so a single-quoted `'$B'` is substituted too (accepted: it can
# only add a block on a repo the command itself named).
expand_vars() { # $1 operand
    local s="$1" out="" i=0 n c rest name skip
    case "$s" in *'$'*) ;; *) EXPANDED="$s"; return 0 ;; esac
    n=${#s}
    while [ "$i" -lt "$n" ]; do
        c="${s:$i:1}"
        if [ "$c" != '$' ]; then out+="$c"; i=$((i + 1)); continue; fi
        rest="${s:$((i + 1))}"
        case "$rest" in
            '{'*)
                name="${rest#\{}"; name="${name%%\}*}"
                is_identifier "$name" || { EXPANDED="$1"; return 1; }
                case "$rest" in "{$name}"*) ;; *) EXPANDED="$1"; return 1 ;; esac
                skip=$((${#name} + 3)) ;;
            [A-Za-z_]*)
                name="${rest%%[!A-Za-z0-9_]*}"
                skip=$((${#name} + 1)) ;;
            *) EXPANDED="$1"; return 1 ;;
        esac
        lookup_var "$name" || { EXPANDED="$1"; return 1; }
        out+="$LOOKUP"
        i=$((i + skip))
    done
    EXPANDED="$out"
    return 0
}

# ── Repo classification ───────────────────────────────────────────────────────

# True only when deleting $1 destroys git history. `--absolute-git-dir` equals
# "$dir/.git" for a normal repo root and "$dir" for a bare repo (or for the
# .git directory itself); it is something else entirely — …/.git/worktrees/N,
# …/.git/modules/N, or the PARENT repo's .git — in every case where deleting
# $dir destroys nothing. Preferred over `[ -d "$1/.git" ]` for exactly that
# reason.
is_repo_root() {
    local d="$1" gd
    gd=$(git -C "$d" rev-parse --absolute-git-dir 2>/dev/null) || return 1
    [ -n "$gd" ] || return 1
    [ "$gd" = "$d/.git" ] || [ "$gd" = "$d" ]
}

# Read tagged lines and print each local branch of a repo as "never NAME" or
# "pushed NAME". Tags: "remote R" and "ref REFNAME" (refs/remotes) come first,
# then "merge branch.NAME.merge REF", then "head REFNAME [UPSTREAM]".
#
# `branch.NAME.merge` is read from the config as well as %(upstream), because a
# single-branch clone's refspec maps only one branch: there a `push -u` leaves
# neither a tracking ref nor an %(upstream), only the config entry.
# shellcheck disable=SC2016  # awk program
BRANCH_STATE_AWK='
    $1 == "remote" { remotes[++nr] = $2; next }
    $1 == "ref"    { refs[$2] = 1; next }
    $1 == "merge"  { n = $2; sub(/^branch\./, "", n); sub(/\.merge$/, "", n); merge[n] = $3; next }
    $1 == "head" {
        n = $2; sub(/^refs\/heads\//, "", n)
        state = "never"
        # Its own name on the remote: only a push (or a checkout of a remote
        # branch) sets that. Another name proves nothing: a branch cut from
        # origin/main or origin/parent tracks that without being pushed.
        if (n in merge && merge[n] == $2) state = "pushed"
        for (i = 1; i <= nr; i++) if (("refs/remotes/" remotes[i] "/" n) in refs) state = "live"
        print state, n
    }'

# Echo "never_pushed|N|NAMES" when repo root $1 has local branches that were
# never pushed and hold commits which are on no remote-tracking ref and on no
# branch that was pushed and has no tracking ref any more (merged and pruned).
# A branch whose tracking ref is live excludes nothing itself: --remotes covers
# what was pushed, and an unpushed merge into main is on no remote either.
# Linked worktrees need no case here: their branches live in the main clone,
# and is_repo_root() already passes the worktree folder.
never_pushed() {
    local d="$1" states never not_refs sources count names
    states=$({
        git -C "$d" remote | sed 's/^/remote /'
        git -C "$d" for-each-ref --format='ref %(refname)' refs/remotes
        git -C "$d" config --get-regexp '^branch\..*\.merge$' | sed 's/^/merge /'
        git -C "$d" for-each-ref --format='head %(refname)' refs/heads
    } 2>/dev/null | awk "$BRANCH_STATE_AWK" 2>/dev/null) || return 0
    never=$(sed -n 's/^never /refs\/heads\//p' <<<"$states")
    [ -n "$never" ] || return 0
    not_refs=$(sed -n 's/^pushed /^refs\/heads\//p' <<<"$states")
    # One walk for the count and the names: each line is the branch through
    # which that commit was reached.
    sources=$(git -C "$d" log --no-show-signature --format=%S --max-count="$FINDINGS_CAP" \
        --stdin --not --remotes 2>/dev/null <<<"$never
$not_refs") || return 0
    [ -n "$sources" ] || return 0
    count=$(grep -c . <<<"$sources")
    names=$(awk '!seen[$0]++ {
        if (++n > 5) { out = out ", …"; exit }
        sub(/^refs\/heads\//, ""); out = out (n > 1 ? ", " : "") $0
    } END { print out }' <<<"$sources")
    echo "never_pushed|$(capped "$count")|$names"
}

# Echo a verdict token for repo root $1, or nothing when deletion is safe:
#   (empty)              — history lives elsewhere, or a backup tarball exists
#   no_remote            — tier 1a: no remote at all; this is the only copy
#   remote_never_pushed  — tier 1b: a remote is configured but nothing reached it
#   never_pushed|N|NAMES — remote-backed, but N commits are only on branches
#                          that were never pushed
#   dirty|U|P|S|B        — tier 2 (opt-in): remote-backed but work is unsaved
classify() {
    local d="$1" base u p s b
    base=$(basename "$d")

    # ESCAPE — a dated backup tarball for this repo already exists. This is what
    # makes the block message's tar command self-extinguishing.
    ls "$BACKUP_DIR/$base"-*.tar.* >/dev/null 2>&1 && return 0

    # TIER 1a — no remote at all.
    [ -z "$(git -C "$d" remote 2>/dev/null || true)" ] && { echo "no_remote"; return 0; }

    # TIER 1b — a remote is configured but nothing was ever pushed to it.
    [ -z "$(git -C "$d" for-each-ref --count=1 refs/remotes 2>/dev/null || true)" ] &&
        { echo "remote_never_pushed"; return 0; }

    # TIER 2 — opt-in, and checked before the never-pushed tier because its
    # unpushed count covers those commits and its message says more.
    # Unpushed commits are counted on HEAD and every local branch against every
    # remote-tracking ref, not `@{u}..HEAD`: that read only the current branch,
    # so commits on a branch whose upstream was deleted and pruned
    # (`[origin/x: gone]`, the #3801 shape with origin/main still tracked) were
    # counted nowhere. Capped like the tier-1 probes.
    [ "$WARN_DIRTY" = "1" ] || { never_pushed "$d"; return 0; }
    u=$(git -C "$d" status --porcelain 2>/dev/null | wc -l | tr -d '[:space:]')
    p=$(git -C "$d" rev-list --count --max-count="$FINDINGS_CAP" HEAD --branches --not --remotes 2>/dev/null || true)
    s=$(git -C "$d" stash list 2>/dev/null | wc -l | tr -d '[:space:]')
    b=$(git -C "$d" branch -vv 2>/dev/null | grep -vc '\[' || true)
    case "$u" in ''|*[!0-9]*) u=0 ;; esac
    case "$p" in ''|*[!0-9]*) p=0 ;; esac
    case "$s" in ''|*[!0-9]*) s=0 ;; esac
    case "$b" in ''|*[!0-9]*) b=0 ;; esac
    if [ "$u" -gt 0 ] || [ "$p" -gt 0 ] || [ "$s" -gt 0 ] || [ "$b" -gt 0 ]; then
        echo "dirty|$u|$p|$s|$b"
    fi
    return 0
}

# Every finding probe is CAPPED. emit_block runs on the blocking path, and a
# timeout there loses the decided block: before Claude Code 2.1.295 a timed-out
# hook was non-blocking, so an unbounded `rev-list --all --count` over a large
# object graph would turn the hard block into a deletion. With the
# registration's `"onFailure": "block"` a timeout (15 seconds) blocks instead,
# without the findings. Each
# probe below stops at FINDINGS_CAP, so the cost is bounded by the cap rather
# than by repo size, and a capped value is rendered as "<cap>+".
FINDINGS_CAP=500

# Echo a bounded count for a capped probe: the raw number, or "<cap>+" at the cap.
capped() { # $1 raw
    local n="$1"
    case "$n" in ''|*[!0-9]*) echo 0; return 0 ;; esac
    if [ "$n" -ge "$FINDINGS_CAP" ]; then echo "${FINDINGS_CAP}+"; else echo "$n"; fi
}

emit_block() {
    local abs="$1" verdict="$2" base cause
    local commits dirty stashes branches headline empty_note=""
    base=$(basename "$abs")
    case "$verdict" in
        no_remote) cause="no remote configured" ;;
        # No refs/remotes: never pushed, or pushed and the tracking refs pruned.
        remote_never_pushed) cause="a remote but no remote-tracking refs" ;;
        *) cause="no off-machine copy of its history" ;;
    esac

    # Findings, not a procedure (#2454). The remediation OPTIONS are the source
    # skill's to define; restating them here made two copies of one procedure
    # that nothing kept in sync. What this message owns is (a) what the preflight
    # actually found in THIS repo and (b) the one command that makes the block
    # self-extinguishing. Everything else is a pointer.
    #
    # `--max-count` caps the object-graph walk; `--count` caps the ref scan;
    # `head` closes the pipe on the working-tree scan, which SIGPIPEs git.
    commits=$(git -C "$abs" rev-list --all --count --max-count="$FINDINGS_CAP" 2>/dev/null || echo 0)
    dirty=$(git -C "$abs" status --porcelain 2>/dev/null | head -n "$FINDINGS_CAP" | wc -l | tr -d '[:space:]')
    stashes=$(git -C "$abs" stash list --max-count="$FINDINGS_CAP" 2>/dev/null | wc -l | tr -d '[:space:]')
    branches=$(git -C "$abs" for-each-ref --count="$FINDINGS_CAP" --format='.' refs/heads 2>/dev/null | wc -l | tr -d '[:space:]')
    case "$commits" in ''|*[!0-9]*) commits=0 ;; esac
    case "$dirty" in ''|*[!0-9]*) dirty=0 ;; esac
    case "$stashes" in ''|*[!0-9]*) stashes=0 ;; esac
    case "$branches" in ''|*[!0-9]*) branches=0 ;; esac

    # A repo with no commits has no history to be the only copy OF, so the
    # headline adapts rather than contradicting an all-zero findings block.
    if [ "$commits" -gt 0 ]; then
        headline="This checkout is the ONLY copy of its history — \`rm -rf\` here is permanent and unrecoverable."
    else
        headline="This checkout has no commits yet, so nothing in it is recoverable from git — \`rm -rf\` here is permanent."
    fi
    if [ "$commits" -eq 0 ] && [ "$dirty" -eq 0 ] && [ "$stashes" -eq 0 ] && [ "$branches" -eq 0 ]; then
        empty_note="
The preflight found nothing at all. The block still stands because this hook only
sees what git tracks — confirm with the user before deleting."
    fi

    block "BLOCKED: '$abs' is a git repository with $cause.
$headline

Preflight found ($cause), none of it reachable from anywhere else:
  commits (git rev-list --all --count):         $(capped "$commits")
  uncommitted changes (git status --porcelain): $(capped "$dirty")
  stashes (git stash list):                     $(capped "$stashes")
  local branches (git for-each-ref refs/heads): $(capped "$branches")$empty_note

In-band escape — tar to a labelled backup, then re-run the delete (this block
clears itself as soon as that tarball exists):
  mkdir -p '$BACKUP_DIR' && tar -czf '$BACKUP_DIR/$base-\$(date -I).tar.gz' '$abs'

Invoke \`git-plugin:git-repo-delete-check\` before choosing anything else — that
skill is the single authority on the remediation options and when each applies,
so this message deliberately does not restate them.
Do not self-serve CLAUDE_HOOKS_DISABLE_REPO_DELETION_SAFETY — it is honored only from the operator's shell environment."
}

# Hold an ask until every operand is checked: printing it at once would exit
# before a later operand's hard block.
ASK_REASON=""
defer_ask() { ASK_REASON+="${ASK_REASON:+

}$1"; }

ask_never_pushed() {
    local abs="$1" rest="${2#never_pushed|}"
    defer_ask "'$abs' has local branches with no sign of a push, and deleting it destroys their commits — they are on no remote-tracking ref:
  commits:  ${rest%%|*}
  branches: ${rest#*|}

Approve if that work is disposable. Pushing the branches keeps it and clears this prompt:
  git -C '$abs' push -u <remote> <branch>
To keep it without pushing, see \`git-plugin:git-repo-delete-check\`."
}

ask_dirty() {
    local abs="$1" verdict="$2" rest u p s b
    rest="${verdict#dirty|}"
    u="${rest%%|*}"; rest="${rest#*|}"
    p="${rest%%|*}"; rest="${rest#*|}"
    s="${rest%%|*}"; b="${rest##*|}"
    defer_ask "'$abs' is a git repository backed by a remote, so its pushed history survives this deletion — but local-only work would not:
  uncommitted changes (git status --porcelain): $u
  unpushed commits (git log --branches --not --remotes):  $p
  stashes (git stash list):                     $s
  branches with no upstream (git branch -vv):   $b

Approve if that work is genuinely disposable. To preserve it first:
  git -C '$abs' status --porcelain && git -C '$abs' push --all origin
Silence this class of prompt with CLAUDE_HOOKS_REPO_DELETION_WARN_DIRTY=0 (it is already off by default)."
}

decide() {
    local d="$1" verdict
    verdict=$(classify "$d")
    case "$verdict" in
        "") return 0 ;;
        never_pushed\|*) ask_never_pushed "$d" "$verdict" ;;
        dirty\|*) ask_dirty "$d" "$verdict" ;;
        *) emit_block "$d" "$verdict" ;;
    esac
}

# ── Operand inspection ────────────────────────────────────────────────────────

check_path() {
    local p="$1" target abs gd root

    # Flags and the `--` separator are not paths.
    case "$p" in --|-*) return 0 ;; esac

    # Unresolvable operands — $VAR, $(…), `…`, and `{}` from find -exec. The
    # hook cannot know the target, so it fails open rather than guessing. A
    # $VAR with a literal binding earlier in the command was already
    # substituted by expand_vars, so any `$` left here is unresolved.
    case "$p" in *'$'*|*'`'*) return 0 ;; esac

    # Globs. Without dotglob, `*` does not match `.git`, so `rm -rf repo/*`
    # leaves history intact; and expanding an arbitrary glob inside a 5s hook is
    # unbounded. `{}` from `find -exec` lands here too.
    case "$p" in *'*'*|*'?'*|*'['*|*'{'*) return 0 ;; esac

    # Leading ~ only — a mid-path tilde is literal.
    case "$p" in
        '~') p="${HOME:-}" ;;
        '~/'*) p="${HOME:-}${p#\~}" ;;
    esac
    [ -n "$p" ] || return 0

    # Relative operands resolve against the cwd the Bash command runs in.
    target="$p"
    case "$target" in
        /*) ;;
        *) [ -n "$HOOK_CWD" ] && target="${HOOK_CWD%/}/$target" ;;
    esac

    # A symlink: `rm -rf link` removes the link, not the repo it points at.
    [ -L "${target%/}" ] && return 0

    # Not a directory (or missing) → nothing to destroy.
    abs=$(cd "$target" 2>/dev/null && pwd -P) || return 0
    [ -n "$abs" ] || return 0

    if [ "$TMP_EXEMPT" = "1" ]; then
        case "$abs" in
            /tmp/*|/private/tmp/*|/var/folders/*|/private/var/folders/*) return 0 ;;
            "$TMPROOT"/*|"$TMPROOT_REAL"/*) return 0 ;;
        esac
    fi

    # (a) the operand is itself a repo root (or a bare repo / a .git dir).
    if is_repo_root "$abs"; then
        decide "$abs"
        return 0
    fi

    # (b) the operand is a PARENT holding repos — bounded scan so a
    # `rm -rf ~/repos` over a large tree stays well inside the hook timeout. A
    # timeout (15 seconds) blocks under `"onFailure": "block"` (Claude Code
    # 2.1.295+) and passes on older clients.
    while IFS= read -r gd; do
        [ -n "$gd" ] || continue
        root=$(dirname "$gd")
        is_repo_root "$root" || continue
        decide "$root"
    done < <(find "$abs" -maxdepth 3 -type d -name .git 2>/dev/null | head -20)

    return 0
}

# ── Main ──────────────────────────────────────────────────────────────────────

STATEMENTS=()
SEPS=()
TOKENS=()
split_statements "$COMMAND"

# Track the literal assignments a statement makes (#3801). A statement made only
# of `NAME=value` words assigns in the current shell, unless a pipe or `&` on
# either side puts it in a subshell; `export NAME=value` assigns too. Commands
# that set or clear a name some other way (`unset`, `read`, `for`, …) hide its
# literal value. A leading `VAR=value` before a command word is NOT recorded:
# it is scoped to that command, and `$VAR` in the same statement expands first.
track_assignments() { # $1 statement index
    local k="$1" t w prev=""
    [ "$k" -gt 0 ] && prev="${SEPS[$((k - 1))]}"
    for t in "${TOKENS[@]}"; do
        case "$t" in [A-Za-z_]*=*) ;; *) w="$t"; break ;; esac
    done
    if [ -z "${w:-}" ]; then
        is_seq_sep "$prev" && is_seq_sep "${SEPS[$k]}" || return 0
        for t in "${TOKENS[@]}"; do record_assignment "$t"; done
        return 0
    fi
    case "${TOKENS[0]}" in
        export)
            for t in "${TOKENS[@]:1}"; do
                case "$t" in
                    -*) ;;
                    *=*) record_assignment "$t" ;;
                esac
            done ;;
        unset|read|for|select|mapfile|readarray|getopts|printf|declare|typeset|local|readonly)
            for t in "${TOKENS[@]:1}"; do
                t="${t%%=*}"; t="${t%+}"
                is_identifier "$t" && record_var "$t" "" 0
            done ;;
    esac
    return 0
}

# Classify the tokenized statement in TOKENS and check each operand of a
# recursive `rm`, after substituting literal variable bindings into it.
check_rm_statement() {
    local idx=0 j has_recursive=0 rest op

    # Strip leading `VAR=value` assignments and command wrappers so an inline
    # bypass attempt is still classified as the `rm` it is.
    while [ "$idx" -lt "${#TOKENS[@]}" ]; do
        case "${TOKENS[$idx]}" in
            [A-Za-z_]*=*|sudo|command|env|nice) idx=$((idx + 1)) ;;
            *) break ;;
        esac
    done
    [ "$idx" -lt "${#TOKENS[@]}" ] || return 0

    # The statement's command word must be exactly `rm` — this is what makes a
    # quoted occurrence (`git commit -m "rm -rf old"`) inert.
    [ "${TOKENS[$idx]}" = "rm" ] || return 0

    # At least one recursion flag. `rm -f file` can never destroy a directory.
    j=$((idx + 1))
    while [ "$j" -lt "${#TOKENS[@]}" ]; do
        case "${TOKENS[$j]}" in
            --recursive) has_recursive=1 ;;
            --*) ;;
            -*[rR]*)
                rest="${TOKENS[$j]#-}"
                case "$rest" in
                    *[!a-zA-Z]*) ;;
                    *) has_recursive=1 ;;
                esac ;;
        esac
        j=$((j + 1))
    done
    [ "$has_recursive" -eq 1 ] || return 0

    j=$((idx + 1))
    while [ "$j" -lt "${#TOKENS[@]}" ]; do
        op="${TOKENS[$j]}"
        expand_vars "$op" && op="$EXPANDED"
        check_path "$op"
        j=$((j + 1))
    done
    return 0
}

k=-1
for stmt in ${STATEMENTS[@]+"${STATEMENTS[@]}"}; do
    k=$((k + 1))
    # Trim leading whitespace and subshell parens; each `(` opens a scope whose
    # assignments are dropped when its `)` closes.
    while :; do
        case "$stmt" in
            [[:space:]]*) stmt="${stmt#?}" ;;
            '('*) stmt="${stmt#?}"; open_scope ;;
            *) break ;;
        esac
    done
    # Trailing `)` close scopes, unless the statement opens a `(` of its own —
    # then the `)` closes that (`$(…)`, `<(…)`) and no scope is left.
    closes=0
    case "$stmt" in
        *'('*) ;;
        *)
            tail_s="$stmt"
            while :; do
                case "$tail_s" in
                    *')') tail_s="${tail_s%)}"; closes=$((closes + 1)) ;;
                    *[[:space:]]) tail_s="${tail_s%?}" ;;
                    *) break ;;
                esac
            done ;;
    esac
    case "$stmt" in *')') stmt="${stmt%)}" ;; esac
    if [ -z "$stmt" ]; then
        while [ "$closes" -gt 0 ]; do close_scope; closes=$((closes - 1)); done
        continue
    fi

    tokenize "$stmt"
    if [ "${#TOKENS[@]}" -gt 0 ]; then
        track_assignments "$k"
        check_rm_statement
    fi
    while [ "$closes" -gt 0 ]; do close_scope; closes=$((closes - 1)); done
done

[ -z "$ASK_REASON" ] || ask "$ASK_REASON"
exit 0
