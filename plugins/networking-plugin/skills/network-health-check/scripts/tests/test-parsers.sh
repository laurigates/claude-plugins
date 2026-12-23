#!/usr/bin/env bash
# test-parsers.sh — pins the pure parsers in lib/parse.sh against sanitized
# macOS and Linux fixtures, including the false-positive filters the live
# probe found (broadcast/multicast MACs, stale APIPA rows, utun RA routes,
# the VPN's Supplemental resolver, Apple's "pairport_" typo).
set -u

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FX="${TESTS_DIR}/fixtures"
# shellcheck disable=SC1091
source "${TESTS_DIR}/../lib/parse.sh"

pass=0; fail=0
eq() {
  if [ "$2" = "$3" ]; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL %s\n  want: %s\n  got:  %s\n' "$1" "$3" "$2"; fi
}
has() {
  if grep -qF -- "$3" <<<"$2"; then pass=$((pass + 1)); else fail=$((fail + 1)); printf 'FAIL %s\n  missing: %s\n' "$1" "$3"; fi
}
lacks() {
  if grep -qF -- "$3" <<<"$2"; then fail=$((fail + 1)); printf 'FAIL %s\n  unexpected: %s\n' "$1" "$3"; else pass=$((pass + 1)); fi
}

# --- MAC handling ---
eq "norm_mac pads macOS short octets" "$(nhc_norm_mac 2:0:5E:0:0:1)" "02:00:5e:00:00:01"
nhc_mac_is_laa 06:01:02:03:04:05 && r=laa || r=global; eq "06:.. is locally administered" "$r" laa
nhc_mac_is_laa 00:00:5e:00:53:10 && r=laa || r=global; eq "00:00:5e:00:53:xx is global" "$r" global

# --- IP helpers ---
eq "ip_class 100.64/10 is cgnat" "$(nhc_ip_class 100.72.1.1)" cgnat
eq "ip_class 172.20 is private" "$(nhc_ip_class 172.20.0.1)" private
eq "ip_class 172.32 is public" "$(nhc_ip_class 172.32.0.1)" public
eq "ip_class ULA" "$(nhc_ip_class fd00::1)" ula
eq "mask hex to prefix" "$(nhc_mask_to_prefix 0xffffff00)" 24
eq "mask dotted to prefix" "$(nhc_mask_to_prefix 255.255.252.0)" 22
eq "cidr network" "$(nhc_cidr_network 192.0.2.115 24)" "192.0.2.0/24"
nhc_ip_in_cidr 192.0.2.1 192.0.2.0/24 && r=in || r=out; eq "ip in cidr" "$r" in
nhc_ip_in_cidr 198.51.100.1 192.0.2.0/24 && r=in || r=out; eq "ip outside cidr" "$r" out

# --- IoT vendor match: whole words ---
eq "IoT vendors counted by whole word" "$(printf 'Espressif Inc.\nRing LLC\nTp-link Technologies Co.,ltd.\n' | nhc_count_iot_vendors)" 3
eq "'ring' inside Manufacturing or Engineering is not an IoT vendor" "$(printf 'Acme Manufacturing Co.\nGlobal Engineering Ltd\n' | nhc_count_iot_vendors)" 0

# --- DNS grading ---
eq "DoT and DoH reachable is OK" "$(nhc_grade_encrypted_dns yes yes)" OK
eq "DoT blocked, DoH reachable is WARN" "$(nhc_grade_encrypted_dns no yes)" WARN
eq "both blocked is ERROR" "$(nhc_grade_encrypted_dns no no)" ERROR
eq "DoT reachable, DoH blocked is WARN, not ERROR" "$(nhc_grade_encrypted_dns yes no)" WARN
eq "no DoH client: DoT reachable is OK" "$(nhc_grade_encrypted_dns yes untested)" OK
eq "no DoH client: DoT blocked is WARN, not ERROR" "$(nhc_grade_encrypted_dns no untested)" WARN

# --- Routing ---
kv=$(nhc_parse_route_get_macos < "$FX/macos/route_get.txt")
has "route get gateway" "$kv" "GATEWAY=192.0.2.1"
has "route get iface" "$kv" "IFACE=en0"
kv=$(nhc_parse_ip_route_default < "$FX/linux/ip_route_default.txt")
has "ip route gateway" "$kv" "GATEWAY=192.0.2.1"
has "ip route iface" "$kv" "IFACE=wlan0"
eq "macOS default routes" "$(nhc_parse_default_routes_macos < "$FX/macos/netstat_rn.txt" | paste -sd';' -)" "192.0.2.1 en0;link#22 utun4"
nhc_iface_is_tunnel utun4 && r=yes || r=no; eq "utun is a tunnel" "$r" yes
nhc_iface_is_tunnel en0 && r=yes || r=no; eq "en0 is not a tunnel" "$r" no

# --- Neighbour cache and false-positive filters ---
arp=$(nhc_parse_arp_macos < "$FX/macos/arp_an.txt")
lacks "arp drops incomplete rows" "$arp" "192.0.2.13"
has "arp normalizes gateway MAC" "$arp" "192.0.2.1 02:00:5e:00:00:01 en0"
filtered=$(nhc_filter_neighbors <<<"$arp")
lacks "filter drops broadcast" "$filtered" "ff:ff:ff:ff:ff:ff"
lacks "filter drops IPv4 multicast" "$filtered" "01:00:5e:00:00:fb"
lacks "filter drops APIPA" "$filtered" "169.254.86.144"
eq "no conflicts after filtering (APIPA duplicate is benign)" "$(nhc_neighbor_conflicts <<<"$filtered")" ""
conf=$(printf '192.0.2.1 02:00:5e:00:00:01 en0\n192.0.2.50 02:00:5e:00:00:01 en0\n' | nhc_neighbor_conflicts)
has "conflict: one MAC answers for two IPs" "$conf" "MAC_MULTI_IP 02:00:5e:00:00:01 192.0.2.1,192.0.2.50"
neigh=$(nhc_parse_ip_neigh < "$FX/linux/ip_neigh.txt" | nhc_filter_neighbors)
lacks "ip neigh drops FAILED" "$neigh" "192.0.2.13"
lacks "ip neigh drops APIPA" "$neigh" "169.254.1.5"
has "ip neigh keeps gateway" "$neigh" "192.0.2.1 02:00:5e:00:00:01 wlan0"
eq "ndp routers exclude utun" "$(nhc_parse_ndp_routers_macos en0 < "$FX/macos/ndp_rn.txt")" "fe80::200:5eff:fe00:1"
eq "linux RA routers on wlan0 only" "$(nhc_parse_ip6_default_routers wlan0 < "$FX/linux/ip6_route_default.txt" | paste -sd' ' -)" "fe80::200:5eff:fe00:1 fe80::200:5eff:fe00:99"

# --- DHCP ---
kv=$(sed -n '/^options:/,$p' "$FX/macos/ipconfig_getpacket.txt" | nhc_parse_dhcp_macos)
has "dhcp macos server" "$kv" "DHCP_SERVER=192.0.2.1"
has "dhcp macos hex lease" "$kv" "DHCP_LEASE_SECS=86400"
has "dhcp macos router" "$kv" "DHCP_ROUTER=192.0.2.1"
kv=$(nhc_parse_dhcp_nmcli < "$FX/linux/nmcli_dhcp4.txt")
has "dhcp nmcli server" "$kv" "DHCP_SERVER=192.0.2.1"
has "dhcp nmcli lease" "$kv" "DHCP_LEASE_SECS=86400"

# --- Resolvers ---
eq "scutil skips the VPN's Supplemental resolver" "$(nhc_parse_scutil_dns < "$FX/macos/scutil_dns.txt")" "2001:db8:0:1::1 192.0.2.1"
eq "resolv.conf ignores comments" "$(nhc_parse_resolv_conf < "$FX/linux/resolv.conf")" "192.0.2.1"
eq "resolvectl link servers" "$(nhc_parse_resolvectl_dns wlan0 < "$FX/linux/resolvectl_dns.txt")" "192.0.2.1 2001:db8:0:1::1"

# --- Addresses ---
kv=$(nhc_parse_ifconfig_macos < "$FX/macos/ifconfig_en0.txt")
has "ifconfig local ip" "$kv" "LOCAL_IP=192.0.2.115"
has "ifconfig prefix" "$kv" "PREFIXLEN=24"
has "ifconfig temp v6 seen" "$kv" "V6_TEMP=yes"
kv=$(nhc_parse_ip_addr < "$FX/linux/ip_addr_wlan0.txt")
has "ip addr prefix" "$kv" "PREFIXLEN=24"
nhc_v6_is_eui64 2001:db8:0:1:200:5eff:feaa:bbcc && r=yes || r=no; eq "EUI-64 detected" "$r" yes
nhc_v6_is_eui64 2001:db8:0:1:1c2e:c713:268:a0d5 && r=yes || r=no; eq "opaque IID not EUI-64" "$r" no

# --- Latency samples ---
samples=$(printf '192.0.2.1 : 2.10 2.30 - 2.90 2.50\n9.9.9.9 : 5.00 5.00\n' | nhc_parse_fping_samples 192.0.2.1)
st=$(nhc_sample_stats 5 <<<"$samples")
has "fping loss counted" "$st" "LOST=1"
has "fping loss pct" "$st" "LOSS_PCT=20.0"
has "median of received" "$st" "MEDIAN=2.40"
st=$(printf 'time=2.0\ntime=4.0\n' | nhc_parse_ping_samples | nhc_sample_stats 4)
has "ping pads missing replies as lost" "$st" "LOST=2"
has "jitter is mean consecutive delta" "$st" "JITTER=2.00"

# --- Wi-Fi ---
if command -v jq >/dev/null 2>&1; then
  kv=$(nhc_parse_sp_wifi en0 < "$FX/macos/sp_wifi.json")
  has "sp wifi rssi" "$kv" "WIFI_RSSI=-49"
  has "sp wifi noise" "$kv" "WIFI_NOISE=-94"
  has "sp wifi band" "$kv" "WIFI_BAND=5"
  has "sp wifi strips Apple's pairport_ typo" "$kv" "WIFI_SECURITY=wpa3_transition"
  has "sp wifi co-channel count" "$kv" "WIFI_COCHANNEL=2"
  has "sp wifi open nearby" "$kv" "WIFI_OPEN_NEARBY=1"
fi
kv=$(nhc_parse_iw_link < "$FX/linux/iw_link.txt")
has "iw signal" "$kv" "WIFI_RSSI=-71"
has "iw band from freq" "$kv" "WIFI_BAND=5"
has "iw rate rounded" "$kv" "WIFI_RATE=390"
eq "proc wireless noise" "$(nhc_parse_proc_wireless_noise wlan0 < "$FX/linux/proc_net_wireless.txt")" "-95"

# --- Throughput / path / scans ---
kv=$(nhc_parse_networkquality < "$FX/macos/networkquality.json")
has "nq download Mbit/s" "$kv" "NQ_DL_MBPS=645.6"
has "nq upload RPM rounded" "$kv" "NQ_UL_RPM=174"
has "nq base rtt" "$kv" "NQ_BASE_RTT_MS=13.6"
eq "iperf3 receiver" "$(printf '[  5]   0.00-5.00   sec   550 MBytes   923 Mbits/sec                  receiver\n' | nhc_parse_iperf3_receiver_mbps)" "923.0"
hops=$(printf ' 1  192.0.2.1  2 ms\n 2  10.0.0.1  4 ms\n 3  *\n 4  198.51.100.9  9 ms\n' | nhc_parse_traceroute)
has "traceroute keeps responding hops" "$hops" "4 198.51.100.9"
has "double NAT from a private hop past the gateway" "$(nhc_nat_topology <<<"$hops")" "NAT_HINT=double_nat"
has "CGNAT hop" "$(printf '1 192.0.2.1\n2 100.64.0.1\n3 198.51.100.9\n' | nhc_nat_topology)" "NAT_HINT=cgnat"
eq "nmap grepable open ports" "$(printf 'Host: 192.0.2.1 ()\tPorts: 22/open/tcp//ssh///, 25/closed/tcp//smtp///, 443/open/tcp//https///\tIgnored State: filtered (97)\n' | nhc_parse_nmap_open_ports)" "22,443"
lst=$(nhc_parse_listeners_macos < "$FX/macos/netstat_listen.txt")
has "macOS wildcard listener kept" "$lst" "* 22 launchd"
lacks "macOS loopback listener dropped" "$lst" "59416"
lacks "macOS ::1 listener dropped" "$lst" "5432"
lst=$(nhc_parse_listeners_ss < "$FX/linux/ss_listen.txt")
has "ss wildcard listener kept" "$lst" "0.0.0.0 22 sshd"
lacks "ss loopback listener dropped" "$lst" "6379"

echo "PASSED=${pass} FAILED=${fail}"
[ "$fail" -eq 0 ]
