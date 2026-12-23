#!/usr/bin/env bash
# upstream-pr-preflight.sh -- mechanical checks before opening or updating a
# pull request against a repository you do not own.
#
# Every check reads the branch as it will be submitted: `git diff BASE...HEAD`
# (three dots, from the merge-base), never the working tree. Each finding is a
# CANDIDATE for the agent to judge, not a verdict; the skill body says which
# findings need a rewrite and which need only a second look.
#
# Checks (section names in the output):
#   COMMITS     the commits and diff size the PR will carry (wrong-branch
#               content, oversized PRs)
#   BASE        merge-base is the tip of BASE; CONTRIBUTING names another branch
#   ISSUE_FIRST CONTRIBUTING demands a linked issue and the body has none
#   EOL         files whose diff shrinks under --ignore-cr-at-eol (CRLF churn)
#   LAYER       added lines in shared directories matching platform patterns
#   NAMES       added lines in shared directories naming products or boards
#   COMMENTS    added comment lines carrying speculative or meta phrasing
#   CLAIMS      `backticked` names in the PR body that the diff never mentions;
#               names that are the base branch or occur in the branch's or
#               the base's .github/workflows/*.yml|yaml are listed as CONTEXT_NAME and
#               do not count
#   OPEN_PRS    (online) your open PRs in the repo, and how many have no reply
#
# Config (--config, optional): an INI-style file, one value per line.
#   [shared]          path prefixes of device- or platform-independent code
#   [layer]           ERE patterns that must not appear in added shared lines
#   [names]           ERE patterns for product/board/chip names
#   [names_from_dirs] directories whose child directory names are names too
#   [phrases]         extra comment phrases (ERE, case-insensitive)
# Lines starting with `;` and blank lines are ignored (`#` is not a comment,
# so a pattern may start with it). Without [shared], LAYER and NAMES are
# skipped (reported SKIPPED, not OK). Example: ../fixtures/ironos.ini.
#
# Output: KEY=VALUE inside === SECTION === delimiters, then STATUS=OK|WARN|ERROR,
# ISSUE_COUNT=, and REASON= when not OK (.claude/rules/structured-script-output.md).
# Exit 0 for OK or WARN, 2 for usage or git errors.

set -uo pipefail

BASE=""
BODY=""
CONFIG=""
CONTRIBUTING=""
REPO=""
MAX_LINES=400
MAX_OPEN=2
ONLINE=1

usage() {
    cat <<'EOF'
Usage: upstream-pr-preflight.sh --base <ref> [--body <file>] [--config <file>]
         [--contributing <file>] [--repo <owner/repo>] [--max-lines N]
         [--max-open N] [--offline]
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --base) BASE="${2:-}"; shift 2 ;;
        --body) BODY="${2:-}"; shift 2 ;;
        --config) CONFIG="${2:-}"; shift 2 ;;
        --contributing) CONTRIBUTING="${2:-}"; shift 2 ;;
        --repo) REPO="${2:-}"; shift 2 ;;
        --max-lines) MAX_LINES="${2:-}"; shift 2 ;;
        --max-open) MAX_OPEN="${2:-}"; shift 2 ;;
        --offline) ONLINE=0; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "ERROR: unknown argument: $1" >&2; usage >&2; exit 2 ;;
    esac
done

die() { echo "STATUS=ERROR"; echo "ISSUE_COUNT=1"; echo "REASON=$1"; exit 2; }

[ -n "$BASE" ] || die "--base is required"
git rev-parse --git-dir >/dev/null 2>&1 || die "not inside a git repository"
git rev-parse --verify --quiet "$BASE^{commit}" >/dev/null || die "base ref not found: $BASE"
for f in "$BODY" "$CONFIG" "$CONTRIBUTING"; do
    [ -z "$f" ] || [ -r "$f" ] || die "file not readable: $f"
done

ISSUES=0
declare -a REASONS=()
warn() { ISSUES=$((ISSUES + 1)); REASONS+=("$1"); }

# cfg SECTION -- the values of one config section, one per line.
cfg() {
    [ -n "$CONFIG" ] || return 0
    awk -v want="[$1]" '
        /^[[:space:]]*(;|$)/ { next }
        /^\[/ { cur = $0; next }
        cur == want { sub(/^[[:space:]]+/, ""); sub(/[[:space:]]+$/, ""); print }
    ' "$CONFIG"
}

RANGE="$BASE...HEAD"

# added_lines -- "path<TAB>line" for every line the PR adds.
added_lines() {
    git diff -U0 --no-color --no-ext-diff "$RANGE" | awk '
        /^\+\+\+ / { path = substr($0, 7); next }
        /^\+/ { print path "\t" substr($0, 2) }
    '
}
ADDED="$(added_lines)"

# --- COMMITS -----------------------------------------------------------------
echo "=== COMMITS ==="
commits="$(git log --format='%h %s' "$BASE..HEAD")"
ncommits=0
[ -n "$commits" ] && ncommits="$(wc -l <<<"$commits" | tr -d ' ')"
changed="$(git diff --numstat "$RANGE" | awk '{ a += $1; d += $2 } END { print a + d + 0 }')"
echo "COMMIT_COUNT=$ncommits"
echo "LINES_CHANGED=$changed"
[ -n "$commits" ] && sed 's/^/  - COMMIT=/' <<<"$commits"
if [ "$ncommits" -eq 0 ]; then
    warn "no commits between $BASE and HEAD"
elif [ "$changed" -gt "$MAX_LINES" ]; then
    warn "diff is $changed lines (limit $MAX_LINES); split or confirm"
fi
echo "=== END COMMITS ==="

# --- BASE --------------------------------------------------------------------
echo "=== BASE ==="
mb="$(git merge-base "$BASE" HEAD)"
tip="$(git rev-parse "$BASE^{commit}")"
behind="$(git rev-list --count "$mb..$tip")"
echo "BEHIND_BASE=$behind"
[ "$behind" -eq 0 ] || warn "branch is $behind commits behind $BASE; rebase"
if [ -n "$CONTRIBUTING" ]; then
    named="$(grep -oiE '(against|target|into|base[d]? on)[^.]{0,20}`?(develop|dev|next|staging)`?' "$CONTRIBUTING" \
        | grep -oiE '(develop|dev|next|staging)' | head -n1 | tr '[:upper:]' '[:lower:]' || true)"
    echo "CONTRIBUTING_BRANCH=${named:-none}"
    if [ -n "$named" ] && [ "${BASE##*/}" != "$named" ]; then
        warn "CONTRIBUTING asks for PRs against '$named', base is '$BASE'"
    fi
fi
echo "=== END BASE ==="

# --- ISSUE_FIRST -------------------------------------------------------------
echo "=== ISSUE_FIRST ==="
if [ -z "$CONTRIBUTING" ]; then
    echo "RESULT=SKIPPED"
elif grep -qiE 'issue[- ]first|must (reference|link)[^.]{0,30}issue|linked issue|open an issue (first|before)' "$CONTRIBUTING"; then
    if [ -n "$BODY" ] && grep -qiE '(fix(es|ed)?|close[sd]?|resolve[sd]?)[[:space:]]+([a-z0-9_.-]+/[a-z0-9_.-]+)?#[0-9]+' "$BODY"; then
        echo "RESULT=LINKED"
    else
        echo "RESULT=MISSING"
        warn "CONTRIBUTING requires a linked issue; body has no Fixes/Closes #N"
    fi
else
    echo "RESULT=NOT_REQUIRED"
fi
echo "=== END ISSUE_FIRST ==="

# --- EOL ---------------------------------------------------------------------
echo "=== EOL ==="
eol="$(LC_ALL=C join -t $'\t' -a 1 -e 0 -o 0,1.2,2.2 \
    <(git diff --numstat "$RANGE" | awk -F'\t' '{ print $3 "\t" $1 + $2 }' | LC_ALL=C sort) \
    <(git diff --numstat --ignore-cr-at-eol "$RANGE" | awk -F'\t' '{ print $3 "\t" $1 + $2 }' | LC_ALL=C sort) \
    | awk -F'\t' '$2 != $3 { print $1 "\t" $2 "\t" $3 }')"
neol=0
[ -n "$eol" ] && neol="$(wc -l <<<"$eol" | tr -d ' ')"
echo "EOL_CHURN_FILES=$neol"
if [ "$neol" -gt 0 ]; then
    awk -F'\t' '{ printf "  - FILE=%s LINES=%s WITHOUT_CR=%s\n", $1, $2, $3 }' <<<"$eol"
    warn "$neol file(s) change line endings; restore CRLF"
fi
echo "=== END EOL ==="

# shared_added -- added lines whose path starts with a [shared] prefix.
mapfile -t SHARED < <(cfg shared)
shared_added() {
    [ -n "$ADDED" ] || return 0
    local p
    for p in "${SHARED[@]}"; do
        awk -F'\t' -v p="$p" 'index($1, p) == 1' <<<"$ADDED"
    done | sort -u
}

# scan SECTION LABEL PATTERNS... -- grep shared added lines for any pattern.
scan() {
    local section="$1" label="$2"; shift 2
    echo "=== $section ==="
    if [ "${#SHARED[@]}" -eq 0 ] || [ "$#" -eq 0 ]; then
        echo "RESULT=SKIPPED"
        echo "=== END $section ==="
        return
    fi
    local lines pat hits n=0
    lines="$(shared_added)"
    for pat in "$@"; do
        [ -n "$lines" ] || break
        hits="$(awk -F'\t' -v re="$pat" '$2 ~ re { print $1 "\t" $2 }' <<<"$lines")"
        [ -n "$hits" ] || continue
        while IFS=$'\t' read -r path text; do
            n=$((n + 1))
            printf '  - FILE=%s PATTERN=%s TEXT=%.120s\n' "$path" "$pat" "$(sed 's/^[[:space:]]*//' <<<"$text")"
        done <<<"$hits"
    done
    echo "HITS=$n"
    [ "$n" -eq 0 ] || warn "$n added line(s) in shared code match $label patterns"
    echo "=== END $section ==="
}

mapfile -t LAYER < <(cfg layer)
scan LAYER layer "${LAYER[@]}"

mapfile -t NAMES < <(cfg names)
while read -r d; do
    [ -n "$d" ] && [ -d "$d" ] || continue
    for sub in "$d"/*/; do
        [ -d "$sub" ] || continue
        NAMES+=("$(basename "$sub")")
    done
done < <(cfg names_from_dirs)
scan NAMES name "${NAMES[@]}"

# --- COMMENTS ----------------------------------------------------------------
echo "=== COMMENTS ==="
PHRASES=(
    'best[- ]effort' 'assum(e|es|ed|ption)' 'mirrors' 'note the' 'TODO.*(tune|verify|hardware|confirm)'
    'deliberate(ly)?' 'for (future|now)' 'should (probably|maybe)' 'not sure' 'might need'
    'structurally' 'as (requested|discussed)' 'this (change|PR|commit)'
)
mapfile -t -O "${#PHRASES[@]}" PHRASES < <(cfg phrases)
comment_lines="$( [ -n "$ADDED" ] && awk -F'\t' '
    { t = $2; sub(/^[[:space:]]+/, "", t) }
    t ~ /^(\/\/|\/\*|\*|#|--|;|<!--)/ { print $1 "\t" t }
' <<<"$ADDED" )"
nc=0
if [ -n "$comment_lines" ]; then
    for pat in "${PHRASES[@]}"; do
        hits="$(awk -F'\t' -v re="$pat" 'tolower($2) ~ tolower(re) { print $1 "\t" $2 }' <<<"$comment_lines")"
        [ -n "$hits" ] || continue
        while IFS=$'\t' read -r path text; do
            nc=$((nc + 1))
            printf '  - FILE=%s PHRASE=%s TEXT=%.120s\n' "$path" "$pat" "$text"
        done <<<"$hits"
    done
fi
echo "HITS=$nc"
[ "$nc" -eq 0 ] || warn "$nc added comment line(s) carry speculative or meta phrasing"
echo "=== END COMMENTS ==="

# --- CLAIMS ------------------------------------------------------------------
echo "=== CLAIMS ==="
if [ -z "$BODY" ]; then
    echo "RESULT=SKIPPED"
else
    diff_text="$(git diff --no-color "$RANGE")"
    base_name="${BASE##*/}"
    nmiss=0
    nctx=0
    while read -r tok; do
        [ -n "$tok" ] || continue
        # Strip call parens and a trailing line number: `foo()` -> foo, `a.c:12` -> a.c.
        core="${tok%%(*}"
        [[ "$core" =~ ^(.*):[0-9]+$ ]] && core="${BASH_REMATCH[1]}"
        [ "${#core}" -ge 3 ] || continue
        grep -qF -- "$core" <<<"$diff_text" && continue
        # Context, not a claim: the base branch, or a name the CI config uses
        # (job, image, tool). Read from HEAD, the branch as submitted, and from
        # the base, which may have gained workflows since the branch was cut.
        if [ "$core" = "$base_name" ]; then
            nctx=$((nctx + 1))
            echo "  - CONTEXT_NAME=$tok SOURCE=base"
        elif git grep -qF -- "$core" HEAD "$BASE" -- ':(top).github/workflows/*.yml' ':(top).github/workflows/*.yaml' 2>/dev/null; then
            nctx=$((nctx + 1))
            echo "  - CONTEXT_NAME=$tok SOURCE=workflow"
        else
            nmiss=$((nmiss + 1))
            echo "  - NOT_IN_DIFF=$tok"
        fi
    done < <(grep -v '^```' "$BODY" | grep -oE '`[^` ]{1,80}`' | tr -d '`' | sort -u)
    echo "MISSING=$nmiss"
    echo "CONTEXT=$nctx"
    [ "$nmiss" -eq 0 ] || warn "$nmiss name(s) in the body do not appear in the diff; check each claim"
fi
echo "=== END CLAIMS ==="

# --- OPEN_PRS ----------------------------------------------------------------
echo "=== OPEN_PRS ==="
if [ "$ONLINE" -eq 0 ] || [ -z "$REPO" ] || ! command -v gh >/dev/null 2>&1; then
    echo "RESULT=SKIPPED"
else
    open="$(gh api -X GET search/issues -f q="repo:$REPO is:pr is:open author:@me" --jq '.total_count' 2>/dev/null || echo "")"
    silent="$(gh api -X GET search/issues -f q="repo:$REPO is:pr is:open author:@me comments:0 review:none" --jq '.total_count' 2>/dev/null || echo "")"
    if [ -z "$open" ]; then
        echo "RESULT=UNAVAILABLE"
    else
        echo "OPEN=$open"
        echo "NO_RESPONSE=${silent:-unknown}"
        [ "$open" -le "$MAX_OPEN" ] || warn "$open of your PRs are already open in $REPO (${silent:-?} without a reply); wait or combine"
    fi
fi
echo "=== END OPEN_PRS ==="

# --- summary -----------------------------------------------------------------
if [ "$ISSUES" -eq 0 ]; then
    echo "STATUS=OK"
    echo "ISSUE_COUNT=0"
else
    echo "STATUS=WARN"
    echo "ISSUE_COUNT=$ISSUES"
    reason="$(printf '%s; ' "${REASONS[@]}")"
    echo "REASON=${reason%; }"
fi
exit 0
