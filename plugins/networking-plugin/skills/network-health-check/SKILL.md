---
name: network-health-check
description: "Local network health and safety check in one run: latency, Wi-Fi, DNS, gateway exposure, anomalies. Use when the network is slow, flaky or suspect."
args: "[--tier=quick|standard|deep] [--only=<dim,...>] [--format=kv|json] [--baseline=compare|accept|off] [--peer=<host>] [--sweep] [--no-external] [--privileged] [--plan]"
argument-hint: "[--tier=quick|standard|deep] [--only=dns,latency] [--format=json] [--no-external]"
allowed-tools: Bash(bash ${CLAUDE_SKILL_DIR}/scripts/run.sh *), Bash(uname -s), Read
created: 2026-12-17
modified: 2026-12-24
reviewed: 2026-12-23
---

# /network-health-check

One entrypoint for "is my local network healthy and safe?" on macOS and Linux. A bundled script measures eight dimensions — preconditions, throughput, latency, loss and Wi-Fi, DNS, addressing, security exposure, anomalies against a per-network baseline — and grades each check OK / WARN / ERROR against a cited threshold. The skill reads and recommends; it changes no setting and never runs `sudo`.

## When to Use This Skill

| Use this skill when... | Use a sibling instead when... |
|------------------------|-------------------------------|
| "Is the network OK?", slow/flaky Wi-Fi, a security posture check of the LAN | One known DNS record or resolver question: `networking-plugin:dns-tools` |
| An agent needs a machine-readable verdict (`--format=json`) before blaming the network | Per-hop path analysis of one destination: `networking-plugin:network-diagnostics` |
| Checking for a changed gateway MAC, rogue IPv6 router, DNS hijacking, new devices | Port/service scanning of chosen hosts: `networking-plugin:network-discovery` |
| Measuring bufferbloat or WAN/LAN throughput with graded thresholds | Which process uses the bandwidth: `networking-plugin:network-monitoring` |

## Context

- Platform: !`uname -s`

## Parameters

Parse these from `$ARGUMENTS` and pass them through to the script unchanged:

| Flag | Meaning |
|------|---------|
| `--tier=quick\|standard\|deep` | `quick` (default, ~25 s): passive state, idle latency, DNS, Wi-Fi, host posture. `standard` (~90 s): adds a load test (networkQuality on macOS), the path, and a polite TCP connect scan of the default gateway only. `deep`: adds the DNS-rebinding test |
| `--only=<dim,...>` | Subset of `pre,perf,latency,quality,dns,addressing,security,anomalies` |
| `--format=kv\|json` | `json` writes `result.json` and prints `RESULT_JSON=<path>`; use it when an agent consumes the result |
| `--baseline=compare\|accept\|off` | `accept` after a legitimate change (new router, new ISP DNS) |
| `--peer=<host>` | LAN throughput to a host running `iperf3 -s` |
| `--sweep` | Subnet host sweep plus an insecure-service check of each device. Only on a network the user administers; ask before adding it |
| `--no-external` | No third-party egress at all |
| `--privileged` | Print the root-only checks as commands for the user to run; the skill still never runs `sudo` |
| `--plan` | Print tools, estimated seconds and every host the run would contact, then stop |

No arguments means `--tier=quick --format=kv --baseline=compare`.

## Execution

Run this network health check now.

### Step 1: Run the script

Run the bundled script exactly as spelled here, appending the flags parsed from `$ARGUMENTS`, path unquoted (the `allowed-tools` rule pre-approves only this spelling):

```bash
bash ${CLAUDE_SKILL_DIR}/scripts/run.sh --tier=quick
```

The first section, `NETWORK HEALTH PLAN`, lists `ESTIMATED_SECONDS=` and `EGRESS_HOSTS=`. For `standard` or `deep`, use the Bash tool's timeout to cover the estimate. Exit 0 means OK/WARN, 1 means at least one ERROR, 2 a usage error.

### Step 2: Read the rollup

From the `NETWORK HEALTH ROLLUP` section read `STATUS=`, `REASON=` and the `DIM_<DIMENSION>=` lines. In kv mode each dimension's section carries `<CHECK>=<status>`, `<CHECK>_VALUE=` and, for WARN/ERROR, `<CHECK>_HINT=`; its `ISSUES:` rows name the check (`TYPE=`) and say why. Rows with `TYPE=skipped` and `SEVERITY=INFO` are context, not faults. In json mode, Read the file at `RESULT_JSON=` and use each check's `status`, `value`, `threshold`, `threshold_source`, `valid` and `remediation`.

A check with `valid=false` (VPN on the default route, or a busy link) was measured but not graded; say so rather than reporting the number as a fault.

### Step 3: Route each WARN or ERROR dimension

For each dimension that is not OK, give the finding, the remediation from its `_HINT` / `remediation`, and the sibling skill for the deep dive:

| Dimension | Deep-dive sibling |
|-----------|-------------------|
| `dns` | `networking-plugin:dns-tools` |
| `latency`, `perf` | `networking-plugin:network-diagnostics` (path, per-hop loss) |
| `quality` | `networking-plugin:interface-state` (link, counters); Wi-Fi findings are placement/channel changes on the AP |
| `addressing` | `networking-plugin:interface-state` (routes, neighbour cache) |
| `security` | `networking-plugin:network-discovery` (services), `networking-plugin:layer2-discovery` (who owns a MAC) |
| `anomalies` | `networking-plugin:layer2-discovery` (gateway MAC, new devices), `networking-plugin:network-monitoring` (unexpected traffic) |

Remediations are recommendations for the user to apply on their router, AP or host. Apply none of them.

### Step 4: Report

Print a table of dimensions with status and the one-line reason, then the WARN/ERROR findings with their remediation and sibling. Report a first-run baseline (`anom.baseline_drift` value `written`) as information, and an `anom.gateway_mac` WARN with its three explanations (new router, another network with the same addressing, ARP spoofing). An `anom.baseline_drift` ERROR naming `DHCP_SERVER` means another DHCP server answered: a rogue one, a failover partner, or one the user moved. An `anom.arp_conflicts` ERROR on the gateway IP is the most urgent finding. When the result came from `--format=json`, give the `RESULT_JSON` path. Leave out MAC addresses and hostnames from anything the user may paste elsewhere.

## Safety Rules

- Default and `standard` tiers send unicast traffic only to this host, the default gateway and the hosts in `EGRESS_HOSTS`. The gateway scan is TCP connect, top 100 ports, `-T3`, no version probes; an IPS on the gateway may still notice it. `standard` also sends segment-wide discovery queries: one mDNS service browse, which every advertising device answers, and, when miniupnpc is installed, one SSDP discovery (`upnpc`), which every UPnP device answers. `LAN_TARGETS=` lists both.
- `--sweep` is the only port scan of other devices on the segment: use it only on a network the user administers. `--peer=<host>` contacts the named host only.
- The baseline (gateway MAC, resolvers, device inventory) is private. It lives under `${XDG_CACHE_HOME:-~/.cache}/network-health-check/` with mode 0600; never copy it into a repository or an issue.

For the check catalogue (id, signal, thresholds and their sources, tier, privilege, egress, macOS/Linux commands), the output contract, the JSON schema, the tool ladder and configuration variables, see [REFERENCE.md](REFERENCE.md).
