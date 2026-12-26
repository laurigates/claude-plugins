#!/usr/bin/env bash
# shellcheck disable=SC2013,SC2016,SC2034  # check() evals single-quoted assertions; variables are read inside them
# test-run-contract.sh — end-to-end runs of run.sh against stub tools on a
# sandbox PATH (macOS and Linux output shapes), checking:
#   - every section passes the repo's structured-output validator
#   - the stubs, not real tools, answered (sentinel log)
#   - passive state is read before the first active probe
#   - JSON mode: schema, per-check fields, 0600/0700 permissions
#   - gateway missing from the cache: one ping, -W in each OS's unit
#   - baseline: first run INFO, gateway MAC differing from a known network
#     with the same addressing WARN, not ERROR (also with no DHCP server id),
#     a DHCP server change behind the same gateway ERROR,
#     accept re-baselines, randomized MACs stay out of inventory
#   - valid=false (busy link, VPN on the default route) demotes to INFO and
#     adds no perf.history row
#   - --sweep: subnet sweep, per-device services, inventory re-read
#   - DNS: DNSSEC needs an observed validation; rebinding tells no answer
#     from a withheld one
#   - WPAD: the wpad lookup is declared egress and skipped under --no-external
#   - SSDP discovery is a declared LAN target when upnpc is installed
#   - --no-external sends nothing to third parties; usage errors exit 2;
#     an unsupported platform gets one INFO row per dimension; a missing tool
#     becomes a skipped row
set -u

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "${TESTS_DIR}/stubs.sh"
REPO_ROOT="$(cd "${TESTS_DIR}/../../../../../.." && pwd)"
VALIDATOR="${REPO_ROOT}/scripts/check-structured-output-contract.sh"

pass=0; fail=0
ok() { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); printf 'FAIL %s\n' "$1"; [ -n "${2:-}" ] && printf '%s\n' "$2" | head -20; }
check() { if eval "$2"; then ok; else bad "$1" "${3:-}"; fi }
has() { if grep -qF -- "$3" <<<"$2"; then ok; else bad "$1" "missing: $3"; fi }
lacks() { if grep -qF -- "$3" <<<"$2"; then bad "$1" "unexpected: $3"; else ok; fi }

# validate_sections — run every === NETWORK HEALTH X === block through the validator
validate_sections() {
  local label="$1" name block
  [ -f "$VALIDATOR" ] || return 0
  for name in $(sed -n 's/^=== NETWORK HEALTH \([A-Z]*\) ===$/\1/p' <<<"$OUT"); do
    block=$(section "$name")
    if bash "$VALIDATOR" --validate - <<<"$block" >"${SANDBOX}/validate.out" 2>&1; then ok
    else bad "${label}: section ${name} fails the contract" "$(cat "${SANDBOX}/validate.out")"; fi
  done
}

cleanup() { [ -n "${SANDBOX:-}" ] && rm -rf "$SANDBOX"; }
trap cleanup EXIT

# --- 1. macOS quick, kv ------------------------------------------------------
new_sandbox macos
check "stub fping shadows the real one" '[ "$(PATH="$STUB_BIN" command -v fping)" = "$STUB_BIN/fping" ]'
run_nhc --tier=quick
check "macOS quick exits 0 or 1" '[ "$RC" -le 1 ]' "rc=$RC $(cat "$SANDBOX/stderr")"
validate_sections "macOS quick"
has "plan section printed" "$OUT" "=== NETWORK HEALTH PLAN ==="
has "rollup section printed" "$OUT" "=== NETWORK HEALTH ROLLUP ==="
for dim_title in PRE ADDRESSING DNS QUALITY LATENCY SECURITY PERF ANOMALIES; do
  has "macOS section ${dim_title}" "$OUT" "=== NETWORK HEALTH ${dim_title} ==="
done
has "sentinel: route stub ran" "$(cat "$STUB_LOG")" "route -n get default"
has "sentinel: fping stub ran" "$(cat "$STUB_LOG")" "fping -C"
has "sentinel: system_profiler stub ran" "$(cat "$STUB_LOG")" "system_profiler SPAirPortDataType -json"
first_arp=$(grep -n '^arp -an' "$STUB_LOG" | head -n1 | cut -d: -f1)
first_fping=$(grep -n '^fping -C' "$STUB_LOG" | head -n1 | cut -d: -f1)
check "neighbour cache read before the first active probe" '[ -n "$first_arp" ] && [ -n "$first_fping" ] && [ "$first_arp" -lt "$first_fping" ]' "arp line ${first_arp:-none}, fping line ${first_fping:-none}"
has "VPN Supplemental resolver is not the system resolver" "$(section DNS)" "DNS_CONFIG_VALUE=2001:db8:0:1::1,192.0.2.1"
has "gateway answered" "$(section LATENCY)" "LAT_GATEWAY_IDLE=OK"
has "Wi-Fi signal graded" "$(section QUALITY)" "WIFI_SIGNAL=OK"
has "WPA3-transition read through Apple's typo" "$(section SECURITY)" "SEC_WIFI_SECURITY_VALUE=wpa3_transition"
has "wildcard listeners flagged" "$(section SECURITY)" "SEC_LOCAL_HOST_LISTENERS=WARN"
has "WARN rows carry a remediation hint key" "$(section SECURITY)" "SEC_LOCAL_HOST_LISTENERS_HINT="
has "no ARP conflict from broadcast/multicast/APIPA rows" "$(section ANOMALIES)" "ANOM_ARP_CONFLICTS=OK"
has "first run writes the baseline" "$(section ANOMALIES)" "ANOM_BASELINE_DRIFT_VALUE=written"
has "root-only check is a skipped row" "$(section ADDRESSING)" "TYPE=skipped CHECK=addr.dhcp_servers"
lacks "quick tier never scans the gateway" "$(cat "$STUB_LOG")" "nmap -sT"
lacks "quick tier never runs a load test" "$(cat "$STUB_LOG")" "networkQuality"
lacks "skill never runs sudo" "$(cat "$STUB_LOG")" "sudo"
lacks "gateway MAC not printed as a value" "$OUT" "02:00:5e:00:00:01"
base_file=$(find "$XDG_CACHE_HOME/network-health-check" -name baseline.env 2>/dev/null | head -n1)
check "baseline written" '[ -n "$base_file" ]'
check "baseline is 0600" '[ "$(ls -l "$base_file" | cut -c1-10)" = "-rw-------" ]'
check "baseline dir is 0700" '[ "$(ls -ld "$(dirname "$base_file")" | cut -c1-10)" = "drwx------" ]'
# Randomized (locally administered) MACs rotate by design: they stay out of the
# inventory, so a phone rejoining with a new MAC is not a new device.
inventory=$(grep '^INVENTORY=' "$base_file")
has "inventory keeps a universal MAC" "$inventory" "00:00:5e:00:53:10"
lacks "inventory leaves out the randomized (LAA) MAC" "$inventory" "06:01:02:03:04:05"
sed 's/6:1:2:3:4:5 /a:1:2:3:4:6 /' "$FIXTURES/macos/arp_an.txt" > "${SANDBOX}/arp_laa_rotated.txt"
check "fixture edit rotated the LAA MAC" '! cmp -s "$FIXTURES/macos/arp_an.txt" "${SANDBOX}/arp_laa_rotated.txt"'
ARP_FIXTURE="${SANDBOX}/arp_laa_rotated.txt" run_nhc --tier=quick --only=anomalies
has "a rotated randomized MAC is not a new device" "$(section ANOMALIES)" "ANOM_BASELINE_DRIFT=OK"
sed 's/6:1:2:3:4:5 /0:0:5e:0:53:20 /' "$FIXTURES/macos/arp_an.txt" > "${SANDBOX}/arp_new_device.txt"
ARP_FIXTURE="${SANDBOX}/arp_new_device.txt" run_nhc --tier=quick --only=anomalies
has "control: a new universal MAC is a new device" "$(section ANOMALIES)" "ANOM_BASELINE_DRIFT=WARN"

# --- 2. gateway MAC differs from a known network with the same subnet -> WARN --
# Consumer routers share addressing (192.168.1.0/24, DHCP server .1), so a
# second network on a known subnet looks exactly like a gateway-MAC change: a
# new router, a different network, or ARP spoofing. That is WARN, never ERROR.
sed 's/2:0:5e:0:0:1 /2:0:5e:0:0:99 /' "$FIXTURES/macos/arp_an.txt" > "${SANDBOX}/arp_changed.txt"
check "fixture edit changed the gateway MAC" '! cmp -s "$FIXTURES/macos/arp_an.txt" "${SANDBOX}/arp_changed.txt"'
run_nhc --tier=quick --only=anomalies
has "unchanged second run matches" "$(section ANOMALIES)" "ANOM_GATEWAY_MAC=OK"
ARP_FIXTURE="${SANDBOX}/arp_changed.txt" run_nhc --tier=quick --only=anomalies
has "a second network on the same subnet+DHCP server is WARN" "$(section ANOMALIES)" "ANOM_GATEWAY_MAC=WARN"
lacks "a second network on the same subnet is not ERROR" "$(section ANOMALIES)" "ANOM_GATEWAY_MAC=ERROR"
check "a second network on the same subnet exits 0" '[ "$RC" -eq 0 ]' "rc=$RC"
has "the hint names a different network as an explanation" "$(section ANOMALIES)" "a different network with the same addressing"
has "the hint names ARP spoofing as an explanation" "$(section ANOMALIES)" "ARP spoofing"
has "the hint says --baseline=accept records it" "$(section ANOMALIES)" "--baseline=accept records it"
validate_sections "baseline drift"
ARP_FIXTURE="${SANDBOX}/arp_changed.txt" run_nhc --tier=quick --only=anomalies
has "the WARN repeats until accepted" "$(section ANOMALIES)" "ANOM_GATEWAY_MAC=WARN"
ARP_FIXTURE="${SANDBOX}/arp_changed.txt" run_nhc --tier=quick --only=anomalies --baseline=accept
has "--baseline=accept re-baselines" "$(section ANOMALIES)" "re-baselined"
ARP_FIXTURE="${SANDBOX}/arp_changed.txt" run_nhc --tier=quick --only=anomalies
has "after accept the new gateway matches" "$(section ANOMALIES)" "ANOM_GATEWAY_MAC=OK"
cleanup

# --- 2a. DHCP server differs behind the same gateway -> ERROR, baseline held ----
# The DHCP server id is part of NETWORK_ID, so a rogue DHCP server used to look
# like an unknown network: "first run", exit 0, and its facts became the baseline.
new_sandbox macos
run_nhc --tier=quick --only=anomalies
has "control: first run writes the baseline" "$(section ANOMALIES)" "ANOM_BASELINE_DRIFT_VALUE=written"
sed 's/^server_identifier (ip): 192.0.2.1$/server_identifier (ip): 192.0.2.66/' "$FIXTURES/macos/ipconfig_getpacket.txt" > "${SANDBOX}/dhcp_changed.txt"
check "fixture edit changed the DHCP server" '! cmp -s "$FIXTURES/macos/ipconfig_getpacket.txt" "${SANDBOX}/dhcp_changed.txt"'
DHCP_FIXTURE="${SANDBOX}/dhcp_changed.txt" run_nhc --tier=quick --only=anomalies
has "a changed DHCP server is an ERROR" "$(section ANOMALIES)" "ANOM_BASELINE_DRIFT=ERROR"
has "the message names both servers" "$(section ANOMALIES)" "DHCP_SERVER 192.0.2.1 -> 192.0.2.66"
has "the gateway MAC still matches" "$(section ANOMALIES)" "ANOM_GATEWAY_MAC=OK"
validate_sections "DHCP server change"
DHCP_FIXTURE="${SANDBOX}/dhcp_changed.txt" run_nhc --tier=quick --only=anomalies
has "the ERROR repeats until accepted" "$(section ANOMALIES)" "ANOM_BASELINE_DRIFT=ERROR"
DHCP_FIXTURE="${SANDBOX}/dhcp_changed.txt" run_nhc --tier=standard --only=pre,perf,anomalies
has "a held network with a speed test is still an ERROR" "$(section ANOMALIES)" "ANOM_BASELINE_DRIFT=ERROR"
lacks "a held network's speed test prints no shell error" "$(cat "$SANDBOX/stderr")" "No such file"
run_nhc --tier=quick --only=anomalies
has "the original DHCP server still matches" "$(section ANOMALIES)" "ANOM_BASELINE_DRIFT=OK"
DHCP_FIXTURE="${SANDBOX}/dhcp_changed.txt" run_nhc --tier=quick --only=anomalies --baseline=accept
DHCP_FIXTURE="${SANDBOX}/dhcp_changed.txt" run_nhc --tier=quick --only=anomalies
has "after accept the new DHCP server matches" "$(section ANOMALIES)" "ANOM_BASELINE_DRIFT=OK"
# With two accepted servers, a third is compared with the newest baseline, and
# whatever else changed is named with it.
for b in "$XDG_CACHE_HOME"/network-health-check/*/baseline.env; do
  if grep -q '192.0.2.66' "$b"; then touch -t 202601020000 "$b"; else touch -t 202601010000 "$b"; fi
done
for third in 77 78 79; do
  sed "s/^server_identifier (ip): 192.0.2.1\$/server_identifier (ip): 192.0.2.${third}/" "$FIXTURES/macos/ipconfig_getpacket.txt" > "${SANDBOX}/dhcp_third.txt"
  DHCP_FIXTURE="${SANDBOX}/dhcp_third.txt" run_nhc --tier=quick --only=anomalies
  has "server .${third} is compared with the newest baseline" "$(section ANOMALIES)" "DHCP_SERVER 192.0.2.66 -> 192.0.2.${third}"
done
# Going back to the first server makes its baseline the last one used.
run_nhc --tier=quick --only=anomalies
DHCP_FIXTURE="${SANDBOX}/dhcp_third.txt" run_nhc --tier=quick --only=anomalies
has "after a return to the first server, that one is compared" "$(section ANOMALIES)" "DHCP_SERVER 192.0.2.1 -> 192.0.2.79"
sed 's/\(nameserver\[0\] : \).*/\1198.51.100.99/' "$FIXTURES/macos/scutil_dns.txt" > "${SANDBOX}/dns_changed.txt"
SCUTIL_DNS_FIXTURE="${SANDBOX}/dns_changed.txt" DHCP_FIXTURE="${SANDBOX}/dhcp_third.txt" run_nhc --tier=quick --only=anomalies
has "a resolver changed with the DHCP server is named too" "$(section ANOMALIES)" "192.0.2.1 -> 192.0.2.79; RESOLVERS "
cleanup

# --- 2a2. Ordinary networks that must not raise the DHCP alarm --------------------
other_network() { # <label>: the run is a first run, not an alarm
  has "${1}: first run" "$(section ANOMALIES)" "ANOM_BASELINE_DRIFT_VALUE=written"
  check "${1}: exits 0" '[ "$RC" -eq 0 ]' "rc=$RC"
}
new_sandbox macos
sed 's/inet 192\.0\.2\.115 netmask 0xffffff00 broadcast 192\.0\.2\.255/inet 198.51.100.115 netmask 0xffffff00 broadcast 198.51.100.255/' "$FIXTURES/macos/ifconfig_en0.txt" > "${SANDBOX}/ifconfig_guest.txt"
sed 's/^server_identifier (ip): 192.0.2.1$/server_identifier (ip): 192.0.2.66/' "$FIXTURES/macos/ipconfig_getpacket.txt" > "${SANDBOX}/dhcp_changed.txt"
grep -v '^server_identifier' "$FIXTURES/macos/ipconfig_getpacket.txt" > "${SANDBOX}/dhcp_unknown.txt"
sed 's/^\(? (192\.0\.2\.1) at \)[^ ]*/\102:00:5e:00:53:99/' "$FIXTURES/macos/arp_an.txt" > "${SANDBOX}/arp_other.txt"
check "fixture edits took effect" '! cmp -s "$FIXTURES/macos/arp_an.txt" "${SANDBOX}/arp_other.txt" && grep -q 198.51.100.115 "${SANDBOX}/ifconfig_guest.txt" && ! cmp -s "$FIXTURES/macos/ipconfig_getpacket.txt" "${SANDBOX}/dhcp_unknown.txt"'
run_nhc --tier=quick --only=anomalies
IFCONFIG_FIXTURE="${SANDBOX}/ifconfig_guest.txt" DHCP_FIXTURE="${SANDBOX}/dhcp_changed.txt" run_nhc --tier=quick --only=anomalies
other_network "guest network behind the same gateway"
lacks "another subnet is not called a known one" "$(section ANOMALIES)" "a known network also uses"
ARP_FIXTURE="${SANDBOX}/arp_other.txt" DHCP_FIXTURE="${SANDBOX}/dhcp_changed.txt" run_nhc --tier=quick --only=anomalies
other_network "another site with the same addressing"
has "the first run says the subnet is already known" "$(section ANOMALIES)" "a known network also uses 192.0.2.0/24"
DHCP_FIXTURE="${SANDBOX}/dhcp_unknown.txt" run_nhc --tier=quick --only=anomalies
lacks "an unreadable DHCP server is not an ERROR" "$(section ANOMALIES)" "ANOM_BASELINE_DRIFT=ERROR"
cleanup
new_sandbox macos
grep -v '^server_identifier' "$FIXTURES/macos/ipconfig_getpacket.txt" > "${SANDBOX}/dhcp_unknown.txt"
DHCP_FIXTURE="${SANDBOX}/dhcp_unknown.txt" run_nhc --tier=quick --only=anomalies
run_nhc --tier=quick --only=anomalies
other_network "DHCP server unknown before, known now"
DHCP_FIXTURE="${SANDBOX}/dhcp_unknown.txt" run_nhc --tier=quick --only=anomalies
has "DHCP server unknown again still matches its own baseline" "$(section ANOMALIES)" "ANOM_BASELINE_DRIFT=OK"
cleanup
new_sandbox macos
grep -v '^server_identifier' "$FIXTURES/macos/ipconfig_getpacket.txt" > "${SANDBOX}/dhcp_unknown.txt"
run_nhc --tier=quick --only=anomalies
DHCP_FIXTURE="${SANDBOX}/dhcp_unknown.txt" run_nhc --tier=quick --only=anomalies
other_network "DHCP server known before, unreadable now"
cleanup

# --- 2b. gateway missing from the cache: one ping, in each OS's -W unit ----------
# macOS ping -W is milliseconds and Linux ping -W is seconds; -W 1 on macOS
# waits 1 ms, misses the ARP reply and leaves GATEWAY_MAC and NETWORK_ID empty.
new_sandbox macos
grep -vF '(192.0.2.1)' "$FIXTURES/macos/arp_an.txt" > "${SANDBOX}/arp_no_gw.txt"
check "fixture edit dropped the macOS gateway row" '! cmp -s "$FIXTURES/macos/arp_an.txt" "${SANDBOX}/arp_no_gw.txt"'
ARP_FIXTURE="${SANDBOX}/arp_no_gw.txt" run_nhc --tier=quick --only=addressing
check "macOS gateway ping waits 1000 ms (-W is milliseconds)" 'grep -qx "ping -c 1 -W 1000 192.0.2.1" "$STUB_LOG"' "$(grep '^ping' "$STUB_LOG")"
cleanup
new_sandbox linux
grep -v '^192\.0\.2\.1 ' "$FIXTURES/linux/ip_neigh.txt" > "${SANDBOX}/ip_neigh_no_gw.txt"
check "fixture edit dropped the Linux gateway row" '! cmp -s "$FIXTURES/linux/ip_neigh.txt" "${SANDBOX}/ip_neigh_no_gw.txt"'
IP_NEIGH_FIXTURE="${SANDBOX}/ip_neigh_no_gw.txt" run_nhc --tier=quick --only=addressing
check "Linux gateway ping waits 1 s (-W is seconds)" 'grep -qx "ping -c 1 -W 1 192.0.2.1" "$STUB_LOG"' "$(grep '^ping' "$STUB_LOG")"
cleanup

# --- 3. macOS standard, json ---------------------------------------------------
new_sandbox macos
run_nhc --tier=standard --format=json
validate_sections "macOS standard json"
lacks "json mode prints no dimension sections" "$OUT" "=== NETWORK HEALTH DNS ==="
rj=$(sed -n 's/^RESULT_JSON=//p' <<<"$OUT")
check "RESULT_JSON printed and exists" '[ -n "$rj" ] && [ -f "$rj" ]' "$OUT"
case "$rj" in "$XDG_CACHE_HOME"/network-health-check/*/*/result.json) ok ;; *) bad "result.json under the cache root" "$rj" ;; esac
check "result.json is 0600" '[ "$(ls -l "$rj" | cut -c1-10)" = "-rw-------" ]'
if command -v jq >/dev/null 2>&1 && [ -f "$rj" ]; then
  check "result.json parses" 'jq -e . "$rj" >/dev/null'
  check "schema_version is 1" '[ "$(jq -r .schema_version "$rj")" = 1 ]'
  check "every check carries the contract fields" \
    '[ "$(jq "[.checks[] | select(has(\"id\") and has(\"dimension\") and has(\"status\") and has(\"value\") and has(\"unit\") and has(\"threshold\") and has(\"threshold_source\") and has(\"tool\") and has(\"egress\") and has(\"valid\") and has(\"duration_ms\") | not)] | length" "$rj")" = 0 ]'
  check "statuses are from the closed set" \
    '[ "$(jq "[.checks[].status | select(IN(\"OK\",\"WARN\",\"ERROR\",\"INFO\",\"SKIP\") | not)] | length" "$rj")" = 0 ]'
  check "upload RPM 174 is an ERROR (<300)" '[ "$(jq -r ".checks[] | select(.id==\"lat.responsiveness_rpm\") | .status" "$rj")" = ERROR ]'
  check "load test declares its egress" '[ "$(jq -r ".checks[] | select(.id==\"perf.wan_down_up\") | .egress[0]" "$rj")" = mensura.cdn-apple.com ]'
  check "gateway scan finds 22/53/443" '[ "$(jq -r ".checks[] | select(.id==\"sec.gateway_services_lan\") | .value" "$rj")" = "22,53,443" ]'
  check "dimensions map matches the rollup" '[ "$(jq -r ".dimensions | length" "$rj")" = 8 ]'
  # The plan promises every third-party host the run would contact.
  plan_egress=",$(sed -n 's/^EGRESS_HOSTS=//p' <<<"$OUT"),"
  unplanned=$(jq -r '.checks[].egress[]?' "$rj" | sort -u | while read -r eg; do
    case "$eg" in (""|192.0.2.*) continue ;; esac
    case "$plan_egress" in (*",$eg,"*) ;; (*) echo "$eg" ;; esac
  done)
  check "every recorded egress is in the plan's EGRESS_HOSTS" '[ -z "$unplanned" ]' "not in plan: $unplanned"
  has "the plan names the random-label NXDOMAIN lookups" "$plan_egress" "via-resolver:<random>.com"
fi
has "standard plan lists the mDNS service browse" "$(section PLAN)" "mdns-service-browse"
has "standard tier scans the gateway only, politely" "$(cat "$STUB_LOG")" "nmap -sT --top-ports 100 -T3 -Pn -oG - 192.0.2.1"
lacks "no version probes" "$(cat "$STUB_LOG")" "-sV"
lacks "no --allports" "$(cat "$STUB_LOG")" "--allports"
lacks "no subnet sweep without --sweep" "$(cat "$STUB_LOG")" "nmap -sn"
cleanup

# --- 3b. valid=false demotes WARN/ERROR to INFO ----------------------------------
# A busy link or a VPN on the default route makes latency and throughput
# numbers meaningless, not bad. Section 3 is the control: the same fixture's
# upload RPM 174 is an ERROR there.
rpm_row() { jq -r ".checks[] | select(.id==\"lat.responsiveness_rpm\") | \"\(.status) \(.valid)\"" "$1"; }
if command -v jq >/dev/null 2>&1; then
  new_sandbox macos
  NHC_BG_INVALID_MBPS=0 run_nhc --tier=standard --format=json --only=pre,latency
  rj=$(sed -n 's/^RESULT_JSON=//p' <<<"$OUT")
  check "busy link: RESULT_JSON written" '[ -n "$rj" ] && [ -f "$rj" ]' "$OUT"
  check "busy link: upload RPM 174 is INFO valid=false" '[ "$(rpm_row "$rj")" = "INFO false" ]' "$(rpm_row "$rj" 2>&1)"
  check "busy link: the message keeps the would-be status" 'jq -r ".checks[] | select(.id==\"lat.responsiveness_rpm\") | .message" "$rj" | grep -q "would be ERROR"'
  cleanup

  new_sandbox macos
  sed 's/interface: en0/interface: utun4/' "$FIXTURES/macos/route_get.txt" > "${SANDBOX}/route_vpn.txt"
  check "fixture edit put utun4 on the default route" '! cmp -s "$FIXTURES/macos/route_get.txt" "${SANDBOX}/route_vpn.txt"'
  ROUTE_FIXTURE="${SANDBOX}/route_vpn.txt" run_nhc --tier=standard --format=json --only=latency
  rj=$(sed -n 's/^RESULT_JSON=//p' <<<"$OUT")
  has "VPN detected on the default route" "$OUT" "VPN=true"
  check "VPN: upload RPM 174 is INFO valid=false" '[ "$(rpm_row "$rj")" = "INFO false" ]' "$(rpm_row "$rj" 2>&1)"
  check "VPN: the run does not exit 1 on an invalidated row" '[ "$RC" -eq 0 ]' "rc=$RC"
  cleanup
fi

# --- 3b2. perf.history: only valid runs feed the rolling median ------------------
# A busy-link or VPN run's throughput would drag the median anom.perf_drift
# compares against.
new_sandbox macos
NHC_BG_INVALID_MBPS=0 run_nhc --tier=standard --only=pre,perf,anomalies
has "busy link: the run is marked invalid" "$OUT" "valid=false"
hist=$(find "$XDG_CACHE_HOME/network-health-check" -name perf.history 2>/dev/null | head -n1)
check "busy link: no perf.history row" '[ -z "$hist" ] || [ ! -s "$hist" ]' "$(cat "$hist" 2>/dev/null)"
run_nhc --tier=standard --only=pre,perf,anomalies
hist=$(find "$XDG_CACHE_HOME/network-health-check" -name perf.history 2>/dev/null | head -n1)
check "control: a valid run appends one perf.history row" '[ -n "$hist" ] && [ "$(wc -l < "$hist" | tr -d " ")" = 1 ]' "$(cat "$hist" 2>/dev/null)"
cleanup

# --- 3c. --sweep: host sweep, per-device services, inventory re-read -----------------
new_sandbox macos
run_nhc --tier=quick --only=security,anomalies --sweep
has "sweep runs a ping sweep of the subnet" "$(cat "$STUB_LOG")" "nmap -sn -T3 -oG - 192.0.2.0/24"
has "sweep scans the insecure-service ports" "$(cat "$STUB_LOG")" "-p 21,23,445,554,1883,2375,3389,5555,5900"
dev_hosts=$(grep -- '-p 21,23,' "$STUB_LOG" | sed -n 's/.*-oG - //p' | tr ' ' '\n')
check "per-device scan targets the swept devices" 'grep -qx 192.0.2.10 <<<"$dev_hosts" && grep -qx 192.0.2.11 <<<"$dev_hosts"' "$dev_hosts"
check "per-device scan leaves out the gateway" '! grep -qx 192.0.2.1 <<<"$dev_hosts"' "$dev_hosts"
check "per-device scan leaves out this host" '! grep -qx 192.0.2.115 <<<"$dev_hosts"' "$dev_hosts"
has "telnet on a device is an ERROR" "$(section SECURITY)" "SEC_DEVICE_INSECURE_SERVICES=ERROR"
has "the exposed device is named" "$(section SECURITY)" "192.0.2.10:23"
has "inventory re-reads the cache after the sweep" "$(section ANOMALIES)" "cache after --sweep"
check "neighbour cache read twice (passive, then after the sweep)" '[ "$(grep -c "^arp -an" "$STUB_LOG")" -ge 2 ]' "$(grep -c '^arp -an' "$STUB_LOG")"
validate_sections "sweep"
cleanup

# --- 4. --no-external ----------------------------------------------------------
new_sandbox macos
run_nhc --tier=standard --no-external
has "plan declares no egress" "$(section PLAN)" "EGRESS_HOSTS=none"
lacks "no packet to 1.1.1.1" "$(cat "$STUB_LOG")" "1.1.1.1"
lacks "no request to cloudflare" "$(cat "$STUB_LOG")" "cloudflare"
lacks "no request to apple.com" "$(cat "$STUB_LOG")" "apple.com"
lacks "no query to a public test zone" "$(cat "$STUB_LOG")" "isc.org"
lacks "no sntp" "$(cat "$STUB_LOG")" "sntp"
lacks "no networkQuality" "$(cat "$STUB_LOG")" "networkQuality"
has "skipped rows say why" "$OUT" "MSG=--no-external"
validate_sections "no-external"
cleanup

# --- 4a. WPAD: the lookup goes to the resolver, so it is declared egress ------------
new_sandbox macos
sed 's/ProxyAutoDiscoveryEnable : 0/ProxyAutoDiscoveryEnable : 1/' "$FIXTURES/macos/scutil_proxy.txt" > "${SANDBOX}/scutil_proxy_wpad.txt"
check "fixture edit turned proxy auto-discovery on" '! cmp -s "$FIXTURES/macos/scutil_proxy.txt" "${SANDBOX}/scutil_proxy_wpad.txt"'
export SCUTIL_PROXY_FIXTURE="${SANDBOX}/scutil_proxy_wpad.txt" DIG_WPAD=192.0.2.80
run_nhc --tier=quick --only=security
has "WPAD on with a wpad record is an ERROR" "$(section SECURITY)" "SEC_WPAD_PROXY=ERROR"
has "sentinel: the wpad lookup reached the stub" "$(cat "$STUB_LOG")" "dig wpad +search"
has "the plan declares the wpad lookup" "$(section PLAN)" "via-resolver:wpad"
if command -v jq >/dev/null 2>&1; then
  run_nhc --tier=quick --only=security --format=json
  rj=$(sed -n 's/^RESULT_JSON=//p' <<<"$OUT")
  wpad_egress=$(jq -r '.checks[] | select(.id=="sec.wpad_proxy") | .egress | join(",")' "$rj" 2>/dev/null)
  check "the wpad row records its egress" '[ "$wpad_egress" = "via-resolver:wpad" ]' "egress=${wpad_egress}"
  has "the wpad row's egress is in the plan's EGRESS_HOSTS" ",$(sed -n 's/^EGRESS_HOSTS=//p' <<<"$OUT")," ",via-resolver:wpad,"
fi
: > "$STUB_LOG"
run_nhc --tier=quick --only=security --no-external
has "--no-external: WPAD on is still graded" "$(section SECURITY)" "SEC_WPAD_PROXY=WARN"
has "--no-external: the message says the lookup was skipped" "$(section SECURITY)" "wpad lookup skipped: --no-external"
lacks "--no-external sends no wpad lookup to the resolver" "$(cat "$STUB_LOG")" "dig wpad"
has "control: the scutil stub ran under --no-external" "$(cat "$STUB_LOG")" "scutil --proxy"
validate_sections "WPAD no-external"
unset SCUTIL_PROXY_FIXTURE DIG_WPAD
cleanup

# --- 4b. DNSSEC oracles: OK only when a validation was observed ------------------
new_sandbox macos
run_nhc --tier=quick --only=dns
has "control: validating resolvers grade OK" "$(section DNS)" "DNS_DNSSEC_VALIDATION=OK"
DIG_ORACLE_FAIL=1 run_nhc --tier=quick --only=dns
has "sentinel: the oracle queries reached the stub" "$(cat "$STUB_LOG")" "dnssec-failed.org"
has "no oracle answer is INFO, not OK" "$(section DNS)" "DNS_DNSSEC_VALIDATION=INFO"
has "no oracle answer is reported inconclusive" "$(section DNS)" "DNS_DNSSEC_VALIDATION_VALUE=inconclusive"
validate_sections "DNSSEC no answer"

# --- 4c. Deep-tier rebinding: a timeout is not protection -----------------------
run_nhc --tier=deep --only=dns
has "sentinel: the nip.io query reached the stub" "$(cat "$STUB_LOG")" "10.0.0.1.nip.io"
has "private answer for a public name warns" "$(section DNS)" "DNS_REBINDING_PROTECTION=WARN"
DIG_REBIND=nxdomain run_nhc --tier=deep --only=dns
has "NXDOMAIN counts as withheld" "$(section DNS)" "DNS_REBINDING_PROTECTION=OK"
DIG_REBIND=empty run_nhc --tier=deep --only=dns
has "NOERROR with no A record counts as withheld" "$(section DNS)" "DNS_REBINDING_PROTECTION=OK"
DIG_REBIND="timeout" run_nhc --tier=deep --only=dns
has "no answer is a skipped row" "$(section DNS)" "TYPE=skipped CHECK=dns.rebinding_protection"
lacks "no answer is never graded blocked" "$(section DNS)" "DNS_REBINDING_PROTECTION=OK"
validate_sections "rebinding timeout"
cleanup

# --- 4d. SSDP discovery is a declared LAN target when upnpc is installed --------
new_sandbox macos
run_nhc --plan --tier=standard
lacks "control: without upnpc the plan declares no SSDP discovery" "$(section PLAN)" "ssdp-discovery"
make_stub "$STUB_BIN" upnpc 'echo "No IGD UPnP Device found on the network !"'
run_nhc --plan --tier=standard
has "with upnpc the plan declares SSDP discovery beside the mDNS browse" "$(section PLAN)" "LAN_TARGETS=gateway,gateway-tcp-scan-top100,mdns-service-browse,ssdp-discovery"
run_nhc --plan --tier=quick
lacks "quick tier runs no upnpc, so no SSDP discovery" "$(section PLAN)" "ssdp-discovery"
run_nhc --tier=standard --only=security
has "sentinel: the upnpc stub ran in standard tier" "$(cat "$STUB_LOG")" "upnpc -s"
cleanup

# --- 5. Linux quick (two RA sources, weak signal, EUI-64) ------------------------
new_sandbox linux
run_nhc --tier=quick
check "Linux quick exits 1 on the rogue-RA ERROR" '[ "$RC" -eq 1 ]' "rc=$RC $(cat "$SANDBOX/stderr")"
validate_sections "Linux quick"
has "sentinel: ip stub ran" "$(cat "$STUB_LOG")" "ip route show default"
has "Linux medium from sysfs" "$(section PRE)" "PRE_LINK_TYPE_VALUE=wifi"
has "two RA sources is an ERROR" "$(section ADDRESSING)" "ADDR_IPV6_RA=ERROR"
has "EUI-64 address warned" "$(section ADDRESSING)" "ADDR_IPV6_HEALTH=WARN"
has "resolvectl resolvers" "$(section DNS)" "DNS_CONFIG_VALUE=192.0.2.1,2001:db8:0:1::1"
has "iw signal -71 dBm warns" "$(section QUALITY)" "WIFI_SIGNAL=WARN"
has "retry ratio from station dump" "$(section QUALITY)" "WIFI_RETRIES_VALUE=15.0 %"
has "nmcli security mode" "$(section SECURITY)" "SEC_WIFI_SECURITY=WARN"
has "ss listeners" "$(section SECURITY)" "22(sshd)"
has "chrony offset" "$(section ADDRESSING)" "ADDR_NTP=OK"
has "rollup mixes WARN and ERROR rows" "$(section ROLLUP)" "SEVERITY=WARN"
cleanup

# --- 5b. Linux without nmcli: no DHCP server id, gateway MAC still compared ------
# systemd-networkd/dhclient hosts and static addresses have no DHCP server id;
# the gateway-MAC change must not pass as a new network there.
new_sandbox linux
rm -f "$STUB_BIN/nmcli"
check "no nmcli on the sandbox PATH" '! PATH="$STUB_BIN" command -v nmcli >/dev/null'
sed 's/02:00:5e:00:00:01/02:00:5e:00:00:99/g' "$FIXTURES/linux/ip_neigh.txt" > "${SANDBOX}/ip_neigh_changed.txt"
check "fixture edit changed the Linux gateway MAC" '! cmp -s "$FIXTURES/linux/ip_neigh.txt" "${SANDBOX}/ip_neigh_changed.txt"'
run_nhc --tier=quick --only=anomalies
has "no-nmcli first run writes the baseline" "$(section ANOMALIES)" "ANOM_BASELINE_DRIFT_VALUE=written"
empty_dhcp="DHCP_SERVER=''"
check "baseline records an empty DHCP server" 'grep -qxF "$empty_dhcp" "$(find "$XDG_CACHE_HOME/network-health-check" -name baseline.env | head -n1)"'
IP_NEIGH_FIXTURE="${SANDBOX}/ip_neigh_changed.txt" run_nhc --tier=quick --only=anomalies
has "gateway MAC change without a DHCP server id is still compared (WARN)" "$(section ANOMALIES)" "ANOM_GATEWAY_MAC=WARN"
lacks "gateway MAC change without a DHCP server id is not a silent first run" "$(section ANOMALIES)" "ANOM_BASELINE_DRIFT_VALUE=written"
has "the message says the DHCP server is unknown" "$(section ANOMALIES)" "DHCP server unknown"
validate_sections "Linux no-nmcli gateway change"
cleanup

# --- 6. Missing tools become skipped rows ------------------------------------------
new_sandbox linux
rm -f "$STUB_BIN/fping" "$STUB_BIN/ping"
run_nhc --tier=quick --only=latency
has "no fping/ping -> skipped" "$(section LATENCY)" "TYPE=skipped CHECK=lat.gateway_idle"
validate_sections "missing tools"
cleanup

# --- 6b. Neither doggo nor curl: DoT is probed over TCP, DoH stays untested ---------
new_sandbox linux
rm -f "$STUB_BIN/doggo" "$STUB_BIN/curl"
run_nhc --tier=quick --only=dns
has "sentinel: the TCP probe seam ran, not /dev/tcp" "$(cat "$STUB_LOG")" "tcp-probe 1.1.1.1 853"
has "DoT open without a DoH client is OK" "$(section DNS)" "DNS_ENCRYPTED_AVAILABILITY=OK"
has "DoH is untested, not blocked" "$(section DNS)" "DNS_ENCRYPTED_AVAILABILITY_VALUE=DoT=yes,DoH=untested"
TCP_PROBE_RC=1 run_nhc --tier=quick --only=dns
has "DoT closed without a DoH client is WARN, not ERROR" "$(section DNS)" "DNS_ENCRYPTED_AVAILABILITY=WARN"
validate_sections "no DoH client"
cleanup

# --- 7. Unsupported platform, usage errors, --plan -----------------------------------
new_sandbox unsupported
run_nhc --tier=quick
check "unsupported platform exits 0" '[ "$RC" -eq 0 ]' "rc=$RC"
has "one INFO row per dimension" "$(section DNS)" "TYPE=dns.platform MSG=unsupported platform"
validate_sections "unsupported"
run_nhc --tier=bogus
check "bad --tier exits 2" '[ "$RC" -eq 2 ]'
run_nhc --only=dns,nope
check "bad --only exits 2" '[ "$RC" -eq 2 ]'
run_nhc '--peer=host;rm'
check "--peer rejects shell metacharacters" '[ "$RC" -eq 2 ]'
: > "$STUB_LOG"
run_nhc --plan --tier=deep --sweep
check "--plan exits 0" '[ "$RC" -eq 0 ]'
has "--plan estimates seconds" "$OUT" "ESTIMATED_SECONDS="
lacks "--plan runs no probe" "$OUT" "=== NETWORK HEALTH ROLLUP ==="
cleanup

# --- 8. The scripts parse on stock macOS bash 3.2 ------------------------------------
# Bash 3.2 ends $( ) at the first unbalanced ")" of a case pattern. OLD_BASH names
# a 3.2 binary elsewhere; without one this section checks nothing.
old_bash="${OLD_BASH:-/bin/bash}"
if [ "$("$old_bash" -c 'echo "${BASH_VERSINFO[0]}"')" = 3 ]; then
  for f in "$TESTS_DIR"/../*.sh "$TESTS_DIR"/../lib/*.sh "$TESTS_DIR"/*.sh; do
    check "bash 3.2 parses ${f##*/}" '"$old_bash" -n "$f"'
  done
fi

echo "PASSED=${pass} FAILED=${fail}"
[ "$fail" -eq 0 ]
