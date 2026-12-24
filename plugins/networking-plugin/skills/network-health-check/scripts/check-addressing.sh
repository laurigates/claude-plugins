#!/usr/bin/env bash
# shellcheck disable=SC1090,SC2154  # NHC_*/TOOL_* and state keys are assigned in sourced lib/ files and the state env
# check-addressing.sh — DHCP lease sanity, default routes, IPv6 health and RA
# sources, path MTU, clock offset, captive portal; standard tier adds the
# double-NAT / CGNAT hint from the path.
#
# Usage: check-addressing.sh [run.sh options]
# Egress: 1.1.1.1 (DF pings, path), 2606:4700:4700::1111 (ICMPv6), and
#         time.apple.com + captive.apple.com (macOS) or cp.cloudflare.com
#         (Linux) unless --no-external.
# Exit: 0 OK/WARN, 1 ERROR, 2 usage error.
#
# set -u only: a diagnostic must reach every check even when one probe fails.
set -u

# shellcheck disable=SC1091
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
nhc_check_init addressing "$@"
D=addressing

if [ "$NHC_OS" = unsupported ]; then
  nhc_unsupported_platform "$D"
  nhc_emit_dimension "$D" ADDRESSING; exit $?
fi

# addr.lease_sanity
if [ -z "${DHCP_SERVER:-}${DHCP_LEASE_SECS:-}" ]; then
  nhc_skip "$D" addr.lease_sanity "no DHCP lease found (static address, or nmcli absent on Linux)"
else
  st=OK; notes=""
  if [ -n "${DHCP_LEASE_SECS:-}" ] && [ "$DHCP_LEASE_SECS" -lt 600 ] 2>/dev/null; then st=WARN; notes="lease ${DHCP_LEASE_SECS}s is under 10 min"; fi
  if [ -n "${DHCP_ROUTER:-}" ] && [ -n "${SUBNET:-}" ] && ! nhc_ip_in_cidr "$DHCP_ROUTER" "$SUBNET"; then
    st=ERROR; notes="${notes:+$notes; }router ${DHCP_ROUTER} is outside ${SUBNET}"
  fi
  if [ -n "${DHCP_MASK:-}" ] && [ -n "${PREFIXLEN:-}" ] && [ "$(nhc_mask_to_prefix "$DHCP_MASK")" != "$PREFIXLEN" ]; then
    st=$(nhc_worse "$st" WARN); notes="${notes:+$notes; }offered mask ${DHCP_MASK} differs from /${PREFIXLEN}"
  fi
  for dns_ip in ${DHCP_DNS:-}; do
    case "$(nhc_ip_class "$dns_ip")" in private|ula|linklocal) ;;
      *) st=$(nhc_worse "$st" WARN); notes="${notes:+$notes; }DHCP offers off-LAN resolver ${dns_ip}" ;; esac
  done
  nhc_record "$D" addr.lease_sanity "$st" "${DHCP_LEASE_SECS:-}" s "lease >=10 min; router on-subnet; mask matches" "RFC 2131/2132" \
    "$( [ "$NHC_OS" = macos ] && echo ipconfig || echo nmcli)" "" true 0 \
    "DHCP server ${DHCP_SERVER:-?}, lease ${DHCP_LEASE_SECS:-?}s, router ${DHCP_ROUTER:-?}${notes:+; $notes}" \
    "an off-subnet router or foreign DNS in the offer points at a rogue DHCP server; check addr.dhcp_servers with --privileged"
fi

# addr.routing_sanity — more than one default route on different physical interfaces
phys_defaults=$(tr ';' '\n' <<<"${DEFAULT_ROUTES:-}" | awk 'NF == 2' | while read -r rgw rif; do
  nhc_iface_is_tunnel "$rif" || case "$rgw" in (link*|-) ;; (*) echo "$rif" ;; esac # "(" or bash 3.2 ends the $( ) here
done | sort -u)
n_def=$(sed '/^$/d' <<<"$phys_defaults" | wc -l | tr -d ' ')
if [ "$n_def" -gt 1 ]; then
  nhc_record "$D" addr.routing_sanity WARN "$n_def" routes "one physical default route" "heuristic" \
    "$( [ "$NHC_OS" = macos ] && echo netstat || echo ip)" "" true 0 \
    "default routes on $(paste -sd, - <<<"$phys_defaults"); traffic may leave by an unexpected interface" "disconnect the unused interface or set service order (interface-state)"
else
  nhc_record "$D" addr.routing_sanity OK "$n_def" routes "one physical default route" "heuristic" \
    "$( [ "$NHC_OS" = macos ] && echo netstat || echo ip)" "" true 0 "single default route via ${IFACE:-?}" ""
fi

# addr.ipv6_ra — RA sources seen on the active interface (utun system tunnels excluded)
n_ra=$(wc -w <<<"${RA_ROUTERS:-}" | tr -d ' ')
if [ "$n_ra" -gt 1 ]; then
  nhc_record "$D" addr.ipv6_ra ERROR "$n_ra" routers "a single RA source" "RFC 6104 (rogue RA); RFC 6105 (RA-Guard)" \
    "$( [ "$NHC_OS" = macos ] && echo ndp || echo ip)" "" true 0 \
    "${n_ra} IPv6 routers advertise on ${IFACE}: ${RA_ROUTERS}" "find the second router (layer2-discovery); enable RA-Guard on the switch"
elif [ "$n_ra" -eq 1 ]; then
  nhc_record "$D" addr.ipv6_ra OK 1 routers "a single RA source" "RFC 6104" "$( [ "$NHC_OS" = macos ] && echo ndp || echo ip)" "" true 0 \
    "one IPv6 router on ${IFACE}" ""
else
  nhc_record "$D" addr.ipv6_ra OK 0 routers "a single RA source" "RFC 6104" "$( [ "$NHC_OS" = macos ] && echo ndp || echo ip)" "" true 0 \
    "no IPv6 router advertisements on ${IFACE}" ""
fi

# addr.ipv6_health
if [ -z "${V6_GLOBAL:-}" ] && [ "${V6_TEMP:-no}" = no ]; then
  nhc_record "$D" addr.ipv6_health INFO absent "" "v6 working or cleanly absent" "RFC 8305 (Happy Eyeballs v2)" none "" true 0 "no global IPv6 address" ""
else
  eui=""; for a in ${V6_GLOBAL:-}; do nhc_v6_is_eui64 "$a" && eui="$a"; done
  reach=unknown; egress=""
  if nhc_external_allowed && [ "$TOOL_latency" != none ]; then
    egress="2606:4700:4700::1111"
    if [ "$NHC_OS" = macos ]; then
      ping6 -c 3 -i 0.2 2606:4700:4700::1111 >/dev/null 2>&1 && reach=yes || reach=no
    else
      ping -6 -c 3 -i 0.2 2606:4700:4700::1111 >/dev/null 2>&1 && reach=yes || reach=no
    fi
  fi
  st=OK; msg="global IPv6 present, reachability ${reach}"
  [ "$reach" = no ] && { st=WARN; msg="global IPv6 address but no IPv6 internet reachability (slow Happy Eyeballs fallbacks)"; }
  [ -n "$eui" ] && { st=$(nhc_worse "$st" WARN); msg="${msg}; EUI-64 address in use (embeds the MAC)"; }
  [ "${V6_TEMP:-no}" = yes ] && msg="${msg}; temporary addresses in use"
  nhc_record "$D" addr.ipv6_health "$st" "$reach" "" "reachable, or cleanly absent; no EUI-64" "RFC 8981 (temporary addresses); RFC 7217" "$TOOL_latency" "$egress" true 0 \
    "$msg" "enable privacy/stable-opaque addresses; if v6 is broken, fix it at the router or disable RA"
fi

# addr.path_mtu — DF pings to 1.1.1.1: 1472 B payload = 1500 MTU
if ! nhc_external_allowed; then
  nhc_skip "$D" addr.path_mtu "--no-external"
elif ! command -v ping >/dev/null 2>&1; then
  nhc_skip "$D" addr.path_mtu "no ping"
else
  df_ping() {
    if [ "$NHC_OS" = macos ]; then ping -D -c 1 -t 2 -s "$1" 1.1.1.1 >/dev/null 2>&1
    else ping -M "do" -c 1 -W 2 -s "$1" 1.1.1.1 >/dev/null 2>&1; fi
  }
  t0=$(nhc_now_ms); mtu=""
  for size in 1472 1464 1452 1432 1400 1372 1252; do
    if df_ping "$size"; then mtu=$(( size + 28 )); break; fi
  done
  dur=$(( $(nhc_now_ms) - t0 ))
  if [ -z "$mtu" ]; then
    nhc_record "$D" addr.path_mtu WARN "" bytes "1500, or 1492/1480 known encapsulation" "RFC 2923 (PMTUD black holes); RFC 4821" ping "1.1.1.1" true "$dur" \
      "no DF probe down to 1280 B got through (ICMP filtered, or a PMTU black hole)" "test a large HTTPS download; check MSS clamping on the router"
  else
    case "$mtu" in 1500|1492|1480) st=OK ;; *) st=WARN ;; esac
    nhc_record "$D" addr.path_mtu "$st" "$mtu" bytes "1500, or 1492 (PPPoE) / 1480 (6in4)" "RFC 8201; RFC 4821" ping "1.1.1.1" true "$dur" \
      "path MTU to 1.1.1.1 is ${mtu}" "below 1492 suggests a tunnel; enable MSS clamping on the router"
  fi
fi

# addr.ntp — clock offset (query only, never sets the clock)
if [ "$NHC_OS" = macos ]; then
  if ! nhc_external_allowed; then
    nhc_skip "$D" addr.ntp "--no-external"
  else
    off=$(run_bounded 6 sntp -t 2 time.apple.com 2>/dev/null | awk '$1 ~ /^[+-]?[0-9.]+$/ { print $1; exit }')
    if [ -z "$off" ]; then
      nhc_record "$D" addr.ntp ERROR "" s "|offset| <0.1 s OK, <1 s WARN" "RFC 5905; Kerberos 5 min skew" sntp "time.apple.com" true 0 \
        "NTP query to time.apple.com got no answer" "check that UDP 123 is not blocked"
    else
      st=$(awk -v o="$off" 'BEGIN { if (o < 0) o = -o; if (o < 0.1) print "OK"; else if (o < 1) print "WARN"; else print "ERROR" }')
      nhc_record "$D" addr.ntp "$st" "$off" s "|offset| <0.1 s OK, <1 s WARN" "RFC 5905; Kerberos default 5 min skew" sntp "time.apple.com" true 0 \
        "clock offset ${off} s" "enable automatic time (System Settings > General > Date & Time)"
    fi
  fi
else
  if command -v chronyc >/dev/null 2>&1; then
    off=$(chronyc tracking 2>/dev/null | awk '/^System time/ { v = $4; if ($6 == "slow") v = -v; print v }')
    if [ -n "$off" ]; then
      st=$(awk -v o="$off" 'BEGIN { if (o < 0) o = -o; if (o < 0.1) print "OK"; else if (o < 1) print "WARN"; else print "ERROR" }')
      nhc_record "$D" addr.ntp "$st" "$off" s "|offset| <0.1 s OK, <1 s WARN" "RFC 5905" chronyc "" true 0 "chrony system time offset ${off} s" "check chronyd sources"
    else
      nhc_skip "$D" addr.ntp "chronyc gave no tracking data" chronyc
    fi
  elif command -v timedatectl >/dev/null 2>&1; then
    sync=$(timedatectl show -p NTPSynchronized --value 2>/dev/null)
    st=OK; [ "$sync" != yes ] && st=WARN
    nhc_record "$D" addr.ntp "$st" "$sync" "" "NTPSynchronized=yes" "RFC 5905" timedatectl "" true 0 "NTP synchronized: ${sync:-unknown}" "enable systemd-timesyncd or chrony"
  else
    nhc_skip "$D" addr.ntp "no chronyc or timedatectl"
  fi
fi

# addr.captive_portal — the OS vendor's own probe URL
if ! nhc_external_allowed || [ "$TOOL_curl" = none ]; then
  nhc_skip "$D" addr.captive_portal "--no-external or no curl"
elif [ "$NHC_OS" = macos ]; then
  body=$(curl -s --max-time 5 http://captive.apple.com/hotspot-detect.html 2>/dev/null)
  if grep -q '<BODY>Success</BODY>' <<<"$body"; then
    nhc_record "$D" addr.captive_portal OK none "" "expected body" "RFC 8910 / 8908" curl "captive.apple.com" true 0 "no captive portal or HTTP interception" ""
  else
    nhc_record "$D" addr.captive_portal WARN altered "" "expected body" "RFC 8910 / 8908" curl "captive.apple.com" true 0 \
      "captive.apple.com returned an altered page: captive portal or transparent HTTP proxy" "log in to the portal; on a home network, look for an intercepting proxy"
  fi
else
  code=$(curl -s -o /dev/null --max-time 5 -w '%{http_code}' http://cp.cloudflare.com/generate_204 2>/dev/null)
  if [ "$code" = 204 ]; then
    nhc_record "$D" addr.captive_portal OK none "" "HTTP 204" "RFC 8910 / 8908" curl "cp.cloudflare.com" true 0 "no captive portal or HTTP interception" ""
  else
    nhc_record "$D" addr.captive_portal WARN "$code" "" "HTTP 204" "RFC 8910 / 8908" curl "cp.cloudflare.com" true 0 \
      "cp.cloudflare.com returned HTTP ${code}: captive portal or transparent HTTP proxy" "log in to the portal; on a home network, look for an intercepting proxy"
  fi
fi

# addr.nat_topology — standard tier: private or 100.64/10 hops past the gateway
if nhc_tier_at_least standard; then
  if ! nhc_external_allowed || [ "$TOOL_path" = none ]; then
    nhc_skip "$D" addr.nat_topology "--no-external or no path tool"
  else
    NAT=$(nhc_path_hops | awk '{ print $1, $2 }' | nhc_nat_topology)
    hint=$(nhc_kv NAT_HINT "$NAT")
    case "$hint" in
      double_nat) nhc_record "$D" addr.nat_topology WARN double_nat "" "one NAT layer" "heuristic" "$TOOL_path" "1.1.1.1" true 0 \
        "a private hop sits beyond the gateway: double NAT (breaks port forwarding, UPnP, some VoIP and gaming)" "put the ISP router in bridge mode or the inner router in AP mode" ;;
      cgnat) nhc_record "$D" addr.nat_topology INFO cgnat "" "one NAT layer" "RFC 6598 shared address space" "$TOOL_path" "1.1.1.1" true 0 \
        "a 100.64.0.0/10 hop: carrier-grade NAT; inbound connections cannot reach this network" "ask the ISP for a public IPv4 address or use IPv6" ;;
      *) nhc_record "$D" addr.nat_topology OK none "" "one NAT layer" "heuristic" "$TOOL_path" "1.1.1.1" true 0 \
        "first public hop is hop $(nhc_kv FIRST_PUBLIC_HOP "$NAT")" "" ;;
    esac
  fi
fi

# addr.dhcp_servers — rogue DHCP detection needs a raw broadcast (root)
if [ "$NHC_PRIVILEGED" = 1 ]; then
  nhc_record "$D" addr.dhcp_servers INFO "" "" "exactly one server" "nmap broadcast-dhcp-discover" nmap "" true 0 \
    "needs root; run by hand once: sudo nmap --script broadcast-dhcp-discover -e ${IFACE:-<iface>}" ""
else
  nhc_skip "$D" addr.dhcp_servers "needs-root:nmap broadcast-dhcp-discover (pass --privileged for the command)"
fi

nhc_emit_dimension "$D" ADDRESSING
