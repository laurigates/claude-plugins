#!/usr/bin/env bash
# shellcheck disable=SC1090,SC2154  # NHC_*/TOOL_* and state keys are assigned in sourced lib/ files and the state env
# check-latency.sh — idle latency and jitter to the gateway and to two anycast
# resolvers; in standard tier, responsiveness under load (RPM), bufferbloat
# and the path to the first public hop.
#
# Usage: check-latency.sh [run.sh options]
# Egress: 1.1.1.1 and 9.9.9.9 (ICMP) unless --no-external; standard tier adds
#         Apple's networkQuality servers (macOS) and a traceroute to 1.1.1.1.
# Exit: 0 OK/WARN, 1 ERROR, 2 usage error.
#
# set -u only: a diagnostic must reach every check even when one probe fails.
set -u

# shellcheck disable=SC1091
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
nhc_check_init latency "$@"
D=latency

if [ "$NHC_OS" = unsupported ]; then
  nhc_unsupported_platform "$D"
  nhc_emit_dimension "$D" LATENCY; exit $?
fi

VALID=$(nhc_validity "$D")

# Medium decides the gateway thresholds: a wired LAN answers in well under a
# millisecond, Wi-Fi in a few.
if [ "${MEDIUM:-other}" = ethernet ]; then
  GW_OK=1; GW_WARN=5; GW_THR="wired median <1 ms OK, <5 WARN"
else
  GW_OK=5; GW_WARN=20; GW_THR="Wi-Fi median <5 ms OK, <20 WARN"
fi

# lat.gateway_idle
if [ "$TOOL_latency" = none ]; then
  nhc_skip "$D" lat.gateway_idle "no fping or ping ($(nhc_install_hint fping))"
elif [ -z "${GATEWAY:-}" ]; then
  nhc_skip "$D" lat.gateway_idle "no gateway"
else
  t0=$(nhc_now_ms)
  GW_STATS=$(nhc_probe_stats "$GATEWAY" 10)
  dur=$(( $(nhc_now_ms) - t0 ))
  med=$(nhc_kv MEDIAN "$GW_STATS"); p95=$(nhc_kv P95 "$GW_STATS"); gjit=$(nhc_kv JITTER "$GW_STATS")
  if [ -z "$med" ]; then
    nhc_record "$D" lat.gateway_idle ERROR "" ms "$GW_THR" "heuristic (Cisco VoWLAN is far looser)" "$TOOL_latency" "" "$VALID" "$dur" \
      "gateway did not answer ICMP echo" "check the link and gateway (network-diagnostics); some gateways drop ICMP"
  else
    st=$(nhc_band "$med" "$GW_OK" "$GW_WARN")
    [ "$st" = OK ] && awk -v p="$p95" 'BEGIN { exit !(p > 30) }' && st=WARN
    nhc_record "$D" lat.gateway_idle "$st" "$med" ms "$GW_THR; p95 >30 WARN" "heuristic" "$TOOL_latency" "" "$VALID" "$dur" \
      "gateway median ${med} ms, p95 ${p95} ms, jitter ${gjit} ms" \
      "$( [ "${MEDIUM:-}" = wifi ] && echo 'move closer to the AP or switch to 5/6 GHz; check AWDL and channel congestion (quality dimension)' || echo 'check cable, switch port and duplex (layer2-discovery)')"
  fi
fi

# lat.internet_idle + lat.jitter — anycast resolvers, third-party egress
if ! nhc_external_allowed; then
  nhc_skip "$D" lat.internet_idle "--no-external"
  nhc_skip "$D" lat.jitter "--no-external"
elif [ "$TOOL_latency" = none ]; then
  nhc_skip "$D" lat.internet_idle "no fping or ping"
  nhc_skip "$D" lat.jitter "no fping or ping"
else
  best_med=""; best_jit=""; best_host=""; t0=$(nhc_now_ms)
  for host in 1.1.1.1 9.9.9.9; do
    s=$(nhc_probe_stats "$host" 10)
    m=$(nhc_kv MEDIAN "$s"); j=$(nhc_kv JITTER "$s")
    [ -z "$m" ] && continue
    if [ -z "$best_med" ] || awk -v a="$m" -v b="$best_med" 'BEGIN { exit !(a < b) }'; then
      best_med="$m"; best_jit="$j"; best_host="$host"
    fi
  done
  dur=$(( $(nhc_now_ms) - t0 ))
  if [ -z "$best_med" ]; then
    nhc_record "$D" lat.internet_idle ERROR "" ms "median <30 OK, <80 WARN" "heuristic; ITU-T G.114 outer bound" "$TOOL_latency" "1.1.1.1,9.9.9.9" "$VALID" "$dur" \
      "neither 1.1.1.1 nor 9.9.9.9 answered ICMP" "check WAN uplink (network-diagnostics)"
    nhc_skip "$D" lat.jitter "no internet samples"
  else
    st=$(nhc_band "$best_med" 30 80)
    nhc_record "$D" lat.internet_idle "$st" "$best_med" ms "median <30 OK, <80 WARN (region-dependent)" "heuristic; ITU-T G.114 outer bound" "$TOOL_latency" "1.1.1.1,9.9.9.9" "$VALID" "$dur" \
      "best anycast median ${best_med} ms via ${best_host}" "compare with the gateway figure: a large gap points at the WAN, not the LAN (network-diagnostics)"
    st=$(nhc_band "$best_jit" 10 30)
    nhc_record "$D" lat.jitter "$st" "$best_jit" ms "<10 OK, <30 WARN" "RFC 5481 IPDV; 30 ms common VoIP guidance" "$TOOL_latency" "1.1.1.1,9.9.9.9" "$VALID" 0 \
      "mean consecutive-sample delta ${best_jit} ms to ${best_host}" "on Wi-Fi check AWDL and retries; on wired, check for a saturated uplink"
  fi
fi

# lat.responsiveness_rpm + lat.bufferbloat — standard tier, loads the link
if ! nhc_tier_at_least standard; then
  :
elif ! nhc_external_allowed; then
  nhc_skip "$D" lat.responsiveness_rpm "--no-external"
  nhc_skip "$D" lat.bufferbloat "--no-external"
elif [ "$TOOL_rpm" = networkQuality ]; then
  t0=$(nhc_now_ms)
  NQ=$(nhc_cached networkquality run_bounded 45 networkQuality -c -s -M 25 | nhc_parse_networkquality)
  dur=$(( $(nhc_now_ms) - t0 ))
  dl_rpm=$(nhc_kv NQ_DL_RPM "$NQ"); ul_rpm=$(nhc_kv NQ_UL_RPM "$NQ"); base=$(nhc_kv NQ_BASE_RTT_MS "$NQ")
  if [ -z "$dl_rpm" ] && [ -z "$ul_rpm" ]; then
    nhc_record "$D" lat.responsiveness_rpm ERROR "" RPM ">=1000 OK, >=300 WARN" "draft-ietf-ippm-responsiveness (work in progress)" networkQuality "mensura.cdn-apple.com" "$VALID" "$dur" \
      "networkQuality returned no measurement" "re-run; check that the WAN is up"
    nhc_skip "$D" lat.bufferbloat "no networkQuality result"
  else
    worst_rpm="$dl_rpm"
    [ -n "$ul_rpm" ] && { [ -z "$worst_rpm" ] || [ "$ul_rpm" -lt "$worst_rpm" ]; } && worst_rpm="$ul_rpm"
    st=$(nhc_band_hib "$worst_rpm" 1000 300)
    nhc_record "$D" lat.responsiveness_rpm "$st" "$worst_rpm" RPM ">=1000 OK, >=300 WARN, <300 ERROR" "draft-ietf-ippm-responsiveness (Internet-Draft, band edges unverified against the current draft)" networkQuality "mensura.cdn-apple.com" "$VALID" "$dur" \
      "download ${dl_rpm:-?} RPM, upload ${ul_rpm:-?} RPM, base RTT ${base:-?} ms" \
      "low upload RPM is upload bufferbloat: enable SQM (fq_codel or CAKE) with a shaper at ~90% of the uplink on the router"
    # Added latency under load = 60000/RPM - base RTT, graded on the worse direction.
    if [ -n "$base" ] && [ -n "$worst_rpm" ] && [ "$worst_rpm" -gt 0 ]; then
      added=$(awk -v r="$worst_rpm" -v b="$base" 'BEGIN { a = 60000 / r - b; if (a < 0) a = 0; printf "%.0f", a }')
      grade=$(awk -v a="$added" 'BEGIN { if (a < 5) print "A+"; else if (a < 30) print "A"; else if (a < 60) print "B"; else if (a < 200) print "C"; else if (a < 400) print "D"; else print "F" }')
      case "$grade" in A+|A) st=OK ;; B|C) st=WARN ;; *) st=ERROR ;; esac
      nhc_record "$D" lat.bufferbloat "$st" "$added" ms "grade A+ <5, A <30, B <60, C <200, D <400, F; A=OK, B/C=WARN, D/F=ERROR" "heuristic: Waveform bufferbloat grade scale, cited via third-party docs" networkQuality "mensura.cdn-apple.com" "$VALID" 0 \
        "added latency under load ${added} ms (grade ${grade})" "enable SQM (fq_codel/CAKE) on the router's WAN shaper"
    else
      nhc_skip "$D" lat.bufferbloat "networkQuality gave no base RTT"
    fi
  fi
elif [ "$TOOL_rpm" != none ]; then
  nhc_skip "$D" lat.responsiveness_rpm "${TOOL_rpm} present but its output parser is not implemented in v1; run '${TOOL_rpm}' by hand" "$TOOL_rpm"
  nhc_skip "$D" lat.bufferbloat "no supported RPM tool" "$TOOL_rpm"
else
  nhc_skip "$D" lat.responsiveness_rpm "no RPM tool ($(nhc_install_hint rpm))"
  nhc_skip "$D" lat.bufferbloat "no RPM tool"
fi

# lat.path_hops — standard tier, UDP traceroute (unprivileged on both OSes)
if nhc_tier_at_least standard; then
  if ! nhc_external_allowed; then
    nhc_skip "$D" lat.path_hops "--no-external"
  elif [ "$TOOL_path" = none ]; then
    nhc_skip "$D" lat.path_hops "no traceroute ($(nhc_install_hint traceroute))"
  else
    t0=$(nhc_now_ms)
    TR=$(nhc_path_hops)
    dur=$(( $(nhc_now_ms) - t0 ))
    hops=$(awk 'END { print $1 }' <<<"$TR")
    dest_loss=$(awk '$2 == "1.1.1.1" { print ($3 == "" ? 0 : $3) }' <<<"$TR")
    thr="destination reached; loss persisting to the destination = WARN"
    if [ -z "$dest_loss" ]; then
      nhc_record "$D" lat.path_hops WARN "${hops:-0}" hops "$thr" "standard traceroute interpretation" "$TOOL_path" "1.1.1.1" "$VALID" "$dur" \
        "path did not reach 1.1.1.1 within 12 hops" "inspect per-hop loss with trippy (network-diagnostics)"
    elif awk -v l="$dest_loss" 'BEGIN { exit !(l >= 1) }'; then
      nhc_record "$D" lat.path_hops WARN "${hops:-0}" hops "$thr" "standard traceroute interpretation" "$TOOL_path" "1.1.1.1" "$VALID" "$dur" \
        "${dest_loss}% loss persists to 1.1.1.1 over ${hops} hops" "find the first hop where loss starts and persists (network-diagnostics)"
    else
      nhc_record "$D" lat.path_hops OK "${hops:-0}" hops "$thr" "standard traceroute interpretation" "$TOOL_path" "1.1.1.1" "$VALID" "$dur" \
        "path to 1.1.1.1 in ${hops} hops; loss at silent intermediate hops is ICMP rate limiting" ""
    fi
  fi
  if [ "$NHC_PRIVILEGED" = 1 ] && nhc_tier_at_least deep; then
    nhc_record "$D" lat.path_loss_privileged INFO "" "" "" "" trip "" true 0 \
      "ICMP per-hop loss/jitter needs raw sockets; run by hand: sudo trip --mode pretty --report-cycles 10 1.1.1.1" ""
  fi
fi

nhc_emit_dimension "$D" LATENCY
