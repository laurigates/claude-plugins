#!/usr/bin/env bash
# spi-protect.sh's device detection, with stub lspci/setpci. The stub setpci
# records the device it was asked for and fails, so nothing past the detection
# runs and no hardware is read.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tmp="$(mktemp -d)"
if [ -z "$tmp" ] || [ ! -d "$tmp" ]; then echo "mktemp failed" >&2; exit 1; fi
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
cat > "$tmp/bin/lspci" <<'S'
#!/usr/bin/env bash
case "$*" in *-d*) cat "$FIXTURE" ;; *) echo "$*" ;; esac
S
cat > "$tmp/bin/setpci" <<'S'
#!/usr/bin/env bash
echo "$2" > "$PICKED"
exit 1
S
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH" FIXTURE="$tmp/lspci.txt" PICKED="$tmp/picked"

fails=0
check() { if [ "$2" = "$3" ]; then echo "PASS $1"; else echo "FAIL $1: got '$2', want '$3'"; fails=$((fails + 1)); fi; }
picked() { rm -f "$PICKED"; bash "$here/../spi-protect.sh" "$@" >/dev/null 2>"$tmp/err" || true; cat "$PICKED" 2>/dev/null || echo none; }

cat > "$FIXTURE" <<'L'
0000:00:15.0 Serial bus controller [0c80]: Intel Corporation Serial IO I2C Controller [8086:02e8]
0000:00:1e.2 Serial bus controller [0c80]: Intel Corporation Serial IO SPI Controller [8086:02aa]
0000:00:1f.5 Serial bus controller [0c80]: Intel Corporation SPI Controller [8086:02a4]
0000:00:1f.6 Serial bus controller [0c80]: Intel Corporation Something Else [8086:0000]
L
check "the flash controller, not Serial IO SPI" "$(picked)" "0000:00:1f.5"
check "--dev overrides detection" "$(picked --dev 00:1f.0)" "00:1f.0"
sed -i.bak '/1f\.5/d' "$FIXTURE"
check "no flash controller: nothing is read" "$(picked)" "none"
check "no flash controller: it says so" "$(grep -c 'no Intel SPI flash controller' "$tmp/err")" "1"

[ "$fails" -eq 0 ] || { echo "$fails check(s) failed"; exit 1; }
echo "All checks passed"
