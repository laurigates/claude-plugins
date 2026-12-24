#!/usr/bin/env bash
# Regression tests for repo-deletion-safety.sh
#
# Run: bash plugins/hooks-plugin/hooks/test-repo-deletion-safety.sh
# Exit 0 = all tests pass, Exit 1 = failures
#
# Covers:
#   - Tier 1a (no remote) and 1b (remote configured, never pushed) → exit 2
#   - Flag forms (-rf / -fr / -r -f / --recursive) and prefix stripping
#     (sudo / command / env / leading VAR=value), including the decisive
#     anti-self-serve case: an inline
#     CLAUDE_HOOKS_DISABLE_REPO_DELETION_SAFETY=1 prefix is NOT honored
#   - Safety blocks fire inside compound commands (not narrowed like the
#     context-budget read-blocks of #2148)
#   - The false-positive set that matters more than the positives: a path
#     INSIDE a repo, linked worktrees, symlinks, non-repos, globs,
#     unresolvable $VAR / $(…) / {} operands, remote-exec (#1900), and the
#     command text appearing inside a quoted string
#   - Literal variable assignments earlier in the same command (#3801):
#     `B=/abs/path; … rm -rf "$B"` is substituted and checked, on a fixture
#     whose branch commits sit on no remote-tracking ref (the incident shape);
#     every non-literal or out-of-scope `$` operand still fails open
#   - The never-pushed tier (default-on `ask`, #3992): a branch that was never
#     pushed and holds commits no other ref carries asks; merged, gone-upstream
#     and pushed branches and linked worktrees stay silent; an ask never masks a
#     later operand's block
#   - Tier 2 (opt-in `ask` on a remote-backed but dirty repo), default-off
#   - The block message's post-#2454 shape: preflight findings (REAL counts, not
#     a fixed template) + the single in-band tar escape + a pointer to
#     git-plugin:git-repo-delete-check, with ABSENCE assertions so the skill's
#     option list cannot be re-inlined here, and a commit-less repo whose
#     headline must not claim to be the only copy of a history that has no
#     commits
#   - The self-extinguishing backup escape — including the round trip that runs
#     the message's own tar command and re-runs the hook, so "the blocked user
#     can act on the message alone" is exercised rather than asserted by literal
#   - Silent degradation when git is unavailable or the tool is not Bash
#   - The macOS symlink-resolved temp path (#2465): operands are resolved with
#     `pwd -P`, so /var/folders/… (where /var is a symlink to /private/var)
#     arrives as /private/var/folders/… and must still be exempt
set -uo pipefail

# Neutralize any inherited git context before building sandbox repos (issue
# #1745). Under pre-commit, GIT_DIR/GIT_INDEX_FILE point at the real repo and
# override `git -C`, so the sandbox `init`/`config` below would flip the shared
# .git/config to core.bare=true and write a test identity into it.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY \
  GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

HOOK="$(cd "$(dirname "$0")" && pwd)/repo-deletion-safety.sh"
PASS=0
FAIL=0

WORK=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
NOGIT_BIN=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
SIM=""
trap 'rm -rf "$WORK" "$NOGIT_BIN" ${SIM:+"$SIM"}' EXIT
# Canonicalise: the hook resolves operands with `pwd -P`, so on macOS (mktemp
# returns /var/folders/…, a symlink to /private/var/folders/…) the "names the
# blocked path" assertion built from the unresolved root never matched (#2949).
# Resolved only after the empty/missing guard, so `cd` can never fall back to
# the real checkout.
if [ -z "$WORK" ] || [ ! -d "$WORK" ]; then echo "mktemp -d returned no directory" >&2; exit 1; fi
WORK=$(cd -P -- "$WORK" && pwd -P) || { echo "cannot resolve $WORK" >&2; exit 1; }

mkdir -p "$WORK/home" "$WORK/backups" "$WORK/plain"

# The fixture tree lives under mktemp -d, which the hook exempts by DEFAULT.
# Turning the exemption off is what makes every positive assertion below real
# rather than a silent false pass.
HOOK_ENV=(
    HOME="$WORK/home"
    CLAUDE_REPO_BACKUP_DIR="$WORK/backups"
    CLAUDE_HOOKS_REPO_DELETION_TMP_EXEMPT=0
)

new_repo() { # $1 dir
    git -C "$1" init -q
    git -C "$1" config commit.gpgsign false
    git -C "$1" config user.email "test@test.com"
    git -C "$1" config user.name "Test"
    git -C "$1" commit --allow-empty -m "initial" -q
    git -C "$1" branch -M main >/dev/null 2>&1 || true
}

# ── Fixtures ──────────────────────────────────────────────────────────────────
# lonely: a repo with NO remote — the headline case.
mkdir -p "$WORK/lonely"; new_repo "$WORK/lonely"
echo "# readme" > "$WORK/lonely/README.md"
git -C "$WORK/lonely" add README.md
git -C "$WORK/lonely" commit -q -m "docs: readme"

# backed: a repo with a real bare origin and pushed refs. The `wt/` and
# `node_modules/` fixtures live inside it, so they are gitignored (committed
# BEFORE the push) to keep the tier-2 "clean tree" assertion honest.
mkdir -p "$WORK/backed"; new_repo "$WORK/backed"
printf 'wt/\nnode_modules/\ndirty.txt\n' > "$WORK/backed/.gitignore"
git -C "$WORK/backed" add .gitignore
git -C "$WORK/backed" commit -q -m "chore: ignore fixture dirs"
git init -q --bare "$WORK/origin.git"
git -C "$WORK/backed" remote add origin "$WORK/origin.git"
git -C "$WORK/backed" push -q -u origin main
git -C "$WORK/backed" fetch -q origin
git -C "$WORK/backed" worktree add --detach "$WORK/backed/wt" -q >/dev/null 2>&1
mkdir -p "$WORK/backed/node_modules"

# added-never-pushed: tier 1b — a remote is configured but nothing reached it.
mkdir -p "$WORK/added-never-pushed"; new_repo "$WORK/added-never-pushed"
git -C "$WORK/added-never-pushed" remote add origin "$WORK/never-created.git"

# bare.git: a remote-less bare repo is also the only copy of its history.
git init -q --bare "$WORK/bare.git"

# parent/inner: a remote-less repo one level below a plain directory.
mkdir -p "$WORK/parent/inner"; new_repo "$WORK/parent/inner"

# no-commits: `git init` and nothing else — the shape whose findings report is
# all zeros, so the block message must not claim to be the only copy of a
# history that does not exist (#2454).
mkdir -p "$WORK/no-commits"
git -C "$WORK/no-commits" init -q
git -C "$WORK/no-commits" config commit.gpgsign false
git -C "$WORK/no-commits" config user.email "test@test.com"
git -C "$WORK/no-commits" config user.name "Test"

# link: a symlink to a remote-less repo.
ln -s "$WORK/lonely" "$WORK/link"

# pruned: the #3801 incident shape. An `origin` remote is configured, and the
# local branches hold commits that are on no remote-tracking ref: their remote
# branches were deleted (as on squash-merge) and a pruning fetch dropped the
# tracking refs. Built with real pushes, deletes and a prune, so the hook sees
# the same refs/remotes state the incident checkout had.
mkdir -p "$WORK/pruned"; new_repo "$WORK/pruned"
git init -q --bare "$WORK/pruned-origin.git"
git -C "$WORK/pruned" remote add origin "$WORK/pruned-origin.git"
for br in feat/a feat/b; do
    git -C "$WORK/pruned" switch -q -c "$br" main
    git -C "$WORK/pruned" commit -q --allow-empty -m "work on $br"
    git -C "$WORK/pruned" push -q origin "$br"
    git --git-dir="$WORK/pruned-origin.git" branch -q -D "$br"
done
git -C "$WORK/pruned" switch -q main
git -C "$WORK/pruned" fetch -q --prune origin
PRUNED_UNPUSHED=$(git -C "$WORK/pruned" log --oneline --branches --not --remotes | wc -l | tr -d '[:space:]')
PRUNED_TRACKING=$(git -C "$WORK/pruned" for-each-ref refs/remotes | wc -l | tr -d '[:space:]')
if [ "$PRUNED_UNPUSHED" -lt 2 ] || [ "$PRUNED_TRACKING" -ne 0 ]; then
    echo "FATAL: pruned fixture has $PRUNED_UNPUSHED unpushed commits and $PRUNED_TRACKING tracking refs (want >=2 and 0)" >&2
    exit 1
fi

# A PATH containing jq but NOT git, for the degradation assertion.
ln -s "$(command -v jq)" "$NOGIT_BIN/jq"
ln -s "$(command -v cat)" "$NOGIT_BIN/cat"

# ── Helpers ───────────────────────────────────────────────────────────────────
make_json() { # $1 command, $2 cwd
    jq -nc --arg cmd "$1" --arg cwd "${2:-$WORK}" --arg sid "test-$RANDOM-$RANDOM" \
        '{tool_name:"Bash",tool_input:{command:$cmd},cwd:$cwd,session_id:$sid}'
}

assert_exit() { # $1 desc, $2 want-exit, $3 json, [extra VAR=val ...]
    local d="$1" want="$2" json="$3"
    shift 3
    local got=0
    # Here-string, not a pipe: the hook may exit before reading stdin (missing
    # git, non-Bash tool), and a pipe would then hand the writer SIGPIPE and
    # report 141 as if the hook had failed.
    env "${HOOK_ENV[@]}" "$@" bash "$HOOK" >/dev/null 2>&1 <<<"$json" || got=$?
    if [ "$got" -eq "$want" ]; then
        printf "  PASS: %s\n" "$d"; PASS=$((PASS + 1))
    else
        printf "  FAIL: %s (expected exit %d, got %d)\n" "$d" "$want" "$got"; FAIL=$((FAIL + 1))
    fi
}

assert_decision() { # $1 desc, $2 want-decision, $3 json, [extra VAR=val ...]
    local d="$1" want="$2" json="$3"
    shift 3
    local out got
    out=$(env "${HOOK_ENV[@]}" "$@" bash "$HOOK" 2>/dev/null <<<"$json")
    if [ -z "$out" ]; then
        got=none
    else
        got=$(printf '%s' "$out" | jq -r '.hookSpecificOutput.permissionDecision // "none"' 2>/dev/null || echo parse_error)
    fi
    if [ "$got" = "$want" ]; then
        printf "  PASS: %s\n" "$d"; PASS=$((PASS + 1))
    else
        printf "  FAIL: %s (expected %s, got %s)\n" "$d" "$want" "$got"; FAIL=$((FAIL + 1))
    fi
}

assert_stderr_contains() { # $1 desc, $2 needle, $3 json
    local d="$1" needle="$2" json="$3"
    local err
    err=$(env "${HOOK_ENV[@]}" bash "$HOOK" 2>&1 >/dev/null <<<"$json" || true)
    case "$err" in
        *"$needle"*) printf "  PASS: %s\n" "$d"; PASS=$((PASS + 1)) ;;
        *) printf "  FAIL: %s (stderr missing %s)\n" "$d" "$needle"; FAIL=$((FAIL + 1)) ;;
    esac
}

# The ABSENCE half of the #2454 shed. Without it "the message no longer restates
# the skill's option list" is an unenforced claim: a later edit could re-inline
# the push option or a numbered list and every positive assertion above would
# still pass.
assert_stderr_lacks() { # $1 desc, $2 needle, $3 json
    local d="$1" needle="$2" json="$3"
    local err
    err=$(env "${HOOK_ENV[@]}" bash "$HOOK" 2>&1 >/dev/null <<<"$json" || true)
    case "$err" in
        *"$needle"*) printf "  FAIL: %s (stderr still carries %s)\n" "$d" "$needle"; FAIL=$((FAIL + 1)) ;;
        *) printf "  PASS: %s\n" "$d"; PASS=$((PASS + 1)) ;;
    esac
}

# The temp-dir exemption is a `case` inside check_path(). Extract it verbatim
# and evaluate it against literal paths: on Linux `/private/var/folders/…`
# cannot be created, so this is the only way to actually EXERCISE that prefix
# rather than grep for its text — the syntactic-guard lesson of #1417.
EXEMPT_CASE=$(awk '/case "\$abs" in/{f=1} f{print} f && /esac/{exit}' "$HOOK")
case "$EXEMPT_CASE" in
    *esac*) ;;
    *) echo "FATAL: could not extract the temp-dir exemption case from $HOOK" >&2; exit 1 ;;
esac

path_is_exempt() { # $1 resolved path, $2 TMPROOT, $3 TMPROOT_REAL
    # shellcheck disable=SC2034  # all three are read by the eval'd case below
    local abs="$1" TMPROOT="$2" TMPROOT_REAL="$3"
    eval "$EXEMPT_CASE"
    return 1
}

assert_exempt() { # $1 desc, $2 want (yes|no), $3 path, $4 TMPROOT, $5 TMPROOT_REAL
    local d="$1" want="$2"
    shift 2
    local got=no
    path_is_exempt "$@" && got=yes
    if [ "$got" = "$want" ]; then
        printf "  PASS: %s\n" "$d"; PASS=$((PASS + 1))
    else
        printf "  FAIL: %s (expected exempt=%s, got %s)\n" "$d" "$want" "$got"; FAIL=$((FAIL + 1))
    fi
}

echo "=== repo-deletion-safety hook tests ==="

# ── Tier 1a: remote-less repo → block ─────────────────────────────────────────
echo ""
echo "tier 1a — remote-less repo (block, exit 2):"
assert_exit "rm -rf on a remote-less repo blocks" 2 "$(make_json "rm -rf $WORK/lonely")"
assert_exit "trailing slash is normalised" 2 "$(make_json "rm -rf $WORK/lonely/")"
assert_exit "relative operand resolves against hook cwd" 2 "$(make_json "rm -rf lonely" "$WORK")"
assert_exit "the .git dir of a remote-less repo blocks" 2 "$(make_json "rm -rf $WORK/lonely/.git")"
assert_exit "remote-less bare repo blocks" 2 "$(make_json "rm -rf $WORK/bare.git")"

# ── Flag forms ────────────────────────────────────────────────────────────────
echo ""
echo "recursion flag forms (block, exit 2):"
assert_exit "rm -fr blocks" 2 "$(make_json "rm -fr $WORK/lonely")"
assert_exit "rm -r -f blocks" 2 "$(make_json "rm -r -f $WORK/lonely")"
assert_exit "rm -R blocks" 2 "$(make_json "rm -R $WORK/lonely")"
assert_exit "rm --recursive --force blocks" 2 "$(make_json "rm --recursive --force $WORK/lonely")"
assert_exit "rm -rf -- <path> blocks (-- separator)" 2 "$(make_json "rm -rf -- $WORK/lonely")"

# ── Prefix stripping ──────────────────────────────────────────────────────────
echo ""
echo "command prefixes are stripped (block, exit 2):"
assert_exit "sudo rm -rf blocks" 2 "$(make_json "sudo rm -rf $WORK/lonely")"
assert_exit "command rm -rf blocks" 2 "$(make_json "command rm -rf $WORK/lonely")"
assert_exit "env rm -rf blocks" 2 "$(make_json "env rm -rf $WORK/lonely")"
assert_exit "inline opt-out prefix is NOT honored" 2 \
    "$(make_json "CLAUDE_HOOKS_DISABLE_REPO_DELETION_SAFETY=1 rm -rf $WORK/lonely")"

# ── Compound commands ─────────────────────────────────────────────────────────
echo ""
echo "safety blocks fire inside compound commands (block, exit 2):"
assert_exit "cd /tmp && rm -rf <repo> blocks" 2 "$(make_json "cd /tmp && rm -rf $WORK/lonely")"
assert_exit "make clean && rm -rf <repo> blocks" 2 "$(make_json "make clean && rm -rf $WORK/lonely")"
assert_exit "; separated statement blocks" 2 "$(make_json "ls -1; rm -rf $WORK/lonely")"
assert_exit "|| separated statement blocks" 2 "$(make_json "test -d x || rm -rf $WORK/lonely")"
assert_exit "newline separated statement blocks" 2 "$(make_json "ls -1
rm -rf $WORK/lonely")"
assert_exit "subshell statement blocks" 2 "$(make_json "(cd /tmp && rm -rf $WORK/lonely)")"

# ── Tier 1b and the parent scan ───────────────────────────────────────────────
echo ""
echo "tier 1b + parent scan (block, exit 2):"
assert_exit "remote added but never pushed blocks" 2 "$(make_json "rm -rf $WORK/added-never-pushed")"
# No refs/remotes also fits a repo that was pushed and then had its tracking refs
# pruned, so the message must not claim the remote was never pushed to.
assert_stderr_contains "tier 1b names the missing remote-tracking refs" "no remote-tracking refs" "$(make_json "rm -rf $WORK/added-never-pushed")"
assert_stderr_lacks "tier 1b does not claim the remote was never pushed to" "never been pushed" "$(make_json "rm -rf $WORK/added-never-pushed")"
assert_exit "parent dir holding a remote-less repo blocks" 2 "$(make_json "rm -rf $WORK/parent")"
assert_exit "multi-operand: second operand still fires" 2 "$(make_json "rm -rf $WORK/plain $WORK/lonely")"

# ── Block message content ─────────────────────────────────────────────────────
# Shape after #2454: findings + the ONE in-band escape + a pointer to the skill
# that owns the option list. The absence assertions are the regression gate —
# re-inlining any of the skill's other options is exactly the drift this shed
# removed, and it must fail here rather than go unnoticed.
echo ""
echo "block message reports findings and points at the skill (not a second copy of it):"
assert_stderr_contains "names the blocked path" "$WORK/lonely" "$(make_json "rm -rf $WORK/lonely")"
assert_stderr_contains "reports the preflight findings" "git rev-list --all --count" "$(make_json "rm -rf $WORK/lonely")"
assert_stderr_contains "counts the repo's local branches" "git for-each-ref refs/heads" "$(make_json "rm -rf $WORK/lonely")"
assert_stderr_contains "keeps the tar escape verbatim" "$WORK/backups/lonely-" "$(make_json "rm -rf $WORK/lonely")"
assert_stderr_contains "names the skill as the option-list authority" "git-repo-delete-check" "$(make_json "rm -rf $WORK/lonely")"
assert_stderr_contains "warns against self-serving the opt-out" "Do not self-serve" "$(make_json "rm -rf $WORK/lonely")"
assert_stderr_lacks "does not restate the skill's push option" "push -u origin --all" "$(make_json "rm -rf $WORK/lonely")"
assert_stderr_lacks "does not re-enumerate a numbered option list" "  2. " "$(make_json "rm -rf $WORK/lonely")"
assert_stderr_lacks "does not restate the skill's delete-with-no-backup option" "handling-blocked-hooks.md" "$(make_json "rm -rf $WORK/lonely")"

# The findings are REAL counts, not a fixed template. Without this the four rows
# could all print 0 and every assertion above would still pass. Parsed by field
# rather than by literal spacing so a column re-align is not a spurious failure.
assert_finding() { # $1 desc, $2 row-label, $3 want, $4 json
    local d="$1" label="$2" want="$3" json="$4"
    local err got
    err=$(env "${HOOK_ENV[@]}" bash "$HOOK" 2>&1 >/dev/null <<<"$json" || true)
    got=$(printf '%s\n' "$err" | awk -v l="$label" '$0 ~ l {print $NF; exit}')
    if [ "$got" = "$want" ]; then
        printf "  PASS: %s\n" "$d"; PASS=$((PASS + 1))
    else
        printf "  FAIL: %s (expected %s, got '%s')\n" "$d" "$want" "$got"; FAIL=$((FAIL + 1))
    fi
}
assert_finding "reports the repo's real commit count" "rev-list --all --count" 2 \
    "$(make_json "rm -rf $WORK/lonely")"
assert_finding "reports the repo's real branch count" "for-each-ref refs/heads" 1 \
    "$(make_json "rm -rf $WORK/lonely")"

# ── Block message on a commit-less repo (#2454 problem 6) ─────────────────────
# A findings block of all zeros beside "the ONLY copy of its history" argues
# against its own block. The headline must adapt instead.
echo ""
echo "block message on a repo with no commits does not contradict itself:"
assert_exit "a commit-less remote-less repo still blocks" 2 "$(make_json "rm -rf $WORK/no-commits")"
assert_stderr_lacks "drops the ONLY-copy-of-its-history claim" "ONLY copy of its history" \
    "$(make_json "rm -rf $WORK/no-commits")"
assert_stderr_contains "says the repo has no commits yet" "no commits yet" \
    "$(make_json "rm -rf $WORK/no-commits")"
assert_stderr_contains "explains why an empty findings report still blocks" "found nothing at all" \
    "$(make_json "rm -rf $WORK/no-commits")"
# Guard integrity: the populated repo must NOT take the empty-repo branch, or the
# two assertions above would hold against a hook that always says "no commits".
assert_stderr_contains "a populated repo keeps the ONLY-copy headline" "ONLY copy of its history" \
    "$(make_json "rm -rf $WORK/lonely")"
assert_stderr_lacks "a populated repo omits the found-nothing note" "found nothing at all" \
    "$(make_json "rm -rf $WORK/lonely")"

# ── Findings probes stay bounded (#2454 problem 7) ────────────────────────────
# emit_block runs on the BLOCKING path, and this hook fails OPEN on timeout — an
# unbounded probe would convert an already-decided hard block into a deletion.
# Measured on a 200,000-commit graph: `git rev-list --all --count` takes 1281 ms
# (26% of the 5000 ms PreToolUse budget, from one probe, scaling with repo size)
# against 21 ms with --max-count=500.
#
# No behavioural assertion can see this: a fixture repo is small, so a capped and
# an uncapped probe print the same number. The bound is therefore pinned
# STRUCTURALLY, over emit_block's body only — classify()'s tier-2 probes sit on
# the opt-in, non-blocking `ask` path and are deliberately not covered.
echo ""
echo "every findings probe on the blocking path is bounded:"
EMIT_BLOCK_BODY=$(awk '/^emit_block\(\) \{/{f=1} f{print} f && /^\}/{exit}' "$HOOK")
case "$EMIT_BLOCK_BODY" in
    *"block \"BLOCKED:"*) ;;
    *) echo "FATAL: could not extract emit_block() from $HOOK" >&2; exit 1 ;;
esac

assert_bounded() { # $1 desc, $2 probe substring, $3 required bound substring
    local d="$1" probe="$2" bound="$3" line
    # Only real invocations: `git -C "$abs" …`. The rendered message quotes the
    # same command names as row labels, and matching those would let a stripped
    # flag hide behind its own documentation.
    # shellcheck disable=SC2016  # the literal text `"$abs"` is the match target
    line=$(printf '%s\n' "$EMIT_BLOCK_BODY" | grep -F 'git -C "$abs"' | grep -F -- "$probe" | head -1)
    if [ -z "$line" ]; then
        printf "  FAIL: %s (emit_block no longer runs '%s')\n" "$d" "$probe"; FAIL=$((FAIL + 1))
        return 0
    fi
    case "$line" in
        *"$bound"*) printf "  PASS: %s\n" "$d"; PASS=$((PASS + 1)) ;;
        *) printf "  FAIL: %s (unbounded: %s)\n" "$d" "$line"; FAIL=$((FAIL + 1)) ;;
    esac
}

assert_bounded "the object-graph walk is capped" "rev-list --all --count" "--max-count="
assert_bounded "the refs/heads scan is capped" "for-each-ref" "--count="
assert_bounded "the stash reflog read is capped" "stash list" "--max-count="
assert_bounded "the working-tree scan is capped" "status --porcelain" "| head -"

# ── False positives: the half that matters ────────────────────────────────────
echo ""
echo "false positives (allow, exit 0):"
assert_exit "repo with a pushed remote is not blocked" 0 "$(make_json "rm -rf $WORK/backed")"
assert_exit "a path INSIDE a repo is not blocked" 0 "$(make_json "rm -rf $WORK/backed/node_modules")"
assert_exit "a linked worktree is not blocked" 0 "$(make_json "rm -rf $WORK/backed/wt")"
assert_exit "the .git of a remote-backed repo is not blocked" 0 "$(make_json "rm -rf $WORK/backed/.git")"
assert_exit "a plain non-repo directory is not blocked" 0 "$(make_json "rm -rf $WORK/plain")"
assert_exit "a missing path is not blocked" 0 "$(make_json "rm -rf $WORK/does-not-exist")"
assert_exit "a symlink to a repo is not blocked" 0 "$(make_json "rm -rf $WORK/link")"
assert_exit "rm -f (no recursion) is not blocked" 0 "$(make_json "rm -f $WORK/lonely/README.md")"
assert_exit "rm without flags is not blocked" 0 "$(make_json "rm $WORK/lonely/README.md")"
assert_exit "a glob operand is skipped" 0 "$(make_json "rm -rf $WORK/lonely/*")"
# shellcheck disable=SC2016  # literal $SOME_VAR is the point of the assertion
assert_exit "an unexpanded \$VAR operand fails open" 0 "$(make_json 'rm -rf "$SOME_VAR"')"
# shellcheck disable=SC2016
assert_exit "a \$(…) operand fails open" 0 "$(make_json 'rm -rf $(mktemp -d)')"
assert_exit "find -exec {} fails open" 0 "$(make_json 'find . -name build -exec rm -rf {} \;')"
assert_exit "ssh remote-exec is suppressed" 0 "$(make_json "ssh host 'rm -rf $WORK/lonely'")"
assert_exit "docker remote-exec is suppressed" 0 "$(make_json "docker exec c rm -rf $WORK/lonely")"
assert_exit "quoted occurrence in echo does not fire" 0 "$(make_json "echo \"rm -rf $WORK/lonely\"")"
assert_exit "quoted occurrence in a commit message does not fire" 0 \
    "$(make_json "git commit -m \"rm -rf the old repo\"")"
assert_exit "a separator inside a quoted string does not split" 0 \
    "$(make_json "git commit -m \"cleanup; rm -rf $WORK/lonely\"")"
assert_exit "temp-dir exemption (default on) allows a remote-less repo" 0 \
    "$(make_json "rm -rf $WORK/lonely")" CLAUDE_HOOKS_REPO_DELETION_TMP_EXEMPT=1

# ── Literal variable assignments in the same command (#3801) ──────────────────
# An operand that references a variable assigned EARLIER in the same command to
# a literal path is substituted and checked like a literal operand. Every other
# `$` operand stays fail-open. The literal-operand control comes first: without
# it, a block below could not be told apart from a fixture that blocks for some
# unrelated reason.
echo ""
echo "variables assigned to a literal earlier in the same command (#3801):"
P="$WORK/pruned"
assert_exit "control: the literal operand on the pruned repo blocks" 2 "$(make_json "rm -rf $P")"
assert_exit "B=<literal>; rm -rf \"\$B\" blocks" 2 "$(make_json "B=$P; rm -rf \"\$B\"")"
assert_exit "the verbatim #3801 incident command blocks" 2 "$(make_json "B=$P; git -C \$B status --porcelain | wc -l; git -C \$B log --oneline --branches --not --remotes | wc -l; git -C \$B stash list | wc -l; rm -rf \"\$B\" && echo \"removed old copy\"")"
assert_exit "\${B} brace form blocks" 2 "$(make_json "B=$P; rm -rf \"\${B}\"")"
assert_exit "unquoted \$B blocks" 2 "$(make_json "B=$P && rm -rf \$B")"
assert_exit "a path built on the variable blocks" 2 "$(make_json "B=$WORK; rm -rf \"\$B/pruned\"")"
assert_exit "two variables in one operand block" 2 "$(make_json "D=$WORK; N=pruned; rm -rf \"\$D/\$N\"")"
assert_exit "a double-quoted literal value blocks" 2 "$(make_json "B=\"$P\"; rm -rf \"\$B\"")"
assert_exit "export B=<literal> blocks" 2 "$(make_json "export B=$P; rm -rf \"\$B\"")"
assert_exit "newline-separated assignment blocks" 2 "$(make_json "B=$P
rm -rf \"\$B\"")"
assert_exit "the last literal assignment wins" 2 "$(make_json "B=$WORK/plain; B=$P; rm -rf \"\$B\"")"
assert_exit "the remote-less repo blocks through a variable too" 2 "$(make_json "B=$WORK/lonely; rm -rf \"\$B\"")"
assert_stderr_contains "the block names the resolved path" "'$P' is a git repository" \
    "$(make_json "B=$P; rm -rf \"\$B\"")"

# The substituted path goes through the NORMAL check, which is not a blanket
# block: a remote-backed repo and a plain directory still pass.
assert_exit "a variable naming a pushed repo is allowed" 0 "$(make_json "B=$WORK/backed; rm -rf \"\$B\"")"
assert_exit "a variable naming a plain directory is allowed" 0 "$(make_json "B=$WORK/plain; rm -rf \"\$B\"")"
assert_exit "temp-dir exemption still applies to a substituted path" 0 \
    "$(make_json "B=$P; rm -rf \"\$B\"")" CLAUDE_HOOKS_REPO_DELETION_TMP_EXEMPT=1

# Everything that is not a literal assignment earlier in the same command keeps
# failing open.
# shellcheck disable=SC2016  # literal $(…) / $VAR text is the point of these
assert_exit "B=\$(mktemp -d); rm -rf \"\$B\" fails open" 0 "$(make_json 'B=$(mktemp -d); rm -rf "$B"')"
assert_exit "a value holding \$OTHER fails open" 0 "$(make_json "B=\$OTHER/pruned; rm -rf \"\$B\"")"
assert_exit "a later non-literal reassignment fails open" 0 "$(make_json "B=$P; B=\$(pwd); rm -rf \"\$B\"")"
assert_exit "unset after the assignment fails open" 0 "$(make_json "B=$P; unset B; rm -rf \"\$B\"")"
assert_exit "a prefix assignment (B=x rm …) fails open" 0 "$(make_json "B=$P rm -rf \"\$B\"")"
assert_exit "an assignment AFTER the rm fails open" 0 "$(make_json "rm -rf \"\$B\"; B=$P")"
assert_exit "an assignment inside a subshell fails open" 0 "$(make_json "(B=$P); rm -rf \"\$B\"")"
assert_exit "an assignment in a pipeline stage fails open" 0 "$(make_json "B=$P | cat; rm -rf \"\$B\"")"
assert_exit "an unassigned variable fails open" 0 "$(make_json "B=$P; rm -rf \"\$C\"")"
assert_exit "a parameter-expansion operator fails open" 0 "$(make_json "B=$P; rm -rf \"\${B:-/nowhere}\"")"
# shellcheck disable=SC2016
assert_exit "an inherited \$TMPDIR operand fails open" 0 "$(make_json 'rm -rf "$TMPDIR/scratch"')"

# ── macOS symlink-resolved temp paths (#2465) ─────────────────────────────────
# Operands reach the exemption already resolved by `pwd -P`. On macOS /var is a
# symlink to /private/var, so a real `mktemp -d` under $TMPDIR arrives as
# /private/var/folders/… — matching NONE of the unresolved prefixes. The
# exemption then never fired for the actual macOS temp path.
echo ""
echo "temp-dir prefixes, evaluated against symlink-resolved paths (#2465):"
assert_exempt "resolved macOS temp path (/private/var/folders/…) is exempt" yes \
    "/private/var/folders/qz/9k1_/T/lonely" "/tmp" "/tmp"
assert_exempt "unresolved /var/folders/… stays exempt" yes \
    "/var/folders/qz/9k1_/T/lonely" "/tmp" "/tmp"
assert_exempt "resolved /private/tmp stays exempt" yes "/private/tmp/lonely" "/tmp" "/tmp"
assert_exempt "plain /tmp stays exempt" yes "/tmp/lonely" "/tmp" "/tmp"
assert_exempt "a symlink-resolved \$TMPDIR outside /var/folders is exempt" yes \
    "/private/scratch/T/lonely" "/scratch/T" "/private/scratch/T"
assert_exempt "an ordinary checkout is NOT exempt" no \
    "/Users/dev/repos/lonely" "/var/folders/qz/9k1_/T" "/private/var/folders/qz/9k1_/T"

# End-to-end: a tree shaped like macOS's (`var` → `private/var`) with $TMPDIR
# pointing through the symlink. The base must sit OUTSIDE every hardcoded temp
# prefix, or /tmp/* would exempt the fixture on Linux and the assertion would
# pass for the wrong reason.
for sim_cand in "${HOME:-}" "$(cd "$(dirname "$HOOK")/../../.." && pwd -P)"; do
    if [ -z "$sim_cand" ] || [ ! -d "$sim_cand" ] || [ ! -w "$sim_cand" ]; then continue; fi
    sim_real=$(cd "$sim_cand" 2>/dev/null && pwd -P) || continue
    case "$sim_real" in /tmp|/tmp/*|/private/tmp/*|/var/folders/*|/private/var/folders/*) continue ;; esac
    SIM=$(mktemp -d "$sim_real/.repo-del-sim-XXXXXX" 2>/dev/null) || SIM=""
    [ -n "$SIM" ] && break
done

if [ -n "$SIM" ]; then
    mkdir -p "$SIM/private/var/folders/qz/T/lonely"
    ln -s "private/var" "$SIM/var"
    new_repo "$SIM/private/var/folders/qz/T/lonely"
    assert_exit "repo under a symlinked \$TMPDIR is exempt (macOS shape)" 0 \
        "$(make_json "rm -rf $SIM/var/folders/qz/T/lonely")" \
        CLAUDE_HOOKS_REPO_DELETION_TMP_EXEMPT=1 TMPDIR="$SIM/var/folders/qz/T"
    assert_exit "the same repo still blocks with the exemption off" 2 \
        "$(make_json "rm -rf $SIM/var/folders/qz/T/lonely")" TMPDIR="$SIM/var/folders/qz/T"
else
    printf "  SKIP: no writable non-temp base for the symlinked-\$TMPDIR fixture\n"
fi

# ── Tier 2: opt-in ask on a dirty but remote-backed repo ──────────────────────
echo ""
echo "tier 2 — dirty remote-backed repo (opt-in ask):"
assert_decision "clean tree with WARN_DIRTY=1 stays silent" none \
    "$(make_json "rm -rf $WORK/backed")" CLAUDE_HOOKS_REPO_DELETION_WARN_DIRTY=1
echo "scratch" > "$WORK/backed/untracked.txt"
assert_decision "untracked file with WARN_DIRTY=1 asks" ask \
    "$(make_json "rm -rf $WORK/backed")" CLAUDE_HOOKS_REPO_DELETION_WARN_DIRTY=1
assert_decision "same dirty tree is silent by default (WARN_DIRTY unset)" none \
    "$(make_json "rm -rf $WORK/backed")"
assert_exit "tier 2 never escalates to exit 2" 0 \
    "$(make_json "rm -rf $WORK/backed")" CLAUDE_HOOKS_REPO_DELETION_WARN_DIRTY=1
rm -f "$WORK/backed/untracked.txt"

# gone-upstream: the residual #3801 shape (#3897). origin/main is still
# tracked, so tier 1b does not fire, but two local branches hold commits whose
# remote branches were deleted (squash-merge) and pruned. `git branch -vv`
# shows them as `[origin/x: gone]` and `@{u}..HEAD` reads only the current
# branch, so the tier-2 probes used to count nothing even with WARN_DIRTY=1.
mkdir -p "$WORK/gone-upstream"; new_repo "$WORK/gone-upstream"
git init -q --bare "$WORK/gone-origin.git"
git -C "$WORK/gone-upstream" remote add origin "$WORK/gone-origin.git"
git -C "$WORK/gone-upstream" push -q -u origin main
for br in feat/a feat/b; do
    git -C "$WORK/gone-upstream" switch -q -c "$br" main
    git -C "$WORK/gone-upstream" commit -q --allow-empty -m "work on $br"
    git -C "$WORK/gone-upstream" push -q -u origin "$br"
    git --git-dir="$WORK/gone-origin.git" branch -q -D "$br"
done
git -C "$WORK/gone-upstream" switch -q main
git -C "$WORK/gone-upstream" fetch -q --prune origin
GONE_TRACKING=$(git -C "$WORK/gone-upstream" for-each-ref refs/remotes | wc -l | tr -d '[:space:]')
GONE_UNPUSHED=$(git -C "$WORK/gone-upstream" log --oneline --branches --not --remotes | wc -l | tr -d '[:space:]')
if [ "$GONE_TRACKING" -lt 1 ] || [ "$GONE_UNPUSHED" -lt 2 ]; then
    echo "FATAL: gone-upstream fixture has $GONE_TRACKING tracking refs and $GONE_UNPUSHED unpushed commits (want >=1 and >=2)" >&2
    exit 1
fi
assert_decision "gone-upstream branch commits with WARN_DIRTY=1 ask (#3801 residual)" ask \
    "$(make_json "B=$WORK/gone-upstream; rm -rf \"\$B\"")" CLAUDE_HOOKS_REPO_DELETION_WARN_DIRTY=1
assert_decision "gone-upstream repo is silent by default (tier 2 is opt-in)" none \
    "$(make_json "B=$WORK/gone-upstream; rm -rf \"\$B\"")"
gone_reason=$(env "${HOOK_ENV[@]}" CLAUDE_HOOKS_REPO_DELETION_WARN_DIRTY=1 bash "$HOOK" 2>/dev/null \
    <<<"$(make_json "rm -rf $WORK/gone-upstream")" | jq -r '.hookSpecificOutput.permissionDecisionReason // ""')
case "$gone_reason" in
    *"--branches --not --remotes):  2"*) printf "  PASS: %s\n" "ask counts the 2 gone-upstream commits"; PASS=$((PASS + 1)) ;;
    *) printf "  FAIL: %s (reason: %s)\n" "ask counts the 2 gone-upstream commits" "$gone_reason"; FAIL=$((FAIL + 1)) ;;
esac

# ── Never-pushed branches: default-on ask (#3992) ─────────────────────────────
echo ""
echo "never-pushed branches (ask by default):"
np_repo() { # $1 name — a clone whose main is pushed to its own bare origin
    mkdir -p "$WORK/$1"; new_repo "$WORK/$1"
    git init -q --bare "$WORK/$1-origin.git"
    git -C "$WORK/$1" remote add origin "$WORK/$1-origin.git"
    git -C "$WORK/$1" push -q -u origin main
}
np_commit() { git -C "$WORK/$1" commit -q --allow-empty -m "$2"; }
np_reason() { # $1 command
    env "${HOOK_ENV[@]}" bash "$HOOK" 2>/dev/null <<<"$(make_json "$1")" \
        | jq -r '.hookSpecificOutput.permissionDecisionReason // ""'
}
assert_reason() { # $1 desc, $2 needle, $3 reason, [$4 = lacks]
    local got=no want=yes
    [ "${4:-}" = "lacks" ] && want=no
    case "$3" in *"$2"*) got=yes ;; esac
    if [ "$got" = "$want" ]; then
        printf "  PASS: %s\n" "$1"; PASS=$((PASS + 1))
    else
        printf "  FAIL: %s (needle '%s', reason: %s)\n" "$1" "$2" "$3"; FAIL=$((FAIL + 1))
    fi
}

np_repo np-local
git -C "$WORK/np-local" switch -q -c feat/local; np_commit np-local one; np_commit np-local two
git -C "$WORK/np-local" switch -q main
assert_decision "a never-pushed branch with commits asks" ask "$(make_json "rm -rf $WORK/np-local")"
assert_exit "the ask is not a block" 0 "$(make_json "rm -rf $WORK/np-local")"
np_out=$(np_reason "rm -rf $WORK/np-local")
assert_reason "the ask counts the commits" "commits:  2" "$np_out"
assert_reason "the ask names the branch" "branches: feat/local" "$np_out"
assert_decision "a parent directory holding it asks" ask \
    "$(make_json "rm -rf $WORK/np-parent" "$(mkdir -p "$WORK/np-parent" && cp -R "$WORK/np-local" "$WORK/np-parent/" && echo "$WORK")")"
assert_decision "a branch cut from origin/main (tracks it, never pushed) asks" ask \
    "$(np_repo np-track >/dev/null 2>&1
       git -C "$WORK/np-track" switch -q -c feat/t --track origin/main; np_commit np-track one
       make_json "rm -rf $WORK/np-track")"
assert_decision "a branch tracking a local branch asks" ask \
    "$(np_repo np-localup >/dev/null 2>&1
       git -C "$WORK/np-localup" switch -q -c feat/t --track main; np_commit np-localup one
       make_json "rm -rf $WORK/np-localup")"
# origin/feat/x must not count as the push of a local branch named x.
assert_decision "a remote branch that only ends in the same name is no push" ask \
    "$(np_repo np-suffix >/dev/null 2>&1
       git -C "$WORK/np-suffix" push -q origin main:feat/x
       git -C "$WORK/np-suffix" switch -q -c x; np_commit np-suffix one
       make_json "rm -rf $WORK/np-suffix")"

# An ask on the first operand must not exit before the second one's block.
assert_exit "a later remote-less operand still blocks" 2 "$(make_json "rm -rf $WORK/np-local $WORK/lonely")"
assert_exit "a remote-less repo in a later statement still blocks" 2 \
    "$(make_json "rm -rf $WORK/np-local; rm -rf $WORK/lonely")"
np_out=$(np_reason "rm -rf $WORK/np-local $WORK/np-track")
assert_reason "two asking operands are both named (first)" "'$WORK/np-local'" "$np_out"
assert_reason "two asking operands are both named (second)" "'$WORK/np-track'" "$np_out"

# The silent half. gone-upstream (above) is the squash-merged shape.
assert_decision "a never-pushed branch without own commits is silent" none \
    "$(np_repo np-empty >/dev/null 2>&1
       git -C "$WORK/np-empty" branch feat/empty
       make_json "rm -rf $WORK/np-empty")"
assert_decision "a pushed branch with newer local commits is silent" none \
    "$(np_repo np-ahead >/dev/null 2>&1
       git -C "$WORK/np-ahead" switch -q -c feat/a; np_commit np-ahead one
       git -C "$WORK/np-ahead" push -q origin feat/a; np_commit np-ahead two
       make_json "rm -rf $WORK/np-ahead")"
# A branch pushed under another name, then merged, deleted and pruned.
np_repo np-renamed
git -C "$WORK/np-renamed" switch -q -c local-name; np_commit np-renamed one
git -C "$WORK/np-renamed" push -q -u origin local-name:other-name
assert_decision "a branch pushed under another name is silent" none "$(make_json "rm -rf $WORK/np-renamed")"
git --git-dir="$WORK/np-renamed-origin.git" branch -q -D other-name
git -C "$WORK/np-renamed" fetch -q --prune origin
# Git records nothing that tells this from a child cut from origin/parent whose
# parent was merged and pruned, and there the commits exist nowhere else.
assert_decision "… but asks once that remote branch is gone" ask "$(make_json "rm -rf $WORK/np-renamed")"
np_repo np-stack
git -C "$WORK/np-stack" push -q origin main:parent
git -C "$WORK/np-stack" switch -q -c child --track origin/parent; np_commit np-stack one
git --git-dir="$WORK/np-stack-origin.git" branch -q -D parent
git -C "$WORK/np-stack" fetch -q --prune origin
assert_decision "a child branch asks after its remote parent is gone" ask "$(make_json "rm -rf $WORK/np-stack")"
# Commits a merged and pruned branch also carries were pushed with it.
np_repo np-copy
git -C "$WORK/np-copy" switch -q -c feat/c; np_commit np-copy one
git -C "$WORK/np-copy" push -q -u origin feat/c
git --git-dir="$WORK/np-copy-origin.git" branch -q -D feat/c
git -C "$WORK/np-copy" fetch -q --prune origin
git -C "$WORK/np-copy" branch --no-track copy feat/c
assert_decision "a second branch on already-pushed commits is silent" none "$(make_json "rm -rf $WORK/np-copy")"
# Merged into main but main not pushed: the commits are still only here.
np_repo np-merged
git -C "$WORK/np-merged" switch -q -c feat/m; np_commit np-merged one
git -C "$WORK/np-merged" switch -q main; git -C "$WORK/np-merged" merge -q --ff-only feat/m
assert_decision "a branch merged into an unpushed main asks" ask "$(make_json "rm -rf $WORK/np-merged")"
# Any configured remote counts, not only the first.
np_repo np-two
git init -q --bare "$WORK/np-two-fork.git"
git -C "$WORK/np-two" remote add zfork "$WORK/np-two-fork.git"
git -C "$WORK/np-two" switch -q -c feat/z; np_commit np-two one
git -C "$WORK/np-two" push -q zfork feat/z; np_commit np-two two
assert_decision "a branch pushed to the second remote is silent" none "$(make_json "rm -rf $WORK/np-two")"
# Names: only branches that hold such commits, at most five, wherever they sort.
np_repo np-names
for i in $(seq 1 60); do git -C "$WORK/np-names" branch "a-empty-$i"; done
git -C "$WORK/np-names" switch -q -c z-own; np_commit np-names one
assert_reason "only the branch that holds commits is named" "branches: z-own
" "$(np_reason "rm -rf $WORK/np-names")"
for i in 1 2 3 4 5; do
    git -C "$WORK/np-names" switch -q -c "y-$i" main; np_commit np-names "y$i"
done
np_out=$(np_reason "rm -rf $WORK/np-names")
assert_reason "six branches: five names and an ellipsis" ", …" "$np_out"
assert_reason "six branches: all commits are counted" "commits:  6" "$np_out"
assert_decision "an inherited GIT_DIR does not redirect the check" ask \
    "$(make_json "rm -rf $WORK/np-names")" GIT_DIR="$WORK/np-copy/.git"
# A single-branch clone maps only main: `push -u` leaves no tracking ref.
git clone -q --single-branch --branch main "file://$WORK/np-local-origin.git" "$WORK/np-single" 2>/dev/null
git -C "$WORK/np-single" config user.email "test@test.com"
git -C "$WORK/np-single" config user.name "Test"
git -C "$WORK/np-single" config commit.gpgsign false
git -C "$WORK/np-single" switch -q -c feat/s; np_commit np-single one
assert_decision "single-branch clone: unpushed branch asks" ask "$(make_json "rm -rf $WORK/np-single")"
git -C "$WORK/np-single" push -q -u origin feat/s
assert_decision "single-branch clone: pushed branch is silent" none "$(make_json "rm -rf $WORK/np-single")"

git -C "$WORK/np-local" worktree add -q "$WORK/np-wt" feat/local
assert_decision "a linked worktree on the never-pushed branch is silent" none "$(make_json "rm -rf $WORK/np-wt")"
git -C "$WORK/np-local" push -q -u origin feat/local
assert_decision "pushing the branch clears the ask" none "$(make_json "rm -rf $WORK/np-local")"
touch "$WORK/backups/np-track-2026-12-24.tar.gz"
assert_decision "a backup tarball clears the ask" none "$(make_json "rm -rf $WORK/np-track")"
rm -f "$WORK/backups/np-track-2026-12-24.tar.gz"
assert_decision "temp-dir exemption covers the ask" none "$(make_json "rm -rf $WORK/np-track")" \
    CLAUDE_HOOKS_REPO_DELETION_TMP_EXEMPT=1

# ── Degradation ───────────────────────────────────────────────────────────────
echo ""
echo "degradation (allow silently, exit 0):"
assert_exit "non-Bash tool passes through" 0 \
    "$(jq -nc --arg cmd "rm -rf $WORK/lonely" --arg cwd "$WORK" \
        '{tool_name:"Read",tool_input:{command:$cmd},cwd:$cwd,session_id:"x"}')"
assert_exit "empty command passes through" 0 \
    "$(jq -nc --arg cwd "$WORK" '{tool_name:"Bash",tool_input:{command:""},cwd:$cwd,session_id:"x"}')"
assert_exit "non-rm command passes through" 0 "$(make_json "ls -la $WORK/lonely")"
assert_exit "operator opt-out from the environment is honored" 0 \
    "$(make_json "rm -rf $WORK/lonely")" CLAUDE_HOOKS_DISABLE_REPO_DELETION_SAFETY=1

GOT=0
env "${HOOK_ENV[@]}" PATH="$NOGIT_BIN" "$BASH" "$HOOK" >/dev/null 2>&1 \
    <<<"$(make_json "rm -rf $WORK/lonely")" || GOT=$?
if [ "$GOT" -eq 0 ]; then
    printf "  PASS: %s\n" "missing git degrades silently"; PASS=$((PASS + 1))
else
    printf "  FAIL: %s (expected exit 0, got %d)\n" "missing git degrades silently" "$GOT"; FAIL=$((FAIL + 1))
fi

# ── Self-extinguishing backup escape (run last: it clears the block) ──────────
# The round trip first: extract the tar command the block message actually
# PRINTED, RUN it, and re-run the hook. That is the acceptance property of #2454
# — after trimming the option list, the blocked user must still be able to act on
# the message alone — and a literal grep would not catch a command that no longer
# produces a name the escape glob matches.
echo ""
echo "self-extinguishing backup escape (allow, exit 0):"
MSG=$(env "${HOOK_ENV[@]}" bash "$HOOK" 2>&1 >/dev/null <<<"$(make_json "rm -rf $WORK/lonely")" || true)
# `head -1` matters: without it a second `tar -c` line would make TAR_CMD
# multi-line and `eval` would run both.
TAR_CMD=$(printf '%s\n' "$MSG" | grep -F 'tar -c' | head -1 | sed 's/^[[:space:]]*//' || true)
if [ -n "$TAR_CMD" ]; then
    printf "  PASS: %s\n" "the block message carries a runnable backup command"; PASS=$((PASS + 1))
else
    printf "  FAIL: %s\n" "the block message carries a runnable backup command"; FAIL=$((FAIL + 1))
fi
( eval "$TAR_CMD" ) >/dev/null 2>&1 || true
assert_exit "running the message's own tar command clears the block" 0 "$(make_json "rm -rf $WORK/lonely")"

rm -f "$WORK"/backups/lonely-*.tar.*
touch "$WORK/backups/lonely-2026-08-19.tar.gz"
assert_exit "an existing dated backup tarball clears the block" 0 "$(make_json "rm -rf $WORK/lonely")"

# ── Summary ───────────────────────────────────────────────────────────────────
echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
