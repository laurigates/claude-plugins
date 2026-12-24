#!/usr/bin/env bash
# shellcheck disable=SC1090,SC2154  # NHC_*/TOOL_* and state keys are assigned in sourced lib/ files and the state env
# check-anomalies.sh — gateway MAC and security facts against the per-network
# baseline, ARP conflicts, device inventory, TLS interception, throughput drift.
#
# Reads the neighbour cache as captured BEFORE any active probe for the
# gateway-MAC and conflict checks; the inventory re-reads it after a --sweep.
# Writes the baseline (0600) under ${XDG_CACHE_HOME:-~/.cache}/network-health-check/.
#
# Usage: check-anomalies.sh [run.sh options]
# Egress: www.cloudflare.com (TLS interception) unless --no-external.
# Exit: 0 OK/WARN, 1 ERROR, 2 usage error.
#
# set -u only: a diagnostic must reach every check even when one probe fails.
set -u

# shellcheck disable=SC1091
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
nhc_check_init anomalies "$@"
# shellcheck disable=SC1091
source "${NHC_LIB_DIR}/baseline.sh"
D=anomalies

if [ "$NHC_OS" = unsupported ]; then
  nhc_unsupported_platform "$D"
  nhc_emit_dimension "$D" ANOMALIES; exit $?
fi

ARP_TOOL=$( [ "$NHC_OS" = macos ] && echo arp || echo ip-neigh)

# anom.arp_conflicts — passive cache read, false positives already filtered
CONF=$(nhc_neighbor_conflicts < "${NEIGHBORS_FILE:-/dev/null}")
if [ -z "$CONF" ]; then
  nhc_record "$D" anom.arp_conflicts OK 0 conflicts "no IP with >1 MAC; gateway IP owned by one MAC" "RFC 5227; RFC 826 (ARP has no authentication)" "$ARP_TOOL" "" true 0 \
    "no duplicate IP or MAC in the neighbour cache" ""
else
  st=WARN; msg=""
  while read -r kind a b; do
    case "$kind" in
      IP_MULTI_MAC) st=ERROR; msg="${msg:+$msg; }IP ${a} claimed by ${b}" ;;
      MAC_MULTI_IP)
        if [[ ",$b," == *",${GATEWAY:-x},"* ]]; then st=ERROR; msg="${msg:+$msg; }gateway IP shares MAC ${a} with ${b} (ARP spoofing indicator)"
        else msg="${msg:+$msg; }MAC ${a} answers for ${b}"; fi ;;
    esac
  done <<<"$CONF"
  nhc_record "$D" anom.arp_conflicts "$st" "$(wc -l <<<"$CONF" | tr -d ' ')" conflicts "no IP with >1 MAC; gateway IP owned by one MAC" "RFC 5227; RFC 826" "$ARP_TOOL" "" true 0 \
    "$msg" "identify the device by MAC vendor (layer2-discovery); a gateway conflict means someone may be intercepting traffic"
fi

# anom.inventory — after --sweep, the refreshed cache; otherwise the passive copy
if [ "$NHC_SWEEP" = 1 ] && [ -s "${NHC_RUN_DIR}/sweep.hosts" ]; then
  nhc_read_neighbors_now > "${NHC_RUN_DIR}/neighbors.after"
  INV_FILE="${NHC_RUN_DIR}/neighbors.after"; inv_src="cache after --sweep"
else
  INV_FILE="${NEIGHBORS_FILE:-/dev/null}"; inv_src="passive cache (devices idle since their entry expired are missing; --sweep fills it)"
fi
n_dev=$(sed '/^$/d' "$INV_FILE" 2>/dev/null | wc -l | tr -d ' ')
n_laa=0
while read -r _ inv_mac _; do
  [ -n "$inv_mac" ] && nhc_mac_is_laa "$inv_mac" && n_laa=$((n_laa + 1))
done < "$INV_FILE"
iot=""
oui_db=""
for cand in "${NHC_OUI_DB:-}" /opt/homebrew/share/nmap/nmap-mac-prefixes /usr/local/share/nmap/nmap-mac-prefixes /usr/share/nmap/nmap-mac-prefixes; do
  [ -n "$cand" ] && [ -f "$cand" ] && { oui_db="$cand"; break; }
done
if [ -n "$oui_db" ]; then
  iot=$(while read -r _ inv_mac _; do
    [ -n "$inv_mac" ] || continue
    pfx=$(tr -d ':' <<<"${inv_mac:0:8}" | tr 'a-f' 'A-F')
    awk -v p="$pfx" '$1 == p { $1 = ""; print substr($0, 2); exit }' "$oui_db"
  done < "$INV_FILE" | nhc_count_iot_vendors)
fi
[ "$iot" = 0 ] && iot=""
# Facts for the baseline use the inventory file chosen here.
NEIGHBORS_FILE="$INV_FILE" nhc_current_facts > "${NHC_RUN_DIR}/facts.env"
nhc_record "$D" anom.inventory INFO "$n_dev" devices "new devices vs baseline graded in anom.baseline_drift" "NIST SP 800-53 CM-8 (component inventory), home scale" "$ARP_TOOL" "" true 0 \
  "${n_dev} devices from the ${inv_src}; ${n_laa} randomized MACs${iot:+; ${iot} IoT-vendor devices share this segment}" \
  "$( [ -n "$iot" ] && [ "$iot" -gt 0 ] 2>/dev/null && echo 'put IoT devices on a separate guest/IoT network or VLAN' )"

# anom.tls_interception — certificate chain to a public endpoint
if ! nhc_external_allowed || [ "$TOOL_curl" = none ]; then
  nhc_skip "$D" anom.tls_interception "--no-external or no curl"
else
  curl -s -o /dev/null --max-time 6 https://www.cloudflare.com/cdn-cgi/trace 2>/dev/null; crc=$?
  issuer=""
  if [ "$TOOL_tls" = tlsx ]; then
    issuer=$(run_bounded 10 tlsx -u www.cloudflare.com -p 443 -j -silent -timeout 5 2>/dev/null | sed -n 's/.*"issuer_org":\["\{0,1\}\([^]"]*\).*/\1/p' | head -n1)
  elif [ "$TOOL_tls" = openssl ]; then
    issuer=$(run_bounded 8 openssl s_client -connect www.cloudflare.com:443 -servername www.cloudflare.com </dev/null 2>/dev/null | openssl x509 -noout -issuer 2>/dev/null | sed -n 's/.*O *= *\([^,/]*\).*/\1/p')
  fi
  known='Google Trust Services|Let.s Encrypt|ISRG|DigiCert|Sectigo|GlobalSign|SSL Corporation|SSL.com|Amazon|Entrust|Cloudflare|Microsoft|IdenTrust|GoDaddy|Buypass|Certainly|Apple'
  if [ "$crc" = 60 ] || [ "$crc" = 35 ]; then
    nhc_record "$D" anom.tls_interception ERROR "${issuer:-untrusted}" "" "chain validates; issuer is a public CA" "heuristic; Durumeric et al., NDSS 2017" "curl,${TOOL_tls}" "www.cloudflare.com" true 0 \
      "TLS to www.cloudflare.com fails certificate validation (curl exit ${crc}): interception by a proxy or middlebox" "find the intercepting proxy; on a managed device this may be expected"
  elif [ "$crc" != 0 ]; then
    nhc_skip "$D" anom.tls_interception "HTTPS request failed (curl exit ${crc})" curl
  elif [ -n "$issuer" ] && ! grep -Eq "$known" <<<"$issuer"; then
    nhc_record "$D" anom.tls_interception WARN "$issuer" "" "issuer is a public CA" "heuristic; Durumeric et al., NDSS 2017" "curl,${TOOL_tls}" "www.cloudflare.com" true 0 \
      "certificate validates but is issued by '${issuer}', not a known public CA: a locally trusted interception root" "check the system keychain/trust store for an unexpected root CA"
  else
    nhc_record "$D" anom.tls_interception OK "${issuer:-validated}" "" "chain validates; issuer is a public CA" "heuristic" "curl${issuer:+,$TOOL_tls}" "www.cloudflare.com" true 0 \
      "certificate chain validates${issuer:+, issuer ${issuer}}" ""
  fi
fi

# anom.gateway_mac + anom.baseline_drift — the per-network baseline
if [ "$NHC_BASELINE" = off ]; then
  nhc_skip "$D" anom.baseline_drift "--baseline=off"
elif [ -z "${NETWORK_ID:-}" ]; then
  nhc_skip "$D" anom.baseline_drift "no gateway MAC, so no network identity to key a baseline on"
else
  BASE=$(nhc_baseline_file)
  SIBLING=""
  DHCP_BASE=""
  if [ "$NHC_BASELINE" != accept ] && [ ! -f "$BASE" ]; then
    DHCP_BASE=$(nhc_baseline_dhcp_changed)
    [ -z "$DHCP_BASE" ] && SIBLING=$(nhc_baseline_sibling)
  fi
  if [ -n "$DHCP_BASE" ]; then
    # Known gateway and subnet, another DHCP server. No baseline is written, so
    # the ERROR repeats until --baseline=accept.
    old_dhcp=$( (source "$DHCP_BASE"; echo "${DHCP_SERVER:-}") 2>/dev/null)
    # What else differs helps find the new server, and accept would store it.
    also=$(nhc_baseline_diff "$DHCP_BASE" "${NHC_RUN_DIR}/facts.env" \
      | awk '$1 == "CHANGED" { printf "; %s %s -> %s", $2, $3, $4 } $1 == "NEW_DEVICES" { printf "; new devices %s", $2 }')
    nhc_record "$D" anom.gateway_mac OK matches "" "matches baseline" "RFC 826; arpwatch technique" "$ARP_TOOL" "" true 0 \
      "gateway MAC matches the baseline" ""
    nhc_record "$D" anom.baseline_drift ERROR "changed" "" "security facts match the baseline" "heuristic (exact match)" baseline "" true 0 \
      "security facts changed: DHCP_SERVER ${old_dhcp} -> ${DHCP_SERVER}${also}" "a rogue DHCP server can redirect all traffic: find the device with that address (layer2-discovery); if you moved DHCP yourself, it is the second server of a failover pair, or this is another site with the same gateway MAC, --baseline=accept records it"
  elif [ -n "$SIBLING" ]; then
    # Same subnet (and DHCP server where both runs know it), new gateway MAC.
    # Consumer routers share addressing (192.168.1.0/24, server .1), so this
    # cannot tell a new router or another network from ARP spoofing: WARN.
    # An IP claimed by two MACs in this cache is the ERROR (anom.arp_conflicts).
    # No baseline is written, so the WARN repeats until --baseline=accept.
    old_mac=$( (source "$SIBLING"; echo "${GATEWAY_MAC:-}") 2>/dev/null)
    old_dhcp=$( (source "$SIBLING"; echo "${DHCP_SERVER:-}") 2>/dev/null)
    same_what="same subnet and DHCP server"
    if [ -z "${DHCP_SERVER:-}" ] || [ -z "$old_dhcp" ]; then same_what="same subnet; DHCP server unknown"; fi
    nhc_record "$D" anom.gateway_mac WARN changed "" "matches the baseline of a network with this addressing" "RFC 826; arpwatch technique" "$ARP_TOOL" "" true 0 \
      "gateway MAC differs from a known network with the ${same_what}: ${old_mac} -> ${GATEWAY_MAC:-unknown}" \
      "a new router, a different network with the same addressing, or ARP spoofing of the gateway (layer2-discovery); if it is a router or network you trust, --baseline=accept records it"
    nhc_record "$D" anom.baseline_drift INFO "held" "" "first run writes, later runs diff" "arpwatch-style baseline" baseline "" true 0 \
      "baseline not written until the gateway MAC is confirmed with --baseline=accept" ""
  elif [ "$NHC_BASELINE" = accept ] || [ ! -f "$BASE" ]; then
    reason=$( [ "$NHC_BASELINE" = accept ] && echo "re-baselined (--baseline=accept)" || echo "first run on this network: baseline written" )
    if [ "$NHC_BASELINE" != accept ] && nhc_baseline_subnet_known; then
      reason="${reason}; a known network also uses ${SUBNET}, so if you have not moved, both its gateway and its DHCP server changed"
    fi
    if nhc_baseline_write "${NHC_RUN_DIR}/facts.env"; then
      nhc_record "$D" anom.baseline_drift INFO "written" "" "first run writes, later runs diff" "arpwatch-style baseline" baseline "" true 0 \
        "${reason} (network ${NETWORK_ID})" ""
    else
      nhc_skip "$D" anom.baseline_drift "could not write the baseline under $(nhc_cache_root)"
    fi
    nhc_record "$D" anom.gateway_mac OK recorded "" "matches baseline" "RFC 826; arpwatch technique" "$ARP_TOOL" "" true 0 \
      "gateway MAC recorded as the baseline" ""
  else
    DIFF=$(nhc_baseline_diff "$BASE" "${NHC_RUN_DIR}/facts.env")
    # A changed gateway MAC never gets here: it changes NETWORK_ID.
    nhc_record "$D" anom.gateway_mac OK matches "" "matches baseline" "RFC 826; arpwatch technique" "$ARP_TOOL" "" true 0 \
      "gateway MAC matches the baseline" ""
    changed=$(awk '$1 == "CHANGED" { printf "%s%s %s -> %s", sep, $2, $3, $4; sep = "; " }' <<<"$DIFF")
    new_dev=$(awk '$1 == "NEW_DEVICES" { print $2 }' <<<"$DIFF")
    if [ -n "$changed" ]; then
      nhc_record "$D" anom.baseline_drift ERROR "changed" "" "security facts match the baseline" "heuristic (exact match)" baseline "" true 0 \
        "security facts changed: ${changed}" "confirm each change was intended (new router, ISP DNS change), then --baseline=accept"
    elif [ -n "$new_dev" ]; then
      nhc_record "$D" anom.baseline_drift WARN "new devices" "" "no device absent from the baseline" "heuristic; arpwatch new-station" baseline "" true 0 \
        "devices not seen before: ${new_dev}" "identify them by vendor (layer2-discovery); each is reported once, then remembered"
    else
      nhc_record "$D" anom.baseline_drift OK "unchanged" "" "security facts match the baseline" "heuristic (exact match)" baseline "" true 0 \
        "resolvers, DHCP server, RA sources, subnet and known devices match the baseline" ""
    fi
    # arpwatch semantics: a new station is reported once, then remembered.
    if [ -n "$new_dev" ]; then
      merged=$( { (source "$BASE"; echo "${INVENTORY:-}"); echo "$new_dev"; } | tr ',' '\n' | nhc_sorted_csv)
      grep -v '^INVENTORY=' "$BASE" > "${NHC_RUN_DIR}/base.tmp"
      printf 'INVENTORY=%q\n' "$merged" >> "${NHC_RUN_DIR}/base.tmp"
      nhc_baseline_write "${NHC_RUN_DIR}/base.tmp"
    fi
    nhc_baseline_add_missing "${NHC_RUN_DIR}/facts.env"
    touch "$BASE" 2>/dev/null # last used; nhc_baseline_dhcp_changed compares with the newest
  fi

  # Throughput drift: rolling median of the last 10 runs, never a best-seen
  # value (ISP variance would keep best-seen permanently WARN).
  if [ -f "${NHC_RUN_DIR}/perf.extra" ]; then
    # shellcheck disable=SC1091
    source "${NHC_RUN_DIR}/perf.extra"
    HIST="$(dirname "$(nhc_baseline_file)")/perf.history"
    if [ -f "$HIST" ] && [ "$(wc -l < "$HIST" | tr -d ' ')" -ge 5 ]; then
      med=$(awk '{ print $1 }' "$HIST" | nhc_sample_stats | sed -n 's/^MEDIAN=//p')
      if [ -n "$med" ] && awk -v c="$PERF_DL_MBPS" -v m="$med" 'BEGIN { exit !(c < 0.7 * m) }'; then
        nhc_record "$D" anom.perf_drift WARN "$PERF_DL_MBPS" "Mbit/s" "download >=70% of the rolling median" "heuristic" networkQuality "" "$(nhc_validity perf)" 0 \
          "download ${PERF_DL_MBPS} Mbit/s is below 70% of this network's median ${med} Mbit/s" "re-run wired to separate Wi-Fi from WAN; then contact the ISP"
      fi
    fi
    # Only a valid run (no VPN on the default route, idle link) feeds the median,
    # and only on a network with a baseline: a held one has no directory yet.
    if [ "$(nhc_validity perf)" = true ] && [ -f "$(nhc_baseline_file)" ]; then
      ( umask 077; { cat "$HIST" 2>/dev/null; echo "${PERF_DL_MBPS} ${PERF_UL_MBPS}"; } | tail -n 10 > "${HIST}.tmp" && mv "${HIST}.tmp" "$HIST" )
    fi
  fi
fi

if [ "$NHC_PRIVILEGED" = 1 ] && nhc_tier_at_least deep; then
  nhc_record "$D" anom.connections INFO "" "" "" "" rustnet "" true 0 \
    "per-process connection capture needs root; run by hand: sudo rustnet --headless --duration 10 --output json" ""
fi

nhc_emit_dimension "$D" ANOMALIES
