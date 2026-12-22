#!/usr/bin/env bash
# shellcheck disable=SC1090,SC2154  # NHC_*/TOOL_* and state keys are assigned in sourced lib/ files and the state env
# check-quality.sh — packet loss and Wi-Fi link quality: signal/SNR, PHY and
# band, co-channel congestion, AWDL (macOS), retry ratio (Linux).
#
# Usage: check-quality.sh [run.sh options]
# Egress: 1.1.1.1 (ICMP, loss sample) unless --no-external.
# Exit: 0 OK/WARN, 1 ERROR, 2 usage error.
#
# set -u only: a diagnostic must reach every check even when one probe fails.
set -u

# shellcheck disable=SC1091
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
nhc_check_init quality "$@"
D=quality

if [ "$NHC_OS" = unsupported ]; then
  nhc_unsupported_platform "$D"
  nhc_emit_dimension "$D" QUALITY; exit $?
fi

# q.loss — 20 probes at 100 ms to the gateway, plus 1.1.1.1 when allowed
if [ "$TOOL_latency" = none ] || [ -z "${GATEWAY:-}" ]; then
  nhc_skip "$D" q.loss "no fping/ping or no gateway"
else
  t0=$(nhc_now_ms)
  gl=$(nhc_kv LOSS_PCT "$(nhc_probe_stats "$GATEWAY" 20 100)")
  il=""; egress=""
  if nhc_external_allowed; then
    il=$(nhc_kv LOSS_PCT "$(nhc_probe_stats 1.1.1.1 20 100)"); egress="1.1.1.1"
  fi
  dur=$(( $(nhc_now_ms) - t0 ))
  worst="${gl:-100}"
  [ -n "$il" ] && awk -v a="$il" -v b="$worst" 'BEGIN { exit !(a > b) }' && worst="$il"
  if [ "${MEDIUM:-}" = ethernet ] && awk -v g="${gl:-0}" 'BEGIN { exit !(g > 0) }'; then
    st=ERROR
  else
    st=$(awk -v l="$worst" 'BEGIN { if (l < 0.1) print "OK"; else if (l < 1) print "WARN"; else print "ERROR" }')
  fi
  nhc_record "$D" q.loss "$st" "$worst" "%" "<0.1% OK, <1% WARN; any gateway loss on wired = ERROR" "Cisco VoWLAN (<1%); ITU-T Y.1541 class 0 (1e-3, unverified)" "$TOOL_latency" "$egress" true "$dur" \
    "loss to gateway ${gl}%${il:+, to 1.1.1.1 ${il}%}" \
    "loss to the gateway is a LAN problem (signal, cable); loss only past it is upstream (network-diagnostics)"
fi

if [ "${MEDIUM:-}" != wifi ]; then
  nhc_record "$D" wifi.signal OK "n/a" "" "not on Wi-Fi" "" none "" true 0 "active interface is ${MEDIUM:-unknown}; Wi-Fi checks not applicable" ""
  nhc_emit_dimension "$D" QUALITY; exit $?
fi

WIFI=$(nhc_wifi_kv)
if [ "$(nhc_kv WIFI_PRESENT "$WIFI")" = unknown ]; then
  for cid in wifi.signal wifi.phy wifi.channel_congestion; do
    nhc_skip "$D" "$cid" "needs jq to read system_profiler JSON ($(nhc_install_hint jq))"
  done
elif [ "$(nhc_kv WIFI_ASSOCIATED "$WIFI")" != yes ]; then
  nhc_record "$D" wifi.signal ERROR "" dBm "associated" "" "$( [ "$NHC_OS" = macos ] && echo system_profiler || echo iw)" "" true 0 \
    "Wi-Fi interface ${IFACE} is not associated" "join the network again"
else
  tool_name=$( [ "$NHC_OS" = macos ] && echo system_profiler || echo iw)
  rssi=$(nhc_kv WIFI_RSSI "$WIFI"); noise=$(nhc_kv WIFI_NOISE "$WIFI")

  # wifi.signal — RSSI, SNR and noise floor
  if [ -z "$rssi" ]; then
    nhc_skip "$D" wifi.signal "no RSSI reported" "$tool_name"
  else
    st=$(awk -v r="$rssi" 'BEGIN { if (r >= -67) print "OK"; else if (r >= -75) print "WARN"; else print "ERROR" }')
    msg="RSSI ${rssi} dBm"
    if [ -n "$noise" ]; then
      snr=$(( rssi - noise ))
      st=$(nhc_worse "$st" "$(awk -v s="$snr" 'BEGIN { if (s >= 25) print "OK"; else if (s >= 15) print "WARN"; else print "ERROR" }')")
      [ "$noise" -gt -92 ] 2>/dev/null && st=$(nhc_worse "$st" WARN)
      msg="${msg}, noise ${noise} dBm, SNR ${snr} dB"
    fi
    nhc_record "$D" wifi.signal "$st" "$rssi" dBm "RSSI >=-67 OK, >=-75 WARN; SNR >=25 OK, >=15 WARN; noise > -92 WARN" "Cisco VoWLAN site survey guide" "$tool_name" "" true 0 \
      "$msg" "move closer to the AP, add an AP or mesh node, or reduce obstructions"
  fi

  # wifi.phy — band, width, PHY mode, rate
  band=$(nhc_kv WIFI_BAND "$WIFI"); width=$(nhc_kv WIFI_WIDTH "$WIFI"); phy=$(nhc_kv WIFI_PHY "$WIFI"); rate=$(nhc_kv WIFI_RATE "$WIFI")
  st=OK; notes=""
  if [ -n "$rate" ] && [ "$rate" -lt 24 ] 2>/dev/null; then st=ERROR; notes="Tx rate ${rate} Mbit/s below 24"; fi
  if [ "$band" = 2.4 ] && [ "${width:-20}" -ge 40 ] 2>/dev/null; then st=$(nhc_worse "$st" WARN); notes="${notes:+$notes; }40 MHz on 2.4 GHz"; fi
  case "$phy" in 802.11a|802.11b|802.11g|802.11b/g) st=$(nhc_worse "$st" WARN); notes="${notes:+$notes; }legacy PHY ${phy}" ;; esac
  nhc_record "$D" wifi.phy "$st" "${rate:-?}" "Mbit/s" "Tx rate >=24 Mbit/s; no 40 MHz on 2.4 GHz; 802.11n or newer" "Cisco RToWLAN design guide; heuristic" "$tool_name" "" true 0 \
    "band ${band:-?} GHz, width ${width:-?} MHz, ${phy:-PHY unknown}, Tx rate ${rate:-?} Mbit/s${notes:+ ($notes)}" \
    "prefer 5/6 GHz; use 20 MHz channels on 2.4 GHz"

  # wifi.channel_congestion — co-channel network count only: macOS reports no
  # RSSI for neighbours, so the -82 dBm CCA filter cannot be applied
  coch=$(nhc_kv WIFI_COCHANNEL "$WIFI"); open_n=$(nhc_kv WIFI_OPEN_NEARBY "$WIFI")
  if [ -z "$coch" ]; then
    nhc_skip "$D" wifi.channel_congestion "no scan list available" "$tool_name"
  else
    st=OK; [ "$coch" -gt 3 ] && st=WARN
    nhc_record "$D" wifi.channel_congestion "$st" "$coch" networks "co-channel count <=3 OK, else WARN (RSSI unavailable, so never ERROR)" "heuristic; -82 dBm CCA threshold not applicable without neighbour RSSI" "$tool_name" "" true 0 \
      "${coch} other networks on channel $(nhc_kv WIFI_CHANNEL "$WIFI") (cached scan); ${open_n:-0} open/WEP networks nearby" \
      "move the AP to a less crowded channel; on 2.4 GHz use 1, 6 or 11"
  fi
fi

# wifi.awdl — macOS AirDrop/Continuity interface: channel hopping causes
# periodic 50-200 ms latency spikes on the Wi-Fi radio
if [ "$NHC_OS" = macos ]; then
  if [ "${AWDL:-}" = active ]; then
    nhc_record "$D" wifi.awdl INFO active "" "INFO when active" "Apple AWDL behaviour (heuristic)" ifconfig "" true 0 \
      "awdl0 is active (AirDrop/Continuity/Sidecar); expect periodic latency spikes" "set AirDrop to 'No One' while latency matters"
  else
    nhc_record "$D" wifi.awdl OK "${AWDL:-inactive}" "" "INFO when active" "" ifconfig "" true 0 "awdl0 not active" ""
  fi
fi

# wifi.retries
if [ "$NHC_OS" = linux ]; then
  dump=$(iw dev "$IFACE" station dump 2>/dev/null)
  tx_pk=$(awk '/tx packets:/ { print $3; exit }' <<<"$dump"); tx_rt=$(awk '/tx retries:/ { print $3; exit }' <<<"$dump")
  if [ -n "$tx_pk" ] && [ -n "$tx_rt" ] && [ "$tx_pk" -gt 0 ]; then
    pct=$(awk -v r="$tx_rt" -v p="$tx_pk" 'BEGIN { printf "%.1f", r * 100 / p }')
    st=$(nhc_band "$pct" 10 20)
    nhc_record "$D" wifi.retries "$st" "$pct" "%" "<10% OK, <20% WARN" "Cisco VoWLAN (retransmissions under 20%)" iw "" true 0 \
      "retry ratio ${pct}% (${tx_rt} of ${tx_pk} tx packets)" "interference or weak signal: see wifi.signal and wifi.channel_congestion"
  else
    nhc_skip "$D" wifi.retries "iw station dump gave no counters" iw
  fi
elif [ "$NHC_PRIVILEGED" = 1 ]; then
  nhc_record "$D" wifi.retries INFO "" "" "" "" wdutil "" true 0 "retry counters need root on macOS; run by hand: sudo wdutil info" ""
else
  nhc_skip "$D" wifi.retries "needs-root:wdutil (pass --privileged for the command to run by hand)" wdutil
fi

nhc_emit_dimension "$D" QUALITY
