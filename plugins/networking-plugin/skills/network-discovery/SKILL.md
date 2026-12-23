---
name: network-discovery
description: Network host and port discovery with nmap. Use when scanning TCP ports, enumerating hosts on a subnet, or identifying running services and versions.
user-invocable: false
allowed-tools: Bash(rustscan *), Bash(nmap *), Bash(arp-scan *), Bash(jq *), Bash(ping *), Bash(arp *), Bash(ip *), Read, Grep, Glob, TodoWrite
created: 2026-01-01
modified: 2026-12-23
reviewed: 2026-12-23
---

# Network Discovery

## When to Use This Skill

| Scenario | Use this skill | Alternative |
|----------|---------------|-------------|
| Scan all 65,535 TCP ports on a target quickly | Yes (RustScan) | |
| Enumerate live hosts on a subnet | Yes (arp-scan-rs) | |
| Identify running services and versions on open ports | Yes (nmap -sV) | |
| Run NSE vulnerability or enumeration scripts | Yes (nmap --script) | |
| Detect OS fingerprint of a remote host | Yes (nmap -O) | |
| Discover which switch port a server is on (LLDP) | | layer2-discovery (lldpcli) |
| Trace the route or diagnose latency to a host | | network-diagnostics (trippy, gping) |
| Resolve DNS records for a domain | | dns-tools (doggo, dig) |
| Stress test an HTTP endpoint under load | | http-load-testing (oha) |
| Monitor which process is using bandwidth | | network-monitoring (bandwhich) |
| Inspect or configure the host's own IPs, links, or routes | | interface-state (ip) |

## Core Expertise

Network discovery follows a two-phase approach: **fast enumeration** followed by **deep analysis**.

### Why This Workflow

| Phase | Tool | Purpose | Time |
|-------|------|---------|------|
| Discovery | RustScan | Scan all 65,535 TCP ports | Seconds |
| Discovery | arp-scan-rs | Find hosts on local network | Sub-second |
| Analysis | nmap | Service detection, scripts | Minutes |

### RustScan Advantages

- Scans all ports in 3-8 seconds (vs nmap's minutes/hours)
- Automatically chains into nmap for service detection
- Handles ulimit and batch sizing for reliability
- Written in Rust for memory safety and speed

### arp-scan-rs Advantages

- Built-in scan profiles (default, fast, stealth, chaos)
- VLAN tagging support
- JSON, YAML and CSV output for parsing
- MAC vendor lookup from an IEEE OUI file

[kongbytes/arp-scan-rs](https://github.com/kongbytes/arp-scan-rs) installs a binary named **`arp-scan`**, from the Homebrew formula `arp-scan-rs` or the crates.io crate `arp-scan`. The C tool [royhills/arp-scan](https://github.com/royhills/arp-scan) installs the same name with a different interface, and the two Homebrew formulae conflict. Run `arp-scan --version` to see which one is on `PATH`; the commands in this skill are for the Rust tool.

## Essential Commands

### RustScan - Fast Port Discovery

The RustScan commands in this skill follow [bee-san/RustScan](https://github.com/bee-san/RustScan) 2.4.1.

```bash
# Scan single host (all 65k ports)
rustscan -a 192.168.1.100

# Scan with nmap service detection
rustscan -a 192.168.1.100 -- -sV

# Scan with nmap scripts (default safe scripts)
rustscan -a 192.168.1.100 -- -sV -sC

# Scan multiple hosts
rustscan -a 192.168.1.100,192.168.1.101

# Scan from file
rustscan -a hosts.txt

# Scan specific ports only
rustscan -a 192.168.1.100 -p 22,80,443

# Scan port range
rustscan -a 192.168.1.100 -r 1-1000

# Adjust for reliability (slower but more accurate)
rustscan -a 192.168.1.100 --ulimit 5000 --batch-size 2500

# Open ports only, no nmap stage
rustscan -a 192.168.1.100 --scripts none
```

### arp-scan-rs - Local Network Discovery

```bash
# List interfaces and exit (does not scan)
arp-scan -l

# Scan the default interface's network
arp-scan

# Scan specific interface
arp-scan -i en0

# Scan specific range
arp-scan -n 192.168.1.0/24

# Fast profile (less accurate, faster)
arp-scan --profile fast

# Stealth profile (slower, minimizes network impact)
arp-scan --profile stealth

# JSON output for parsing
arp-scan -o json

# With VLAN tagging
arp-scan --vlan 100

# Skip hostname resolution (resolution is on by default)
arp-scan --numeric
```

### nmap - Deep Service Analysis

Use nmap after RustScan identifies open ports:

```bash
# Service version detection
nmap -sV -p 22,80,443 192.168.1.100

# Service + default scripts
nmap -sV -sC -p 22,80,443 192.168.1.100

# OS fingerprinting (requires root)
sudo nmap -O -p 22,80,443 192.168.1.100

# Aggressive scan (version, scripts, OS, traceroute)
sudo nmap -A -p 22,80,443 192.168.1.100

# Vulnerability scripts (can run for many minutes; bound them)
nmap --script vuln --script-timeout 60s -p 80,443 192.168.1.100

# Specific service scripts (-sV so they also run on nonstandard ports)
nmap -sV --script "http-* and safe" -p 80,443 192.168.1.100

# UDP scan (slower, requires root)
sudo nmap -sU -p 53,161 192.168.1.100
```

## Common Patterns

### Full Network Reconnaissance

```bash
# 1. Discover live hosts
arp-scan -o json > hosts.json

# 2. Extract IPs and scan ports
jq -r '.results[].ipv4' hosts.json > hosts.txt
rustscan -a hosts.txt -- -sV -oN scan-results.txt

# 3. Deep dive on specific services
nmap -sV -sC --script vuln -p 22 -iL hosts.txt
```

### Quick Web Server Discovery

```bash
# Find hosts with web servers
rustscan -a 192.168.1.0/24 -p 80,443,8080,8443 -- -sV

# Enumerate web technologies
nmap --script http-headers,http-title -p 80,443 192.168.1.100
```

### Quiet/Stealth Scanning

```bash
# Slow ARP discovery
arp-scan --profile stealth

# RustScan with lower batch (less noisy)
rustscan -a 192.168.1.100 --batch-size 500 --ulimit 1000

# nmap timing template (T0=paranoid, T1=sneaky)
nmap -T1 -sV -p 22,80 192.168.1.100
```

### Service-Specific Deep Dives

Quote the expression: unquoted, zsh stops with `no matches found`. Keep `and safe`: the bare globs also select brute-force, denial-of-service and exploit scripts (`ssh-brute`, `http-slowloris`, `smb-flood`, `smb-psexec`).

```bash
# SSH enumeration
nmap --script "ssh-* and safe" -p 22 192.168.1.100

# SMB enumeration
nmap --script "smb-* and safe" -p 445 192.168.1.100

# DNS enumeration
nmap --script "dns-* and safe" -p 53 192.168.1.100
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick port check | `rustscan -a $IP -p $PORTS 2>/dev/null` |
| Host discovery | `arp-scan -o json 2>/dev/null` |
| Minimal output | `rustscan -a $IP --greppable` |
| JSON parsing | `arp-scan -o json \| jq -r '.results[].ipv4'` |
| Service IDs only | `nmap -sV -p $PORTS $IP -oG - \| grep open` |
| Suppress banners | `rustscan -a $IP --no-banner -- -sV` |
| Fast local scan | `arp-scan --profile fast -o json` |

## Quick Reference

### RustScan Flags

| Flag | Description |
|------|-------------|
| `-a` | Target address(es) or file |
| `-p` | Specific ports (comma-separated) |
| `-r` | Port range (e.g., 1-1000) |
| `-u, --ulimit` | Raise the open-file limit to N before scanning (no default; the OS limit applies) |
| `-b, --batch-size` | Ports per batch (default: 4500; lowered when the open-file limit is below it) |
| `-t, --timeout` | Timeout in ms (default: 1500) |
| `-g, --greppable` | Print open ports only, no nmap stage |
| `--scripts none` | Skip the nmap stage (`default` runs nmap on the open ports) |
| `--no-banner` | Hide the banner |
| `--` | Pass remaining args to nmap |

### arp-scan-rs Flags (binary `arp-scan`)

| Flag | Description |
|------|-------------|
| `-l`, `--list` | List interfaces and exit |
| `-i`, `--interface` | Interface to scan (default: first up interface with IPv4) |
| `-n`, `--network` | IPv4 range to scan (CIDR) |
| `-p`, `--profile` | Scan profile (default/fast/stealth/chaos) |
| `-o`, `--output` | Output format (plain/json/yaml/csv) |
| `-Q`, `--vlan` | VLAN ID for 802.1Q tagging |
| `--numeric` | Skip hostname resolution |
| `-t`, `--timeout` | Wait for ARP replies after sending (e.g. `5s`; default 2000ms, 800ms with `-p fast`) |

JSON output shape: `{packet_count, arp_count, duration_ms, results: [{ipv4, mac, hostname, vendor}]}`.

### nmap Common Flags

| Flag | Description |
|------|-------------|
| `-sV` | Service version detection |
| `-sC` | Default script scan |
| `-O` | OS detection (requires root) |
| `-A` | Aggressive (version + scripts + OS) |
| `-p` | Port specification |
| `-T<0-5>` | Timing template (0=slowest) |
| `-oN` | Normal output to file |
| `-oG` | Greppable output |
| `-oX` | XML output |
| `--script` | Run specific NSE scripts |
| `-iL` | Input from host list file |

### nmap Timing Templates

| Template | Name | Use Case |
|----------|------|----------|
| `-T0` | Paranoid | IDS evasion |
| `-T1` | Sneaky | IDS evasion |
| `-T2` | Polite | Less bandwidth |
| `-T3` | Normal | Default |
| `-T4` | Aggressive | Fast networks |
| `-T5` | Insane | Very fast networks |

## Error Handling

### RustScan Issues

**"Too many open files":**
```bash
# Lower the batch size below the open-file limit (ulimit -n), or raise the limit
rustscan -a $IP --batch-size 1000
rustscan -a $IP --ulimit 5000
```

**Slow scans:**
```bash
# Increase batch size (if system allows)
rustscan -a $IP --batch-size 8000 --ulimit 10000
```

### arp-scan-rs Issues

**"Permission denied":**
```bash
# ARP scanning requires raw socket access
sudo arp-scan
```

**No hosts found:**
```bash
# List interfaces, then scan the right one
arp-scan -l
arp-scan -i en0
```

### nmap Issues

**"requires root":**
```bash
# OS detection and some scans need root
sudo nmap -O -p 22 $IP
```

**Slow service detection:**
```bash
# Limit version intensity
nmap -sV --version-intensity 2 -p $PORTS $IP
```
