#!/usr/bin/env bash
# test-prose-check-label-bullets.sh -- regression test for issue #3990.
#
# Harper's SentenceCapitalization fired on every Markdown list item that opens
# with a bold or code label (`- **pre-commit:** adds ...`), so a ticket body of
# label-led bullets produced nothing but those hits. filter-harper-hits.sh drops
# that rule on those lines, for every --kind that runs harper.
#
# Two layers:
#   1. the filter on canned harper output -- needs no harper, always runs
#   2. prose-check.sh end to end with real harper-cli -- SKIPs without it, and
#      proves the filter is wired in for each such --kind
#
# The fixture lays the cases out on known lines:
#   3-8   label-led list items (-, *, +, N., nested) -> SentenceCapitalization dropped
#   9     list item opening with a lowercase word    -> kept
#   11    plain lowercase prose                      -> kept
#
# Substring tests use `case`, not `grep -q`, to avoid the pipefail SIGPIPE race.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
CHECK="$SKILL_DIR/scripts/prose-check.sh"
FILTER="$SKILL_DIR/scripts/filter-harper-hits.sh"
FIXTURE="$SKILL_DIR/fixtures/label-bullets.md"

pass=0
fail=0
ok() { pass=$((pass + 1)); echo "PASS: $1"; }
ko() { fail=$((fail + 1)); echo "FAIL: $1"; }

has() { case "$1" in *"$2"*) return 0 ;; *) return 1 ;; esac; }

SC="Capitalization::SentenceCapitalization: This sentence does not start with a capital letter"

# --- layer 1: the filter on canned harper output ------------------------------
# harper-cli 3.x prints the basename of each file it was given, so the canned
# hits do too, and the filter is handed the scanned path to resolve them.
BASE="$(basename "$FIXTURE")"
canned=""
for n in 3 4 5 6 7 8 9 11; do
    canned+="$BASE:$n:3: $SC"$'\n'
done
# Another rule on a label-led line must survive.
canned+="$BASE:3:20: Miscellaneous::ExpandConfiguration: Use configuration"$'\n'
# A hit on a file that cannot be read is kept.
canned+="nonexistent.md:3:1: $SC"$'\n'

filtered="$(printf '%s' "$canned" | bash "$FILTER" "$FIXTURE")"

for n in 3 4 5 6 7 8; do
    if has "$filtered" "$BASE:$n:3: Capitalization::SentenceCapitalization"; then
        ko "filter: SentenceCapitalization on label-led line $n should be dropped"
    else
        ok "filter: SentenceCapitalization on label-led line $n dropped"
    fi
done

# Two scanned files share a basename: the hit cannot be tied to one source,
# so it is kept rather than guessed at.
TMP="$(mktemp -d)" || { echo "FAIL: mktemp"; exit 1; }
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/a" "$TMP/b"
cp "$FIXTURE" "$TMP/a/$BASE"
cp "$FIXTURE" "$TMP/b/$BASE"
amb="$(printf '%s\n' "$BASE:3:3: $SC" | bash "$FILTER" "$TMP/a/$BASE" "$TMP/b/$BASE")"
if has "$amb" "$BASE:3:3:"; then
    ok "filter: hit on an ambiguous basename kept"
else
    ko "filter: hit on an ambiguous basename should be kept"
fi

# An ambiguous basename must not be read from the current directory instead.
# Here ./$BASE has a label-led line 3, but the two scanned files of that name
# do not, so reading ./$BASE would wrongly drop the hit.
mkdir -p "$TMP/cwd/a" "$TMP/cwd/b"
cp "$FIXTURE" "$TMP/cwd/$BASE"
printf 'one\ntwo\nplain lowercase prose\n' > "$TMP/cwd/a/$BASE"
printf 'one\ntwo\nplain lowercase prose\n' > "$TMP/cwd/b/$BASE"
amb_cwd="$(cd "$TMP/cwd" && printf '%s\n' "$BASE:3:3: $SC" | bash "$FILTER" "a/$BASE" "b/$BASE")"
if has "$amb_cwd" "$BASE:3:3:"; then
    ok "filter: ambiguous basename not resolved against the current directory"
else
    ko "filter: ambiguous basename was resolved against the current directory"
fi
# Same, when one of the scanned paths is the bare basename itself.
amb_bare="$(cd "$TMP/cwd" && printf '%s\n' "$BASE:3:3: $SC" | bash "$FILTER" "$BASE" "b/$BASE")"
if has "$amb_bare" "$BASE:3:3:"; then
    ok "filter: ambiguous bare-name path kept"
else
    ko "filter: ambiguous bare-name path should be kept"
fi
for n in 9 11; do
    if has "$filtered" "$BASE:$n:3: Capitalization::SentenceCapitalization"; then
        ok "filter: SentenceCapitalization on line $n kept"
    else
        ko "filter: SentenceCapitalization on line $n should be kept"
    fi
done
if has "$filtered" "$BASE:3:20: Miscellaneous::ExpandConfiguration"; then
    ok "filter: other rule on a label-led line kept"
else
    ko "filter: other rule on a label-led line should be kept"
fi
if has "$filtered" "nonexistent.md:3:1:"; then
    ok "filter: hit on an unreadable file kept"
else
    ko "filter: hit on an unreadable file should be kept"
fi

# --- layer 2: end to end through prose-check.sh -------------------------------
HARPER=""
if command -v harper-cli >/dev/null 2>&1; then
    HARPER="$(command -v harper-cli)"
elif [ -x "${PROSE_TOOLS_BIN:-$HOME/.local/bin}/harper-cli" ]; then
    HARPER="${PROSE_TOOLS_BIN:-$HOME/.local/bin}/harper-cli"
fi

if [ -z "$HARPER" ]; then
    echo "SKIP: harper-cli not available; end-to-end layer not run"
else
    # harper_hits KIND -- the HARPER section's issue rows.
    harper_hits() {
        PROSE_CHECK_AUTO_INSTALL=0 PROSE_TOOLS_BIN="$(dirname "$HARPER")" \
            bash "$CHECK" --kind "$1" "$FIXTURE" 2>/dev/null | awk '
            /^=== HARPER ===/ { in_h = 1 }
            /^=== END HARPER ===/ { in_h = 0 }
            in_h && /^  - / { print }
        '
    }
    # A ticket runs the house rules only, so no harper hit at all (#4249).
    if [ -z "$(harper_hits ticket)" ]; then
        ok "--kind ticket: harper not run"
    else
        ko "--kind ticket: harper hits listed"
    fi
    for kind in doc answer email letter; do
        hits="$(harper_hits "$kind")"
        leaked=0
        while IFS= read -r hit; do
            case "$hit" in
                *"label-bullets.md:"[3-8]":"*SentenceCapitalization*) leaked=1 ;;
            esac
        done <<<"$hits"
        if [ "$leaked" -eq 0 ]; then
            ok "--kind $kind: no SentenceCapitalization on label-led bullets"
        else
            ko "--kind $kind: SentenceCapitalization leaked on a label-led bullet"
        fi
        if has "$hits" "label-bullets.md:11:"; then
            ok "--kind $kind: lowercase prose on line 11 still reported"
        else
            ko "--kind $kind: lowercase prose on line 11 should still be reported"
        fi
    done
fi

echo "RESULT: pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
