#!/usr/bin/env bash
# shellcheck disable=SC1090,SC2154  # sourced library: NHC_* and state keys come from the caller
# lib/state.sh — passive network state, collected ONCE per run and BEFORE any
# active probe.
#
# Order matters: an `nmap -sn` sweep (or even the latency pings) fills the
# ARP/NDP cache, so a gateway-MAC or duplicate-MAC check that reads the cache
# afterwards compares against state the run itself created. run.sh calls
# nhc_collect_state first and every check-<dim>.sh reads the result from
# $NHC_STATE_FILE. Nothing here sends a packet except the single gateway ping
# used when the gateway is missing from the ARP cache (GATEWAY_MAC_SOURCE=ping).

NHC_SYSFS_ROOT="${NHC_SYSFS_ROOT:-/sys}"
NHC_RESOLV_CONF="${NHC_RESOLV_CONF:-/etc/resolv.conf}"
NHC_PROC_WIRELESS="${NHC_PROC_WIRELESS:-/proc/net/wireless}"
NHC_SAMPLE_SECS="${NHC_SAMPLE_SECS:-1}"

nhc_state_put() { printf '%s=%q\n' "$1" "$2" >> "$NHC_STATE_FILE"; }

nhc_hash() {
  local hash_in="$1" out=""
  if command -v shasum >/dev/null 2>&1; then
    out=$(printf '%s' "$hash_in" | shasum -a 256 | cut -c1-16)
  elif command -v sha256sum >/dev/null 2>&1; then
    out=$(printf '%s' "$hash_in" | sha256sum | cut -c1-16)
  else
    out=$(printf '%s' "$hash_in" | cksum | awk '{print $1}')
  fi
  echo "$out"
}

# Interface byte/error counters -> "<rx_bytes> <tx_bytes> <ipkts> <ierrs> <opkts> <oerrs>"
nhc_iface_counters() {
  local if_name="$1"
  if [ "$NHC_OS" = macos ]; then
    netstat -ibn -I "$if_name" 2>/dev/null | awk '$3 ~ /^<Link/ { print $7, $10, $5, $6, $8, $9; exit }'
  else
    local base="${NHC_SYSFS_ROOT}/class/net/${if_name}/statistics" f vals=""
    for f in rx_bytes tx_bytes rx_packets rx_errors tx_packets tx_errors; do
      vals="${vals:+$vals }$(cat "${base}/${f}" 2>/dev/null || echo 0)"
    done
    echo "$vals"
  fi
}

nhc_collect_state_macos() {
  local route_out gw="" ifc="" def_if phys_if="" medium=other
  route_out=$(route -n get default 2>/dev/null)
  gw=$(nhc_parse_route_get_macos <<<"$route_out" | sed -n 's/^GATEWAY=//p')
  def_if=$(nhc_parse_route_get_macos <<<"$route_out" | sed -n 's/^IFACE=//p')
  ifc="$def_if"
  local vpn=false
  if [ -n "$def_if" ] && nhc_iface_is_tunnel "$def_if"; then
    vpn=true
    # The LAN side of a tunnelled host: the first default route on a
    # non-tunnel interface.
    local dr_gw dr_if
    while read -r dr_gw dr_if; do
      if ! nhc_iface_is_tunnel "$dr_if"; then phys_if="$dr_if"; gw="$dr_gw"; break; fi
    done < <(netstat -rn -f inet 2>/dev/null | nhc_parse_default_routes_macos)
    ifc="$phys_if"
  fi
  case "$gw" in *[!0-9.]*|"") gw="" ;; esac
  nhc_state_put DEFAULT_IFACE "$def_if"
  nhc_state_put IFACE "$ifc"
  nhc_state_put GATEWAY "$gw"
  nhc_state_put VPN "$vpn"
  nhc_state_put DEFAULT_ROUTES "$(netstat -rn -f inet 2>/dev/null | nhc_parse_default_routes_macos | tr '\n' ';')"

  if [ -n "$ifc" ]; then
    local hw_port
    hw_port=$(networksetup -listallhardwareports 2>/dev/null | awk -v d="$ifc" '/^Hardware Port:/ { sub(/^Hardware Port: /, ""); port = $0 } $1 == "Device:" && $2 == d { print port; exit }')
    case "$hw_port" in
      Wi-Fi|AirPort) medium=wifi ;;
      *Ethernet*|*Thunderbolt*|*LAN*) medium=ethernet ;;
    esac
  fi
  nhc_state_put MEDIUM "$medium"

  local if_out
  if_out=$(ifconfig "$ifc" 2>/dev/null)
  local addr_kv
  addr_kv=$(nhc_parse_ifconfig_macos <<<"$if_out")
  nhc_state_put LOCAL_IP "$(sed -n 's/^LOCAL_IP=//p' <<<"$addr_kv")"
  nhc_state_put PREFIXLEN "$(sed -n 's/^PREFIXLEN=//p' <<<"$addr_kv")"
  nhc_state_put V6_GLOBAL "$(sed -n 's/^V6_GLOBAL=//p' <<<"$addr_kv")"
  nhc_state_put V6_TEMP "$(sed -n 's/^V6_TEMP=//p' <<<"$addr_kv")"
  nhc_state_put AWDL "$(ifconfig awdl0 2>/dev/null | awk '$1 == "status:" { print $2 }')"

  # Neighbour cache: read BEFORE anything pings.
  local arp_raw
  arp_raw=$(arp -an 2>/dev/null | nhc_parse_arp_macos | awk -v i="$ifc" '$3 == i')
  printf '%s\n' "$arp_raw" | sed '/^$/d' > "${NHC_RUN_DIR}/neighbors.raw"
  nhc_state_put RA_ROUTERS "$(ndp -rn 2>/dev/null | nhc_parse_ndp_routers_macos "$ifc" | xargs)"

  local dhcp_kv
  dhcp_kv=$(ipconfig getpacket "$ifc" 2>/dev/null | sed -n '/^options:/,$p' | nhc_parse_dhcp_macos)
  nhc_state_put DHCP_SERVER "$(sed -n 's/^DHCP_SERVER=//p' <<<"$dhcp_kv")"
  nhc_state_put DHCP_LEASE_SECS "$(sed -n 's/^DHCP_LEASE_SECS=//p' <<<"$dhcp_kv")"
  nhc_state_put DHCP_MASK "$(sed -n 's/^DHCP_MASK=//p' <<<"$dhcp_kv")"
  nhc_state_put DHCP_ROUTER "$(sed -n 's/^DHCP_ROUTER=//p' <<<"$dhcp_kv")"
  nhc_state_put DHCP_DNS "$(sed -n 's/^DHCP_DNS=//p' <<<"$dhcp_kv")"

  nhc_state_put RESOLVERS "$(scutil --dns 2>/dev/null | nhc_parse_scutil_dns)"
  nhc_state_put WPAD_AUTODISCOVERY "$(scutil --proxy 2>/dev/null | awk '$1 == "ProxyAutoDiscoveryEnable" { print $3 }')"
}

nhc_collect_state_linux() {
  local route_out gw ifc def_if vpn=false medium=other
  route_out=$(ip route show default 2>/dev/null)
  gw=$(nhc_parse_ip_route_default <<<"$route_out" | sed -n 's/^GATEWAY=//p')
  def_if=$(nhc_parse_ip_route_default <<<"$route_out" | sed -n 's/^IFACE=//p')
  ifc="$def_if"
  if [ -n "$def_if" ] && nhc_iface_is_tunnel "$def_if"; then
    vpn=true
    local dr_gw dr_if
    while read -r dr_gw dr_if; do
      if ! nhc_iface_is_tunnel "$dr_if"; then ifc="$dr_if"; gw="$dr_gw"; break; fi
    done < <(nhc_parse_default_routes_linux <<<"$route_out")
  fi
  case "$gw" in *[!0-9.]*|"") gw="" ;; esac
  nhc_state_put DEFAULT_IFACE "$def_if"
  nhc_state_put IFACE "$ifc"
  nhc_state_put GATEWAY "$gw"
  nhc_state_put VPN "$vpn"
  nhc_state_put DEFAULT_ROUTES "$(nhc_parse_default_routes_linux <<<"$route_out" | tr '\n' ';')"
  if [ -n "$ifc" ] && { [ -d "${NHC_SYSFS_ROOT}/class/net/${ifc}/wireless" ] || [ -e "${NHC_SYSFS_ROOT}/class/net/${ifc}/phy80211" ]; }; then
    medium=wifi
  elif [ -n "$ifc" ] && [ -e "${NHC_SYSFS_ROOT}/class/net/${ifc}/device" ]; then
    medium=ethernet
  fi
  nhc_state_put MEDIUM "$medium"

  local addr_kv
  addr_kv=$(ip addr show dev "$ifc" 2>/dev/null | nhc_parse_ip_addr)
  nhc_state_put LOCAL_IP "$(sed -n 's/^LOCAL_IP=//p' <<<"$addr_kv")"
  nhc_state_put PREFIXLEN "$(sed -n 's/^PREFIXLEN=//p' <<<"$addr_kv")"
  nhc_state_put V6_GLOBAL "$(sed -n 's/^V6_GLOBAL=//p' <<<"$addr_kv")"
  nhc_state_put V6_TEMP "$(sed -n 's/^V6_TEMP=//p' <<<"$addr_kv")"
  nhc_state_put AWDL ""

  ip neigh show 2>/dev/null | nhc_parse_ip_neigh | awk -v i="$ifc" '$3 == i' > "${NHC_RUN_DIR}/neighbors.raw"
  nhc_state_put RA_ROUTERS "$(ip -6 route show default 2>/dev/null | nhc_parse_ip6_default_routers "$ifc" | xargs)"

  local dhcp_kv=""
  if command -v nmcli >/dev/null 2>&1; then
    dhcp_kv=$(nmcli -t -f DHCP4 device show "$ifc" 2>/dev/null | nhc_parse_dhcp_nmcli)
  fi
  nhc_state_put DHCP_SERVER "$(sed -n 's/^DHCP_SERVER=//p' <<<"$dhcp_kv")"
  nhc_state_put DHCP_LEASE_SECS "$(sed -n 's/^DHCP_LEASE_SECS=//p' <<<"$dhcp_kv")"
  nhc_state_put DHCP_MASK "$(sed -n 's/^DHCP_MASK=//p' <<<"$dhcp_kv")"
  nhc_state_put DHCP_ROUTER "$(sed -n 's/^DHCP_ROUTER=//p' <<<"$dhcp_kv")"
  nhc_state_put DHCP_DNS "$(sed -n 's/^DHCP_DNS=//p' <<<"$dhcp_kv")"

  local resolvers=""
  if command -v resolvectl >/dev/null 2>&1; then
    resolvers=$(resolvectl dns 2>/dev/null | nhc_parse_resolvectl_dns "$ifc")
  fi
  [ -z "$resolvers" ] && resolvers=$(nhc_parse_resolv_conf < "$NHC_RESOLV_CONF" 2>/dev/null)
  nhc_state_put RESOLVERS "$resolvers"
  nhc_state_put WPAD_AUTODISCOVERY ""
}

# nhc_collect_state — write $NHC_STATE_FILE (KEY=%q lines)
nhc_collect_state() {
  NHC_STATE_FILE="${NHC_RUN_DIR}/state.env"
  export NHC_STATE_FILE
  : > "$NHC_STATE_FILE"
  nhc_state_put OS "$NHC_OS"
  [ "$NHC_OS" = unsupported ] && return 0
  if [ "$NHC_OS" = macos ]; then nhc_collect_state_macos; else nhc_collect_state_linux; fi
  # shellcheck disable=SC1090
  source "$NHC_STATE_FILE"

  # Gateway MAC from the cache as read above; one ping only when it is absent.
  local gw_mac="" gw_src=cache
  gw_mac=$(awk -v g="$GATEWAY" '$1 == g { print $2; exit }' "${NHC_RUN_DIR}/neighbors.raw" 2>/dev/null)
  if [ -z "$gw_mac" ] && [ -n "$GATEWAY" ]; then
    # -W is milliseconds on macOS and seconds on Linux: wait 1 s on both.
    if [ "$NHC_OS" = macos ]; then
      ping -c 1 -W 1000 "$GATEWAY" >/dev/null 2>&1 || true
      gw_mac=$(arp -n "$GATEWAY" 2>/dev/null | nhc_parse_arp_macos | awk '{ print $2; exit }')
    else
      ping -c 1 -W 1 "$GATEWAY" >/dev/null 2>&1 || true
      gw_mac=$(ip neigh show "$GATEWAY" 2>/dev/null | nhc_parse_ip_neigh | awk '{ print $2; exit }')
    fi
    gw_src=ping
  fi
  nhc_state_put GATEWAY_MAC "$gw_mac"
  nhc_state_put GATEWAY_MAC_SOURCE "$gw_src"
  nhc_filter_neighbors < "${NHC_RUN_DIR}/neighbors.raw" > "${NHC_RUN_DIR}/neighbors.txt"
  nhc_state_put NEIGHBORS_FILE "${NHC_RUN_DIR}/neighbors.txt"

  local subnet=""
  if [ -n "${LOCAL_IP:-}" ] && [ -n "${PREFIXLEN:-}" ]; then
    subnet=$(nhc_cidr_network "$LOCAL_IP" "$PREFIXLEN")
  fi
  nhc_state_put SUBNET "$subnet"
  local net_id=""
  if [ -n "$gw_mac" ]; then
    net_id=$(nhc_hash "${gw_mac}|${DHCP_SERVER:-}|${subnet}")
  fi
  nhc_state_put NETWORK_ID "$net_id"

  # Background load: interface byte counters NHC_SAMPLE_SECS apart, plus the
  # cumulative error counters the pre dimension grades.
  local c1 c2 rx1 tx1 rx2 tx2 load_mbps="" high=false
  c1=$(nhc_iface_counters "$IFACE")
  [ "$NHC_SAMPLE_SECS" != 0 ] && sleep "$NHC_SAMPLE_SECS"
  c2=$(nhc_iface_counters "$IFACE")
  read -r rx1 tx1 _ <<<"$c1"
  read -r rx2 tx2 _ <<<"$c2"
  if [ -n "${rx1:-}" ] && [ -n "${rx2:-}" ]; then
    local secs="$NHC_SAMPLE_SECS"; [ "$secs" = 0 ] && secs=1
    load_mbps=$(awk -v a="$rx1" -v b="$tx1" -v c="$rx2" -v d="$tx2" -v s="$secs" 'BEGIN { printf "%.2f", ((c - a) + (d - b)) * 8 / s / 1e6 }')
    awk -v l="$load_mbps" -v t="${NHC_BG_INVALID_MBPS:-10}" 'BEGIN { exit !(l >= t) }' && high=true
  fi
  nhc_state_put BG_LOAD_MBPS "$load_mbps"
  nhc_state_put BG_LOAD_HIGH "$high"
  nhc_state_put IFACE_COUNTERS "$c2"
}

# nhc_read_neighbors_now — the neighbour cache as it is now, filtered. Used
# after a --sweep has filled the cache; the passive pre-probe copy stays in
# $NEIGHBORS_FILE.
nhc_read_neighbors_now() {
  if [ "$NHC_OS" = macos ]; then
    arp -an 2>/dev/null | nhc_parse_arp_macos | awk -v i="$IFACE" '$3 == i' | nhc_filter_neighbors
  else
    ip neigh show 2>/dev/null | nhc_parse_ip_neigh | awk -v i="$IFACE" '$3 == i' | nhc_filter_neighbors
  fi
}

# nhc_load_state — source $NHC_STATE_FILE, collecting it first when absent
nhc_load_state() {
  if [ -z "${NHC_STATE_FILE:-}" ] || [ ! -f "$NHC_STATE_FILE" ]; then
    nhc_collect_state
  fi
  # shellcheck disable=SC1090
  source "$NHC_STATE_FILE"
  NHC_INVALID_REASON=""
  [ "${VPN:-false}" = true ] && NHC_INVALID_REASON="VPN holds the default route"
  [ "${BG_LOAD_HIGH:-false}" = true ] && NHC_INVALID_REASON="${NHC_INVALID_REASON:+$NHC_INVALID_REASON; }background load ${BG_LOAD_MBPS} Mbit/s"
  export NHC_INVALID_REASON
}
