# network-health-check reference

Supporting material for [SKILL.md](SKILL.md): the check catalogue, the output
contract, the JSON schema, the baseline, the tool ladder, configuration
variables and what v1 deliberately leaves out.

## Check catalogue

Status mapping: the scripts emit `OK` / `WARN` / `ERROR` (PASS / WARN / FAIL in
the source thresholds). `INFO` rows are context; `SKIP` rows say why a check
did not run. A WARN/ERROR on a check whose preconditions failed (VPN holds the
default route, or the idle link carried more than `NHC_BG_INVALID_MBPS`) is
recorded as `INFO` with `valid=false`.

Egress: `via-resolver:<zone>` means the query goes to the configured resolver,
which contacts that zone's servers; `--no-external` skips those checks too.
"Heuristic" in the source column marks a threshold with no standard behind it.

### pre — preconditions

| id | Signal | Thresholds (source) | Tier | Privilege | Egress | macOS / Linux |
|----|--------|---------------------|------|-----------|--------|---------------|
| `pre.link_type` | Default-route interface, medium, VPN on the default route | No default route = ERROR; VPN holds it = WARN and perf/latency `valid=false` (methodology) | quick | none | — | route -n get default, networksetup -listallhardwareports / ip route show default, /sys/class/net/IFACE/wireless |
| `pre.background_load` | Interface byte counters 1 s apart | <1 Mbit/s OK; ≥1 WARN; ≥`NHC_BG_INVALID_MBPS` (10) invalidates load tests (heuristic; RFC 9097 §8 assumes a quiescent path) | quick | none | — | netstat -ibn -I IFACE / /sys/class/net/IFACE/statistics |
| `pre.interface_errors` | Cumulative error counters since boot | 0 OK; >0 WARN; >0.1 % of packets ERROR (IEEE 802.3 behaviour; heuristic rate) | quick | none | — | same counters |

### perf — throughput

| id | Signal | Thresholds (source) | Tier | Privilege | Egress | macOS / Linux |
|----|--------|---------------------|------|-----------|--------|---------------|
| `perf.dns_lookup_time` | Median of three cached lookups of example.com | <20 ms OK, <100 WARN (heuristic) | quick | none | via-resolver:example.com | dig @RESOLVER |
| `perf.wan_down_up` | Download/upload under a 25 s cap | With `NHC_PLAN_DOWN_MBPS`/`NHC_PLAN_UP_MBPS`: ≥80 % of plan OK, ≥50 % WARN (heuristic; FCC MBA / Ofcom practice). Without a plan: reported, and `anom.perf_drift` compares it with the rolling median | standard | none | mensura.cdn-apple.com | networkQuality -c -s -M 25 / SKIP (see [Deferred in v1](#deferred-in-v1)) |
| `perf.https_timing` | TCP connect, TLS handshake, TTFB to one HTTPS endpoint | TTFB <300 ms OK, <1000 WARN (heuristic) | standard | none | www.cloudflare.com | curl -w '%{time_connect} %{time_appconnect} %{time_starttransfer}'; oha -n 5 -c 1 adds a p50 when present |
| `perf.lan_throughput` | TCP throughput to `--peer` for 5 s | Wired ≥900 Mbit/s OK, ≥500 WARN; Wi-Fi ≥50 % of PHY rate OK, ≥25 % WARN (heuristic: TCP over 1 GbE tops out ~940; 802.11 yields 50–70 % of PHY). iperf3 below 3.22 = WARN | any, with `--peer` | none | the peer | iperf3 -c PEER -t 5 -f m |

### latency — latency and responsiveness

| id | Signal | Thresholds (source) | Tier | Privilege | Egress | macOS / Linux |
|----|--------|---------------------|------|-----------|--------|---------------|
| `lat.gateway_idle` | 10 echoes to the gateway | Wired median <1 ms OK, <5 WARN; Wi-Fi <5 OK, <20 WARN; p95 >30 WARN (heuristic) | quick | none | — | fping -C 10 -p 200 -q (stderr; - = lost) → ping |
| `lat.internet_idle` | 10 echoes each to 1.1.1.1 and 9.9.9.9, best median | <30 ms OK, <80 WARN (heuristic; ITU-T G.114 outer bound) | quick | none | 1.1.1.1, 9.9.9.9 | same |
| `lat.jitter` | Mean absolute delta of consecutive samples | <10 ms OK, <30 WARN (RFC 5481 IPDV; common VoIP guidance) | quick | none | 1.1.1.1, 9.9.9.9 | same |
| `lat.responsiveness_rpm` | Worse of download/upload responsiveness | ≥1000 RPM OK, ≥300 WARN, <300 ERROR (draft-ietf-ippm-responsiveness, an Internet-Draft; band edges from its version 09: below 300 poor, from 1000 good, from 6000 excellent) | standard | none | mensura.cdn-apple.com | networkQuality -c (shared run) |
| `lat.bufferbloat` | Added latency = 60000/RPM − base RTT | A+ <5 ms, A <30, B <60, C <200, D <400, F; A+/A OK, B/C WARN, D/F ERROR (heuristic: Waveform grade scale, cited through third-party docs; Waveform's own page refuses scripted reads) | standard | none | mensura.cdn-apple.com | derived |
| `lat.path_hops` | Path to 1.1.1.1, 12 hops max | Destination reached with no loss OK; loss persisting to the destination WARN; loss only at intermediate hops is ICMP rate limiting (standard traceroute interpretation) | standard | none | 1.1.1.1 | trip --unprivileged --mode json --report-cycles 5 (needs jq) → traceroute -n -q 1 -w 1 -m 12 |
| `lat.path_loss_privileged` | ICMP per-hop loss | Printed command only | deep + `--privileged` | root (human) | 1.1.1.1 | sudo trip --mode pretty --report-cycles 10 1.1.1.1 |

### quality — loss and Wi-Fi

| id | Signal | Thresholds (source) | Tier | Privilege | Egress | macOS / Linux |
|----|--------|---------------------|------|-----------|--------|---------------|
| `q.loss` | 20 echoes at 100 ms to the gateway and 1.1.1.1 | <0.1 % OK, <1 % WARN, else ERROR; any gateway loss on wired = ERROR (Cisco VoWLAN <1 %; ITU-T Y.1541 class 0, unverified) | quick | none | 1.1.1.1 | fping → ping |
| `wifi.signal` | RSSI, noise, SNR | RSSI ≥−67 dBm OK, ≥−75 WARN; SNR ≥25 dB OK, ≥15 WARN; noise >−92 dBm WARN (Cisco VoWLAN site survey) | quick | none | — | system_profiler SPAirPortDataType -json (~5 s; jq) / iw dev IFACE link, /proc/net/wireless |
| `wifi.phy` | Band, width, PHY mode, Tx rate | Tx <24 Mbit/s ERROR; 40 MHz on 2.4 GHz or pre-802.11n WARN (Cisco RToWLAN; heuristic) | quick | none | — | same |
| `wifi.channel_congestion` | Other networks on our channel (cached scan) | ≤3 OK, else WARN; never ERROR because neighbour RSSI is unavailable on macOS, so the −82 dBm CCA filter cannot apply (heuristic) | quick | none | — | same / nmcli -t -f IN-USE,CHAN,SECURITY dev wifi list --rescan no |
| `wifi.awdl` | `awdl0` status (AirDrop/Continuity channel hopping causes 50–200 ms spikes) | Active = INFO with a hint (heuristic) | quick | none | — | ifconfig awdl0 / n.a. |
| `wifi.retries` | Tx retry ratio | <10 % OK, <20 % WARN (Cisco VoWLAN) | quick | Linux none; macOS root → SKIP | — | sudo wdutil info (printed with --privileged) / iw dev IFACE station dump |

### dns — DNS

Every configured resolver is tested, IPv4 and IPv6.

| id | Signal | Thresholds (source) | Tier | Privilege | Egress | macOS / Linux |
|----|--------|---------------------|------|-----------|--------|---------------|
| `dns.config` | Default resolvers (a VPN's Supplemental split-DNS resolver is skipped) | None = ERROR; v4 set differs from the DHCP offer = WARN; changes over time are graded by `anom.baseline_drift` (NSA home-network guidance, 2023) | quick | none | — | scutil --dns / resolvectl dns, /etc/resolv.conf |
| `dns.nxdomain_hijack` | Random `.com` label and an RFC 6761 `.invalid` name | NXDOMAIN OK; NOERROR with records ERROR (RFC 6761; RFC 8020) | quick | none | `via-resolver:<random>.com`, `<random>.invalid` | dig @RESOLVER |
| `dns.dnssec_validation` | Two independent broken-signature zones (Comcast's dnssec-failed.org, CZ.NIC's rhybar.cz) and a signed zone (isc.org) | Both SERVFAIL and AD set OK; both answered WARN; oracles disagree, or no resolver answered them, INFO `valid=false` (RFC 4033–4035) | quick | none | via-resolver:dnssec-failed.org, rhybar.cz, isc.org | dig +dnssec |
| `dns.interception` | `id.server CH TXT` from 1.1.1.1 and 9.9.9.9 | Distinct identities OK; identical ERROR (port 53 redirected); empty WARN (standard resolver-identity technique) | quick | none | 1.1.1.1, 9.9.9.9 | dig @1.1.1.1 id.server CH TXT |
| `dns.encrypted_availability` | DoT 1.1.1.1:853 and DoH cloudflare-dns.com | Both OK; one of DoT or DoH blocked WARN; both blocked ERROR; with no DoH client (no doggo, no curl) only DoT is graded (RFC 7858; RFC 8484) | quick | none | 1.1.1.1, cloudflare-dns.com | doggo @tls://, doggo @https:// → TCP connect + curl |
| `dns.rebinding_protection` | A public name resolving to 10.0.0.1 | Withheld (NXDOMAIN, or NOERROR with no A record) OK; returned WARN; no answer SKIP; any other reply INFO `valid=false` (dnsmasq/Unbound guidance; no RFC) | deep | none | nip.io | dig @RESOLVER 10.0.0.1.nip.io |

### addressing — DHCP, routes, IPv6, MTU, time

| id | Signal | Thresholds (source) | Tier | Privilege | Egress | macOS / Linux |
|----|--------|---------------------|------|-----------|--------|---------------|
| `addr.lease_sanity` | Lease time, router, mask, offered DNS | Router off-subnet ERROR; lease <10 min, mask mismatch, off-LAN DNS WARN (RFC 2131/2132) | quick | none | — | ipconfig getpacket IFACE / nmcli -t -f DHCP4 device show IFACE |
| `addr.routing_sanity` | Default routes on physical interfaces | >1 WARN (heuristic) | quick | none | — | netstat -rn -f inet / ip route show default |
| `addr.ipv6_ra` | Routers advertising on the active interface (utun system tunnels excluded) | >1 ERROR (RFC 6104 rogue RA; RFC 6105 RA-Guard) | quick | none | — | ndp -rn / ip -6 route show default |
| `addr.ipv6_health` | Global v6 address, reachability, EUI-64 | No reachability or EUI-64 WARN; absent INFO (RFC 8305; RFC 8981; RFC 7217) | quick | none | 2606:4700:4700::1111 | ifconfig, ping6 / ip addr, ping -6 |
| `addr.path_mtu` | Largest DF echo to 1.1.1.1 | 1500, 1492 or 1480 OK; else WARN; nothing through WARN (RFC 8201; RFC 2923; RFC 4821) | quick | none | 1.1.1.1 | ping -D -s / ping -M do -s |
| `addr.ntp` | Clock offset (query only) | <0.1 s OK, <1 s WARN, else ERROR (RFC 5905; Kerberos 5 min skew) | quick | none | macOS time.apple.com | sntp -t 2 time.apple.com / chronyc tracking → timedatectl |
| `addr.captive_portal` | OS vendor probe URL | Expected body/204 OK; altered WARN (RFC 8910; RFC 8908) | quick | none | captive.apple.com / cp.cloudflare.com | curl |
| `addr.nat_topology` | Private or 100.64/10 hops past the gateway | Private hop WARN (double NAT); 100.64/10 INFO (CGNAT, RFC 6598) | standard | none | 1.1.1.1 | from the lat.path_hops run |
| `addr.dhcp_servers` | Rogue DHCP server | Printed command only | any + `--privileged` | root (human) | — | sudo nmap --script broadcast-dhcp-discover -e IFACE |

### security — exposure

| id | Signal | Thresholds (source) | Tier | Privilege | Egress | macOS / Linux |
|----|--------|---------------------|------|-----------|--------|---------------|
| `sec.wifi_security` | Security mode of the joined network (Apple misspells the WPA3 value `pairport_security_mode_wpa3_transition`; matched on the suffix) | WPA3 / WPA2-WPA3 OK; WPA2 WARN; WEP, WPA/TKIP, open ERROR (NSA 2023; CISA) | quick | none | — | system_profiler / nmcli |
| `sec.host_firewall` | Host firewall | Off WARN (heuristic; CIS benchmark) | quick | none | — | socketfilterfw --getglobalstate --getstealthmode / systemctl is-active ufw firewalld nftables |
| `sec.local_host_listeners` | TCP listeners not on loopback, minus `NHC_LISTENER_ALLOW` | Any WARN (heuristic) | quick | none | — | netstat -anv -p tcp / ss -Hltnp |
| `sec.wpad_proxy` | Proxy auto-discovery and a `wpad` record | On + record ERROR; on WARN; under `--no-external` the `wpad` lookup is skipped and on is WARN (US-CERT TA16-144A) | quick (macOS) | none | via-resolver:wpad | scutil --proxy, dig wpad +search |
| `sec.gateway_services_lan` | Open TCP ports on the gateway only | 21/23/161/7547 ERROR; 22/1900/5000/8080 WARN (NSA 2023; OWASP IoT 2018 I2) | standard | none | — | nmap -sT --top-ports 100 -T3 -Pn -oG - → TCP connect to 12 ports |
| `sec.gateway_http_redirect` | HTTP on :80 redirects to HTTPS | No redirect WARN (NSA 2023) | standard | none | — | curl -sI http://GATEWAY/ |
| `sec.gateway_tls` | TLS on :443 | TLS <1.2 accepted or expired WARN; self-signed noted (RFC 8996) | standard | none | — | tlsx -tv -ve -ex -ss -j → openssl s_client |
| `sec.upnp_igd` | UPnP IGD status and mappings (read-only queries; upnpc finds the IGD with one SSDP M-SEARCH to the segment, `LAN_TARGETS` `ssdp-discovery`) | Enabled WARN (CISA; NSA 2023; OWASP IoT I9) | standard | none | — | upnpc -s, upnpc -l when installed, else SKIP |
| `sec.name_service_leakage` | mDNS service types advertised on the segment | INFO inventory (MITRE ATT&CK T1557.001 for the LLMNR/NBNS half, which needs capture) | standard | none | — | dns-sd -B _services._dns-sd._udp (4 s bound) / avahi-browse -apt --terminate |
| `sec.device_insecure_services` | Hosts found by a subnet sweep, then 21,23,445,554,1883,2375,3389,5555,5900 | Telnet, Docker 2375, ADB 5555 ERROR; others WARN (OWASP IoT 2018 I2, I5). 9100 is never probed | `--sweep` (subnet ≤ /22) | none | — | nmap -sn, then nmap -sT -T3 --open -p … |

### anomalies — baseline and inventory

| id | Signal | Thresholds (source) | Tier | Privilege | Egress | macOS / Linux |
|----|--------|---------------------|------|-----------|--------|---------------|
| `anom.arp_conflicts` | Neighbour cache read before any probe, minus broadcast, 01:00:5e / 33:33 multicast and 169.254/16 rows | IP with >1 MAC, or the gateway IP sharing a MAC ERROR; a MAC answering for several IPs WARN (RFC 5227; RFC 826) | quick | none | — | arp -an / ip neigh show |
| `anom.inventory` | Device count, randomized (LAA) MACs, IoT vendors via nmap's OUI file | INFO (NIST SP 800-53 CM-8 at home scale) | quick | none | — | same; after --sweep the refreshed cache |
| `anom.tls_interception` | Certificate chain to www.cloudflare.com | Validation failure ERROR; issuer not a known public CA WARN (heuristic; Durumeric et al., NDSS 2017) | quick | none | www.cloudflare.com | curl, tlsx → openssl s_client |
| `anom.gateway_mac` | Gateway MAC against the baseline | Differs from a known network with the same subnet (and DHCP server) WARN until `--baseline=accept`: a new router, another network with the same addressing, or ARP spoofing. One IP claimed by two MACs is the ERROR, in `anom.arp_conflicts` (RFC 826; arpwatch technique) | quick | none | — | from state |
| `anom.baseline_drift` | Resolvers, DHCP server, RA routers, gateway open ports, inventory | Security fact changed ERROR; new device WARN (reported once, then remembered); first run INFO | quick | none | — | baseline file |
| `anom.perf_drift` | Download against the rolling median of the last 10 valid runs (≥5 needed; a `valid=false` run adds no row) | <70 % of the median WARN (heuristic) | standard | none | — | perf.history |
| `anom.connections` | Per-process connections | Printed command only | deep + `--privileged` | root (human) | — | sudo rustnet --headless --duration 10 --output json |

## Output contract

Every section follows `.claude/rules/structured-script-output.md`:

```
=== NETWORK HEALTH DNS ===
DIMENSION=dns
PLATFORM=macos
TIER=quick
DNS_NXDOMAIN_HIJACK=OK
DNS_NXDOMAIN_HIJACK_VALUE=NXDOMAIN
DNS_DNSSEC_VALIDATION=WARN
DNS_DNSSEC_VALIDATION_VALUE=no
DNS_DNSSEC_VALIDATION_HINT=enable DNSSEC validation on the router's resolver
CHECK_COUNT=5
STATUS=WARN
REASON=dns.dnssec_validation: resolver(s) not validating DNSSEC: 192.0.2.1
ISSUE_COUNT=1
ISSUES:
  - SEVERITY=WARN TYPE=dns.dnssec_validation MSG=resolver(s) not validating DNSSEC: 192.0.2.1
=== END NETWORK HEALTH DNS ===
```

- `STATUS` is only `OK`, `WARN` or `ERROR`. Skipped and informational checks
  are `ISSUES:` rows (`SEVERITY=INFO TYPE=skipped CHECK=<id> MSG=<why>`) and
  never raise the status.
- `run.sh` prints `NETWORK HEALTH PLAN` first (`ESTIMATED_SECONDS`,
  `EGRESS_HOSTS`, `LAN_TARGETS`, `TOOL_<CAP>=` and `TOOL_<CAP>_VERSION=`), one
  section per dimension in kv mode, and `NETWORK HEALTH ROLLUP` last
  (`DIM_<DIM>=`, `RESULT_JSON=` in json mode, one ISSUES row per non-OK
  dimension).
- Exit: 0 when every dimension is OK/WARN, 1 on any ERROR, 2 on a usage error.

## result.json (schema_version 1)

Written only with `--format=json`, to
`${XDG_CACHE_HOME:-~/.cache}/network-health-check/<network-id>/<UTC-timestamp>/result.json`,
directories 0700 and file 0600.

| Field | Type | Meaning |
|-------|------|---------|
| `schema_version` | int | `1` |
| `generated_at`, `platform`, `tier`, `network_id` | string | Run context; `network_id` is null with no gateway MAC |
| `options` | object | `only`, `baseline`, `peer`, `sweep`, `no_external`, `privileged` |
| `status` | string | Worst dimension status |
| `dimensions` | object | Dimension → `OK` / `WARN` / `ERROR` |
| `checks[]` | array | One object per check |
| `checks[].id`, `.dimension`, `.status` | string | Catalogue id; status is `OK`, `WARN`, `ERROR`, `INFO` or `SKIP` |
| `checks[].value`, `.unit` | number / string | Measured value (number when numeric) and unit |
| `checks[].threshold`, `.threshold_source` | string | The band applied and where it comes from |
| `checks[].tool` | string | Binary that produced the value |
| `checks[].egress` | string[] | Hosts contacted for this check |
| `checks[].valid` | bool | False when preconditions invalidate the measurement |
| `checks[].duration_ms` | int | Wall time of the probe, 0 for derived checks |
| `checks[].message`, `.remediation` | string | Finding and suggested fix |

## Passive state and ordering

`run.sh` collects passive state once, before any probe: default route, medium,
addresses, the neighbour cache, RA routers, the DHCP lease and resolvers. A
sweep or even an echo series adds entries to the ARP cache, so a gateway-MAC or
conflict check that read it afterwards would compare against state the run
created. The one exception is a single echo to the gateway when it is missing
from the cache, recorded as `GATEWAY_MAC_SOURCE=ping`. Dimensions then run in
the order pre, addressing, dns, quality, latency, security, perf, anomalies, so
the load test never overlaps the idle-latency series.

## Baseline

- Key: `network_id` = first 16 hex of SHA-256 over
  `gateway MAC | DHCP server id | subnet`. macOS redacts SSID/BSSID without
  Location Services and randomizes the host's MAC, so neither can identify the
  network.
- A changed gateway MAC produces a new `network_id`. When a baseline exists
  for the same subnet with another gateway MAC, the run reports
  `anom.gateway_mac` WARN and writes no new baseline until
  `--baseline=accept`. Consumer routers share addressing (192.168.1.0/24 with
  the DHCP server on .1), so the run cannot tell a new router or a different
  network from ARP spoofing of the gateway; the WARN names all three. The DHCP server id rules a baseline out only when both
  runs know it and it differs: it is empty on a static address and on Linux
  without nmcli (systemd-networkd, dhclient).
- A changed DHCP server id also produces a new `network_id`. When a baseline
  exists with the same gateway MAC and subnet but another known DHCP server,
  the run reports `anom.baseline_drift` ERROR and holds the baseline until
  `--baseline=accept`. Another subnet behind the same gateway MAC (guest Wi-Fi,
  a VLAN) is a separate network and starts its own baseline. A failover pair
  raises the ERROR once per server, until each is accepted.
- Limits: a rogue router that changes both the gateway MAC and the DHCP server
  looks the same as another site with your addressing, so it is a first run; the
  message says a known network uses that subnet. An accepted server stays trusted
  after you retire it. A baseline written before the DHCP check existed may
  already contain a rogue server: if in doubt, delete the cache directory.
- First run on a network: baseline written, `INFO`. Exception: when a stored
  baseline has the same subnet (and DHCP server, when known) but a different
  gateway MAC, the run reports `anom.gateway_mac` `WARN` and holds the
  baseline until `--baseline=accept`. Later runs: exact-match
  diff of the security facts; new devices are reported once and then added
  (arpwatch new-station semantics); randomized MACs are excluded from the
  inventory.
- Files: `baseline.env` (0600) and `perf.history` (last 10 download/upload
  pairs) in the network's directory; neither is written while the baseline is
  held. Test fixtures use documentation
  addresses (192.0.2.0/24, 198.51.100.0/24, 2001:db8::/32) and RFC 7042 or
  locally administered MACs only.

## Tool ladder

`lib/tools.sh` resolves one binary per capability; a missing capability becomes
a SKIP row with an install hint (mise → aqua → brew order). Nothing is
installed by the skill.

| Capability | Ladder |
|------------|--------|
| latency | fping → ping |
| dns | dig |
| dot | doggo → TCP connect + curl (DoH) |
| rpm (throughput, responsiveness) | networkQuality (macOS) → mach / cloudflare-speed-cli (detected, not parsed in v1) |
| path | trip --unprivileged (macOS, needs jq) → traceroute |
| tls | tlsx → openssl |
| http | oha (with jq) → curl |
| scan | nmap → bash /dev/tcp connect |
| lan | iperf3 (floor 3.22) |
| mdns | dns-sd (macOS) → avahi-browse (Linux) |
| json parsing | jq (macOS ships /usr/bin/jq); result.json itself is written in pure bash |

`dns-sd -B` never exits and macOS has no `timeout`, so long-running probes go
through `run_bounded` (copied from macos-performance-benchmark's
`lib/common.sh`, with the killer's output detached so a `$(…)` capture returns
when the command does).

## Configuration variables

| Variable | Default | Effect |
|----------|---------|--------|
| `NHC_PLAN_DOWN_MBPS`, `NHC_PLAN_UP_MBPS` | unset | Grade `perf.wan_down_up` against the advertised plan |
| `NHC_LISTENER_ALLOW` | unset | Comma list of ports accepted by `sec.local_host_listeners` |
| `NHC_BG_INVALID_MBPS` | 10 | Idle-link load that marks perf/latency `valid=false` |
| `NHC_OUI_DB` | nmap's `nmap-mac-prefixes` | OUI file for vendor lookup |
| `XDG_CACHE_HOME` | `~/.cache` | Root of baselines and `result.json` |

## Platforms

v1 covers macOS and Linux; each `check-<dimension>.sh` dispatches per OS.
Any other platform gets one INFO row per dimension saying so and exits 0.

## Deferred in v1

| Item | Why | Where to go instead |
|------|-----|---------------------|
| Linux throughput/RPM through `mach --disable-aim-scores` or `cloudflare-speed-cli` | Output formats not verified on a host with either tool; the tool is detected and reported as SKIP | Run the tool by hand |
| `sec.natpmp_pcp`, built-in SSDP probe | Need a UDP client; bash has none | `upnpc -s` |
| `dns.ipv6_and_consistency`, `addr.ipv6_inbound_exposure`, `sec.wan_exposure`, Shodan/InternetDB | External probes; InternetDB sends the public IP to a third party | Manual |
| Packet-capture checks (rogue DHCP/RA capture, broadcast rate, LLMNR/NBNS) | BPF is root-only | `--privileged` prints the commands |
| VPN DNS and IPv6 leak probes | v1 only marks perf/latency `valid=false` and drops the VPN's Supplemental resolver when a VPN holds the default route; a leak test needs a resolver-identity service (an extra third party) and a v6 path check | dns-tools, by hand |
| `--watch` sampling over time | Out of scope for one-shot runs | Schedule repeated `--format=json` runs; each writes its own `result.json` |

Never run, at any tier: default-credential checks, ARP spoofing, UPnP/NAT-PMP
writes, Wi-Fi attacks, exploit or `vuln` NSE scripts, configuration changes,
sustained load over 60 s.
