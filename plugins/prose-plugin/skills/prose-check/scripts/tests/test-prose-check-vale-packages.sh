#!/usr/bin/env bash
# shellcheck disable=SC2015  # test idiom: `cond && ok || ko`
# test-prose-check-vale-packages.sh -- which vale config a run uses (PR #4205).
#
# prose-check.sh synced the style packages only when a directory was missing, so
# a bumped `Packages` version kept the old rules for good, and one package that
# could not be fetched switched off the two that were on disk. Network-free: a
# stub vale records each sync and copies the config it is asked to run.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DIR="$(cd "$SCRIPT_DIR/../../../.." && pwd)"

pass=0
fail=0
ok() { pass=$((pass + 1)); echo "PASS: $1"; }
ko() { fail=$((fail + 1)); echo "FAIL: $1"; }
has() { if grep -qxF -- "$3" <<<"$2"; then ok "$1"; else ko "$1 (no '$3')"; fi; }
lacks() { if grep -qF -- "$3" <<<"$2"; then ko "$1 (found '$3')"; else ok "$1"; fi; }

WORK="$(mktemp -d "${TMPDIR:-/tmp}/test-vale-packages.XXXXXX")"
[ -n "$WORK" ] && [ -d "$WORK" ] || { echo "FAIL: mktemp"; exit 1; }
trap 'rm -rf "$WORK"' EXIT

mkdir -p "$WORK/stubs" "$WORK/tmp" "$WORK/plugin/skills" "$WORK/plugin/styles"
cp -R "$PLUGIN_DIR/skills/prose-check" "$WORK/plugin/skills/"
STYLES="$WORK/plugin/styles"
cp "$PLUGIN_DIR"/styles/.vale.ini "$PLUGIN_DIR"/styles/*.ini "$STYLES/"
CHECK="$WORK/plugin/skills/prose-check/scripts/prose-check.sh"
printf 'A short draft.\n' > "$WORK/draft.md"

cat > "$WORK/stubs/vale" <<EOF
#!/bin/sh
case "\$*" in
    --version) echo "vale version 99.0.0" ;;
    *" sync")
        echo sync >> "$WORK/sync.log"
        [ ! -e "$WORK/offline" ] || exit 1
        mkdir -p "$STYLES/write-good" "$STYLES/proselint" "$STYLES/AvoidAIWriting" ;;
    *) cp "\$2" "$WORK/used.ini" ;;
esac
EOF
chmod +x "$WORK/stubs/vale"

run() { # run [KIND] -- sets OUT and SYNCS
    : > "$WORK/sync.log"
    OUT="$(env -i HOME="$WORK/home" PATH="$WORK/stubs:/usr/bin:/bin" TMPDIR="$WORK/tmp" \
        PROSE_CHECK_AUTO_INSTALL=0 bash "$CHECK" --kind "${1:-doc}" "$WORK/draft.md")"
    SYNCS="$(grep -c . "$WORK/sync.log" || true)"
}
FULL="VALE_PACKAGES=house+write-good+proselint+avoid-ai-writing"

# 1. Nothing on disk and offline: the House rules alone.
touch "$WORK/offline"
run
has "offline, no packages: house-only" "$OUT" "VALE_PACKAGES=house-only"

# 2. Only AvoidAIWriting missing and offline: the other two stay in use.
mkdir -p "$STYLES/write-good" "$STYLES/proselint"
for kind in doc letter; do
    run "$kind"
    has "offline, $kind: write-good and proselint stay" "$OUT" "VALE_PACKAGES=house+write-good+proselint"
    used="$(cat "$WORK/used.ini")"
    lacks "offline, $kind: config names no missing package" "$used" "AvoidAIWriting."
    has "offline, $kind: absolute StylesPath" "$used" "StylesPath = $STYLES"
done
has "offline, letter: letter config kept" "$used" "House.Filler = NO"
[ -z "$(ls -A "$WORK/tmp")" ] && ok "offline: temp config removed" || ko "offline: temp files left"

# 3. Online: one sync, then none while the Packages line is unchanged.
rm "$WORK/offline"
run
has "online: full config" "$OUT" "$FULL"
[ "$SYNCS" -eq 1 ] && ok "online: synced once" || ko "online: $SYNCS syncs"
run letter
[ "$SYNCS" -eq 0 ] && ok "rerun, other kind: no sync" || ko "rerun: $SYNCS syncs"

# 4. A version bump syncs again although every directory exists.
sed -i.bak 's#/download/v[0-9.]*/#/download/v99.0.0/#' "$STYLES/.vale.ini"
touch "$WORK/offline"
run
has "bump, offline: old packages used" "$OUT" "$FULL"
has "bump, offline: marked stale" "$OUT" "VALE_PACKAGES_STALE=true"
rm "$WORK/offline"
run
[ "$SYNCS" -eq 1 ] && ok "bump, online: synced again" || ko "bump, online: $SYNCS syncs"
lacks "bump, online: not stale" "$OUT" "VALE_PACKAGES_STALE"

# 5. A ticket runs the House rules alone, with every package on disk and harper
# installed, and never syncs (#4249). The doc run is the control: the same draft
# and stubs do report the harper hit.
cat > "$WORK/stubs/harper-cli" <<'EOF'
#!/bin/sh
echo "draft.md:1:1: OxfordComma: stub hit"
EOF
chmod +x "$WORK/stubs/harper-cli"
run doc
has "doc control: full config" "$OUT" "$FULL"
if grep -q OxfordComma <<<"$OUT"; then ok "doc control: harper hit listed"; else ko "doc control: no harper hit"; fi
rm "$STYLES/.synced-packages"
run ticket
has "ticket: House rules only" "$OUT" "VALE_PACKAGES=house-only"
[ "$(cat "$WORK/used.ini")" = "$(cat "$STYLES/house-only.vale.ini")" ] \
    && ok "ticket: vale got house-only.vale.ini" || ko "ticket: vale got another config"
[ "$SYNCS" -eq 0 ] && ok "ticket: no package sync" || ko "ticket: $SYNCS syncs"
lacks "ticket: no harper hit" "$OUT" "OxfordComma"
has "ticket: harper reported as skipped" "$OUT" "HARPER_SKIPPED=true"

echo
echo "Passed: $pass, Failed: $fail"
[ "$fail" -eq 0 ]
