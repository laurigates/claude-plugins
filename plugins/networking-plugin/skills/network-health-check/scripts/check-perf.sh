#!/usr/bin/env bash
# shellcheck disable=SC1090,SC2154  # NHC_*/TOOL_* and state keys are assigned in sourced lib/ files and the state env
# check-perf.sh — DNS lookup time (quick); WAN throughput and HTTPS phase
# timing (standard); LAN throughput to a cooperating iperf3 peer (--peer).
#
# Usage: check-perf.sh [run.sh options]
# Egress: the system resolver (quick); Apple networkQuality servers on macOS
#         and www.cloudflare.com (standard); the --peer host.
# Load cap: networkQuality runs at most 25 s (-M 25), iperf3 5 s (-t 5).
# Plan targets: NHC_PLAN_DOWN_MBPS / NHC_PLAN_UP_MBPS (advertised speed).
# Exit: 0 OK/WARN, 1 ERROR, 2 usage error.
#
# set -u only: a diagnostic must reach every check even when one probe fails.
set -u

# shellcheck disable=SC1091
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
nhc_check_init perf "$@"
D=perf

if [ "$NHC_OS" = unsupported ]; then
  nhc_unsupported_platform "$D"
  nhc_emit_dimension "$D" PERF; exit $?
fi

VALID=$(nhc_validity "$D")

# perf.dns_lookup_time — system resolver, cached lookup (median of runs 2..4)
if [ "$TOOL_dns" = none ]; then
  nhc_skip "$D" perf.dns_lookup_time "no dig ($(nhc_install_hint dig))"
elif ! nhc_external_allowed; then
  nhc_skip "$D" perf.dns_lookup_time "--no-external (resolves a public name)"
else
  sys_res="${RESOLVERS%% *}"
  if [ -z "$sys_res" ]; then
    nhc_skip "$D" perf.dns_lookup_time "no configured resolver"
  else
    t0=$(nhc_now_ms)
    times=""
    for i in 1 2 3 4; do
      q=$(dig @"$sys_res" example.com A +tries=1 +time=2 2>/dev/null | sed -n 's/^;; Query time: \([0-9]*\) msec.*/\1/p')
      [ "$i" -gt 1 ] && [ -n "$q" ] && times="${times}${q}"$'\n'
    done
    dur=$(( $(nhc_now_ms) - t0 ))
    med=$(nhc_sample_stats <<<"$times" | sed -n 's/^MEDIAN=//p')
    if [ -z "$med" ]; then
      nhc_record "$D" perf.dns_lookup_time ERROR "" ms "cached median <20 OK, <100 WARN" "heuristic" dig "via-resolver:example.com" "$VALID" "$dur" \
        "resolver ${sys_res} did not answer" "check the resolver (dns-tools)"
    else
      st=$(nhc_band "$med" 20 100)
      nhc_record "$D" perf.dns_lookup_time "$st" "$med" ms "cached median <20 OK, <100 WARN" "heuristic" dig "via-resolver:example.com" "$VALID" "$dur" \
        "cached lookup median ${med} ms via ${sys_res}" "a slow cached answer points at the resolver, not upstream (dns-tools)"
    fi
  fi
fi

# perf.wan_down_up — standard tier; shares the latency dimension's run
if nhc_tier_at_least standard; then
  if ! nhc_external_allowed; then
    nhc_skip "$D" perf.wan_down_up "--no-external"
  elif [ "$TOOL_rpm" = networkQuality ]; then
    t0=$(nhc_now_ms)
    NQ=$(nhc_cached networkquality run_bounded 45 networkQuality -c -s -M 25 | nhc_parse_networkquality)
    dur=$(( $(nhc_now_ms) - t0 ))
    dl=$(nhc_kv NQ_DL_MBPS "$NQ"); ul=$(nhc_kv NQ_UL_MBPS "$NQ")
    if [ -z "$dl" ]; then
      nhc_record "$D" perf.wan_down_up ERROR "" "Mbit/s" "plan >=80% OK, >=50% WARN" "heuristic; FCC MBA / Ofcom practice" networkQuality "mensura.cdn-apple.com" "$VALID" "$dur" \
        "networkQuality returned no throughput" "re-run; check that the WAN is up"
    elif [ -n "${NHC_PLAN_DOWN_MBPS:-}" ]; then
      pct=$(awk -v m="$dl" -v p="$NHC_PLAN_DOWN_MBPS" 'BEGIN { printf "%.0f", m * 100 / p }')
      upct=""; [ -n "${NHC_PLAN_UP_MBPS:-}" ] && [ -n "$ul" ] && upct=$(awk -v m="$ul" -v p="$NHC_PLAN_UP_MBPS" 'BEGIN { printf "%.0f", m * 100 / p }')
      worst="$pct"; [ -n "$upct" ] && [ "$upct" -lt "$worst" ] && worst="$upct"
      st=$(nhc_band_hib "$worst" 80 50)
      nhc_record "$D" perf.wan_down_up "$st" "$dl/$ul" "Mbit/s" "plan >=80% OK, >=50% WARN" "heuristic; FCC MBA / Ofcom practice" networkQuality "mensura.cdn-apple.com" "$VALID" "$dur" \
        "download ${dl} Mbit/s (${pct}% of plan), upload ${ul} Mbit/s${upct:+ (${upct}% of plan)}" "compare a wired run; if wired is also low, raise it with the ISP"
    else
      nhc_record "$D" perf.wan_down_up OK "$dl/$ul" "Mbit/s" "no plan set: reported, compared with the baseline median" "heuristic" networkQuality "mensura.cdn-apple.com" "$VALID" "$dur" \
        "download ${dl} Mbit/s, upload ${ul} Mbit/s (set NHC_PLAN_DOWN_MBPS/NHC_PLAN_UP_MBPS to grade against the plan)" ""
      printf 'PERF_DL_MBPS=%q\nPERF_UL_MBPS=%q\n' "$dl" "$ul" >> "${NHC_RUN_DIR}/perf.extra"
    fi
  elif [ "$TOOL_rpm" != none ]; then
    nhc_skip "$D" perf.wan_down_up "${TOOL_rpm} present but its output parser is not implemented in v1" "$TOOL_rpm"
  else
    nhc_skip "$D" perf.wan_down_up "no throughput tool ($(nhc_install_hint rpm))"
  fi

  # perf.https_timing — TCP connect, TLS handshake and TTFB to one HTTPS
  # endpoint: catches proxies and slow TLS middleboxes that ICMP RTT misses
  if ! nhc_external_allowed; then
    nhc_skip "$D" perf.https_timing "--no-external"
  elif [ "$TOOL_curl" = none ]; then
    nhc_skip "$D" perf.https_timing "no curl"
  else
    url="https://www.cloudflare.com/cdn-cgi/trace"
    t0=$(nhc_now_ms)
    timing=$(curl -s -o /dev/null --max-time 8 -w '%{time_connect} %{time_appconnect} %{time_starttransfer} %{http_code}' "$url" 2>/dev/null)
    read -r t_conn t_tls t_ttfb http_code <<<"$timing"
    p50=""
    if [ "$TOOL_http" = oha ]; then
      p50=$(oha -n 5 -c 1 --no-tui --output-format json "$url" 2>/dev/null | jq -r '.latencyPercentiles.p50 // empty' 2>/dev/null)
      [ -n "$p50" ] && p50=$(awk -v s="$p50" 'BEGIN { printf "%.0f", s * 1000 }')
    fi
    dur=$(( $(nhc_now_ms) - t0 ))
    if [ "${http_code:-000}" = 000 ] || [ -z "${t_ttfb:-}" ]; then
      nhc_record "$D" perf.https_timing ERROR "" ms "TTFB <300 OK, <1000 WARN" "heuristic" curl "www.cloudflare.com" "$VALID" "$dur" \
        "HTTPS request to www.cloudflare.com failed" "check for a proxy or TLS-intercepting middlebox (anomalies dimension)"
    else
      ttfb_ms=$(awk -v s="$t_ttfb" 'BEGIN { printf "%.0f", s * 1000 }')
      conn_ms=$(awk -v s="$t_conn" 'BEGIN { printf "%.0f", s * 1000 }')
      tls_ms=$(awk -v a="$t_tls" -v c="$t_conn" 'BEGIN { printf "%.0f", (a - c) * 1000 }')
      st=$(nhc_band "$ttfb_ms" 300 1000)
      nhc_record "$D" perf.https_timing "$st" "$ttfb_ms" ms "TTFB <300 OK, <1000 WARN" "heuristic" "curl${p50:+,oha}" "www.cloudflare.com" "$VALID" "$dur" \
        "connect ${conn_ms} ms, TLS ${tls_ms} ms, TTFB ${ttfb_ms} ms${p50:+, oha p50 over 5 requests ${p50} ms}" \
        "a TLS phase far above the connect time points at a middlebox or proxy"
    fi
  fi
fi

# perf.lan_throughput — only with --peer=<host> running `iperf3 -s`
if [ -n "$NHC_PEER" ]; then
  if [ "$TOOL_lan" = none ]; then
    nhc_skip "$D" perf.lan_throughput "no iperf3 ($(nhc_install_hint iperf3))"
  else
    t0=$(nhc_now_ms)
    mbps=$(run_bounded 15 iperf3 -c "$NHC_PEER" -t 5 -f m 2>/dev/null | nhc_parse_iperf3_receiver_mbps)
    dur=$(( $(nhc_now_ms) - t0 ))
    ver=$(nhc_tool_version iperf3)
    floor_note=""
    awk -v v="$ver" 'BEGIN { split(v, a, "."); exit !((a[1] + 0) < 3 || ((a[1] + 0) == 3 && (a[2] + 0) < 22)) }' && floor_note=" (iperf3 ${ver} is below the 3.22 floor; upgrade it)"
    if [ -z "$mbps" ]; then
      nhc_record "$D" perf.lan_throughput ERROR "" "Mbit/s" "wired >=900 OK; Wi-Fi >=50% of PHY rate OK" "heuristic" iperf3 "$NHC_PEER" true "$dur" \
        "no iperf3 result from ${NHC_PEER}${floor_note}" "start 'iperf3 -s' on the peer and check the firewall"
    else
      if [ "${MEDIUM:-}" = ethernet ]; then
        st=$(nhc_band_hib "$mbps" 900 500); thr="wired 1 GbE >=900 OK, >=500 WARN"
      else
        rate="${WIFI_RATE_HINT:-}"
        if [ -z "$rate" ] && [ -f "${NHC_RUN_DIR}/wifi.kv" ]; then rate=$(sed -n 's/^WIFI_RATE=//p' "${NHC_RUN_DIR}/wifi.kv"); fi
        if [ -n "$rate" ] && [ "$rate" -gt 0 ] 2>/dev/null; then
          pct=$(awk -v m="$mbps" -v r="$rate" 'BEGIN { printf "%.0f", m * 100 / r }')
          st=$(nhc_band_hib "$pct" 50 25); thr="Wi-Fi >=50% of PHY rate (${rate} Mbit/s) OK, >=25% WARN"
        else
          st=OK; thr="Wi-Fi PHY rate unknown: reported only"
        fi
      fi
      [ -n "$floor_note" ] && st=$(nhc_worse "$st" WARN)
      nhc_record "$D" perf.lan_throughput "$st" "$mbps" "Mbit/s" "$thr" "heuristic: TCP over 1 GbE tops out ~940 Mbit/s; 802.11 yields 50-70% of PHY" iperf3 "$NHC_PEER" true "$dur" \
        "LAN TCP throughput to ${NHC_PEER}: ${mbps} Mbit/s${floor_note}" "on Wi-Fi compare with the PHY rate; on wired, check duplex and cabling"
    fi
  fi
fi

nhc_emit_dimension "$D" PERF
