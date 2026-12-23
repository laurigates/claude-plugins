#!/usr/bin/env bash
# shellcheck disable=SC1090,SC2154  # NHC_*/TOOL_* and state keys are assigned in sourced lib/ files and the state env
# check-pre.sh — preconditions that decide whether the rest of the run means
# anything: active interface and medium, VPN on the default route, background
# load, interface error counters. Read-only; sends no packets.
#
# Usage: check-pre.sh [run.sh options]
# Output: === NETWORK HEALTH PRE === ... STATUS= / REASON= / ISSUE_COUNT=
# Exit: 0 OK/WARN, 1 ERROR, 2 usage error.
#
# set -u only: a diagnostic must reach every check even when one probe fails
# (a `producer | head` SIGPIPE under pipefail would abort the run).
set -u

# shellcheck disable=SC1091
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
nhc_check_init pre "$@"
D=pre

if [ "$NHC_OS" = unsupported ]; then
  nhc_unsupported_platform "$D"
  nhc_emit_dimension "$D" PRE; exit $?
fi

# pre.link_type
if [ -z "${IFACE:-}" ] || [ -z "${GATEWAY:-}" ]; then
  nhc_record "$D" pre.link_type ERROR "none" "" "default route present" "methodology" route "" true 0 \
    "no IPv4 default route or gateway found" "connect to a network; every other check depends on a default route"
elif [ "${VPN:-false}" = true ]; then
  nhc_record "$D" pre.link_type WARN "${DEFAULT_IFACE}" "" "default route on a physical interface" "methodology" route "" true 0 \
    "VPN interface ${DEFAULT_IFACE} holds the default route; LAN is ${IFACE} (${MEDIUM}); perf and latency results describe the tunnel and are marked valid=false" \
    "disconnect the VPN to measure the local network"
else
  nhc_record "$D" pre.link_type OK "${MEDIUM}" "" "context only" "methodology" route "" true 0 \
    "interface ${IFACE}, medium ${MEDIUM}, gateway on-link, no VPN on the default route" ""
fi

# pre.background_load
if [ -n "${BG_LOAD_MBPS:-}" ]; then
  if [ "${BG_LOAD_HIGH:-false}" = true ]; then
    nhc_record "$D" pre.background_load WARN "$BG_LOAD_MBPS" "Mbit/s" "<1 OK; >=${NHC_BG_INVALID_MBPS:-10} invalidates load tests" "heuristic; RFC 9097 sec. 8 assumes a quiescent path" netstat "" true 0 \
      "link carried ${BG_LOAD_MBPS} Mbit/s while idle; perf and latency results are marked valid=false" \
      "pause downloads/backups/streams on this host (see network-monitoring) and re-run"
  elif awk -v l="$BG_LOAD_MBPS" 'BEGIN { exit !(l >= 1) }'; then
    nhc_record "$D" pre.background_load WARN "$BG_LOAD_MBPS" "Mbit/s" "<1 OK; >=${NHC_BG_INVALID_MBPS:-10} invalidates load tests" "heuristic" netstat "" true 0 \
      "link carried ${BG_LOAD_MBPS} Mbit/s while idle" "check which process is busy (network-monitoring) before trusting throughput numbers"
  else
    nhc_record "$D" pre.background_load OK "$BG_LOAD_MBPS" "Mbit/s" "<1" "heuristic" netstat "" true 0 "link idle" ""
  fi
else
  nhc_skip "$D" pre.background_load "interface counters unavailable"
fi

# pre.interface_errors — cumulative since boot, so a rate rather than a delta
if [ -n "${IFACE_COUNTERS:-}" ]; then
  read -r _ _ ipkts ierrs opkts oerrs <<<"$IFACE_COUNTERS"
  total_pkts=$(( ${ipkts:-0} + ${opkts:-0} ))
  total_errs=$(( ${ierrs:-0} + ${oerrs:-0} ))
  err_ppm=0
  [ "$total_pkts" -gt 0 ] && err_ppm=$(( total_errs * 1000000 / total_pkts ))
  if [ "$err_ppm" -gt 1000 ]; then
    nhc_record "$D" pre.interface_errors ERROR "$total_errs" "errors" ">0.1% of packets = ERROR" "IEEE 802.3 autonegotiation behaviour; heuristic rate" netstat "" true 0 \
      "${total_errs} interface errors over ${total_pkts} packets (${err_ppm} ppm)" "replace the cable/port or check duplex (interface-state, layer2-discovery)"
  elif [ "$total_errs" -gt 0 ]; then
    nhc_record "$D" pre.interface_errors WARN "$total_errs" "errors" "0 errors" "heuristic" netstat "" true 0 \
      "${total_errs} interface errors over ${total_pkts} packets since boot" "watch whether the count grows (interface-state)"
  else
    nhc_record "$D" pre.interface_errors OK 0 "errors" "0 errors" "heuristic" netstat "" true 0 "no interface errors since boot" ""
  fi
else
  nhc_skip "$D" pre.interface_errors "interface counters unavailable"
fi

nhc_emit_dimension "$D" PRE
