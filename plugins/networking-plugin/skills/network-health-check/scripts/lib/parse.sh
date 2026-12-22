#!/usr/bin/env bash
# lib/parse.sh — pure parsers for the network-health-check suite.
#
# Every function reads command output on stdin (or takes plain arguments) and
# prints KEY=VALUE lines or one record per line. None of them runs a network
# command, so scripts/tests/test-parsers.sh drives each one from a sanitized
# fixture. Bash 3.2 safe: no associative arrays, no mapfile, no ${var,,}.

# nhc_norm_mac <mac> — lowercase, two hex digits per octet. macOS `arp` prints
# octets without leading zeros ("2:0:5e:0:0:1"); a baseline compared across the
# two spellings would report a gateway change on every run.
nhc_norm_mac() {
  local mac_in="$1" mac_out="" octet
  mac_in=$(tr 'A-F' 'a-f' <<<"$mac_in")
  local IFS=':'
  for octet in $mac_in; do
    [ ${#octet} -eq 1 ] && octet="0${octet}"
    mac_out="${mac_out:+${mac_out}:}${octet}"
  done
  printf '%s\n' "$mac_out"
}

# nhc_mac_is_laa <mac> — exit 0 when the locally-administered bit is set
# (second hex digit 2, 6, a or e): randomized/private MACs, which have no vendor.
nhc_mac_is_laa() {
  local second="${1:1:1}"
  case "$second" in 2|6|a|e|A|E) return 0 ;; esac
  return 1
}

# nhc_ip_class <ip> — loopback|linklocal|private|cgnat|ula|multicast|public
nhc_ip_class() {
  local ip_in="$1"
  case "$ip_in" in
    127.*|::1) echo loopback; return ;;
    169.254.*|fe80:*|FE80:*) echo linklocal; return ;;
    10.*|192.168.*) echo private; return ;;
    fc*|fd*|FC*|FD*) echo ula; return ;;
    ff*|FF*|22[4-9].*|23[0-9].*) echo multicast; return ;;
  esac
  local o1 o2
  o1="${ip_in%%.*}"
  o2="${ip_in#*.}"; o2="${o2%%.*}"
  if [ "$o1" = "172" ] && [ "$o2" -ge 16 ] 2>/dev/null && [ "$o2" -le 31 ]; then
    echo private; return
  fi
  if [ "$o1" = "100" ] && [ "$o2" -ge 64 ] 2>/dev/null && [ "$o2" -le 127 ]; then
    echo cgnat; return
  fi
  echo public
}

# nhc_ip_to_int <a.b.c.d>
nhc_ip_to_int() {
  local a b c d
  IFS=. read -r a b c d <<<"$1"
  echo $(( (a << 24) + (b << 16) + (c << 8) + d ))
}

nhc_int_to_ip() {
  local n="$1"
  echo "$(( (n >> 24) & 255 )).$(( (n >> 16) & 255 )).$(( (n >> 8) & 255 )).$(( n & 255 ))"
}

# nhc_mask_to_prefix <0xffffff00 | 255.255.255.0>
nhc_mask_to_prefix() {
  local mask_in="$1" mask_int bits=0
  case "$mask_in" in
    0x*|0X*) mask_int=$(( mask_in )) ;;
    *.*.*.*) mask_int=$(nhc_ip_to_int "$mask_in") ;;
    *) echo ""; return ;;
  esac
  while [ "$mask_int" -gt 0 ]; do
    bits=$(( bits + (mask_int & 1) ))
    mask_int=$(( mask_int >> 1 ))
  done
  echo "$bits"
}

# nhc_cidr_network <ip> <prefix> — network address in CIDR form
nhc_cidr_network() {
  local ip_int prefix="$2" mask
  ip_int=$(nhc_ip_to_int "$1")
  mask=$(( prefix == 0 ? 0 : (0xffffffff << (32 - prefix)) & 0xffffffff ))
  echo "$(nhc_int_to_ip $(( ip_int & mask )))/${prefix}"
}

# nhc_ip_in_cidr <ip> <net/prefix>
nhc_ip_in_cidr() {
  local net="${2%/*}" prefix="${2#*/}" mask
  case "$1" in *:*) return 1 ;; esac
  mask=$(( prefix == 0 ? 0 : (0xffffffff << (32 - prefix)) & 0xffffffff ))
  [ $(( $(nhc_ip_to_int "$1") & mask )) -eq $(( $(nhc_ip_to_int "$net") & mask )) ]
}

# --- Routing -----------------------------------------------------------------

# macOS `route -n get default` -> GATEWAY= IFACE=
nhc_parse_route_get_macos() {
  awk '
    $1 == "gateway:"   { print "GATEWAY=" $2 }
    $1 == "interface:" { print "IFACE=" $2 }
  '
}

# Linux `ip route show default` -> GATEWAY= IFACE= (lowest metric line)
nhc_parse_ip_route_default() {
  awk '
    $1 == "default" {
      gw = ""; dev = ""; metric = 0
      for (i = 2; i <= NF; i++) {
        if ($i == "via") gw = $(i + 1)
        if ($i == "dev") dev = $(i + 1)
        if ($i == "metric") metric = $(i + 1) + 0
      }
      if (best == "" || metric < bestm) { best = dev; bestgw = gw; bestm = metric }
    }
    END { if (best != "") { print "GATEWAY=" bestgw; print "IFACE=" best } }
  '
}

# Default routes as "<gateway> <iface>" lines.
# macOS: `netstat -rn -f inet`; Linux: `ip route show default`.
nhc_parse_default_routes_macos() {
  awk '$1 == "default" { print $2, $NF }'
}
nhc_parse_default_routes_linux() {
  awk '$1 == "default" { gw = "-"; dev = "-"; for (i = 2; i <= NF; i++) { if ($i == "via") gw = $(i + 1); if ($i == "dev") dev = $(i + 1) } print gw, dev }'
}

# nhc_iface_is_tunnel <iface>
nhc_iface_is_tunnel() {
  case "$1" in utun*|wg*|tun*|tap*|ppp*|ipsec*|gpd*|tailscale*|zt*) return 0 ;; esac
  return 1
}

# --- Neighbour cache ---------------------------------------------------------

# macOS `arp -an` -> "<ip> <mac> <iface>", incomplete rows dropped
nhc_parse_arp_macos() {
  local line ip_addr mac_addr if_name
  while IFS= read -r line; do
    case "$line" in *incomplete*|"") continue ;; esac
    ip_addr=$(sed -n 's/.*(\([^)]*\)).*/\1/p' <<<"$line")
    mac_addr=$(awk '{for (i = 1; i <= NF; i++) if ($i == "at") print $(i + 1)}' <<<"$line")
    if_name=$(awk '{for (i = 1; i <= NF; i++) if ($i == "on") print $(i + 1)}' <<<"$line")
    if [ -z "$ip_addr" ] || [ -z "$mac_addr" ]; then continue; fi
    printf '%s %s %s\n' "$ip_addr" "$(nhc_norm_mac "$mac_addr")" "$if_name"
  done
}

# Linux `ip neigh show` -> "<ip> <mac> <iface>", FAILED/INCOMPLETE dropped
nhc_parse_ip_neigh() {
  awk '
    / lladdr / && !/FAILED|INCOMPLETE/ {
      dev = ""; mac = ""
      for (i = 2; i <= NF; i++) { if ($i == "dev") dev = $(i + 1); if ($i == "lladdr") mac = tolower($(i + 1)) }
      print $1, mac, dev
    }
  '
}

# nhc_filter_neighbors — drop the false positives every anomaly check would
# otherwise report on every run: broadcast (ff:ff:..), IPv4/IPv6 multicast MACs
# (01:00:5e, 33:33), and stale 169.254/16 APIPA rows.
nhc_filter_neighbors() {
  local ip_addr mac_addr rest
  while read -r ip_addr mac_addr rest; do
    [ -n "$mac_addr" ] || continue
    case "$mac_addr" in ff:ff:ff:ff:ff:ff|01:00:5e:*|33:33:*) continue ;; esac
    case "$ip_addr" in 169.254.*) continue ;; esac
    printf '%s %s %s\n' "$ip_addr" "$mac_addr" "$rest"
  done
}

# nhc_neighbor_conflicts — reads filtered "<ip> <mac> ..." rows, prints
# "MAC_MULTI_IP <mac> <ip,ip>" and "IP_MULTI_MAC <ip> <mac,mac>" findings.
nhc_neighbor_conflicts() {
  awk '
    { ips[$2] = ips[$2] ? ips[$2] "," $1 : $1; nip[$2]++
      macs[$1] = macs[$1] ? macs[$1] "," $2 : $2; nmac[$1]++ }
    END {
      for (m in nip) if (nip[m] > 1) print "MAC_MULTI_IP", m, ips[m]
      for (a in nmac) if (nmac[a] > 1) print "IP_MULTI_MAC", a, macs[a]
    }
  ' | sort
}

# IPv6 default routers learnt from RAs on one interface.
# macOS `ndp -rn` ("fe80::1%en0 if=en0, flags=..."); utun system tunnels are
# filtered by the interface match.
nhc_parse_ndp_routers_macos() {
  local want_if="$1"
  awk -v want="$want_if" '{ for (i = 1; i <= NF; i++) if ($i == "if=" want ",") { split($1, a, "%"); print a[1] } }' | sort -u
}
# Linux `ip -6 route show default`
nhc_parse_ip6_default_routers() {
  local want_if="$1"
  awk -v want="$want_if" '$1 == "default" { gw = ""; dev = ""; for (i = 2; i <= NF; i++) { if ($i == "via") gw = $(i + 1); if ($i == "dev") dev = $(i + 1) } if (dev == want && gw != "") print gw }' | sort -u
}

# --- DHCP --------------------------------------------------------------------

# macOS `ipconfig getpacket <if>` -> DHCP_SERVER= DHCP_LEASE_SECS= DHCP_MASK= DHCP_ROUTER= DHCP_DNS=
nhc_parse_dhcp_macos() {
  local line key val
  while IFS= read -r line; do
    key="${line%% (*}"
    val="${line#*: }"
    val=$(tr -d '{}' <<<"$val" | tr ',' ' ')
    case "$key" in
      server_identifier) echo "DHCP_SERVER=$val" ;;
      lease_time) echo "DHCP_LEASE_SECS=$(( val ))" ;;
      subnet_mask) echo "DHCP_MASK=$val" ;;
      router) echo "DHCP_ROUTER=${val%% *}" ;;
      domain_name_server) echo "DHCP_DNS=$(xargs <<<"$val")" ;;
    esac
  done
}

# Linux `nmcli -t -f DHCP4 device show <if>` ("DHCP4.OPTION[3]:dhcp_lease_time = 86400")
nhc_parse_dhcp_nmcli() {
  awk -F': |:| = ' '
    {
      line = $0
      sub(/^DHCP4\.OPTION\[[0-9]+\]:/, "", line)
      n = index(line, " = "); if (n == 0) next
      k = substr(line, 1, n - 1); v = substr(line, n + 3)
      if (k == "dhcp_server_identifier") print "DHCP_SERVER=" v
      else if (k == "dhcp_lease_time") print "DHCP_LEASE_SECS=" v
      else if (k == "subnet_mask") print "DHCP_MASK=" v
      else if (k == "routers") { split(v, r, " "); print "DHCP_ROUTER=" r[1] }
      else if (k == "domain_name_servers") print "DHCP_DNS=" v
    }
  '
}

# --- DNS configuration -------------------------------------------------------

# macOS `scutil --dns` -> nameservers of the first DEFAULT resolver: the first
# "resolver #N" block in the "DNS configuration" section that has no `domain`
# line and is not flagged Supplemental. A connected VPN puts its split-DNS
# resolver at #1 with the Supplemental flag; taking #1 blindly reports the
# VPN's resolvers as the system's.
nhc_parse_scutil_dns() {
  awk '
    /^DNS configuration \(for scoped queries\)/ { exit }
    /^resolver #/ { if (inblk && !skip && ns != "") { print ns; done = 1; exit } inblk = 1; skip = 0; ns = ""; next }
    inblk && /^[[:space:]]*domain[[:space:]]*:/ { skip = 1 }
    inblk && /flags/ && /Supplemental/ { skip = 1 }
    inblk && /nameserver\[[0-9]+\]/ { split($0, a, " : "); ns = ns ? ns " " a[2] : a[2] }
    END { if (!done && inblk && !skip && ns != "") print ns }
  '
}

# /etc/resolv.conf -> nameservers on one line
nhc_parse_resolv_conf() {
  awk '$1 == "nameserver" { printf "%s%s", sep, $2; sep = " " } END { if (sep != "") print "" }'
}

# `resolvectl dns` -> servers of the Global line and of the given link
nhc_parse_resolvectl_dns() {
  local want_if="$1"
  awk -v want="$want_if" '
    { line = $0; n = index(line, ":"); head = substr(line, 1, n - 1); rest = substr(line, n + 1)
      if (head == "Global" || head ~ ("\\(" want "\\)$")) { gsub(/^[[:space:]]+/, "", rest); if (rest != "") out = out ? out " " rest : rest } }
    END { if (out != "") print out }
  '
}

# --- Addresses ---------------------------------------------------------------

# macOS `ifconfig <if>` -> LOCAL_IP= PREFIXLEN= and V6_GLOBAL= (space list of
# non-temporary, non-deprecated global v6 addresses), V6_TEMP=yes|no
nhc_parse_ifconfig_macos() {
  local line ip_v4="" mask_v4="" v6_list="" v6_temp=no
  while IFS= read -r line; do
    # shellcheck disable=SC2086  # word-split the line into fields on purpose
    set -- $line
    case "${1:-}" in
      inet) ip_v4="$2"; mask_v4="$4" ;;
      inet6)
        case "$2" in fe80*|::1*) continue ;; esac
        case "$line" in *temporary*) v6_temp=yes; continue ;; esac
        case "$line" in *deprecated*) continue ;; esac
        v6_list="${v6_list:+$v6_list }$2" ;;
    esac
  done
  echo "LOCAL_IP=$ip_v4"
  echo "PREFIXLEN=$(nhc_mask_to_prefix "$mask_v4")"
  echo "V6_GLOBAL=$v6_list"
  echo "V6_TEMP=$v6_temp"
}

# Linux `ip addr show dev <if>`
nhc_parse_ip_addr() {
  local line ip_v4="" prefix_v4="" v6_list="" v6_temp=no
  while IFS= read -r line; do
    # shellcheck disable=SC2086  # word-split the line into fields on purpose
    set -- $line
    case "${1:-}" in
      inet) ip_v4="${2%/*}"; prefix_v4="${2#*/}" ;;
      inet6)
        case "$line" in *"scope global"*) ;; *) continue ;; esac
        case "$line" in *temporary*) v6_temp=yes; continue ;; esac
        case "$line" in *deprecated*) continue ;; esac
        v6_list="${v6_list:+$v6_list }${2%/*}" ;;
    esac
  done
  echo "LOCAL_IP=$ip_v4"
  echo "PREFIXLEN=$prefix_v4"
  echo "V6_GLOBAL=$v6_list"
  echo "V6_TEMP=$v6_temp"
}

# nhc_v6_is_eui64 <addr> — exit 0 when the interface identifier embeds a MAC
# (ff:fe in the middle of the last 64 bits), which makes the host trackable.
nhc_v6_is_eui64() {
  case "$1" in *ff:fe[0-9a-f][0-9a-f]:*|*ff:fe[0-9a-f]:*) return 0 ;; esac
  return 1
}

# --- Latency samples ---------------------------------------------------------

# fping -C output (stderr): "<host> : 2.51 3.30 - 2.90" -> one sample per line,
# "-" for a lost probe
nhc_parse_fping_samples() {
  local want_host="$1"
  awk -v h="$want_host" '$1 == h && $2 == ":" { for (i = 3; i <= NF; i++) print $i }'
}

# ping output -> one sample per reply ("time=2.47 ms"); the caller pads losses
nhc_parse_ping_samples() {
  sed -n 's/.*time[=<]\([0-9.]*\).*/\1/p'
}

# nhc_sample_stats [expected_count] — reads samples ("-" = lost) on stdin and
# prints COUNT= LOST= LOSS_PCT= MEDIAN= P95= MEAN= JITTER= (ms; jitter is the
# mean absolute difference of consecutive received samples, RFC 5481 IPDV).
# expected_count pads missing replies as losses (ping prints nothing for them).
nhc_sample_stats() {
  local want="${1:-0}"
  awk -v want="$want" '
    $1 == "-" { lost++; n++; next }
    $1 ~ /^[0-9.]+$/ { n++; v[++k] = $1 + 0; sum += $1; if (k > 1) { d = $1 - prev; if (d < 0) d = -d; jit += d } prev = $1 }
    END {
      if (want > n) { lost += want - n; n = want }
      printf "COUNT=%d\nLOST=%d\nLOSS_PCT=%.1f\n", n, lost, (n ? lost * 100 / n : 0)
      if (k == 0) { print "MEDIAN=\nP95=\nMEAN=\nJITTER="; exit }
      for (i = 1; i <= k; i++) for (j = i + 1; j <= k; j++) if (v[j] < v[i]) { t = v[i]; v[i] = v[j]; v[j] = t }
      med = (k % 2) ? v[(k + 1) / 2] : (v[k / 2] + v[k / 2 + 1]) / 2
      idx = int(0.95 * k + 0.999999); if (idx < 1) idx = 1; if (idx > k) idx = k
      printf "MEDIAN=%.2f\nP95=%.2f\nMEAN=%.2f\nJITTER=%.2f\n", med, v[idx], sum / k, (k > 1 ? jit / (k - 1) : 0)
    }
  '
}

# --- Wi-Fi -------------------------------------------------------------------

# macOS `system_profiler SPAirPortDataType -json` -> WIFI_* keys (needs jq,
# which macOS ships at /usr/bin/jq). Apple misspells the WPA3 value as
# "pairport_security_mode_wpa3_transition", so callers match on the suffix.
nhc_parse_sp_wifi() {
  local want_if="$1"
  jq -r --arg want "$want_if" '
    [.SPAirPortDataType[]?.spairport_airport_interfaces[]? | select(._name == $want)][0] as $i
    | if $i == null then "WIFI_PRESENT=no" else
      ($i.spairport_current_network_information // {}) as $c
      | ($c.spairport_network_channel // "") as $ch
      | ($ch | split(" ")[0]) as $chan
      | [ "WIFI_PRESENT=yes",
          "WIFI_ASSOCIATED=" + (if ($c.spairport_signal_noise // "") != "" then "yes" else "no" end),
          "WIFI_CHANNEL=" + $chan,
          "WIFI_BAND=" + (($ch | capture("\\((?<b>[0-9.]+)GHz") // {b: ""}).b),
          "WIFI_WIDTH=" + (($ch | capture("(?<w>[0-9]+)MHz") // {w: ""}).w),
          "WIFI_PHY=" + ($c.spairport_network_phymode // ""),
          "WIFI_RATE=" + (($c.spairport_network_rate // "") | tostring),
          "WIFI_RSSI=" + ((($c.spairport_signal_noise // "") | capture("^(?<s>-?[0-9]+) dBm") // {s: ""}).s),
          "WIFI_NOISE=" + ((($c.spairport_signal_noise // "") | capture("/ (?<n>-?[0-9]+) dBm") // {n: ""}).n),
          "WIFI_SECURITY=" + (($c.spairport_security_mode // "") | sub("^s?pairport_security_mode_"; "")),
          "WIFI_COCHANNEL=" + ([($i.spairport_airport_other_local_wireless_networks // [])[]
                                | select(((.spairport_network_channel // "") | split(" ")[0]) == $chan and $chan != "")] | length | tostring),
          "WIFI_OPEN_NEARBY=" + ([($i.spairport_airport_other_local_wireless_networks // [])[]
                                  | select(((.spairport_security_mode // "") | test("none|open|wep"; "i")))] | length | tostring)
        ] | .[] end
  '
}

# Linux `iw dev <if> link` -> WIFI_* keys (signal and tx bitrate; noise comes
# from /proc/net/wireless, channel width from the bitrate line's MHz token)
nhc_parse_iw_link() {
  awk '
    /^Not connected/ { print "WIFI_PRESENT=yes"; print "WIFI_ASSOCIATED=no"; done = 1; exit }
    /freq:/ { f = $2 + 0 }
    /signal:/ { s = $2 }
    /tx bitrate:/ { r = $3; for (i = 1; i <= NF; i++) if ($i ~ /MHz$/) w = $i; gsub(/MHz/, "", w) }
    END {
      if (done) exit
      print "WIFI_PRESENT=yes"; print "WIFI_ASSOCIATED=" (s != "" ? "yes" : "no")
      band = (f >= 5925 ? "6" : (f >= 4900 ? "5" : (f > 0 ? "2.4" : "")))
      print "WIFI_BAND=" band; print "WIFI_WIDTH=" w; print "WIFI_RSSI=" s
      printf "WIFI_RATE=%s\n", (r != "" ? int(r + 0.5) : "")
    }
  '
}

# /proc/net/wireless -> noise (dBm) for one interface
nhc_parse_proc_wireless_noise() {
  local want_if="$1"
  awk -v want="$want_if:" '$1 == want { n = $5; sub(/\.$/, "", n); print n }'
}

# --- Throughput / responsiveness ---------------------------------------------

# macOS `networkQuality -c` JSON (flat numeric keys) -> NQ_* keys, no jq needed
nhc_parse_networkquality() {
  awk '
    function num(key,   re, s) {
      re = "\"" key "\"[[:space:]]*:[[:space:]]*-?[0-9.]+"
      if (match(blob, re)) { s = substr(blob, RSTART, RLENGTH); sub(/.*:[[:space:]]*/, "", s); return s }
      return ""
    }
    { blob = blob $0 }
    END {
      dl = num("dl_throughput"); ul = num("ul_throughput")
      printf "NQ_DL_MBPS=%s\n", (dl != "" ? sprintf("%.1f", dl / 1e6) : "")
      printf "NQ_UL_MBPS=%s\n", (ul != "" ? sprintf("%.1f", ul / 1e6) : "")
      dr = num("dl_responsiveness"); ur = num("ul_responsiveness"); br = num("base_rtt")
      printf "NQ_DL_RPM=%s\nNQ_UL_RPM=%s\n", (dr != "" ? int(dr + 0.5) : ""), (ur != "" ? int(ur + 0.5) : "")
      printf "NQ_BASE_RTT_MS=%s\n", (br != "" ? sprintf("%.1f", br) : "")
    }
  '
}

# iperf3 text output -> receiver throughput in Mbit/s
nhc_parse_iperf3_receiver_mbps() {
  awk '/receiver/ { for (i = 1; i <= NF; i++) if ($i ~ /bits\/sec$/) { v = $(i - 1); u = $i } }
       END { if (v == "") exit; if (u ~ /^G/) v *= 1000; else if (u ~ /^K/) v /= 1000; else if (u == "bits/sec") v /= 1e6; printf "%.1f\n", v }'
}

# --- Path --------------------------------------------------------------------

# traceroute -n -q 1 output -> "<hop> <ip>" for responding hops
nhc_parse_traceroute() {
  awk 'NR > 0 && $1 ~ /^[0-9]+$/ && $2 != "*" { print $1, $2 }'
}

# trippy `--mode json` report -> "<ttl> <ip> <loss_pct>" for responding hops
nhc_parse_trip_json() {
  jq -r '.hops[]? | select((.hosts // []) | length > 0) | "\(.ttl) \(.hosts[0].ip) \(.loss_pct)"'
}

# nhc_nat_topology — reads "<hop> <ip>" lines, prints NAT_HINT=none|double_nat|cgnat
# and FIRST_PUBLIC_HOP=. A private hop after hop 1 means a second NAT layer;
# a 100.64/10 hop means carrier-grade NAT.
nhc_nat_topology() {
  local hop_no hop_ip hint=none first_public="" cls
  while read -r hop_no hop_ip; do
    [ -n "$first_public" ] && break
    # Hop 1 is the gateway itself; only what lies beyond it says anything.
    [ "$hop_no" -le 1 ] 2>/dev/null && continue
    cls=$(nhc_ip_class "$hop_ip")
    case "$cls" in
      public) first_public="$hop_no" ;;
      cgnat) hint=cgnat ;;
      private) [ "$hint" = none ] && hint=double_nat ;;
    esac
  done
  echo "NAT_HINT=$hint"
  echo "FIRST_PUBLIC_HOP=$first_public"
}

# --- Listeners / scans -------------------------------------------------------

# macOS `netstat -anv -p tcp` -> "<addr> <port> <process>" for LISTEN sockets
# not bound to loopback
nhc_parse_listeners_macos() {
  awk '$6 == "LISTEN" || $NF == "LISTEN" || / LISTEN / {
         a = $4; n = split(a, p, "."); port = p[n]; addr = substr(a, 1, length(a) - length(port) - 1)
         if (addr ~ /^127\./ || addr == "::1" || addr ~ /^fe80::1%lo0/) next
         proc = "-"; for (i = 7; i <= NF; i++) if ($i ~ /:[0-9]+$/ && $i !~ /^[0-9a-f]+$/) { proc = $i; sub(/:[0-9]+$/, "", proc); break }
         print addr, port, proc }' | sort -u
}

# Linux `ss -Hltnp` -> "<addr> <port> <process>"
nhc_parse_listeners_ss() {
  awk '{ a = $4; n = split(a, p, ":"); port = p[n]; addr = substr(a, 1, length(a) - length(port) - 1)
         gsub(/[][]/, "", addr); sub(/%.*/, "", addr)
         if (addr ~ /^127\./ || addr == "::1") next
         proc = "-"; if (match($0, /"[^"]+"/)) proc = substr($0, RSTART + 1, RLENGTH - 2)
         print addr, port, proc }' | sort -u
}

# nmap grepable output (-oG -) -> open TCP ports, comma separated
nhc_parse_nmap_open_ports() {
  awk -F'Ports: ' 'NF > 1 { n = split($2, e, ", "); for (i = 1; i <= n; i++) { split(e[i], f, "/"); if (f[2] == "open") { gsub(/[^0-9]/, "", f[1]); out = out ? out "," f[1] : f[1] } } }
                   END { print out }'
}

# nmap grepable output -> "Host: <ip>" rows with status Up
nhc_parse_nmap_up_hosts() {
  awk '/Status: Up/ { print $2 }'
}

# nhc_count_iot_vendors — OUI vendor names on stdin, one per line -> how many
# name a common IoT vendor. Whole words only: "Ring" must not match
# "Engineering" or "Manufacturing".
nhc_count_iot_vendors() {
  grep -ciwE 'espressif|tuya|shenzhen|hangzhou|dreame|xiaomi|ring|wyze|amazon|google|sonos|philips|signify|tp-link|broadlink|itead|shelly' || true
}

# nhc_grade_encrypted_dns <dot yes|no> <doh yes|no|untested> — OK|WARN|ERROR
# for dns.encrypted_availability: both reachable OK, one blocked WARN, both
# blocked ERROR. "untested" means no DoH client was installed: a missing tool
# says nothing about the network, so only DoT is graded then.
nhc_grade_encrypted_dns() {
  case "$1:$2" in
    yes:yes|yes:untested) echo OK ;;
    no:no) echo ERROR ;;
    *) echo WARN ;;
  esac
}
