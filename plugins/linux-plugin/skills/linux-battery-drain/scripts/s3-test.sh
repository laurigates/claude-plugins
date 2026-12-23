#!/usr/bin/env bash
# Suspend-to-RAM (S3) drain test: record energy, suspend with an RTC wake alarm
# after SECONDS, and record energy again on resume, all inside a transient
# systemd unit so the SSH session ending does not matter.
#
# Usage: s3-test.sh SECONDS        Results: /var/log/s3drain.csv
# Run as a user with sudo. Unplug the charger first and leave it unplugged.
set -euo pipefail
SECS=${1:?usage: s3-test.sh SECONDS}
PS=${DRAIN_POWER_SUPPLY:-/sys/class/power_supply}   # overridden by the test
B="" AC=""
for d in "$PS"/BAT*; do [ -e "$d" ] && { B=$d; break; }; done
for d in "$PS"/AC* "$PS"/ADP*; do [ -e "$d" ] && { AC=$d; break; }; done
[ -n "$B" ] || { echo "no battery under $PS"; exit 1; }
LOG=${DRAIN_LOG:-/var/log/s3drain.csv}

[ -z "$AC" ] || [ "$(cat "$AC/online")" = 0 ] || { echo "charger connected; unplug it first"; exit 1; }
grep -q '\[deep\]' /sys/power/mem_sleep || echo "note: mem_sleep is $(cat /sys/power/mem_sleep); this measures that state, not S3"
cap=$(cat "$B/capacity")
[ "$cap" -le 90 ] || echo "warning: battery at ${cap}%; gauges recalibrate near full, prefer 40-80%"

# Energy in µWh. Some batteries report charge (µAh) instead of energy; convert
# with the design voltage (µV), as the drain is a difference of two readings.
if [ -e "$B/energy_now" ]; then
  E="\$(cat $B/energy_now)" F="\$(cat $B/energy_full)"
elif [ -e "$B/charge_now" ] && [ -e "$B/voltage_min_design" ]; then
  V=$(cat "$B/voltage_min_design")
  E="\$((\$(cat $B/charge_now) * $V / 1000000))" F="\$((\$(cat $B/charge_full) * $V / 1000000))"
else
  echo "$B reports neither energy_now nor charge_now with voltage_min_design"; exit 1
fi

# energy_full and capacity show a gauge recalibration during the test.
[ -f "$LOG" ] || echo "epoch,phase,status,energy_uwh,energy_full_uwh,capacity,voltage_uv,ac_online" | sudo tee "$LOG" >/dev/null
row="echo \"\$(date +%s),PHASE,\$(cat $B/status),$E,$F,\$(cat $B/capacity),\$(cat $B/voltage_now),\$(cat ${AC:-/dev/null}/online 2>/dev/null || echo -)\" >> $LOG"

sudo systemd-run --quiet --unit="s3-test-$(date +%s)" /bin/sh -c "
  sleep 5
  ${row/PHASE/before}
  /usr/sbin/rtcwake -m mem -s $SECS
  sleep 20
  ${row/PHASE/after}
"
echo "suspending in ~5 s for $SECS s; results in $LOG"
