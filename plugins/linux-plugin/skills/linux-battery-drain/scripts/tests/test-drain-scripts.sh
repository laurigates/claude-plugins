#!/usr/bin/env bash
# Offline test for off-test.sh and s3-test.sh: a fixture battery, a stub sudo
# that never powers off or suspends, and the command each script would leave
# for systemd run by hand.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
pass=0 fail=0
check() { if [ "$2" = "$3" ]; then pass=$((pass+1)); else echo "FAIL: $1: got '$2', want '$3'"; fail=$((fail+1)); fi; }

mkdir -p "$tmp/bin" "$tmp/units"
cat > "$tmp/bin/sudo" <<'STUB'
#!/bin/sh
case "$1" in
  systemctl) exit 0 ;;
  systemd-run) printf '%s\n' "$@" > "$SYSTEMD_RUN_ARGS"; exit 0 ;;
  *) exec "$@" ;;
esac
STUB
chmod +x "$tmp/bin/sudo"
export PATH="$tmp/bin:$PATH" SYSTEMD_RUN_ARGS="$tmp/run-args" DRAIN_UNIT_DIR="$tmp/units"

battery() {  # dir, then name=value pairs
  local d="$tmp/$1/BAT0"; shift
  mkdir -p "$d"
  for kv in status=Discharging capacity=60 voltage_now=8000000 "$@"; do echo "${kv#*=}" > "$d/${kv%%=*}"; done
}
battery energy energy_now=40000000 energy_full=50000000
battery charge charge_now=4000000 charge_full=5000000 voltage_min_design=7700000
battery none

for kind in energy charge; do
  want=40000000,50000000; [ "$kind" = energy ] || want=30800000,38500000
  export DRAIN_POWER_SUPPLY="$tmp/$kind" DRAIN_LOG="$tmp/$kind.csv"
  bash "$here/../off-test.sh" 60 --no-rtc >/dev/null
  row=$(tail -1 "$DRAIN_LOG")
  check "$kind: before row" "$(cut -d, -f2-6 <<<"$row")" "before,Discharging,$want,60"

  # Expand the unit's command as systemd does: %s is a shell path, %% is %.
  cmd=$(sed -n "s|^ExecStart=/bin/sh -c '\(.*\)'\$|\1|p" "$tmp/units/offdrain-after-boot.service")
  cmd=$(sed 's/%%/\x01/g; s|%s|/bin/bash|g; s/\x01/%/g' <<<"$cmd")
  sh -c "$cmd"
  row=$(tail -1 "$DRAIN_LOG")
  check "$kind: after row" "$(cut -d, -f2-6 <<<"$row")" "after,Discharging,$want,60"
  check "$kind: after row has a numeric epoch" "$(cut -d, -f1 <<<"$row" | tr -d 0-9)" ""
  check "$kind: drain-calc reads the pair" "$(python3 -I "$here/../drain-calc.py" "$DRAIN_LOG" | tail -1)" "PAIRS=1"

  rm -f "$DRAIN_LOG"
  bash "$here/../s3-test.sh" 60 >/dev/null 2>&1
  check "$kind: s3 rows use the same reading" "$(grep -c "rtcwake -m mem -s 60" "$SYSTEMD_RUN_ARGS")" 1
  sh -c "$(grep 'PHASE\|,before,' "$SYSTEMD_RUN_ARGS")"
  check "$kind: s3 before row" "$(tail -1 "$DRAIN_LOG" | cut -d, -f2-6)" "before,Discharging,$want,60"
done

if DRAIN_POWER_SUPPLY="$tmp/none" bash "$here/../off-test.sh" 60 --no-rtc >/dev/null 2>&1; then rc=0; else rc=$?; fi
check "no usable gauge: refuses before powering off" "$rc" 1

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
