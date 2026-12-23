---
created: 2026-01-01
modified: 2026-12-23
reviewed: 2026-12-23
name: layer2-discovery
description: Layer 2 device discovery and topology mapping. Use when finding switch port assignments, enumerating hosts via ARP, or identifying unknown devices by MAC vendor.
user-invocable: false
allowed-tools: Bash(arp *), Bash(arp-scan *), Bash(arping *), Bash(lldpcli *), Bash(ip *), Bash(bridge *), Bash(ethtool *), Read, Write, Edit, Grep, Glob
---

# Layer 2 Network Discovery

## When to Use This Skill

| Scenario | Use this skill | Alternative |
|----------|---------------|-------------|
| Find which switch port a server is connected to | Yes | |
| Enumerate hosts on the local segment via ARP | Yes | |
| Identify unknown devices by MAC vendor | Yes | |
| Map physical network topology (LLDP/CDP) | Yes | |
| Check if a host is alive when ICMP is blocked | Yes (arping) | |
| Detect duplicate IP addresses | Yes (iputils `arping -D`) | |
| Scan for open TCP/UDP ports on remote hosts | | network-discovery (RustScan, nmap) |
| Trace the network path to a remote host | | network-diagnostics (trippy) |
| Look up DNS records for a domain | | dns-tools (doggo, dig) |
| Load test an HTTP endpoint | | http-load-testing (oha) |
| Monitor per-process bandwidth usage | | network-monitoring (bandwhich) |
| Inspect or configure the host's own IPs, links, or routes | | interface-state (ip) |

Expert knowledge for Layer 2 network topology discovery and neighbor detection, operating below the IP layer for direct link-level visibility.

## Core Expertise

### Layer 2 vs Layer 3 Discovery

| Layer | Protocol | Information | Use Case |
|-------|----------|-------------|----------|
| L2 | LLDP/CDP | Switch ports, VLANs, neighbors | Topology mapping |
| L2 | ARP | MAC-to-IP mappings | Local host discovery |
| L3 | ICMP/TCP | IP reachability, ports | Remote host scanning |

**Why L2 matters:**
- Operates without IP routing - works on isolated networks
- Reveals physical topology (which port connects where)
- Identifies network equipment (switches, routers, phones)
- No firewall interference - L2 frames aren't filtered like IP packets

## LLDP/CDP Topology Discovery

### lldpd Overview

`lldpd` is an IEEE 802.1AB (LLDP) implementation that also supports:
- **CDP** - Cisco Discovery Protocol
- **EDP** - Extreme Discovery Protocol
- **FDP** - Foundry Discovery Protocol
- **SONMP** - SynOptics Network Management Protocol

**Architecture:**
- `lldpd` - Daemon that sends/receives LLDP frames
- `lldpcli` - CLI to query daemon and configure settings

### Installation

```bash
# Debian/Ubuntu
sudo apt install lldpd

# macOS (for development/testing)
brew install lldpd

# Start daemon
sudo systemctl enable --now lldpd
```

### Essential lldpcli Commands

```bash
# Show discovered neighbors (most common)
lldpcli show neighbors

# Detailed neighbor info with all TLVs
lldpcli show neighbors details

# Show local chassis information
lldpcli show chassis

# Show interface statistics
lldpcli show statistics

# Show all interfaces lldpd is monitoring
lldpcli show interfaces

# Show running configuration
lldpcli show configuration
```

### Neighbor Output Interpretation

```
-------------------------------------------------------------------------------
LLDP neighbors:
-------------------------------------------------------------------------------
Interface:    eth0, via: LLDP, RID: 1, Time: 0 day, 00:05:32
  Chassis:
    ChassisID:    mac 00:1a:2b:3c:4d:5e
    SysName:      switch-core-01
    SysDescr:     Cisco IOS Software, C3750 Software
    MgmtIP:       10.0.0.1
    Capability:   Bridge, on
    Capability:   Router, off
  Port:
    PortID:       ifname GigabitEthernet0/1
    PortDescr:    Server Room Rack A
    TTL:          120
  VLAN:        100, pvid: yes
```

**Key fields:**
- **ChassisID** - Unique switch identifier (usually MAC)
- **SysName** - Switch hostname
- **PortID/PortDescr** - Which port you're connected to
- **VLAN** - VLAN assignment on that port

### Configuration

```bash
# Advertise the interface name as the port ID
lldpcli configure lldp portidsubtype ifname

# Set system description
lldpcli configure system description "Application Server"

# Set interface description
lldpcli configure ports eth0 lldp portdescription "Primary uplink"

# Disable LLDP on specific interface
lldpcli configure ports eth1 lldp status disabled
```

Configuration file: `/etc/lldpd.conf` or `/etc/lldpd.d/*.conf`

```
# /etc/lldpd.conf
configure system description "Production Web Server"
configure lldp portidsubtype ifname
```

CDP is off by default and has no `lldpcli` setting: it is enabled by starting the daemon with `lldpd -c` (on Debian/Ubuntu, `DAEMON_ARGS="-c"` in `/etc/default/lldpd`).

## ARP Scanning for Host Discovery

### arp-scan-rs

Fast, Rust-based ARP scanner ([kongbytes/arp-scan-rs](https://github.com/kongbytes/arp-scan-rs)) for local network host discovery. Its binary is named **`arp-scan`**, the same name the C tool [royhills/arp-scan](https://github.com/royhills/arp-scan) installs with a different interface; the two Homebrew formulae conflict. Run `arp-scan --version` to see which one is on `PATH`. The commands in this skill are for the Rust tool.

```bash
# Install (binary: arp-scan)
brew install arp-scan-rs
cargo install arp-scan

# List interfaces and exit (does not scan)
arp-scan -l

# Basic scan (default interface)
arp-scan

# Specify interface
arp-scan -i en0

# Scan specific subnet
arp-scan -i eth0 -n 192.168.1.0/24

# Fast profile (less accuracy, more speed)
arp-scan -p fast

# Stealth profile (slower, minimizes network impact)
arp-scan -p stealth

# JSON output for parsing (only responding hosts are listed)
arp-scan -o json
```

### Scan Profiles

| Profile | Use Case |
|---------|----------|
| `default` | General use (used when `-p` is omitted) |
| `fast` | Quick enumeration, may be less accurate |
| `stealth` | Slower scans that minimize network impact |
| `chaos` | Randomly selected scan values |

### Output Parsing

`-o json` prints `{packet_count, arp_count, duration_ms, results: [{ipv4, mac, hostname, vendor}]}`.

```bash
# Get IPs only
arp-scan -o json | jq -r '.results[].ipv4'

# Get MAC addresses
arp-scan -o json | jq -r '.results[] | "\(.ipv4) \(.mac)"'

# Count discovered hosts
arp-scan -o json | jq '.results | length'
```

### arping - Single Host Probe

`arping` sends ARP requests to a specific host - useful for:
- Checking if host is alive at L2 when ICMP is blocked
- Detecting IP conflicts
- Waking hosts from sleep states

Two different tools install this name. The flags in this block work in both; duplicate detection does not:

| Tool | Installed by | Is this address already in use? |
|------|--------------|---------------------------------|
| iputils arping | Debian/Ubuntu package `iputils-arping`; the default on most other distributions | `arping -D -I eth0 -c 2 -w 3 IP`: exit 1 = in use, 0 = free |
| Habets' arping | Debian/Ubuntu and Homebrew package `arping` | `arping -d -c 3 IP`: exit 1 = two MACs answered. Its `-D` only prints `!`/`.` per reply and exits 0 when the address **is** in use |

```bash
# Basic ARP ping
arping 192.168.1.1

# Specify source interface
arping -I eth0 192.168.1.1

# Count of requests
arping -c 3 192.168.1.1

# Timeout in seconds
arping -w 5 192.168.1.1
```

## Common Patterns

### Discover Network Topology

```bash
# 1. Find all hosts on local segment
arp-scan -o json > /tmp/hosts.json

# 2. Check LLDP neighbors for switch info
lldpcli show neighbors

# 3. Correlate: which switch port serves which host
lldpcli show neighbors | grep -A 10 "Interface:"
```

### Identify Unknown Devices

```bash
# Get MAC vendor info (needs the IEEE OUI CSV at /usr/share/arp-scan/ieee-oui.csv,
# or pass one with --oui-file)
arp-scan

# Sample output includes vendor:
# 192.168.1.50    00:11:32:xx:xx:xx    Synology Inc.
# 192.168.1.51    dc:a6:32:xx:xx:xx    Raspberry Pi
```

### Check Physical Port Assignment

```bash
# On the server, see which switch port you're connected to
lldpcli show neighbors | grep -E "(Interface|PortID|PortDescr)"
```

### Monitor for New Neighbors

```bash
# Watch for LLDP changes
watch -n 30 'lldpcli show neighbors'

# Log neighbor events
journalctl -u lldpd -f
```

### Scripted Topology Export

```bash
# json0 keeps one structure; plain json turns arrays into objects depending on
# how many neighbors there are, so a jq filter written for one breaks on another
lldpcli -f json0 show neighbors | jq '.lldp[].interface[]? | {
  local_if: .name,
  remote_chassis: .chassis[0].name[0].value,
  remote_port: .port[0].id[0].value
}'
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick host list | `arp-scan -o json \| jq -r '.results[].ipv4'` |
| Count hosts | `arp-scan -o json \| jq '.results \| length'` |
| Fast scan | `arp-scan -p fast -o json` |
| LLDP neighbors JSON | `lldpcli -f json0 show neighbors` |
| Switch port info | `lldpcli show neighbors \| grep -E "(PortID\|PortDescr)"` |
| Single host check | `arping -c 1 -w 1 192.168.1.1; echo $?` |

## Quick Reference

### arp-scan-rs Flags (binary `arp-scan`)

| Flag | Long | Description |
|------|------|-------------|
| `-l` | `--list` | List interfaces and exit |
| `-i` | `--interface` | Specify interface |
| `-n` | `--network` | IPv4 range to scan (CIDR) |
| `-p` | `--profile` | Scan profile (default/fast/stealth/chaos) |
| `-o` | `--output` | Output format (plain/json/yaml/csv) |
| | `--numeric` | Skip hostname resolution |
| | `--oui-file` | Custom IEEE OUI CSV for vendor lookup |

### lldpcli Commands

| Command | Description |
|---------|-------------|
| `show neighbors` | List discovered neighbors |
| `show neighbors details` | Full TLV information |
| `show chassis` | Local system info |
| `show statistics` | Frame counters |
| `show interfaces` | Monitored interfaces |
| `show configuration` | Running config |

### arping Flags

| Flag | Description |
|------|-------------|
| `-I` | Source interface |
| `-c` | Number of requests |
| `-w` | Timeout in seconds |
| `-D` | Duplicate address detection (iputils only) |
| `-q` | Quiet mode |

## Troubleshooting

### lldpd Not Receiving Neighbors

```bash
# Check daemon is running
systemctl status lldpd

# Verify interface is being monitored
lldpcli show interfaces

# Check for blocked frames (some switches filter LLDP)
tcpdump -i eth0 ether proto 0x88cc

# Ensure interface is up
ip link show eth0
```

### arp-scan Permission Denied

```bash
# ARP scanning requires raw socket access
sudo arp-scan

# Or grant capability
sudo setcap cap_net_raw+ep $(which arp-scan)
```

### No ARP Responses

```bash
# Verify you're on the same L2 segment
ip route get 192.168.1.1

# Check for ARP blocking (rare)
ip neigh show

# Try arping for single-host debugging
arping -c 3 192.168.1.1
```

## Requirements

```bash
# Debian/Ubuntu
sudo apt install lldpd iputils-arping

# macOS
brew install lldpd arping

# arp-scan-rs (binary: arp-scan; conflicts with royhills arp-scan)
brew install arp-scan-rs
cargo install arp-scan
```
