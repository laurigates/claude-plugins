#!/usr/bin/env bash
# PreToolUse hook — refuses to let an agent merge a PR authored by someone other
# than the repo operator or a known bot.
#
# Why this exists: a public repo attracts drive-by PRs, and the merge tooling
# (both the human `ghsq`/`ghrb` wrappers and an agent's `gh pr merge`) is built
# for bulk-merging your OWN and bots' PRs. A stranger's PR riding that bulk
# reflex is merged code you never read — and PRs that add a workflow, a hook, or
# a shell script execute on merge. Vetting an external contribution is a human
# judgement call, so the agent path is closed and pointed at the human one.
#
# Behavior:
#   - `gh pr merge`, `gh api -X PUT .../pulls/N/merge`, and the GitHub MCP
#     merge_pull_request tool are checked.
#   - Author == the authenticated user, or a bot → allowed silently.
#   - Anyone else → denied, with the author, the association, and which touched
#     paths execute, plus the human command to run instead.
#   - Author cannot be determined (network, an unresolvable `$var` selector in a
#     loop, a bad PR number) → denied. "Can't verify" is not "safe". A failed
#     lookup (rate limit, auth) is named as one, never as a foreign author
#     (issue #3602).
#   - Any command that is not a merge → allowed, immediately.
#   - A command that merely MENTIONS `gh pr merge` — in prose, in a quoted
#     argument, in a heredoc body — is not a merge. Detection is positional:
#     the phrase must begin a command (issue #2307). The guard once denied
#     `gh pr create` because the PR body quoted the phrase, and the agent
#     retitled the user-visible PR to get past it.
#   - EVERY merge in the command is checked, not just the first (issue #2889):
#     `gh pr merge 5 && gh pr merge 5 -R other/repo` checks both. Arguments
#     are read as gh (cobra/pflag) reads them: -R/--repo attached, `=`,
#     clustered (`-sRx`), quoted (`"-R"`), or before `pr` (`gh -R x pr merge`);
#     -s/-m/-r/-d are booleans, -A is --author-email.
#   - The repository is the -R/--repo value; without one, the hook's cwd —
#     except when the command is exactly `cd <literal dir> && gh pr merge …`
#     (issue #2872), plus at most trailing `gh pr view`/`gh pr checks` calls
#     (issue #4243), resolved in that directory. Without -R, anything earlier
#     in the command that changes which repository gh resolves — GH_REPO, any
#     other cd/pushd/env -C/GIT_DIR, a git remote/config change, gh repo
#     set-default, a gh function, a redirection into .git, a background `&` —
#     is DENIED as unverifiable, never resolved in the wrong place.
#   - An argument the shell expands at run time ($var, $(…), backticks, an
#     unquoted glob/brace/extglob), a variable command word in front of any
#     merge route (`$GH pr merge`, `$GH api …/pulls/N/merge`, `$GH api
#     graphql`), xargs/parallel, a piped `| bash` (`| bash script.sh` reads
#     its script from the file and passes, issue #4233; the shell is found
#     past a newline, a comment, a compound command and wrapper options, and
#     `source /dev/stdin` counts as one, issue #4243), a shell whose script is a
#     process substitution (`bash <(…)`, `source <(…)`, zsh `=(…)`), a call to
#     a shell function defined in the same command (`f(){ "$@"; }; f gh pr
#     merge …`, zsh `() { … } gh pr merge …`) given merge or --prs arguments
#     (unless the whole command holds only readers such as `git show`),
#     GraphQL merge mutations, and GraphQL queries fed on stdin are DENIED as
#     unverifiable (issue #3262 for the process-substitution and function
#     forms). An unquoted `eval gh pr merge …` is scanned as nested command
#     text, exactly like `eval "…"`.
#   - Running git-plugin's merge-chain.sh (`merge-chain.sh …`, `./…/merge-chain.sh`,
#     `"${CLAUDE_SKILL_DIR}/scripts/merge-chain.sh"`, `bash|sh|zsh <path>/merge-chain.sh`,
#     `source …`) merges every PR in its --prs list through gh calls this hook
#     never sees, so the command is checked as one merge per listed PR against
#     --repo, BEFORE the script runs: one disallowed author denies the whole
#     command, naming that PR. Detection is positional, as above, so a mention
#     in prose, a quoted argument or a quoted heredoc body that no shell or
#     pipe reads is not an invocation. An unquoted `$HOME/…` or `${HOME}/…`
#     path is judged as the literal path it expands to when HOME is a plain
#     absolute path the command does not touch; `~/…` already is (issue
#     #3533). A quoted variable path is not accepted on its file name (issue
#     #3882): `"$HOME/…"` follows the $HOME rule, and only the exact plugin
#     paths `"${CLAUDE_SKILL_DIR}/scripts/merge-chain.sh"` and
#     `"${CLAUDE_PLUGIN_ROOT}/skills/git-merge-hazards/scripts/merge-chain.sh"`
#     (or `$VAR` spellings) resolve, to the git-plugin script in the plugin
#     cache, while the command names neither variable other than as that
#     `$VAR`/`${VAR}` read (an assignment, an export or a bare mention).
#     Any other variable or substitution in the path is DENIED. The
#     arguments are read exactly as the script reads them (separate words;
#     `--prs` comma-separated, spaces dropped, a leading `#` allowed). DENIED as
#     unverifiable: no --repo or --prs, a non-integer entry, a `$var` or
#     command substitution in --prs/--repo, an unquoted expansion or glob in
#     any word (the script path included), an argument the script does not
#     accept, and a script path that is a variable or glob given a --prs list.
#     `cleanup-merged.sh` takes the same list and merges nothing, so `bash
#     <path>/cleanup-merged.sh --root $R --prs 1,2` passes (issue #4281).
#     `-h`/`--help` merges nothing and is allowed. Cost: one `gh pr view` per
#     listed PR (plus the one cached `gh api user`), sequential, within the
#     hook's 20 s timeout — a timeout blocks (onFailure), so a very long list
#     fails closed.
#   - A crash after a command is recognised as a possible merge DENIES (EXIT
#     trap). Without `onFailure: "block"` (any client before 2.1.295) a hook
#     error is non-blocking, so dying would let the merge run; the trap keeps
#     it closed on every client.
#
# Deliberately does NOT defer to permission mode "auto" (unlike
# branch-protection.sh). Auto mode's classifier models destructive-git and
# protected-branch risk; it has no notion of PR *authorship trust*, so deferring
# would not be avoiding a double-gate, it would be leaving the gap open.
#
# Toggle: a human operator can export CLAUDE_HOOKS_DISABLE_EXTERNAL_PR_MERGE=1
# in their shell environment. The toggle is only honored when set in the process
# environment — inline prefixes like
# `CLAUDE_HOOKS_DISABLE_EXTERNAL_PR_MERGE=1 gh pr merge 5` on the command line
# are intentionally NOT honored, so agents cannot self-serve the bypass.
#
# Matches: Bash, mcp__github__merge_pull_request
# Detects: gh pr merge / gh api PUT pulls/N/merge / MCP merge_pull_request /
#          merge-chain.sh --repo R --prs N,M (one check per listed PR)
# Allows: your own PRs, bot PRs (release-please, renovate, dependabot, …), and
#         every non-merge command

set -euo pipefail

# Block messages end with this plugin's version marker (#3532). Without the
# library the fallback prints the message alone, and the hook still blocks.
_lib="$(dirname "${BASH_SOURCE[0]}")/lib"
# shellcheck source=lib/hook-block.sh
# shellcheck disable=SC1091  # path resolves at runtime, relative to this hook
if [ -r "$_lib/hook-block.sh" ]; then . "$_lib/hook-block.sh"; else hook_block_msg() { printf '%s\n' "$1"; }; fi

# Human-operator escape hatch: only honored from the process environment.
[ "${CLAUDE_HOOKS_DISABLE_EXTERNAL_PR_MERGE:-}" = "1" ] && exit 0

command -v gh >/dev/null 2>&1 || exit 0
command -v jq >/dev/null 2>&1 || exit 0

# Registered with `"onFailure": "block"` (Claude Code 2.1.295+), so a crash
# before the EXIT trap below is armed would block an ordinary command. Input
# jq cannot parse, or whose tool_input is not an object, is not a tool call
# this hook can judge: exit 0, explicitly.
INPUT=$(cat)
printf '%s' "$INPUT" | jq -e 'type == "object" and ((.tool_input // {}) | type == "object")' >/dev/null 2>&1 || exit 0
TOOL_NAME=$(printf '%s' "$INPUT" | jq -r '.tool_name // empty')
HOOK_CWD=$(printf '%s' "$INPUT" | jq -r '.cwd // empty')

deny() {
  local reason json_reason
  reason="$(hook_block_msg "$1")"
  json_reason=$(printf '%s' "$reason" | jq -Rs .)
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":%s}}\n' "$json_reason"
  exit 0
}

# Fail CLOSED on a crash. Once a tool call may be a merge, any unexpected exit
# — a bash-4 builtin missing on bash 3.2 (exit 127), an unbound variable, a
# failed assignment under set -e — is a non-blocking hook error on clients
# without `onFailure: "block"` (before 2.1.295), and the merge would run
# unchecked. With the key it blocks, but as an opaque hook error rather than a
# deny that says why. deny() exits 0, and so does every allow
# path, so only a crash reaches the deny here. Armed only after the cheap
# non-merge bail-outs, so a crash cannot block an ordinary command.
# shellcheck disable=SC2317  # invoked indirectly, as an EXIT trap
fail_closed_on_crash() {
  local rc=$?
  [ "$rc" -eq 0 ] && return 0
  trap - EXIT
  deny "Refusing this command: the merge guard hit an internal error (exit ${rc}) while checking it for a PR merge, so it cannot tell whether — or whose PR — it merges. 'Cannot verify' is not 'safe'. Run the merge as a plain command (gh pr merge <number> -R OWNER/REPO), or ask the user."
}

# ---------------------------------------------------------------------------
# Work out which PR (if any) this tool call would merge.
#   PR_SELECTOR — number / URL / branch, or empty to mean "current branch's PR"
#   PR_REPO     — OWNER/REPO, or empty for the repo at the cwd
# ---------------------------------------------------------------------------
PR_SELECTOR=""
PR_REPO=""
# One \037-separated record per merge the tool call would perform; see the
# record format above the check loop at the end of this file.
DETECT=""

case "$TOOL_NAME" in
  mcp__github__merge_pull_request)
    trap fail_closed_on_crash EXIT
    PR_SELECTOR=$(printf '%s' "$INPUT" | jq -r '.tool_input.pullNumber // .tool_input.pull_number // empty')
    OWNER=$(printf '%s' "$INPUT" | jq -r '.tool_input.owner // empty')
    REPO=$(printf '%s' "$INPUT" | jq -r '.tool_input.repo // empty')
    # These values go into a \037-separated, newline-ended record, exactly as
    # the Bash command text does, so they get the same anti-forging guard: a
    # \037 in `repo` would cut the record at a repository the tool was never
    # asked to merge in (PR #3054 review).
    case "${PR_SELECTOR}${OWNER}${REPO}" in
      *$'\036'*|*$'\037'*|*$'\n'*|*$'\r'*)
        deny "Refusing this merge: its owner, repo or pullNumber contains a control character (newline or \\036/\\037), so this hook cannot check which PR it merges. Pass plain values and retry." ;;
    esac
    [ -n "$OWNER" ] && [ -n "$REPO" ] && PR_REPO="$OWNER/$REPO"
    DETECT=$(printf 'merge\037%s\037%s\037\037\037' "$PR_SELECTOR" "$PR_REPO")
    ;;
  Bash)
    COMMAND=$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty')
    [ -z "$COMMAND" ] && exit 0

    # Fast bail-out: the overwhelming majority of Bash calls are not merges.
    # This is a cheap SUPERSET prefilter only — it says "the phrase appears
    # somewhere in the text", which is NOT the same as "this command merges".
    # DETECT below is what actually decides. Anything the structural pass can
    # match must also match here, or it would never be reached — so it runs on
    # the text with quotes and backslashes removed (`gh pr "merge"`, `m\erge`),
    # and it is deliberately loose: any `merge` (gh pr merge, the REST route,
    # the GraphQL mergePullRequest / enablePullRequestAutoMerge mutations) and
    # any `graphql` call (a query read from @file may hold a merge mutation;
    # issue #2889), and any `prs` (a merge-chain.sh PR list behind a script
    # path this pass cannot name, such as `./m?rge-chain.sh --prs 5`).
    if ! grep -Eiq 'merge|graphql|prs' <<<"$(tr -d "\"'\\\\" <<<"$COMMAND")"; then
      exit 0
    fi
    trap fail_closed_on_crash EXIT

    # ro_names TEXT: every function TEXT defines has a name that is no shell
    # word, and every command word that is not a reader is one of them.
    ro_names() {
      printf '%s' "$1" | awk '
        { t = (NR > 1 ? t "\n" $0 : $0) }
        END {
          q = sprintf("%c", 39); gsub(q "[^" q "]*" q, "Q", t); gsub(/"[^"]*"/, "Q", t)
          split("git cat head tail grep wc ls", r, " "); for (k in r) ok[r[k]] = 1
          split("if then else elif fi do done while until for select case esac time function coproc eval exec source command builtin trap alias nocorrect noglob repeat foreach end declare typeset local export readonly integer float", b, " ")
          for (k in b) bad[b[k]] = 1
          u = t
          while (match(u, /[A-Za-z_][A-Za-z0-9_]* ?[(][)]/)) {
            d = substr(u, RSTART, RLENGTH); sub(/ ?[(][)]$/, "", d); u = substr(u, RSTART + RLENGTH)
            if ((d in ok) || (d in bad)) exit 1
            ok[d] = 1
          }
          gsub(/2>&1/, "", t); gsub(/[A-Za-z_][A-Za-z0-9_]* ?[(][)] ?[{]/, ";", t); gsub(/[}]/, ";", t)
          nw = split(t, w, /[;|&\n]+/)
          for (k = 1; k <= nw; k++) { split(w[k], x, " "); if (x[1] != "" && !(x[1] in ok)) exit 1 }
          exit 0
        }'
    }

    # -----------------------------------------------------------------------
    # Structural pass (issue #2307). The old code grepped the raw command text,
    # so ANY mention of the phrase read as a merge: `echo "docs: … gh pr merge"`
    # was denied, and a real `gh pr create` was blocked because its --body
    # heredoc quoted the phrase (the agent then RETITLED the user-visible PR to
    # get past the guard — the guard distorting product content is the bug).
    #
    # The awk below walks the command once and produces a length-preserving
    # MASKED copy in which heredoc bodies and quoted argument values are
    # replaced by `X`. Because masking is character-for-character, byte offsets
    # in the mask and in the original agree exactly, so structure is decided on
    # the mask while values are still read from the original.
    #
    # It then splits the mask into statements at unquoted `;`, `&`, `|`, `(`,
    # `)`, backticks and newlines, strips leading `VAR=value` assignments,
    # shell keywords (`do`, `then`, …), redirections and command wrappers from
    # each, and reports EVERY statement whose command word is a merge, one
    # record each (issue #2889: reporting only the first let a second,
    # external merge through). Each record carries the hazards found in the
    # text before it, which decide whether its repository can be known.
    #
    # A quoted string OR a heredoc body is scanned as nested command text (not
    # masked) when the statement's effective command word is a shell invoker
    # (`bash -c '…'`, `eval "…"`, `bash <<EOF … EOF`) or runs a string
    # argument (`watch '…'`, `env -S '…'`, `ssh host '…'`), so feeding a merge
    # to a shell as script text does not evade the guard. "Effective" means
    # the wrapper prefix is skipped first, so `sudo -u ci bash -c '…'` is a
    # shell invoker too. Code that RUNS inside otherwise-masked text — `$(…)`
    # and backticks inside double quotes, and inside an unquoted heredoc
    # (<<EOF, where markdown backticks execute) — is command text too.
    #
    # Why awk and not `ast-grep --lang bash` (used by bash-antipatterns.sh):
    # that hook is a STYLE nudge and is designed to fail OPEN where ast-grep is
    # absent. This hook is a security guard — a second, weaker code path for
    # "ast-grep missing" is exactly the path an agent would end up on, and
    # failing open there would hand back the hole this hook exists to close.
    # awk is POSIX-guaranteed, so there is one path and it is always structural.
    # -----------------------------------------------------------------------
    # The scan, as a function of (text, enclosing prefix, enclosing background
    # flag, 1 to read `&>` as a POSIX sh does, 1 to read comments) so it can be re-run over command substitutions it hands back.
    # The operator's HOME, for expanding a `$HOME/…/merge-chain.sh` path
    # (issue #3533): only an absolute value made of characters that neither
    # split nor glob, so the expansion is exactly one literal word.
    SAFEHOME=""
    SAFEHOME_RE='^/[A-Za-z0-9._/@,:%=+-]*$'
    if [[ "${HOME:-}" =~ $SAFEHOME_RE ]]; then SAFEHOME="$HOME"; fi
    detect_scan() {
      printf '%s' "$1" | OUTERPRE="$2" OUTERBG="$3" INPIPE="${INPIPE:-0}" SHREAD="${4:-}" CMTREAD="${5:-}" SAFEHOME="$SAFEHOME" awk '
      # scan(t): read one shell word the way the shell would, WITHOUT running
      # anything. Sets SV (the word with quotes and escapes removed — what the
      # program receives when nothing expands), SDYN (a `$` or backtick outside
      # single quotes: the word is not known until the shell runs),
      # SUDYN (one fully UNQUOTED: it can also split into several words),
      # SGLOB (an unquoted glob, brace or zsh-extendedglob character: the word
      # can expand to file names — a file named `-R` turns `-?` into `-R`) and
      # SCOMMENT (the word starts an unquoted `#` comment).
      function scan(t,   n, i, c, q, nx) {
        SV = ""; SDYN = 0; SUDYN = 0; SGLOB = 0; SCOMMENT = 0
        n = length(t); q = 0; i = 1
        while (i <= n) {
          c = substr(t, i, 1)
          if (q == 1) { if (c == SQ) q = 0; else SV = SV c; i++; continue }
          if (q == 2) {
            if (c == DQ) { q = 0; i++; continue }
            if (c == "\\") {
              nx = substr(t, i + 1, 1)
              if (nx == "\n") { i += 2; continue }
              if (nx == "$" || nx == BT || nx == DQ || nx == "\\") { SV = SV nx; i += 2; continue }
            }
            if (c == "$" || c == BT) SDYN = 1
            SV = SV c; i++; continue
          }
          if (c == "\\") { nx = substr(t, i + 1, 1); if (nx != "\n") SV = SV nx; i += 2; continue }
          if (c == SQ) { q = 1; i++; continue }
          if (c == DQ) { q = 2; i++; continue }
          if (c == "$" || c == BT) { SDYN = 1; SUDYN = 1 }
          else if (c == "#" && i == 1) SCOMMENT = 1
          else if (index("?*[{}^#", c) || (c == "~" && i > 1)) SGLOB = 1
          SV = SV c; i++
        }
      }
      # in_redir(i): the & or | at buf[i] belongs to a redirection (`2>&1`,
      # `>|x`, `&>x`) and does not end the statement: `gh pr merge 2>&1 5`
      # merges 5. That is the bash and zsh reading of `&>`. A POSIX sh ends the
      # command at the `&`, so `true &>x gh pr merge 5` merges there. Which
      # shell runs the text is unknown, so the caller scans a text holding
      # `&>` twice; with SHREAD set, `&>` splits and SHSPLIT keeps the first
      # split. Only statements after it are reported then: the first scan
      # reported the rest.
      function in_redir(i,   c, p) {
        c = substr(buf, i, 1); p = (i > 1) ? substr(buf, i - 1, 1) : ""
        if ((p == ">" || (p == "<" && c == "&")) && (c == "&" || c == "|")) return (i < 3 || substr(buf, i - 2, 1) != "\\")
        if (!(c == "&" && p != "&" && p != "|" && substr(buf, i + 1, 1) == ">")) return 0
        if (!SHREAD) return 1
        if (!SHSPLIT) SHSPLIT = i
        return 0
      }
      # word_end(mm, i, n): the position after the word that starts at i. An
      # unquoted < or > ends a word without a blank, so `merge>/dev/null 5` is
      # the word `merge` and a redirection. The redirection is one word with
      # its fd (`2>`, `&>`) and an attached target.
      function word_end(mm, i, n,   c) {
        if (match(substr(mm, i), "^" RED)) i += RLENGTH
        while (i <= n) {
          c = substr(mm, i, 1)
          if (c == " " || c == "\t" || c == "\n" || c == "<" || c == ">") break
          if (c == "&" && substr(mm, i + 1, 1) == ">") break
          if (c == "\\") i++
          i++
        }
        return i
      }
      # tokenize(mask, orig): split a statement into words on the MASK (so a
      # blank inside a quoted value does not split it) and read each word back
      # from the original at the same offsets. Fills TM/TO/TP, returns the count.
      function tokenize(mm, oo,   n, i, s, c, nt) {
        n = length(mm); nt = 0; i = 1
        while (i <= n) {
          c = substr(mm, i, 1)
          if (c == " " || c == "\t" || c == "\n") { i++; continue }
          s = i; i = word_end(mm, i, n)
          nt++; TM[nt] = substr(mm, s, i - s); TO[nt] = substr(oo, s, i - s); TP[nt] = s
        }
        return nt
      }
      function base(w) { sub(/.*\//, "", w); return w }
      # capture_sub(i): buf[i] starts `$(` or a backtick inside double quotes.
      # Record the substitution text, and the command text before it (the
      # context its hazards are judged in), for the caller to scan.
      function capture_sub(i,   j, d, qq, ch, e) {
        if (substr(buf, i, 1) == BT) {
          j = i + 1
          while (j <= n && substr(buf, j, 1) != BT) { if (substr(buf, j, 1) == "\\") j++; j++ }
          e = j; i += 1
        } else {
          j = i + 2; d = 1; qq = 0
          while (j <= n && d > 0) {
            ch = substr(buf, j, 1)
            if (qq == 1) { if (ch == SQ) qq = 0 }
            else if (ch == "\\") j++
            else if (qq == 2) { if (ch == DQ) qq = 0 }
            else if (ch == SQ) qq = 1
            else if (ch == DQ) qq = 2
            else if (ch == "(") d++
            else if (ch == ")") d--
            j++
          }
          e = j - 1; i += 2
        }
        # The recursive scan owns everything up to e — a backtick inside a
        # quoted heredoc inside this $(…) is prose there, not a substitution.
        capend = e
        nsub++; subs[nsub] = ns; subt[nsub] = substr(buf, i, e - i); subp[nsub] = substr(buf, 1, i - 1)
      }
      function bad_word() { return SDYN ? "dyn" : (SGLOB ? "glob" : (SV ~ QCH ? "quote" : "")) }
      # ghparse(i0, nt): read `gh …` from token i0 the way gh (cobra/pflag)
      # does. Flags may come before `pr` and between `pr` and `merge`
      # (`gh -R x pr merge 5`, `gh pr -R x merge 5`). Returns 1 for a merge
      # and sets SEL (selector), REP (--repo/-R value), UNV (why the arguments
      # cannot be verified, or empty), REDGIT (a redirection into a .git path)
      # and SUB1 (the first subcommand word, e.g. "api").
      #
      # Valued flags of gh pr merge — and ONLY those, so the word after a
      # boolean is not skipped: -b/--body, -F/--body-file, -t/--subject,
      # -A/--author-email, --match-head-commit and -R/--repo. -s (--squash),
      # -m (--merge), -r (--rebase), -d (--delete-branch) are booleans; gh pr
      # merge has no --title. Short flags cluster (`-sR x`, `-sRx`), take an
      # attached value (`-Rx`, `-R=x`), and quotes do not hide a flag (`"-R"`).
      function ghparse(i0, nt,   j, sv, skip, redir, endo, name, val, hasv, k, ch, rest, pre, lenient, bad) {
        SEL = ""; HAVESEL = 0; REP = ""; UNV = ""; SUB1 = ""; REDGIT = 0
        ph = 0; skip = 0; redir = 0; endo = 0; pre = ""
        for (j = i0 + 1; j <= nt; j++) {
          scan(TO[j]); sv = SV
          if (SCOMMENT) break
          if (redir) { if (sv ~ /\.git/) REDGIT = 1; redir = 0; continue }
          # A redirection, decided on the MASK so a quoted ">" stays an argument.
          # It is no argument wherever it stands: in `-b >log 5` gh sees `-b 5`.
          if (TM[j] ~ ("^" RED)) {
            if (TM[j] ~ ("^" RED "$")) redir = 1
            else { rest = TO[j]; sub("^" RED, "", rest); scan(rest); if (SV ~ /\.git/) REDGIT = 1 }
            continue
          }
          if (skip) {
            if (skip == 2) { REP = sv; bad = bad_word(); if (bad != "") UNV = bad }
            else if (SUDYN || SGLOB) UNV = (SUDYN ? "dyn" : "glob")
            skip = 0; continue
          }
          if (ph == 2 && !endo && sv == "--") { endo = 1; continue }
          if (!endo && sv ~ /^-./) {
            lenient = 0
            if (sv ~ /^--/) {
              name = sv; hasv = 0
              if (index(sv, "=")) { name = substr(sv, 1, index(sv, "=") - 1); val = substr(sv, index(sv, "=") + 1); hasv = 1 }
              if (name == "--repo") { if (hasv) REP = val; else skip = 2 }
              else if (ph == 2 && (name in LVAL)) { if (hasv) lenient = 1; else skip = 1 }
            } else {
              for (k = 2; k <= length(sv); k++) {
                ch = substr(sv, k, 1)
                if (ch == "R" || (ph == 2 && index("bFtA", ch))) {
                  rest = substr(sv, k + 1); sub(/^=/, "", rest)
                  if (rest != "") { if (ch == "R") REP = rest; else lenient = 1 }
                  else skip = (ch == "R" ? 2 : 1)
                  break
                }
              }
            }
            # A non-repo flag with its value attached (`--subject="$(…)"`) is
            # one word whatever the value expands to, unless it is unquoted.
            if (lenient) { if (SUDYN || SGLOB) bad = (SUDYN ? "dyn" : "glob"); else bad = "" }
            else bad = bad_word()
            if (bad != "") { if (ph == 2) UNV = bad; else pre = bad }
            continue
          }
          bad = bad_word()
          if (ph < 2) {
            # An unknowable word before `merge` could be a flag or `pr` itself.
            if (bad != "") { pre = bad; continue }
            if (ph == 0 && sv == "pr") { ph = 1; continue }
            if (sv == "merge" && (ph == 1 || pre != "")) { ph = 2; if (pre != "") UNV = pre; continue }
            if (ph == 0) SUB1 = sv
            return 0
          }
          if (bad != "") UNV = bad
          if (!HAVESEL) { SEL = sv; HAVESEL = 1 }
        }
        if (skip == 2 && UNV == "") UNV = "dangling"
        return (ph == 2)
      }
      # The text with quotes and backslashes dropped, for hazard-word scans.
      function dequote(t) { gsub(QCH, "", t); return t }
      # emit_merge: one record per merge, with the hazards that decide whether
      # its repository can be known. Fields are \037-separated:
      #   KIND SEL REPO UNV FLAGS EXTRA
      function emit_merge(kind, sel, rep, unv, gpos, a, wrapped, trunc,   scope, d, l, fl) {
        # OUTERPRE: the enclosing command text before this one, when this text
        # is a command substitution the caller handed back (SUB).
        scope = OUTERPRE substr(buf, 1, gpos - 1)
        # Inside a loop the text AFTER the merge runs before its next iteration.
        if (dequote(scope) ~ /(^|[^A-Za-z0-9_-])(do|while|until)([^A-Za-z0-9_-]|$)/) scope = OUTERPRE buf
        d = dequote(scope); l = dequote(substr(buf, a, gpos - a))
        fl = ""
        if (trunc) fl = fl ",trunc"
        if (d ~ DIRW || d ~ GITENV || d ~ /\.git([^A-Za-z0-9_]|$)/ || d ~ GHFUNC || d ~ SRCDOT || REDGIT \
            || (wrapped && l ~ CHDIRFLAG)) fl = fl ",dirchg"
        if (d ~ /(^|[^A-Za-z0-9_-])(checkout|switch)([^A-Za-z0-9_-]|$)/) fl = fl ",branchchg"
        # GH_REPO spelled out, or an environment entry whose NAME is only known
        # at run time (`export $V=x`, `env "$V" gh …` with V=GH_REPO=x).
        if (d ~ /GH_REPO/ || d ~ DYNEXPORT || (wrapped && l ~ /[$`]/)) fl = fl ",ghrepo"
        if (d ~ GHHOSTW) fl = fl ",ghhost"
        if (hasbg || OUTERBG) fl = fl ",bg"
        gsub(/[\n\037]/, " ", sel); gsub(/[\n\037]/, " ", rep)
        printf "%s\037%s\037%s\037%s\037%s\037%s\n", kind, sel, rep, unv, fl, ""
      }
      function emit_other(kind, rep, sel, unv, extra, gpos,   d) {
        d = dequote(OUTERPRE substr(buf, 1, gpos - 1))
        printf "%s\037%s\037%s\037%s\037%s\037%s\n", kind, sel, rep, unv, (d ~ GHHOSTW ? ",ghhost" : ""), extra
      }
      # api_scan: a client that can CALL the REST/GraphQL API (gh api, curl, …).
      # Every literal REST merge route is one record; a route whose owner,
      # repo or number is not a plain literal (`repos/$R/pulls/5/merge`,
      # `{owner}/{repo}`) cannot be verified. GraphQL merges name the PR by
      # node id, so they are not resolvable here at all.
      #
      # dynw: the command word is a variable, so it is not even known to be gh
      # — every route and every GraphQL call is unverifiable (UNV cmdword).
      # piped: the statement reads a pipe on stdin. A GraphQL call whose stdin
      # is a pipe, a heredoc, a herestring or a `<` redirection (other than
      # /dev/null) may take its query from there, which this hook cannot read.
      # isgh: the command is `gh api`, whose -f/-F fields other than `query`
      # are GraphQL variables. A variable cannot supply the query, so its value
      # is left out of the file test (`-F body=@reply.md`); every other `@`
      # stays in, and so does a word that can expand to several. Quotes do not
      # rule that out ("$@", "${a[@]}", "${!v}", zsh "${=x}"), so only the two
      # forms that are always one word are trusted: "$NAME" and "${NAME}". A
      # field whose name only contains "query" also stays in, on the side of
      # refusing.
      function one_word_vars(s) {
        if (s ~ /[$][A-Za-z_][A-Za-z0-9_]*\[/) return 0
        gsub(/[$][A-Za-z_][A-Za-z0-9_]*/, "", s)
        gsub(/[$][{][A-Za-z_][A-Za-z0-9_]*[}]/, "", s)
        return !(index(s, "$") || index(s, BT))
      }
      function var_field(prev) {
        if (SUDYN || SGLOB || (SDYN && !one_word_vars(SV))) return 0
        if (tolower(SV) ~ /^[^=]*(=[^=]*)?query[^=]*=/) return 0
        if (prev ~ /^(-[fF]|--field|--raw-field)$/) return (SV ~ /^[A-Za-z_][A-Za-z0-9_]*=/)
        return (SV ~ /^(-[fF]|--field=|--raw-field=)[A-Za-z_][A-Za-z0-9_]*=/)
      }
      function api_scan(i0, nt, gpos, dynw, piped, isgh,   prev, ftxt, j, txt, qdyn, lt, t, p, found, pp, stdin, rt, skipn) {
        txt = ""; ftxt = ""; prev = ""; qdyn = 0; stdin = piped; skipn = 0
        for (j = i0; j <= nt; j++) {
          scan(TO[j]); if (SCOMMENT) break
          if (skipn) { skipn = 0; if (SV != "/dev/null") stdin = 1 }
          else if (TM[j] ~ ("^" RED) && TM[j] ~ /^0?</) {
            if (TM[j] ~ ("^" RED "$")) skipn = 1
            else { rt = TO[j]; sub("^" RED, "", rt); scan(rt); if (SV != "/dev/null") stdin = 1; scan(TO[j]) }
          }
          txt = txt " " SV
          if (!(isgh && var_field(prev))) ftxt = ftxt " " SV
          prev = SV
          if (SDYN && tolower(SV) ~ /query/) qdyn = 1
        }
        lt = tolower(txt)
        if (lt ~ /graphql/) {
          if (dynw) { emit_other("graphql", "", "", "", "cmdword", gpos); return 1 }
          if (lt ~ /mergepullrequest|enablepullrequestautomerge/) { emit_other("graphql", "", "", "", "mutation", gpos); return 1 }
          if (ftxt ~ /(=|[ \t])@/ || lt ~ /--input/) { emit_other("graphql", "", "", "", "file", gpos); return 1 }
          if (stdin) { emit_other("graphql", "", "", "", "stdin", gpos); return 1 }
          if (qdyn) { emit_other("graphql", "", "", "", "dyn", gpos); return 1 }
        }
        # Returns how many records it emitted, so a caller probing a variable
        # command word can tell "reached an API route" from "nothing here".
        t = txt; found = 0
        while (match(t, /repos\/[A-Za-z0-9._-]+\/[A-Za-z0-9._-]+\/pulls\/[0-9]+\/merge/)) {
          p = substr(t, RSTART, RLENGTH); split(p, pp, "/")
          emit_other("api", pp[2] "/" pp[3], pp[5], (dynw ? "cmdword" : ""), "", gpos); found++
          t = substr(t, 1, RSTART - 1) " " substr(t, RSTART + RLENGTH)
        }
        if (t ~ /pulls\/[^ \t]*\/merge/) { emit_other("api", "", "", (dynw ? "cmdword" : "apipath"), "", gpos); found++ }
        return found
      }
      # --- merge-chain.sh (git-plugin:git-merge-hazards) --------------------
      # The script merges every PR in its --prs list with `gh pr merge` calls
      # this hook never sees, so a command that RUNS it is treated as one merge
      # per listed PR, checked before the script starts. Its argument parser is
      # mirrored exactly: separate-word --repo/--prs/--review-ts/--method/
      # --timeout/--fetch-dir/--rerun-refused/--advisory-check, a bare
      # --include-bot-deps or --no-update-branch,
      # -h/--help exits, anything else is a usage error.
      #
      # is_chain(t): word t names the script — its last path component, quotes
      # and backslashes dropped, compared case-insensitively (macOS file
      # systems are, so `Merge-Chain.sh` runs the same file).
      function is_chain(t,   w) { scan(t); w = SV; gsub(QCH, "", w); sub(/.*\//, "", w); return (tolower(w) == "merge-chain.sh") }
      # tokenize_into: tokenize() into XM/XO, leaving TM/TO/TP intact.
      function tokenize_into(mm, oo,   n, i, s, c, nt) {
        n = length(mm); nt = 0; i = 1
        while (i <= n) {
          c = substr(mm, i, 1)
          if (c == " " || c == "\t" || c == "\n") { i++; continue }
          s = i; i = word_end(mm, i, n)
          nt++; XM[nt] = substr(mm, s, i - s); XO[nt] = substr(oo, s, i - s)
        }
        return nt
      }
      # split_words(t): the shell words of t up to its first unquoted command
      # separator, raw (quotes kept) in CAO/CAM[1..CN]. CSTOP is what ended
      # it: a separator, "quote" for an unterminated quote, or "" at the end.
      function split_words(t,   n, i, c, q, w, inw) {
        CN = 0; CSTOP = ""; n = length(t); i = 1; q = 0; w = ""; inw = 0
        while (i <= n) {
          c = substr(t, i, 1)
          if (q == 1) { w = w c; if (c == SQ) q = 0; i++; continue }
          if (q == 2) {
            if (c == "\\") { w = w c substr(t, i + 1, 1); i += 2; continue }
            w = w c; if (c == DQ) q = 0; i++; continue
          }
          if (c == "\\") { w = w c substr(t, i + 1, 1); inw = 1; i += 2; continue }
          if (c == SQ || c == DQ) { q = (c == SQ ? 1 : 2); w = w c; inw = 1; i++; continue }
          if (c == " " || c == "\t") { if (inw) { CN++; CAO[CN] = w; CAM[CN] = w; w = ""; inw = 0 } i++; continue }
          if ((index(";|()\n", c) && !(c == "|" && w ~ />$/)) || c == BT || (c == "&" && w !~ /[<>]$/ && substr(t, i + 1, 1) != ">")) { CSTOP = c; break }
          w = w c; inw = 1; i++
        }
        if (inw) { CN++; CAO[CN] = w; CAM[CN] = w }
        if (q) CSTOP = "quote"
      }
      # runner_prefix(mm, oo): the statement is `[wrappers] bash|sh|… [opts]`
      # with no -c — so a quoted word right after it is the SCRIPT path, and
      # the words after its closing quote are the script arguments.
      function runner_prefix(mm, oo,   nt, k, r, sv, prev) {
        nt = tokenize_into(mm, oo); r = 0
        for (k = 1; k <= nt; k++) { scan(XO[k]); sv = SV; gsub(QCH, "", sv); sub(/.*\//, "", sv); if (sv in shcmd && sv != "eval" && sv != "nix-shell") r = k }
        if (!r) return 0
        prev = ""
        for (k = r + 1; k <= nt; k++) {
          scan(XO[k])
          if (SV ~ /^-[A-Za-z]*c/) return 0
          if (SV !~ /^[-+]/ && prev !~ /^([-+][oO]|--rcfile|--init-file)$/) return 0
          prev = SV
        }
        return 1
      }
      # has_prs(i0, nt): a word after token i0 is --prs, or names the script.
      function has_prs(i0, nt,   j) {
        for (j = i0 + 1; j <= nt; j++) { if (is_chain(TO[j])) return 1; scan(TO[j]); if (SV ~ /--prs/) return 1 }
        return 0
      }
      # is_cleanup(t): the word t names cleanup-merged.sh, which takes the same
      # --prs list as merge-chain.sh and merges nothing (issue #4281). Matched by
      # file name only: a copy or a wrapper under another name may merge. An
      # unquoted variable in the path could split into another script, so only
      # $HOME, which home_word resolves, may stand there unquoted.
      function is_cleanup(t) { scan(home_word(t)); return (!SUDYN && !SGLOB && SV ~ /(^|\/)cleanup-merged[.]sh$/) }
      # chain_parse(): read CAO/CAM[1..CN] as the script does. Returns 1 with
      # CREPO and CPR[1..CNP] set, or 0 with CERR (help = no merge at all).
      function chain_parse(   k, f, prs, np, e, P, hr, hp) {
        CREPO = ""; CNP = 0; CERR = ""; CDET = ""; hr = 0; hp = 0; prs = ""
        for (k = 1; k <= CN; k++) {
          if (CAM[k] ~ ("^" RED)) { if (CAM[k] ~ ("^" RED "$")) k++; continue }
          scan(CAO[k]); if (SCOMMENT) break
          if (SUDYN || SGLOB) { CERR = "split"; CDET = CAO[k]; return 0 }
          if (SV ~ QCH) { CERR = "quote"; CDET = CAO[k]; return 0 }
          if (SDYN) { CERR = "unknown"; CDET = CAO[k]; return 0 }
          f = SV
          if (f == "-h" || f == "--help") { CERR = "help"; return 0 }
          if (f == "--include-bot-deps" || f == "--no-update-branch") continue
          if (!(f in CVAL)) { CERR = "unknown"; CDET = f; return 0 }
          k++
          if (k > CN || CAM[k] ~ ("^" RED)) { CERR = "novalue"; CDET = f; return 0 }
          scan(CAO[k])
          if (SCOMMENT) { CERR = "novalue"; CDET = f; return 0 }
          if (SUDYN || SGLOB) { CERR = "split"; CDET = CAO[k]; return 0 }
          if (SV ~ QCH) { CERR = "quote"; CDET = CAO[k]; return 0 }
          if (f == "--repo") { if (SDYN) { CERR = "dynrepo"; CDET = CAO[k]; return 0 } CREPO = SV; hr = 1 }
          else if (f == "--prs") { if (SDYN) { CERR = "dynprs"; CDET = CAO[k]; return 0 } prs = SV; hp = 1 }
        }
        if (!hr) { CERR = "norepo"; return 0 }
        if (CREPO !~ /^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/) { CERR = "badrepo"; CDET = CREPO; return 0 }
        if (!hp) { CERR = "noprs"; return 0 }
        gsub(/ /, "", prs); np = split(prs, P, ",")
        for (e = 1; e <= np; e++) {
          sub(/^#/, "", P[e]); if (P[e] == "") continue
          if (P[e] !~ /^[0-9]+$/) { CERR = "badprs"; CDET = P[e]; return 0 }
          CNP++; CPR[CNP] = P[e]
        }
        if (!CNP) { CERR = "noprs"; return 0 }
        return 1
      }
      # A merge-chain.sh invocation this hook cannot verify: one record whose
      # UNV field carries the reason and SEL the offending word.
      function emit_chain_fail(code, det, rep) {
        gsub(/[\n\036\037]/, " ", det); gsub(/[\n\036\037]/, " ", rep)
        printf "chain\037%s\037%s\037%s\037%s\037%s\n", det, rep, code, "", ""
      }
      # chain_stmt(ci, …): token ci of statement s names the script. Emit one
      # merge record per listed PR, or one chain record saying why not.
      function chain_stmt(ci, nt, s, a, b, off, wrapped, trunc, concat,   gpos, pq, pud, pdyn, pw, pre, script, pa, k, e, unv, prevc) {
        gpos = a + off + TP[ci] - 1
        pre = substr(buf, a, gpos - a)
        CN = 0; for (k = ci + 1; k <= nt; k++) { CN++; CAO[CN] = TO[k]; CAM[CN] = TM[k] }
        CSTOP = ""
        # `bash "<path>/merge-chain.sh" --repo …`: a shell invoker makes the
        # quoted path a statement of its own (see nest), and the arguments
        # of the script follow its closing quote.
        script = 0
        prevc = (a > 1) ? substr(buf, a - 1, 1) : ""
        if (ci == 1 && nt == 1 && s > 1 && (prevc == SQ || prevc == DQ) && b < n && substr(buf, b + 1, 1) == prevc) {
          pa = st[s - 1]
          if (runner_prefix(substr(m, pa, a - 1 - pa), substr(buf, pa, a - 1 - pa))) {
            script = 1; pre = substr(buf, pa, a - 1 - pa)
            split_words(substr(buf, b + 2))
          }
        }
        # The script path as the shell sees it: under a shell invoker the
        # quoted path is its own statement, so put its quotes back. A leading
        # `$HOME/` (#3533) and the two plugin variables (#3882) are resolved
        # to literal paths; any other variable or substitution left in the
        # path means the hook cannot tell which file runs.
        pw = script ? (prevc TO[ci] prevc) : TO[ci]
        scan(plugin_word(home_word(pw))); pq = (SV ~ QCH); pud = (SUDYN || SGLOB); pdyn = SDYN
        if (pq) { emit_chain_fail("quote", TO[ci], ""); return }
        if (!pud && pdyn) { emit_chain_fail("varpath", pw, ""); return }
        if (!script && pud) { emit_chain_fail("split", TO[ci], ""); return }
        if (!script && concat) { emit_chain_fail("concat", TO[ci], ""); return }
        if (CSTOP == "(" || CSTOP == BT || CSTOP == "quote") { emit_chain_fail("unparsable", "", ""); return }
        if (!chain_parse()) {
          if (CERR != "help") emit_chain_fail(CERR, CDET, CREPO)
          return
        }
        unv = (dequote(pre) ~ /(^|[ \t\/])(xargs|parallel)([ \t]|$)/) ? "stdinargs" : ""
        for (e = 1; e <= CNP; e++) emit_merge("merge", CPR[e], CREPO, unv, gpos, a, wrapped, trunc)
      }
      # collect_funcs(t): record in FUNCS every shell function t defines —
      # `name()`, `name ()`, `function name` (issue #3262). A call to one runs
      # whatever its body says, so this hook cannot see into it.
      function collect_funcs(t,   d) {
        while (match(t, /(^|[^A-Za-z0-9_.:+@%,\/-])[A-Za-z_][A-Za-z0-9_.:+@%,-]*[ \t]*\([ \t]*\)/)) {
          d = substr(t, RSTART, RLENGTH); t = substr(t, RSTART + RLENGTH)
          sub(/[ \t]*\([ \t]*\)$/, "", d)
          if (substr(d, 1, 1) !~ /[A-Za-z_]/) d = substr(d, 2)
          FUNCS[d] = 1
        }
        while (match(t, /(^|[^A-Za-z0-9_-])function[ \t]+[A-Za-z0-9_.:+@%,-]+/)) {
          d = substr(t, RSTART, RLENGTH); t = substr(t, RSTART + RLENGTH)
          sub(/^.*function[ \t]+/, "", d)
          FUNCS[d] = 1
        }
      }
      # merge_args(i, nt): a word after token i is a merge or a merge-chain.sh
      # PR list — `merge`, `--prs`, a pulls/N/merge route, a GraphQL call, or
      # the script name.
      function merge_args(i, nt,   j, v) {
        for (j = i + 1; j <= nt; j++) {
          scan(TO[j]); if (SCOMMENT) break
          v = tolower(SV); gsub(QCH, "", v)
          if (v == "merge" || v ~ /--prs|pulls\/[^ \t]*\/merge|graphql|merge-chain|mergepullrequest|automerge/) return 1
        }
        return 0
      }
      # seg_piped(p, e): the command around the `<<` at mask offset p (up to
      # offset e, the end of its line) is a stage of a pipeline. Its segment
      # runs from the `;`, `&&`, `||`, lone `&` or newline before p to the
      # next one after it, as in bash-safety.sh (#3363); a `|` or `|&` in it
      # is a pipe, `>|` and `>&`/`&>` are redirections. Quoted text is masked,
      # so a quoted `|` does not count.
      function seg_piped(p, e,   k, ch, pv, nx) {
        for (k = p - 1; k >= 1; k--) {
          ch = substr(m, k, 1); pv = (k > 1) ? substr(m, k - 1, 1) : ""; nx = substr(m, k + 1, 1)
          if (ch == "\n" || ch == ";") break
          if (ch == "|") { if (pv == "|" || nx == "|") break; if (pv == ">") continue; return 1 }
          if (ch == "&") { if (pv == "&" || nx == "&") break; if (pv == ">" || pv == "<" || nx == ">") continue; if (pv == "|") return 1; break }
        }
        for (k = p + 2; k < e; k++) {
          ch = substr(m, k, 1); pv = substr(m, k - 1, 1); nx = substr(m, k + 1, 1)
          if (ch == "\n" || ch == ";") break
          if (ch == "|") { if (pv == "|" || nx == "|") break; if (pv == ">") continue; return 1 }
          if (ch == "&") { if (pv == "&" || nx == "&") break; if (pv == ">" || pv == "<" || nx == ">") continue; break }
        }
        return 0
      }
      # home_word(t): t with a leading unquoted `$HOME/` or `${HOME}/`
      # replaced by the HOME of the operator, which the caller passes in only when
      # it is absolute and holds no blank, glob or quote character, so the
      # expansion is one literal word (issue #3533, decision 1B: $HOME and ~
      # only). Nothing is expanded when the command assigns or reads into
      # HOME anywhere (HOMEDIRTY), so the value here is the one the shell uses.
      function home_word(t) {
        if (SAFEHOME == "" || HOMEDIRTY) return t
        if (substr(t, 1, 6) == "$HOME/") return SAFEHOME substr(t, 6)
        if (substr(t, 1, 8) == "${HOME}/") return SAFEHOME substr(t, 8)
        # The quoted form `"$HOME/…"` (issue #3882): same value, inside the quotes.
        if (substr(t, 1, 7) == DQ "$HOME/") return DQ SAFEHOME substr(t, 7)
        if (substr(t, 1, 9) == DQ "${HOME}/") return DQ SAFEHOME substr(t, 9)
        return t
      }
      # plugin_word(t): a double-quoted script path built from one of the two
      # variables Claude Code sets for plugin content, resolved to the
      # git-plugin merge-chain.sh in the plugin cache (issue #3882, option 2). Only the
      # exact place of the script resolves: `$CLAUDE_SKILL_DIR` (or
      # `${CLAUDE_SKILL_DIR}`) followed by /scripts/merge-chain.sh, and
      # `$CLAUDE_PLUGIN_ROOT` followed by
      # /skills/git-merge-hazards/scripts/merge-chain.sh. Anything else —
      # another variable, a default form, a different suffix, `..`, or a
      # command that names either variable other than as a read, bare
      # mentions included (PLUGDIRTY, fails closed) — is
      # returned unchanged, so its `$` keeps it unverifiable.
      function plugin_word(t,   r) {
        if (PLUGDIRTY) return t
        r = DQ "~/.claude/plugins/cache/<marketplace>/git-plugin/<version>/skills/git-merge-hazards/scripts/merge-chain.sh" DQ
        if (t == DQ "$CLAUDE_SKILL_DIR/scripts/merge-chain.sh" DQ || t == DQ "${CLAUDE_SKILL_DIR}/scripts/merge-chain.sh" DQ) return r
        if (t == DQ "$CLAUDE_PLUGIN_ROOT/skills/git-merge-hazards/scripts/merge-chain.sh" DQ || t == DQ "${CLAUDE_PLUGIN_ROOT}/skills/git-merge-hazards/scripts/merge-chain.sh" DQ) return r
        return t
      }
      # eat(re): drop a match of re from the front of LEFT, keeping it in GOT.
      function eat(re) {
        if (!match(LEFT, "^(" re ")") || RLENGTH < 1) return 0
        GOT = substr(LEFT, 1, RLENGTH); LEFT = substr(LEFT, RLENGTH + 1); return 1
      }
      # word_over(): LEFT continues with something that ends a shell word. Not a
      # backtick, which may open a substitution that continues the word.
      function word_over() { return (LEFT == "" || index(" \t\n;&|)<>", substr(LEFT, 1, 1))) }
      # script_file(a, off, t1): the piped shell statement starting at buf[a],
      # whose shell word t1 is at buf[a + off], takes its script from a file, so
      # the pipe is only data for that script (issue #4233). An ALLOW-list:
      # every character from the start of the statement to its end must match a
      # form named here, and quiet_context must hold for the rest of the
      # command. Anything else returns 0 and stays a shell reading a pipe.
      function script_file(a, off, t1, inner,   looped, w, bl, plain, var, redir, redir2, opt, arg, sp, at, op, name) {
        w = base(t1)
        if (t1 !~ /^((\/usr(\/local)?|\/opt\/homebrew)?\/bin\/)?(bash|sh|dash|zsh)$/) return 0
        bl = "[ \t]+(\\\\\n[ \t]*)*"
        plain = "[A-Za-z0-9_./@+-]*"
        var = "\\$([A-Za-z][A-Za-z0-9_]*|[{][A-Za-z][A-Za-z0-9_]*[}])"
        redir = "[12]?>>?[ \t]*[A-Za-z0-9_./]" plain "|[12]?>&[12]"
        # `&>` only after the operand: a POSIX sh ends the command at its `&`.
        redir2 = redir "|&>>?[ \t]*[A-Za-z0-9_./]" plain
        opt = "--|--?(norc|noprofile)|--(posix|login)|-[aefhlnuvx]+|-[aefhlnuvx]*o[ \t]+(pipefail|errexit|nounset|xtrace|verbose|noglob|allexport|posix)"
        arg = "([A-Za-z0-9_./@+:,=%~-]|" SQ "[^" SQ "]*" SQ "|" var "|" DQ "([^" DQ "\\\\$" BT "]|" var "|\\$@)*" DQ ")+"
        # In front of the shell: keywords, wrappers, their options and values.
        if (substr(buf, a, off) !~ ("^[ \t]*(([A-Za-z0-9_./:@%+=,-]+|[{!]|" DQ "([A-Za-z0-9_./:@%+=,-]|" var ")*" DQ ")[ \t]+)*$")) return 0
        # `script -qec bash /dev/null`, `runuser -s /bin/bash root`: the shell
        # is the value of an option, and what follows is not its script.
        if (substr(buf, a, off) ~ /(^|[ \t])(-[A-Za-z]*c|--command|--run|-s|--shell)[ \t]/) return 0
        LEFT = substr(buf, a + off + length(t1)); GOT = ""
        while (1) {
          if (!eat(bl)) return 0
          if (eat(redir) || (GOT != "--" && eat(opt))) { if (!word_over()) return 0; continue }
          break
        }
        # The operand: a literal path, bare or in one pair of quotes, or
        # `"$NAME/literal"`. Whatever NAME holds, that is one word, and
        # `-s/x.sh` is an option error in bash and dash (zsh is not trusted
        # with it). A last component that names a file descriptor is the pipe.
        at = n - length(LEFT)
        LEFT = home_word(LEFT)
        # Inside a loop or group a path may hold variables after its first
        # character (`"tests/$t"`, `./test-$f.sh`).
        looped = (inner && eat("[A-Za-z0-9_./]" plain var "([A-Za-z0-9_./@+-]|" var ")*"))
        if (!looped && !eat("(~/)?[A-Za-z0-9_./]" plain) && !eat(SQ "[A-Za-z0-9_./][A-Za-z0-9_./@+ -]*" SQ) \
            && !eat(DQ "[A-Za-z0-9_./][A-Za-z0-9_./@+ -]*" DQ) \
            && !(w != "zsh" && eat(DQ var "/[A-Za-z0-9_./@+ -]+" DQ)) \
            && !(inner && (looped = ((w != "zsh" && eat(DQ var DQ) && loop_var(GOT)) \
                 || eat(DQ "([A-Za-z0-9_./]" plain "|" var "/)([A-Za-z0-9_./@+ -]|" var ")*" DQ))))) return 0
        if (!word_over()) return 0
        op = tolower(dequote(GOT)); name = op; sub(/.*\//, "", name)
        if (name in shcmd) return 0
        if (looped) return loop_quiet(OUTERPRE buf)
        if (name !~ /[a-z]/ || name == "stdin") return 0
        if (!quiet_context(OUTERPRE substr(buf, 1, at) " " LEFT, op, name, inner)) return 0
        while (1) {
          sp = eat(bl)
          if (LEFT == "" || (sp && LEFT ~ /^#/) || (index("\n;&|)", substr(LEFT, 1, 1)) && LEFT !~ /^&>/)) return 1
          if (!eat(redir2) && !(sp && eat(arg))) return 0
          if (!word_over()) return 0
        }
      }
      # loop_var(v): v is `"$f"` for an f that a `read` in this command fills, as
      # in `git ls-files | while read -r f; do bash "$f"; done`: one file name per
      # line, and `read` takes the pipe. Only for a shell inside a compound
      # command, never directly after the pipe.
      function loop_var(v) {
        gsub(/[^A-Za-z0-9_]/, "", v)
        return (buf ~ ("(^|[ \t;(\n])read[ \t]+(-r[ \t]+)?([A-Za-z_][A-Za-z0-9_]*[ \t]+)*" v "([ \t]+[A-Za-z_][A-Za-z0-9_]*)*[ \t]*[;\n]"))
      }
      function loop_quiet(t) {
        t = tolower(dequote(t))
        return (t !~ /stdin|\/dev\/[.\/]*(fd|[$])|\/proc\/|bash_env|bash_func|shellopts|(^|[^a-z0-9_-])(env|path)[+]?=|(^|[^a-z0-9_-])(alias|function|trap|enable|hash|ln|mkfifo)([^a-z0-9_-]|$)|[(][ \t\n]*[)]/)
      }
      # quiet_context(t, op, name): nothing in t, the command text around the
      # operand op, can make that file the pipe, or make the shell word mean
      # something else: no command that copies a stream to a file, links files
      # or redefines a command, no startup-file or prompt variable, no name of
      # an open descriptor, no command word or `>` target the shell expands,
      # and no other mention of the file name (`tee y.sh | bash y.sh`), except
      # as the script of another shell.
      function quiet_context(t, op, name, inner,   k) {
        if (index(t, "$" SQ)) return 0
        # Inside a loop the text after a substitution, which this scan does not
        # see, runs before its next iteration.
        if (OUTERPRE ~ /(^|[^A-Za-z0-9_-])do([^A-Za-z0-9_-]|$)/) return 0
        gsub(/\\\n/, "", t); t = tolower(dequote(t))
        # In a loop, `bash x.sh "$n" | tee -a log`: a literal target is judged by
        # the file-name test below.
        if (inner && t !~ /tee[ \t]+(-a[ \t]+)?[^a-z0-9_.\/-]/) gsub(/[|][ \t]*tee[ \t]/, "| cat ", t)
        if (t ~ /(^|[^a-z0-9_-])(tee|dd|sponge|ln|link|mkfifo|mknod|mount|alias|function|hash|enable|trap|eval|source|coproc|zmodload)([^a-z0-9_-]|$)/) return 0
        if (t ~ /(^|[^a-z0-9_-])[.][ \t]|[(][ \t\n]*[)]|(aliases|functions|commands)([[]|[+]?=)/) return 0
        if (t ~ /(^|[^a-z0-9_-])(declare|typeset|local)[ \t]+[-+]/) return 0
        if (t ~ /bash_env|bash_func|shellopts|bashopts|zdotdir|ps4|prompt4|ld_preload|dyld_|(^|[^a-z0-9_-])(env|f?path)[+]?=/) return 0
        if (t ~ /\/dev\/[.\/]*fd|\/proc\/|(^|[^a-z0-9_])stdin([^a-z0-9_]|$)|(^|[^a-z0-9_-])cp[ \t]+-[a-z-]*[sl]/) return 0
        if (t ~ ("(^|[;&|(\n" BT "]|[{][ \t])[ \t]*[^ \t\n;&|()=" BT "]*[$" BT "]")) return 0
        while ((k = index(t, "sh " op)) > 0) t = substr(t, 1, k - 1) "sh" substr(t, k + 3 + length(op))
        if (index(t, name)) return 0
        gsub(/>[>|&]?[ \t]*[a-z0-9_.\/~-][a-z0-9_.\/@+-]*/, "\001", t)
        return (t !~ />/ && t !~ ("\001[^ \t\n;&|()<\001]"))
      }
      # has_c(i0, nt): the shell in TO[i0] is given -c before its first operand,
      # and no option holds -s (`bash -s -- -c` and dash `-sc` read the pipe).
      # A -c after the operand or in a comment is no option (issue #4243). The
      # long options bash also takes with one dash (`-norc`, `-rcfile x`) are
      # not a cluster that holds c. A -c script that is itself a shell
      # (`bash -c sh`) reads the same pipe, so it does not count either.
      function has_c(i0, nt,   k, v, need, c, opts, sw) {
        need = 0; c = 0; opts = 1
        for (k = i0 + 1; k <= nt; k++) {
          if (TM[k] ~ ("^" RED)) { if (TM[k] ~ ("^" RED "$")) k++; continue }
          scan(TO[k]); v = SV
          if (SCOMMENT) break
          if (need) { need--; continue }
          if (opts && v ~ /^--?(rcfile|init-file)$/) { need = 1; continue }
          if (opts && v ~ /^-(norc|restricted|noprofile|posix)$/) continue
          if (opts && (v == "-" || v == "--")) { opts = 0; continue }
          if (opts && v ~ /^[-+]/) {
            if (v !~ /^[-+][A-Za-z]/) continue
            if (v ~ /^-[A-Za-z]*c/) c = 1
            if (v ~ /^[-+][A-Za-z]*s/) return 0
            need = gsub(/[oO]/, "", v)
            continue
          }
          # An unquoted variable can expand to options, or to nothing.
          if (opts && !c && SUDYN) continue
          if (!c) return 0
          split(v, sw, /[ \t\n]+/); v = base(sw[1])
          return !((v in shcmd) || v == "source" || v == ".")
        }
        return c
      }
      # shell_at(nt, pre): the token that is the shell a piped statement runs,
      # or 0. pre is the text already stripped in front of TO[1]. Behind a
      # wrapper the command word follows options and their values
      # (`sudo -u ci bash`, `timeout -s KILL 5 bash`): a word after an option
      # may be its value, any other word is the command and ends the search.
      # A wrapper that takes operands of its own (POSWRAP) gets every word read.
      function shell_at(nt, pre,   k, w, popt, pos, last, dyn) {
        popt = (pre ~ /(^|[ \t])-[^ \t]*[ \t]+$/); pos = (pre ~ POSWRAP); last = ""
        for (k = 1; k <= nt; k++) {
          if (TM[k] ~ ("^" RED)) { if (TM[k] ~ ("^" RED "$")) k++; continue }
          scan(TO[k]); if (SCOMMENT) return 0
          w = SV; dyn = SDYN
          # `bash"$@"` runs bash when there are no arguments; $SHELL is a shell.
          if (SDYN) {
            if (w ~ /^\$(SHELL|BASH|0|[{](SHELL|BASH)(:?-[^}]*)?[}])$/) return k
            gsub(/\$([{][^}]*[}]|[A-Za-z_][A-Za-z0-9_]*|[0-9@*])/, "", w)
          }
          # `--shell bash`, `find -name bash`: a value, not the command.
          if ((base(w) in shcmd) && (!pos || last !~ /^--?(shell|i?name|i?path)$/)) return k
          last = SV
          if (!wrapped) return 0
          if (pos) continue
          if (dyn) { popt = 0; continue }                  # may be a value
          if ((" " base(SV) " ") ~ POSWRAP) { pos = 1; continue }
          if (SV ~ /^-/ || (base(SV) in WRAP)) { popt = (SV ~ /^-/); continue }
          if (SV ~ /^[0-9.]+[smhd]?$/ || SV ~ /^[A-Za-z_][A-Za-z0-9_]*[+]?=/) { popt = 0; continue }
          if (!popt) return 0
          popt = 0
        }
        return 0
      }
      # own_stdin(p): the simple command at buf offset p reads /dev/null, not
      # the pipe, or is `bash -n file`, which runs nothing. Its quoted words are
      # dropped first; one that holds a substitution or an escape gives 0.
      function own_stdin(p, direct,   t, c, hd) {
        t = substr(buf, p); gsub(/[12]?>&[12]/, "", t)
        while (match(t, "^[^\n;&|()<" SQ DQ "\\\\" BT "]*(" SQ "[^" SQ "]*" SQ "|" DQ "[^" DQ "\\\\" BT "]*" DQ ")")) {
          c = substr(t, 1, RLENGTH); if (index(c, "$(")) return 0
          t = substr(t, RLENGTH + 1); c = substr(c, 1, match(c, "[" SQ DQ "]") - 1) "Q"; hd = hd c
        }
        t = hd t
        if (match(t, "[\n;&|()" SQ DQ "\\\\" BT "]")) {
          if (substr(t, RSTART, 1) !~ /[\n;&|)]/) return 0
          t = substr(t, 1, RSTART - 1)
        }
        if (t ~ /(^|[ \t])#/) return 0
        c = t
        # zsh (MULTIOS) reads the file AND a pipe directly before the command.
        if (!direct && gsub(/</, "", c) == 1 && t ~ /[ \t]0?<[ \t]*\/dev\/null[ \t]*$/) return 1
        return (t ~ /^[ \t]*((do|then|else|if|while|until|!)[ \t]+)*(bash|sh|dash|zsh)[ \t]+-n[ \t]+[^-+ \t]/)
      }
      # eval_plain(t): eval reads no input, so inside a loop or group it is only
      # refused when what `read` or `cat` took can be the command: its text must
      # be one simple command that starts with a literal word that runs no other.
      function eval_plain(t,   qc, w) {
        sub(/^[ \t]+/, "", t); qc = substr(t, 1, 1)
        if (qc == DQ || qc == SQ) { t = substr(t, 2); if (!index(t, qc)) return 0; t = substr(t, 1, index(t, qc) - 1) }
        else sub(/[;&|)\n].*/, "", t)
        if (t ~ ("[;&|\n\\\\" BT "]")) return 0
        if (t ~ /^[ \t]*[A-Za-z_][A-Za-z0-9_]*=[^ \t]*[ \t]*$/) return 1
        if (!match(t, /^[ \t]*[A-Za-z0-9_.\/][A-Za-z0-9_.\/-]*([ \t]|$)/)) return 0
        w = substr(t, 1, RLENGTH); gsub(/[ \t]/, "", w); w = base(w)
        return !((w in WRAP) || (w in shcmd) || (w in RUNNER) || (w in strrun) || (w in API) || w ~ /^(do|then|else|elif|if|while|until|time|for|case)$/)
      }
      function ppush(kind, inh) { PD++; PK[PD] = kind; PI[PD] = inh; PS[PD] = curs; PC[PD] = curp; curs = 0; curp = 0; pend = 0 }
      function ppop(d) { curs = PS[d]; curp = PC[d]; PD = d - 1; pend = 0 }
      # cont_runs(s): more words follow a quote or a substitution inside
      # statement s, and one can be the command a wrapper runs
      # (`env "A=b" bash`). After a shell they are its arguments
      # (`sh -c "…" sh`).
      function cont_runs(s,   t, k, nw, W, ok) {
        t = dequote(substr(buf, st[s], st[s + 1] - 1 - st[s])); ok = 0
        nw = split(t, W, /[ \t\n]+/)
        # `GH_TOKEN=$(cat x) bash`: only assignments so far.
        if (t ~ /^([ \t]*[A-Za-z_][A-Za-z0-9_]*[+]?=[^ \t\n]*)+[ \t]*$/) return 1
        for (k = 1; k <= nw; k++) { if (base(W[k]) in shcmd) return 0; if (base(W[k]) in WRAP) ok = 1 }
        return ok
      }
      # mark_pipes(): PIPED[s] = the standard input of statement s is a pipe.
      # A pipe feeds the next command, across blank lines and comments, and
      # when that is a compound command (`(…)`, `{ …; }`, if/while/for/case),
      # every command inside it. A substitution, and the text a shell runs from
      # a quoted -c argument, share the input of the command they stand in
      # (issue #4243). PK/PI are the open constructs and what each passes on;
      # an unclosed one keeps passing it on, which can only refuse more.
      function mark_pipes(   s, a, b, c, p, t, w, d, cont, eff) {
        PD = 0; PI[0] = INPIPE; pend = 0; curs = 0; curp = 0
        for (s = 1; s <= ns; s++) {
          a = st[s]; b = st[s + 1] - 2; if (b > n) b = n
          c = (a > 1) ? substr(m, a - 1, 1) : ""; p = (a > 2) ? substr(m, a - 2, 1) : ""
          cont = 0; PIPED[s] = 0
          eff = (curs ? curp : (pend || PI[PD]))
          # A heredoc body is a level of its own: a `}` in it closes nothing
          # outside, and only an unquoted one runs substitutions.
          if (sthd[s] && !(sthd[s - 1] && PD > 0)) { ppush("h", sthd[s] == 1 && eff); eff = PI[PD] }
          else if (!sthd[s] && s > 1 && sthd[s - 1]) {
            for (d = PD; d > 0 && PK[d] != "h"; d--) ;
            if (d) ppop(d)
            eff = PI[PD]
          }
          FED[s] = eff
          if (stq[s] == 1) {
            # xargs gives its children /dev/null, not the pipe.
            if (curs && dequote(substr(buf, st[curs], a - st[curs])) ~ /(^|[ \t\/])xargs[ \t]/) eff = 0
            ppush("q", eff)
          } else if (stq[s] == 2) {
            for (d = PD; d > 0 && PK[d] != "q" && PK[d] != "h"; d--) ;
            if (d && PK[d] == "q") ppop(d)
            cont = 1
          } else if (c == "(") ppush("(", eff)
          else if (c == ")") {
            if (PK[PD] == "case" && PD > 0) curs = 0          # `x)` in a case
            else {
              for (d = PD; d > 0 && PK[d] != "(" && PK[d] != "q" && PK[d] != "h"; d--) ;
              if (d && PK[d] == "(") { ppop(d); cont = 1 } else curs = 0
            }
          } else if (c == BT) {
            for (d = PD; d > 0 && PK[d] != BT && PK[d] != "q" && PK[d] != "h"; d--) ;
            if (d && PK[d] == BT) { ppop(d); cont = 1 } else ppush(BT, eff)
          } else if (c == "|") { pend = (p != "|"); curs = 0 }
          else if (c == "&") { pend = (p == "|"); curs = 0 }
          else if (c == ";") { pend = 0; curs = 0 }
          else curs = 0
          if (b < a) continue
          t = substr(m, a, b - a + 1); sub(/^[ \t\n]+/, "", t)
          if (t == "" || substr(t, 1, 1) == "#") continue
          # `f() {`, `for ((…)) {`: a body opens. `case x in (x)`: a command follows.
          if (cont && c == ")" && t ~ /^[{]([ \t\n]|$)/) { cont = 0; pend = PI[PD + 1] }
          else if (cont && c == ")" && PD > 0 && PK[PD] == "case") { cont = 0; curs = 0 }
          if (cont) { if (curs && curp) PIPED[s] = cont_runs(curs); continue }
          eff = (pend || PI[PD]) ? 1 : 0
          PIPED[s] = eff; FED[s] = eff; pend = 0
          while (t != "") {
            w = t; sub(/[ \t\n].*$/, "", w)
            if (w ~ /^(if|while|until|for|select|case|[{])$/) {
              ppush((w == "case" ? "case" : "k"), eff)
              if (w ~ /^(for|select|case)$/) break
            } else if (w ~ /^(fi|done|esac|[}])$/) {
              for (d = PD; d > 0 && PK[d] != "k" && PK[d] != "case"; d--) if (PK[d] ~ /^[qh(]$/) { d = 0; break }
              if (d > 0) ppop(d)
              break
            } else if (w !~ /^(then|do|else|elif|time|!)$/) break
            t = substr(t, length(w) + 1); sub(/^[ \t\n]+/, "", t)
          }
          curs = s; curp = eff
        }
      }
      BEGIN {
        SQ = sprintf("%c", 39); DQ = "\""; BT = sprintf("%c", 96)
        SAFEHOME = ENVIRON["SAFEHOME"]
        QCH = "[" DQ SQ "\\\\]"
        split("--repo --prs --review-ts --method --timeout --fetch-dir --rerun-refused --advisory-check", cv, " ")
        for (k in cv) CVAL[cv[k]] = 1
        split("bash sh zsh ksh dash source .", rn, " ")
        for (k in rn) RUNNER[rn[k]] = 1
        RED = "([0-9]*(<<<|<<-?|>>|>[|]|>|<|<>|>&|<&)|&>>|&>)"
        split("--body --body-file --subject --author-email --match-head-commit --repo", lv, " ")
        for (k in lv) LVAL[lv[k]] = 1
        split("command builtin exec nohup env stdbuf nice ionice setsid caffeinate sudo doas timeout xargs find parallel watch script flock chronic uv uvx npx bunx coproc unbuffer chrt taskset systemd-run firejail strace ltrace valgrind mise direnv ssh arch noglob nocorrect screen time setpriv prlimit unshare nsenter setarch chroot runuser dbus-run-session", wl, " ")
        for (k in wl) WRAP[wl[k]] = 1
        split("gh curl wget http https xh hurl", al, " ")
        for (k in al) API[al[k]] = 1
        # Anything before the merge that can move it to another repository or
        # change which repository gh resolves for the directory.
        DIRW = "(^|[^A-Za-z0-9_-])(cd|pushd|popd|chdir|source|eval|alias|set-default|remote|config|worktree|clone|init|direnv|ssh)([^A-Za-z0-9_-]|$)"
        GITENV = "GIT_(DIR|WORK_TREE|CEILING_DIRECTORIES|DISCOVERY_ACROSS_FILESYSTEM|CONFIG|COMMON_DIR|NAMESPACE)"
        GHFUNC = "(^|[^A-Za-z0-9_-])gh[ \t]*[(][ \t]*[)]|function[ \t]+gh([^A-Za-z0-9_-]|$)"
        SRCDOT = "(^|[;&|({\n])[ \t]*[.][ \t]"
        CHDIRFLAG = "(^|[ \t])(-C|--chdir|-D|--cd|--wd|--workdir|--directory|--cwd|-execdir)"
        GHHOSTW = "GH_HOST|GH_ENTERPRISE_TOKEN|GH_CONFIG_DIR|XDG_CONFIG_HOME|(^|[^A-Za-z0-9_])HOME="
        DYNEXPORT = "(^|[^A-Za-z0-9_-])(export|declare|typeset|readonly|local|set|env)[ \t][^;&|\n]*[$`]"
        OUTERPRE = ENVIRON["OUTERPRE"]; OUTERBG = (ENVIRON["OUTERBG"] == "1")
        SHREAD = (ENVIRON["SHREAD"] == "1"); SHSPLIT = 0; CMTREAD = (ENVIRON["CMTREAD"] == "1"); INPIPE = (ENVIRON["INPIPE"] == "1")
        # Wrappers with operands of their own before the command they run.
        POSWRAP = "(^|[ \t/])(ssh|flock|script|uv|mise|direnv|systemd-run|chrt|taskset|firejail|npx|bunx|parallel|screen|find|watch|setarch|chroot|unshare|nsenter|prlimit)[ \t]"
      }
      { buf = (NR > 1 ? buf "\n" $0 : $0) }
      END {
        SQ = sprintf("%c", 39); DQ = "\""; BT = sprintf("%c", 96)
        # HOME named other than as a `$HOME`/`${HOME}` read (`HOME=…`,
        # `export HOME`, `for HOME in`, `read HOME`, `${HOME:-…}`) turns off
        # the $HOME expansion in home_word.
        hd_t = OUTERPRE buf; gsub(/\$\{HOME\}|\$HOME/, "", hd_t)
        HOMEDIRTY = (hd_t ~ /(^|[^A-Za-z0-9_])HOME([^A-Za-z0-9_]|$)/)
        # The same for the two plugin variables plugin_word resolves (#3882).
        pd_t = OUTERPRE buf; gsub(/\$\{CLAUDE_(SKILL_DIR|PLUGIN_ROOT)\}|\$CLAUDE_(SKILL_DIR|PLUGIN_ROOT)/, "", pd_t)
        PLUGDIRTY = (pd_t ~ /(^|[^A-Za-z0-9_])CLAUDE_(SKILL_DIR|PLUGIN_ROOT)([^A-Za-z0-9_]|$)/)
        split("eval bash sh zsh ksh dash nix-shell", sl, " "); for (k in sl) shcmd[sl[k]] = 1
        # Commands that run a STRING argument as a command line, so a quoted
        # argument of theirs is command text exactly like `bash -c "…"`:
        # `watch "gh pr merge …"`, `env -S "…"`, `ssh host "…"`, `su -c "…"`.
        split("watch script flock su runuser ssh tmux screen sg env", rl, " "); for (k in rl) strrun[rl[k]] = 1

        asg_re    = "^[A-Za-z_][A-Za-z0-9_]*[+]?=[^ \t]*"
        # bash `time -p` (POSIX output format): the option belongs to the
        # keyword, so `time -p gh pr merge …` still runs gh (issue #3262).
        kw_re     = "^(do|then|else|elif|if|while|until|time([ \t]+-p)?|!|[{])"
        kww_re    = "^(do|then|else|elif|if|while|until|time|!|[{])$"
        # A redirection is not a command word and not a PR selector: bash strips
        # it from the argv gh receives, so `gh pr merge 2>/dev/null 2231` really
        # merges 2231 and `xargs -n1 gh pr merge < prs.txt` really merges.
        red_body  = RED
        red_re    = "^" red_body
        # Wrappers that RUN another command, so the merge is theirs to execute.
        # arch (macOS `arch -arm64 …`), noglob/nocorrect (zsh precommand
        # modifiers) and screen (`screen -dm …`) were missing (issue #3262).
        # `time` is a keyword here (kw_re); /usr/bin/time is caught by the
        # WRAP lookup on the path-stripped command word.
        wnames    = "command|builtin|exec|nohup|env|stdbuf|nice|ionice|setsid|caffeinate|sudo|doas|timeout|xargs|find|parallel|watch|script|flock|chronic|uv|uvx|npx|bunx|coproc|unbuffer|chrt|taskset|systemd-run|firejail|strace|ltrace|valgrind|mise|direnv|ssh|arch|noglob|nocorrect|screen"
        wrap_re   = "^(" wnames ")"
        wrapw_re  = "^(" wnames ")$"
        warg_re   = "^(-[^ \t]*|[0-9]+[smhd]?)"

        n = length(buf); m = ""; q = 0; nomask = 0; hsub = 0; hbt = 0; nsub = 0; capend = 0
        in_hd = 0; hd_delim = ""; hd_strip = 0; hd_nomask = 0; hd_unq = 0; curline = ""; pn = 0
        ns = 1; st[1] = 1; cw = ""; cw_done = 0; nest = 0; wrapm = 0; ptime = 0
        i = 1
        while (i <= n) {
          c = substr(buf, i, 1)
          # stplain: this statement starts outside any quote and heredoc body.
          if (st[ns] == i && !in_hd && q == 0) stplain[ns] = 1
          # sthd: it starts in a heredoc body (2 when the delimiter is quoted).
          if (st[ns] == i && in_hd) sthd[ns] = (hd_unq ? 1 : 2)
          if (in_hd) {                                   # inside a heredoc body
            if (c == "\n") {
              t = curline; if (hd_strip) sub(/^\t+/, "", t)
              m = m "\n"; curline = ""
              if (hd_nomask || hsub || hbt) { st[++ns] = i + 1; cw = ""; cw_done = 0; wrapm = 0 }
              if (t == hd_delim) {
                # The line after the delimiter is a command of its own, not
                # more of the statement the body started (issue #3355).
                if (st[ns] != i + 1) { st[++ns] = i + 1; cw = ""; cw_done = 0; wrapm = 0 }
                hsub = 0; hbt = 0
                if (pn > 0) { hd_delim = hdq[1]; hd_strip = hds[1]; hd_nomask = (hdn[1] || hdp[1]); hd_unq = hdu[1]
                              for (k = 1; k < pn; k++) { hdq[k] = hdq[k+1]; hds[k] = hds[k+1]; hdn[k] = hdn[k+1]; hdu[k] = hdu[k+1]; hdp[k] = hdp[k+1] }
                              pn-- }
                else { in_hd = 0; hd_nomask = 0 }
              }
              i++; continue
            }
            mc = (hd_nomask ? c : "X")
            # A body a shell runs is command text, so its operators separate
            # statements exactly as at the top level: `bash <<EOF` + `true &&
            # gh pr merge 5` merges (issue #3533; only newlines split it).
            if (hd_nomask && (index(";&|()", c) || c == BT) && !in_redir(i)) {
              m = m c; curline = curline c; st[++ns] = i + 1; cw = ""; cw_done = 0; wrapm = 0
              i++; continue
            }
            # An UNQUOTED heredoc (<<EOF, not <<"EOF") still runs $(…) and `…`
            # in its body — markdown code spans included — so those regions
            # are command text, not prose: `cat <<EOF` + `gh pr merge 5` merges.
            if (!hd_nomask && hd_unq) {
              if (c == "\\" && substr(buf, i + 1, 1) != "\n") {
                m = m "XX"; curline = curline c substr(buf, i + 1, 1); i += 2; continue
              }
              if (hbt) { mc = c; if (c == BT) { hbt = 0; st[++ns] = i + 1 } else if (index(";&|()", c)) st[++ns] = i + 1 }
              else if (hsub > 0) {
                mc = c; if (c == "(") hsub++; else if (c == ")") hsub--
                if (index(";&|()", c)) st[++ns] = i + 1
              }
              else if (c == BT) { hbt = 1; mc = c; st[++ns] = i + 1 }
              else if (c == "$" && substr(buf, i + 1, 1) == "(") {
                # The `$(` ends the prose before it (so that prose is all
                # mask, issue #3355) and starts the command of the substitution.
                st[++ns] = i + 1
                hsub = 1; m = m "$("; curline = curline "$("; i += 2; st[++ns] = i; continue
              }
            }
            m = m mc; curline = curline c
            i++; continue
          }
          if (q != 1 && c == "\\") {                     # escape / line continuation
            nx = substr(buf, i + 1, 1)
            if (nx == "\n") m = m "  "
            else if (q == 0) { m = m "\\" nx; if (!cw_done) cw = cw nx }
            else m = m "\\" (nomask ? nx : "X")
            i += 2; continue
          }
          if (q != 0) {                                  # inside a quoted value
            # `"$(gh pr merge 5)"` and `"`gh pr merge 5`"` RUN: a command
            # substitution inside double quotes is command text. The quoted
            # value stays one masked word of its own statement (so
            # `--body "$(cat …)" -R x` still reads the -R), and the
            # substitution text is handed back to the caller, which runs this
            # same scan over it as a command of its own (see SUB below).
            if (q == 2 && !nomask && i > capend && ((c == "$" && substr(buf, i + 1, 1) == "(") || c == BT)) capture_sub(i)
            if ((q == 1 && c == SQ) || (q == 2 && c == DQ)) {
              q = 0; m = m c; cwq = 0
              if (nomask) { st[++ns] = i + 1; stq[ns] = 2; nomask = 0 }
            } else if (nomask && (c == ";" || c == "&" || c == "|" || c == "(" || c == ")" || c == BT || c == "\n") && !in_redir(i)) {
              # Nested command TEXT, so its operators separate statements too:
              # `bash -c "echo hi; gh pr merge 5"` is two commands, not one.
              m = m c; st[++ns] = i + 1; cw = ""; cw_done = 0; wrapm = 0
            } else { m = m (nomask ? c : "X"); if (cwq) cw = cw c }
            i++; continue
          }
          # CMTREAD: an unquoted `#` at the start of a word hides the rest of its
          # line, so a quote in it opens nothing (an apostrophe in a comment, issue #4243).
          if (CMTREAD && c == "#" && (i == 1 || index(" \t\n;&|()", substr(buf, i - 1, 1)))) {
            m = m c; i++
            while (i <= n && substr(buf, i, 1) != "\n") { m = m "X"; i++ }
            continue
          }
          if (c == SQ || c == DQ) {
            q = (c == SQ ? 1 : 2); m = m c; nomask = nest
            if (nomask) { st[++ns] = i + 1; stq[ns] = 1 }
            # A quoted command word is still that command: `"bash" -c "…"`.
            cwq = !cw_done
            i++; continue
          }
          # `` ` `` splits like `(` does — legacy command substitution starts a
          # new command, so `X=`gh pr merge 5`` is a merge, not an assignment.
          if ((c == ";" || c == "&" || c == "|" || c == "(" || c == ")" || c == BT || c == "\n") && !in_redir(i)) {
            m = m c; st[++ns] = i + 1; cw = ""; cw_done = 0; nest = 0; wrapm = 0; ptime = 0
            if (c == "\n" && pn > 0) {                   # queued heredoc starts here
              # hdp: the command that owns the `<<` is part of a pipeline, so
              # its output may reach a shell (`| bash`, `| xargs sh -c {}`)
              # and the body is scanned as command text — the "no pipe"
              # condition of bash-safety.sh (#3363), issue #3533.
              for (k = 1; k <= pn; k++) hdp[k] = seg_piped(hpos[k], i)
              hd_delim = hdq[1]; hd_strip = hds[1]; hd_nomask = (hdn[1] || hdp[1]); hd_unq = hdu[1]
              for (k = 1; k < pn; k++) { hdq[k] = hdq[k+1]; hds[k] = hds[k+1]; hdn[k] = hdn[k+1]; hdu[k] = hdu[k+1]; hdp[k] = hdp[k+1] }
              pn--; in_hd = 1; curline = ""
            }
            i++; continue
          }
          if (c == " " || c == "\t") {
            m = m c
            # Work out the EFFECTIVE command word of this statement, so nest
            # (does a shell interpret the quoted string / heredoc body?)
            # survives an assignment, a keyword, or a wrapper in front of it.
            if (!cw_done && cw != "") {
              cwb = cw; sub(/.*\//, "", cwb)                   # /bin/bash → bash
              if (cw ~ /^[A-Za-z_][A-Za-z0-9_]*=/) cw = ""    # leading assignment
              else if (cwb in shcmd) { cw_done = 1; nest = 1 }
              else if (cwb in strrun) { cw_done = 1; nest = 1 }
              else if (ptime && cw == "-p") { cw = ""; ptime = 0 }  # `time -p`
              else if (cw ~ kww_re) { ptime = (cw == "time"); cw = "" }  # shell keyword
              else if (cwb ~ wrapw_re) { cw = ""; wrapm = 1 }  # `sudo`, `env`, …
              else if (wrapm) cw = ""                         # args of a wrapper
              else cw_done = 1
            }
            i++; continue
          }
          # A `<<<` herestring is a plain redirection: consume all three
          # characters here. Scanning on char by char re-detected `<<` at the
          # SECOND `<`, queued a phantom heredoc delimited by the herestring
          # word, and masked every following line as its body — so
          # `gh pr merge 5 <<< x` + newline + `gh pr merge 6 -R other/repo`
          # never checked the second merge (PR #3054 review).
          if (substr(buf, i, 3) == "<<<") {
            m = m "<<<"; if (!cw_done) cw = cw "<<<"
            i += 3; continue
          }
          if (c == "<" && substr(buf, i + 1, 1) == "<") {
            j = i + 2; strip = 0
            if (substr(buf, j, 1) == "-") { strip = 1; j++ }
            while (substr(buf, j, 1) == " " || substr(buf, j, 1) == "\t") j++
            # The delimiter is the WHOLE word after `<<`, read as the shell
            # reads it: quotes and backslashes removed, and any of them makes
            # the body literal (a single-quoted EOF, `<<"EOF"`, `<<\EOF`,
            # `<<E"OF"`).
            # Reading only a leading [A-Za-z0-9_] run, or only a leading
            # quoted part, took `E` for `E"OF"` and `EOF` for `EOF-X`, so the
            # real terminator never matched and every later line — a merge
            # included — was masked as body (issue #3533).
            delim = ""; dqt = 0; dq = 0
            while (j <= n) {
              ch = substr(buf, j, 1)
              if (dq == 1) { if (ch == SQ) dq = 0; else delim = delim ch; j++; continue }
              if (dq == 2) {
                if (ch == DQ) { dq = 0; j++; continue }
                if (ch == "\\" && index("$" BT DQ "\\", substr(buf, j + 1, 1))) { delim = delim substr(buf, j + 1, 1); j += 2; continue }
                delim = delim ch; j++; continue
              }
              if (ch == SQ) { dq = 1; dqt = 1; j++; continue }
              if (ch == DQ) { dq = 2; dqt = 1; j++; continue }
              if (ch == "\\") { dqt = 1; if (substr(buf, j + 1, 1) != "\n") delim = delim substr(buf, j + 1, 1); j += 2; continue }
              if (ch == " " || ch == "\t" || ch == "\n" || index(";&|<>()", ch)) break
              delim = delim ch; j++
            }
            # An unterminated quote is not a delimiter the shell would accept.
            if (dq) delim = ""
            # hdn: is this body script text? `bash <<EOF … EOF` feeds a shell,
            # so its body is scanned exactly as `bash -c "…"` already is;
            # `cat <<EOF` / `gh pr create --body-file - <<EOF` feed prose.
            # hpos: where the `<<` is, for the pipeline test (seg_piped) made
            # once the line ends and the body starts.
            if (delim != "") { pn++; hdq[pn] = delim; hds[pn] = strip; hdn[pn] = nest
                               hdu[pn] = !dqt; hpos[pn] = i; hdp[pn] = 0
                               m = m substr(buf, i, j - i); i = j; continue }
          }
          m = m c
          if (!cw_done) cw = cw c
          i++
        }
        st[ns + 1] = n + 2

        # A lone `&` with anything after it runs a command ALONGSIDE the
        # merge (`gh pr merge 5 & git remote set-url origin …`), which can
        # change the repository gh resolves while it runs. `&&`, `|&`, `>&`,
        # `&>` and `<&` are not backgrounding; a trailing `&` races nothing.
        hasbg = 0
        for (k = 1; k <= n; k++) {
          if (substr(m, k, 1) != "&") continue
          pc = (k > 1) ? substr(m, k - 1, 1) : ""; nc = substr(m, k + 1, 1)
          if (pc == "&" || pc == ">" || pc == "<" || pc == "|" || nc == "&" || nc == ">") continue
          if (substr(m, k + 1) ~ /[^ \t\n]/) { hasbg = 1; break }
        }

        # Functions defined in this command, or in the enclosing text when this
        # is a command substitution handed back for a rescan.
        collect_funcs(m); collect_funcs(dequote(OUTERPRE))
        mark_pipes()

        for (s = 1; s <= ns; s++) {
          a = st[s]; b = st[s + 1] - 2
          if (b > n) b = n
          if (b < a) continue
          if (SHREAD && (!SHSPLIT || a <= SHSPLIT)) continue
          sm = substr(m, a, b - a + 1); so = substr(buf, a, b - a + 1)
          # A statement that is ALL mask is heredoc prose: the body of a
          # quoted heredoc, or the text of an unquoted one between the
          # $(…) and backtick spans that run. Its words are read back from
          # the original, so a body line such as `$GH api graphql` read as
          # a variable command word and was refused (issue #3355). Prose
          # cannot be a command; quoted values keep their quote characters
          # in the mask, so they never match here.
          if (sm ~ /^[X \t\n]*$/) continue
          off = 0; wrapped = 0
          while (1) {
            while (substr(sm, off + 1, 1) == " " || substr(sm, off + 1, 1) == "\t") off++
            rest = substr(sm, off + 1)
            if (match(rest, asg_re)) {
              nxt = substr(rest, RLENGTH + 1, 1)
              if (nxt == "" || nxt == " " || nxt == "\t") { off += RLENGTH; continue }
            }
            if (match(rest, kw_re)) {
              nxt = substr(rest, RLENGTH + 1, 1)
              if (nxt == "" || nxt == " " || nxt == "\t") { off += RLENGTH; continue }
            }
            if (match(rest, red_re)) {                   # leading redirection
              tok = rest; sub(/[ \t].*$/, "", tok); off += length(tok)
              if (tok ~ ("^" red_body "$")) {             # bare operator: skip its target
                while (substr(sm, off + 1, 1) == " " || substr(sm, off + 1, 1) == "\t") off++
                t2 = substr(sm, off + 1); sub(/[ \t].*$/, "", t2); off += length(t2)
              }
              continue
            }
            if (match(rest, wrap_re)) {
              nxt = substr(rest, RLENGTH + 1, 1)
              if (nxt == " " || nxt == "\t") { off += RLENGTH; wrapped = 1; continue }
            }
            if (wrapped && match(rest, warg_re)) {
              nxt = substr(rest, RLENGTH + 1, 1)
              if (nxt == "" || nxt == " " || nxt == "\t") { off += RLENGTH; continue }
            }
            break
          }
          cm = substr(sm, off + 1); co = substr(so, off + 1)
          nt = tokenize(cm, co)
          if (nt == 0) continue
          # A quoted, escaped or path-qualified wrapper is still a wrapper:
          # `"sudo" gh …`, `\env gh …`, `/usr/bin/env gh …`.
          scan(TO[1]); if (base(SV) in WRAP) wrapped = 1
          # Was this statement cut short mid-argument? A BARE backtick used as
          # a VALUE (gh pr merge 5 -R `cmd`), as opposed to one that WRAPS the
          # whole invocation (buf[a-1] == BT), or a `(` (an extglob such as
          # `-@(R)`, or `$(…)`) silently drops everything after it — including
          # a --repo/-R value or the selector — so gh pr view would resolve the
          # WRONG PR or repo and could come back trusted.
          trunc = 0; delimc = ""
          if (b < n) {
            delimc = substr(buf, b + 1, 1)
            prevc = (a > 1) ? substr(buf, a - 1, 1) : ""
            if ((delimc == BT && prevc != BT) || delimc == "(") trunc = 1
          }
          # Anchored at the command word, unless a wrapper has been seen: a
          # wrapper EXECUTES what follows it, behind arguments the stripper
          # cannot classify (`sudo -u ci gh pr merge 5`, `find … -exec gh …`),
          # so every word of the statement is a candidate. Words are cut on
          # the MASK, so a quoted phrase behind a wrapper
          # (`timeout 60 echo "gh pr merge 5"`) is one word, and still prose.
          # Every merge in the command is reported — not just the first — so
          # `gh pr merge 5 && gh pr merge 5 -R other/repo` checks both (#2889).
          # A shell reading its script from a pipe (`echo "…" | bash`) runs text
          # this hook only saw as a quoted argument of something else, unless
          # it plainly runs a script file (script_file, issue #4233).
          sepc = (a > 1) ? substr(m, a - 1, 1) : ""; sepp = (a > 2) ? substr(m, a - 2, 1) : ""
          piped = ((sepc == "|" && sepp != "|") || (sepc == "&" && sepp == "|"))
          si = PIPED[s] ? shell_at(nt, substr(so, 1, off)) : 0
          if (si && stplain[s] && own_stdin(a, piped)) si = 0
          if (si) {
            scan(TO[si]); w = base(SV)
            if (w == "eval" || w == "nix-shell") {
              hasc = 0
              for (i = si + 1; i <= nt; i++) { scan(TO[i]); if (SCOMMENT) break; if (SV ~ /^-[A-Za-z]*c|^--(run|command)$/) hasc = 1 }
              # `--run bash` starts a shell on the same input.
              if (w == "nix-shell") for (i = si + 1; i < nt; i++) { scan(TO[i]); if (SV ~ /^--(run|command)$/) { scan(TO[i + 1]); if (SDYN || (base(SV) in shcmd)) hasc = 0 } }
              if (w == "eval" && !piped && eval_plain(substr(buf, a + off + TP[si] + length(TO[si]) - 1))) hasc = 1
            } else hasc = has_c(si, nt)
            if (!hasc && !(stplain[s] && script_file(a, off + TP[si] - 1, TO[si], !piped))) { emit_merge("merge", "", "", "stdin", a + off, a, wrapped, trunc); continue }
          }
          # `source /dev/stdin` runs its standard input wherever that comes from.
          hasc = 0
          for (i = 1; i < nt && (i == 1 || wrapped); i++) {
            scan(TO[i]); if (SCOMMENT) break
            if (SV != "source" && SV != ".") continue
            scan(TO[i + 1]); if (SV == "--" && i + 2 <= nt) scan(TO[i + 2]); if (SV ~ /(^|\/)(stdin|fd\/+[0-9]+)$/) hasc = 1
          }
          if (hasc) { emit_merge("merge", "", "", "stdin", a + off, a, wrapped, trunc); continue }
          # Nested command text (`bash -c "…"`, `eval "…"`) whose closing quote
          # is followed by more words: the shell joins them (`eval "gh pr merge
          # 5 -R" "x/y"`), so the statement this hook sees is incomplete.
          concat = 0
          if (b < n && (delimc == SQ || delimc == DQ)) {
            rest = substr(m, b + 2); sub("[;&|()\n" BT "].*", "", rest)
            if (rest ~ /[^ \t]/) concat = 1
          }
          # A shell whose script is a process substitution (`bash <(echo …)`,
          # `source <(…)`, `bash < <(…)`, zsh `=(…)`) runs text this hook only
          # saw as an argument of something else — unverifiable, like `| bash`
          # (issue #3262). The `(` ends this statement, so it ends in `<`/`=`.
          if (delimc == "(" && sm ~ /[<=][ \t]*$/) {
            hasc = 0; psh = 0
            for (i = 1; i <= nt; i++) {
              if (i > 1 && !wrapped && !psh) break
              scan(TO[i]); w = SV; gsub(QCH, "", w); w = base(w)
              if (!psh && (w in RUNNER)) psh = 1
              else if (psh && SV ~ /^-[A-Za-z]*c/) hasc = 1
            }
            if (psh && !hasc) { emit_merge("merge", "", "", "procsub", a + off, a, wrapped, 0); continue }
          }
          for (i = 1; i <= nt; i++) {
            if (i > 1 && !wrapped) break
            scan(TO[i]); fw = SV; gsub(QCH, "", fw)
            # A call to a function defined in this command (`f(){ "$@"; };
            # f gh pr merge 5 -R o/r`) runs what its body says, which may add
            # its own -R: the arguments alone cannot be checked (issue #3262).
            # zsh runs the trailing words of an anonymous function as its arguments:
            # `() { "$@"; } gh pr merge 5` leaves a statement starting `}`.
            if (((fw in FUNCS) || (i == 1 && TO[1] == "}")) && merge_args(i, nt)) {
              emit_merge("merge", "", "", "func", a + off + TP[i] - 1, a, wrapped, 0); break
            }
            # Unquoted `eval gh pr merge …`: eval joins its words, after one
            # level of quote removal, and runs them as a command line — so
            # that text is nested command text, exactly like `eval "…"`, and
            # is handed back for a scan of its own (issue #3262).
            if (base(fw) == "eval") {
              epos = a + off + TP[i] - 1
              split_words(substr(buf, epos + length(TO[i])))
              if (CSTOP == "quote") { CN = 0; for (j = i + 1; j <= nt; j++) { CN++; CAO[CN] = TO[j] } }
              etxt = ""
              for (j = 1; j <= CN; j++) {
                scan(CAO[j]); if (SCOMMENT) break
                if (j == 1 && SV == "--") continue             # `eval -- …`
                etxt = etxt (etxt != "" ? " " : "") SV
              }
              if (etxt ~ /[^ \t]/) { nsub++; subs[nsub] = s; subt[nsub] = etxt; subp[nsub] = substr(buf, 1, epos - 1) }
            }
            # merge-chain.sh run directly, or as the script of a shell
            # (`bash <path>/merge-chain.sh …`, `source …`).
            ci = 0
            if (is_chain(TO[i])) ci = i
            else {
              scan(TO[i]); w = SV; gsub(QCH, "", w); w = base(w)
              if (w in RUNNER) {
                for (j = i + 1; j <= nt; j++) { scan(TO[j]); if (SCOMMENT) break; if (is_chain(TO[j])) { ci = j; break } }
                # `bash "$P" --prs …` / `bash ./m?rge-chain.sh --prs …`: the
                # script is not known, and it is given a PR list.
                # cleanup-merged.sh takes such a list and merges nothing.
                for (k = i + 1; k < nt && TO[k] ~ /^-[eux]+$/; k++) ;
                if (!ci && has_prs(i, nt) && !(k <= nt && is_cleanup(TO[k]))) {
                  for (j = i + 1; j <= nt; j++) { scan(TO[j]); if (SDYN || SGLOB) { emit_chain_fail(j == k ? "cmdword" : "argword", TO[j], ""); ci = -1; break } }
                }
              }
            }
            if (ci > 0) { chain_stmt(ci, nt, s, a, b, off, wrapped, trunc, concat); break }
            if (ci < 0) break
            scan(TO[i]); w = base(SV); wdyn = SDYN
            gpos = a + off + TP[i] - 1
            # A command word that is a variable or a glob, given a PR list (or
            # the name of the script as an argument), may be merge-chain.sh — unless
            # it is a wrapper argument and the script itself comes later.
            if (wdyn || SGLOB) {
              lc = 0; for (j = i + 1; j <= nt; j++) if (is_chain(TO[j])) lc = 1
              cmdprs = (lc ? !wrapped : has_prs(i, nt))
              # `bash "$P" --repo … --prs …`: the args follow the quoted word.
              if (!cmdprs && i == 1 && nt == 1 && s > 1 && b < n) {
                prevc = (a > 1) ? substr(buf, a - 1, 1) : ""
                if ((prevc == SQ || prevc == DQ) && substr(buf, b + 1, 1) == prevc \
                    && runner_prefix(substr(m, st[s - 1], a - 1 - st[s - 1]), substr(buf, st[s - 1], a - 1 - st[s - 1]))) {
                  split_words(substr(buf, b + 2))
                  if (!is_cleanup(prevc TO[i] prevc)) for (j = 1; j <= CN; j++) { scan(CAO[j]); if (SV ~ /--prs/) cmdprs = 1 }
                }
                scan(TO[i])
              }
              if (cmdprs) { emit_chain_fail("cmdword", TO[i], ""); break }
              scan(TO[i])
            }
            if (w == "gh" || wdyn) {
              if (ghparse(i, nt)) {
                if (w != "gh" && UNV == "") UNV = "cmdword"
                if (concat && UNV == "") UNV = "quote"
                # xargs/parallel append arguments read at run time.
                if (wrapped && UNV == "" && dequote(substr(buf, a, gpos - a)) ~ /(^|[ \t\/])(xargs|parallel)([ \t]|$)/) UNV = "stdinargs"
                emit_merge("merge", SEL, REP, UNV, gpos, a, wrapped, trunc)
                break
              }
              # A variable command word (`$GH api …`, `$CURL -X PUT …`) can be
              # gh, curl or anything else, so any merge route or GraphQL call
              # behind it is unverifiable — it used to emit nothing at all.
              # It may also be an argument of a wrapper (`sudo -u "$U" gh pr merge
              # …`), so keep reading past it unless it reached an API route.
              if (wdyn) { if (api_scan(i, nt, gpos, 1, piped, 0)) break; continue }
              if (SUB1 == "api") { api_scan(i, nt, gpos, 0, piped, 1); break }
            } else if (w in API) { api_scan(i, nt, gpos, 0, piped, 0); break }
          }
        }
        if (hasbg) print "BG\0371"
        for (k = 1; k <= nsub; k++) {
          t = subt[k]; gsub(/\n/, "\036", t); u = subp[k]; gsub(/\n/, "\036", u)
          printf "SUB\037%s\037%s\037%s\n", (FED[subs[k]] ? 1 : 0), u, t
        }
      }'
}

    # \036/\037 are the record separators below; a command carrying them could
    # forge a record, and no real command needs them.
    case "$COMMAND" in
      *$'\036'*|*$'\037'*)
        deny "Refusing this command: it contains ASCII control characters (\\036/\\037) that this hook uses internally, so it cannot be checked for a PR merge. Remove them and retry." ;;
    esac

    # A command made only of read-only commands and functions wrapping them
    # (`g(){ git show origin/main:$1; }; g x/merge-chain.sh | head`) merges
    # nothing, whatever its arguments are (issue #4243). The WHOLE command must
    # match, so nothing in it can redefine a function or a command: the only
    # command words are the readers and the names of functions defined at the
    # start, and there is no assignment, substitution, escape or glob.
    RO_B=$'[ \t]+'; RO_NL=$'[ \t]*[;\n][ \t\n]*'; RO_N='[A-Za-z_][A-Za-z0-9_]*'
    RO_W="([A-Za-z0-9_./:@%+,-][A-Za-z0-9_./:@%+=,-]*|\\\$[1-9@]|\"[A-Za-z0-9_./:@%+=, -]*(\\\$[1-9@])?[A-Za-z0-9_./:@%+=, -]*\"|'[A-Za-z0-9_./:@%+=, |*^-]*')+"
    RO_A="(${RO_B}(${RO_W}|2>&1|2>/dev/null))*"
    RO_C="(git${RO_B}(show|diff|log|cat-file|blame)|cat|head|tail|grep|wc|ls)"
    RO_DEF="${RO_N}[ ]?\\(\\)[ ]?[{][[:space:]]+${RO_C}${RO_A}${RO_NL}[}]${RO_NL}"
    RO_RE="^[[:space:]]*(${RO_DEF})+((${RO_C}|${RO_N})${RO_A}[[:space:]]*(&&|[|][|]?|;|\$|"$'\n'"[[:space:]]*)[[:space:]]*)+\$"
    if [ "${#COMMAND}" -le 2000 ] && [[ "$COMMAND" =~ $RO_RE ]] && ro_names "$COMMAND"; then exit 0; fi

    # Scan the command, then every command substitution found inside double
    # quotes (`echo "$(gh pr merge 5)"` merges) with the text before it as
    # context. The scan failing — awk missing a feature, a syntax error —
    # must DENY: an empty result would otherwise read as "no merge here".
    CMT_RE='(^|[[:space:];&|()])#[^'$'\n'']*[]['"'"'"`\;&|(){}<>$]'
    SCAN_TEXT=("$COMMAND"); SCAN_PRE=(""); SCAN_PIPE=(0); ANY_BG=""; SCAN_N=0
    while [ "${#SCAN_TEXT[@]}" -gt 0 ]; do
      SCAN_N=$((SCAN_N + 1))
      [ "$SCAN_N" -gt 64 ] && deny "Refusing this command: it nests more command substitutions than this hook will follow, so it cannot be checked for a PR merge. Split it into simpler commands."
      S_TEXT="${SCAN_TEXT[0]}"; S_PRE="${SCAN_PRE[0]}"; INPIPE="${SCAN_PIPE[0]}"
      SCAN_TEXT=("${SCAN_TEXT[@]:1}"); SCAN_PRE=("${SCAN_PRE[@]:1}"); SCAN_PIPE=("${SCAN_PIPE[@]:1}")
      if ! S_OUT=$(detect_scan "$S_TEXT" "$S_PRE" "$ANY_BG"); then
        deny "Refusing this command: the merge guard's command scanner failed, so this hook cannot tell whether it merges a PR. 'Cannot verify' is not 'safe'. Run the merge as a plain command, or ask the user."
      fi
      case "$S_TEXT" in
        *'&>'*)
          if ! S_SH=$(detect_scan "$S_TEXT" "$S_PRE" "$ANY_BG" 1); then
            deny "Refusing this command: the merge guard's command scanner failed, so this hook cannot tell whether it merges a PR. 'Cannot verify' is not 'safe'. Run the merge as a plain command, or ask the user."
          fi
          # A line both readings gave (a substitution, a nested text) counts once.
          S_OUT=$(awk '!seen[$0]++' <<<"${S_OUT}"$'\n'"${S_SH}") ;;
      esac
      # Read once more with comments dropped, and keep what either reading
      # found: a quote in a comment hides the lines after it from the first
      # reading, and zsh can read `(#i)` as a glob flag, not a comment.
      if [[ "$S_TEXT" =~ $CMT_RE ]]; then
        if ! S_SH=$(detect_scan "$S_TEXT" "$S_PRE" "$ANY_BG" "" 1); then
          deny "Refusing this command: the merge guard's command scanner failed, so this hook cannot tell whether it merges a PR. 'Cannot verify' is not 'safe'. Run the merge as a plain command, or ask the user."
        fi
        S_OUT=$(awk '!seen[$0]++' <<<"${S_OUT}"$'\n'"${S_SH}")
      fi
      while IFS= read -r S_LINE; do
        case "$S_LINE" in
          '') ;;
          BG$'\037'1) ANY_BG=1 ;;
          SUB$'\037'*)
            S_REST="${S_LINE#SUB$'\037'}"
            SCAN_PIPE+=("${S_REST%%$'\037'*}"); S_REST="${S_REST#*$'\037'}"
            S_SUBPRE="${S_REST%%$'\037'*}"; S_SUBTEXT="${S_REST#*$'\037'}"
            SCAN_TEXT+=("${S_SUBTEXT//$'\036'/$'\n'}")
            SCAN_PRE+=("${S_PRE}${S_SUBPRE//$'\036'/$'\n'}") ;;
          *) DETECT+="${S_LINE}"$'\n' ;;
        esac
      done <<<"$S_OUT"
    done

    # No statement in the command actually merges → not our business. This is
    # the fix for #2307: a mention is not an invocation.
    [ -z "$DETECT" ] && exit 0
    ;;
  *)
    exit 0
    ;;
esac

# One record per merge, \037-separated: KIND SEL REPO UNV FLAGS EXTRA.
#   KIND   merge (gh pr merge, or one PR of a merge-chain.sh --prs list) |
#          api (REST pulls/N/merge) | graphql | chain (a merge-chain.sh
#          invocation whose list cannot be read; UNV is the reason, SEL the
#          offending word)
#   UNV    why the arguments cannot be verified: dyn (a shell variable or
#          command substitution), glob (an unquoted glob/brace/extglob),
#          quote (a literal quote or backslash left after one level of
#          quoting — nested shell text), cmdword (the command word is a
#          variable — for a pr merge or a REST route alike), apipath (a REST
#          route that is not plain literal)
#   EXTRA  graphql only: mutation | file | stdin | dyn | cmdword
#   FLAGS  ,trunc ,dirchg ,branchchg ,ghrepo ,ghhost ,bg — see check_record
#
# A plain read loop, not mapfile: macOS /bin/bash is 3.2, which has no mapfile,
# and the hook dying there with exit 127 is a non-blocking error on clients
# without `onFailure: "block"` — the merge would run unchecked (PR #3054
# review) — and on 2.1.295+ would block every merge-looking command. Keep this file bash-3.2 clean: no
# mapfile/readarray, declare -A, ${v,,}/${v^^}, |&, &>>, negative indices, and
# no bare "${arr[@]}" of a possibly-empty array under set -u.
RECORDS=()
while IFS= read -r R_LINE; do
  if [ -n "$R_LINE" ]; then RECORDS+=("$R_LINE"); fi
done <<<"$DETECT"
ORIG_DIR=$(pwd)

# Leading `cd <dir> &&` (issue #2872). An agent in a multi-repo workspace
# writes `cd /path/to/other-repo && gh pr merge 5`, because the Bash tool's cwd
# resets between calls. Resolving that PR in the session cwd checks the wrong
# repository. Honour the cd ONLY in the one shape whose target is certain; every
# other shape that changes directory before a merge with no --repo/-R is DENIED
# as unverifiable (issue #2889 — it used to fall back to the session cwd, which
# checked the wrong repository and could ALLOW):
#   - the command holds exactly ONE merge;
#   - the cd is the FIRST statement and the merge is the SECOND, joined by `&&`
#     (so the merge runs only if the cd succeeded) — `;`, `||`, newlines,
#     wrappers, prefixes and `pushd` are all excluded;
#   - its single operand is a plain literal word: absolute, `./…`, `../…`, `.`,
#     `..`, `~` or `~/…` — no quotes, `$`, backticks, globs, braces or options.
#     A bare relative name is excluded because CDPATH (possibly set only in the
#     agent shell's rc) is searched before the cwd for it;
#   - no --repo/-R (that already names the repository);
#   - the rest of the command holds nothing that could be a repo flag in a
#     spelling a parser could miss. It is an ALLOW-list: every character after
#     the `&&` must be a letter, digit, blank or one of `._/:=@%+,-&;` — so no
#     quote, backslash, `$`, backtick, brace, glob, extglob or newline — and no
#     word may start `-` and contain `R` or `-repo` (`-Rx`, `-R=x`, `-sRx`);
#   - nothing runs before or alongside gh: no redirection (`gh pr merge 5 >
#     .git/HEAD` truncates the cd target's gitdir before gh runs, so git
#     discovery walks up to an enclosing repo) and no lone `&`. `;` and `&&`
#     after the merge run only once gh has finished, so they stay;
#   - the rest of the command mentions no other cd/pushd/popd, no GH_REPO, and
#     no second merge;
#   - output-only suffixes at the very end are dropped before those checks
#     (issue #4137): redirections to /dev/null, `2>&1`, then at most one pipe
#     into tail/head/cat with a literal numeric option. They run no other
#     command that could move gh, and /dev/null is no gitdir. Each redirection
#     needs a blank before it, so the 5 of `merge 5>/dev/null` stays an fd;
#   - the directory exists, and resolves to the same place logically and
#     physically (`own/link/..` would differ under `cd -P`).
CD_DIR=""
CD_WHY=""
# first_bad_word <text> <regex every word must match> — the first that does not.
first_bad_word() {
  local w words
  IFS=$' \t\n' read -r -d '' -a words <<<"$1" || true
  for w in ${words[@]+"${words[@]}"}; do
    [[ "$w" =~ $2 ]] || { printf '%s' "${w:0:60}"; return; }
  done
}
# cd_rest_problem <text after the &&> <literal-word regex> — why that text is
# not plain literal. An accepted redirection is not the cause unless nothing
# else is: then it stands too early.
cd_rest_problem() {
  local rest="$1 " word early=""
  local re='^(.*[ '$'\t'';])(2>&1|[12]?>[ '$'\t'']*/dev/null|&>[ '$'\t'']*/dev/null)([ '$'\t'$'\n'';&|].*)$'
  while [[ "$rest" =~ $re ]]; do
    early="${BASH_REMATCH[2]}"
    rest="${BASH_REMATCH[1]}${BASH_REMATCH[3]}"
  done
  word=$(first_bad_word "$rest" "$2")
  case "$word" in
    '') if [ -n "$early" ]; then
          printf "'%s' is accepted only at the end of the command" "$early"
        else
          printf "'a newline' after the && is not a plain literal word"
        fi ;;
    '|') rest="${rest#*|}"
         printf "the pipe into '%s' is not one plain tail, head or cat" "$(first_bad_word "$rest" '^$')" ;;
    *) printf "'%s' after the && is not a plain literal word" "$word" ;;
  esac
}
# cd_shape_problem: name the part of $COMMAND that keeps a leading cd from
# being followed when the text is not `cd <literal dir> && gh pr merge …`.
cd_shape_problem() {
  local rest word
  [[ "$COMMAND" =~ ^[[:space:]]*cd[[:blank:]]+(.*)$ ]] || return 0
  rest="${BASH_REMATCH[1]}"
  word="${rest%%[[:space:]&;|]*}"
  rest="${rest#"$word"}"
  rest="${rest#"${rest%%[![:blank:]]*}"}"
  if ! [[ "$word" =~ ^(/|\./|\.\./|~/|\.$|\.\.$|~$)[A-Za-z0-9._/@,:%=+-]*$ ]]; then
    printf "the cd operand '%s' is not a plain unquoted absolute, ./, ../ or ~/ path" "${word:0:60}"
  elif [ "${rest#&&}" = "$rest" ]; then
    printf "'%s' follows the cd operand where only && is accepted" "$(first_bad_word "$rest" '^$')"
  else
    rest="${rest#&&}"
    if [[ "$rest" =~ ^[[:blank:]]*$'\n' ]]; then printf 'a newline follows the &&'; return; fi
    rest="${rest#"${rest%%[![:space:]]*}"}"
    rest="${rest%%[&;|]*}"
    rest="${rest%"${rest##*[![:space:]]}"}"
    if [[ "$rest" =~ ^(.+[[:blank:]])gh[[:blank:]]+pr[[:blank:]]+merge([[:blank:]]|$) ]]; then
      word="${BASH_REMATCH[1]}"
      printf "'%s' stands before gh pr merge" "$(first_bad_word "$word" '^$')"
    elif ! [[ "$rest" =~ ^gh[[:blank:]]+pr[[:blank:]]+merge([[:blank:]]|$) ]]; then
      printf "'%s' runs between the cd and the merge" "${rest:0:60}"
    fi
  fi
}
if [ "$TOOL_NAME" = "Bash" ] && [ "${#RECORDS[@]}" -eq 1 ]; then
  IFS=$'\037' read -r R_KIND _ R_REPO R_UNV R_FLAGS _ <<<"${RECORDS[0]}"
  if [ "$R_KIND" = "merge" ] && [ -z "$R_REPO" ] && [ -z "$R_UNV" ] && [[ "$R_FLAGS" != *trunc* ]]; then
    CD_RE='^[[:space:]]*cd[[:blank:]]+(/[A-Za-z0-9._/@,:%=+-]*|\.\.?(/[A-Za-z0-9._/@,:%=+-]*)?|~(/[A-Za-z0-9._/@,:%=+-]*)?)[[:blank:]]*&&[[:blank:]]*gh[[:blank:]]+pr[[:blank:]]+merge([[:blank:]]|$)'
    if [[ "$COMMAND" =~ $CD_RE ]]; then
      CD_WORD="${BASH_REMATCH[1]}"
      CD_REST="${COMMAND#*&&}"
      # Space and tab, not [[:blank:]]: in a UTF-8 locale that class also takes
      # Unicode spaces, which no shell splits words on.
      CD_B=$' \t'
      CD_PIPE_RE="^(.*[^|])\\|[$CD_B]*(cat|(tail|head)([$CD_B]+(-[0-9]+|-[nc][$CD_B]*[+-]?[0-9]+))?)[$CD_B]*\$"
      CD_REDIR_RE="^(.*[$CD_B])(2>&1|[12]?>[$CD_B]*/dev/null|&>[$CD_B]*/dev/null)[$CD_B]*\$"
      CD_VIEW_RE="^(.*[^&;])(&&|;)[$CD_B]*gh[$CD_B]+pr[$CD_B]+(view|checks)([$CD_B]+([A-Za-z0-9._/:=@%+,-]|'[^'"$'\n'"]*'|\"[^\"\$\`\\"$'\n'"]*\")+)*[$CD_B]*\$"
      # A trailing read-only `gh pr view` / `gh pr checks` runs once the merge has
      # finished, so its quoted arguments (`-q '.state'`) cannot redirect the
      # merge (issue #4243). Only quotes that expand nothing are taken, and the
      # text before it still has to be literal. Each view, and the merge, may
      # carry one output-only suffix.
      while :; do
        if [[ "$CD_REST" =~ $CD_PIPE_RE ]]; then CD_REST="${BASH_REMATCH[1]}"; fi
        while [[ "$CD_REST" =~ $CD_REDIR_RE ]]; do CD_REST="${BASH_REMATCH[1]}"; done
        if [[ "$CD_REST" =~ $CD_VIEW_RE ]]; then CD_REST="${BASH_REMATCH[1]}"; else break; fi
      done
      CD_AFTER_MERGE="${CD_REST#*merge}"
      CD_LITERAL_RE='^[A-Za-z0-9[:blank:]._/:=@%+,&;-]*$'
      CD_REPOFLAG_RE='(^|[^A-Za-z0-9._/:=@%+,-])-[^[:blank:]&;]*(R|-repo)'
      CD_BG_RE='(^|[^&])&([^&]|$)'
      CD_MOVE_RE='(^|[^A-Za-z0-9_])(cd|pushd|popd)([^A-Za-z0-9_]|$)|GH_REPO'
      CD_WHY=""
      if ! [[ "$CD_REST" =~ $CD_LITERAL_RE ]]; then
        CD_WHY=$(cd_rest_problem "$CD_REST" "$CD_LITERAL_RE")
      elif [[ "$CD_REST" =~ $CD_REPOFLAG_RE ]]; then
        CD_WHY="'${BASH_REMATCH[0]# }' may be a repository flag in an unusual spelling"
      elif [[ "$CD_REST" =~ $CD_BG_RE ]]; then
        CD_WHY="a lone '&' runs the merge in the background"
      elif [[ "$CD_REST" =~ $CD_MOVE_RE ]]; then
        CD_WHY="'${BASH_REMATCH[2]:-GH_REPO}' after the && can move the merge to another repository"
      elif grep -Eq 'gh[[:space:]]+pr[[:space:]]+merge|pulls/[^/[:space:]]+/merge' <<<"$CD_AFTER_MERGE"; then
        CD_WHY="there is a second merge"
      else
        CD_BASE="$HOOK_CWD"
        case "$CD_WORD" in
          /*) CD_BASE="/" ;;
          '~'*)
            # bash and zsh expand a leading `~` to $HOME; only an absolute
            # HOME is taken, so the result is absolute too.
            CD_BASE="/"
            case "${HOME:-}" in
              /*) CD_WORD="${HOME}${CD_WORD#\~}" ;;
              *)  CD_WORD="" ;;
            esac ;;
        esac
        if [ -n "$CD_WORD" ] && [ -n "$CD_BASE" ] && [ -d "$CD_BASE" ]; then
          CD_LOGICAL=$(cd "$CD_BASE" 2>/dev/null && CDPATH='' cd -- "$CD_WORD" 2>/dev/null && pwd -P) || CD_LOGICAL=""
          CD_PHYSICAL=$(cd -P "$CD_BASE" 2>/dev/null && CDPATH='' cd -P -- "$CD_WORD" 2>/dev/null && pwd -P) || CD_PHYSICAL=""
          if [ -n "$CD_LOGICAL" ] && [ "$CD_LOGICAL" = "$CD_PHYSICAL" ]; then
            CD_DIR="$CD_LOGICAL"
          fi
        fi
        [ -n "$CD_DIR" ] || CD_WHY="the directory '${CD_WORD:0:60}' does not exist, or a symlink makes it ambiguous"
      fi
    else
      CD_WHY=$(cd_shape_problem)
    fi
  fi
fi

NOT_PERMITTED="Merges of PRs authored by anyone other than the repo owner or a bot are not permitted from an agent."
ME=""
ME_ERR=""
ME_DONE=0

# Issue #3602. On an HTTP error, `gh api` skips --jq, prints the raw error body
# on STDOUT and exits 1. The hook once kept that body as the viewer's login, so
# with the REST rate limit exhausted the user's own PR was refused as "written
# by someone else", with the 403 text in the author and you fields. Every
# lookup now keeps its output only on exit 0, and a failed one is explained by
# this function instead of being compared as a login.
#
# lookup_failure_note <stdout of the failed gh call, may be empty>
# Sets LF_CAUSE (a clause naming why, or empty when nothing is known) and
# LF_REMEDY (what to do next). Asks `gh api rate_limit`, which does not count
# against the limit; if that fails too, the error body's message is used.
LF_CAUSE=""
LF_REMEDY=""
fmt_epoch() {
  date -u -d "@$1" '+%Y-%m-%d %H:%M:%S UTC' 2>/dev/null \
    || date -u -r "$1" '+%Y-%m-%d %H:%M:%S UTC' 2>/dev/null \
    || printf 'Unix time %s' "$1"
}
lookup_failure_note() {
  local body="$1" msg="" rl="" c_rem="" c_reset="" g_rem="" g_reset="" api="" reset=""
  LF_CAUSE=""
  LF_REMEDY=""
  msg=$(printf '%s' "$body" | jq -r '.message // empty' 2>/dev/null) || msg=""
  msg=${msg%%$'\n'*}
  msg=${msg:0:200}
  rl=$(gh api rate_limit --jq '[.resources.core.remaining, .resources.core.reset, .resources.graphql.remaining, .resources.graphql.reset] | @tsv' </dev/null 2>/dev/null) || rl=""
  if [ -n "$rl" ]; then
    IFS=$'\t' read -r c_rem c_reset g_rem g_reset <<<"$rl" || true
    if [ "$c_rem" = "0" ]; then api="REST"; reset="$c_reset"
    elif [ "$g_rem" = "0" ]; then api="GraphQL"; reset="$g_reset"
    fi
  fi
  case "$reset" in ''|*[!0-9]*) reset="" ;; esac
  if [ -n "$api" ]; then
    LF_CAUSE="the GitHub ${api} API rate limit is exhausted${reset:+ (it resets at $(fmt_epoch "$reset"))}, so gh returned an error instead of an answer"
    LF_REMEDY="This is not an authorship verdict: retry the same command after the reset."
  elif [ -n "$msg" ]; then
    LF_CAUSE="gh returned an error: ${msg}"
    case "$msg" in
      *[Rr]ate\ limit*) LF_REMEDY="This is not an authorship verdict: retry the same command after the limit resets (gh api rate_limit shows when)." ;;
    esac
  fi
  return 0
}

# ---------------------------------------------------------------------------
# check_record: deny (and exit) unless this one merge is provably of a PR by
# you or a bot. Returns only when it is.
# ---------------------------------------------------------------------------
check_record() {
  local kind="$1" unv="$4" flags="$5" extra="$6"
  PR_SELECTOR="$2"
  PR_REPO="$3"

  # Every gh lookup below must run in the directory the tool call targets, so
  # a `gh pr merge` with no --repo resolves the repo the agent is actually in.
  # A leading literal `cd <dir> &&` (CD_DIR, issue #2872) is where the merge
  # runs.
  local gh_dir="${HOOK_CWD:-$ORIG_DIR}"
  [ -n "$CD_DIR" ] && gh_dir="$CD_DIR"
  [ -d "$gh_dir" ] || gh_dir="$ORIG_DIR"
  cd "$gh_dir" || deny "Refusing to merge: cannot enter ${gh_dir} to look the PR up. 'Cannot verify' is not 'safe'."
  GH_DIR_SHOWN=$(pwd)

  WHAT="${PR_REPO:+$PR_REPO}${PR_SELECTOR:+#$PR_SELECTOR}"
  [ -z "$WHAT" ] && WHAT="the current branch's PR"
  local retry="Merge with literal values, one PR per command, naming the repository: gh pr merge <number> -R OWNER/REPO, or, where GraphQL is refused and gh pr merge cannot run (a Claude Code cloud session), gh api -X PUT repos/OWNER/REPO/pulls/<number>/merge -f sha=<head sha> -f merge_method=<squash|rebase> — each merge is checked individually."

  # A merge-chain.sh invocation whose PR list or repository this hook cannot
  # read. The script merges every PR in --prs, so not knowing the list is not
  # knowing what it merges.
  if [ "$kind" = "chain" ]; then
    local what_chain="merge-chain.sh merges every PR in its --prs list, so this hook checks each one's author before the script runs" detail="$2" why
    local retry_chain="Retry with the script path spelled literally — an absolute path, ~/…, \$HOME/…, \"\$HOME/…\" or, from the git-merge-hazards skill, \"\${CLAUDE_SKILL_DIR}/scripts/merge-chain.sh\" (the installed copy is ~/.claude/plugins/cache/<marketplace>/git-plugin/<version>/skills/git-merge-hazards/scripts/merge-chain.sh) — and literal values: bash <that path> --repo OWNER/REPO --prs 219,220 --review-ts <UTC timestamp>"
    case "$unv" in
      norepo)     why="it has no --repo OWNER/REPO argument" ;;
      badrepo)    why="its --repo value '${detail}' is not OWNER/REPO" ;;
      noprs)      why="it has no --prs list (or the list is empty)" ;;
      badprs)     why="its --prs list holds '${detail}', which is not a PR number" ;;
      dynprs)     why="its --prs value is a shell variable or command substitution (${detail}), so the PR numbers are not known until it runs" ;;
      dynrepo)    why="its --repo value is a shell variable or command substitution (${detail}), so the repository is not known until it runs" ;;
      split)      why="the word '${detail}' holds an unquoted variable, substitution, glob or brace, which the shell can expand into more arguments (another --prs or --repo)" ;;
      quote)      why="the word '${detail}' still holds a quote or backslash after one level of quoting, or its quoted text is joined with more words (nested shell text), so this hook cannot be sure how the inner shell splits it" ;;
      concat)     why="quoted text in the command is joined with more words: an argument after the unquoted script path is quoted under a shell invoker (bash, sh, zsh, source), for example --review-ts \"\$(date -u …)\" with its command substitution, or nested command text (bash -c '…', eval '…') is followed by more words, so this hook cannot be sure how the shell splits it"
                  retry_chain="Retry with the script path in double quotes, which keeps a quoted argument a single word: bash \"<path>\" --repo OWNER/REPO --prs 219,220 --review-ts \"\$(date -u +%Y-%m-%dT%H:%M:%SZ)\" — or pass every argument as an unquoted literal (--review-ts 2026-12-13T07:54:00Z), or run the script directly rather than as nested command text" ;;
      cmdword)    why="the script path '${detail}' is a shell variable, substitution or glob, so this hook cannot tell whether it is merge-chain.sh" ;;
      argword)    why="its argument '${detail}' is a shell variable, substitution or glob given next to a PR list, so this hook cannot tell whether the script hands it on as merge-chain.sh" ;;
      varpath)    why="the script path ${detail} is built from a shell variable or substitution, so this hook cannot tell which file runs; only \$HOME and the exact plugin paths \"\${CLAUDE_SKILL_DIR}/scripts/merge-chain.sh\" and \"\${CLAUDE_PLUGIN_ROOT}/skills/git-merge-hazards/scripts/merge-chain.sh\" are resolved" ;;
      novalue)    why="${detail} has no value" ;;
      unknown)    why="'${detail}' is not an argument this hook can read (it accepts only separate words: --repo OWNER/REPO --prs N,M --review-ts T [--method M] [--timeout S] [--fetch-dir P] [--rerun-refused N] [--advisory-check NAME] [--include-bot-deps] [--no-update-branch])" ;;
      *)          why="its arguments could not be parsed (a command substitution or unterminated quote cut them off)" ;;
    esac
    deny "Refusing to merge with merge-chain.sh: ${why}. ${what_chain}, and it cannot do that here. 'Cannot verify' is not 'safe'. ${NOT_PERMITTED} ${retry_chain}"
  fi

  # A bare backtick or `(` truncated the merge statement mid-argument (see the
  # structural pass). Deny BEFORE any `gh pr view` lookup: PR_SELECTOR/PR_REPO
  # may be a clean, resolvable value that is simply the WRONG one, so a lookup
  # could come back trusted while the real, substituted target is not.
  case "$flags" in *,trunc*)
    deny "Refusing to merge ${WHAT}: a backtick command substitution or a \`(\` pattern (\$(…), an extglob such as -@(R)) in the merge arguments cut off part of this merge command before this hook could read it, so this hook cannot tell whose PR it is (and cannot even be sure it would be checking the right PR or repo). ${NOT_PERMITTED} Resolve the command substitution to its literal value first, then merge with literal values one at a time — each will be checked individually." ;;
  esac

  if [ "$kind" = "graphql" ]; then
    case "$extra" in
      file) deny "Refusing this GraphQL call: its query is read from a file or stdin (-F query=@file, --input), which this hook cannot read, and a GraphQL query can merge a PR (mergePullRequest, enablePullRequestAutoMerge). ${NOT_PERMITTED} Inline the query (-f query='…') so it can be checked, or ask the user to run it." ;;
      stdin) deny "Refusing this GraphQL call: its standard input is a pipe, heredoc, herestring or file redirection, which this hook cannot read, and a GraphQL query fed from there can merge a PR (mergePullRequest, enablePullRequestAutoMerge). ${NOT_PERMITTED} Inline the query (-f query='…') with no stdin redirection so it can be checked, or ask the user to run it." ;;
      cmdword) deny "Refusing this GraphQL call: the command word is a shell variable or substitution, so this hook cannot tell what it runs or what it sends, and a GraphQL query can merge a PR. ${NOT_PERMITTED} Spell the command literally (gh api graphql -f query='…'), or ask the user to run it." ;;
      dyn)  deny "Refusing this GraphQL call: its query is a shell variable or command substitution, so this hook cannot see whether it merges a PR (mergePullRequest, enablePullRequestAutoMerge). ${NOT_PERMITTED} Inline the query literally (-f query='…'), or pass dynamic values as GraphQL variables: -f query='mutation(\$id:ID!){…}' -f id=\"\$ID\". Otherwise ask the user to run it." ;;
      *)    deny "Refusing this GraphQL merge (mergePullRequest / enablePullRequestAutoMerge): it names the PR by node id, so this hook cannot check whose PR it is. ${NOT_PERMITTED} Use gh pr merge <number> -R OWNER/REPO instead, which is checked." ;;
    esac
  fi

  case "$unv" in
    dyn)
      deny "Refusing to merge ${WHAT}: an argument of this merge is a shell variable or command substitution, so this hook cannot tell which PR or repository gh will receive, or whose PR it is. ${NOT_PERMITTED} Resolve shell variables to their literal values first (gh pr list --json number,author to find PR numbers; check which repo you mean if --repo/-R was a variable), then merge with literal values one at a time — each will be checked individually." ;;
    glob)
      deny "Refusing to merge ${WHAT}: an argument holds an unquoted glob, brace or extglob character (? * [ { } ^ ~ #), which the shell can expand into a different flag — a file named -R turns -? into -R — so this hook cannot tell which repository gh will merge in. ${NOT_PERMITTED} Quote the argument or spell it literally. ${retry}" ;;
    quote)
      deny "Refusing to merge ${WHAT}: an argument still holds a quote or backslash after one level of quoting (nested shell text such as bash -c \"… \\\"-R\\\" …\"), so this hook cannot be sure how the inner shell splits it into flags. ${NOT_PERMITTED} ${retry}" ;;
    stdin)
      deny "Refusing this command: a shell reads its script from a pipe or standard input (… | bash, source /dev/stdin), so this hook cannot see whether — or what — it merges. ${NOT_PERMITTED} If the pipe is only data for a script file, run it as … | bash path/to/script.sh with a literal path, in a command that names that file nowhere else and does not use tee, ln, eval, alias or a function. Otherwise run the merge as a plain command: ${retry}" ;;
    procsub)
      deny "Refusing this command: a shell reads its script from a process substitution (bash <(…), source <(…), bash < <(…), zsh =(…)), so this hook cannot see whether — or what — it merges, exactly as with … | bash. ${NOT_PERMITTED} Run the merge as a plain command: ${retry}" ;;
    func)
      deny "Refusing this command: it calls a shell function defined in this command with merge arguments (gh pr merge, a pulls/N/merge route, GraphQL, or a merge-chain.sh --prs list). The function body decides what actually runs — it can add its own -R/--repo or run something else — so this hook cannot tell which PR or repository is merged. ${NOT_PERMITTED} Call gh directly instead of through the function: ${retry}" ;;
    stdinargs)
      deny "Refusing to merge ${WHAT}: xargs/parallel add arguments read at run time, so this hook cannot tell which PR or repository gh will receive. ${NOT_PERMITTED} ${retry}" ;;
    dangling)
      deny "Refusing to merge ${WHAT}: the --repo/-R flag has no value inside the command text this hook can see (it is joined from outside a quoted string, as in eval \"… -R\" \"x\"), so this hook cannot tell which repository gh will merge in. ${NOT_PERMITTED} ${retry}" ;;
    cmdword)
      deny "Refusing to merge ${WHAT}: the command word is a shell variable or substitution (\$GH pr merge …, \$GH api …/pulls/N/merge), so this hook cannot tell what it runs or with which flags. ${NOT_PERMITTED} ${retry}" ;;
    apipath)
      deny "Refusing this REST merge: the owner, repository or PR number in its pulls/N/merge route is not a plain literal (a shell variable, or gh's {owner}/{repo} placeholders), so this hook cannot tell whose PR it is. ${NOT_PERMITTED} ${retry}" ;;
  esac

  case "$flags" in *,ghhost*)
    deny "Refusing to merge ${WHAT}: GH_HOST, GH_ENTERPRISE_TOKEN, GH_CONFIG_DIR, XDG_CONFIG_HOME or HOME is set for this command, which points gh at a different host or account than the one this hook checks. ${NOT_PERMITTED} Run the merge without overriding them." ;;
  esac

  # Without --repo/-R, gh resolves the repository from GH_REPO, else from the
  # git repository of the directory it runs in. Anything earlier in the command
  # that changes either makes the session directory the wrong place to look.
  if [ -z "$PR_REPO" ]; then
    case "$flags" in *,ghrepo*)
      deny "Refusing to merge ${WHAT}: GH_REPO is set in this command (inline, exported earlier, or through an environment entry whose name is a variable), and gh merges in that repository, not the one this hook would look the PR up in. ${NOT_PERMITTED} Name the repository with -R instead — gh obeys an explicit -R over GH_REPO, and this hook reads it: gh pr merge ${PR_SELECTOR:-<number>} -R OWNER/REPO" ;;
    esac
    if [ -z "$CD_DIR" ]; then
      case "$flags" in *,dirchg*)
        deny "Refusing to merge ${WHAT}: something before the merge can change which repository gh resolves — a cd/pushd/popd in a shape this hook does not follow (only a leading literal \`cd <dir> && gh pr merge …\` is), env -C, GIT_DIR/GIT_WORK_TREE, a git remote/config/worktree change, gh repo set-default, a gh function or alias, a sourced script, or a redirection into a .git path. No --repo/-R was given, so this hook would look the PR up in the repository of ${GH_DIR_SHOWN}, which may not be where gh merges. ${NOT_PERMITTED} The one cd shape this hook follows is the whole command \`cd <literal dir> && gh pr merge <number> [flags]\`: an absolute, ./, ../ or ~/ directory that exists, with no quotes, \$, options or globs, and after the && no quote, \$, backtick, # comment, background & or VAR= prefix, and no redirection or pipe except a trailing 2>&1, >/dev/null or | tail/head/cat (-N).${CD_WHY:+ Here ${CD_WHY}.} Otherwise retry naming the repository explicitly, as its own command: gh pr merge ${PR_SELECTOR:-<number>} -R OWNER/REPO" ;;
      esac
    fi
    if [ -z "$PR_SELECTOR" ]; then
      case "$flags" in *,branchchg*)
        deny "Refusing to merge the current branch's PR: the command switches branches first (git checkout/switch, gh pr checkout), so the current-branch PR this hook can look up now is not the one gh will merge. ${NOT_PERMITTED} Name the PR: gh pr merge <number> -R OWNER/REPO" ;;
      esac
    fi
    case "$flags" in *,bg*)
      deny "Refusing to merge ${WHAT}: the command runs something in the background (a lone &) alongside the merge, which can change the repository gh resolves while it runs (for example git remote set-url). ${NOT_PERMITTED} Run the merge as its own command, or name the repository: gh pr merge ${PR_SELECTOR:-<number>} -R OWNER/REPO" ;;
    esac
  fi

  # -------------------------------------------------------------------------
  # Resolve the author and classify.
  # -------------------------------------------------------------------------
  if [ "$ME_DONE" = "0" ]; then
    ME=$(gh api user --jq '.login' </dev/null 2>/dev/null) || { ME_ERR="$ME"; ME=""; }
    # A GitHub login is letters, digits and hyphens; anything else is not one.
    case "$ME" in *[!A-Za-z0-9-]*) ME_ERR="$ME"; ME="" ;; esac
    ME_DONE=1
  fi

  VIEW_ARGS=()
  [ -n "$PR_SELECTOR" ] && VIEW_ARGS+=("$PR_SELECTOR")
  [ -n "$PR_REPO" ] && VIEW_ARGS+=(--repo "$PR_REPO")

  local meta meta_err=""
  meta=$(gh pr view ${VIEW_ARGS[@]+"${VIEW_ARGS[@]}"} \
          --json number,title,author,url \
          --jq '[(.number|tostring), .author.login, (.author.is_bot|tostring), .title, .url] | @tsv' \
          </dev/null 2>/dev/null) || meta=""

  # REST fallback. `gh pr view` goes through GraphQL, which some environments
  # refuse outright (Claude Code cloud sessions answer every GraphQL call with
  # HTTP 403) while REST works, so the guard denied every merge there, own PRs
  # included. Only an explicit OWNER/REPO and a numeric selector are looked up
  # this way: without -R, gh picks the repository from remotes and its default
  # setting, which this hook cannot reproduce exactly, and a lookup in the
  # wrong repository would check the wrong PR's author.
  local rest_repo_re='^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$'
  if [ -z "$meta" ] && [[ "$PR_REPO" =~ $rest_repo_re ]] && [[ "$PR_SELECTOR" =~ ^[0-9]+$ ]]; then
    meta=$(gh api "repos/$PR_REPO/pulls/$PR_SELECTOR" \
            --jq '[(.number|tostring), .user.login, (.user.type == "Bot"|tostring), .title, .html_url] | @tsv' \
            </dev/null 2>/dev/null) || { meta_err="$meta"; meta=""; }
  fi

  if [ -z "$meta" ]; then
    # Belt and braces: the structural pass already denies a `$`/backtick
    # selector or repo, but a value reaching here unresolved still names the
    # cause instead of blaming "bad PR number, wrong repo, or no network", and
    # never echoes the unexpanded variable back as a runnable command (#2449).
    case "${PR_SELECTOR}${PR_REPO}" in
      *'$'*|*'`'*)
        deny "Refusing to merge ${WHAT}: the PR selector or repo is a shell variable, so this hook cannot tell whose PR it is. ${NOT_PERMITTED} Resolve shell variables to their literal values first (gh pr list --json number,author to find PR numbers; check which repo you mean if --repo/-R was a variable), then merge with literal values one at a time — each will be checked individually." ;;
      *)
        lookup_failure_note "$meta_err"
        local why="${LF_CAUSE:+ Cause: ${LF_CAUSE}.}${LF_REMEDY:+ ${LF_REMEDY}}"
        if [ -z "$PR_REPO" ]; then
          # Issue #2872: the commonest cause is the repository, not the number
          # — with no --repo, gh resolves the repo from the directory below,
          # which is the session cwd unless the command began with a literal
          # `cd <dir> &&`. Say so, and name the unambiguous remedy.
          deny "Refusing to merge ${WHAT}: could not read the PR's author (gh pr view returned nothing).${why} No --repo/-R was given, so the PR was looked up in the repository of ${GH_DIR_SHOWN} — if the PR lives in another repository (for example one you cd into in a way this hook does not follow), that is the likely cause; otherwise check the PR number and the network. 'Cannot verify' is not 'safe', so this is denied rather than allowed. Retry naming the repository explicitly: gh pr merge ${PR_SELECTOR:-<number>} -R OWNER/REPO …"
        fi
        deny "Refusing to merge ${WHAT}: could not read the PR's author (gh pr view returned nothing — bad PR number, wrong repo, or no network).${why} 'Cannot verify' is not 'safe', so this is denied rather than allowed. Check the PR exists and is reachable (gh pr view ${PR_SELECTOR:-} ${PR_REPO:+--repo $PR_REPO}), then retry." ;;
    esac
  fi

  local PR_NUM AUTHOR IS_BOT TITLE URL
  IFS=$'\t' read -r PR_NUM AUTHOR IS_BOT TITLE URL <<< "$meta"

  # A bot author renders differently depending on which gh subcommand produced
  # it: `gh pr view` gives is_bot=true with login "app/<name>"; the search API
  # gives is_bot=false with a "<name>[bot]" login. Accept every spelling —
  # missing one would flag release-please/renovate/dependabot as strangers and
  # make this guard noise that gets disabled.
  #
  # Bots are classified before the viewer check: trusting a bot does not depend
  # on who you are, so a failed `gh api user` (a rate limit, issue #3602) must
  # not deny a bot PR.
  local trusted=0
  [ "$IS_BOT" = "true" ] && trusted=1
  case "$AUTHOR" in *'[bot]'|app/*) trusted=1 ;; esac

  [ "$trusted" = "1" ] && return 0

  if [ -z "$ME" ]; then
    # Issue #3602: say why the lookup failed. A failed lookup is not an
    # authorship verdict, so the denial must not read like one.
    lookup_failure_note "$ME_ERR"
    deny "Refusing to merge ${PR_REPO:-this repo}#${PR_NUM} (\"${TITLE}\"): could not determine the authenticated GitHub user (gh api user failed${LF_CAUSE:+: ${LF_CAUSE}}), so authorship was not checked against you. Denied rather than guessed. ${LF_REMEDY:-Fix gh auth (gh auth status) and retry.}"
  fi

  [ "$AUTHOR" = "$ME" ] && return 0

  # -------------------------------------------------------------------------
  # External author — build a denial that carries the facts a reviewer needs.
  # -------------------------------------------------------------------------
  local slug="$PR_REPO" assoc="" risky reason
  if [ -z "$slug" ]; then
    slug=$(gh repo view --json nameWithOwner -q .nameWithOwner </dev/null 2>/dev/null) || slug=""
  fi
  if [ -n "$slug" ]; then
    # An error body on stdout (issue #3602) is not an association.
    assoc=$(gh api "repos/$slug/pulls/$PR_NUM" --jq '.author_association' </dev/null 2>/dev/null) || assoc=""
    case "$assoc" in *[!A-Z_]*) assoc="" ;; esac
  fi

  # Which touched paths actually execute something? That is the difference
  # between "a typo fix" and "code that runs in CI or on the operator's machine".
  # Same GraphQL caveat as the author lookup: fall back to REST when the
  # repository is known. The list only shapes the denial text; the PR is
  # denied either way.
  local files
  files=$(gh pr view ${VIEW_ARGS[@]+"${VIEW_ARGS[@]}"} --json files --jq '.files[].path' </dev/null 2>/dev/null) || files=""
  if [ -z "$files" ] && [ -n "$slug" ]; then
    files=$(gh api --paginate "repos/$slug/pulls/$PR_NUM/files" --jq '.[].filename' </dev/null 2>/dev/null) || files=""
  fi
  risky=$(printf '%s\n' "$files" \
    | awk '
        /^\.github\/(workflows|actions)\// { print "    " $0 "  (CI executes this)"; next }
        /\.(sh|bash|zsh)$/                 { print "    " $0 "  (shell)"; next }
        /(^|\/)hooks\//                    { print "    " $0 "  (hook — runs on the operator machine)"; next }
        /(^|\/)\.claude\//                 { print "    " $0 "  (Claude Code config / permissions)"; next }
        /^(package\.json|pyproject\.toml|Cargo\.toml|mise\.toml|[jJ]ustfile|Makefile|Dockerfile|\.pre-commit-config\.yaml)$/ { print "    " $0 "  (build / tooling entry point)"; next }
      ' || true)

  reason="Refusing to merge ${slug:-this repo}#${PR_NUM} — it was written by someone else.

  PR       ${slug:-?}#${PR_NUM}  \"${TITLE}\"
  author   ${AUTHOR}${assoc:+  (${assoc})}
  you      ${ME}
  ${URL}"

  if [ -n "$risky" ]; then
    reason="${reason}

  This PR touches paths that EXECUTE:
${risky}"
  fi

  reason="${reason}

Vetting an outside contribution is a human judgement call, so an agent does not merge it. Do this instead:
  1. Review it and report what it actually changes — read the diff (gh pr diff ${PR_NUM}${slug:+ --repo $slug}), and for any added CI action or dependency, say where the code comes from, whether the ref is pinned to a commit SHA or a mutable tag, and what it downloads or sends at runtime.
  2. Leave the merge to the user: 'ghsq -x' shows external PRs and requires a typed confirmation, or 'gh pr merge ${PR_NUM}${slug:+ --repo $slug} --squash --delete-branch' run by them.

Do not retry with different flags or a different merge route — this hook checks them all. Do not prefix CLAUDE_HOOKS_DISABLE_EXTERNAL_PR_MERGE=1 onto the command; it is only honored from the operator's own shell environment. See .claude/rules/handling-blocked-hooks.md."

  deny "$reason"
}

# Every merge in the command is checked; the first one that is external or
# cannot be verified denies the whole command (issue #2889 — only the first
# merge used to be checked, so `gh pr merge 5 && gh pr merge 5 -R other/repo`
# merged the second unchecked).
for rec in ${RECORDS[@]+"${RECORDS[@]}"}; do
  [ -n "$rec" ] || continue
  IFS=$'\037' read -r R_KIND R_SEL R_REPO R_UNV R_FLAGS R_EXTRA <<<"$rec"
  check_record "$R_KIND" "$R_SEL" "$R_REPO" "$R_UNV" "$R_FLAGS" "$R_EXTRA"
done
exit 0
