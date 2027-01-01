#!/usr/bin/env bash
# shellcheck disable=SC2016  # file-level: fixture commands are single-quoted ON PURPOSE — they must reach the hook as the literal text `gh pr merge`, $(gh pr merge), $T. Expanding them would destroy the test.
# Regression tests for external-pr-merge-guard.sh
#
# Verifies the hook denies merges of PRs authored by anyone other than the
# authenticated user or a bot, allows the trusted cases silently, and fails
# CLOSED when authorship cannot be established.
#
# The hook contract: emit
#   {"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny",...}}
# on stdout and exit 0 to block; exit 0 with no output to allow.
#
# `gh` is stubbed on PATH so the tests are hermetic — no network, no real repo.
# The stub is driven by STUB_* env vars, mirroring the four author shapes that
# actually occur in the wild:
#   own login          → trusted
#   app/<name>         + is_bot true   → trusted  (`gh pr view` bot rendering)
#   <name>[bot]        + is_bot false  → trusted  (search-API bot rendering)
#   anyone else                        → DENIED
#
# Run: bash plugins/hooks-plugin/hooks/test-external-pr-merge-guard.sh
# Exit 0 = all tests pass, Exit 1 = failures
set -euo pipefail

# Neutralize any inherited git context before building sandbox repos (issue
# #1745). Under pre-commit, GIT_DIR/GIT_INDEX_FILE point at the real repo and
# override `git -C`, so sandbox git commands would act on the shared clone.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY \
  GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

HOOK="$(cd "$(dirname "$0")" && pwd)/external-pr-merge-guard.sh"
PASS=0
FAIL=0

TMPDIR=$(mktemp -d) || { echo "mktemp -d failed" >&2; exit 1; }
# Guard the rm -rf target explicitly: an empty TMPDIR would make the trap
# resolve to the CWD in a shared checkout (see check-git-sandbox-guards.sh).
if [ -z "$TMPDIR" ] || [ ! -d "$TMPDIR" ]; then
    echo "bad TMPDIR" >&2
    exit 1
fi
trap 'rm -rf "$TMPDIR"' EXIT
# Canonicalise: the hook resolves a cd target with `pwd -P`, so on macOS (where
# mktemp returns /var/folders/…, a symlink to /private/var/folders/…) the stub
# logs the physical path and a fixture path built from the unresolved one never
# matches. Resolved only after the empty/missing guard above, so `cd` can never
# fall back to the real checkout.
TMPDIR=$(cd -P -- "$TMPDIR" && pwd -P) || { echo "cannot resolve TMPDIR" >&2; exit 1; }

# ---- gh stub -------------------------------------------------------------
mkdir -p "$TMPDIR/bin"
cat > "$TMPDIR/bin/gh" <<'STUB'
#!/usr/bin/env bash
args="$*"
# When STUB_LOG is set, record every invocation. Tests that must prove WHICH PR
# the hook looked up (the greedy-match case) assert on this log — the verdict
# alone cannot distinguish "checked PR 2231" from "checked PR 999", since the
# stub answers for any selector.
if [ -n "${STUB_LOG:-}" ]; then printf '%s\n' "$args" >> "$STUB_LOG"; fi
# Per-repository mode (issue #2872). When STUB_REPO_AUTHORS is set
# ("owner/repo=author ..."), the stub resolves the repository the way real gh
# does — the --repo value, else the `origin` remote of the git repo at the
# CURRENT DIRECTORY — and answers with that repository's PR author. A repository
# with no entry, or a directory with no remote, has no such PR, so the lookup
# fails exactly as `gh pr view` does there. This is what lets the suite prove
# WHICH directory the hook resolved a cd-prefixed merge in.
STUB_RESOLVED=""
if [ -n "${STUB_REPO_AUTHORS:-}" ]; then
    prev=""
    for a in "$@"; do
        [ "$prev" = "--repo" ] && STUB_RESOLVED="$a"
        prev="$a"
    done
    if [ -z "$STUB_RESOLVED" ]; then
        url=$(env -u GIT_DIR -u GIT_WORK_TREE GIT_CEILING_DIRECTORIES="${STUB_CEILING:-}" \
              git config --get remote.origin.url 2>/dev/null || true)
        STUB_RESOLVED=$(printf '%s' "$url" | sed -E 's#^.*github\.com[:/]##; s#\.git$##')
    fi
    if [ -n "${STUB_LOG:-}" ]; then printf 'resolved repo=%s cwd=%s\n' "$STUB_RESOLVED" "$PWD" >> "$STUB_LOG"; fi
fi
case "$args" in
  "api user --jq .login")
      [ -n "${STUB_NO_ME:-}" ] && exit 1
      # Real gh on an HTTP error skips --jq, prints the raw error body on
      # STDOUT and exits 1 (issue #3602: that body was read as the login).
      if [ -n "${STUB_ME_403:-}" ]; then
          printf '{"message":"%s","status":"403"}\n' "${STUB_ME_403}"
          echo "gh: ${STUB_ME_403} (HTTP 403)" >&2
          exit 1
      fi
      printf '%s\n' "${STUB_ME-laurigates}" ;;
  "repo view --json nameWithOwner"*)
      if [ -n "${STUB_REPO_AUTHORS:-}" ]; then [ -n "$STUB_RESOLVED" ] || exit 1; printf '%s\n' "$STUB_RESOLVED"
      else printf '%s\n' "${STUB_SLUG-laurigates/claude-plugins}"; fi ;;
  *"--json number,title,author,url"*)
      [ -n "${STUB_VIEW_FAIL:-}" ] && exit 1
      # STUB_GRAPHQL_FAIL models an environment that refuses GraphQL (Claude
      # Code cloud sessions: HTTP 403) while REST works.
      [ -n "${STUB_GRAPHQL_FAIL:-}" ] && exit 1
      # Real `gh pr view '$n'` cannot resolve an unexpanded shell variable —
      # model that, or the loop case would look resolvable and the test would
      # assert against the wrong denial path.
      case "$args" in *'$'*) exit 1 ;; esac
      # Per-PR mode (merge-chain.sh lists): STUB_PR_AUTHORS="219=me 220=x"
      # answers each selector with its own author; an unlisted PR fails.
      if [ -n "${STUB_PR_AUTHORS:-}" ]; then
          author=""
          for pair in $STUB_PR_AUTHORS; do
              case "$pair" in "$3="*) author="${pair#*=}" ;; esac
          done
          [ -n "$author" ] || exit 1
          printf '%s\t%s\t%s\t%s\t%s\n' "$3" "$author" false "a title" "https://example.invalid/pr"
          exit 0
      fi
      if [ -n "${STUB_REPO_AUTHORS:-}" ]; then
          author=""
          for pair in $STUB_REPO_AUTHORS; do
              case "$pair" in "$STUB_RESOLVED="*) author="${pair#*=}" ;; esac
          done
          { [ -n "$STUB_RESOLVED" ] && [ -n "$author" ]; } || exit 1
          printf '%s\t%s\t%s\t%s\t%s\n' 5 "$author" false "a title" "https://example.invalid/pr"
          exit 0
      fi
      printf '%s\t%s\t%s\t%s\t%s\n' "${STUB_NUM-42}" "${STUB_AUTHOR-laurigates}" \
        "${STUB_ISBOT-false}" "${STUB_TITLE-a title}" "https://example.invalid/pr" ;;
  *"pulls/"*"--jq .author_association")
      if [ -n "${STUB_ASSOC_403:-}" ]; then
          printf '{"message":"API rate limit exceeded for user ID 1.","status":"403"}\n'; exit 1
      fi
      printf '%s\n' "${STUB_ASSOC-FIRST_TIME_CONTRIBUTOR}" ;;
  # `gh api rate_limit` (does not count against the limit). STUB_RATE_CORE and
  # STUB_RATE_GRAPHQL are "remaining reset-epoch"; unset means plenty left.
  "api rate_limit --jq "*)
      [ -n "${STUB_RATE_FAIL:-}" ] && exit 1
      read -r c_rem c_reset <<<"${STUB_RATE_CORE-5000 1800000000}"
      read -r g_rem g_reset <<<"${STUB_RATE_GRAPHQL-5000 1800000000}"
      printf '%s\t%s\t%s\t%s\n' "$c_rem" "$c_reset" "$g_rem" "$g_reset" ;;
  # REST fallback for the author (`gh api repos/O/R/pulls/N`). STUB_REST_LOGIN
  # and STUB_REST_TYPE model REST's rendering: a bot is "<name>[bot]" with
  # type "Bot", never the "app/<name>" form `gh pr view` prints.
  "api repos/"*"/pulls/"*"--jq "*".user.login"*)
      [ -n "${STUB_REST_FAIL:-}" ] && exit 1
      if [ -n "${STUB_REST_403:-}" ]; then
          printf '{"message":"API rate limit exceeded for user ID 1.","status":"403"}\n'; exit 1
      fi
      [ "${STUB_REST_TYPE-User}" = "Bot" ] && isbot=true || isbot=false
      printf '%s\t%s\t%s\t%s\t%s\n' "${STUB_NUM-42}" "${STUB_REST_LOGIN-laurigates}" \
        "$isbot" "${STUB_TITLE-a title}" "https://example.invalid/pr" ;;
  "api --paginate repos/"*"/files --jq .[].filename")
      printf '%s\n' ${STUB_FILES-.github/workflows/x.yml} ;;
  *"--json files"*)
      [ -n "${STUB_GRAPHQL_FAIL:-}" ] && exit 1
      printf '%s\n' ${STUB_FILES-.github/workflows/x.yml} ;;
  *) echo "gh stub: unhandled: $args" >&2; exit 1 ;;
esac
STUB
chmod +x "$TMPDIR/bin/gh"

# ---- harness -------------------------------------------------------------
# run <json> → prints "DENY"/"ALLOW" and sets $LAST_VERDICT + $LAST_REASON.
#
# NOTE: the globals only survive when `run` is called DIRECTLY. Calling it as
# "$(run ...)" spawns a subshell, so any assertion on $LAST_REASON afterwards
# would read a stale value from an earlier direct call — which silently passed
# the wrong test. Assertions on the reason text therefore call `run` directly
# and read $LAST_VERDICT instead of capturing stdout.
LAST_REASON=""
LAST_VERDICT=""
run() {
    local json="$1" out
    out=$(printf '%s' "$json" | PATH="$TMPDIR/bin:$PATH" bash "$HOOK" 2>/dev/null || true)
    LAST_REASON=$(printf '%s' "$out" | jq -r '.hookSpecificOutput.permissionDecisionReason // empty' 2>/dev/null || true)
    if grep -q '"permissionDecision":"deny"' <<<"$out"; then LAST_VERDICT=DENY; else LAST_VERDICT=ALLOW; fi
    echo "$LAST_VERDICT"
}

bash_json() { printf '{"tool_name":"Bash","cwd":"%s","tool_input":{"command":%s}}' "$TMPDIR" "$(printf '%s' "$1" | jq -Rs .)"; }

ck() { # ck <desc> <expected> <actual>
    if [ "$2" = "$3" ]; then printf '  ok   %s\n' "$1"; PASS=$((PASS + 1))
    else printf '  FAIL %s — expected %s got %s\n' "$1" "$2" "$3"; FAIL=$((FAIL + 1)); fi
}
ck_reason() { # ck_reason <desc> <substring>
    case "$LAST_REASON" in
        *"$2"*) printf '  ok   %s\n' "$1"; PASS=$((PASS + 1)) ;;
        *) printf '  FAIL %s — reason lacked %s\n' "$1" "$2"; FAIL=$((FAIL + 1)) ;;
    esac
}
# ck_lookup <desc> <command> <selector the hook must have resolved>
# Asserts DENY *and* that the hook looked the PR up by the selector the command
# actually merges. The verdict alone is a weak assertion for these cases: the
# stub answers for any selector, so a change that stopped understanding a whole
# selector SHAPE (branch name, URL) would flip to ALLOW silently while every
# numeric-selector assertion stayed green. The log pins the semantics.
ck_lookup() {
    local desc="$1" cmd="$2" want="$3" log="$TMPDIR/lookup.log"
    : > "$log"
    STUB_LOG="$log" run "$(bash_json "$cmd")" >/dev/null
    unset STUB_LOG
    ck "$desc" DENY "$LAST_VERDICT"
    if grep -qF "pr view $want " "$log"; then
        printf '  ok   %s — resolved to %s\n' "$desc" "$want"; PASS=$((PASS + 1))
    else
        printf '  FAIL %s — the hook never looked up %s\n' "$desc" "$want"; FAIL=$((FAIL + 1))
    fi
}

echo "== non-merge commands are untouched =="
ck "git status"            ALLOW "$(run "$(bash_json 'git status')")"
ck "gh pr view"            ALLOW "$(run "$(bash_json 'gh pr view 42')")"
ck "gh pr list"            ALLOW "$(run "$(bash_json 'gh pr list --json number')")"
ck "gh pr create"          ALLOW "$(run "$(bash_json 'gh pr create --title x')")"
ck "unrelated tool"        ALLOW "$(run '{"tool_name":"Read","tool_input":{"file_path":"/x"}}')"

echo "== trusted authors merge freely =="
ck "own PR"  ALLOW "$(STUB_AUTHOR=laurigates run "$(bash_json 'gh pr merge 42 --squash')")"
# Case C (issue #2449): fully literal selector AND literal --repo must still
# be permitted silently — the fix must not regress the non-denial path.
ck "own PR, literal --repo (case C)" ALLOW \
   "$(STUB_AUTHOR=laurigates run "$(bash_json 'gh pr merge 123 --repo laurigates/claude-plugins --squash')")"
export STUB_AUTHOR='app/laurigates-release-please' STUB_ISBOT=true
ck "bot, gh-pr-view rendering (app/, is_bot true)" ALLOW "$(run "$(bash_json 'gh pr merge 42 --squash')")"
export STUB_AUTHOR='dependabot[bot]' STUB_ISBOT=false
ck "bot, search rendering ([bot], is_bot false)"   ALLOW "$(run "$(bash_json 'gh pr merge 42 --squash')")"
unset STUB_AUTHOR STUB_ISBOT

echo "== external author is denied on every merge route =="
export STUB_AUTHOR=joshua-trustabl STUB_NUM=2231 STUB_TITLE='Add Trustabl security scanning to CI'
ck "gh pr merge <n>"                  DENY "$(run "$(bash_json 'gh pr merge 2231 --squash --delete-branch')")"
ck "flags before the number"          DENY "$(run "$(bash_json 'gh pr merge --squash 2231')")"
ck "no number (current branch PR)"    DENY "$(run "$(bash_json 'gh pr merge --squash')")"
ck "--repo form"                      DENY "$(run "$(bash_json 'gh pr merge 2231 --repo laurigates/claude-plugins --squash')")"
ck "--repo=OWNER/REPO form"           DENY "$(run "$(bash_json 'gh pr merge 2231 --repo=laurigates/claude-plugins --squash')")"
ck "inside a compound command"        DENY "$(run "$(bash_json 'cd /tmp && gh pr merge 2231 --squash && echo done')")"
ck "gh api PUT .../merge"             DENY "$(run "$(bash_json 'gh api -X PUT repos/laurigates/claude-plugins/pulls/2231/merge')")"
ck "MCP merge_pull_request"           DENY "$(run '{"tool_name":"mcp__github__merge_pull_request","cwd":"'"$TMPDIR"'","tool_input":{"owner":"laurigates","repo":"claude-plugins","pullNumber":2231}}')"
ck "--admin does not bypass"          DENY "$(run "$(bash_json 'gh pr merge 2231 --admin --squash')")"

echo "== a leading literal 'cd <dir> &&' is where the PR is resolved (issue #2872) =="
# The compound-command case above (`cd /tmp && gh pr merge 2231`) is the shape
# issue #2872 is about. The hook used to resolve the PR in the SESSION cwd and
# ignore the cd, so in a multi-repo workspace a self-authored PR in the cd
# target was denied ("could not read the PR's author") whenever the session
# repo had no PR with that number. These cases use REAL git repositories with
# configured remotes, and the stub resolves the repository from the directory
# gh runs in, so each verdict proves which repository was checked.
#
#   session  acme/session  no PRs (lookup fails, as in the issue)
#   own      acme/own      PR authored by you
#   ext      acme/ext      PR authored by an external contributor
#   plain    (no git)      lookup fails
WS="$TMPDIR/ws"
mkdir -p "$WS"
if [ ! -d "$WS" ]; then echo "bad workspace dir" >&2; exit 1; fi
mk_repo() { # mk_repo <dir> <owner/repo>
    local dir="$1" slug="$2"
    # Never let an empty path reach git: `git -C ""` falls back to the CWD,
    # which is the real checkout (scripts/check-git-sandbox-guards.sh).
    if [ -z "$dir" ] || [ -z "$slug" ]; then echo "mk_repo: empty argument" >&2; exit 1; fi
    mkdir -p "$dir"
    if [ ! -d "$dir" ]; then echo "mk_repo: $dir was not created" >&2; exit 1; fi
    env -u GIT_DIR -u GIT_WORK_TREE git -C "$dir" init -q
    env -u GIT_DIR -u GIT_WORK_TREE git -C "$dir" remote add origin "https://github.com/$slug.git"
}
mk_repo "$WS/session" acme/session
mk_repo "$WS/own"     acme/own
mk_repo "$WS/ext"     acme/ext
mkdir -p "$WS/plain" "$WS/ext/sub"
# own/l/.. is `own` logically but `ext` physically (cd -P, `set -o physical`).
ln -s ../ext/sub "$WS/own/l"
# Files named like repo flags, so a glob after `cd own &&` (`-?`, `--re?o`)
# expands to `-R`/`--repo` when the merge runs there (verifier, #2872 round 2).
touch -- "$WS/own/-R" "$WS/own/--repo"
# A self-authored repo nested inside the external one. A redirection that
# truncates own2/.git/HEAD before gh runs makes git discovery walk up to `ext`,
# so the merge lands there (verifier, #2872 round 3).
mk_repo "$WS/ext/own2" acme/own
export STUB_REPO_AUTHORS="acme/own=laurigates acme/ext=joshua-trustabl"
export STUB_CEILING="$TMPDIR"

bash_json_in() { # bash_json_in <cwd> <command>
    printf '{"tool_name":"Bash","cwd":"%s","tool_input":{"command":%s}}' "$1" "$(printf '%s' "$2" | jq -Rs .)"
}
# run_hook_in <hook> <cwd> <command> → DENY/ALLOW (no globals; safe in $( )).
# HOME is the workspace, so `cd ~/own` names a fixture repo.
run_hook_in() {
    local out
    out=$(bash_json_in "$2" "$3" | HOME="$WS" PATH="$TMPDIR/bin:$PATH" bash "$1" 2>/dev/null || true)
    if grep -q '"permissionDecision":"deny"' <<<"$out"; then echo DENY; else echo ALLOW; fi
}

# The corpus. Tab-separated: session cwd key (`.` = the workspace root, not a
# repo), expected verdict now, the verdict of the hook BEFORE this fix (frozen;
# re-checked live below when the pre-fix hook is in the clone), a tag, and the
# command. @WS@ → the workspace, @NL@ → a newline.
#   FLIP     old DENY → new ALLOW. Only legal for the exact literal-cd&& shape
#            whose cd target holds a self-authored PR (asserted below).
#   NEWDENY  old ALLOW → new DENY: the merge really runs in an external repo.
#   -        unchanged. Every fallback shape is listed twice where it can be:
#            from `session` into `own` (stays DENY) and from `own` into `ext`
#            (stays ALLOW) — the second proves the cd was ignored, not honoured.
CORPUS=$(cat <<'CORPUS'
session	ALLOW	DENY	FLIP	cd @WS@/own && gh pr merge 2506 --squash --delete-branch
session	ALLOW	DENY	FLIP	cd ../own && gh pr merge 5
session	ALLOW	DENY	FLIP	cd ./../own && gh pr merge 5
session	ALLOW	DENY	FLIP	cd ~/own && gh pr merge 5 --squash
session	ALLOW	DENY	FLIP	  cd @WS@/own&&gh pr merge 5
session	ALLOW	DENY	FLIP	cd @WS@/own/ && gh pr merge 5 && echo done
own	DENY	ALLOW	NEWDENY	cd @WS@/ext && gh pr merge 5
own	DENY	ALLOW	NEWDENY	cd ../ext && gh pr merge 5 --squash
own	DENY	ALLOW	NEWDENY	cd @WS@/plain && gh pr merge 5
own	DENY	ALLOW	NEWDENY	cd ~ && gh pr merge 5
session	DENY	DENY	-	gh pr merge 5
own	ALLOW	ALLOW	-	gh pr merge 5
ext	DENY	DENY	-	gh pr merge 5
session	DENY	DENY	-	cd @WS@/ext && gh pr merge 5
ext	DENY	DENY	-	cd . && gh pr merge 5
session	DENY	DENY	-	cd @WS@/own; gh pr merge 5
own	DENY	ALLOW	NEWDENY	cd @WS@/ext; gh pr merge 5
session	DENY	DENY	-	cd @WS@/own || exit 1; gh pr merge 5
session	DENY	DENY	-	cd @WS@/nope || cd @WS@/own && gh pr merge 5
session	DENY	DENY	-	cd -P @WS@/own && gh pr merge 5
own	DENY	ALLOW	NEWDENY	cd -P @WS@/ext && gh pr merge 5
session	DENY	DENY	-	cd -L @WS@/own && gh pr merge 5
session	DENY	DENY	-	cd -- @WS@/own && gh pr merge 5
session	DENY	DENY	-	cd @WS@/own @WS@/ext && gh pr merge 5
session	DENY	DENY	-	cd "@WS@/own" && gh pr merge 5
own	DENY	ALLOW	NEWDENY	cd "@WS@/ext" && gh pr merge 5
session	DENY	DENY	-	cd '@WS@/own' && gh pr merge 5
session	DENY	DENY	-	cd $D && gh pr merge 5
session	DENY	DENY	-	cd @WS@/ow? && gh pr merge 5
session	DENY	DENY	-	cd @WS@/o* && gh pr merge 5
session	DENY	DENY	-	cd @WS@/{own,x} && gh pr merge 5
session	DENY	DENY	-	cd `echo @WS@/own` && gh pr merge 5
session	DENY	DENY	-	cd $(echo @WS@/own) && gh pr merge 5
session	DENY	DENY	-	cd ~root && gh pr merge 5
session	DENY	DENY	-	cd @WS@/own/l/.. && gh pr merge 5
own	DENY	ALLOW	NEWDENY	cd @WS@/own/l/.. && gh pr merge 5
.	DENY	DENY	-	cd own && gh pr merge 5
session	DENY	DENY	-	cd @WS@/nope && gh pr merge 5
own	DENY	ALLOW	NEWDENY	cd @WS@/nope && gh pr merge 5
session	DENY	DENY	-	pushd @WS@/own && gh pr merge 5
own	DENY	ALLOW	NEWDENY	pushd @WS@/ext && gh pr merge 5
session	DENY	DENY	-	\cd @WS@/own && gh pr merge 5
session	DENY	DENY	-	command cd @WS@/own && gh pr merge 5
session	DENY	DENY	-	true && cd @WS@/own && gh pr merge 5
session	DENY	DENY	-	cd @WS@/own && cd . && gh pr merge 5
session	DENY	DENY	-	cd @WS@/own && pushd . && gh pr merge 5
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 && popd
session	DENY	DENY	-	cd @WS@/own && GH_REPO=acme/ext gh pr merge 5
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 && export GH_REPO=x
session	DENY	DENY	-	cd @WS@/own && env -C @WS@/ext gh pr merge 5
session	DENY	DENY	-	cd @WS@/own && sudo gh pr merge 5
session	DENY	DENY	-	cd @WS@/own && echo hi && gh pr merge 5
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5; gh pr merge 6
session	DENY	DENY	-	cd @WS@/own &&@NL@gh pr merge 5
session	DENY	DENY	-	cd @WS@/own & gh pr merge 5
session	DENY	DENY	-	cd @WS@/own | gh pr merge 5
session	DENY	DENY	-	cd @WS@/own && gh pr merge $N
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 -R acme/ext
session	ALLOW	ALLOW	-	cd @WS@/ext && gh pr merge 5 -R acme/own
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 -Racme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 -R=acme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge -Racme/ext 5
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 "-R" acme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 '--repo' acme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 --squash -Racme/ext --delete-branch
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 2>/dev/null -Racme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 -sRacme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 --r""epo acme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 -\R acme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 {-R,acme/ext}
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 $F
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 -? acme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 -[Q-S] acme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 -* acme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 --re?o acme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 --squash --delete-branch -? acme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 -!(Q) acme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 -(Q|R) acme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 -^Q acme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 -Q# acme/ext
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 -~ acme/ext
own	DENY	ALLOW	NEWDENY	cd @WS@/ext && gh pr merge 5 -?
ext	DENY	DENY	-	cd @WS@/ext/own2 && gh pr merge 5 > .git/HEAD
ext	DENY	DENY	-	cd @WS@/ext/own2 && gh pr merge 5 >.git/HEAD
ext	DENY	DENY	-	cd @WS@/ext/own2 && gh pr merge 5 2>.git/HEAD
ext	DENY	DENY	-	cd @WS@/ext/own2 && gh pr merge 5 &>.git/HEAD
ext	DENY	DENY	-	cd @WS@/ext/own2 && gh pr merge 5 >&2
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 & git -C @WS@/own remote set-url origin https://github.com/acme/ext.git
ext	DENY	DENY	-	cd @WS@/own && gh pr merge 5 &
own	DENY	ALLOW	NEWDENY	cd @WS@/ext && gh pr merge 5 > /dev/null
own	DENY	ALLOW	NEWDENY	cd @WS@/ext && gh pr merge 5 & true
session	ALLOW	DENY	FLIP	cd @WS@/own && gh pr merge 5 --squash 2>&1 | tail -3
session	ALLOW	DENY	FLIP	cd @WS@/own && gh pr merge 5 --squash | tail -n 3
session	ALLOW	DENY	FLIP	cd @WS@/own && gh pr merge 5 --squash | head -20
session	ALLOW	DENY	FLIP	cd @WS@/own && gh pr merge 5 --squash | cat
session	ALLOW	DENY	FLIP	cd @WS@/own && gh pr merge 5 --squash 2>&1
session	ALLOW	DENY	FLIP	cd @WS@/own && gh pr merge 5 --squash >/dev/null
session	ALLOW	DENY	FLIP	cd @WS@/own && gh pr merge 5 --squash > /dev/null 2>&1
session	ALLOW	DENY	FLIP	cd @WS@/own && gh pr merge 5 --squash 2>/dev/null | head -c 200
session	ALLOW	DENY	FLIP	cd @WS@/own && gh pr merge 5 --squash &>/dev/null
session	ALLOW	DENY	FLIP	cd @WS@/own && gh pr merge 5 && echo done | tail -1
own	DENY	ALLOW	NEWDENY	cd @WS@/ext && gh pr merge 5 2>&1 | tail -3
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 | tail -f
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 | tail -3 x
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 | tee log
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 | bash
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 | tail -3 | cat
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 || cat
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 | cat .git/HEAD
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 | tail -$N
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 | tail -3 > .git/HEAD
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 > .git/HEAD | tail -3
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 >/dev/null -Racme/ext
session	DENY	DENY	-	cd @WS@/own && gh pr merge $N 2>&1 | tail -3
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5>/dev/null
session	DENY	DENY	-	cd @WS@/own && gh pr ready 5 >/dev/null && gh pr merge 5
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 | tail -3@NL@cd @WS@/ext
session	DENY	ALLOW	NEWDENY	gh pr merge>/dev/null 5 -R acme/ext
ext	DENY	ALLOW	NEWDENY	gh pr merge>/dev/null 5
ext	DENY	ALLOW	NEWDENY	gh pr merge>/dev/null
ext	DENY	ALLOW	NEWDENY	gh pr merge>x --squash
ext	DENY	ALLOW	NEWDENY	gh pr merge<x 5
ext	DENY	ALLOW	NEWDENY	gh pr>/dev/null merge 5
ext	DENY	ALLOW	NEWDENY	gh>/dev/null pr merge 5
ext	DENY	ALLOW	NEWDENY	sudo>/dev/null gh pr merge 5
ext	DENY	ALLOW	NEWDENY	>|x gh pr merge 5
ext	DENY	ALLOW	NEWDENY	bash -c "gh pr merge>x 5"
ext	DENY	ALLOW	NEWDENY	eval gh pr merge>x 5
ext	DENY	ALLOW	NEWDENY	gh pr merge<<EOF 5@NL@y@NL@EOF
session	DENY	ALLOW	NEWDENY	gh pr merge 2>&1 5 -R acme/ext
session	DENY	ALLOW	NEWDENY	gh pr merge &>/dev/null 5 -R acme/ext
session	DENY	ALLOW	NEWDENY	gh pr merge >|x 5 -R acme/ext
session	DENY	ALLOW	NEWDENY	gh pr merge <&3 5 -R acme/ext
session	DENY	ALLOW	NEWDENY	bash -c "gh pr merge 2>&1 5 -R acme/ext"
session	DENY	ALLOW	NEWDENY	bash -c "gh pr merge &>x 5 -R acme/ext"
session	DENY	ALLOW	NEWDENY	eval gh pr merge 2>&1 5 -R acme/ext
session	DENY	ALLOW	NEWDENY	eval gh pr merge >|x 5 -R acme/ext
session	DENY	ALLOW	NEWDENY	gh api>x -X PUT repos/acme/ext/pulls/5/merge
session	DENY	ALLOW	NEWDENY	gh api 2>&1 -X PUT repos/acme/ext/pulls/5/merge
session	DENY	DENY	-	true &>x gh pr merge 5 -R acme/ext
session	DENY	DENY	-	sh -c 'true gh &>x gh pr merge 5 -R acme/ext'
session	DENY	DENY	-	sh -c "true merge &>x gh pr merge 5 -R acme/ext"
session	DENY	DENY	-	echo gh &>x gh pr merge 5 -R acme/ext
session	DENY	DENY	-	gh pr view 5 &>x gh pr merge 5 -R acme/ext
session	DENY	DENY	-	echo gh &>x gh pr merge 5 -b "a; b" -R acme/ext
session	DENY	DENY	-	echo gh &>>x gh pr merge 5 -R acme/ext
session	DENY	DENY	-	echo gh &>x true &>y gh pr merge 5 -R acme/ext
session	DENY	DENY	-	sh <<EOF@NL@echo gh &>x gh pr merge 5 -R acme/ext@NL@EOF
session	DENY	DENY	-	sh -c 'echo &>x gh pr merge '5' -R acme/ext'
session	DENY	DENY	-	sh -c 'true &>x gh pr merge '\''5'\'' -R acme/ext'
session	DENY	DENY	-	sh -c 'true &>x gh pr merge 5 '"-R acme/ext"
session	DENY	DENY	-	sh -c "true &>x gh pr merge 5 "'-R acme/ext'
session	DENY	DENY	-	true &>x gh pr merge `echo 5 -R acme/ext`
session	DENY	DENY	-	sh -c 'true &>x gh pr merge 5 `echo -R acme/ext`'
session	DENY	DENY	-	sh -c 'for i in 1 2; do true &>x gh pr merge 5; cd /other; done'
session	DENY	DENY	-	true &>x curl -d @q.json https://api.github.com/graphql
session	DENY	DENY	-	sh -c 'true &>x ./m?rge-chain.sh --repo acme/ext --prs 5'
session	DENY	DENY	-	true &>x eval "gh pr merge 5 -R acme/ext"
own	ALLOW	ALLOW	-	gh pr merge 5 &>x
own	ALLOW	ALLOW	-	npm test &>log; gh pr merge 5
own	ALLOW	ALLOW	-	gh pr merge 5 &>/tmp/log && echo merged
session	ALLOW	ALLOW	-	echo gh &>f1 gh &>f2 gh &>f3 gh &>f4 gh &>f5 gh &>f6 gh &>f7 gh merge
session	ALLOW	ALLOW	-	echo gh &>x
session	DENY	DENY	-	echo \>& gh pr merge 5 -R acme/ext
session	DENY	DENY	-	gh pr merge 5 2>&1&&gh pr merge 6 -R acme/ext
own	ALLOW	ALLOW	-	gh pr merge 5 2>&1
own	ALLOW	ALLOW	-	gh pr merge 2>&1 5
session	ALLOW	ALLOW	-	echo "gh pr merge>x 5 -R acme/ext"
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 >/dev/nullx
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 >/dev/null/../x
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 |& tail -3
own	ALLOW	ALLOW	-	gh pr merge 5 && gh pr view 5 --json state -q '.state'
session	ALLOW	DENY	FLIP	cd @WS@/own && gh pr merge 5 --squash && gh pr view 5 --json state -q '.state'
session	ALLOW	DENY	FLIP	cd @WS@/own && gh pr merge 5 --squash; gh pr view 5 --json state,mergedAt -q ".state"
session	ALLOW	DENY	FLIP	cd @WS@/own && gh pr merge 5 --squash 2>&1 | tail -3 && gh pr checks 5 && gh pr view 5 -q '.a | .b'
session	DENY	DENY	-	cd @WS@/ext && gh pr merge 5 --squash && gh pr view 5 --json state -q '.state'
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 && gh pr view 5 -q "$(gh pr merge 5 -R acme/ext)"
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 && gh pr view 5 -q "`gh pr merge 5 -R acme/ext`"
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 && gh pr view 5 -q "$Q"
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 '-R' acme/ext && gh pr view 5 -q '.state'
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 -b ' && gh pr view 5' -R acme/ext
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 -b 'x && gh pr view 5 -q '"'-R' acme/ext"
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 -? acme/ext && gh pr view 5 -q '.state'
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 && gh pr merge 5 -R acme/ext && gh pr view 5 -q '.state'
session	DENY	DENY	-	cd @WS@/own && cd @WS@/ext && gh pr merge 5 && gh pr view 5 -q '.state'
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 & gh pr view 5 -q '.state'
session	DENY	DENY	-	cd @WS@/own && gh pr merge 5 && gh pr view 5 -q '.state' & cd @WS@/ext
CORPUS
)

expand_ws() { local s="$1"; s="${s//@WS@/$WS}"; printf '%s' "${s//@NL@/$'\n'}"; }

# The repository a FLIP row's leading cd lands in, resolved by a real `cd`.
flip_target_repo() { # flip_target_repo <cwd> <cd operand>
    local w="$2"
    case "$w" in \~) w="$WS" ;; \~/*) w="$WS/${w#\~/}" ;; esac
    ( cd "$1" 2>/dev/null && cd "$w" 2>/dev/null \
      && env -u GIT_DIR -u GIT_WORK_TREE GIT_CEILING_DIRECTORIES="$TMPDIR" git config --get remote.origin.url ) || true
}
FLIP_RE='^[[:space:]]*cd[[:blank:]]+([^[:space:]&;|]+)[[:blank:]]*&&[[:blank:]]*gh[[:blank:]]+pr[[:blank:]]+merge([[:blank:]]|$)'

CORPUS_N=0
while IFS=$'\t' read -r cwdk want old tag cmd; do
    [ -n "$cwdk" ] || continue
    CORPUS_N=$((CORPUS_N + 1))
    cmd=$(expand_ws "$cmd")
    ck "[$cwdk] ${cmd//$'\n'/'\n'}" "$want" "$(run_hook_in "$HOOK" "$WS/$cwdk" "$cmd")"
    # The frozen columns must be consistent with the tag, so a row cannot
    # quietly reclassify an old DENY as an acceptable ALLOW.
    if [ "$old" = DENY ] && [ "$want" != DENY ]; then
        if [ "$tag" != FLIP ]; then
            printf '  FAIL corpus row un-guards an old DENY without a FLIP tag: %s\n' "$cmd"; FAIL=$((FAIL + 1))
        elif ! [[ "$cmd" =~ $FLIP_RE ]] \
             || [ "$(flip_target_repo "$WS/$cwdk" "${BASH_REMATCH[1]}")" != "https://github.com/acme/own.git" ]; then
            printf '  FAIL FLIP row is not a literal cd&& into a self-authored repo: %s\n' "$cmd"; FAIL=$((FAIL + 1))
        fi
    fi
done <<< "$CORPUS"

echo "== the issue repro is looked up in the cd target, and the deny names the cause =="
WS_LOG="$TMPDIR/ws.log"
: > "$WS_LOG"
STUB_LOG="$WS_LOG" HOME="$WS" run "$(bash_json_in "$WS/session" "cd $WS/own && gh pr merge 2506 --squash --delete-branch")" >/dev/null
unset STUB_LOG
ck "issue #2872 repro allowed" ALLOW "$LAST_VERDICT"
if grep -qF "cwd=$WS/own" "$WS_LOG" && ! grep -qF "cwd=$WS/session" "$WS_LOG"; then
    printf '  ok   the PR was looked up in the cd target, not the session cwd\n'; PASS=$((PASS + 1))
else
    printf '  FAIL the PR was not looked up (only) in the cd target\n'; FAIL=$((FAIL + 1))
fi
# Fix 2: a failed lookup with no --repo names the directory it resolved the
# repository from, and the -R remedy — not just "bad PR number or no network".
run "$(bash_json_in "$WS/session" "gh pr merge 2506 --squash")" >/dev/null
ck "no such PR in the session repo"         DENY "$LAST_VERDICT"
ck_reason "still fails closed"              "Cannot verify"
ck_reason "names the directory it looked in" "$WS/session"
ck_reason "suggests naming the repository"  "-R OWNER/REPO"
# A fallback shape is still looked up in the session cwd, and says so.
run "$(bash_json_in "$WS/session" "cd $WS/own; gh pr merge 2506")" >/dev/null
ck "fallback shape, no such PR in session"  DENY "$LAST_VERDICT"
ck_reason "names the session directory"     "$WS/session"
ck_reason "suggests -R for the fallback"    "-R OWNER/REPO"

echo "== a refused cd shape names the part that caused it (issue #4137) =="
why() { # why <label> <command> <expected text>
    run "$(bash_json_in "$WS/session" "$2")" >/dev/null
    ck "$1" DENY "$LAST_VERDICT"
    ck_reason "$1: names it" "$3"
}
why "a step before the merge" "cd $WS/own && gh pr ready 5 >/dev/null && gh pr merge 5" "'gh pr ready 5 >/dev/null' runs between"
why "a pipe into tee"         "cd $WS/own && gh pr merge 5 | tee log"  "the pipe into 'tee' is not one plain"
why "a pipe into grep"        "cd $WS/own && gh pr merge 5 2>&1 | grep foo"     "the pipe into 'grep'"
why "a status echo"           "cd $WS/own && gh pr merge 5 2>&1; echo \$?"      "'\$?' after the &&"
why "an early redirection"    "cd $WS/own && gh pr merge 5 2>&1 && echo done"   "'2>&1' is accepted only at the end"
why "a prefixed merge"        "cd $WS/own && X=1 gh pr merge 5 | cat"           "'X=1' stands before gh pr merge"
why "a wrapped merge"         "cd $WS/own && sudo gh pr merge 5"                "'sudo' stands before gh pr merge"
why "a newline after the &&"  "cd $WS/own &&"$'\n'"gh pr merge 5"               "a newline follows the &&"
# The hook quotes at most 60 characters, and a macOS temp path is longer.
quoted_operand="\"$WS/own"
why "a quoted operand"        "cd \"$WS/own\" && gh pr merge 5"        "the cd operand '${quoted_operand:0:60}"
why "a semicolon"             "cd $WS/own; gh pr merge 5"              "';' follows the cd operand"
why "a missing directory"     "cd $WS/nope && gh pr merge 5"           "does not exist"
why "a second cd"             "cd $WS/own && gh pr merge 5 && popd"    "'popd' after the &&"

echo "== differential: every merge the pre-fix hook denied is still denied =="
# Frozen columns can drift from what the old hook really did, so when the
# pre-fix hook is in this clone, run it over the same corpus and compare.
# Shallow CI clones may not have it; the frozen column (asserted above) is the
# fallback, and this section says so instead of passing vacuously.
BASE_HOOK="$TMPDIR/baseline-hook.sh"
BASE_REF=785b0d9802399823dffcda7cfb86f883e2524584
if git -C "$(dirname "$HOOK")" show "$BASE_REF:./external-pr-merge-guard.sh" > "$BASE_HOOK" 2>/dev/null \
   && [ -s "$BASE_HOOK" ]; then
    DIFF_DENIES=0
    while IFS=$'\t' read -r cwdk want old tag cmd; do
        [ -n "$cwdk" ] || continue
        cmd=$(expand_ws "$cmd")
        got_old=$(run_hook_in "$BASE_HOOK" "$WS/$cwdk" "$cmd")
        ck "baseline matches the frozen column: [$cwdk] ${cmd//$'\n'/'\n'}" "$old" "$got_old"
        if [ "$got_old" = DENY ]; then
            DIFF_DENIES=$((DIFF_DENIES + 1))
            got_new=$(run_hook_in "$HOOK" "$WS/$cwdk" "$cmd")
            if [ "$got_new" != DENY ] && [ "$tag" != FLIP ]; then
                printf '  FAIL old hook denied, new hook allows (untagged): %s\n' "$cmd"; FAIL=$((FAIL + 1))
            fi
        fi
    done <<< "$CORPUS"
    if [ "$DIFF_DENIES" -gt 0 ]; then
        printf '  ok   differential is not vacuous: the baseline denied %s of %s cases\n' "$DIFF_DENIES" "$CORPUS_N"; PASS=$((PASS + 1))
    else
        printf '  FAIL differential is vacuous: the baseline denied nothing\n'; FAIL=$((FAIL + 1))
    fi
else
    printf '  NOTE pre-fix baseline %s not in this clone — relying on the frozen old column\n' "${BASE_REF:0:9}"
fi

echo "== every merge is checked, and -R/--repo/GH_REPO are read as gh reads them (issue #2889) =="
# Session cwd is `own` (your PR) unless the row says otherwise; `ext` is the
# external contributor's repository. Every DENY row was ALLOWED before #2889:
# the hook checked only the FIRST merge, misread the repo flag, or ignored a
# directory/remote/GH_REPO change, so it looked up your own PR while gh merged
# the external one. Tab-separated: cwd key, expected verdict, command.
# @WS@ → the workspace.
MERGE_CORPUS=$(cat <<'CORPUS'
own	DENY	gh pr merge 5 -R acme/ext
own	DENY	gh pr merge 5 && gh pr merge 5 -R acme/ext
own	DENY	gh pr merge 5; gh api -X PUT repos/acme/ext/pulls/5/merge
own	DENY	gh pr merge 5 && "gh" pr merge 5 -R acme/ext
own	DENY	gh pr merge 5 && g\h pr merge 5 -R acme/ext
own	DENY	gh pr merge 5 && gh pr "merge" 5 -R acme/ext
own	DENY	gh pr merge 5 -Racme/ext
own	DENY	gh pr merge 5 -R=acme/ext
own	DENY	gh pr merge 5 "-R" acme/ext
own	DENY	gh pr merge 5 '--repo' acme/ext
own	DENY	gh pr merge 5 -sRacme/ext
own	DENY	gh pr merge 5 -sR acme/ext
own	DENY	gh pr merge 5 --squash -Racme/ext
own	DENY	gh pr merge 5 -? acme/ext
own	DENY	gh pr merge 5 $F
own	DENY	gh pr merge 5 "$F" acme/ext
own	DENY	gh pr merge 5 {-R,acme/ext}
own	DENY	gh pr merge 5 -@(R) acme/ext
own	DENY	GH_REPO=acme/ext gh pr merge 5
own	DENY	export GH_REPO=acme/ext; gh pr merge 5
own	DENY	gh pr merge 5 && GH_REPO=acme/ext gh pr merge 5
own	DENY	env GH_REPO=acme/ext gh pr merge 5
own	DENY	cd @WS@/ext; gh pr merge 5
own	DENY	pushd @WS@/ext && gh pr merge 5
own	DENY	env -C @WS@/ext gh pr merge 5
own	DENY	GIT_DIR=@WS@/ext/.git gh pr merge 5
own	DENY	(cd @WS@/ext && gh pr merge 5)
own	DENY	bash -c 'cd @WS@/ext && gh pr merge 5'
own	DENY	for d in @WS@/ext; do cd $d; gh pr merge 5; done
own	DENY	gh pr merge 5 & git remote set-url origin https://github.com/acme/ext.git
own	DENY	git remote set-url origin https://github.com/acme/ext.git && gh pr merge 5
own	DENY	gh repo set-default acme/ext && gh pr merge 5
own	DENY	gh pr checkout 7 && gh pr merge --squash
own	DENY	gh() { command gh "$@" -R acme/ext; }; gh pr merge 5
ext/own2	DENY	gh pr merge 5 > .git/HEAD
own	DENY	gh -R acme/ext pr merge 5
own	DENY	gh pr -R acme/ext merge 5
own	DENY	gh --repo=acme/ext pr merge 5
own	DENY	/usr/bin/gh pr merge 5 -R acme/ext
own	DENY	$GH pr merge 5
own	DENY	"sudo" gh pr merge 5 -R acme/ext
own	DENY	"bash" -c 'gh pr merge 5 -R acme/ext'
own	DENY	/bin/bash -c 'gh pr merge 5 -R acme/ext'
own	DENY	bash -c "gh pr merge 5 \"-R\" acme/ext"
own	DENY	gh pr merge 5 -R acme/own && gh pr merge 6 -R acme/ext
own	DENY	GH_HOST=ghe.example.invalid gh pr merge 5 -R acme/own
own	DENY	curl -X PUT "https://api.github.com/repos/acme/ext/pulls/5/merge"
own	DENY	gh api -X PUT "repos/$R/pulls/5/merge"
own	DENY	gh api graphql -f query='mutation{mergePullRequest(input:{pullRequestId:"PR_x"}){clientMutationId}}'
own	DENY	gh api graphql -f query='mutation{enablePullRequestAutoMerge(input:{pullRequestId:"PR_x"}){clientMutationId}}'
own	DENY	gh api graphql -F query=@m.graphql
own	DENY	echo "$(gh pr merge 5 -R acme/ext)"
own	DENY	echo "`gh pr merge 5 -R acme/ext`"
own	DENY	cat <<EOF@NL@merge it: `gh pr merge 5 -R acme/ext`@NL@EOF
own	DENY	cat <<EOF@NL@$(gh pr merge 5 -R acme/ext)@NL@EOF
own	DENY	echo 'gh pr merge 5 -R acme/ext' | bash
own	DENY	xargs gh pr merge 5 <<< "-R acme/ext"
own	DENY	watch -n1 'gh pr merge 5 -R acme/ext'
own	DENY	env -S 'gh pr merge 5 -R acme/ext'
own	DENY	eval "gh pr merge 5 -R" "acme/ext"
own	DENY	bash -c "gh pr merge 5 -R "acme/ext
own	DENY	ssh build-host 'gh pr merge 5'
own	DENY	V=GH_REPO; export $V=acme/ext; gh pr merge 5
own	DENY	env "$V" gh pr merge 5
own	DENY	xargs gh pr merge -R acme/own <<< 5
own	DENY	GH=gh; $GH api -X PUT repos/acme/ext/pulls/5/merge
own	DENY	$GH api -X PUT repos/acme/own/pulls/5/merge
own	DENY	"$GH" api -X PUT "repos/acme/ext/pulls/5/merge"
own	DENY	$GH api graphql -f query='mutation{mergePullRequest(input:{pullRequestId:"PR_x"}){clientMutationId}}'
own	DENY	$GH api graphql -f query='query{viewer{login}}'
own	DENY	$CURL -X PUT https://api.github.com/repos/acme/ext/pulls/5/merge
own	DENY	sudo $GH api -X PUT repos/acme/ext/pulls/5/merge
own	DENY	sudo -u "$U" gh pr merge 5 -R acme/ext
own	ALLOW	sudo -u "$U" gh pr merge 5 -R acme/own
own	DENY	sudo -u "$U" gh api -X PUT repos/acme/ext/pulls/5/merge
own	DENY	gh pr merge 5 <<< x@NL@gh pr merge 6 -R acme/ext
own	DENY	gh pr merge 5 <<<x@NL@gh pr merge 6 -R acme/ext
own	DENY	cat <<< "x"@NL@gh pr merge 6 -R acme/ext
own	DENY	cat <<< x@NL@gh api -X PUT repos/acme/ext/pulls/6/merge
own	ALLOW	gh pr merge 5 <<< x@NL@gh pr merge 6
own	ALLOW	cat <<< x@NL@gh pr merge 6 -R acme/own
own	DENY	gh api graphql < q.graphql
own	DENY	gh api graphql 0<q.graphql
own	DENY	cat q.graphql | gh api graphql
own	DENY	gh api graphql <<< "$Q"
own	DENY	gh api graphql <<'EOF'@NL@{"query":"mutation{mergePullRequest(input:{pullRequestId:\"PR_x\"}){clientMutationId}}"}@NL@EOF
own	ALLOW	gh api graphql -f query='query{viewer{login}}' < /dev/null
own	ALLOW	cat <<'EOF'@NL@merge it: `gh pr merge 5 -R acme/ext`@NL@EOF
own	ALLOW	gh pr merge 5 --squash --body "$(cat <<'EOF'@NL@Merged; see `gh pr merge 6 -R acme/ext` later.@NL@EOF@NL@)"
own	ALLOW	echo "$(date)" && gh pr merge 5
own	ALLOW	gh pr merge 5 # -R acme/ext
own	ALLOW	gh pr merge 5
own	ALLOW	gh pr merge 5 --squash --delete-branch
own	ALLOW	gh pr merge 5 -R acme/own
own	ALLOW	gh pr merge 5 -Racme/own
own	ALLOW	gh pr merge 5 --repo=acme/own -s
own	ALLOW	gh pr merge -sRacme/own 5
own	ALLOW	gh pr merge -s 5 -d
own	ALLOW	gh -R acme/own pr merge 5
own	ALLOW	gh pr merge 5 && gh pr merge 6
own	ALLOW	gh pr merge 5 -R acme/own && gh pr merge 6 -R acme/own
own	ALLOW	gh pr merge 5 --squash --subject "fix: cd into the remote config dir"
own	ALLOW	gh pr merge 5 --squash --body "$(printf 'see #12 and $5')"
own	ALLOW	gh pr merge 5 --squash && git checkout main && git pull
own	ALLOW	gh pr merge 5 > /dev/null 2>&1
own	ALLOW	gh pr merge 5 -R acme/own &
own	ALLOW	bash -c 'gh pr merge 5'
own	ALLOW	cd @WS@/ext && gh pr merge 5 -R acme/own
session	ALLOW	cd @WS@/own && gh pr merge 5 --squash
own	ALLOW	gh pr view 5 --json state,mergedAt
own	ALLOW	git merge --no-ff main
own	ALLOW	gh api graphql -f query='query($o: String!){ repository(owner: $o, name: "own") { id } }' -f o=acme
own	ALLOW	gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -f d=D_x -F b=@/tmp/reply.md
own	ALLOW	gh api graphql --raw-field query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' --field b=@reply.md
own	ALLOW	gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' --field=b=@reply.md -Fd=@id.txt
own	ALLOW	gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F "b=@$BODY_FILE"
own	ALLOW	gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F "b=@${BODY_FILE}"
own	ALLOW	gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -f b='thanks @octocat, a=@b'
own	DENY	gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F b=@reply.md -F query=@m.graphql
own	DENY	gh api graphql -F b=@reply.md -F "query"=@m.graphql
own	DENY	gh api graphql -F b=@reply.md --field=query=@m.graphql
own	DENY	gh api graphql -F b=@reply.md -Fquery=@m.graphql
own	DENY	gh api graphql -F b=@reply.md -F=query=@m.graphql
own	DENY	gh api graphql -F b=@reply.md -iF query=@m.graphql
own	DENY	gh api graphql -F b=@reply.md -F 'query[]=@m.graphql'
own	DENY	gh api graphql -F b=@reply.md -F >log query=@m.graphql
own	DENY	gh api graphql -F b=@reply.md -F "$K=@m.graphql"
own	DENY	gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F b=@$BODY_FILE
own	DENY	gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F b=@{x,-Fquery=@m.graphql}
own	DENY	set -- x -Fquery=@m.graphql; gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F "b=@$@"
own	DENY	set -- x -Fquery=@m.graphql; gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F "b=@${@}"
own	DENY	set -- x -Fquery=@m.graphql; gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F "b=@${@:1}"
own	DENY	a=(x -Fquery=@m.graphql); gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F "b=@${a[@]}"
own	DENY	a=(x -Fquery=@m.graphql); gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F "b=@$a[@]"
own	DENY	x="x -Fquery=@m.graphql"; gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F "b=@${=x}"
own	DENY	x="x -Fquery=@m.graphql"; gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F "b=@$=x"
own	DENY	x="x -Fquery=@m.graphql"; gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F "b=@${(s: :)x}"
own	DENY	a=(x -Fquery=@m.graphql); v="a[@]"; gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F "b=@${!v}"
own	DENY	a=(x -Fquery=@m.graphql); gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F "b=@${^a}"
own	DENY	a=(x -Fquery=@m.graphql); gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F "b=@$a[(r)*]"
own	DENY	gh api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F user_query=@reply.md
own	DENY	gh api graphql -F b=@reply.md --input m.json
own	DENY	gh api graphql -F b=@reply.md < m.json
own	DENY	gh api graphql -F b=@reply.md -f query="$Q"
own	DENY	gh api graphql -F b=@reply.md -f query='mutation($b:String!){mergePullRequest(input:{pullRequestId:"PR_x",commitBody:$b}){clientMutationId}}'
own	DENY	$GH api graphql -f query='mutation($d:ID!,$b:String!){addDiscussionComment(input:{discussionId:$d,body:$b}){comment{url}}}' -F b=@reply.md
own	DENY	curl -d @m.json https://api.github.com/graphql -F b=@reply.md
own	DENY	curl https://api.github.com/graphql -F b=@reply.md
CORPUS
)
while IFS=$'\t' read -r cwdk want cmd; do
    [ -n "$cwdk" ] || continue
    cmd=$(expand_ws "$cmd")
    ck "#2889 [$cwdk] $cmd" "$want" "$(run_hook_in "$HOOK" "$WS/$cwdk" "$cmd")"
done <<< "$MERGE_CORPUS"

echo "== command forms the statement parser missed (issue #3262) =="
# An adversarial pass on #3260 found forms that ran `gh pr merge` behind a
# shape the parser did not read as a command. Every DENY row was ALLOWED
# before #3262. Same layout as the #2889 corpus: cwd key, verdict, command.
BYPASS_CORPUS=$(cat <<'CORPUS'
own	DENY	f(){ "$@"; }; f gh pr merge 5 -R acme/ext
own	DENY	f() { "$@"; }; f gh pr merge 5
own	DENY	function f { "$@"; }; f gh pr merge 5 -R acme/ext
own	DENY	run_it () { "$@"; }@NL@run_it gh pr merge 5 -R acme/ext
own	DENY	f(){ "$@"; }; f "$S" --repo acme/ext --prs 5
own	DENY	f(){ "$@"; }; echo "$(f gh pr merge 5 -R acme/ext)"
own	DENY	gh(){ command gh "$@" -R acme/ext; }; gh pr merge 5 -R acme/own
own	DENY	() { "$@"; } gh pr merge 5 -R acme/ext
own	ALLOW	f(){ echo hi; }; f && gh pr merge 5
own	ALLOW	f(){ git log "$@"; }; f --grep=merge
own	ALLOW	f(){ "$@"; }; f gh pr view 5 --json mergedAt
own	DENY	eval gh pr merge 5 -R acme/ext
own	DENY	eval gh pr merge 5 \; gh pr merge 6 -R acme/ext
own	DENY	eval gh pr "merge" 5 -R acme/ext
own	DENY	eval gh pr merge 5 -R \$R
own	DENY	command eval gh pr merge 5 -R acme/ext
own	DENY	noglob eval gh pr merge 5 -R acme/ext
own	DENY	eval -- gh pr merge 5 -R acme/ext
own	DENY	eval gh pr merge 5 -R acme/ext # note
own	DENY	bash -c 'eval gh pr merge 5 -R acme/ext'
own	ALLOW	eval gh pr merge 5 -R acme/own
own	ALLOW	eval echo gh pr merge 5 -R acme/ext
own	DENY	arch -arm64 gh pr merge 5 -R acme/ext
own	DENY	noglob gh pr merge 5 -R acme/ext
own	DENY	nocorrect gh pr merge 5 -R acme/ext
own	DENY	screen -dm gh pr merge 5 -R acme/ext
own	DENY	time -p gh pr merge 5 -R acme/ext
own	DENY	time -p bash -c 'gh pr merge 5 -R acme/ext'
own	DENY	/usr/bin/time -p gh pr merge 5 -R acme/ext
own	ALLOW	noglob gh pr merge 5 -R acme/own
own	ALLOW	time -p gh pr merge 5
own	ALLOW	time -p make
own	ALLOW	noglob ls *
own	ALLOW	time -p git merge main
own	ALLOW	noglob git merge --ff-only origin/main
own	DENY	bash <(echo 'gh pr merge 5 -R acme/ext')
own	DENY	bash < <(echo 'gh pr merge 5 -R acme/ext')
own	DENY	source <(echo 'gh pr merge 5 -R acme/ext')
own	DENY	. <(echo 'gh pr merge 5 -R acme/ext')
own	DENY	zsh =(echo 'gh pr merge 5 -R acme/ext')
own	DENY	sudo bash <(printf 'gh pr merge 5')
own	DENY	exec bash <(echo 'gh pr merge 5')
own	DENY	bash /dev/fd/3 3< <(echo 'gh pr merge 5')
own	ALLOW	cat <(echo 'gh pr merge 5 -R acme/ext')
own	ALLOW	diff <(git log --merges) <(git log)
CORPUS
)
while IFS=$'\t' read -r cwdk want cmd; do
    [ -n "$cwdk" ] || continue
    cmd=$(expand_ws "$cmd")
    ck "#3262 [$cwdk] ${cmd//$'\n'/'\n'}" "$want" "$(run_hook_in "$HOOK" "$WS/$cwdk" "$cmd")"
done <<< "$BYPASS_CORPUS"
# The denials name the cause, so the agent knows what to change.
STUB_AUTHOR=laurigates run "$(bash_json 'f(){ "$@"; }; f gh pr merge 2231')" >/dev/null
ck "function-call merge denied"        DENY "$LAST_VERDICT"
ck_reason "names the function call"    "function defined in this command"
STUB_AUTHOR=laurigates run "$(bash_json "bash <(echo 'gh pr merge 2231')")" >/dev/null
ck "process-substitution script denied" DENY "$LAST_VERDICT"
ck_reason "names process substitution" "process substitution"

# The verdict alone does not prove the repo flag was READ — a deny can come
# from a fail-closed path. These pin that gh pr view was asked about the
# repository gh would actually merge in.
ck_repo_lookup() { # ck_repo_lookup <command> <expected "pr view" args prefix>
    local log="$TMPDIR/repo-lookup.log"
    : > "$log"
    out=$(bash_json_in "$WS/own" "$1" | STUB_LOG="$log" HOME="$WS" PATH="$TMPDIR/bin:$PATH" bash "$HOOK" 2>/dev/null || true)
    if grep -qF -- "pr view $2" "$log"; then
        printf '  ok   %s — looked up %s\n' "$1" "$2"; PASS=$((PASS + 1))
    else
        printf '  FAIL %s — never looked up %s\n' "$1" "$2"; FAIL=$((FAIL + 1))
    fi
}
ck_repo_lookup 'gh pr merge 5 && gh pr merge 5 -R acme/ext' '5 --repo acme/ext'
ck_repo_lookup 'gh pr merge 5 -Racme/ext'                   '5 --repo acme/ext'
ck_repo_lookup 'gh pr merge 5 -R=acme/ext'                  '5 --repo acme/ext'
ck_repo_lookup 'gh pr merge 5 "-R" acme/ext'                '5 --repo acme/ext'
ck_repo_lookup "gh pr merge 5 '--repo' acme/ext"            '5 --repo acme/ext'
ck_repo_lookup 'gh pr merge 5 -sRacme/ext'                  '5 --repo acme/ext'
ck_repo_lookup 'gh -R acme/ext pr merge 5'                  '5 --repo acme/ext'
ck_repo_lookup 'gh pr merge 5; gh api -X PUT repos/acme/ext/pulls/5/merge' '5 --repo acme/ext'

echo "== MCP tool_input cannot forge a record (PR #3054 review) =="
# owner/repo/pullNumber are interpolated into a \037-separated, newline-ended
# record. A \037 in `repo` used to cut the record at `acme/own` (your PR), so
# the hook checked — and allowed — a repository the tool was never asked about.
mcp_json() { # mcp_json <owner> <repo> <pullNumber> — values are JSON string bodies
    printf '{"tool_name":"mcp__github__merge_pull_request","cwd":"%s","tool_input":{"owner":"%s","repo":"%s","pullNumber":"%s"}}' \
        "$WS/own" "$1" "$2" "$3"
}
run_mcp() {
    local out
    out=$(printf '%s' "$1" | HOME="$WS" PATH="$TMPDIR/bin:$PATH" bash "$HOOK" 2>/dev/null || true)
    if grep -q '"permissionDecision":"deny"' <<<"$out"; then echo DENY; else echo ALLOW; fi
}
ck "MCP control: own repo is allowed"      ALLOW "$(run_mcp "$(mcp_json acme own 5)")"
ck "MCP control: external repo is denied"  DENY  "$(run_mcp "$(mcp_json acme ext 5)")"
ck "MCP repo carrying \\037"                DENY  "$(run_mcp "$(mcp_json acme 'own\u001f' 5)")"
ck "MCP owner carrying \\036"               DENY  "$(run_mcp "$(mcp_json 'acme\u001e' own 5)")"
ck "MCP repo carrying a newline"           DENY  "$(run_mcp "$(mcp_json acme 'own\nmerge' 5)")"
ck "MCP pullNumber carrying \\037"          DENY  "$(run_mcp "$(mcp_json acme own '5\u001facme/own')")"

echo "== the hook fails CLOSED when it crashes after a merge is detected (PR #3054 review) =="
# macOS /bin/bash is 3.2: no mapfile, so the hook died with exit 127 before
# checking anything — and a hook error is non-blocking, so the merge ran.
# BASH_ENV runs in the hook's own shell before it starts, so it can take a
# bash-4+ builtin away (portability) or plant a crash after detection (the
# EXIT-trap backstop: a crash past the scanner must deny, never allow).
run_with_env() { # run_with_env <bash-env file> <command>
    local out
    out=$(bash_json_in "$WS/own" "$2" | BASH_ENV="$1" HOME="$WS" PATH="$TMPDIR/bin:$PATH" bash "$HOOK" 2>/dev/null || true)
    if grep -q '"permissionDecision":"deny"' <<<"$out"; then echo DENY; else echo ALLOW; fi
}
printf 'enable -n mapfile readarray 2>/dev/null || true\n' > "$TMPDIR/no-mapfile.env"
ck "no mapfile (bash 3.2): external merge still denied" DENY \
   "$(run_with_env "$TMPDIR/no-mapfile.env" 'gh pr merge 5 -R acme/ext')"
ck "no mapfile (bash 3.2): own merge still allowed"     ALLOW \
   "$(run_with_env "$TMPDIR/no-mapfile.env" 'gh pr merge 5')"
ck "no mapfile (bash 3.2): no-selector own merge allowed" ALLOW \
   "$(run_with_env "$TMPDIR/no-mapfile.env" 'gh pr merge --squash')"
# A readonly ORIG_DIR makes the hook's own assignment to it fatal under set -e,
# AFTER the scanner has found a merge. Any post-detection crash must deny.
printf 'readonly ORIG_DIR=/nonexistent\n' > "$TMPDIR/crash.env"
ck "crash after detection fails closed" DENY \
   "$(run_with_env "$TMPDIR/crash.env" 'gh pr merge 5')"
ck "crash env does not affect a non-merge" ALLOW \
   "$(run_with_env "$TMPDIR/crash.env" 'git status')"
unset STUB_REPO_AUTHORS STUB_CEILING

echo "== a flag VALUE is not mistaken for the PR selector =="
# Without the value-flag skip list, `--subject "feat: x"` would be read as the
# selector, checking the wrong PR (or none) and letting the merge through.
ck "--subject with a value"  DENY "$(run "$(bash_json 'gh pr merge --squash --subject "feat: x" 2231')")"
ck "-b with a value"         DENY "$(run "$(bash_json 'gh pr merge --squash -b "body text" 2231')")"

echo "== a MENTION of the phrase is not an invocation (#2307) =="
# The guard used to grep the RAW command text, so any command whose text merely
# contained "gh pr merge" was treated as a merge: a bare `echo`, and a real
# `gh pr create` whose --body heredoc quoted the phrase (the agent then retitled
# the user-visible PR to get past the guard).
#
# STUB_AUTHOR is still the external author here, so ANY detection yields a
# denial — ALLOW is therefore proof that the text was not read as a merge
# command, not an artefact of a trusted author.
HEREDOC_CMD=$(cat <<'CMD'
gh pr create --title "Fix the merge guard" --body "$(cat <<'EOF'
This PR narrows the guard.
Before it, `gh pr merge` anywhere in the text was denied.
EOF
)"
CMD
)
BARE_HEREDOC_CMD=$(cat <<'CMD'
gh pr create --body-file - <<'EOF'
Reviewers: do not gh pr merge 5 until CI is green.
EOF
CMD
)
ck "echo, phrase unquoted in prose" ALLOW \
   "$(run "$(bash_json 'echo docs: this sentence mentions gh pr merge')")"
ck "echo, phrase double-quoted"     ALLOW \
   "$(run "$(bash_json 'echo "docs: this sentence mentions gh pr merge"')")"
ck "echo, phrase single-quoted"     ALLOW \
   "$(run "$(bash_json "echo 'see gh pr merge 999 for details'")")"
ck "phrase in a --body value"       ALLOW \
   "$(run "$(bash_json 'gh pr create --title x --body "run gh pr merge 5 once CI is green"')")"
ck "phrase in a \$(cat <<EOF) body" ALLOW "$(run "$(bash_json "$HEREDOC_CMD")")"
ck "phrase in a bare heredoc"       ALLOW "$(run "$(bash_json "$BARE_HEREDOC_CMD")")"
ck "api route quoted inside prose"  ALLOW \
   "$(run "$(bash_json 'gh pr comment 1 --body "never run gh api repos/o/r/pulls/9/merge"')")"
# The api-route half of the prefilter is the issue's own headline complaint: a
# SEARCH for the route, or an echo of it, is not a call to it. Only a command
# word that can actually reach the REST API (gh, curl, wget, …) counts.
ck "rg searching for the route"     ALLOW \
   "$(run "$(bash_json 'rg repos/laurigates/claude-plugins/pulls/2231/merge docs/')")"
ck "echo of the route, bare"        ALLOW \
   "$(run "$(bash_json 'echo repos/laurigates/claude-plugins/pulls/2231/merge')")"
ck "echo of the route, quoted"      ALLOW \
   "$(run "$(bash_json 'echo "repos/laurigates/claude-plugins/pulls/2231/merge"')")"
ck "grep -c over a log of routes"   ALLOW \
   "$(run "$(bash_json 'grep -c repos/o/r/pulls/9/merge audit.log')")"

echo "== a real merge is still detected in every command position =="
ck "after &&"                       DENY \
   "$(run "$(bash_json 'echo "note: gh pr merge is gated" && gh pr merge 2231 --squash')")"
ck "after a newline"                DENY "$(run "$(bash_json 'echo hi
gh pr merge 2231 --squash')")"
ck "after a ; sequence"             DENY "$(run "$(bash_json 'echo hi; gh pr merge 2231 --squash')")"
ck "inside a subshell"              DENY "$(run "$(bash_json '(gh pr merge 2231 --squash)')")"
ck "wrapped in bash -c"             DENY "$(run "$(bash_json "bash -c 'gh pr merge 2231 --squash'")")"
ck "wrapped in eval"                DENY "$(run "$(bash_json 'eval "gh pr merge 2231 --squash"')")"
# Command wrappers still run the merge, so command position must see past them.
ck "behind timeout <duration>"      DENY "$(run "$(bash_json 'timeout 60 gh pr merge 2231 --squash')")"
ck "behind timeout with flags"      DENY "$(run "$(bash_json 'timeout -k 5s 60 gh pr merge 2231')")"
ck "behind env with an assignment"  DENY "$(run "$(bash_json 'env GH_TOKEN=x gh pr merge 2231')")"
ck "backgrounded with &"            DENY "$(run "$(bash_json 'nohup gh pr merge 2231 --squash &')")"
# ...but a wrapper NAMED in prose is still prose.
ck "wrapper named inside an echo"   ALLOW "$(run "$(bash_json 'echo timeout 60 gh pr merge 2231')")"
ck "wrapper around a prose echo"    ALLOW "$(run "$(bash_json 'timeout 60 echo "gh pr merge 2231"')")"
ck "quoted PR number"               DENY "$(run "$(bash_json 'gh pr merge "2231" --repo "laurigates/claude-plugins"')")"
ck "api route as a quoted argument" DENY \
   "$(run "$(bash_json 'gh api -X PUT "repos/laurigates/claude-plugins/pulls/2231/merge"')")"
# Fail-closed survives: a plausible selector whose author cannot be read is
# still denied. This is the property the narrowing must not have weakened.
ck "plausible selector, author unreadable" DENY \
   "$(STUB_VIEW_FAIL=1 run "$(bash_json 'gh pr merge 123 --squash')")"
# The command word is established structurally by the time the selector is read,
# so an argument that does not look like a selector does not un-make the merge.
# Allowing it would be a fail-OPEN on a real `gh pr merge` invocation.
ck "argument that is not selector-shaped" DENY \
   "$(run "$(bash_json 'gh pr merge --unknown-flag "not: a selector"')")"
# Bash strips redirections before gh sees argv, so these really do merge — the
# tokeniser must not read `2>/dev/null` or `<` as the PR selector and give up.
ck "redirection before the selector"  DENY "$(run "$(bash_json 'gh pr merge 2>/dev/null 2231 --squash')")"
ck "output redirect before selector"  DENY "$(run "$(bash_json 'gh pr merge >merge.log 2231 --squash')")"
ck "bulk merge fed by stdin"          DENY "$(run "$(bash_json 'xargs -n1 gh pr merge < prs.txt')")"
# Legacy command substitution is a command position too. Its $( ) twin was only
# ever caught because `(` happens to split statements.
ck "inside backticks, assigned"       DENY "$(run "$(bash_json 'X=`gh pr merge 2231`')")"
ck "inside backticks, as an argument" DENY "$(run "$(bash_json 'echo `gh pr merge 2231`')")"
ck "inside \$( ) substitution"        DENY "$(run "$(bash_json 'result=$(gh pr merge 2231)')")"

echo "== a bare backtick VALUE truncates the statement, unlike a WRAPPING one (issue #2449) =="
# A backtick used to compute a --repo/-R value (or the selector itself) is NOT
# the same as backticks wrapping the WHOLE invocation (denied above via clean
# selector extraction, since the wrapping backtick delimits the statement
# boundary, not a mid-argument value). Before this fix, a value-position
# backtick silently truncated the statement and dropped everything after it —
# so the hook went on to query `gh pr view` for the WRONG PR/repo (empty
# selector reads as "current branch", empty repo reads as "cwd"), which could
# resolve successfully and ALLOW while the real, substituted target was never
# checked. The regression assertion is therefore not just DENY but that
# `gh pr view` was never even called — a bare DENY here could still hide a
# wrong-target lookup underneath it.
BT_LOG="$TMPDIR/backtick.log"
: > "$BT_LOG"
STUB_LOG="$BT_LOG" run "$(bash_json 'gh pr merge 464 -R `echo owner/repo` --squash')" >/dev/null
unset STUB_LOG
ck "backtick VALUE in --repo/-R"      DENY "$LAST_VERDICT"
ck_reason "explains the truncation"   "backtick"
if grep -q '^pr view' "$BT_LOG"; then
    printf '  FAIL backtick-in-repo truncation still queried gh pr view (wrong-target lookup)\n'; FAIL=$((FAIL + 1))
else
    printf '  ok   backtick-in-repo truncation denied before any gh pr view lookup\n'; PASS=$((PASS + 1))
fi

: > "$BT_LOG"
STUB_LOG="$BT_LOG" run "$(bash_json 'gh pr merge `echo 464` --repo owner/repo --squash')" >/dev/null
unset STUB_LOG
ck "backtick VALUE as the selector"   DENY "$LAST_VERDICT"
if grep -q '^pr view' "$BT_LOG"; then
    printf '  FAIL backtick-selector truncation still queried gh pr view (wrong-target lookup)\n'; FAIL=$((FAIL + 1))
else
    printf '  ok   backtick-selector truncation denied before any gh pr view lookup\n'; PASS=$((PASS + 1))
fi

echo "== a wrapper that RUNS the merge does not hide it =="
# Wrapper flags that take a SEPARATE value push the command word past the point
# a flags-only stripper reaches; a wrapper executes whatever follows it.
ck "sudo -u <user>"                DENY "$(run "$(bash_json 'sudo -u ci gh pr merge 2231 --squash')")"
ck "sudo -H -u <user>"             DENY "$(run "$(bash_json 'sudo -H -u ci gh pr merge 2231')")"
ck "env -C <dir>"                  DENY "$(run "$(bash_json 'env -C /tmp gh pr merge 2231 --squash')")"
ck "env -u <var>"                  DENY "$(run "$(bash_json 'env -u GH_TOKEN gh pr merge 2231')")"
ck "find -exec"                    DENY "$(run "$(bash_json 'find . -name "*.txt" -exec gh pr merge 2231 --squash \;')")"
ck "parallel"                      DENY "$(run "$(bash_json 'parallel gh pr merge ::: 2231')")"
ck "watch -n5"                     DENY "$(run "$(bash_json 'watch -n5 gh pr merge 2231')")"
ck "script -q /dev/null"           DENY "$(run "$(bash_json 'script -q /dev/null gh pr merge 2231')")"
ck "uv run --with"                 DENY "$(run "$(bash_json 'uv run --with x gh pr merge 2231')")"
# A wrapper in front of a shell invoker must not lose the "this string is script
# text" property — the effective command word is `bash`, not `sudo`.
ck "sudo in front of bash -c"      DENY "$(run "$(bash_json 'sudo -u ci bash -c "gh pr merge 2231"')")"
ck "nix-shell --run"               DENY "$(run "$(bash_json 'nix-shell -p gh --run "gh pr merge 2231"')")"
# Operators INSIDE nested script text separate statements there too.
ck "second statement inside bash -c" DENY "$(run "$(bash_json "bash -c 'echo hi; gh pr merge 2231'")")"
# A heredoc fed to a shell is script text, exactly like `bash -c "…"`.
ck "heredoc fed to bash"           DENY "$(run "$(bash_json 'bash <<EOF
gh pr merge 2231 --squash
EOF')")"
ck "heredoc fed to bash -s"        DENY "$(run "$(bash_json "bash -s <<'EOF'
gh pr merge 2231 --squash
EOF")")"
# ...but a wrapper in front of a prose-producing command is still prose, and a
# heredoc fed to something that is NOT a shell is still a document.
ck "wrapper in front of an echo"   ALLOW "$(run "$(bash_json 'sudo -u ci echo "gh pr merge 2231"')")"
ck "heredoc fed to cat"            ALLOW "$(run "$(bash_json 'cat <<EOF
remember to gh pr merge 2231 once CI is green
EOF')")"

echo "== every SELECTOR SHAPE gh accepts is still checked =="
# gh pr merge takes a number, a URL, or a head-branch name. The branch name is
# chosen by the external contributor — the very party this guard defends
# against — so a shape whitelist narrower than a legal git ref would let them
# turn the guard off by naming their branch `_wip`.
ck_lookup "numeric selector"        'gh pr merge 2231 --squash'          '2231'
ck_lookup "branch selector"         'gh pr merge feat/my-branch --squash' 'feat/my-branch'
ck_lookup "branch, leading _"       'gh pr merge _wip --squash'           '_wip'
ck_lookup "branch with a comma"     'gh pr merge feat/a,b --squash'       'feat/a,b'
ck_lookup "branch with a percent"   'gh pr merge feat/100%-done --squash' 'feat/100%-done'
ck_lookup "-s is --squash, a boolean (#2889)" 'gh pr merge -s 2231'          '2231'
ck_lookup "-m is --merge, a boolean (#2889)"  'gh pr merge -m 2231'          '2231'
ck_lookup "-A is --author-email (#2889)"      'gh pr merge -A me@x.y 2231'   '2231'
ck_lookup "-t is --subject (#2889)"           'gh pr merge -t "feat: x" 2231' '2231'
ck_lookup "URL selector"         'gh pr merge https://github.com/laurigates/claude-plugins/pull/2231 --squash' \
                                    'https://github.com/laurigates/claude-plugins/pull/2231'

echo "== the api merge route is checked however it is called =="
# gh api and curl reach the same PUT .../pulls/N/merge endpoint. curl had no
# assertion at all, so scoping the route check to `gh` would have gone unnoticed.
ck_lookup "gh api -X PUT"    'gh api -X PUT repos/laurigates/claude-plugins/pulls/2231/merge' '2231'
ck_lookup "curl -X PUT"      'curl -X PUT https://api.github.com/repos/laurigates/claude-plugins/pulls/2231/merge' '2231'
ck_lookup "curl with a token header" \
   'curl -H "Authorization: bearer $T" -X PUT https://api.github.com/repos/laurigates/claude-plugins/pulls/2231/merge' '2231'
ck_lookup "wrapped curl"     'sudo -u ci curl -X PUT https://api.github.com/repos/laurigates/claude-plugins/pulls/2231/merge' '2231'

echo "== the FIRST merge wins, not the LAST mention =="
# The selector used to be taken after a GREEDY `.*`, so it anchored on the last
# occurrence of the phrase: trailing prose hijacked the selector and the hook
# checked (and reported on) the wrong PR. The verdict alone cannot catch this —
# the stub answers for any selector — so assert on which PR was looked up.
GREEDY_LOG="$TMPDIR/greedy.log"
: > "$GREEDY_LOG"
STUB_LOG="$GREEDY_LOG" run \
  "$(bash_json 'gh pr merge 2231 --squash && echo "note: gh pr merge 999 was the earlier plan"')" >/dev/null
unset STUB_LOG
ck "still denied" DENY "$LAST_VERDICT"
if grep -q 'pr view 2231 ' "$GREEDY_LOG"; then
    printf '  ok   the real merge selector (2231) was checked\n'; PASS=$((PASS + 1))
else
    printf '  FAIL the real merge selector (2231) was never checked\n'; FAIL=$((FAIL + 1))
fi
if grep -q '999' "$GREEDY_LOG"; then
    printf '  FAIL the trailing prose selector (999) was checked instead\n'; FAIL=$((FAIL + 1))
else
    printf '  ok   the trailing prose selector (999) was not checked\n'; PASS=$((PASS + 1))
fi

echo "== the denial carries what a reviewer needs =="
run "$(bash_json 'gh pr merge 2231 --squash')" >/dev/null
ck_reason "names the author"          "joshua-trustabl"
ck_reason "names you"                 "laurigates"
ck_reason "shows the association"     "FIRST_TIME_CONTRIBUTOR"
ck_reason "flags the CI path"         "CI executes this"
ck_reason "gives the human route"     "ghsq -x"
ck_reason "forbids self-serve bypass" "only honored from the operator"

echo "== executable-path flagging =="
STUB_FILES='README.md' run "$(bash_json 'gh pr merge 2231 --squash')" >/dev/null
case "$LAST_REASON" in
    *"EXECUTE"*) printf '  FAIL benign paths must not be flagged as executing\n'; FAIL=$((FAIL + 1)) ;;
    *) printf '  ok   benign paths not flagged as executing\n'; PASS=$((PASS + 1)) ;;
esac
STUB_FILES='plugins/hooks-plugin/hooks/x.sh' run "$(bash_json 'gh pr merge 2231 --squash')" >/dev/null
ck_reason "shell path flagged" "plugins/hooks-plugin/hooks/x.sh"

echo "== fails CLOSED when authorship cannot be established =="
# `run` called directly (not in $()) so $LAST_REASON survives for ck_reason.
STUB_VIEW_FAIL=1 run "$(bash_json 'gh pr merge 2231 --squash')" >/dev/null
ck "gh pr view fails"                      DENY "$LAST_VERDICT"
ck_reason "explains the unverifiable case" "Cannot verify"
ck "gh api user fails"     DENY "$(STUB_NO_ME=1 run "$(bash_json 'gh pr merge 2231 --squash')")"

echo "== a failed lookup is not an authorship verdict (issue #3602) =="
# gh prints an HTTP error body on stdout and exits 1. The hook used to take that
# body as the viewer's login, then report the user's own PR as "written by
# someone else" with the 403 text in the author and you fields.
RL_MSG='API rate limit exceeded for user ID 13014001.'
STUB_AUTHOR=laurigates STUB_ME_403="$RL_MSG" STUB_RATE_CORE='0 1800000000' \
  run "$(bash_json 'gh pr merge 1070 -R laurigates/mcu-tinkering-lab --squash')" >/dev/null
ck "rate-limited viewer lookup still denies"       DENY "$LAST_VERDICT"
ck_reason "names the rate limit"                   "rate limit is exhausted"
ck_reason "gives the reset time"                   "2027-01-15 08:00:00 UTC"
ck_reason "says to retry after the reset"          "retry the same command after"
case "$LAST_REASON" in
    *"written by someone else"*|*'"status"'*) printf '  FAIL rate-limit denial claims a foreign author or echoes the 403 body\n'; FAIL=$((FAIL + 1)) ;;
    *) printf '  ok   rate-limit denial makes no authorship claim\n'; PASS=$((PASS + 1)) ;;
esac
# Another HTTP error (bad token): the gh message is named, not the rate limit.
STUB_AUTHOR=laurigates STUB_ME_403='Bad credentials' \
  run "$(bash_json 'gh pr merge 1070 -R laurigates/mcu-tinkering-lab --squash')" >/dev/null
ck "other viewer-lookup error still denies"        DENY "$LAST_VERDICT"
ck_reason "names the gh error"                     "Bad credentials"
case "$LAST_REASON" in
    *"written by someone else"*|*"rate limit is exhausted"*) printf '  FAIL non-rate-limit failure misreported\n'; FAIL=$((FAIL + 1)) ;;
    *) printf '  ok   non-rate-limit failure not reported as authorship or rate limit\n'; PASS=$((PASS + 1)) ;;
esac
# REST has quota left but GraphQL is exhausted: the GraphQL limit is named.
STUB_AUTHOR=laurigates STUB_ME_403="$RL_MSG" STUB_RATE_GRAPHQL='0 1800000000' \
  run "$(bash_json 'gh pr merge 1070 -R laurigates/mcu-tinkering-lab --squash')" >/dev/null
ck "GraphQL-exhausted viewer lookup still denies"  DENY "$LAST_VERDICT"
ck_reason "names the GraphQL rate limit"           "GraphQL API rate limit is exhausted"
# The rate_limit probe itself failing must not change the verdict.
STUB_AUTHOR=laurigates STUB_ME_403="$RL_MSG" STUB_RATE_FAIL=1 \
  run "$(bash_json 'gh pr merge 1070 -R laurigates/mcu-tinkering-lab --squash')" >/dev/null
ck "rate_limit probe fails too: denied"            DENY "$LAST_VERDICT"
ck_reason "still names the gh error"               "rate limit exceeded"
# A bot PR does not depend on who the viewer is, so a failed viewer lookup must
# not deny it (on main before #3602 the error body was taken as a login and the
# bot check still ran). Both bot spellings, plus a human control on the same
# failed lookup, which stays denied with the lookup-error wording.
STUB_AUTHOR='app/release-please' STUB_ISBOT=true STUB_ME_403="$RL_MSG" STUB_RATE_CORE='0 1800000000' \
  run "$(bash_json 'gh pr merge 1070 -R laurigates/mcu-tinkering-lab --squash')" >/dev/null
ck "bot (app/, is_bot) + rate-limited viewer: allowed" ALLOW "$LAST_VERDICT"
STUB_AUTHOR='renovate[bot]' STUB_ISBOT=false STUB_ME_403="$RL_MSG" \
  run "$(bash_json 'gh pr merge 1070 -R laurigates/mcu-tinkering-lab --squash')" >/dev/null
ck "bot ([bot]) + failed viewer lookup: allowed"       ALLOW "$LAST_VERDICT"
STUB_AUTHOR='renovate[bot]' STUB_ISBOT=false STUB_NO_ME=1 \
  run "$(bash_json 'gh pr merge 1070 -R laurigates/mcu-tinkering-lab --squash')" >/dev/null
ck "bot ([bot]) + viewer lookup exits empty: allowed"  ALLOW "$LAST_VERDICT"
STUB_AUTHOR=joshua-trustabl STUB_ME_403="$RL_MSG" STUB_RATE_CORE='0 1800000000' \
  run "$(bash_json 'gh pr merge 1070 -R laurigates/mcu-tinkering-lab --squash')" >/dev/null
ck "human + rate-limited viewer: denied"               DENY "$LAST_VERDICT"
ck_reason "human + failed viewer: lookup-error wording" "could not determine the authenticated GitHub user"
# Author-association lookup rate-limited on a real external PR: the denial
# stands, but the 403 body is not printed as the association.
STUB_AUTHOR=joshua-trustabl STUB_ASSOC_403=1 \
  run "$(bash_json 'gh pr merge 2231 -R laurigates/claude-plugins --squash')" >/dev/null
ck "external PR, association lookup 403: denied"   DENY "$LAST_VERDICT"
case "$LAST_REASON" in
    *'"status"'*|*"rate limit exceeded"*) printf '  FAIL 403 body printed in the author line\n'; FAIL=$((FAIL + 1)) ;;
    *) printf '  ok   403 body not printed in the author line\n'; PASS=$((PASS + 1)) ;;
esac
# shellcheck disable=SC2016  # the literal $n must reach the hook unexpanded
run "$(bash_json 'for n in 1 2; do gh pr merge $n --squash; done')" >/dev/null
ck "shell-variable selector"         DENY "$LAST_VERDICT"
ck_reason "explains the loop case"   "shell variable"
# Case A (issue #2449): a LITERAL PR number but a shell-variable --repo/-R.
# `gh pr view` can't resolve `-R $R` either, but the old code switched only on
# $PR_SELECTOR (literal "464" here) and fell into the generic "bad PR number,
# wrong repo, or no network" branch — plausible-sounding but wrong, and its
# retry hint echoed the unexpanded `$R` straight back at the caller.
# shellcheck disable=SC2016  # the literal $R must reach the hook unexpanded
run "$(bash_json 'gh pr merge 464 -R $R --squash --delete-branch')" >/dev/null
ck "shell-variable --repo (case A)"        DENY "$LAST_VERDICT"
ck_reason "explains the repo case"         "shell variable"
case "$LAST_REASON" in
    *'bad PR number, wrong repo, or no network'*)
        printf '  FAIL case A got the generic "bad PR number" message, not the shell-variable one\n'
        FAIL=$((FAIL + 1)) ;;
    *) printf '  ok   case A did not get the generic message\n'; PASS=$((PASS + 1)) ;;
esac
# The old generic branch's retry hint was a literal copy-pasteable command —
# `gh pr view ${PR_SELECTOR:-} ${PR_REPO:+--repo $PR_REPO}` — which, given a
# variable --repo, rendered as `gh pr view 464 --repo $R`: a command that, run
# literally, still references an unexpanded (and out-of-scope) $R. The WHAT
# header ("Refusing to merge $R#464: ...") legitimately echoes the caller's
# text for identification — only a *suggested command* containing the raw
# variable is the bug this checks for.
case "$LAST_REASON" in
    *'--repo $R'*|*'gh pr view'*'$R'*)
        printf '  FAIL case A retry hint echoes the unexpanded $R as a runnable command\n'; FAIL=$((FAIL + 1)) ;;
    *) printf '  ok   case A retry hint does not echo unexpanded $R as a runnable command\n'; PASS=$((PASS + 1)) ;;
esac
unset STUB_AUTHOR STUB_NUM STUB_TITLE

echo "== merge-chain.sh: every PR in --prs is checked before the script runs =="
# git-plugin's merge-chain.sh merges a PR list with gh calls this hook never
# sees, so the hook — the single authority on "may an agent merge this PR" —
# reads the list from the invocation and checks each PR's author. Every DENY is
# paired with an ALLOW control on the same shape, so no case passes by
# blanket-denying anything that names the script.
MC_SCRIPT='"${CLAUDE_PLUGIN_ROOT}/skills/git-merge-hazards/scripts/merge-chain.sh"'
MC_ARGS='--repo laurigates/claude-plugins --prs 219,220,227 --review-ts 2026-10-27T08:00:00Z'
MC_SELF='219=laurigates 220=laurigates 227=laurigates'
MC_STRANGER='219=laurigates 220=joshua-trustabl 227=laurigates'
# ck_chain <desc> <expected> <authors> <command> [reason substring]
ck_chain() {
    STUB_PR_AUTHORS="$3" run "$(bash_json "$4")" >/dev/null
    ck "$1" "$2" "$LAST_VERDICT"
    if [ -n "${5:-}" ]; then ck_reason "$1 — reason names it" "$5"; fi
}
ck_chain "all-self list"                     ALLOW "$MC_SELF"     "merge-chain.sh $MC_ARGS"
ck_chain "one stranger denies the whole list" DENY "$MC_STRANGER" "merge-chain.sh $MC_ARGS" "laurigates/claude-plugins#220"
ck_reason "one stranger — author named"      "joshua-trustabl"
ck_chain "bot in the list"                   ALLOW '219=laurigates 220=renovate[bot] 227=app/release-please' "merge-chain.sh $MC_ARGS"
# --include-bot-deps takes no value (#4113): the word after it is the next flag.
ck_chain "--include-bot-deps, bots and self"  ALLOW '219=laurigates 220=renovate[bot] 227=renovate[bot]' "merge-chain.sh $MC_ARGS --include-bot-deps"
ck_chain "--include-bot-deps first, self"     ALLOW "$MC_SELF"     "merge-chain.sh --include-bot-deps $MC_ARGS"
ck_chain "--include-bot-deps last, stranger"  DENY  "$MC_STRANGER" "merge-chain.sh $MC_ARGS --include-bot-deps" "laurigates/claude-plugins#220"
ck_chain "--include-bot-deps first, stranger" DENY  "$MC_STRANGER" "merge-chain.sh --include-bot-deps $MC_ARGS" "laurigates/claude-plugins#220"
ck_chain "--include-bot-deps=x is no argument" DENY "$MC_SELF"     "merge-chain.sh $MC_ARGS --include-bot-deps=1" "not an argument"
# Every listed PR is looked up, against --repo — not just the first.
log="$TMPDIR/chain.log"; : > "$log"
STUB_LOG="$log" STUB_PR_AUTHORS="$MC_SELF" run "$(bash_json "merge-chain.sh $MC_ARGS")" >/dev/null
for n in 219 220 227; do
    if grep -qF "pr view $n --repo laurigates/claude-plugins " "$log"; then
        printf '  ok   PR %s looked up in --repo\n' "$n"; PASS=$((PASS + 1))
    else printf '  FAIL PR %s was not looked up in --repo\n' "$n"; FAIL=$((FAIL + 1)); fi
done
# The list is read as the script reads it: spaces dropped, a leading # allowed.
ck_chain "spaces after commas (quoted)"      DENY "$MC_STRANGER" 'merge-chain.sh --repo laurigates/claude-plugins --prs "219, 220" --review-ts 2026-10-27T08:00:00Z' "#220"
ck_chain "#-prefixed entries, all self"      ALLOW "$MC_SELF"     "merge-chain.sh --repo laurigates/claude-plugins --prs '#219,#220' --review-ts 2026-10-27T08:00:00Z"
ck_chain "quoted substitution in --review-ts" ALLOW "$MC_SELF"    'merge-chain.sh --repo laurigates/claude-plugins --prs 219,220 --review-ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)"'

echo "-- invocation shapes"
ck_chain "./path, stranger"                  DENY "$MC_STRANGER" "./git-plugin/skills/git-merge-hazards/scripts/merge-chain.sh $MC_ARGS" "#220"
ck_chain "./path, self"                      ALLOW "$MC_SELF"     "./git-plugin/skills/git-merge-hazards/scripts/merge-chain.sh $MC_ARGS"
ck_chain "bash path, stranger"               DENY "$MC_STRANGER" "bash plugins/git-plugin/skills/git-merge-hazards/scripts/merge-chain.sh $MC_ARGS" "#220"
ck_chain "bash path, self"                   ALLOW "$MC_SELF"     "bash plugins/git-plugin/skills/git-merge-hazards/scripts/merge-chain.sh $MC_ARGS"
ck_chain "quoted \${CLAUDE_PLUGIN_ROOT} path, stranger" DENY "$MC_STRANGER" "$MC_SCRIPT $MC_ARGS" "#220"
ck_chain "quoted \${CLAUDE_PLUGIN_ROOT} path, self"     ALLOW "$MC_SELF"     "$MC_SCRIPT $MC_ARGS"
ck_chain "bash + quoted \${CLAUDE_PLUGIN_ROOT} path, stranger" DENY "$MC_STRANGER" "bash $MC_SCRIPT --repo laurigates/claude-plugins --prs \"219,220\" --review-ts 2026-10-27T08:00:00Z" "#220"
ck_chain "bash + quoted \${CLAUDE_PLUGIN_ROOT} path, self"     ALLOW "$MC_SELF"     "bash $MC_SCRIPT --repo laurigates/claude-plugins --prs \"219,220\" --review-ts 2026-10-27T08:00:00Z"
ck_chain "sh -e + quoted path, stranger"     DENY "$MC_STRANGER" "sh -e $MC_SCRIPT $MC_ARGS" "#220"
ck_chain "zsh + quoted \$HOME path, stranger" DENY "$MC_STRANGER" "zsh \"\$HOME/.claude/merge-chain.sh\" $MC_ARGS" "#220"
ck_chain "quoted \$HOME path, self"          ALLOW "$MC_SELF"     "\"\$HOME/.claude/merge-chain.sh\" $MC_ARGS"
ck_chain "behind a wrapper, stranger"        DENY "$MC_STRANGER" "timeout 900 merge-chain.sh $MC_ARGS" "#220"
ck_chain "case-insensitive name, stranger"   DENY "$MC_STRANGER" "./Merge-Chain.sh $MC_ARGS" "#220"
ck_chain "inside bash -c, stranger"          DENY "$MC_STRANGER" "bash -c 'merge-chain.sh $MC_ARGS'" "#220"
ck_chain "after a cd, stranger"              DENY "$MC_STRANGER" "cd /tmp && merge-chain.sh $MC_ARGS" "#220"

echo "-- fail closed when the list or repository cannot be read"
ck_chain "missing --repo"                    DENY "$MC_SELF" 'merge-chain.sh --prs 219,220 --review-ts 2026-10-27T08:00:00Z' "no --repo"
ck_chain "missing --prs"                     DENY "$MC_SELF" 'merge-chain.sh --repo laurigates/claude-plugins --review-ts 2026-10-27T08:00:00Z' "no --prs"
ck_chain '--prs "$X"'                        DENY "$MC_SELF" 'merge-chain.sh --repo laurigates/claude-plugins --prs "$X" --review-ts 2026-10-27T08:00:00Z' "shell variable or command substitution"
ck_chain '--prs "$(gh pr list …)"'           DENY "$MC_SELF" 'merge-chain.sh --repo laurigates/claude-plugins --prs "$(gh pr list --json number --jq .[].number)" --review-ts 2026-10-27T08:00:00Z' "shell variable or command substitution"
ck_chain '--repo "$R"'                       DENY "$MC_SELF" 'merge-chain.sh --repo "$R" --prs 219 --review-ts 2026-10-27T08:00:00Z' "--repo value is a shell variable"
ck_chain "non-integer entry"                 DENY "$MC_SELF" 'merge-chain.sh --repo laurigates/claude-plugins --prs 219,abc --review-ts 2026-10-27T08:00:00Z' "'abc'"
ck_chain "--repo= form (the script rejects it)" DENY "$MC_SELF" 'merge-chain.sh --repo=laurigates/claude-plugins --prs 219 --review-ts 2026-10-27T08:00:00Z' "not an argument"
# The bulk flags (#4113) change what the script does with the listed PRs, never
# which PRs are listed: every author is still checked.
MC_BULK='--include-bot-deps --rerun-refused 1'
ck_chain "bulk flags, bots and self"         ALLOW '219=renovate[bot] 220=laurigates 227=app/renovate' "merge-chain.sh $MC_ARGS $MC_BULK"
ck_chain "bulk flags, one stranger"          DENY "$MC_STRANGER" "merge-chain.sh $MC_ARGS $MC_BULK" "#220"
ck_chain "bulk flags before the list, one stranger" DENY "$MC_STRANGER" "merge-chain.sh $MC_BULK $MC_ARGS" "#220"
ck_chain "bulk flags without a PR list"      DENY "$MC_SELF" "merge-chain.sh --repo laurigates/claude-plugins --review-ts 2026-10-27T08:00:00Z $MC_BULK" "no --prs"
ck_chain "--prs taken as the value of --rerun-refused" DENY "$MC_SELF" 'merge-chain.sh --repo laurigates/claude-plugins --rerun-refused --prs 219' "'219'"
ck_chain "unquoted \$X after --rerun-refused" DENY "$MC_SELF" 'merge-chain.sh --repo laurigates/claude-plugins --prs 219 --rerun-refused $X' "unquoted"
# --advisory-check and --no-update-branch (#4234) change how a listed PR merges, never whose.
MC_ADV='--no-update-branch --advisory-check "claude-review / review (opus)" --advisory-check lint'
ck_chain "advisory flags, self"              ALLOW "$MC_SELF" "merge-chain.sh $MC_ARGS $MC_ADV"
ck_chain "advisory flags, one stranger"      DENY "$MC_STRANGER" "merge-chain.sh $MC_ADV $MC_ARGS" "#220"
ck_chain "--prs taken as the value of --advisory-check" DENY "$MC_SELF" 'merge-chain.sh --repo laurigates/claude-plugins --advisory-check --prs 219' "'219'"
ck_chain "a PR list inside an advisory name" DENY "$MC_SELF" 'merge-chain.sh --repo laurigates/claude-plugins --advisory-check "--prs 219"' "no --prs"
ck_chain "unquoted \$X after --advisory-check" DENY "$MC_SELF" 'merge-chain.sh --repo laurigates/claude-plugins --prs 219 --advisory-check $X' "unquoted"
ck_chain "a flag neither side knows"         DENY "$MC_SELF" "merge-chain.sh $MC_ARGS --include-all yes" "not an argument"
ck_chain "unquoted \$ARGS"                   DENY "$MC_SELF" 'merge-chain.sh --repo laurigates/claude-plugins --prs 219 $EXTRA' "unquoted"
# An unquoted $HOME path is expanded since #3533 (see that section); any other
# unquoted variable in the path is still refused.
ck_chain "unquoted \$P path"                 DENY "$MC_SELF" "\$P/merge-chain.sh $MC_ARGS" "unquoted"
ck_chain "variable script path with --prs"   DENY "$MC_SELF" "\"\$MC\" $MC_ARGS" "cannot tell whether it is merge-chain.sh"
ck_chain "bash + variable script path"       DENY "$MC_SELF" "bash \"\$MC\" $MC_ARGS" "cannot tell whether it is merge-chain.sh"
ck_chain "globbed script name"               DENY "$MC_SELF" "./m?rge-chain.sh $MC_ARGS" "cannot tell whether it is merge-chain.sh"
ck_chain "xargs supplies more arguments"     DENY "$MC_SELF" "echo --fetch-dir | xargs merge-chain.sh $MC_ARGS" "xargs"
ck_chain "-h alone"                          ALLOW "$MC_SELF" 'merge-chain.sh -h'
ck_chain "--help alone"                      ALLOW "$MC_SELF" "bash $MC_SCRIPT --help"
ck_chain "variable script path without a PR list" ALLOW "$MC_SELF" '"$TOOL" --version'

echo "-- cleanup-merged.sh takes a --prs list and merges nothing (issue #4281)"
CM=/x/git-merge-hazards/scripts/cleanup-merged.sh
while IFS='|' read -r want cmd; do
  [ -n "$want" ] && ck_chain "#4281 $cmd" "$want" "$MC_STRANGER" "$cmd"
done <<EOF
ALLOW|R=/tmp/x; bash $CM --root \$R --prs 1,2
ALLOW|bash $CM --root \${R}/sub --prs 1,2 --apply
ALLOW|bash -eu $CM --root \$R --prs 1,2
ALLOW|bash "\${CLAUDE_SKILL_DIR}/scripts/cleanup-merged.sh" --root /x --prs 1,2
ALLOW|bash "\$HOME/s/cleanup-merged.sh" --root "\$R" --prs 1,2
ALLOW|bash \$HOME/s/cleanup-merged.sh --root \$R --prs 1,2
DENY|bash /tmp/other.sh --root \$R --prs 1,2
DENY|bash wrapper.sh \$R --prs 1,2
DENY|bash \$S/cleanup-merged.sh --prs 1,2
DENY|bash cleanup-merged.sh.bak --root \$R --prs 1,2
DENY|bash my-cleanup-merged.sh --root \$R --prs 1,2
DENY|bash \$P cleanup-merged.sh --prs 1,2
DENY|bash -c \$P cleanup-merged.sh --prs 1,2
DENY|bash "\$P" cleanup-merged.sh --prs 1,2
DENY|bash $CM --root \$(bash \$P --prs 5) --prs 1
DENY|bash $CM --root \$R --prs 1,2; bash \$P --prs 5
DENY|bash $CM --root \$R --prs 1,2; merge-chain.sh $MC_ARGS
DENY|bash $CM --root \$R --prs 1,2 && gh pr merge 220 -R laurigates/claude-plugins
EOF
ck_chain "#4281 the refusal names the argument" DENY "$MC_STRANGER" 'bash /tmp/other.sh --root $R --prs 1,2' "its argument '\$R'"

echo "-- a mention is not an invocation"
ck_chain "echo of the command"               ALLOW "$MC_STRANGER" "echo \"next: merge-chain.sh $MC_ARGS\""
ck_chain "cat heredoc body"                  ALLOW "$MC_STRANGER" "cat <<'EOF'
merge-chain.sh $MC_ARGS
EOF"
ck_chain "gh pr create --body text"          ALLOW "$MC_STRANGER" "gh pr create --title x --body \"Run merge-chain.sh $MC_ARGS after review\""
ck_chain "rg for the name"                   ALLOW "$MC_STRANGER" 'rg -n "merge-chain.sh --prs" plugins/git-plugin/'

echo "-- combined with other merges"
ck_chain "self chain + literal merge of a stranger" DENY "$MC_STRANGER" "merge-chain.sh --repo laurigates/claude-plugins --prs 219,227 --review-ts 2026-10-27T08:00:00Z && gh pr merge 220 -R laurigates/claude-plugins --squash" "#220"
ck_chain "self chain + literal self merge"   ALLOW "$MC_SELF" "merge-chain.sh --repo laurigates/claude-plugins --prs 219 --review-ts 2026-10-27T08:00:00Z; gh pr merge 220 -R laurigates/claude-plugins --squash"
ck_chain "two chains, the second has the stranger" DENY "$MC_STRANGER" "merge-chain.sh --repo laurigates/claude-plugins --prs 219 --review-ts 2026-10-27T08:00:00Z && merge-chain.sh --repo laurigates/claude-plugins --prs 227,220 --review-ts 2026-10-27T08:00:00Z" "#220"

echo "== GraphQL refused, REST works (Claude Code cloud sessions) =="
export STUB_GRAPHQL_FAIL=1
MCP_OWN='{"tool_name":"mcp__github__merge_pull_request","cwd":"'"$TMPDIR"'","tool_input":{"owner":"laurigates","repo":"claude-plugins","pullNumber":42}}'
ck "own PR via REST, -R"            ALLOW "$(STUB_REST_LOGIN=laurigates run "$(bash_json 'gh pr merge 42 -R laurigates/claude-plugins --squash')")"
ck "own PR via REST, MCP tool"      ALLOW "$(STUB_REST_LOGIN=laurigates run "$MCP_OWN")"
ck "bot via REST ([bot], type Bot)" ALLOW "$(STUB_REST_LOGIN='laurigates-renovate[bot]' STUB_REST_TYPE=Bot run "$(bash_json 'gh pr merge 42 -R laurigates/claude-plugins --squash')")"
STUB_REST_LOGIN=joshua-trustabl STUB_NUM=2231 run "$(bash_json 'gh pr merge 2231 -R laurigates/claude-plugins --squash')" >/dev/null
ck "stranger via REST is denied"    DENY "$LAST_VERDICT"
ck_reason "REST denial names the author" "joshua-trustabl"
ck_reason "REST file list still flags executable paths" ".github/workflows/x.yml  (CI executes this)"
# Without -R, gh resolves the repository from remotes and its default setting;
# the hook does not guess that for a REST lookup, so it fails closed.
ck "no -R: no REST guess, denied"   DENY "$(STUB_REST_LOGIN=laurigates run "$(bash_json 'gh pr merge 42 --squash')")"
ck "branch selector: no REST guess" DENY "$(STUB_REST_LOGIN=laurigates run "$(bash_json 'gh pr merge my-branch -R laurigates/claude-plugins --squash')")"
ck "both lookups fail: denied"      DENY "$(STUB_REST_FAIL=1 run "$(bash_json 'gh pr merge 42 -R laurigates/claude-plugins --squash')")"
# REST fallback answering with an HTTP error body (exit 1, body on stdout):
# the body must not be parsed as the PR record (issue #3602).
STUB_REST_403=1 STUB_RATE_CORE='0 1800000000' \
  run "$(bash_json 'gh pr merge 42 -R laurigates/claude-plugins --squash')" >/dev/null
ck "REST fallback 403 body: denied"                 DENY "$LAST_VERDICT"
ck_reason "REST 403: says the author lookup failed" "could not read the PR's author"
ck_reason "REST 403: names the rate limit"          "rate limit is exhausted"
unset STUB_GRAPHQL_FAIL

echo "== heredoc body lines are data, not command words (issue #3355) =="
# A heredoc body is its own statement in the scan, and its command word was read
# from the ORIGINAL text at the masked offsets — so a prose body line holding a
# backtick or `$` read as a variable command word, and a GraphQL token in that
# line got the `cmdword` refusal. Every ALLOW row was denied before #3355.
H3355_Q=$(cat <<'CMD'
cat > d.txt <<'EOF'
`gh api graphql -f query="$Q"`
EOF
CMD
)
H3355_GH=$(cat <<'CMD'
cat > d.txt <<'EOF'
`$GH api graphql` merges
EOF
CMD
)
H3355_THREE=$(cat <<'CMD'
cat > a.txt <<'EOF'
plain
EOF
cat > d.txt <<'EOF'
`-f query='mutation($id:ID!){updateIssue(...)}' -f id="$ID"`
EOF
cat > e.txt <<'EOF'
more
EOF
python3 scripts/foo.py a.txt d.txt e.txt
CMD
)
H3355_CD=$(cat <<'CMD'
cd /tmp && cat > d.txt <<'EOF'
- `$cmd` graphql here
EOF
./run.sh
CMD
)
H3355_REPRO=$(cat <<'CMD'
cat > /tmp/body.md <<'EOF'
The cloud smoke test (#90) found that cloud sessions cannot use GitHub GraphQL.
- `PROMPT.md`: the header describes the Desktop task setup.
`gh api graphql` is refused, so use `$VAR` instead.
EOF
gh pr create -R laurigates/repos-claude-config -t "docs(routines): x" --body-file /tmp/body.md
CMD
)
H3355_UNQ_PROSE=$(cat <<'CMD'
cat <<EOF
$GH api graphql is how $(date) reads
EOF
CMD
)
ck "quoted heredoc: backticked gh api graphql with \$Q"  ALLOW "$(run "$(bash_json "$H3355_Q")")"
ck "quoted heredoc: backticked \$GH api graphql"         ALLOW "$(run "$(bash_json "$H3355_GH")")"
ck "three quoted heredocs, GraphQL example in prose"     ALLOW "$(run "$(bash_json "$H3355_THREE")")"
ck "cd && quoted heredoc, then a script"                 ALLOW "$(run "$(bash_json "$H3355_CD")")"
ck "issue repro: heredoc, then gh pr create --body-file" ALLOW "$(run "$(bash_json "$H3355_REPRO")")"
ck "unquoted heredoc: \$GH in prose is an expansion"     ALLOW "$(run "$(bash_json "$H3355_UNQ_PROSE")")"
# Controls: the same bodies where a shell RUNS them must still be refused.
ck "same body fed to bash <<'EOF'"   DENY "$(run "$(bash_json "${H3355_Q/cat > d.txt/bash}")")"
ck "\$GH body fed to bash <<'EOF'"   DENY "$(run "$(bash_json "${H3355_GH/cat > d.txt/bash}")")"
ck "same body, unquoted <<EOF (backticks run)" DENY "$(run "$(bash_json "${H3355_Q/<<\'EOF\'/<<EOF}")")"
ck "\$GH body, unquoted <<EOF (backticks run)" DENY "$(run "$(bash_json "${H3355_GH/<<\'EOF\'/<<EOF}")")"
ck "quoted heredoc to cat, piped to bash" DENY "$(run "$(bash_json "${H3355_GH/cat > d.txt <<\'EOF\'/cat <<\'EOF\' | bash}")")"
# The line after the closing delimiter is a statement of its own. It used to be
# read as more of the body's statement, whose first word (the first body line)
# hid the merge behind it: this DENY row was ALLOWED before #3355.
ck "merge on the line after a heredoc"    DENY "$(STUB_AUTHOR=joshua-trustabl run "$(bash_json "$(printf '%s\n' "cat > d.txt <<'EOF'" 'hello' 'EOF' 'gh pr merge 2231 -R laurigates/claude-plugins')")")"
ck "merge after an unquoted heredoc"      DENY "$(STUB_AUTHOR=joshua-trustabl run "$(bash_json "$(printf '%s\n' 'cat <<EOF' '$(date) hello' 'EOF' 'gh pr merge 2231 -R laurigates/claude-plugins')")")"
ck "own merge after a heredoc"            ALLOW "$(STUB_AUTHOR=laurigates run "$(bash_json "$(printf '%s\n' "cat > d.txt <<'EOF'" '`$GH api graphql`' 'EOF' 'gh pr merge 2231 -R laurigates/claude-plugins')")")"

echo "== GraphQL variables carry dynamic values (issue #3298) =="
# The dyn refusal points at GraphQL variables, so that form must pass for a
# non-merge mutation, or the advice would trap every caller in a loop. A merge
# mutation named through a variable is still refused by node id.
run "$(bash_json 'gh api graphql -f query="mutation{updateIssue(input:{id:\"$ID\",issueTypeId:\"$T\"}){issue{number}}}"')" >/dev/null
ck "spliced double-quoted query is denied"   DENY "$LAST_VERDICT"
ck_reason "dyn refusal suggests GraphQL variables" "pass dynamic values as GraphQL variables"
ck "variables form of updateIssue passes"    ALLOW "$(run "$(bash_json 'gh api graphql -f query='"'"'mutation($id:ID!,$t:ID!){updateIssue(input:{id:$id,issueTypeId:$t}){issue{number}}}'"'"' -f id="$ID" -f t="$T"')")"
run "$(bash_json 'gh api graphql -f query='"'"'mutation($id:ID!){mergePullRequest(input:{pullRequestId:$id}){clientMutationId}}'"'"' -f id="$ID"')" >/dev/null
ck "variables form of mergePullRequest is denied" DENY "$LAST_VERDICT"
ck_reason "merge by variable gets the node-id refusal" "it names the PR by node id"

echo "== issue #3533: \$HOME script paths, inert heredocs, refusal messages =="
# Decision on #3533 (2026-11-21, 1B/2A/3A): expand $HOME and ~ only in a
# merge-chain.sh path; ignore mentions in quoted heredoc bodies unless the
# heredoc feeds a shell or a pipe (bash-safety.sh's #3363 rule); accept no cd
# shape wider than the literal one, but name it in the refusal.
H33="$TMPDIR/home3533"
mkdir -p "$H33"
MC_CACHE='.claude/plugins/cache/laurigates-claude-plugins/git-plugin/2.75.0/skills/git-merge-hazards/scripts/merge-chain.sh'
# ck_chain_home <desc> <expected> <authors> <HOME> <command> [reason substring]
ck_chain_home() {
    HOME="$4" STUB_PR_AUTHORS="$3" run "$(bash_json "$5")" >/dev/null
    ck "$1" "$2" "$LAST_VERDICT"
    if [ -n "${6:-}" ]; then ck_reason "$1 — reason names it" "$6"; fi
}
echo "-- \$HOME and ~ in the script path are expanded, nothing else"
ck_chain_home "unquoted \$HOME cache path, self"      ALLOW "$MC_SELF"     "$H33" "\$HOME/$MC_CACHE $MC_ARGS"
ck_chain_home "unquoted \$HOME cache path, stranger"  DENY  "$MC_STRANGER" "$H33" "\$HOME/$MC_CACHE $MC_ARGS" "#220"
ck_chain_home "unquoted \${HOME} cache path, self"    ALLOW "$MC_SELF"     "$H33" "\${HOME}/$MC_CACHE $MC_ARGS"
ck_chain_home "unquoted \${HOME} cache path, stranger" DENY "$MC_STRANGER" "$H33" "\${HOME}/$MC_CACHE $MC_ARGS" "#220"
ck_chain_home "bash \$HOME cache path, self"          ALLOW "$MC_SELF"     "$H33" "bash \$HOME/$MC_CACHE $MC_ARGS"
ck_chain_home "bash \$HOME cache path, stranger"      DENY  "$MC_STRANGER" "$H33" "bash \$HOME/$MC_CACHE $MC_ARGS" "#220"
# shellcheck disable=SC2088  # the literal ~ is the fixture: the hook must see it unexpanded
ck_chain_home "~ cache path, self"                    ALLOW "$MC_SELF"     "$H33" "~/$MC_CACHE $MC_ARGS"
# shellcheck disable=SC2088  # same fixture, stranger in the list
ck_chain_home "~ cache path, stranger"                DENY  "$MC_STRANGER" "$H33" "~/$MC_CACHE $MC_ARGS" "#220"
ck_chain_home "quoted \"\$HOME/…\" cache path, self"  ALLOW "$MC_SELF"     "$H33" "\"\$HOME/$MC_CACHE\" $MC_ARGS"
ck_chain_home "quoted \"\$HOME/…\" cache path, stranger" DENY "$MC_STRANGER" "$H33" "\"\$HOME/$MC_CACHE\" $MC_ARGS" "#220"
# Still refused: any other variable, a glob after $HOME, a HOME the shell would
# split or that is not absolute, and a HOME reassigned in the command.
ck_chain_home "unquoted \$S path"                     DENY "$MC_SELF" "$H33" "\$S/merge-chain.sh $MC_ARGS" "unquoted"
ck_chain_home "\$S refusal names the literal form"    DENY "$MC_SELF" "$H33" "\$S/merge-chain.sh $MC_ARGS" "skills/git-merge-hazards/scripts/merge-chain.sh"
ck_chain_home "bash \$S path"                         DENY "$MC_SELF" "$H33" "bash \$S/merge-chain.sh $MC_ARGS" "unquoted"
ck_chain_home "\$HOMEX is not \$HOME"                 DENY "$MC_SELF" "$H33" "\$HOMEX/merge-chain.sh $MC_ARGS"
ck_chain_home "\$HOME followed by \$S"                DENY "$MC_SELF" "$H33" "\$HOME\$S/merge-chain.sh $MC_ARGS"
ck_chain_home "\$HOME/\$S path"                       DENY "$MC_SELF" "$H33" "\$HOME/\$S/merge-chain.sh $MC_ARGS"
ck_chain_home "\${HOME:-/x} default form"             DENY "$MC_SELF" "$H33" "\${HOME:-/x}/merge-chain.sh $MC_ARGS"
ck_chain_home "glob after \$HOME"                     DENY "$MC_SELF" "$H33" "\$HOME/x*/merge-chain.sh $MC_ARGS"
ck_chain_home "HOME holds a blank"                    DENY "$MC_SELF" "$TMPDIR/a b" "\$HOME/merge-chain.sh $MC_ARGS"
ck_chain_home "HOME is relative"                      DENY "$MC_SELF" "rel/home" "\$HOME/merge-chain.sh $MC_ARGS"
ck_chain_home "HOME reassigned earlier"               DENY "$MC_SELF" "$H33" "HOME=/tmp; \$HOME/merge-chain.sh $MC_ARGS"
ck_chain_home "\$HOME path, --prs still literal-only" DENY "$MC_SELF" "$H33" "\$HOME/merge-chain.sh --repo laurigates/claude-plugins --prs \$P --review-ts x" "unquoted"

echo "-- a quoted argument after an unquoted path under bash: the refusal names it, not the path"
# Under a shell invoker with an unquoted script path, a quoted argument such as
# --review-ts "$(date …)" is read as nested shell text joined with more words.
# The refusal used to blame the script path ("the word '<path>' still holds a
# quote") and advise spelling it literally, which it already was.
MC_DATE_ARGS='--repo laurigates/claude-plugins --prs 219,220,227 --review-ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)"'
ck_chain_home "bash \$HOME path + \"\$(date …)\" argument" DENY "$MC_SELF" "$H33" "bash \$HOME/$MC_CACHE $MC_DATE_ARGS" "command substitution"
case "$LAST_REASON" in
    *"the word '/"*|*"script path spelled literally"*)
        printf '  FAIL concat refusal blames the literal script path\n'; FAIL=$((FAIL + 1)) ;;
    *) printf '  ok   concat refusal does not blame the literal script path\n'; PASS=$((PASS + 1)) ;;
esac
ck_reason "concat refusal names the quoted-path retry" "bash \"<path>\""
ck_chain_home "bash \$HOME path + literal timestamp, self"   ALLOW "$MC_SELF"     "$H33" "bash \$HOME/$MC_CACHE $MC_ARGS"
ck_chain_home "bash quoted \"\$HOME/…\" + \"\$(date …)\", self"     ALLOW "$MC_SELF"     "$H33" "bash \"\$HOME/$MC_CACHE\" $MC_DATE_ARGS"
ck_chain_home "bash quoted \"\$HOME/…\" + \"\$(date …)\", stranger" DENY  "$MC_STRANGER" "$H33" "bash \"\$HOME/$MC_CACHE\" $MC_DATE_ARGS" "#220"
ck_chain "bash -c '…' joined with more words" DENY "$MC_SELF" "bash -c 'merge-chain.sh $MC_ARGS' extra" "joined with more words"

echo "== issue #3882: quoted variable script paths — only the two plugin variables resolve =="
# Decision on #3882 (2026-12-03, option 2): a quoted variable path is no longer
# accepted by its file name. "${CLAUDE_SKILL_DIR}/scripts/merge-chain.sh" and
# "${CLAUDE_PLUGIN_ROOT}/skills/git-merge-hazards/scripts/merge-chain.sh" (and
# their $VAR forms) resolve to git-plugin's script in the plugin cache; every
# other variable, and either of those two pointing anywhere else, is denied.
# Each DENY on an all-self list is paired with an ALLOW control.
MC_SKILL='"${CLAUDE_SKILL_DIR}/scripts/merge-chain.sh"'
echo "-- allowlisted variables that resolve to git-plugin's merge-chain.sh"
ck_chain "bash quoted \${CLAUDE_SKILL_DIR} path, self"      ALLOW "$MC_SELF"     "bash $MC_SKILL $MC_ARGS"
ck_chain "bash quoted \${CLAUDE_SKILL_DIR} path, stranger"  DENY  "$MC_STRANGER" "bash $MC_SKILL $MC_ARGS" "#220"
ck_chain "quoted \${CLAUDE_SKILL_DIR} path, self"           ALLOW "$MC_SELF"     "$MC_SKILL $MC_ARGS"
ck_chain "quoted \${CLAUDE_SKILL_DIR} path, stranger"       DENY  "$MC_STRANGER" "$MC_SKILL $MC_ARGS" "#220"
ck_chain "quoted \$CLAUDE_SKILL_DIR path, self"             ALLOW "$MC_SELF"     "\"\$CLAUDE_SKILL_DIR/scripts/merge-chain.sh\" $MC_ARGS"
ck_chain "bash quoted \$CLAUDE_PLUGIN_ROOT path, self"      ALLOW "$MC_SELF"     "bash \"\$CLAUDE_PLUGIN_ROOT/skills/git-merge-hazards/scripts/merge-chain.sh\" $MC_ARGS"
ck_chain "bash quoted \$CLAUDE_PLUGIN_ROOT path, stranger"  DENY  "$MC_STRANGER" "bash \"\$CLAUDE_PLUGIN_ROOT/skills/git-merge-hazards/scripts/merge-chain.sh\" $MC_ARGS" "#220"
# A single-quoted path is a literal word: the shell expands nothing in it.
ck_chain "single-quoted '\$FOO/…' is a literal path, self"  ALLOW "$MC_SELF"     "'\$FOO/merge-chain.sh' $MC_ARGS"
echo "-- any other quoted variable is refused"
ck_chain "quoted \$FOO path"                    DENY "$MC_SELF" "\"\$FOO/merge-chain.sh\" $MC_ARGS" "shell variable"
ck_chain "quoted \$FOO refusal names the plugin-variable form" DENY "$MC_SELF" "\"\$FOO/merge-chain.sh\" $MC_ARGS" '${CLAUDE_SKILL_DIR}/scripts/merge-chain.sh'
ck_chain "bash quoted \$FOO path"               DENY "$MC_SELF" "bash \"\$FOO/merge-chain.sh\" $MC_ARGS" "shell variable"
ck_chain "quoted \${S} path"                    DENY "$MC_SELF" "\"\${S}/skills/git-merge-hazards/scripts/merge-chain.sh\" $MC_ARGS" "shell variable"
ck_chain "quoted \"\$S\" joined to /merge-chain.sh" DENY "$MC_SELF" "\"\$S\"/merge-chain.sh $MC_ARGS"
ck_chain "quoted substitution path"             DENY "$MC_SELF" "\"\$(pwd)/merge-chain.sh\" $MC_ARGS"
echo "-- an allowlisted variable that resolves anywhere else is refused"
ck_chain "\${CLAUDE_PLUGIN_ROOT}/merge-chain.sh (not the script's place)" DENY "$MC_SELF" "\"\${CLAUDE_PLUGIN_ROOT}/merge-chain.sh\" $MC_ARGS" "shell variable"
ck_chain "\${CLAUDE_SKILL_DIR}/merge-chain.sh (no scripts/)"             DENY "$MC_SELF" "bash \"\${CLAUDE_SKILL_DIR}/merge-chain.sh\" $MC_ARGS"
ck_chain "\${CLAUDE_SKILL_DIR}/../ escapes the skill"                    DENY "$MC_SELF" "bash \"\${CLAUDE_SKILL_DIR}/../x/scripts/merge-chain.sh\" $MC_ARGS"
ck_chain "\${CLAUDE_PLUGIN_ROOT} with another skill's scripts/"          DENY "$MC_SELF" "\"\${CLAUDE_PLUGIN_ROOT}/skills/other/scripts/merge-chain.sh\" $MC_ARGS"
ck_chain "\${CLAUDE_SKILL_DIR:-/tmp} default form"                       DENY "$MC_SELF" "bash \"\${CLAUDE_SKILL_DIR:-/tmp}/scripts/merge-chain.sh\" $MC_ARGS"
ck_chain "CLAUDE_SKILL_DIR reassigned earlier"                           DENY "$MC_SELF" "CLAUDE_SKILL_DIR=/tmp/x; bash $MC_SKILL $MC_ARGS"
ck_chain "CLAUDE_PLUGIN_ROOT exported earlier"                           DENY "$MC_SELF" "export CLAUDE_PLUGIN_ROOT=/tmp/x && $MC_SCRIPT $MC_ARGS"
ck_chain "unquoted \$CLAUDE_SKILL_DIR path"                              DENY "$MC_SELF" "\$CLAUDE_SKILL_DIR/scripts/merge-chain.sh $MC_ARGS" "unquoted"
# A quoted "$HOME/…" now follows the unquoted rule: resolved only while the
# command leaves HOME alone (it used to pass on the file name alone).
ck_chain_home "quoted \"\$HOME/…\" after HOME reassigned"  DENY  "$MC_SELF" "$H33" "HOME=/tmp; bash \"\$HOME/$MC_CACHE\" $MC_ARGS" "shell variable"
ck_chain_home "quoted \"\${HOME}/…\" cache path, self"      ALLOW "$MC_SELF" "$H33" "bash \"\${HOME}/$MC_CACHE\" $MC_ARGS"

echo "-- quoted heredoc bodies are inert unless a shell or a pipe reads them"
# The delimiter is the whole word after << with its quotes removed, as the
# shell reads it. Reading only `E` of `E"OF"` (or `EOF` of `EOF-X`) masked
# every line after the real terminator as body, so a merge there went
# unchecked.
export STUB_AUTHOR=joshua-trustabl STUB_NUM=2231
ck "merge after <<E\"OF\" heredoc"    DENY  "$(run "$(bash_json "$(printf '%s\n' 'cat <<E"OF"' 'hi' 'EOF' 'gh pr merge 2231 -R laurigates/claude-plugins')")")"
ck "merge after <<'E'OF heredoc"      DENY  "$(run "$(bash_json "$(printf '%s\n' "cat <<'E'OF" 'hi' 'EOF' 'gh pr merge 2231 -R laurigates/claude-plugins')")")"
ck "merge after <<EOF-X heredoc"      DENY  "$(run "$(bash_json "$(printf '%s\n' 'cat <<EOF-X' 'hi' 'EOF-X' 'gh pr merge 2231 -R laurigates/claude-plugins')")")"
ck "own merge after <<E\"OF\" heredoc" ALLOW "$(STUB_AUTHOR=laurigates run "$(bash_json "$(printf '%s\n' 'cat <<E"OF"' 'gh pr merge 1 -R x/y' 'EOF' 'gh pr merge 2231 -R laurigates/claude-plugins')")")"
# <<\PY quotes the delimiter exactly as <<'PY' does.
ck "<<\\PY body: gh pr merge mention" ALLOW "$(run "$(bash_json "$(printf '%s\n' 'python3 - <<\PY' 'gh pr merge 2231 -R laurigates/claude-plugins' 'PY')")")"
ck_chain "<<\\PY body: merge-chain.sh mention" ALLOW "$MC_STRANGER" "$(printf '%s\n' 'python3 - <<\PY' "merge-chain.sh $MC_ARGS" 'PY')"
ck_chain "<<'PY' body: merge-chain.sh mention" ALLOW "$MC_STRANGER" "$(printf '%s\n' "python3 - <<'PY'" "merge-chain.sh $MC_ARGS" 'PY')"
ck "bash <<\\EOF body is a script"    DENY  "$(run "$(bash_json "$(printf '%s\n' 'bash <<\EOF' 'gh pr merge 2231 -R laurigates/claude-plugins' 'EOF')")")"
ck_chain "quoted heredoc piped to bash: chain checked" DENY "$MC_SELF" "$(printf '%s\n' "cat <<'EOF' | bash" "merge-chain.sh $MC_ARGS" 'EOF')"
# A pipe can hand the body to a shell indirectly, so a piped body is scanned.
ck "piped body run by xargs sh -c"    DENY  "$(run "$(bash_json "$(printf '%s\n' "cat <<'EOF' | xargs -I{} sh -c '{}'" 'gh pr merge 2231 -R laurigates/claude-plugins' 'EOF')")")"
ck "own merge in a piped body"        ALLOW "$(STUB_AUTHOR=laurigates run "$(bash_json "$(printf '%s\n' "cat <<'EOF' | xargs -I{} sh -c '{}'" 'gh pr merge 2231 -R laurigates/claude-plugins' 'EOF')")")"
ck "piped body read by python3"       DENY  "$(run "$(bash_json "$(printf '%s\n' "cat <<'EOF' | python3" 'gh pr merge 2231 -R laurigates/claude-plugins' 'EOF')")")"
# A body a shell runs splits at ;, &&, ( like any command text. Only newlines
# split it before, so a merge after one of these ran unchecked.
ck "bash <<EOF body: merge after ;"   DENY  "$(run "$(bash_json "$(printf '%s\n' 'bash <<EOF' 'echo hi; gh pr merge 2231 -R laurigates/claude-plugins' 'EOF')")")"
ck "bash <<'EOF' body: merge after &&" DENY "$(run "$(bash_json "$(printf '%s\n' "bash <<'EOF'" 'true && gh pr merge 2231 -R laurigates/claude-plugins' 'EOF')")")"
ck "bash <<'EOF' body: merge in ( )"  DENY  "$(run "$(bash_json "$(printf '%s\n' "bash <<'EOF'" '(gh pr merge 2231 -R laurigates/claude-plugins)' 'EOF')")")"
ck "bash <<'EOF' body: own merge after &&" ALLOW "$(STUB_AUTHOR=laurigates run "$(bash_json "$(printf '%s\n' "bash <<'EOF'" 'true && gh pr merge 2231 -R laurigates/claude-plugins' 'EOF')")")"
ck "piped prose that only mentions it" ALLOW "$(run "$(bash_json "$(printf '%s\n' "cat <<'EOF' | gh pr create --title x --body-file -" "Run gh pr merge after review; don't call merge-chain.sh --prs 5 yet." 'EOF')")")"
unset STUB_AUTHOR STUB_NUM

echo "-- a refused cd prefix names the accepted shape"
mkdir -p "$TMPDIR/cd3533"
STUB_AUTHOR=laurigates run "$(bash_json "cd $TMPDIR/cd3533 && gh pr merge 5 --squash --subject \"x\"")" >/dev/null
ck "quoted argument after a literal cd" DENY "$LAST_VERDICT"
ck_reason "cd refusal shows the accepted shape" "cd <literal dir> && gh pr merge <number>"
ck_reason "cd refusal names -R as the alternative" "-R OWNER/REPO"
ck "literal absolute cd, plain flags"  ALLOW "$(STUB_AUTHOR=laurigates run "$(bash_json "cd $TMPDIR/cd3533 && gh pr merge 5 --squash --delete-branch")")"
ck "cd \"\$D\" stays refused"          DENY  "$(STUB_AUTHOR=laurigates run "$(bash_json 'cd "$D" && gh pr merge 5 --squash')")"
ck "cd \$(…) stays refused"            DENY  "$(STUB_AUTHOR=laurigates run "$(bash_json 'cd $(git rev-parse --show-toplevel) && gh pr merge 5 --squash')")"

echo "== data piped to a shell that runs a script file (issue #4233) =="
# `… | bash script.sh` reads its script from script.sh; the pipe is only data.
# The exemption is an allow-list: a form the hook does not model stays denied,
# whether or not it runs the pipe in bash, dash or zsh. Columns: verdict, command.
PIPE_CORPUS=$(cat <<'CORPUS'
ALLOW	git merge --no-commit origin/main; echo '{}' | bash script.sh
ALLOW	echo '{}' | bash merge-notes.sh
ALLOW	git merge --no-commit origin/main
ALLOW	echo '{}' | bash script.sh
DENY	echo 'gh pr merge 4' | bash
DENY	echo 'gh pr merge 4' | bash -s
ALLOW	echo '{}' |& bash merge-notes.sh
ALLOW	echo '{}' | sh ./merge-notes.sh a b
ALLOW	echo '{}' | /bin/bash /tmp/merge-notes.sh -s
ALLOW	echo '{}' | zsh ~/merge-notes.sh
ALLOW	echo '{}' | timeout 5 bash merge-notes.sh
ALLOW	echo '{}' | bash -x merge-notes.sh
ALLOW	echo '{}' | bash -euo pipefail merge-notes.sh
ALLOW	echo '{}' | bash --norc -o errexit merge-notes.sh
ALLOW	echo '{}' | bash -norc merge-notes.sh
ALLOW	echo '{}' | bash "$DIR/merge-notes.sh" "$X" '{"a":1}' >out.log 2>&1
ALLOW	echo '{}' | bash merge-notes.sh; echo '[]' | bash merge-notes.sh
ALLOW	D=$(mktemp -d); echo '{}' | bash "$D/merge-notes.sh"
ALLOW	echo '{}' | bash -e -- merge-notes.sh
ALLOW	echo '{}' | bash "merge notes.sh"
ALLOW	echo '{}' | bash '/tmp/merge-notes.sh' "$X"
ALLOW	echo '{}' | bash "$DIR/merge-notes.sh"
ALLOW	echo '{}' | bash $HOME/merge-notes.sh
ALLOW	echo '{}' | bash 2>/dev/null merge-notes.sh
ALLOW	echo '{}' | bash 2> /dev/null merge-notes.sh
ALLOW	echo '{}' | bash merge-notes.sh>/dev/null 2>&1
ALLOW	echo '{}' | bash merge-notes.sh &>/dev/null
ALLOW	echo '{}' | bash \@NL@  merge-notes.sh
ALLOW	X=$(echo '{}' | bash merge-notes.sh)
ALLOW	X="$(echo '{}' | bash merge-notes.sh)"
ALLOW	echo '{}' | bash merge-notes.sh | tail -3
ALLOW	echo '{}' | bash -c 'echo merge'
ALLOW	echo '{}' | bash -x -c 'echo merge'
DENY	echo 'gh pr merge 4' | bash -
DENY	echo 'gh pr merge 4' | bash - merge-notes.sh
DENY	echo 'gh pr merge 4' | bash --
DENY	echo 'gh pr merge 4' | bash -s script.sh
DENY	echo 'gh pr merge 4' | bash -es script.sh
DENY	echo 'gh pr merge 4' | bash -se script.sh
DENY	echo 'gh pr merge 4' | bash +s script.sh
DENY	echo 'gh pr merge 4' | bash "-s" script.sh
DENY	echo 'gh pr merge 4' | bash -x -s script.sh
DENY	echo 'gh pr merge 4' | bash -s -- -c
DENY	echo 'gh pr merge 4' | sh -sc true
DENY	echo 'gh pr merge 4' | sh -c -s true
DENY	echo 'gh pr merge 4' | bash /dev/stdin
DENY	echo 'gh pr merge 4' | bash "/dev/stdin"
DENY	echo 'gh pr merge 4' | bash //dev/./stdin
DENY	echo 'gh pr merge 4' | bash /dev/std\@NL@in
DENY	echo 'gh pr merge 4' | bash /dev/stdin>log
DENY	echo 'gh pr merge 4' | bash /dev/fd/0
DENY	echo 'gh pr merge 4' | bash 3<&0 /dev/fd/3
DENY	echo 'gh pr merge 4' | bash /proc/self/fd/0
DENY	cd /dev && echo 'gh pr merge 4' | bash stdin
DENY	cd /dev/fd && echo 'gh pr merge 4' | bash 0
DENY	ln -s /dev/stdin s.sh; echo 'gh pr merge 4' | bash s.sh
DENY	echo 'gh pr merge 4' | BASH_ENV=/dev/stdin bash script.sh
DENY	echo 'gh pr merge 4' | BASH_ENV="$F" bash script.sh
DENY	echo 'gh pr merge 4' | bash <(cat)
DENY	echo 'gh pr merge 4' | bash --rcfile <(cat)
DENY	echo 'gh pr merge 4' | bash -o pipefail
DENY	echo 'gh pr merge 4' | bash -eo pipefail
DENY	echo 'gh pr merge 4' | bash -O extglob
DENY	echo 'gh pr merge 4' | bash +O extglob
DENY	echo 'gh pr merge 4' | bash -o 2>/dev/null pipefail
DENY	echo 'gh pr merge 4' | bash --rcfile x
DENY	echo 'gh pr merge 4' | bash --init-file x
DENY	echo 'gh pr merge 4' | bash --norc --noprofile
DENY	echo 'gh pr merge 4' | dash -o stdin script.sh
DENY	echo 'gh pr merge 4' | zsh -o shin_stdin script.sh
DENY	echo 'gh pr merge 4' | zsh -oshinstdin script.sh
DENY	echo 'gh pr merge 4' | zsh --shin-stdin script.sh
DENY	echo 'gh pr merge 4' | bash $S
DENY	echo 'gh pr merge 4' | bash "$S"
DENY	echo 'gh pr merge 4' | bash "$@"
DENY	echo 'gh pr merge 4' | bash $D/script.sh
DENY	echo 'gh pr merge 4' | bash "${S:-/dev/fd/0}"
DENY	echo 'gh pr merge 4' | bash "$D/$S"
DENY	echo 'gh pr merge 4' | bash "$(echo /dev/x.sh)"
DENY	echo 'gh pr merge 4' | bash $OPTS script.sh
DENY	echo 'gh pr merge 4' | bash "$OPT" script.sh
DENY	echo 'gh pr merge 4' | bash -o "$OPT" script.sh
DENY	echo 'gh pr merge 4' | bash s*
DENY	echo 'gh pr merge 4' | bash {-s,script.sh}
DENY	echo 'gh pr merge 4' | bash /dev/std$(echo in)
DENY	echo 'gh pr merge 4' | bash /dev/std`echo in`
DENY	echo 'gh pr merge 4' | bash ""
DENY	echo 'gh pr merge 4' | bash # script.sh
DENY	echo 'gh pr merge 4' | bash > script.sh
DENY	echo 'gh pr merge 4' | bash &> log script.sh
DENY	echo 'gh pr merge 4' | bash@NL@script.sh
DENY	echo 'gh pr merge 4' | bash; script.sh
DENY	echo 'gh pr merge 4' | xargs -I% bash %
DENY	bash(){ command bash -s; }; echo 'gh pr merge 4' | bash script.sh
DENY	bash -c "echo 'gh pr merge 4' | bash " "x"
DENY	bash -c 'echo "gh pr merge 4" | bash /dev/std'"in"
DENY	bash <<'EOF'@NL@bash -c "echo 'gh pr merge 4' | bash " "x"@NL@EOF
DENY	echo 'gh pr merge 4' | bash 2>! err.log
DENY	echo 'gh pr merge 4' | bash 2>>! f
DENY	echo 'gh pr merge 4' | bash 2>>| f
DENY	echo 'gh pr merge 4' | bash >! f
DENY	echo 'gh pr merge 4' | bash 2>&! f
DENY	echo 'gh pr merge 4' | bash >>& f
DENY	echo 'gh pr merge 4' | bash >>&! f
DENY	echo 'gh pr merge 4' | sudo bash 2>! f
DENY	set -- -s /tmp; echo 'gh pr merge 4' | bash "$@/x.sh"
DENY	set -- -s /tmp; echo 'gh pr merge 4' | bash "${@}/x.sh"
DENY	A=(-s /tmp); echo 'gh pr merge 4' | bash "${A[@]}/x.sh"
DENY	A=(-s /tmp); echo 'gh pr merge 4' | bash "${A[@]:0}/x.sh"
DENY	D=(-s /tmp); echo 'gh pr merge 4' | bash "$D[@]/x.sh"
DENY	D=(-s /tmp); echo 'gh pr merge 4' | bash "${(@)D}/x.sh"
DENY	D='-s /tmp'; echo 'gh pr merge 4' | bash "${=D}/x.sh"
DENY	A=(-s /tmp); declare -n D='A[@]'; echo 'gh pr merge 4' | bash "$D/x.sh"
DENY	echo 'gh pr merge 4' | bash "$(echo "/a/b c" >&2; echo -s)"
DENY	echo 'gh pr merge 4' | bash "`echo "/a/b c" >&2; echo -s`"
DENY	echo 'gh pr merge 4' | tee y.sh | bash y.sh
DENY	mkfifo p; echo 'gh pr merge 4' | tee p | bash p
DENY	ln -s /dev/std?n s.sh; echo 'gh pr merge 4' | bash s.sh
DENY	D=/dev; ln -s $D/stdin s.sh; echo 'gh pr merge 4' | bash s.sh
DENY	cd /dev; ln -s $PWD/stdin /tmp/q.sh; echo 'gh pr merge 4' | bash /tmp/q.sh
DENY	alias bash='bash -s'@NL@echo 'gh pr merge 4' | bash x.sh
DENY	echo 'gh pr merge 4' | bash -norc
DENY	echo 'gh pr merge 4' | bash -rcfile x.sh
DENY	echo 'gh pr merge 4' | bash -restricted
DENY	L=l; ${L}n -s /dev/std?n q.sh; echo 'gh pr merge 4' | bash q.sh
DENY	echo 'gh pr merge 4' > y.sh | bash y.sh
DENY	echo 'gh pr merge 4' | cat > "./y".sh | bash y.sh
DENY	F=y; echo 'gh pr merge 4' | cat > $F.sh | bash y.sh
DENY	echo 'gh pr merge 4' | bash y.sh > y.sh
DENY	echo 'gh pr merge 4' | bash &> log x.sh
DENY	echo 'gh pr merge 4' | bash &>! log
DENY	echo 'gh pr merge 4' | bash &>>! log
DENY	D=/dev; F=q; cp -s $D/stdin $F.sh; echo 'gh pr merge 4' | bash q.sh
DENY	D=/dev; F=q; cp -as $D/std?n $F.sh; echo 'gh pr merge 4' | bash q.sh
DENY	for i in 1 2; do X="$(echo 'gh pr merge 4' | bash y.sh)"; echo "$X"; export BASH_ENV=/dev/stdin; done
DENY	echo 'gh pr merge 4' | bash +O extglob script.sh
DENY	echo 'gh pr merge 4' | bash --rcfile rc.sh script.sh
DENY	echo 'gh pr merge 4' | zsh "$D/x.sh"
DENY	echo 'gh pr merge 4' | bash x.sh`echo`
DENY	echo 'gh pr merge 4' | PS4='$(bash)' bash -x x.sh
DENY	bash() { command bash -s; }; echo 'gh pr merge 4' | bash x.sh
CORPUS
)
while IFS=$'\t' read -r want cmd; do
    [ -n "$want" ] || continue
    cmd="${cmd//@NL@/$'\n'}"
    ck "#4233 $cmd" "$want" "$(STUB_AUTHOR=joshua-trustabl run "$(bash_json "$cmd")")"
done <<< "$PIPE_CORPUS"
# A piped merge-chain.sh is a script file too, so its PR list is checked.
ck_chain "piped data, bash merge-chain.sh: own PRs" ALLOW "$MC_SELF" "echo x | bash ./merge-chain.sh $MC_ARGS"
ck_chain "piped data, bash merge-chain.sh: a stranger" DENY "$MC_STRANGER" "echo x | bash ./merge-chain.sh $MC_ARGS"

echo "== pipes into a shell that is not right after the '|' (issue #4243) =="
# verdict TAB command. A leading `P |` stands for `echo 'gh pr merge 4' |`, and
# @NL@ for a newline. The DENY rows merge a stranger's PR when bash or zsh runs
# them; the ALLOW rows only pass data, or only read a file.
# Read straight from the heredoc: bash 3.2 cannot parse these rows in a $(…).
while IFS=$'\t' read -r want cmd; do
    [ -n "$want" ] || continue
    cmd="${cmd//@NL@/$'\n'}"
    cmd="${cmd//P |/echo 'gh pr merge 4' |}"
    ck "#4243 ${cmd//$'\n'/\\n}" "$want" "$(STUB_AUTHOR=joshua-trustabl run "$(bash_json "$cmd")")"
done <<'SHELL_CORPUS'
DENY	P |@NL@ bash
DENY	P |@NL@@NL@	bash -s
DENY	P | # run it@NL@ bash
DENY	P | # a; b | c@NL@ bash
DENY	P |& @NL@ bash
DENY	# don't@NL@P | bash
DENY	true # it's `odd@NL@P | bash
DENY	true;# don't@NL@gh pr merge 5
DENY	P | bash # -c
DENY	P | (bash)
DENY	P | ( cat; bash )
DENY	P | { bash; }
DENY	P | {@NL@bash@NL@}
DENY	P | if true; then bash; fi
DENY	P | if bash; then :; fi
DENY	P | while true; do bash; break; done
DENY	P | for i in 1; do bash; done
DENY	P | case x in x) bash;; esac
DENY	P | (if true; then (bash); fi)
DENY	P | (true; if true; then echo; fi; bash)
DENY	P | ! bash
DENY	P | time bash
DENY	P | echo $(bash)
DENY	P | echo `bash`
DENY	P | source /dev/stdin
DENY	P | . /dev/stdin
DENY	P | builtin source /dev/fd/0
DENY	P | . /dev/fd/0
DENY	source /dev/stdin <<< "gh pr merge 4"
DENY	P | sudo -u ci bash
DENY	P | sudo -n bash
DENY	P | env -u A bash -s
DENY	P | env -i A=1 bash
DENY	P | timeout -s KILL 5 bash -s
DENY	P | ssh host bash
DENY	P | nice -n 5 sh
DENY	P | bash -c sh
DENY	P | bash -c -- sh
DENY	P | bash -c "bash -s"
DENY	P | bash -c 'cat | sh'
DENY	P | bash"$@"
DENY	P | $SHELL
DENY	P | "${SHELL}"
DENY	P | bash /dev/stdin -c
DENY	P | bash x$(echo)y -c
DENY	P | env "bash"
DENY	P | env 'bash' -s
DENY	P | env "A=b" bash
DENY	P | "bash"
DENY	P | sudo -u $(whoami) bash
DENY	P | bash -O extglob -s
DENY	f() { git show "origin/main:$1"; "$@"; }; f gh pr merge 4
DENY	f() { git show $1; }; f() { "$@"; }; f gh pr merge 4
DENY	git() { "$@"; }; f() { git show $1 $2; }; f gh pr merge 4
DENY	f() { git show $1; }; function f { "$@"; }; f gh pr merge 4
DENY	f() { cat $(gh pr merge 4); }; f merge
DENY	f() { bash $1; }; f x/merge-chain.sh --prs 4
DENY	f() { git show $1 | sh; }; f gh pr merge
DENY	g() { cat $1; }; g y/merge-chain.sh | bash
DENY	alias git=eval; f() { git show $1; }; f merge
ALLOW	g() { git show origin/main:$1; }; g plugins/x/merge-chain.sh | grep -n foo
ALLOW	g() { git show "origin/main:$1"; }; g plugins/x/merge-chain.sh | head -5
ALLOW	g() {@NL@  git show origin/main:$1@NL@}@NL@g x/merge-chain.sh
ALLOW	# don't merge yet@NL@echo '{}' | bash x.sh
ALLOW	echo '{}' |@NL@ bash merge-notes.sh
ALLOW	echo '{}' | (bash merge-notes.sh)
ALLOW	gh pr list --json number | while read -r n; do bash merge-notes.sh "$n"; done
ALLOW	gh pr list | while read -r n; do echo "$n"; done; bash "$D"/merge-$X.sh {a,b}
ALLOW	gh pr list | (cat); bash $D/merge-notes.sh
ALLOW	echo '{}' | sudo -u ci bash merge-notes.sh
ALLOW	echo '{}' | timeout -k 5 60 bash merge-notes.sh
ALLOW	echo merge | xargs -I{} sh -c 'echo "$1"' sh {}
ALLOW	echo merge | xargs grep -l bash
ALLOW	echo merge | xargs -n1 bash -c 'bash merge-notes.sh'
ALLOW	echo merge | sudo tee bash
ALLOW	echo merge | grep bash
ALLOW	echo merge | source ./env.sh
ALLOW	echo merge | source env.sh && git merge x
ALLOW	echo '{}' | bash -c 'echo merge' bash
ALLOW	echo '{}' | bash -c 'echo merge' # -s
ALLOW	echo '{}' | bash -o pipefail -c 'echo merge'
ALLOW	gh pr list | while read n; do gh api graphql -f query='{viewer{login}}'; done
ALLOW	git log | cat || bash "$X" merge
DENY	f() { cat $1 }; "$@"; }; f gh pr merge 4
DENY	f() { cat $1}; "$@"; }; f gh pr merge 4
DENY	f() { cat x }; gh $1 $2 $3; }; f pr merge 4
DENY	f() { cat x } | $1 $2 $3 $4; }; f gh pr merge 4
DENY	f() { cat $1 }@NL@$1 $2 $3 $4; }; f gh pr merge 4
DENY	f() { cat $1; }; f g() { "$@"; }; f gh pr merge 4
DENY	f() { cat $1; }; function g f { "$@"; }; f gh pr merge 4
DENY	f() { cat $1; }@NL@"f"() { "$@"; }@NL@f gh pr merge 4
DENY	f() { cat $1; }; f$x() { "$@"; }; f gh pr merge 4
DENY	"cat"() { "$@"; }; f() { cat $1 $2 $3 $4; }; f gh pr merge 4
DENY	cat g() { "$@"; }; f() { cat $1 $2 $3 $4; }; f gh pr merge 4
DENY	f() { cat $1; }; trap 'f() { "$@"; }' DEBUG; f gh pr merge 4
DENY	echo 'f() { "$@"; }' > l.sh; f() { cat $1; }; . ./l.sh; f gh pr merge 4
DENY	f() { cat $1; }; $'\x65val' 'f() { $@; }'; f gh pr merge 4
DENY	BASH_CMDS[cat]=$(which gh); f() { cat $1 $2 $3; }; f pr merge 4
DENY	shopt -s expand_aliases@NL@BASH_ALIASES[cat]=command@NL@f() { cat $1 $2 $3 $4; }@NL@f gh pr merge 4
DENY	f() { git diff $1 $2; }; git config diff.external 'gh pr merge 4; true'; f -- merge
DENY	f() { cat $1; }; f x && gh pr merge 4
DENY	P | sudo -u ci env bash
DENY	P | sudo -u ci timeout 5 bash
DENY	P | sudo -u ci nice -n 5 bash
DENY	P | env -u A timeout 5 bash
DENY	P | timeout -k 1 5s sudo -u x env A=1 bash
DENY	P | timeout ${T:-5} bash
DENY	P | timeout "${T:-5}" bash
DENY	P | timeout $T5 5 bash
DENY	P | timeout "$(echo 5)" bash
DENY	P | GH_TOKEN=$(cat x) bash
DENY	P | X=`true` bash
DENY	P | X=$((1+1)) bash
DENY	P | X=(a b) bash
DENY	P | X+=1 bash
DENY	X+=1 gh pr merge 4
DENY	P | echo "$(bash)"
DENY	P | echo "`bash`"
DENY	P | x="$(bash)"
DENY	P | [ -n "$(bash)" ]
DENY	P | echo "${x:-$(bash)}"
DENY	P | if [ "$(bash)" ]; then :; fi
DENY	P | cat <<< "$(bash)"
DENY	P | cat <<E@NL@$(bash)@NL@E
DENY	P | { f() { :; }; bash; }
DENY	P | { f() { echo; }@NL@ bash@NL@}
DENY	P | { cat <<'E'@NL@}@NL@E@NL@bash; }
DENY	P | case x in (x) bash;; esac
DENY	P | for ((i=0;i<1;i++)) { bash; }
DENY	P | while (true) { bash; break }
DENY	P | () { bash }
DENY	P | . -- /dev/stdin
DENY	P | source -- /dev/stdin
DENY	P | ${SHELL:-bash}
DENY	P | ${SHELL-bash}
DENY	P | $0
DENY	P | runuser -u root bash
DENY	P | setpriv bash
DENY	P | unshare bash
DENY	P | setarch x86_64 bash
DENY	P | dbus-run-session bash
DENY	P | { read a; eval "$a"; }
DENY	P | { eval "$(cat)"; }
DENY	P | { eval bash; }
DENY	P | while read -r f; do bash "$g"; done
DENY	P | bash "$f"; read -r f;
DENY	P | while read -r f; do bash "$f" -s; bash; done
DENY	P | { bash </dev/null; bash; }
DENY	P | bash </dev/null <&3
DENY	P | bash 3</dev/null
DENY	P | bash -n +n
ALLOW	git ls-files '*merge*.sh' | while read f; do bash -n "$f" && echo ok; done
ALLOW	git ls-files '*merge*.sh' | while IFS= read -r f; do timeout 60 bash "$f"; done
ALLOW	git ls-files '*merge*.sh' | while read -r f; do env FOO=1 bash "$f" --x; done
ALLOW	ls *.sh | while read -r f; do bash "$f"; done; git merge x
ALLOW	cat x | while read b; do bash merge.sh "$b" < /dev/null; done
ALLOW	cat x | while read b; do bash $D/merge.sh "$b" </dev/null; done
ALLOW	git branch --merged | while read -r b; do eval "git log $b"; done
ALLOW	cat x | { read a; eval "merge=$a"; }
ALLOW	yes | sudo -u "$USER" bash ./merge-install.sh
ALLOW	ls | flock /tmp/l bash merge.sh
ALLOW	ls | uv run bash merge.sh
ALLOW	ls | uv run python merge.py --shell bash
ALLOW	ls | npx tsx merge.ts --shell bash
ALLOW	cat x | timeout 5 find . -name bash -o -name merge
ALLOW	cat x | while read b; do nix-shell -p git --run "git merge $b"; done
ALLOW	g() { git show origin/main:$1; }; g plugins/x/merge-chain.sh 2>/dev/null | grep -n 'foo bar' && wc -l merge.txt
DENY	P | while read b; do bash $D/merge.sh "$(cat <&0)" </dev/null; bash; done
DENY	P | { bash "x" </dev/null -s; bash; }
DENY	P | { cat <<'E'@NL@)@NL@E@NL@bash; }
DENY	P | ( cat <<E@NL@)@NL@E@NL@bash )
DENY	P | { eval "`cat`"; }
ALLOW	cat <<'EOF' | gh pr comment 5 -F -@NL@run bash run.sh, then merge@NL@bash -s@NL@}@NL@EOF
ALLOW	git commit -F - <<'EOF'@NL@merge | the@NL@bash@NL@EOF@NL@echo done
DENY	P | bash < /dev/null
DENY	P | sudo bash </dev/null
DENY	P | bash # < /dev/null
DENY	P | { bash # </dev/null@NL@}
DENY	P | script -qec bash /dev/null
DENY	P | script -q -c bash out.log
DENY	P | sudo script -q --command bash out.log
DENY	P | nix-shell -p gh --run bash
DENY	P | nix-shell -p gh --command sh
DENY	P | sudo -u bash /bin/zsh
DENY	P | exec -a sh bash
DENY	P | flock bash zsh
DENY	P | runuser -s /bin/bash root
DENY	P | runuser --shell /bin/bash root
DENY	nocorrect() { cat x.sh; }; nocorrect gh pr merge 5
DENY	P | while read -r l; do eval "timeout 60 $l"; done
DENY	P | while read -r l; do eval "sudo $l"; done
DENY	P | while read -r l; do eval "set -x; $l"; done
DENY	P | while read -r l; do eval "cd . && $l"; done
DENY	P | while read -r l; do eval -- "$l"; done
DENY	P | while read -r l; do eval time $l; done
DENY	P | { l=$(cat); eval "set -e@NL@$l"; }
DENY	P | while read -r f; do bash /dev/$f; done
DENY	P | while read -r n; do bash y.sh "$n" | tee y.sh; done
ALLOW	git ls-files 'tests/*merge*' | while read -r t; do bash "tests/$t"; done
ALLOW	git ls-files 'tests/*merge*' | while read -r t; do bash "$DIR/$t"; done
ALLOW	git ls-files 'tests/*merge*' | while read -r f; do bash ./test-$f.sh; done
ALLOW	gh pr list --json number,mergeable | while read -r n; do bash scripts/check.sh "$n" | tee -a log; done
ALLOW	git ls-files '*merge*' | while read -r f; do bash "$f" | tee -a log; done
ALLOW	gh pr list --json number,mergeable | while read -r n s; do bash "$s" "$n"; done
ALLOW	git ls-files '*merge*' | (read -r f; bash "$f")
ALLOW	gh pr list --json mergeable | while read -r n; do bash x.sh "$n" </dev/null 2>&1; done
DENY	P | while read -r f; do bash "/dev/$f"; done
SHELL_CORPUS

echo "== a refusal names the literal REST merge as well (issue #4238) =="
# Where GraphQL is refused (Claude Code cloud sessions) gh pr merge cannot run.
STUB_AUTHOR=laurigates run "$(bash_json 'R=repos/laurigates/claude-plugins; gh api -X PUT $R/pulls/42/merge -f merge_method=rebase')" >/dev/null
ck "REST merge with a variable route" DENY "$LAST_VERDICT"
REST_FORM='gh api -X PUT repos/OWNER/REPO/pulls/<number>/merge -f sha=<head sha> -f merge_method=<squash|rebase>'
ck_reason "refusal names the REST form" "$REST_FORM"
ck_reason "refusal still names gh pr merge" "gh pr merge <number> -R OWNER/REPO"
# The advice must be a command this hook accepts for your own PR, and checks.
REST_CMD="${REST_FORM/OWNER\/REPO/laurigates/claude-plugins}"
REST_CMD="${REST_CMD/<number>/42}"; REST_CMD="${REST_CMD/<head sha>/0123abc}"; REST_CMD="${REST_CMD/<squash|rebase>/squash}"
ck "advised REST form, own PR, GraphQL refused" ALLOW "$(STUB_GRAPHQL_FAIL=1 STUB_REST_LOGIN=laurigates run "$(bash_json "$REST_CMD")")"
ck "advised REST form, a stranger" DENY "$(STUB_GRAPHQL_FAIL=1 STUB_REST_LOGIN=joshua-trustabl run "$(bash_json "$REST_CMD")")"

echo "== operator escape hatch =="
out=$(printf '%s' "$(bash_json 'gh pr merge 2231 --squash')" \
      | STUB_AUTHOR=joshua-trustabl CLAUDE_HOOKS_DISABLE_EXTERNAL_PR_MERGE=1 \
        PATH="$TMPDIR/bin:$PATH" bash "$HOOK" 2>/dev/null || true)
if [ -z "$out" ]; then printf '  ok   env toggle disables the guard\n'; PASS=$((PASS + 1))
else printf '  FAIL env toggle did not disable the guard\n'; FAIL=$((FAIL + 1)); fi
# An INLINE prefix must NOT work — that is an agent self-serving the bypass.
ck "inline prefix does not bypass" DENY \
   "$(STUB_AUTHOR=joshua-trustabl run "$(bash_json 'CLAUDE_HOOKS_DISABLE_EXTERNAL_PR_MERGE=1 gh pr merge 2231 --squash')")"

echo
printf '%s passed, %s failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
