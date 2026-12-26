#!/usr/bin/env bash
# shellcheck disable=SC2016,SC2034  # stub bodies are single-quoted on purpose (expanded when the stub runs); RC/OUT are read by the sourcing suite
# tests/stubs.sh — sourced by the test-*.sh suites. Builds a sandbox PATH of
# stub network tools that replay sanitized fixtures, plus a whitelist of real
# coreutils, so no test sends a packet and a missing stub means a missing tool.
#
# Every stub appends "<name> <args>" to $STUB_LOG: the suites assert the stubs
# were the binaries that ran (probe-input-integrity), not a real tool that
# happened to be on PATH.

STUBS_TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FIXTURES="${STUBS_TESTS_DIR}/fixtures"
SKILL_SCRIPTS="$(cd "${STUBS_TESTS_DIR}/.." && pwd)"
# new_sandbox re-points TMPDIR into the sandbox; the next sandbox must not be
# created inside the previous one (deleted by then).
STUBS_TMP_BASE="${TMPDIR:-/tmp}"

# make_stub <bin-dir> <name> <body> — an executable stub that logs and runs body
make_stub() {
  local bin_dir="$1" stub_name="$2" body="$3"
  {
    echo '#!/usr/bin/env bash'
    echo "echo \"${stub_name} \$*\" >> \"\$STUB_LOG\""
    echo "F=\"${FIXTURES}\""
    printf '%s\n' "$body"
  } > "${bin_dir}/${stub_name}"
  chmod +x "${bin_dir}/${stub_name}"
}

# link_system_tools <bin-dir> — real utilities the scripts need, nothing else.
# echo is listed for GNU xargs, which runs `echo` through PATH when given no
# command (BSD xargs uses /bin/echo directly).
link_system_tools() {
  local bin_dir="$1" tool real
  for tool in bash awk sed grep sort uniq head tail tr cut wc cat date mkdir rm mktemp sleep kill \
              basename dirname paste xargs echo comm tee mv cp chmod env ls find cksum expr od jq printf touch true false; do
    # type -P finds the file even for builtins (echo, printf), where
    # command -v returns only the bare name
    real=$(type -P "$tool" 2>/dev/null) || continue
    case "$real" in /*) ln -sf "$real" "${bin_dir}/${tool}" ;; esac
  done
}

# Shared stubs: fping, dig, curl, doggo, openssl
install_common_stubs() {
  local b="$1"
  # fping -C <n> -p <ms> -q <host>: per-probe results on stderr, '-' = lost.
  # FPING_LOSS_HOST names a host whose second probe is lost.
  make_stub "$b" fping '
count=10; host=""
while [ $# -gt 0 ]; do case "$1" in -C) count="$2"; shift 2 ;; -p) shift 2 ;; -q) shift ;; -v) echo "fping: Version 5.1"; exit 0 ;; *) host="$1"; shift ;; esac; done
case "$host" in 192.0.2.1) base=2 ;; *) base=6 ;; esac
out="$host :"; i=1
while [ "$i" -le "$count" ]; do
  if [ "$host" = "${FPING_LOSS_HOST:-none}" ] && [ "$i" -eq 2 ]; then out="$out -"; else out="$out ${base}.$((i % 9))0"; fi
  i=$((i + 1))
done
echo "$out" >&2'
  make_stub "$b" ping 'exit 0'
  make_stub "$b" ping6 'exit 0'
  # dig: answers chosen by query name and server
  make_stub "$b" dig '
args="$*"
[ "$1" = "-v" ] && { echo "DiG 9.18.0" >&2; exit 0; }
hdr() { echo ";; ->>HEADER<<- opcode: QUERY, status: $1, id: 1"; echo ";; flags: $2; QUERY: 1, ANSWER: $3, AUTHORITY: 0, ADDITIONAL: 1"; }
# DIG_ORACLE_FAIL=1: every DNSSEC oracle query times out (no header, exit 9)
case "$args" in
  *dnssec-failed.org*|*rhybar.cz*|*isc.org*) [ "${DIG_ORACLE_FAIL:-0}" = 1 ] && exit 9 ;;
esac
case "$args" in
  *id.server*1.1.1.1*|*1.1.1.1*id.server*) echo "\"hel01\"" ;;
  *id.server*9.9.9.9*|*9.9.9.9*id.server*) echo "\"res100.qhel1\"" ;;
  *nhc-*.com*) hdr "${DIG_NXDOMAIN_STATUS:-NXDOMAIN}" "qr rd ra" "${DIG_NXDOMAIN_ANSWERS:-0}" ;;
  *nhc-*.invalid*) hdr NXDOMAIN "qr rd ra" 0 ;;
  *dnssec-failed.org*|*rhybar.cz*) hdr "${DIG_BROKEN_STATUS:-SERVFAIL}" "qr rd ra" 0 ;;
  *isc.org*) hdr NOERROR "qr rd ra ad" 2 ;;
  *example.com*) hdr NOERROR "qr rd ra" 1; echo ";; Query time: 4 msec" ;;
  # DIG_REBIND: private (answers 10.0.0.1), nxdomain, empty (NOERROR, no A), timeout
  *nip.io*)
    case "${DIG_REBIND:-private}" in
      private) hdr NOERROR "qr rd ra" 1; printf ";; ANSWER SECTION:\n10.0.0.1.nip.io.\t60\tIN\tA\t10.0.0.1\n\n" ;;
      nxdomain) hdr NXDOMAIN "qr rd ra" 0 ;;
      empty) hdr NOERROR "qr rd ra" 0 ;;
      timeout) echo ";; connection timed out; no servers could be reached"; exit 9 ;;
    esac ;;
  # DIG_WPAD: the address the wpad name resolves to (unset: no record)
  *wpad*) if [ -n "${DIG_WPAD:-}" ]; then echo "$DIG_WPAD"; fi ;;
  *) hdr NOERROR "qr rd ra" 1 ;;
esac'
  make_stub "$b" doggo 'exit 0'
  make_stub "$b" curl '
args="$*"
case "$args" in
  *--version*) echo "curl 8.0.0"; exit 0 ;;
  *hotspot-detect*) echo "<HTML><HEAD><TITLE>Success</TITLE></HEAD><BODY>Success</BODY></HTML>" ;;
  *generate_204*) printf 204 ;;
  *dns-json*) printf 200 ;;
  *time_connect*) printf "0.010 0.025 0.040 200" ;;
  *) exit 0 ;;
esac'
  make_stub "$b" openssl '
case "$1" in
  x509) echo "issuer=C=US, O=Google Trust Services, CN=WE1" ;;
  version) echo "OpenSSL 3.0.0" ;;
  *) exit 0 ;;
esac'
}

install_macos_stubs() {
  local b="$1"
  # ROUTE_FIXTURE overrides `route -n get default` (VPN on the default route)
  make_stub "$b" route 'cat "${ROUTE_FIXTURE:-$F/macos/route_get.txt}"'
  make_stub "$b" netstat '
case "$*" in
  *-rn*) cat "$F/macos/netstat_rn.txt" ;;
  *-ibn*) cat "$F/macos/netstat_ibn.txt" ;;
  *-anv*) cat "$F/macos/netstat_listen.txt" ;;
esac'
  make_stub "$b" networksetup 'cat "$F/macos/networksetup_ports.txt"'
  make_stub "$b" ifconfig 'case "$1" in awdl0) cat "$F/macos/ifconfig_awdl0.txt" ;; *) cat "${IFCONFIG_FIXTURE:-$F/macos/ifconfig_en0.txt}" ;; esac'
  # ARP_FIXTURE overrides the neighbour cache (conflict scenarios);
  # IFCONFIG_FIXTURE the main interface (another subnet)
  make_stub "$b" arp '
fx="${ARP_FIXTURE:-$F/macos/arp_an.txt}"
if [ "$1" = "-n" ]; then grep "($2)" "$fx"; else cat "$fx"; fi'
  make_stub "$b" ndp 'cat "$F/macos/ndp_rn.txt"'
  # DHCP_FIXTURE overrides the DHCP lease (server-change scenarios)
  make_stub "$b" ipconfig 'cat "${DHCP_FIXTURE:-$F/macos/ipconfig_getpacket.txt}"'
  # SCUTIL_PROXY_FIXTURE overrides `scutil --proxy` (proxy auto-discovery on)
  make_stub "$b" scutil 'case "$1" in --dns) cat "${SCUTIL_DNS_FIXTURE:-$F/macos/scutil_dns.txt}" ;; --proxy) cat "${SCUTIL_PROXY_FIXTURE:-$F/macos/scutil_proxy.txt}" ;; esac'
  make_stub "$b" system_profiler 'cat "$F/macos/sp_wifi.json"'
  make_stub "$b" networkQuality 'cat "$F/macos/networkquality.json"'
  make_stub "$b" sntp 'echo "+0.012000 +/- 0.003000 time.apple.com 192.0.2.53"'
  make_stub "$b" socketfilterfw 'echo "Firewall is enabled. (State = 1)"; echo "Firewall stealth mode is on"'
  make_stub "$b" traceroute 'printf " 1  192.0.2.1  2.1 ms\n 2  198.51.100.1  5.0 ms\n 3  1.1.1.1  8.0 ms\n"'
  make_stub "$b" dns-sd 'echo "12:00:00.000  Add        3  14 .                    _tcp.local.          _ssh"'
  make_stub "$b" nmap '
case "$*" in
  *--version*) echo "Nmap version 7.95" ;;
  # --sweep: host discovery, then the per-device insecure-service scan
  *-sn*) printf "Host: 192.0.2.10 ()\tStatus: Up\nHost: 192.0.2.11 ()\tStatus: Up\nHost: 192.0.2.1 ()\tStatus: Up\nHost: 192.0.2.115 ()\tStatus: Up\n" ;;
  *"-p 21,23,"*) printf "Host: 192.0.2.10 ()\tPorts: 23/open/tcp//telnet///\tIgnored State: closed (8)\nHost: 192.0.2.11 ()\tPorts: \tIgnored State: closed (9)\n" ;;
  *-sT*) echo "Host: 192.0.2.1 ()	Ports: 22/open/tcp//ssh///, 53/open/tcp//domain///, 443/open/tcp//https///	Ignored State: filtered (97)" ;;
esac'
}

install_linux_stubs() {
  local b="$1"
  # IP_NEIGH_FIXTURE overrides the neighbour cache (gateway-MAC change scenarios)
  make_stub "$b" ip '
case "$*" in
  "route show default") cat "$F/linux/ip_route_default.txt" ;;
  "-6 route show default") cat "$F/linux/ip6_route_default.txt" ;;
  "addr show dev wlan0") cat "$F/linux/ip_addr_wlan0.txt" ;;
  "neigh show"*) cat "${IP_NEIGH_FIXTURE:-$F/linux/ip_neigh.txt}" ;;
esac'
  make_stub "$b" nmcli '
case "$*" in
  *DHCP4*) cat "$F/linux/nmcli_dhcp4.txt" ;;
  *"wifi list"*) cat "$F/linux/nmcli_wifi_list.txt" ;;
esac'
  make_stub "$b" resolvectl 'cat "$F/linux/resolvectl_dns.txt"'
  make_stub "$b" iw '
case "$*" in
  *" link") cat "$F/linux/iw_link.txt" ;;
  *"station dump") cat "$F/linux/iw_station_dump.txt" ;;
esac'
  make_stub "$b" ss 'cat "$F/linux/ss_listen.txt"'
  make_stub "$b" systemctl 'case "$2" in ufw) echo active ;; *) echo inactive ;; esac'
  make_stub "$b" chronyc 'echo "System time     : 0.000120000 seconds fast of NTP time"'
}

# new_sandbox <macos|linux> — sets SANDBOX, STUB_BIN, STUB_LOG and exports the
# environment a run.sh invocation needs
new_sandbox() {
  local os_name="$1"
  SANDBOX=$(mktemp -d "${STUBS_TMP_BASE%/}/nhc-test.XXXXXX") || { echo "mktemp failed" >&2; exit 2; }
  [ -n "$SANDBOX" ] && [ -d "$SANDBOX" ] || exit 2
  STUB_BIN="${SANDBOX}/bin"
  mkdir -p "$STUB_BIN" "${SANDBOX}/cache" "${SANDBOX}/tmp"
  STUB_LOG="${SANDBOX}/stub.log"
  : > "$STUB_LOG"
  link_system_tools "$STUB_BIN"
  install_common_stubs "$STUB_BIN"
  if [ "$os_name" = macos ]; then
    install_macos_stubs "$STUB_BIN"
    export NHC_SOCKETFILTERFW="${STUB_BIN}/socketfilterfw"
  else
    install_linux_stubs "$STUB_BIN"
    export NHC_SYSFS_ROOT="${FIXTURES}/linux/sys"
    export NHC_PROC_WIRELESS="${FIXTURES}/linux/proc_net_wireless.txt"
    export NHC_RESOLV_CONF="${FIXTURES}/linux/resolv.conf"
  fi
  export STUB_LOG NHC_OS_OVERRIDE="$os_name" NHC_SAMPLE_SECS=0
  export XDG_CACHE_HOME="${SANDBOX}/cache" TMPDIR="${SANDBOX}/tmp"
  export NHC_OUI_DB="${SANDBOX}/no-oui-db"
  # Without this, nhc_tcp_open connects to the real 1.1.1.1:853 through /dev/tcp.
  make_stub "$STUB_BIN" tcp-probe 'exit "${TCP_PROBE_RC:-0}"'
  export NHC_TCP_PROBE="${STUB_BIN}/tcp-probe"
  unset NHC_TIER NHC_FORMAT NHC_BASELINE NHC_PEER NHC_SWEEP NHC_NO_EXTERNAL NHC_PRIVILEGED NHC_ONLY \
        NHC_PLAN_ONLY NHC_RECORDS NHC_RUN_DIR NHC_STATE_FILE NHC_OS NHC_LISTENER_ALLOW
}

# run_nhc <args...> — run.sh inside the sandbox PATH; sets OUT and RC
run_nhc() {
  OUT=$(PATH="$STUB_BIN" bash "${SKILL_SCRIPTS}/run.sh" "$@" 2>"${SANDBOX}/stderr")
  RC=$?
}

# section <NAME> — the lines of one === NETWORK HEALTH <NAME> === block of $OUT
section() {
  awk -v n="=== NETWORK HEALTH $1 ===" -v e="=== END NETWORK HEALTH $1 ===" '$0 == n { p = 1 } p { print } $0 == e { p = 0 }' <<<"$OUT"
}
