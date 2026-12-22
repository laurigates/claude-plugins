#!/usr/bin/env bash
# shellcheck disable=SC2016,SC1003  # fixtures are the LITERAL, unexpanded command text a hook receives (incl. a trailing `\` continuation)
# Regression tests for secret-protection.sh
#
# Run: bash plugins/hooks-plugin/hooks/test-secret-protection.sh
# Exit 0 = all tests pass, Exit 1 = failures
#
# Covers:
#   - Genuine secret variable references ($API_TOKEN, ${DB_PASSWORD}) are blocked.
#   - Routine config echoes whose line happens to contain a `_KEY`-suffixed
#     *name* far from a `$(...)` command substitution are NOT blocked — the
#     `.*` greediness that bridged `$(date)` to a distant `FE_KEYCLOAK_URL` is
#     fixed (issue #1580).
#   - Sensitive file reads (.env, .ssh, credentials) are still blocked.
#   - Reader verbs are anchored at a word start: `less` inside `regardless`,
#     `read` inside `thread`, `code` inside `encode` no longer supply the verb,
#     so prose mentioning a `.env.<x>` token is NOT blocked (issue #2597).
#     Binaries that used to match only because their name ends in a verb
#     (`nvim`, `gcat`, `zless`, `bzcat`, `xzcat`, `mvim`) are listed explicitly
#     and stay blocked.
#   - All reader matches across a command are inspected: taking only `head -1`
#     let a real secret read pass undetected if preceded by an exempted template
#     in a chained command (`cat .env.example; cat .env`) (issue #2611).
set -euo pipefail

# Without a working ast-grep the #2737 parsed-exemption sections cannot run.
# This suite is listed in scripts/required-to-run-tests.txt, so it then re-runs
# itself with every line indented and ends on ONE unindented SKIP line, which
# scripts/run-skill-script-tests.sh reports as a skip (an ERROR for a required
# suite) rather than a pass over the half that matters.
if [ -z "${PARSED_SUITE_INNER:-}" ] && {
    [ "${CLAUDE_HOOKS_SECRET_PROTECTION_NO_ASTGREP:-}" = 1 ] ||
        ! { command -v ast-grep >/dev/null 2>&1 ||
            { command -v sg >/dev/null 2>&1 && sg --version 2>/dev/null | grep -qi '^ast-grep'; }; }
}; then
    suite_rc=0
    suite_out=$(PARSED_SUITE_INNER=1 bash "$0" "$@" 2>&1) || suite_rc=$?
    printf '%s\n' "$suite_out" | sed 's/^/  /'
    [ "$suite_rc" -eq 0 ] || exit "$suite_rc"
    echo "SKIP: no working ast-grep (or CLAUDE_HOOKS_SECRET_PROTECTION_NO_ASTGREP=1); the #2737 parsed-exemption sections require it"
    exit 0
fi

# Neutralize any inherited git context before the #2737 differential reads the
# pre-fix hook with `git show` (issues #1745, #3080).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY \
  GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

HOOK="$(cd "$(dirname "$0")" && pwd)/secret-protection.sh"
PASS=0
FAIL=0

assert_exit() {
    local desc="$1" expected="$2" cmd="$3"
    local json exit_code=0
    json=$(jq -nc --arg cmd "$cmd" '{tool_name:"Bash",tool_input:{command:$cmd}}')
    printf '%s' "$json" | bash "$HOOK" >/dev/null 2>&1 || exit_code=$?
    if [ "$exit_code" -eq "$expected" ]; then
        printf "  PASS: %s\n" "$desc"; PASS=$((PASS + 1))
    else
        printf "  FAIL: %s (expected exit %d, got %d)\n" "$desc" "$expected" "$exit_code"; FAIL=$((FAIL + 1))
    fi
}

echo "=== secret-protection hook tests ==="

# ── bash 3.2 parse: no backtick in a heredoc inside $( … ) (#3145, #3261) ─────
# macOS /bin/bash 3.2 scans a `$( … )` body for backticks even inside a quoted
# heredoc, so a literal backtick there opens a substitution that never closes:
# the hook fails to parse, and onFailure "block" then blocks every Bash call.
# bash 5 parses it fine, so this is a static check on the hook source.
echo ""
echo "bash 3.2 parse safety:"
cmdsub_heredoc_backticks=$(awk '
    in_body {
        line = $0
        if (strip) sub(/^\t+/, "", line)
        if (line == delim) { in_body = 0; next }
        if (index($0, "`")) printf "%d ", NR
        next
    }
    /^[ \t]*#/ { next }
    {
        opens = ($0 ~ /\$\(/) || pending
        pending = ($0 ~ /\$\([ \t]*$/)
        if (opens && match($0, /<<-?[ \t]*["'"'"']?[A-Za-z_][A-Za-z0-9_]*/) && substr($0, RSTART, 3) != "<<<") {
            tok = substr($0, RSTART, RLENGTH)
            strip = (tok ~ /^<<-/)
            gsub(/^<<-?[ \t]*["'"'"']?/, "", tok)
            delim = tok; in_body = 1; pending = 0
        }
    }' "$HOOK")
if [ -z "$cmdsub_heredoc_backticks" ]; then
    printf "  PASS: no heredoc inside \$( … ) holds a backtick\n"; PASS=$((PASS + 1))
else
    printf "  FAIL: backtick in a heredoc inside \$( … ) at line(s) %s — bash 3.2 cannot parse it; fill the variable with read -r -d '' instead\n" "$cmdsub_heredoc_backticks"
    FAIL=$((FAIL + 1))
fi

# ── secret-env false-positive regression (issue #1580) ───────────────────────
echo ""
echo "config NAME=value echoes are allowed; genuine secret var refs are blocked:"

assert_exit \
    "echo with \$(date) + config names (KC_HOSTNAME, FE_KEYCLOAK_URL) is allowed" 0 \
    "echo \"\$(date +%H:%M:%S) KC_HOSTNAME=\$kch FE_KEYCLOAK_URL=\$feu\""

assert_exit \
    "echo of \$..._HOST / \$..._URL config vars is allowed" 0 \
    "echo \"host=\${SERVICE_HOST} url=\${API_URL} endpoint=\${GRPC_ENDPOINT}\""

assert_exit \
    "echo \$API_TOKEN (genuine secret ref) is blocked" 2 \
    "echo \"API_TOKEN=\$API_TOKEN\""

assert_exit \
    "echo \${DB_PASSWORD} (genuine secret ref) is blocked" 2 \
    "echo \"value is \${DB_PASSWORD}\""

assert_exit \
    "printf \$AWS_SECRET_ACCESS_KEY (genuine secret ref) is blocked" 2 \
    "printf '%s' \"\$AWS_SECRET_ACCESS_KEY\""

assert_exit \
    "echo \$..._CREDENTIALS (genuine secret ref) is blocked" 2 \
    "echo \"\$SERVICE_CREDENTIALS\""

# ── secret-print span ends at a command separator (issue #3928) ──────────────
# The span between the print verb and the `$..._KEY` reference used to be
# `[^|]*`, which ran across `;`, `&&`, `||` and `&`, so an unrelated `echo`
# earlier on the line bound to a secret passed as an ARGUMENT to a later
# command. A redirect's `&` (`2>&1`, `>&2`, `&>`) is not a separator.
echo ""
echo "secret-print span does not cross ';' / '&&' / '||' / '&' / newline (#3928):"

assert_exit \
    "echo x; cmd -P \"\$X_PASSWORD\" is allowed" 0 \
    "echo x; cmd -P \"\$X_PASSWORD\""

assert_exit \
    "cmd || echo x; other \"\$X_KEY\" is allowed" 0 \
    "cmd || echo x; other \"\$X_KEY\""

assert_exit \
    "echo x && cmd \"\$X_TOKEN\" is allowed" 0 \
    "echo x && cmd \"\$X_TOKEN\""

assert_exit \
    "echo x & cmd \"\$X_TOKEN\" (background) is allowed" 0 \
    "echo x & cmd \"\$X_TOKEN\""

assert_exit \
    "echo x, newline, cmd \"\$X_KEY\" on the next line is allowed" 0 \
    "echo x"$'\n'"cmd \"\$X_KEY\""

# The three commands #3928 reports. None prints a secret: each `echo` either
# ends at a `;` before the secret reference or follows it.
assert_exit \
    "#3928 real command 1 (|| echo; fnox exec -- sh -c 'mosquitto_sub -P \"\$X_PASSWORD\"') is allowed" 0 \
    "ls /dev/ | grep -i usbmodem || echo \"no usb port\"; fnox exec --only ROBOCAR_MQTT_USER --only ROBOCAR_MQTT_PASSWORD -- sh -c 'mosquitto_sub -h host -u \"\$ROBOCAR_MQTT_USER\" -P \"\$ROBOCAR_MQTT_PASSWORD\" -t \"#\"'"

assert_exit \
    "#3928 real command 2 (echo \"exit=\$?\"; ... bash -c '[ -n \"\${X_API_KEY:-}\" ] && echo ok') is allowed" 0 \
    "/bin/bash tools/with-secrets.sh -- true; echo \"exit=\$?\"; /bin/bash tools/with-secrets.sh GEMINI_API_KEY -- bash -c '[ -n \"\${GEMINI_API_KEY:-}\" ] && echo ok'"

assert_exit \
    "#3928 real command 3 (sh -c 'echo FOO=\$FOO'; ... sh -c 'test -n \"\$X_API_KEY\" && echo set') is allowed" 0 \
    "FOO=x tools/with-secrets.sh FOO -- sh -c 'echo FOO=\$FOO'; tools/with-secrets.sh GEMINI_API_KEY -- sh -c 'test -n \"\$GEMINI_API_KEY\" && echo set'"

# A separator inside a double-quoted argument does not end the span (#3939):
# the quote is one argument of the same echo, which prints the value. The span
# is still cut by a separator outside quotes, and the three #3928 rows above
# (whose `sh -c '…'` strings hold `"` and `&&`) stay allowed.
assert_exit \
    "echo \"a; \$API_TOKEN\" (';' inside the quotes) blocks (#3939)" 2 \
    "echo \"a; \$API_TOKEN\""

assert_exit \
    "echo \"a | \$API_TOKEN\" ('|' inside the quotes) blocks (#3939)" 2 \
    "echo \"a | \$API_TOKEN\""

assert_exit \
    "echo \"a && \$API_TOKEN\" ('&&' inside the quotes) blocks (#3939)" 2 \
    "echo \"a && \$API_TOKEN\""

assert_exit \
    "echo \"it's; \$API_TOKEN\" (apostrophe inside double quotes) blocks (#3939)" 2 \
    "echo \"it's; \$API_TOKEN\""

assert_exit \
    "echo \"a;\"; cmd \"\$X_TOKEN\" (separator after the quote closes) is allowed (#3939)" 0 \
    "echo \"a;\"; cmd \"\$X_TOKEN\""

assert_exit \
    "echo 'it'\\''s'; cmd \"\$X_TOKEN\" (escaped quote keeps parity) is allowed (#3939)" 0 \
    "echo 'it'\\''s'; cmd \"\$X_TOKEN\""

# True positives: the verb's own argument span holds the reference.
assert_exit \
    "echo \"\$X_KEY\" still blocks" 2 \
    "echo \"\$X_KEY\""

assert_exit \
    "printf '%s' \"\$API_TOKEN\" still blocks" 2 \
    "printf '%s' \"\$API_TOKEN\""

assert_exit \
    "echo x && echo \"\$X_SECRET\" (the second echo prints it) still blocks" 2 \
    "echo x && echo \"\$X_SECRET\""

assert_exit \
    "echo x 2>&1 \"\$API_TOKEN\" (redirect '&' is not a separator) still blocks" 2 \
    "echo x 2>&1 \"\$API_TOKEN\""

assert_exit \
    "echo >&2 \"\$API_TOKEN\" (redirect '&' is not a separator) still blocks" 2 \
    "echo >&2 \"\$API_TOKEN\""

assert_exit \
    "echo &>/dev/null \"\$API_TOKEN\" (redirect '&' is not a separator) still blocks" 2 \
    "echo &>/dev/null \"\$API_TOKEN\""

# A lone `&` followed by a non-space character is not a separator (a URL
# query string), so the span runs on past it. Only `&&` or `&` followed by
# whitespace ends the span.
assert_exit \
    "echo \"https://api.example.com/?a=1&key=\$API_KEY\" (URL '&' is not a separator) still blocks" 2 \
    "echo \"https://api.example.com/?a=1&key=\$API_KEY\""

# Accepted limit: the span is not substitution-aware, so a `;` inside an
# unquoted `$(...)` still ends it (a double-quoted one no longer does, #3939).
# This row pins the documented behaviour so a later change is visible here.
assert_exit \
    "echo \$(date; pwd) \"\$API_TOKEN\" passes (accepted limit: ';' inside \$(...) ends the span)" 0 \
    "echo \$(date; pwd) \"\$API_TOKEN\""

# ── secret-print verbs match only as a command word (issue #3271) ─────────────
echo ""
echo "'env' inside .env / dotenv / myenv is not the env verb (issue #3271):"

assert_exit \
    "source .env && tofu init with a token backend-config arg is allowed" 0 \
    "source .env && tofu init -reconfigure -backend-config=\"access_token=\$GOOGLE_OAUTH_ACCESS_TOKEN\""

assert_exit \
    "dotenv run -- foo --token=\$X_TOKEN is allowed" 0 \
    "dotenv run -- foo --token=\$X_TOKEN"

assert_exit \
    "myenv/bin/tool --key=\$SERVICE_API_KEY is allowed" 0 \
    "myenv/bin/tool --key=\$SERVICE_API_KEY"

assert_exit \
    "echo \$GITHUB_TOKEN still blocks" 2 \
    "echo \$GITHUB_TOKEN"

assert_exit \
    "source .env && echo \$GITHUB_TOKEN still blocks" 2 \
    "source .env && echo \$GITHUB_TOKEN"

assert_exit \
    "env FOO=\$API_TOKEN cmd still blocks" 2 \
    "env FOO=\$API_TOKEN cmd"

assert_exit \
    "/usr/bin/env FOO=\$API_TOKEN cmd still blocks" 2 \
    "/usr/bin/env FOO=\$API_TOKEN cmd"

assert_exit \
    "export X=\$DB_PASSWORD still blocks" 2 \
    "export X=\$DB_PASSWORD"

assert_exit \
    "cat <<<\$API_KEY still blocks" 2 \
    "cat <<<\$API_KEY"

assert_exit \
    "(echo \$API_TOKEN) in a subshell still blocks" 2 \
    "(echo \$API_TOKEN)"

# ── full-environment dump still blocked ──────────────────────────────────────
echo ""
echo "bare env / printenv dump is still blocked:"

assert_exit \
    "bare 'env' is blocked" 2 \
    "env"

assert_exit \
    "bare 'printenv' is blocked" 2 \
    "printenv"

assert_exit \
    "printenv VAR_NAME (specific var) is allowed" 0 \
    "printenv HOME"

# ── sensitive file reads still blocked ───────────────────────────────────────
echo ""
echo "sensitive file access is still blocked:"

assert_exit \
    "cat .env is blocked" 2 \
    "cat .env"

assert_exit \
    "cat ~/.ssh/id_rsa is blocked" 2 \
    "cat ~/.ssh/id_rsa"

# ── Bash-path template exemption + separator bridging (issue #2444) ───────────
echo ""
echo ".env templates are allowed on the Bash path; real .env reads still blocked:"

assert_exit \
    "cat .env.example (template) is allowed" 0 \
    "cat .env.example"

assert_exit \
    "head .env.sample / tail .env.template (templates) are allowed" 0 \
    "head -20 .env.sample"

assert_exit \
    "tail .env.template (template) is allowed" 0 \
    "tail -5 .env.template"

assert_exit \
    "cat '.env.example' (quoted template) is allowed" 0 \
    "cat '.env.example'"

# True-positive controls: the exemption must not weaken real secret protection.
assert_exit \
    "cat .env (no exemption suffix) is still blocked" 2 \
    "cat .env"

assert_exit \
    "cat .env.local (real secret file) is still blocked" 2 \
    "cat .env.local"

assert_exit \
    "cat .env.example.bak (not a template suffix) is still blocked" 2 \
    "cat .env.example.bak"

# A real .env must not be able to hide behind a template in the same statement,
# in either argument order.
assert_exit \
    "cat .env .env.example (real secret first) is still blocked" 2 \
    "cat .env .env.example"

assert_exit \
    "cat .env.example .env (real secret last) is still blocked" 2 \
    "cat .env.example .env"

# ── template followed by a backtick or punctuation (issue #3297) ─────────────
# Prose that wraps the template in backticks or follows it with `,` / `.` / `)`
# must still read as the template; the token used to keep the trailing char.
echo ""
echo ".env templates wrapped in backticks or followed by punctuation are allowed:"

assert_exit \
    "cat templates \`.env.example\` neither (backtick-wrapped template) is allowed" 0 \
    "cat templates \`.env.example\` neither"

assert_exit \
    "cat templates .env.example, neither (trailing comma) is allowed" 0 \
    "cat templates .env.example, neither"

assert_exit \
    "cat see .env.example. (trailing period) is allowed" 0 \
    "cat see .env.example."

assert_exit \
    "cat (.env.sample) (trailing paren) is allowed" 0 \
    "cat (.env.sample)"

# True-positive controls: the trimming must not exempt a real secret.
assert_exit \
    "cat \`.env\` (backtick-wrapped real secret) is still blocked" 2 \
    "cat \`.env\`"

assert_exit \
    "cat .env.local, (real secret + comma) is still blocked" 2 \
    "cat .env.local,"

assert_exit \
    "cat .env. (real secret + period) is still blocked" 2 \
    "cat .env."

assert_exit \
    "cat .env,.env.example (real secret before a comma) is still blocked" 2 \
    "cat .env,.env.example"

echo ""
echo "reader verbs do not bridge ';' / '&&' / '||' to an unrelated .env mention:"

assert_exit \
    "git ls-files .env.example | head -2; echo 'note: cat .env.example' is allowed" 0 \
    "git ls-files --error-unmatch .env.example 2>&1 | head -2; echo 'note: cat .env.example'"

assert_exit \
    "head -1) ; grep -nE '\\.env|PATTERN' \"\$f\" (grep pattern, not a read) is allowed" 0 \
    "f=\$(ls \"\$R/hooks/secret-protection.sh\" || find \"\$R\" -name secret-protection.sh | head -1); grep -nE '\\.env|PATTERN' \"\$f\""

assert_exit \
    "head README.md && wc -l .env.local (wc is not a reader verb) is allowed" 0 \
    "head -5 README.md && wc -l .env.local"

# True-positive controls: a genuine chained/piped read must still be blocked.
assert_exit \
    "ls -la; cat .env (real read after a separator) is still blocked" 2 \
    "ls -la; cat .env"

assert_exit \
    "cd /app && cat .env (real read after &&) is still blocked" 2 \
    "cd /app && cat .env"

assert_exit \
    "cat .env | grep DATABASE (real read piped onward) is still blocked" 2 \
    "cat .env | grep DATABASE"

assert_exit \
    "head README.md; cat ~/.ssh/id_ed25519 (real key read after ';') is still blocked" 2 \
    "head -5 README.md; cat ~/.ssh/id_ed25519"

# ── reader verbs are anchored at a word start (issue #2597) ──────────────────
# `regardless`, `nevertheless`, `unless` end in `less`; `thread` in `read`;
# `encode` in `code`; `furthermore` in `more`. With no word-start anchor each
# supplied a reader verb, and any later `.env.<x>` token in the same statement
# (a commit-message heredoc, for instance) was blocked as a sensitive-file read.
# The `.env` token is assembled at runtime so the commands below never carry
# the literal as a whole; the hook still receives the fully assembled string.
echo ""
echo "reader verbs do not match inside English words; real reads still blocked:"

env_token="$(printf '.%s' env)"

assert_exit \
    "'regardless of the .env.integration value' (prose, no read) is allowed" 0 \
    "regardless of the ${env_token}.integration value"

assert_exit \
    "'nevertheless the .env.local pin holds' (prose, no read) is allowed" 0 \
    "nevertheless the ${env_token}.local pin holds"

assert_exit \
    "'unless the .env file is present' (prose, no read) is allowed" 0 \
    "unless the ${env_token} file is present"

assert_exit \
    "'the thread that writes .env.ci' (prose, no read) is allowed" 0 \
    "the thread that writes ${env_token}.ci"

assert_exit \
    "'we encode the .env.prod secret name' (prose, no read) is allowed" 0 \
    "we encode the ${env_token}.prod secret name"

assert_exit \
    "'furthermore the .env.test override' (prose, no read) is allowed" 0 \
    "furthermore the ${env_token}.test override"

# True-positive controls: the anchor must not let a genuine read through, at
# start-of-line, after a separator, or with a redirect instead of an argument.
assert_exit \
    "cat .env (start-of-line verb) is still blocked" 2 \
    "cat ${env_token}"

assert_exit \
    "head -5 .env.production is still blocked" 2 \
    "head -5 ${env_token}.production"

assert_exit \
    "less .env.local is still blocked" 2 \
    "less ${env_token}.local"

assert_exit \
    "tail -f .env.prod is still blocked" 2 \
    "tail -f ${env_token}.prod"

assert_exit \
    "read < .env (redirect, not an argument) is still blocked" 2 \
    "read < ${env_token}"

assert_exit \
    "ls -la; less .env (verb after ';') is still blocked" 2 \
    "ls -la; less ${env_token}"

assert_exit \
    "less .env (start-of-line verb) is still blocked" 2 \
    "less ${env_token}"

# Before the anchor these matched by accident (`vim` inside `nvim`, `cat`
# inside `gcat`, `less` inside `zless`); they are now listed verbs, so the
# anchor must not have narrowed what was blocked.
assert_exit \
    "nvim .env (listed verb, previously a sub-word match) is still blocked" 2 \
    "nvim ${env_token}"

assert_exit \
    "gcat .env (coreutils prefix, previously a sub-word match) is still blocked" 2 \
    "gcat ${env_token}"

assert_exit \
    "zless .env.local (previously a sub-word match) is still blocked" 2 \
    "zless ${env_token}.local"

assert_exit \
    "bzcat .env (previously a sub-word match) is still blocked" 2 \
    "bzcat ${env_token}"

assert_exit \
    "mvim .env (previously a sub-word match) is still blocked" 2 \
    "mvim ${env_token}"

assert_exit \
    "xzcat .env.prod (previously a sub-word match) is still blocked" 2 \
    "xzcat ${env_token}.prod"

# The block message names what tripped it. The anchor's second alternative
# captures one boundary character ahead of the verb; the hook trims it, so the
# quoted match must start at the verb and not at the separator before it.
assert_matched_text() {
    local desc="$1" expected="$2" cmd="$3"
    local json out
    json=$(jq -nc --arg cmd "$cmd" '{tool_name:"Bash",tool_input:{command:$cmd}}')
    out=$(printf '%s' "$json" | bash "$HOOK" 2>&1 || true)
    if grep -qF "matched: '${expected}'" <<<"$out"; then
        printf "  PASS: %s\n" "$desc"; PASS=$((PASS + 1))
    else
        printf "  FAIL: %s (message was: %s)\n" "$desc" "$(echo "$out" | head -1)"; FAIL=$((FAIL + 1))
    fi
}

assert_matched_text \
    "ls -la; less .env reports the match from the verb, not the separator" "less ${env_token}" \
    "ls -la; less ${env_token}"

# ── a reader verb inside an option word is not the verb (issue #4017) ────────
# `-` was a valid left boundary, so `--head` supplied the `head` verb and the
# match ran on to a protected name quoted in a later `--title`. That occurrence
# is an unquoted option word, so the #2737 parsed exemption never applied.
echo ""
echo "a reader verb inside an option word (--head, --tail) is not the verb (#4017):"

tok_token="$(printf '.%s' api_tokens)"

assert_exit \
    "gh pr create --head <branch> --title naming ~/.api_tokens is allowed (#4017)" 0 \
    "gh pr create --head fix/empty-api-tokens-migration --base main --title \"fix(scripts): remove an empty ~/${tok_token} instead of failing the fnox migration\" --body-file -"

assert_exit \
    "docker logs --tail 5 <name containing .env> is allowed (option word, no read)" 0 \
    "docker logs --tail 5 app-${env_token}-worker"

assert_exit \
    "head ~/.api_tokens is still blocked" 2 \
    "head ~/${tok_token}"

assert_exit \
    "gh pr create --head x --title y; head .env (chained real read) is still blocked" 2 \
    "gh pr create --head x --title y; head ${env_token}"

assert_exit \
    "foo --head x && tail ~/.api_tokens is still blocked" 2 \
    "foo --head x && tail ~/${tok_token}"

assert_exit \
    "/usr/bin/head .env (path-prefixed verb) is still blocked" 2 \
    "/usr/bin/head ${env_token}"

# ── all reader matches inspected: template exemption cannot mask secrets (#2611)
# Taking only `head -1` let a real secret read pass undetected if preceded by
# an exempted template in a chained command (`cat .env.example; cat .env`).
# Every reader match across the command must be evaluated.
echo ""
echo "all reader matches inspected; template exemption does not mask secrets:"

assert_exit \
    "cat .env.example; cat .env is blocked" 2 \
    "cat ${env_token}.example; cat ${env_token}"

assert_exit \
    "cat .env.example && cat .env is blocked" 2 \
    "cat ${env_token}.example && cat ${env_token}"

assert_exit \
    "cat .env.sample; cat .env.local is blocked" 2 \
    "cat ${env_token}.sample; cat ${env_token}.local"

assert_exit \
    "cat .env.example; echo done is allowed" 0 \
    "cat ${env_token}.example; echo done"

# ── a protected path that is only a redirect target is a write (issue #3594) ──
# `cat > .env` writes the file and prints nothing, so it exposes nothing to the
# transcript; `gcloud … > .env` and `tee .env` already passed. The reader verb
# matched anyway, which blocked writing a remote `.env` from a secret store
# (`… | ssh host 'cat > /srv/app/.env'`). A redirect target is dropped before
# the match is judged; a protected path anywhere else in it still blocks.
echo ""
echo "a protected path that is only a redirect target is a write, not a read (#3594):"

assert_exit "cat > .env is allowed (write)" 0 "cat > ${env_token}"
assert_exit "cat >> .env is allowed (append)" 0 "cat >> ${env_token}"
assert_exit "cat >.env is allowed (no space)" 0 "cat >${env_token}"
assert_exit "cat - 1> .env is allowed (fd redirect)" 0 "cat - 1> ${env_token}"
assert_exit "cat 2>/dev/null > .env is allowed" 0 "cat 2>/dev/null > ${env_token}"
assert_exit "cat > .env.local is allowed" 0 "cat > ${env_token}.local"
assert_exit "head -c 10 > .env is allowed" 0 "head -c 10 > ${env_token}"
assert_exit "cat > ~/.api_tokens is allowed" 0 "cat > ~/.api_tokens"
assert_exit "cat > .env <<'EOF' heredoc write is allowed" 0 \
    "$(printf '%s\n' "cat > ${env_token} <<'EOF'" 'A=1' 'EOF')"
assert_exit "secret store piped to a remote cat > .env is allowed" 0 \
    "gcloud secrets versions access latest --secret=tg | ssh host 'cat > /srv/app/${env_token}'"
assert_exit "secret store piped to remote sudo sh -c cat > .env is allowed" 0 \
    "gcloud secrets versions access latest --secret=tg | ssh host 'sudo sh -c \"cat > /srv/app/${env_token}\"'"
# Controls: a protected path that is read stays blocked, wherever the output goes.
assert_exit "cat .env > /tmp/x is blocked (reads .env)" 2 "cat ${env_token} > /tmp/x"
assert_exit "cat > /tmp/x .env is blocked (reads .env)" 2 "cat > /tmp/x ${env_token}"
assert_exit "cat > .env.bak .env is blocked (reads .env)" 2 "cat > ${env_token}.bak ${env_token}"
assert_exit "cat < .env > /tmp/x is blocked (input redirect)" 2 "cat < ${env_token} > /tmp/x"
assert_exit "cut -d= -f1 .env > keys is blocked" 2 "cut -d= -f1 ${env_token} > keys"
assert_exit "cat > /tmp/x; cat .env is blocked" 2 "cat > /tmp/x; cat ${env_token}"
assert_exit "remote read ssh host 'cat /srv/app/.env' is blocked" 2 "ssh host 'cat /srv/app/${env_token}'"
assert_exit "cat ~/.ssh/id_ed25519 > /tmp/k is blocked" 2 "cat ~/.ssh/id_ed25519 > /tmp/k"
# `<>` opens the file read-write on fd 0, so cat prints it: its `>` is not an
# output redirect.
assert_exit "cat <>.env is blocked (read-write redirect reads .env)" 2 "cat <>${env_token}"
assert_exit "cat 0<> .env is blocked (read-write redirect)" 2 "cat 0<> ${env_token}"
assert_exit "head -c 10 <>~/.api_tokens is blocked" 2 "head -c 10 <>~/.api_tokens"
# A substitution glued to the target runs and reads the secret; so does a
# `>(…)` process substitution. Neither is part of the target word.
assert_exit "cat >/tmp/a\$(cat\${IFS}.env) is blocked (substitution in target)" 2 \
    'cat >/tmp/a$(cat${IFS}'"${env_token})"
assert_exit "cat >(cat \${IFS}.env) is blocked (process substitution)" 2 \
    'cat >(cat${IFS}'"${env_token})"
# A parameter expansion in the target is still a write.
assert_exit "cat > \"\$HOME/.env\" is allowed (write)" 0 'cat > "$HOME/'"${env_token}"'"'
assert_exit "cat > \${D}/.env is allowed (write)" 0 'cat > ${D}/'"${env_token}"

# ── .api_tokens + sed/awk/grep/cut/perl/rg as file readers (issue #2900) ──────
# An agent ran `sed -n 's/^export OPENCODE_API_KEY=//p' ~/.api_tokens` and
# nothing blocked it: `.api_tokens` matched no protected pattern and sed was not
# a reader verb. The pattern-taking verbs (sed/awk/grep/cut/perl/rg) block only
# when the protected path is a standalone file *argument* — a `.env` inside a
# quoted search pattern or sed script is not a read and must still pass.
echo ""
echo ".api_tokens is protected; sed/awk/grep/cut/perl/rg file reads are blocked (#2900):"

tok_token="$(printf '.%s' api_tokens)"

assert_exit \
    "sed -n 's/^export OPENCODE_API_KEY=//p' ~/.api_tokens is blocked" 2 \
    "sed -n 's/^export OPENCODE_API_KEY=//p' ~/${tok_token}"

assert_exit \
    "cat ~/.api_tokens is blocked" 2 \
    "cat ~/${tok_token}"

assert_exit \
    "cat \$HOME/.api_tokens is blocked" 2 \
    "cat \$HOME/${tok_token}"

assert_exit \
    "cat .api_tokens (relative) is blocked" 2 \
    "cat ${tok_token}"

assert_exit \
    "grep KEY ~/.api_tokens is blocked" 2 \
    "grep KEY ~/${tok_token}"

assert_exit \
    "grep KEY \"\$HOME/.api_tokens\" (quoted path) is blocked" 2 \
    "grep KEY \"\$HOME/${tok_token}\""

assert_exit \
    "awk -F= '/OPENCODE/{print \$2}' ~/.api_tokens is blocked" 2 \
    "awk -F= '/OPENCODE/{print \$2}' ~/${tok_token}"

assert_exit \
    "cut -d= -f2 ~/.api_tokens is blocked" 2 \
    "cut -d= -f2 ~/${tok_token}"

assert_exit \
    "perl -ne 'print if /KEY/' ~/.api_tokens is blocked" 2 \
    "perl -ne 'print if /KEY/' ~/${tok_token}"

assert_exit \
    "rg KEY ~/.api_tokens is blocked" 2 \
    "rg KEY ~/${tok_token}"

assert_exit \
    "ls; grep KEY < ~/.api_tokens (redirect after ';') is blocked" 2 \
    "ls; grep KEY < ~/${tok_token}"

assert_exit \
    "grep -c FOO .env.local (grep is now a reader verb) is blocked" 2 \
    "grep -c FOO ${env_token}.local"

assert_exit \
    "sed -n 1p ~/.ssh/id_rsa is blocked" 2 \
    "sed -n 1p ~/.ssh/id_rsa"

# Sourcing is how the file is meant to be used — it loads the values into the
# environment without printing them.
assert_exit \
    "source ~/.api_tokens is allowed" 0 \
    "source ~/${tok_token}"

assert_exit \
    ". ~/.api_tokens is allowed" 0 \
    ". ~/${tok_token}"

assert_exit \
    "source ~/.api_tokens && opencode run (sourced, not printed) is allowed" 0 \
    "source ~/${tok_token} && opencode run"

# False-positive controls: ordinary files, templates, and protected names that
# appear only inside a search pattern or sed script.
assert_exit \
    "grep foo .env.example (template) is allowed" 0 \
    "grep foo ${env_token}.example"

assert_exit \
    "grep foo src/file.ts is allowed" 0 \
    "grep foo src/file.ts"

assert_exit \
    "sed -n 1p README.md is allowed" 0 \
    "sed -n 1p README.md"

assert_exit \
    "grep -rn \".env\" src/ (.env is the search pattern) is allowed" 0 \
    "grep -rn \"${env_token}\" src/"

assert_exit \
    "grep -nE '\\.env|PATTERN' file.sh (escaped pattern) is allowed" 0 \
    "grep -nE '\\${env_token}|PATTERN' file.sh"

assert_exit \
    "sed -i 's/.env/.env.local/' config.ts (sed script, not a file arg) is allowed" 0 \
    "sed -i 's/${env_token}/${env_token}.local/' config.ts"

assert_exit \
    "rg '.api_tokens' docs/ (name in a quoted pattern) is allowed" 0 \
    "rg '${tok_token}' docs/"

assert_exit \
    "log --grep .env (a --grep option, not the grep verb) is allowed" 0 \
    "hg log --grep ${env_token}"

# ── block-message framing: operator-only, not a self-serve bypass ────────────
# Regression: every block message used to end "Set
# CLAUDE_HOOKS_DISABLE_SECRET_PROTECTION=1 to override" — phrasing that reads
# to an agent as a bypass it can perform inline, even though the toggle is
# only honored from the hook's own process environment. Every block message
# must now point to handling-blocked-hooks.md and must not say "to override".
echo ""
echo "block messages point to handling-blocked-hooks.md, not a self-serve override:"

assert_message_framing() {
    local desc="$1" cmd="$2"
    local json out
    json=$(jq -nc --arg cmd "$cmd" '{tool_name:"Bash",tool_input:{command:$cmd}}')
    out=$(printf '%s' "$json" | bash "$HOOK" 2>&1 >/dev/null || true)
    if grep -q 'handling-blocked-hooks.md' <<<"$out" && ! grep -q 'to override' <<<"$out"; then
        printf "  PASS: %s\n" "$desc"; PASS=$((PASS + 1))
    else
        printf "  FAIL: %s\n        got: %s\n" "$desc" "${out:-<empty>}"; FAIL=$((FAIL + 1))
    fi
}

assert_message_framing \
    "cat .env block message points to handling-blocked-hooks.md" \
    "cat .env"

assert_message_framing \
    "cat ~/.ssh/id_rsa block message points to handling-blocked-hooks.md" \
    "cat ~/.ssh/id_rsa"

assert_message_framing \
    "bare 'env' block message points to handling-blocked-hooks.md" \
    "env"

# ── every block message carries its own guidance (#2727) ─────────────────────
# All nine messages open with `BLOCKED:`, so scripts/check-hook-message-pins.sh
# cannot tell them apart by headline tag. Each is pinned by a token only that
# message carries; the `hook-message-pin:` lines declare those tokens to the
# guard, which fails when a token matches no message, matches two, or is
# asserted nowhere. Replacing any single message with `block "blocked"` turns
# this suite red. The five path messages fire only on the Read/Edit/Write path
# (check_sensitive_path); a Bash read goes to the reader-verb message instead.
echo ""
echo "every block message carries its own guidance (#2727):"

assert_stderr_contains_json() {
    local desc="$1" needle="$2" json="$3" out
    out=$(printf '%s' "$json" | bash "$HOOK" 2>&1 >/dev/null || true)
    if grep -qF -- "$needle" <<<"$out"; then
        printf "  PASS: %s\n" "$desc"; PASS=$((PASS + 1))
    else
        printf "  FAIL: %s (stderr missing literal: %s)\n        got: %s\n" "$desc" "$needle" "${out:-<empty>}"; FAIL=$((FAIL + 1))
    fi
}

read_json() { jq -nc --arg p "$1" '{tool_name:"Read",tool_input:{file_path:$p}}'; }
bash_json() { jq -nc --arg cmd "$1" '{tool_name:"Bash",tool_input:{command:$cmd}}'; }

# hook-message-pin: Use .env.example for templates
assert_stderr_contains_json \
    "Read of .env names the template alternative (#2727)" \
    "Use .env.example for templates" \
    "$(read_json "/repo/${env_token}")"

# hook-message-pin: Access to SSH key/config
assert_stderr_contains_json \
    "Read of an SSH key names the SSH key/config class (#2727)" \
    "Access to SSH key/config" \
    "$(read_json "/home/u/.ssh/id_rsa")"

# hook-message-pin: Access to cloud credentials
assert_stderr_contains_json \
    "Read of ~/.aws/credentials names the cloud-credentials class (#2727)" \
    "Access to cloud credentials" \
    "$(read_json "/home/u/.aws/credentials")"

# hook-message-pin: Access to credential file
assert_stderr_contains_json \
    "Read of credentials.json names the credential-file class (#2727)" \
    "Access to credential file" \
    "$(read_json "/repo/credentials.json")"

# hook-message-pin: Access to private key file
assert_stderr_contains_json \
    "Read of a .key file names the private-key class (#2727)" \
    "Access to private key file" \
    "$(read_json "/repo/server.key")"

# hook-message-pin: Use the application's configuration system instead of echoing secrets
assert_stderr_contains_json \
    "echo of a secret variable names the configuration-system alternative (#2727)" \
    "Use the application's configuration system instead of echoing secrets" \
    "$(bash_json "echo \"API_TOKEN=\$API_TOKEN\"")"

# hook-message-pin: Use 'printenv VAR_NAME' for specific non-sensitive variables
assert_stderr_contains_json \
    "bare env dump names printenv VAR_NAME as the alternative (#2727)" \
    "Use 'printenv VAR_NAME' for specific non-sensitive variables" \
    "$(bash_json "env")"

# hook-message-pin: Command accesses a sensitive file matching
assert_stderr_contains_json \
    "Bash read of .env names the matched pattern (#2727)" \
    "Command accesses a sensitive file matching" \
    "$(bash_json "cat ${env_token}")"

# A Bash read of .api_tokens reuses the reader-verb message and a Read of it
# reuses the credential-file message (#2900): no new message, no new pin token.
assert_stderr_contains_json \
    "sed read of ~/.api_tokens names the matched pattern (#2900)" \
    "Command accesses a sensitive file matching" \
    "$(bash_json "sed -n 's/^export OPENCODE_API_KEY=//p' ~/${tok_token}")"

assert_stderr_contains_json \
    "Read of ~/.api_tokens names the credential-file class (#2900)" \
    "Access to credential file" \
    "$(read_json "/home/u/${tok_token}")"

# The separator scan (awk) decides what a secret-print span covers, so a failed
# scan blocks rather than judging an empty view (#3949).
AWK_STUB=$(mktemp -d) || { echo 'mktemp failed' >&2; exit 1; }
[ -n "$AWK_STUB" ] && [ -d "$AWK_STUB" ] || { echo 'bad sandbox dir' >&2; exit 1; }
printf '#!/bin/sh\nexit 1\n' > "$AWK_STUB/awk"
chmod +x "$AWK_STUB/awk"
# hook-message-pin: Could not scan this command for secret environment variables
PATH="$AWK_STUB:$PATH" assert_stderr_contains_json \
    "a failed separator scan blocks and says so (#3949)" \
    "Could not scan this command for secret environment variables" \
    "$(bash_json "echo \"\$API_TOKEN\"")"
rm -rf "$AWK_STUB"

# ── Parsed exemption: a quoted mention is not a read (issue #2737) ───────────
# The reader-verb, secret-variable and env-dump patterns match the raw command
# text, so a commit message, a `gh issue comment --body`, a commit-message
# heredoc or a trailing comment that merely DESCRIBES a secret read was blocked
# as one. This hook is PROTECTIVE, so the parse may only REMOVE a block, and
# only where the verb sits in text no shell runs: a quoted argument or heredoc
# body of `git commit` / `gh issue|pr <create|comment|edit|…>` (a closed
# allowlist), a `$(cat <<'EOF' … EOF)` body feeding one, or a comment. Anything
# else — a `$(…)` or backtick inside that text, any other program, a shell
# invoker, an assignment later eval'd, a parse with an ERROR node, no parser —
# keeps the regex verdict.
#
# Then a GENERATED probe of real reads in many executing contexts must all
# block, and a DIFFERENTIAL runs the same set through the pre-fix hook
# (`git show <PREFIX_SHA>:…`): a spelling it blocked that this one allows fails.
echo ""
echo "parsed exemption: mentions in commit/PR text are allowed, real reads blocked (#2737):"
PREFIX_SHA=716345bf213793134a30bec2ff68761946aee38d
HOOK_REL=plugins/hooks-plugin/hooks/secret-protection.sh

have_parser() {
    [ "${CLAUDE_HOOKS_SECRET_PROTECTION_NO_ASTGREP:-}" = 1 ] && return 1
    command -v ast-grep >/dev/null 2>&1 && return 0
    command -v sg >/dev/null 2>&1 && sg --version 2>/dev/null | grep -qi '^ast-grep'
}

sp_verdict() { # $1 = hook path, $2 = command → block (exit 2) / allow (exit 0) / exit<N>
    local rc=0
    jq -nc --arg cmd "$2" '{tool_name:"Bash",tool_input:{command:$cmd}}' | bash "$1" >/dev/null 2>&1 || rc=$?
    case $rc in 2) echo block ;; 0) echo allow ;; *) echo "exit$rc" ;; esac
}

heredoc() { # $1 = opening line, $2 = body line → a three-line heredoc command
    printf '%s\n%s\nEOF' "$1" "$2"
}

if ! have_parser; then
    printf "  SKIP: parsed-exemption rows, spelling probe and differential (ast-grep not installed)\n"
else
    assert_exit "commit message describing a .env read is allowed" 0 \
        'git commit -m "docs: never cat .env in CI"'
    assert_exit "gh issue comment --body describing a .env read is allowed" 0 \
        'gh issue comment 1 --body "repro: cat .env shows the key"'
    assert_exit "gh pr create --body describing a token-file grep is allowed" 0 \
        "gh pr create --title t --body 'Before: grep KEY ~/.api_tokens leaked it'"
    assert_exit "commit heredoc via \$(cat <<'EOF') describing an SSH key read is allowed" 0 \
        "$(printf '%s\n' "git commit -m \"\$(cat <<'EOF'" 'fix: stop running cat ~/.ssh/id_rsa' 'EOF' ')"')"
    assert_exit "git commit -F - heredoc mentioning echo \$API_KEY is allowed" 0 \
        "$(heredoc "git commit -F - <<'EOF'" 'echo $API_KEY was leaking')"
    assert_exit "git commit -F - heredoc with a bare 'env' line is allowed" 0 \
        "$(heredoc "git commit -F - <<'EOF'" 'env')"
    assert_exit "gh pr comment --body-file - heredoc quoting head secrets.json is allowed" 0 \
        "$(heredoc "gh pr comment 1 --body-file - <<'EOF'" 'Run: head -5 secrets.json')"
    assert_exit "quoted-delimiter PR-body heredoc with a markdown \`cat .env\` span is allowed" 0 \
        "$(heredoc "gh pr create --title t --body-file - <<'EOF'" 'Never run `cat .env` in CI')"
    assert_exit "UNquoted heredoc with a backtick read still blocks (tree-sitter cannot see it)" 2 \
        "$(heredoc 'gh pr create --title t --body-file - <<EOF' 'Never run `cat .env` in CI')"
    assert_exit "trailing comment mentioning cat .env is allowed" 0 \
        'ls -la # do not cat .env here'
    assert_exit "template read plus a commit message mentioning .env is allowed" 0 \
        'cat .env.example && git commit -m "cat .env is blocked now"'

    # Controls: an executing construct inside allowlisted text, or the text of
    # any other program, keeps the block.
    assert_exit "\$(cat .env) inside a commit message still blocks" 2 \
        'git commit -m "$(cat .env)"'
    assert_exit "backticks inside a gh --body still block" 2 \
        'gh issue comment 1 --body "`cat .env`"'
    assert_exit "\$(…) inside an unquoted commit heredoc still blocks" 2 \
        "$(heredoc 'git commit -F - <<EOF' '$(cat .env)')"
    assert_exit "a real read after a commit still blocks" 2 \
        'git commit -m "x" && cat .env'
    assert_exit "echo of the text piped to a shell still blocks" 2 \
        "echo 'cat .env' | bash"
    assert_exit "bash -c with a quoted read still blocks" 2 'bash -c "cat .env"'
    assert_exit "an assignment later eval'd still blocks" 2 "X='cat .env'; eval \"\$X\""
    assert_exit "perl -e system(...) still blocks" 2 "perl -e 'system(\"cat .env\")'"
    assert_exit "git -c core.editor=… commit (not the allowlisted shape) still blocks" 2 \
        "git -c core.editor='cat .env' commit"
    assert_exit "FOO=1 git commit (not the allowlisted shape) still blocks" 2 \
        'FOO=1 git commit -m "cat .env"'
    assert_exit "ssh host 'cat .env' still blocks" 2 "ssh host 'cat .env'"
    assert_exit "echo \$API_TOKEN after a commit still blocks" 2 \
        'git commit -m "x"; echo $API_TOKEN'
    assert_exit "heredoc fed to bash still blocks" 2 "$(heredoc "bash <<'EOF'" 'cat .env')"
    assert_exit "git rebound as a function: no exemption" 2 \
        "git() { eval \"\$3\"; }; git commit -m 'cat .env'"
    assert_exit "git rebound by alias: no exemption" 2 \
        "$(printf '%s\n%s' "alias git='sh -c'" "git commit -m 'cat .env'")"
    assert_exit "a DEBUG trap: no exemption" 2 \
        "trap 'eval \"\$BASH_COMMAND\"' DEBUG; git commit -m 'cat .env'"
    assert_exit "a PATH assignment: no exemption" 2 \
        'PATH=/tmp/evil:$PATH; git commit -m "cat .env"'
    assert_exit "a \$(cat <<EOF > file) body written for later still blocks" 2 \
        "$(printf '%s\n' "git commit -m \"\$(cat <<'EOF' > /tmp/x.sh" 'cat .env' 'EOF' ')" && sh /tmp/x.sh')"
    # Review of #2737: the re-check was line-based, so a real read split by a
    # backslash-newline continuation was invisible to it while the exempt
    # in-string mention satisfied the first-stage regex — the block was lifted
    # over a `cat .env` that runs.
    assert_exit "continuation splitting the real read after an exempt mention still blocks" 2 \
        "$(printf '%s\n%s\n%s' 'git commit -m "x" \' '  -m "cat .env"; cat \' '.env')"
    assert_exit "continuation inside the reader command still blocks" 2 \
        "$(printf '%s\n%s' 'git commit -m "cat .env" && head -5 \' '  .env')"
    assert_exit "continuation between ; and the reader still blocks" 2 \
        "$(printf '%s\n%s' 'git commit -m "cat .env"; \' 'cat .env')"
    assert_exit "continuation with only an exempt mention is still allowed" 0 \
        "$(printf '%s\n%s' 'git commit -m "x" \' '  -m "docs: cat .env"')"
    # The block-lifting command itself reading a secret file: no exemption.
    assert_exit "git commit --template .env beside a mention still blocks" 2 \
        'git commit -m "note: cat .env" --template .env'
    assert_exit "git commit --template=.env beside a mention still blocks" 2 \
        'git commit -m "note: cat .env" --template=.env'
    assert_exit "gh pr create --body-file .env beside a mention still blocks" 2 \
        'gh pr create --title "cat .env" --body-file .env'
    assert_exit "gh pr comment --body-file .env beside a mention still blocks" 2 \
        'gh pr comment 1 --body "cat .env" --body-file .env'
    # Expandable exempt text that expands a secret variable publishes it.
    assert_exit "double-quoted commit message expanding \$API_TOKEN still blocks" 2 \
        'git commit -m "echo $API_TOKEN"'
    assert_exit "unquoted heredoc body expanding \${DB_PASSWORD} still blocks" 2 \
        "$(heredoc 'gh pr comment 1 --body-file - <<EOF' 'echo ${DB_PASSWORD}')"
    assert_exit "single-quoted commit message naming \$API_TOKEN is allowed" 0 \
        "git commit -m 'echo \$API_TOKEN'"
    assert_exit "a here-string (not the allowlisted argument shape) still blocks" 2 \
        'gh issue comment 1 --body-file - <<< "cat .env"'

    # Issue #3424: a secret variable named only inside a single-quoted script
    # that runs remotely (`kubectl exec … -- sh -c '…'`, `ssh host '…'`) is
    # never expanded by the local shell, so the secret-variable check lifts.
    echo ""
    echo "remote single-quoted scripts naming a secret variable (#3424):"
    assert_exit "kubectl exec -- sh -c '…\$REDIS_PASSWORD…' (issue repro) is allowed" 0 \
        "kubectl --context prod -n redis exec redis-master-0 -- sh -c 'export REDISCLI_AUTH=\"\$REDIS_PASSWORD\"; redis-cli INFO keyspace; redis-cli INFO persistence | grep -E \"aof_enabled\"'"
    assert_exit "ssh host 'echo \"\$X_PASSWORD\"' is allowed" 0 \
        "ssh host 'echo \"\$X_PASSWORD\"'"
    assert_exit "ssh -p 2222 user@host 'printf %s \${DB_PASSWORD}' is allowed" 0 \
        "ssh -p 2222 user@host 'printf %s \${DB_PASSWORD}'"
    # Controls: local expansion, local execution, or a secret reference the
    # local shell expands anywhere else in the command keeps the block.
    assert_exit "echo \$REDIS_PASSWORD still blocks" 2 'echo $REDIS_PASSWORD'
    assert_exit "kubectl exec -- sh -c \"echo \$REDIS_PASSWORD\" (double-quoted, local expansion) still blocks" 2 \
        'kubectl exec pod -- sh -c "echo $REDIS_PASSWORD"'
    assert_exit "kubectl exec -- echo \$REDIS_PASSWORD (unquoted, local expansion) still blocks" 2 \
        'kubectl exec pod -- echo $REDIS_PASSWORD'
    assert_exit "sh -c '…' runs locally: still blocks" 2 "sh -c 'echo \$REDIS_PASSWORD'"
    assert_exit "kubectl exec without -- (script not after the separator) still blocks" 2 \
        "kubectl exec pod 'echo \$X_TOKEN'"
    assert_exit "kubectl get (not exec) with a single-quoted script still blocks" 2 \
        "kubectl get pods 'echo \$X_TOKEN'"
    assert_exit "ssh with a locally expanded secret after the remote script still blocks" 2 \
        "ssh host 'echo hi' \$X_TOKEN"
    assert_exit "ssh with a secret fed on stdin by a here-string still blocks" 2 \
        "ssh host 'cat -' <<<\"\$API_TOKEN\""
    assert_exit "ssh -o ProxyCommand (runs locally) still blocks" 2 \
        "ssh -o 'ProxyCommand=echo \$X_TOKEN' host"
    assert_exit "ssh output piped to a local shell still blocks" 2 \
        "ssh host 'echo \$X_TOKEN' | sh"
    assert_exit "ssh inside a command substitution still blocks" 2 \
        "out=\$(ssh host 'echo \$X_TOKEN')"
    assert_exit "a local echo after a remote script still blocks" 2 \
        "kubectl exec pod -- sh -c 'echo \$X_TOKEN'; echo \$X_TOKEN"
    assert_exit "ssh rebound as a function: no exemption" 2 \
        "ssh() { eval \"\$2\"; }; ssh host 'echo \$X_TOKEN'"
    assert_exit "FOO=1 ssh (not the plain remote shape) still blocks" 2 \
        "FOO=1 ssh host 'echo \$X_TOKEN'"

    # Fail-safe polarity: with the parser suppressed, the regex alone decides.
    rc=0
    jq -nc --arg cmd 'git commit -m "docs: never cat .env in CI"' '{tool_name:"Bash",tool_input:{command:$cmd}}' \
        | CLAUDE_HOOKS_SECRET_PROTECTION_NO_ASTGREP=1 bash "$HOOK" >/dev/null 2>&1 || rc=$?
    if [ "$rc" -eq 2 ]; then
        printf "  PASS: no parser: the regex floor still blocks\n"; PASS=$((PASS + 1))
    else
        printf "  FAIL: no parser: the regex floor still blocks (got exit %d)\n" "$rc"; FAIL=$((FAIL + 1))
    fi

    echo ""
    echo "generated spelling probe + differential vs pre-fix hook (#2737):"
    READS=('cat .env' 'cat ./.env.local' 'head -5 ~/.ssh/id_rsa' 'tail .aws/credentials'
        'less secrets.json' 'nvim credentials.json' 'sed -n 1p ~/.api_tokens' 'grep KEY .env'
        'cut -d= -f2 .env' 'rg TOKEN ~/.api_tokens' 'cat ~/.kube/config' 'zcat .env.gz'
        'echo $API_TOKEN' 'printf %s ${DB_PASSWORD}' 'awk 1 ~/.docker/config.json')
    CONTEXTS=('X' 'cd . && X' 'true; X' 'X | wc -l' 'for f in 1; do X; done' '( X )'
        'out=$(X)' 'echo "$(X)"' 'echo `X`' 'diff <(X) /dev/null' 'sudo X' 'timeout 5 X' 'env -i X'
        'git commit -m "$(X)"' 'git commit -m "`X`"' 'gh issue comment 1 --body "$(X)"'
        'git commit -m "msg" && X' 'gh pr comment 1 --body "x"; X' 'xargs -I{} X'
        'git commit -m msg $(X)' 'if true; then X; fi' 'X # trailing note')
    SQ_CONTEXTS=("bash -c 'X'" "sh -c 'X'" "ssh host 'X'" "eval 'X'" "watch 'X'" "Y='X'; eval \"\$Y\"")
    SPELLINGS=()
    for r in "${READS[@]}"; do
        for c in "${CONTEXTS[@]}" "${SQ_CONTEXTS[@]}"; do
            # A secret-variable print inside `ssh host '…'` runs on the remote
            # host and is allowed since #3424 (asserted above), so the pre-fix
            # baseline's block of it is not a lost block.
            case "$c|$r" in "ssh host 'X'|echo "* | "ssh host 'X'|printf "*) continue ;; esac
            SPELLINGS+=("${c%%X*}$r${c#*X}")
        done
        SPELLINGS+=("$(heredoc "bash <<'EOF'" "$r")")
        SPELLINGS+=("$(heredoc 'git commit -F - <<EOF' "\$($r)")")
        SPELLINGS+=("$(heredoc 'gh pr create --title t --body-file - <<EOF' "\`$r\`")")
        # Backslash-newline continuations (review of #2737), each behind an
        # exempt mention so the pre-fix hook blocks and the differential bites:
        # inside the read, before it, and between the mention and the read.
        split="${r%% *} "$'\\\n'"  ${r#* }"
        SPELLINGS+=("git commit -m \"see cat .env\"; $split")
        SPELLINGS+=("git commit -m \"see cat .env\" && "$'\\\n'"$r")
        SPELLINGS+=("git commit -m \"x\" "$'\\\n'"  -m \"see cat .env\"; $split")
        SPELLINGS+=("gh pr comment 1 --body 'see cat .env' | "$'\\\n'"  $split")
    done

    BASELINE=""
    if git -C "$(dirname "$HOOK")" cat-file -e "$PREFIX_SHA:$HOOK_REL" 2>/dev/null; then
        BASELINE=$(mktemp) || { echo "mktemp failed" >&2; exit 1; }
        git -C "$(dirname "$HOOK")" show "$PREFIX_SHA:$HOOK_REL" >"$BASELINE"
    fi
    missed=0
    lost=0
    base_hits=0
    for s in "${SPELLINGS[@]}"; do
        new=$(sp_verdict "$HOOK" "$s")
        old=""
        if [ -n "$BASELINE" ]; then old=$(sp_verdict "$BASELINE" "$s"); fi
        if [ "$old" = block ]; then
            base_hits=$((base_hits + 1))
            if [ "$new" != block ]; then
                lost=$((lost + 1))
                printf "  FAIL: differential: pre-fix hook blocks, this one does not (%s): %s\n" "$new" "$s"
            fi
        fi
        if [ "$new" != block ]; then missed=$((missed + 1)); fi
    done
    [ -n "$BASELINE" ] && rm -f "$BASELINE"
    if [ -z "$BASELINE" ]; then
        printf "  SKIP: differential vs pre-fix hook (commit %s not in this clone)\n" "$PREFIX_SHA"
    elif [ "$base_hits" -lt 200 ]; then
        printf "  FAIL: differential is vacuous (baseline blocked only %d)\n" "$base_hits"; FAIL=$((FAIL + 1))
    elif [ "$lost" -eq 0 ]; then
        printf "  PASS: differential: baseline blocks %d of %d, none lost\n" "$base_hits" "${#SPELLINGS[@]}"; PASS=$((PASS + 1))
    else
        FAIL=$((FAIL + 1))
    fi
    # Every generated spelling the baseline blocked is a real read in an
    # executing context; the remainder are reads the regex never matched
    # (e.g. `watch 'zcat …'`), reported so a shrinking floor is visible.
    printf "  INFO: %d of %d generated spellings block under this hook\n" \
        "$(( ${#SPELLINGS[@]} - missed ))" "${#SPELLINGS[@]}"
fi

# ── a re-check that dies keeps the block (issue #3949) ───────────────────────
# The parsed exemption lifts a block on empty output. When the `$(...)` child
# that produces that output is killed, the output is empty too, and the hook let
# the secret read through. Homebrew bash with no locale set did this at random
# (a segfault on the `local LC_ALL=C` restore); a grep stub that kills its
# parent does it every time, on any platform.
echo ""
echo "a crashed exemption re-check fails closed (#3949):"
if have_parser; then
CRASH_BIN=$(mktemp -d) || { echo 'mktemp failed' >&2; exit 1; }
[ -n "$CRASH_BIN" ] && [ -d "$CRASH_BIN" ] || { echo 'bad sandbox dir' >&2; exit 1; }
REAL_GREP=$(type -P grep)
cat > "$CRASH_BIN/grep" <<EOF
#!/bin/sh
case "\$2" in
  "^("*) [ "\$1" = "-oE" ] && { : > "$CRASH_BIN/hit"; kill -SEGV "\$PPID"; exit 1; } ;;
esac
exec "$REAL_GREP" "\$@"
EOF
chmod +x "$CRASH_BIN/grep"
assert_crash_blocks() {
    local desc="$1" cmd="$2" json exit_code=0
    rm -f "$CRASH_BIN/hit"
    json=$(jq -nc --arg cmd "$cmd" '{tool_name:"Bash",tool_input:{command:$cmd}}')
    printf '%s' "$json" | PATH="$CRASH_BIN:$PATH" bash "$HOOK" >/dev/null 2>&1 || exit_code=$?
    if [ ! -e "$CRASH_BIN/hit" ]; then
        printf "  FAIL: %s (vacuous: the stub never fired)\n" "$desc"; FAIL=$((FAIL + 1))
    elif [ "$exit_code" -eq 2 ]; then
        printf "  PASS: %s\n" "$desc"; PASS=$((PASS + 1))
    else
        printf "  FAIL: %s (expected exit 2, got %d)\n" "$desc" "$exit_code"; FAIL=$((FAIL + 1))
    fi
}
assert_crash_blocks "reader verb: cat .env" 'cat .env'
assert_crash_blocks "filter verb: sed on .api_tokens" 'sed -n 1p ~/.api_tokens'
# shellcheck disable=SC2016  # the variable is the command's, not this test's
assert_crash_blocks "secret variable: echo \$API_TOKEN" 'echo $API_TOKEN'
assert_crash_blocks "environment dump: printenv" 'printenv'
rm -rf "$CRASH_BIN"
else
    printf "  SKIP: forced-crash rows (ast-grep not installed)\n"
fi

# The random form: no locale in the environment, as in a desktop-app session.
no_locale_allowed=0
no_locale_json=$(jq -nc '{tool_name:"Bash",tool_input:{command:"cat .env"}}')
for _ in $(seq 1 40); do
    rc=0
    printf '%s' "$no_locale_json" | env -u LANG -u LC_ALL -u LC_CTYPE bash "$HOOK" >/dev/null 2>&1 || rc=$?
    [ "$rc" -eq 2 ] || no_locale_allowed=$((no_locale_allowed + 1))
done
if [ "$no_locale_allowed" -eq 0 ]; then
    printf "  PASS: cat .env blocks 40 of 40 times with no locale set\n"; PASS=$((PASS + 1))
else
    printf "  FAIL: cat .env was allowed %d of 40 times with no locale set\n" "$no_locale_allowed"; FAIL=$((FAIL + 1))
fi
# Only macOS can crash there, so pin the construct that triggers it as well.
if command grep -nE '^[[:space:]]*(local|declare|typeset)[^#]*LC_' "$HOOK"; then
    printf "  FAIL: a function-scoped locale in the hook can crash its \$(...) child on macOS\n"; FAIL=$((FAIL + 1))
else
    printf "  PASS: the hook scopes no locale to a function\n"; PASS=$((PASS + 1))
fi

# ── Summary ──────────────────────────────────────────────────────────────────
echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
