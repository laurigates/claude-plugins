#!/usr/bin/env bash
# prose-check.sh -- run the house prose rubric over a draft and roll the three
# layers up into one structured report.
#
# THE THREE LAYERS AND WHY EACH EXISTS
#
#   vale    token shapes, doc metrics, markdown scoping. Gets code/table/heading
#           skipping for free from its markdown parser. Cannot express ordinal
#           position ("No scopes select by ordinal position" --
#           docs.vale.sh/topics/scopes), which is why it is not the only layer.
#   harper  grammar and readability. Independent of vale, and the only layer
#           that reports sentence length with its own segmenter.
#   script  paragraph-final position + tic shape, and the TL;DR footer -- the
#           part vale structurally cannot do.
#   model   "is this actually a chiasmus?" Irreducibly judgment; not automated.
#
# EVERYTHING THIS EMITS IS A CANDIDATE, NOT A VERDICT. The point of the
# deterministic layers is to narrow the candidate set so model judgment is spent
# on a handful of flagged sentences rather than on re-reading a whole document.
# A hedge that carries real uncertainty is a true negative that still appears
# here. See the skill body.
#
# Installs missing tools: a missing or too-old vale or harper-cli is fetched by
# install-prose-tools.sh (pinned GitHub release into ~/.local/bin) before the
# run. PROSE_CHECK_AUTO_INSTALL=0 turns that off. Degrades rather than fails:
# a tool that is still missing (offline, unsupported platform), or a missing
# uv, is reported as AVAILABLE=false with the other layers still running.
#
# Output: KEY=VALUE inside === SECTION === delimiters, per
# .claude/rules/structured-script-output.md.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# scripts/ -> prose-check/ -> skills/ -> plugins/prose-plugin/
PLUGIN_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
STYLES_DIR="$PLUGIN_ROOT/styles"

KIND="doc"
STRICT=0
VALE_CONFIG=""
VALE_FALLBACK=""
LONG_WORDS=40
declare -a FILES=()

usage() {
    cat <<'USAGE'
Usage: prose-check.sh [OPTIONS] FILE...

  --kind doc|answer|ticket|email|letter
                             what the draft is (default: doc)
                             `answer` adds the TL;DR (ELI5) footer check
                             `ticket` runs the house rules only: no write-good,
                             proselint, AI-tell or harper hits
                             `email` scores only the author's own text: skips
                             the leading header block, the "On ... wrote:"
                             attribution, `>` lines, and the `-- ` signature
                             `letter` scores prose written TO A PERSON: keeps
                             the three tics and the defect rules, drops the
                             terseness rules (Filler, Hedge, So, TooWordy),
                             which in that register flag the warmth
  --config PATH              vale config (default: <plugin>/styles/.vale.ini)
  --long-words N             paragraph-final sentence word threshold (default: 40)
  --strict                   exit 1 when any candidate is found
  -h, --help                 this message
USAGE
}

while [ $# -gt 0 ]; do
    case "$1" in
        --kind) KIND="${2:-doc}"; shift 2 ;;
        --config) VALE_CONFIG="${2:-}"; shift 2 ;;
        --long-words) LONG_WORDS="${2:-40}"; shift 2 ;;
        --strict) STRICT=1; shift ;;
        -h|--help) usage; exit 0 ;;
        --) shift; while [ $# -gt 0 ]; do FILES+=("$1"); shift; done ;;
        -*) echo "unknown option: $1" >&2; usage >&2; exit 2 ;;
        *) FILES+=("$1"); shift ;;
    esac
done

if [ ${#FILES[@]} -eq 0 ]; then
    usage >&2
    exit 2
fi

# resolve_tool NAME -- print an invocable path for NAME, or nothing.
#
# PATH alone is not enough here. mise installs vale and harper-ls behind shims
# that are only on PATH in a mise-ACTIVATED shell, and a hook shell is not one:
# in a bare environment `command -v vale` finds nothing while
# ~/.local/share/mise/shims/vale runs fine (verified: `vale version 3.18.0` from
# an empty env). Without this fallback the hook would report VALE_AVAILABLE=false
# on a machine where vale is installed and working -- a visibly degraded run
# rather than a wrong one, but degraded for no reason.
#
# PATH still wins, so an explicitly-chosen binary is never overridden.
resolve_tool() {
    local name="$1" candidate
    if command -v "$name" >/dev/null 2>&1; then
        command -v "$name"
        return
    fi
    for candidate in \
        "${PROSE_TOOLS_BIN:-$HOME/.local/bin}/$name" \
        "${MISE_DATA_DIR:-$HOME/.local/share/mise}/shims/$name" \
        "$HOME/.local/share/mise/shims/$name" \
        /opt/homebrew/bin/"$name" \
        /usr/local/bin/"$name"; do
        if [ -x "$candidate" ]; then
            printf '%s\n' "$candidate"
            return
        fi
    done
}

VALE_BIN="$(resolve_tool vale)"
HARPER_BIN="$(resolve_tool harper-cli)"

# Auto-install. The installer re-finds each tool, keeps one at or above its
# minimum version, and otherwise downloads the pinned release; it prints
# <TOOL>_BIN=, <TOOL>_ACTION= and <TOOL>_REASON= lines that are read here.
# A failed install keeps whatever resolve_tool found (an older binary still
# beats a skipped layer) and reports the reason in the tool's section.
VALE_INSTALL=""
HARPER_INSTALL=""
VALE_INSTALL_REASON=""
HARPER_INSTALL_REASON=""
if [ "${PROSE_CHECK_AUTO_INSTALL:-1}" != "0" ]; then
    declare -a wanted_tools=(vale)
    [ "$KIND" = "ticket" ] || wanted_tools+=(harper)
    install_out="$(bash "$SCRIPT_DIR/install-prose-tools.sh" "${wanted_tools[@]}" 2>/dev/null)"
    install_field() { printf '%s\n' "$install_out" | sed -n "s/^$1=//p" | head -1; }
    installed_bin="$(install_field VALE_BIN)"
    VALE_BIN="${installed_bin:-$VALE_BIN}"
    installed_bin="$(install_field HARPER_BIN)"
    HARPER_BIN="${installed_bin:-$HARPER_BIN}"
    VALE_INSTALL="$(install_field VALE_ACTION)"
    HARPER_INSTALL="$(install_field HARPER_ACTION)"
    VALE_INSTALL_REASON="$(install_field VALE_REASON)"
    HARPER_INSTALL_REASON="$(install_field HARPER_REASON)"
fi

for f in "${FILES[@]}"; do
    if [ ! -f "$f" ]; then
        echo "=== PROSE CHECK ==="
        echo "STATUS=ERROR"
        echo "ISSUE_COUNT=1"
        echo "ISSUES:"
        echo "  - SEVERITY=ERROR TYPE=missing_file FILE=$f MSG=not a readable file"
        echo "=== END PROSE CHECK ==="
        exit 1
    fi
done

# ------------------------------------------------------------ email mode -----
#
# `--kind email` (issue #3740): a mail draft carries text the author did not
# write -- the RFC 822 header block, the "On <date>, X wrote:" attribution, the
# `>`-quoted message, and the signature after a `-- ` delimiter. Scored as
# prose, the header block reads as one long final sentence and the quote as
# long sentences. Each draft is copied with those lines BLANKED (not deleted),
# so every layer reports the draft's own line numbers, and the copy's path is
# mapped back to the draft's path in the output. Explicit only: no other kind,
# and no call that omits --kind, takes this path.
declare -a SCAN_FILES=("${FILES[@]}")
EMAIL_TMP=""
VALE_TMP=""
trap 'rm -rf ${EMAIL_TMP:+"$EMAIL_TMP"} ${VALE_TMP:+"$VALE_TMP"}' EXIT
if [ "$KIND" = "email" ]; then
    EMAIL_TMP="$(mktemp -d "${TMPDIR:-/tmp}/prose-check-email.XXXXXX")" || EMAIL_TMP=""
    if [ -z "$EMAIL_TMP" ] || [ ! -d "$EMAIL_TMP" ]; then
        echo "=== PROSE CHECK ==="
        echo "STATUS=ERROR"
        echo "REASON=email_tmp: could not create a temp dir for the stripped draft"
        echo "ISSUE_COUNT=1"
        echo "ISSUES:"
        echo "  - SEVERITY=ERROR TYPE=email_tmp MSG=could not create a temp dir for the stripped draft"
        echo "=== END PROSE CHECK ==="
        exit 1
    fi
    for i in "${!FILES[@]}"; do
        # One subdir per file keeps the basename (vale picks its format from
        # the extension) without two same-named drafts colliding.
        mkdir -p "$EMAIL_TMP/$i"
        stripped="$EMAIL_TMP/$i/$(basename "${FILES[$i]}")"
        awk '
            { sub(/\r$/, "") }
            # Signature: everything from a "-- " delimiter line to EOF.
            in_sig { print ""; next }
            $0 == "-- " { in_sig = 1; print ""; next }
            # Leading header block: "Name: value" lines up to the first blank
            # line, with folded continuation lines (leading whitespace).
            NR == 1 && /^[A-Za-z][A-Za-z0-9-]*:([ \t]|$)/ { in_hdr = 1 }
            in_hdr && /^[ \t]*$/ { in_hdr = 0 }
            in_hdr { print ""; next }
            # Attribution line and quoted text.
            /^On .+ wrote:[ \t]*$/ { print ""; next }
            /^>/ { print ""; next }
            { print }
        ' "${FILES[$i]}" > "$stripped"
        SCAN_FILES[i]="$stripped"
    done
fi

# unmap TEXT -- replace each stripped copy's path with its draft's path.
unmap() {
    local text="$1" i
    if [ -n "$EMAIL_TMP" ]; then
        for i in "${!FILES[@]}"; do
            text="${text//"${SCAN_FILES[$i]}"/"${FILES[$i]}"}"
        done
    fi
    printf '%s' "$text"
}

total_issues=0

# ---------------------------------------------------------------- vale -------
#
# Config selection. `.vale.ini` declares the write-good, proselint and
# AvoidAIWriting packages, which vale fetches over the network. With one absent
# vale refuses to run at all rather than running the rules it does have.
#
# `vale sync` runs when a package is absent, and when the `Packages` line is not
# the one last synced: a version bump leaves the old directory in place, so
# presence alone would keep the old rules for good. When the sync fails, the run
# uses what is on disk: the old packages, the full config without
# AvoidAIWriting, or the House rules alone. The House layer encodes the actual
# rubric, so an offline run still checks the thing that matters.
echo "=== VALE ==="
if [ -z "$VALE_BIN" ]; then
    echo "VALE_AVAILABLE=false"
    [ -n "$VALE_INSTALL" ] && echo "VALE_INSTALL=$VALE_INSTALL"
    [ -n "$VALE_INSTALL_REASON" ] && echo "VALE_INSTALL_REASON=$VALE_INSTALL_REASON"
    echo "MSG=vale not available and not installed; run scripts/install-prose-tools.sh vale. Skipped."
    echo "STATUS=OK"
    echo "ISSUE_COUNT=0"
else
    echo "VALE_AVAILABLE=true"
    echo "VALE_BIN=$VALE_BIN"
    [ -n "$VALE_INSTALL" ] && echo "VALE_INSTALL=$VALE_INSTALL"
    echo "VALE_VERSION=$("$VALE_BIN" --version 2>/dev/null | head -1 | tr -d '\n')"

    # `letter` selects a config that drops the terseness rules; every other kind
    # shares the default one. Each has its own offline fallback, because falling
    # a letter back to house-only.vale.ini would re-enable the two House rules
    # letter.vale.ini exists to switch off.
    #
    # A `ticket` runs the House rules alone, by choice and not as a fallback
    # (#4249): general style hits on PR and issue bodies led to no edits.
    if [ -z "$VALE_CONFIG" ] && [ "$KIND" = "ticket" ]; then
        VALE_CONFIG="$STYLES_DIR/house-only.vale.ini"
        echo "VALE_CONFIG=$VALE_CONFIG"
        echo "VALE_PACKAGES=house-only"
    elif [ -z "$VALE_CONFIG" ]; then
        if [ "$KIND" = "letter" ]; then
            VALE_CONFIG="$STYLES_DIR/letter.vale.ini"
            VALE_FALLBACK="$STYLES_DIR/letter-house-only.vale.ini"
        else
            VALE_CONFIG="$STYLES_DIR/.vale.ini"
            VALE_FALLBACK="$STYLES_DIR/house-only.vale.ini"
        fi
        packages="house+write-good+proselint+avoid-ai-writing"
        packages_stale=false
        base_present=true
        [ -d "$STYLES_DIR/write-good" ] && [ -d "$STYLES_DIR/proselint" ] || base_present=false
        stamp="$STYLES_DIR/.synced-packages"
        wanted="$(grep '^Packages' "$VALE_CONFIG")"
        if [ "$base_present" = false ] || [ ! -d "$STYLES_DIR/AvoidAIWriting" ] \
            || [ "$(cat "$stamp" 2>/dev/null)" != "$wanted" ]; then
            if "$VALE_BIN" --config "$VALE_CONFIG" sync >/dev/null 2>&1; then
                printf '%s\n' "$wanted" > "$stamp" 2>/dev/null
            elif [ "$base_present" = true ] && [ -d "$STYLES_DIR/AvoidAIWriting" ]; then
                packages_stale=true
            elif [ "$base_present" = true ] \
                && VALE_TMP="$(mktemp -d "${TMPDIR:-/tmp}/prose-check-vale.XXXXXX")" && [ -d "$VALE_TMP" ]; then
                {
                    printf 'StylesPath = %s\n' "$STYLES_DIR"
                    grep -v -e '^StylesPath' -e '^Packages' -e '^AvoidAIWriting\.' "$VALE_CONFIG"
                } > "$VALE_TMP/vale.ini"
                VALE_CONFIG="$VALE_TMP/vale.ini"
                packages="house+write-good+proselint"
            else
                VALE_CONFIG="$VALE_FALLBACK"
                packages="house-only"
            fi
        fi
        echo "VALE_CONFIG=$VALE_CONFIG"
        echo "VALE_PACKAGES=$packages"
        [ "$packages_stale" = false ] || echo "VALE_PACKAGES_STALE=true"
    else
        echo "VALE_CONFIG=$VALE_CONFIG"
        echo "VALE_PACKAGES=custom"
    fi

    # --no-exit keeps an error-level alert from ending the run; severity is
    # carried by STATUS= and the issue rows, not by vale's exit code.
    vale_out=$(unmap "$("$VALE_BIN" --config "$VALE_CONFIG" --output=line --no-exit "${SCAN_FILES[@]}" 2>/dev/null)")
    vale_count=$(printf '%s' "$vale_out" | grep -c . )
    echo "STATUS=$([ "$vale_count" -gt 0 ] && echo WARN || echo OK)"
    echo "ISSUE_COUNT=$vale_count"
    if [ "$vale_count" -gt 0 ]; then
        echo "ISSUES:"
        printf '%s\n' "$vale_out" | sed 's/^/  - SEVERITY=CANDIDATE /'
    fi
    total_issues=$((total_issues + vale_count))
fi
echo "=== END VALE ==="

# -------------------------------------------------------------- harper -------
#
# harper-cli is a debugging front-end for the Harper grammar engine and is not
# distributed through aqua or crates.io -- only harper-ls ships there. Harper's
# GitHub releases do carry harper-cli binaries, which is what the installer
# fetches.
#
# The ignore list removes rules that fire on technical prose by construction:
# spell-check and word-splitting flag every identifier and coined term, heading
# title-case is not a house convention, and ExplainLikeImFive fires on the
# literal string "ELI5" -- which the rubric mandates.
#
# filter-harper-hits.sh then drops SentenceCapitalization on list items that
# open with a bold or code label (`- **pre-commit:** ...`), for every --kind
# that runs harper
# (#3990). It runs before unmap, so in email mode it reads the stripped copy,
# whose line numbers match the draft's.
echo "=== HARPER ==="
if [ "$KIND" = "ticket" ]; then
    echo "HARPER_SKIPPED=true"
    echo "MSG=--kind ticket runs the house rules only (#4249)."
    echo "STATUS=OK"
    echo "ISSUE_COUNT=0"
elif [ -z "$HARPER_BIN" ]; then
    echo "HARPER_AVAILABLE=false"
    [ -n "$HARPER_INSTALL" ] && echo "HARPER_INSTALL=$HARPER_INSTALL"
    [ -n "$HARPER_INSTALL_REASON" ] && echo "HARPER_INSTALL_REASON=$HARPER_INSTALL_REASON"
    echo "MSG=harper-cli not available and not installed; run scripts/install-prose-tools.sh harper. Skipped."
    echo "STATUS=OK"
    echo "ISSUE_COUNT=0"
else
    echo "HARPER_AVAILABLE=true"
    echo "HARPER_BIN=$HARPER_BIN"
    [ -n "$HARPER_INSTALL" ] && echo "HARPER_INSTALL=$HARPER_INSTALL"
    harper_out=$("$HARPER_BIN" lint --format compact --no-color --quiet \
        --ignore SpellCheck \
        --ignore DisjointPrefixes \
        --ignore SplitWords \
        --ignore UseTitleCase \
        --ignore ExplainLikeImFive \
        "${SCAN_FILES[@]}" 2>/dev/null | grep -v '^Note: ' \
        | bash "$SCRIPT_DIR/filter-harper-hits.sh" "${SCAN_FILES[@]}" )
    harper_out=$(unmap "$harper_out")
    harper_count=$(printf '%s' "$harper_out" | grep -c . )
    echo "STATUS=$([ "$harper_count" -gt 0 ] && echo WARN || echo OK)"
    echo "ISSUE_COUNT=$harper_count"
    if [ "$harper_count" -gt 0 ]; then
        echo "ISSUES:"
        printf '%s\n' "$harper_out" | sed 's/^/  - SEVERITY=CANDIDATE /'
    fi
    total_issues=$((total_issues + harper_count))
fi
echo "=== END HARPER ==="

# ------------------------------------------------------ positional tics ------
if ! command -v uv >/dev/null 2>&1; then
    echo "=== POSITIONAL TICS ==="
    echo "TICS_AVAILABLE=false"
    echo "MSG=uv not on PATH; positional-tics.py needs it for PEP 723 deps. Skipped."
    echo "STATUS=OK"
    echo "ISSUE_COUNT=0"
    echo "=== END POSITIONAL TICS ==="
else
    declare -a tics_args=("--long-words" "$LONG_WORDS")
    [ "$KIND" = "answer" ] && tics_args+=("--check-tldr")
    tics_out=$(unmap "$("$SCRIPT_DIR/positional-tics.py" "${tics_args[@]}" "${SCAN_FILES[@]}" 2>/dev/null)")
    printf '%s\n' "$tics_out"
    tics_count=$(printf '%s\n' "$tics_out" | sed -n 's/^ISSUE_COUNT=//p' | head -1)
    total_issues=$((total_issues + ${tics_count:-0}))
fi

# ------------------------------------------------------------- rollup --------
echo "=== PROSE CHECK ==="
echo "KIND=$KIND"
echo "FILES=${#FILES[@]}"
echo "RUBRIC=communication.md (House styles are a derived encoding; see styles/.vale.ini)"
echo "FINDINGS_ARE=candidates_for_judgment_not_defects"
echo "STATUS=$([ "$total_issues" -gt 0 ] && echo WARN || echo OK)"
echo "ISSUE_COUNT=$total_issues"
echo "=== END PROSE CHECK ==="

[ "$STRICT" -eq 1 ] && [ "$total_issues" -gt 0 ] && exit 1
exit 0
