#!/usr/bin/env bash
# shellcheck disable=SC1090,SC2154  # NHC_*/TOOL_* and state keys are assigned in sourced lib/ files and the state env
# check-security.sh — Wi-Fi security mode, host firewall, this host's
# non-loopback listeners, WPAD; standard tier adds a polite TCP connect scan of
# the DEFAULT GATEWAY ONLY (nmap -sT --top-ports 100 -T3, no -sV), its HTTP to
# HTTPS redirect and TLS, UPnP and the mDNS service inventory. --sweep adds a
# subnet host sweep and an insecure-service check of each discovered device.
#
# Read-only: no login attempts, no -sV, no --allports (raw JetDirect on 9100
# prints garbage pages), no UPnP/NAT-PMP writes, never sudo.
#
# Usage: check-security.sh [run.sh options]
# Egress: via-resolver:wpad (the configured resolver, for the WPAD name)
# unless --no-external. LAN: with miniupnpc installed, upnpc sends one SSDP
# discovery (M-SEARCH multicast) that every UPnP device on the segment answers.
# Exit: 0 OK/WARN, 1 ERROR, 2 usage error.
#
# set -u only: a diagnostic must reach every check even when one probe fails.
set -u

# shellcheck disable=SC1091
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
nhc_check_init security "$@"
D=security

if [ "$NHC_OS" = unsupported ]; then
  nhc_unsupported_platform "$D"
  nhc_emit_dimension "$D" SECURITY; exit $?
fi

# sec.wifi_security
if [ "${MEDIUM:-}" = wifi ]; then
  WIFI=$(nhc_wifi_kv)
  sec_mode=$(nhc_kv WIFI_SECURITY "$WIFI")
  tool_name=$( [ "$NHC_OS" = macos ] && echo system_profiler || echo nmcli)
  case "$sec_mode" in
    "") nhc_skip "$D" sec.wifi_security "security mode not reported" "$tool_name" ;;
    *wpa3*) nhc_record "$D" sec.wifi_security OK "$sec_mode" "" "WPA3 or WPA2/WPA3 transition OK; WPA2 WARN; WEP/WPA/open ERROR" "NSA CSI 2023; CISA" "$tool_name" "" true 0 \
      "Wi-Fi security ${sec_mode}" "$( [[ "$sec_mode" == *transition* ]] && echo 'switch to WPA3-only once every client supports it' )" ;;
    *wpa2*) nhc_record "$D" sec.wifi_security WARN "$sec_mode" "" "WPA3 or WPA2/WPA3 transition OK; WPA2 WARN" "NSA CSI 2023; CISA" "$tool_name" "" true 0 \
      "Wi-Fi security ${sec_mode} (WPA2 only)" "enable WPA3 (or WPA2/WPA3 transition) on the AP" ;;
    *wep*|*none*|*open*|wpa_*|*wpa1*|*tkip*) nhc_record "$D" sec.wifi_security ERROR "$sec_mode" "" "WEP, WPA/TKIP and open networks fail" "NSA CSI 2023; CISA" "$tool_name" "" true 0 \
      "Wi-Fi security ${sec_mode}" "switch the AP to WPA3 or WPA2/WPA3" ;;
    *) nhc_record "$D" sec.wifi_security INFO "$sec_mode" "" "WPA3 or WPA2/WPA3 transition" "NSA CSI 2023" "$tool_name" "" true 0 "unrecognised Wi-Fi security mode ${sec_mode}" "" ;;
  esac
fi

# sec.host_firewall
if [ "$NHC_OS" = macos ]; then
  fw_bin="${NHC_SOCKETFILTERFW:-/usr/libexec/ApplicationFirewall/socketfilterfw}"
  fw_out=$("$fw_bin" --getglobalstate --getstealthmode 2>/dev/null)
  if [ -z "$fw_out" ]; then
    nhc_skip "$D" sec.host_firewall "socketfilterfw unavailable" socketfilterfw
  elif grep -q 'Firewall is enabled' <<<"$fw_out"; then
    stealth=$(grep -q 'stealth mode is on' <<<"$fw_out" && echo on || echo off)
    nhc_record "$D" sec.host_firewall OK enabled "" "application firewall on" "heuristic; CIS macOS benchmark" socketfilterfw "" true 0 \
      "application firewall on, stealth mode ${stealth}" "$( [ "$stealth" = off ] && echo 'turn on stealth mode on untrusted networks' )"
  else
    nhc_record "$D" sec.host_firewall WARN disabled "" "application firewall on" "heuristic; CIS macOS benchmark" socketfilterfw "" true 0 \
      "application firewall is off" "System Settings > Network > Firewall"
  fi
else
  active=""
  if command -v systemctl >/dev/null 2>&1; then
    for unit in ufw firewalld nftables; do
      [ "$(systemctl is-active "$unit" 2>/dev/null)" = active ] && active="${active:+$active,}$unit"
    done
  fi
  if [ -n "$active" ]; then
    nhc_record "$D" sec.host_firewall OK "$active" "" "a firewall service active" "heuristic" systemctl "" true 0 "firewall service active: ${active} (rules need root to read)" ""
  else
    nhc_record "$D" sec.host_firewall WARN none "" "a firewall service active" "heuristic" systemctl "" true 0 \
      "no ufw/firewalld/nftables service active (rules need root to confirm)" "enable ufw or firewalld"
  fi
fi

# sec.local_host_listeners — non-loopback TCP listeners on this host.
# NHC_LISTENER_ALLOW: comma list of ports accepted as intended.
if [ "$NHC_OS" = macos ]; then
  LST=$(netstat -anv -p tcp 2>/dev/null | nhc_parse_listeners_macos); lst_tool=netstat
else
  LST=$(ss -Hltnp 2>/dev/null | nhc_parse_listeners_ss); lst_tool=ss
fi
allow=",${NHC_LISTENER_ALLOW:-},"
flagged=$(awk -v allow="$allow" '{ if (index(allow, "," $2 ",") == 0) print $2 "(" $3 ")" }' <<<"$LST" | sed '/^()$/d' | sort -u | paste -sd, -)
n_flag=$(tr ',' '\n' <<<"$flagged" | sed '/^$/d' | wc -l | tr -d ' ')
if [ "$n_flag" -gt 0 ]; then
  nhc_record "$D" sec.local_host_listeners WARN "$n_flag" listeners "no non-allow-listed listener on a non-loopback address" "heuristic" "$lst_tool" "" true 0 \
    "listening beyond loopback: ${flagged}" "bind dev services to 127.0.0.1, or add intended ports to NHC_LISTENER_ALLOW"
else
  nhc_record "$D" sec.local_host_listeners OK 0 listeners "no non-allow-listed listener on a non-loopback address" "heuristic" "$lst_tool" "" true 0 \
    "no unexpected listeners beyond loopback" ""
fi

# sec.wpad_proxy — macOS only (Linux has no system-wide WPAD)
if [ "$NHC_OS" = macos ]; then
  if [ "${WPAD_AUTODISCOVERY:-0}" = 1 ] && ! nhc_external_allowed; then
    # The resolver may be the ISP's: under --no-external the name is not sent.
    nhc_record "$D" sec.wpad_proxy WARN on "" "auto-discovery off" "US-CERT TA16-144A" scutil "" true 0 \
      "proxy auto-discovery is on (wpad lookup skipped: --no-external)" "turn off Auto Proxy Discovery unless the network is managed"
  elif [ "${WPAD_AUTODISCOVERY:-0}" = 1 ]; then
    wpad=""; [ "$TOOL_dns" != none ] && wpad=$(dig wpad +search +short +tries=1 +time=2 2>/dev/null | head -n1)
    if [ -n "$wpad" ]; then
      nhc_record "$D" sec.wpad_proxy ERROR "$wpad" "" "auto-discovery off, or no wpad record" "US-CERT TA16-144A" scutil,dig "via-resolver:wpad" true 0 \
        "proxy auto-discovery is on and 'wpad' resolves to ${wpad}" "turn off Auto Proxy Discovery unless the network is managed"
    else
      nhc_record "$D" sec.wpad_proxy WARN on "" "auto-discovery off" "US-CERT TA16-144A" scutil,dig "via-resolver:wpad" true 0 \
        "proxy auto-discovery is on (no wpad record today)" "turn off Auto Proxy Discovery unless the network is managed"
    fi
  else
    nhc_record "$D" sec.wpad_proxy OK off "" "auto-discovery off" "US-CERT TA16-144A" scutil "" true 0 "proxy auto-discovery off" ""
  fi
fi

if nhc_tier_at_least standard && [ -n "${GATEWAY:-}" ]; then
  # sec.gateway_services_lan — gateway only. An IPS running on the gateway can
  # block a host that scans aggressively, hence -T3 and the top 100 ports.
  nhc_record "$D" sec.gateway_scan_notice INFO "$GATEWAY" "" "" "" "$TOOL_scan" "" true 0 \
    "polite TCP connect scan of the gateway only (top 100 ports, -T3, no version probes)" ""
  t0=$(nhc_now_ms)
  if [ "$TOOL_scan" = nmap ]; then
    open_ports=$(run_bounded 60 nmap -sT --top-ports 100 -T3 -Pn -oG - "$GATEWAY" 2>/dev/null | nhc_parse_nmap_open_ports)
  else
    open_ports=""
    for p in 21 22 23 53 80 443 1900 5000 7547 8080 8443 9100; do
      nhc_tcp_open "$GATEWAY" "$p" 2 && open_ports="${open_ports:+$open_ports,}$p"
    done
  fi
  dur=$(( $(nhc_now_ms) - t0 ))
  printf 'GATEWAY_OPEN_PORTS=%q\n' "$open_ports" >> "${NHC_RUN_DIR}/facts.extra"
  st=OK; bad=""; meh=""
  for p in $(tr ',' ' ' <<<"$open_ports"); do
    case "$p" in
      21|23|161|7547) st=ERROR; bad="${bad:+$bad, }$p" ;;
      22|1900|5000|8080) st=$(nhc_worse "$st" WARN); meh="${meh:+$meh, }$p" ;;
    esac
  done
  nhc_record "$D" sec.gateway_services_lan "$st" "${open_ports:-none}" ports "telnet/FTP/TR-069 open = ERROR; SSH/UPnP/alt-HTTP = WARN" "NSA CSI 2023; OWASP IoT Top 10 2018 I2" "$TOOL_scan" "" true "$dur" \
    "gateway open TCP ports: ${open_ports:-none}${bad:+; insecure: $bad}${meh:+; review: $meh}" \
    "disable unused gateway services; keep admin on HTTPS from the LAN only (network-discovery for detail)"

  # sec.gateway_http_redirect — does the admin UI on :80 redirect to HTTPS?
  if [[ ",$open_ports," == *",80,"* ]] && [ "$TOOL_curl" != none ]; then
    hdr=$(curl -sI --max-time 4 "http://${GATEWAY}/" 2>/dev/null)
    code=$(awk 'NR == 1 { print $2 }' <<<"$hdr")
    loc=$(awk 'tolower($1) == "location:" { print $2 }' <<<"$hdr" | tr -d '\r')
    if [[ "$code" == 30* ]] && [[ "$loc" == https://* ]]; then
      nhc_record "$D" sec.gateway_http_redirect OK "$code" "" "HTTP redirects to HTTPS" "NSA CSI 2023" curl "" true 0 "gateway :80 redirects to HTTPS" ""
    else
      nhc_record "$D" sec.gateway_http_redirect WARN "${code:-none}" "" "HTTP redirects to HTTPS" "NSA CSI 2023" curl "" true 0 \
        "gateway serves HTTP on :80 without redirecting to HTTPS (status ${code:-none})" "enable the HTTP-to-HTTPS redirect for the admin UI"
    fi
  fi

  # sec.gateway_tls
  if [[ ",$open_ports," == *",443,"* ]]; then
    tls_ver=""; old=no; expired=no; selfsigned=no
    if [ "$TOOL_tls" = tlsx ]; then
      tj=$(run_bounded 15 tlsx -u "$GATEWAY" -p 443 -tv -ve -ex -ss -j -silent -timeout 5 2>/dev/null)
      tls_ver=$(sed -n 's/.*"tls_version":"\([^"]*\)".*/\1/p' <<<"$tj" | head -n1)
      grep -Eq '"version_enum":\[[^]]*"tls1[01]"' <<<"$tj" && old=yes
      grep -q '"expired":true' <<<"$tj" && expired=yes
      grep -q '"self_signed":true' <<<"$tj" && selfsigned=yes
    elif [ "$TOOL_tls" = openssl ]; then
      cert=$(run_bounded 8 openssl s_client -connect "${GATEWAY}:443" </dev/null 2>/dev/null | openssl x509 -noout -subject -issuer -enddate 2>/dev/null)
      tls_ver=$(run_bounded 8 openssl s_client -connect "${GATEWAY}:443" </dev/null 2>/dev/null | awk -F': *' '/Protocol/ { print $2; exit }')
      run_bounded 8 openssl s_client -tls1_1 -cipher 'DEFAULT:@SECLEVEL=0' -connect "${GATEWAY}:443" </dev/null >/dev/null 2>&1 && old=yes
      subj=$(sed -n 's/^subject=//p' <<<"$cert"); iss=$(sed -n 's/^issuer=//p' <<<"$cert")
      [ -n "$subj" ] && [ "$subj" = "$iss" ] && selfsigned=yes
      end=$(sed -n 's/^notAfter=//p' <<<"$cert")
      [ -n "$end" ] && ! run_bounded 8 openssl s_client -connect "${GATEWAY}:443" </dev/null 2>/dev/null | openssl x509 -noout -checkend 0 >/dev/null 2>&1 && expired=yes
    fi
    if [ -z "$tls_ver" ] && [ "$TOOL_tls" != none ]; then
      nhc_skip "$D" sec.gateway_tls "TLS handshake with the gateway failed" "$TOOL_tls"
    elif [ "$TOOL_tls" = none ]; then
      nhc_skip "$D" sec.gateway_tls "no tlsx or openssl"
    else
      st=OK; notes=""
      [ "$old" = yes ] && { st=WARN; notes="accepts TLS < 1.2"; }
      [ "$expired" = yes ] && { st=WARN; notes="${notes:+$notes; }certificate expired"; }
      [ "$selfsigned" = yes ] && notes="${notes:+$notes; }self-signed (expected on CPE)"
      nhc_record "$D" sec.gateway_tls "$st" "$tls_ver" "" "TLS >=1.2 only; certificate in date; self-signed = INFO" "RFC 8996" "$TOOL_tls" "" true 0 \
        "gateway TLS ${tls_ver}${notes:+; $notes}" "disable TLS 1.0/1.1 and renew the admin certificate"
    fi
  fi

  # sec.upnp_igd — read-only status query when miniupnpc is installed. upnpc
  # finds the IGD with an SSDP M-SEARCH to the segment's multicast group,
  # declared in the plan's LAN_TARGETS as ssdp-discovery.
  if command -v upnpc >/dev/null 2>&1; then
    up=$(run_bounded 10 upnpc -s 2>/dev/null)
    if grep -qi 'Found valid IGD' <<<"$up"; then
      maps=$(run_bounded 10 upnpc -l 2>/dev/null | grep -cE '^ *[0-9]+ (TCP|UDP)' || true)
      nhc_record "$D" sec.upnp_igd WARN "${maps:-0}" mappings "UPnP IGD disabled" "CISA; NSA CSI 2023; OWASP IoT I9" upnpc "" true 0 \
        "UPnP IGD is enabled with ${maps:-0} port mappings" "disable UPnP on the router unless a device needs it; review the mappings"
    else
      nhc_record "$D" sec.upnp_igd OK none "" "UPnP IGD disabled" "CISA" upnpc "" true 0 "no UPnP IGD answered" ""
    fi
  else
    nhc_skip "$D" sec.upnp_igd "no upnpc (miniupnpc); v1 has no built-in SSDP probe"
  fi

  # sec.name_service_leakage — mDNS service inventory (bounded: dns-sd -B never exits)
  if [ "$TOOL_mdns" = dns-sd ]; then
    svc=$(run_bounded 4 dns-sd -B _services._dns-sd._udp local. 2>/dev/null | awk '$2 == "Add" { print $7 "." $6 }' | sed 's/\.local\.*//; s/\.$//' | sort -u)
  elif [ "$TOOL_mdns" = avahi-browse ]; then
    svc=$(run_bounded 6 avahi-browse -apt --terminate 2>/dev/null | awk -F';' '$1 == "+" { print $5 }' | sort -u)
  else
    svc=""
  fi
  if [ "$TOOL_mdns" = none ]; then
    nhc_skip "$D" sec.name_service_leakage "no dns-sd or avahi-browse"
  else
    n_svc=$(sed '/^$/d' <<<"$svc" | wc -l | tr -d ' ')
    remote=""; grep -qE '_ssh|_sftp-ssh|_smb|_rfb|_telnet' <<<"$svc" && remote=" (remote-access services advertised)"
    nhc_record "$D" sec.name_service_leakage INFO "$n_svc" types "INFO inventory; LLMNR/NBNS capture needs root" "MITRE ATT&CK T1557.001" "$TOOL_mdns" "" true 0 \
      "${n_svc} mDNS service types: $(sed '/^$/d' <<<"$svc" | paste -sd, - | cut -c1-150)${remote}" "turn off sharing services nobody uses (System Settings > General > Sharing)"
  fi
fi

# --sweep: subnet host sweep, then insecure services on each device found.
# Scanning other people's devices may be unauthorized: only on a network you
# administer.
if [ "$NHC_SWEEP" = 1 ]; then
  if [ "$TOOL_scan" != nmap ]; then
    nhc_skip "$D" sec.device_insecure_services "--sweep needs nmap ($(nhc_install_hint nmap))"
  elif [ -z "${SUBNET:-}" ] || [ "${SUBNET#*/}" -lt 22 ] 2>/dev/null; then
    nhc_skip "$D" sec.device_insecure_services "subnet ${SUBNET:-unknown} is larger than /22; sweep refused"
  else
    t0=$(nhc_now_ms)
    hosts=$(run_bounded 120 nmap -sn -T3 -oG - "$SUBNET" 2>/dev/null | nhc_parse_nmap_up_hosts | grep -vxF -e "${LOCAL_IP:-x}" -e "$GATEWAY")
    printf '%s\n' "$hosts" > "${NHC_RUN_DIR}/sweep.hosts"
    found=""
    if [ -n "$hosts" ]; then
      # 9100 (raw printing) is deliberately absent from the list.
      # shellcheck disable=SC2086  # one argument per host
      found=$(run_bounded 180 nmap -sT -T3 -Pn --open -p 21,23,445,554,1883,2375,3389,5555,5900 -oG - $hosts 2>/dev/null \
        | awk '/Ports:/ { print $2, $0 }' | while read -r h line; do
            ports=$(nhc_parse_nmap_open_ports <<<"$line"); [ -n "$ports" ] && echo "${h}:${ports}"
          done | paste -sd' ' -)
    fi
    dur=$(( $(nhc_now_ms) - t0 ))
    st=OK
    grep -Eq ':([0-9,]*,)?(23|2375|5555)(,|$| )' <<<"$found " && st=ERROR
    [ "$st" = OK ] && [ -n "$found" ] && st=WARN
    nhc_record "$D" sec.device_insecure_services "$st" "$(wc -w <<<"$hosts" | tr -d ' ')" hosts "telnet/Docker 2375/ADB 5555 = ERROR; FTP/SMB/RTSP/MQTT/RDP/VNC = WARN" "OWASP IoT Top 10 2018 I2, I5" nmap "" true "$dur" \
      "swept ${SUBNET}: $(wc -w <<<"$hosts" | tr -d ' ') hosts up; exposed: ${found:-none}" "disable the service or isolate the device on a guest/IoT VLAN (network-discovery)"
  fi
fi

nhc_emit_dimension "$D" SECURITY
