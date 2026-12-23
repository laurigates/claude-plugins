#!/usr/bin/env bash
# boot-firmware-diff.sh against a stub journalctl: a changed table is shown, equal
# boots print "no differences", and an unreadable log is an error, not a match.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tmp="$(mktemp -d)"
if [ -z "$tmp" ] || [ ! -d "$tmp" ]; then echo "mktemp failed" >&2; exit 1; fi
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
cat > "$tmp/bin/journalctl" <<'S'
#!/usr/bin/env bash
[ "$1" = --list-boots ] && exit 0
size=0439BF
case "$3" in -2) size=043931 ;; -9) exit 1 ;; esac
echo "DMI: ACME Laptop/Board, BIOS 1.0 01/01/2026"
echo "microcode: Updated early from: 0x000000c6"
echo "ACPI: DSDT 0x000000005B6E2000 $size (v02 ACME   MODEL    00000000 INTL 20180209)"
echo "ACPI BIOS Error (bug): Could not resolve symbol at ffff8881deadbeef$RANDOM"
S
chmod +x "$tmp/bin/journalctl"
export PATH="$tmp/bin:$PATH"

fails=0 rc=0 out=""
run() { rc=0; out=$(bash "$here/../boot-firmware-diff.sh" "$@" 2>&1) || rc=$?; }
ok() { if [ "$rc" -eq "$2" ] && grep -qF -- "$3" <<<"$out"; then echo "PASS $1"; else echo "FAIL $1: exit $rc: $out"; fails=$((fails + 1)); fi; }

run -2 -1; ok "a resized table is reported" 0 "+ ACPI DSDT size=0439BF"
run -1 0;  ok "equal boots" 0 "no differences"
run -9 0;  ok "an unreadable boot is an error" 1 "no firmware lines for boot -9"
run -9 -9; ok "two unreadable boots are not a match" 1 "ERROR"

[ "$fails" -eq 0 ] || { echo "$fails check(s) failed"; exit 1; }
echo "All checks passed"
