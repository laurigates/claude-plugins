#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016,SC2001  # test idioms: `cond && ok || ko`, literal $CHECKER pattern, indented dump
# test-install-prose-tools.sh -- regression test for install-prose-tools.sh and
# its wiring into prose-check.sh.
#
# prose-check skipped its vale and harper layers whenever the tools were not
# already installed, which is the normal state of a fresh cloud container, so
# the run reported only the positional-tics layer. The installer now fetches
# the pinned releases. Network-free: a stub `curl` serves fixture archives
# whose binaries are shell stubs printing a version, so the test covers the
# version check, the checksum check and the hand-off to prose-check.sh without
# touching GitHub.

set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILL_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
INSTALLER="$SKILL_DIR/scripts/install-prose-tools.sh"
CHECK="$SKILL_DIR/scripts/prose-check.sh"

pass=0
fail=0
ok() { pass=$((pass + 1)); echo "PASS: $1"; }
ko() { fail=$((fail + 1)); echo "FAIL: $1"; }
expect() { # expect DESC HAYSTACK NEEDLE
    if grep -qF -- "$3" <<<"$2"; then ok "$1"; else ko "$1 (no '$3')"; echo "$2" | sed 's/^/    /'; fi
}
reject() { # reject DESC HAYSTACK NEEDLE
    if grep -qF -- "$3" <<<"$2"; then ko "$1 (found '$3')"; else ok "$1"; fi
}

WORK="$(mktemp -d "${TMPDIR:-/tmp}/test-prose-tools.XXXXXX")"
[ -n "$WORK" ] && [ -d "$WORK" ] || { echo "FAIL: mktemp"; exit 1; }
trap 'rm -rf "$WORK"' EXIT

sha() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }

vale_ver="$(sed -n 's/^VALE_VERSION="\(.*\)"$/\1/p' "$INSTALLER")"
harper_ver="$(sed -n 's/^HARPER_VERSION="\(.*\)"$/\1/p' "$INSTALLER")"
[ -n "$vale_ver" ] && [ -n "$harper_ver" ] || { echo "FAIL: cannot read pinned versions"; exit 1; }

# stub_bin DIR NAME VERSION -- a binary that answers --version.
stub_bin() {
    mkdir -p "$1"
    printf '#!/bin/sh\necho "%s version %s"\n' "$2" "$3" > "$1/$2"
    chmod +x "$1/$2"
}

# --- fixtures: release archives for every platform the installer knows -------
REL="$WORK/releases"
mkdir -p "$REL"
stub_bin "$WORK/build" vale "$vale_ver"
stub_bin "$WORK/build" harper-cli "$harper_ver"
: > "$REL/vale_${vale_ver}_checksums.txt"
for plat in Linux_64-bit Linux_arm64 macOS_64-bit macOS_arm64; do
    a="vale_${vale_ver}_${plat}.tar.gz"
    tar -czf "$REL/$a" -C "$WORK/build" vale
    printf '%s  %s\n' "$(sha "$REL/$a")" "$a" >> "$REL/vale_${vale_ver}_checksums.txt"
done
for plat in x86_64-unknown-linux-musl aarch64-unknown-linux-musl x86_64-apple-darwin aarch64-apple-darwin; do
    tar -czf "$REL/harper-cli-${plat}.tar.gz" -C "$WORK/build" harper-cli
done

# Stub curl: serve the basename of the last URL argument from $REL, write it
# to the -o path, and log the URL.
STUBS="$WORK/stubs"
mkdir -p "$STUBS"
cat > "$STUBS/curl" <<EOF
#!/usr/bin/env bash
out=""; url=""
while [ \$# -gt 0 ]; do
    case "\$1" in
        -o) out="\$2"; shift 2 ;;
        --connect-timeout|--max-time|--retry) shift 2 ;;
        -*) shift ;;
        *) url="\$1"; shift ;;
    esac
done
echo "\$url" >> "$WORK/curl.log"
src="$REL/\$(basename "\$url")"
[ -f "\$src" ] || exit 22
cp "\$src" "\$out"
EOF
chmod +x "$STUBS/curl"

# run_installer BIN_DIR [args] -- PATH holds only the stubs and system tools.
base_path="$STUBS:/usr/bin:/bin"
run_installer() {
    local bindir="$1"; shift
    env -i HOME="$WORK/home" PATH="$base_path" PROSE_TOOLS_BIN="$bindir" TMPDIR="$WORK" \
        bash "$INSTALLER" "$@"
}

# 1. Nothing installed, --check: reports missing, installs nothing, exit 1.
out="$(run_installer "$WORK/bin1" --check)"; rc=$?
expect "check: vale missing" "$out" "VALE_ACTION=missing"
expect "check: harper missing" "$out" "HARPER_ACTION=missing"
expect "check: STATUS=ERROR" "$out" "STATUS=ERROR"
[ "$rc" -eq 1 ] && ok "check: exit 1 when missing" || ko "check: exit $rc, want 1"
[ ! -e "$WORK/bin1" ] && ok "check: wrote nothing" || ko "check: created the bin dir"

# 2. Install both from the stubbed releases, at the pinned versions.
: > "$WORK/curl.log"
out="$(run_installer "$WORK/bin2")"; rc=$?
expect "install: vale installed" "$out" "VALE_ACTION=installed"
expect "install: vale version" "$out" "VALE_VERSION=$vale_ver"
expect "install: harper installed" "$out" "HARPER_ACTION=installed"
expect "install: harper version" "$out" "HARPER_VERSION=$harper_ver"
expect "install: STATUS=OK" "$out" "STATUS=OK"
expect "install: section closes" "$out" "=== END PROSE TOOLS ==="
[ "$rc" -eq 0 ] && ok "install: exit 0" || ko "install: exit $rc"
[ -x "$WORK/bin2/vale" ] && [ -x "$WORK/bin2/harper-cli" ] && ok "install: binaries executable" || ko "install: binaries missing"
log="$(cat "$WORK/curl.log")"
expect "install: vale from its pinned release" "$log" "github.com/errata-ai/vale/releases/download/v${vale_ver}/"
expect "install: harper from its pinned release" "$log" "github.com/Automattic/harper/releases/download/v${harper_ver}/"
reject "install: no API call" "$log" "api.github.com"

# 3. Second run is idempotent: present, no download.
: > "$WORK/curl.log"
out="$(run_installer "$WORK/bin2")"
expect "rerun: vale present" "$out" "VALE_ACTION=present"
expect "rerun: harper present" "$out" "HARPER_ACTION=present"
[ ! -s "$WORK/curl.log" ] && ok "rerun: no download" || ko "rerun: downloaded again"

# 4. A binary below the minimum is replaced; one at or above it is kept.
stub_bin "$WORK/old" harper-cli "0.1.0"
stub_bin "$WORK/old" vale "99.0.0"
out="$(env -i HOME="$WORK/home" PATH="$WORK/old:$base_path" PROSE_TOOLS_BIN="$WORK/bin4" TMPDIR="$WORK" bash "$INSTALLER")"
expect "old harper: replaced" "$out" "HARPER_ACTION=installed"
expect "old harper: new path" "$out" "HARPER_BIN=$WORK/bin4/harper-cli"
expect "newer vale: kept" "$out" "VALE_ACTION=present"
expect "newer vale: kept path" "$out" "VALE_BIN=$WORK/old/vale"

# 4b. An old binary first on PATH does not hide the pinned one installed in 4:
# the next run uses it without a download, and --check agrees.
run_old_first() {
    env -i HOME="$WORK/home" PATH="$WORK/old:$base_path" PROSE_TOOLS_BIN="$WORK/bin4" TMPDIR="$WORK" bash "$INSTALLER" "$@"
}
: > "$WORK/curl.log"
out="$(run_old_first harper)"
expect "old harper on PATH, rerun: present" "$out" "HARPER_ACTION=present"
expect "old harper on PATH, rerun: pinned path" "$out" "HARPER_BIN=$WORK/bin4/harper-cli"
[ ! -s "$WORK/curl.log" ] && ok "old harper on PATH, rerun: no download" || ko "old harper on PATH, rerun: downloaded again"
out="$(run_old_first --check harper)"; rc=$?
[ "$rc" -eq 0 ] && ok "old harper on PATH, --check: exit 0" || ko "old harper on PATH, --check: exit $rc"
out="$(env -i HOME="$WORK/home" PATH="$WORK/old:$base_path" PROSE_TOOLS_BIN="$WORK/none" TMPDIR="$WORK" bash "$INSTALLER" --check harper)"
expect "only an old harper: --check names its version" "$out" "harper-cli 0.1.0 (minimum"

# 5. A vale archive that fails its checksum is not installed.
cp "$REL/vale_${vale_ver}_checksums.txt" "$WORK/sums.bak"
sed -i.bak 's/^[0-9a-f]\{8\}/00000000/' "$REL/vale_${vale_ver}_checksums.txt" && rm -f "$REL/vale_${vale_ver}_checksums.txt.bak"
out="$(run_installer "$WORK/bin5" vale)"; rc=$?
expect "bad checksum: failed" "$out" "VALE_ACTION=failed"
expect "bad checksum: reason" "$out" "checksum mismatch"
expect "bad checksum: REASON line" "$out" "REASON=install_failed: vale"
[ ! -e "$WORK/bin5/vale" ] && ok "bad checksum: nothing installed" || ko "bad checksum: installed anyway"
[ "$rc" -eq 1 ] && ok "bad checksum: exit 1" || ko "bad checksum: exit $rc"
cp "$WORK/sums.bak" "$REL/vale_${vale_ver}_checksums.txt"

# 6. prose-check.sh installs missing tools and reports it in each section.
DRAFT="$WORK/draft.md"
printf 'A short draft.\n' > "$DRAFT"
out="$(env -i HOME="$WORK/home6" PATH="$base_path" PROSE_TOOLS_BIN="$WORK/bin6" TMPDIR="$WORK" bash "$CHECK" "$DRAFT")"
expect "prose-check: vale available" "$out" "VALE_AVAILABLE=true"
expect "prose-check: vale installed" "$out" "VALE_INSTALL=installed"
expect "prose-check: harper available" "$out" "HARPER_AVAILABLE=true"
expect "prose-check: harper installed" "$out" "HARPER_INSTALL=installed"

# 7. PROSE_CHECK_AUTO_INSTALL=0 keeps the old skip, with no download.
: > "$WORK/curl.log"
out="$(env -i HOME="$WORK/home7" PATH="$base_path" PROSE_TOOLS_BIN="$WORK/bin7" PROSE_CHECK_AUTO_INSTALL=0 TMPDIR="$WORK" bash "$CHECK" "$DRAFT")"
expect "opt-out: vale skipped" "$out" "VALE_AVAILABLE=false"
expect "opt-out: harper skipped" "$out" "HARPER_AVAILABLE=false"
[ ! -s "$WORK/curl.log" ] && ok "opt-out: no download" || ko "opt-out: downloaded"

# 8. The PostToolUse hook must not install (5 s timeout).
HOOK="$SKILL_DIR/../../../hooks-plugin/hooks/prose-house-style-nudge.sh"
if [ -f "$HOOK" ]; then
    if grep -q 'PROSE_CHECK_AUTO_INSTALL=0 "\$CHECKER"' "$HOOK"; then ok "hook: passes PROSE_CHECK_AUTO_INSTALL=0"; else ko "hook: calls prose-check without PROSE_CHECK_AUTO_INSTALL=0"; fi
else
    echo "SKIP: hooks-plugin not alongside (installed layout)"
fi

echo "RESULT: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
