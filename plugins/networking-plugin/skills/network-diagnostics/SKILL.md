---
created: 2026-01-01
modified: 2026-12-23
reviewed: 2026-12-23
name: network-diagnostics
description: Network connectivity and latency diagnostics. Use when tracing routes, comparing ping latency across endpoints, or inspecting local socket/port usage.
user-invocable: false
allowed-tools: Bash(trip *), Bash(gping *), Bash(ss *), Bash(netstat *), Bash(lsof *), Bash(ping *), Bash(traceroute *), Bash(mtr *), Bash(ip *), Read, Grep, Glob, TodoWrite
---

# Network Diagnostics

## When to Use This Skill

| Scenario | Use this skill | Alternative |
|----------|---------------|-------------|
| Trace the route to a remote host | Yes (trippy) | |
| Diagnose packet loss or high latency on a path | Yes (trippy) | |
| Compare ping latency across multiple endpoints | Yes (gping) | |
| Find what process is listening on a port | Yes (ss) | |
| Count established connections to a service | Yes (ss) | |
| Inspect local socket states (TIME_WAIT, etc.) | Yes (ss) | |
| Scan all open ports on a remote host | | network-discovery (RustScan, nmap) |
| Look up DNS records or check propagation | | dns-tools (doggo, dig) |
| Enumerate hosts on the local L2 segment | | layer2-discovery (ARP/LLDP) |
| Inspect or configure the host's own IPs, links, or routes | | interface-state (ip) |
| Benchmark HTTP endpoint throughput | | http-load-testing (oha) |
| See real-time per-process bandwidth consumption | | network-monitoring (bandwhich) |

Expert knowledge for network connectivity troubleshooting using modern diagnostic tools that provide richer output than legacy alternatives.

## Core Expertise

### Tool Selection

| Use Case | Tool | Why |
|----------|------|-----|
| Path analysis with latency | trippy | Combines traceroute + ping with TUI |
| Multi-host latency comparison | gping | Visual graphs, parallel pings |
| Local socket inspection | ss | Modern netstat replacement |
| Quick single-hop latency | gping | Faster feedback than trippy |
| Network path + ASN info | trippy | Built-in ASN/geo lookups |

### Advantages Over Legacy Tools

| Modern | Legacy | Improvements |
|--------|--------|--------------|
| trippy | traceroute, mtr | TUI, jitter stats, ASN/geo, world map |
| gping | ping | Visual graphs, multi-host parallel |
| ss | netstat | Faster, more info, better filtering |

## Trippy - Modern Traceroute/MTR

Rust-based network path analyzer combining traceroute and ping with a rich TUI.

### Essential Commands

```bash
# Basic traceroute with TUI
trip example.com

# Choose the protocol (ICMP is the default)
trip --icmp example.com
trip --udp example.com
trip --tcp example.com
trip -p tcp example.com      # same as --tcp

# TCP/UDP to a specific target port
trip --tcp -P 443 example.com
trip --tcp -P 80 example.com

# Unprivileged mode (macOS only; every protocol)
trip -u --tcp -P 443 example.com

# Specify source interface
trip -I en0 example.com
trip -I eth0 example.com

# Enable ASN lookups in TUI
trip --tui-as-mode asn example.com
trip --tui-as-mode prefix example.com

# Geo-location in TUI (needs a MaxMind/IPinfo mmdb file via -G)
trip -G GeoLite2-City.mmdb --tui-geoip-mode short example.com
trip -G GeoLite2-City.mmdb --tui-geoip-mode long example.com
```

### Non-Interactive Output

`-m`/`--mode` selects the output mode; `-C`/`--report-cycles` sets how many
rounds a report mode runs before it prints.

```bash
# JSON output for parsing (per-hop loss_pct, avg, best, worst, stddev, jitter)
trip -m json -C 10 example.com

# Dot format (Graphviz); dot and flows need a UDP paris or dublin strategy, run as root
trip --udp -R paris -m dot -C 10 example.com

# CSV format
trip -m csv -C 10 example.com

# Markdown table
trip -m markdown -C 10 example.com

# Flows (path changes)
trip --udp -R paris -m flows -C 10 example.com

# Silent mode (no tracing output)
trip -m silent -C 10 example.com

# Pretty print (no TUI)
trip -m pretty -C 10 example.com
```

### Advanced Options

```bash
# Run 100 report cycles
trip -m pretty -C 100 example.com

# Set max TTL (hops)
trip -t 30 example.com

# Set IP packet size in bytes (long form only)
trip --packet-size 64 example.com

# First TTL to start from
trip -f 5 example.com

# Maximum in-flight ICMP echo requests
trip -U 16 example.com

# Grace period after target reached
trip -g 100ms example.com
```

## gping - Graphical Ping

Visual latency graphs with multi-host parallel ping support. gping draws a full-screen TUI and runs until `q`, `Esc` or Ctrl-C, so it is for a person at a terminal; an agent measuring latency runs `ping -c N` instead ([Agentic Optimizations](#agentic-optimizations)).

### Essential Commands

```bash
# Basic ping with graph
gping example.com

# Multiple hosts (parallel comparison)
gping google.com cloudflare.com amazon.com

# Force IPv4/IPv6
gping -4 example.com
gping -6 example.com

# Specify interface
gping -i en0 example.com

# Simple graphics (ASCII, for terminals without unicode)
gping -s example.com

# Seconds of history shown in the graph (default 30)
gping -b 100 example.com
```

### Command Execution Mode

```bash
# Ping a command's execution time instead of host
gping --cmd "curl -s https://api.example.com/health"
gping --cmd "dig example.com"
gping --cmd "http https://api.example.com/status"

# Compare multiple commands: --cmd is a switch, given once; every positional is a command
gping --cmd "curl -s localhost:3000" "curl -s localhost:8080"
```

### Customization

```bash
# Set ping interval (seconds; default 0.2 for hosts, 0.5 for --cmd)
gping -n 0.5 example.com

# TCP connect pings instead of ICMP
gping --tcp --tcp-port 443 example.com

# Clear the graph from the terminal on exit
gping --clear example.com
```

## ss - Socket Statistics

Modern replacement for netstat, faster and more informative.

### Essential Commands

```bash
# All TCP connections
ss -t

# All UDP sockets
ss -u

# Listening sockets only
ss -l

# Show process info (requires root for other users' processes)
ss -p

# Numeric output (no DNS resolution)
ss -n

# Combined: listening TCP with process info, numeric
ss -tlnp

# Combined: all TCP/UDP listening sockets with processes
ss -tulnp
```

### Filtering

```bash
# Filter by state
ss -t state established
ss -t state listening
ss -t state time-wait
ss -t state close-wait

# Filter by port
ss -t sport = :22
ss -t dport = :443
ss -t 'sport = :80 or dport = :80'

# Filter by address
ss -t src 192.168.1.0/24
ss -t dst 10.0.0.1

# Combined filters
ss -t 'sport = :443 and dst 10.0.0.0/8'
```

### Statistics and Summary

```bash
# Socket summary statistics
ss -s

# Extended info (uid, inode, cookie, timers)
ss -e

# Timer info (retransmits, keepalives)
ss -o

# Memory usage
ss -m

# TCP internals (congestion control, RTT, cwnd)
ss -i
```

### Common Investigations

```bash
# Find what's using a port
ss -tlnp | grep :8080
ss -tlnp 'sport = :8080'

# Count connections by state (-H drops the header line from the count)
ss -tH state established | wc -l

# Find connections to specific host
ss -tn dst 192.168.1.100

# Monitor established connections to a service
watch -n 1 'ss -tnH state established dport = :443 | wc -l'
```

## Common Patterns

### Connectivity Troubleshooting Workflow

```bash
# Step 1: Check if host responds
ping -c 5 target.example.com

# Step 2: Analyze network path (report mode; the bare `trip` TUI never exits)
trip -m pretty -C 10 target.example.com

# Step 3: Check local listening services
ss -tlnp

# Step 4: Verify outbound connectivity
ss -tn state established dst target.example.com
```

### Latency Comparison

```bash
# Compare multiple endpoints
gping primary.example.com secondary.example.com backup.example.com

# Compare DNS providers
gping 8.8.8.8 1.1.1.1 9.9.9.9

# Compare API endpoints
gping --cmd "curl -s api1.example.com" "curl -s api2.example.com"
```

### Port Availability Check

```bash
# What's listening on common ports
ss -tlnp 'sport = :80 or sport = :443 or sport = :8080 or sport = :3000'

# Find all listening ports in a range
ss -tlnp 'sport >= :8000 and sport <= :9000'
```

### Network Path Analysis

```bash
# Compare paths to different regions
for host in us-east.example.com eu-west.example.com ap-southeast.example.com; do
  trip -m pretty -C 10 "$host"
done

# Analyze with ASN information
trip --tui-as-mode asn cdn.example.com
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick latency check | `ping -c 5 HOST` |
| Path analysis (JSON) | `trip -u -m json -C 5 HOST` |
| Listening ports | `ss -tlnp` |
| Connection count | `ss -tnH state established \| wc -l` |
| Port in use | `ss -tlnp 'sport = :PORT'` |
| Latency summary only | `ping -c 10 -q HOST` |
| TCP path check | `trip -u --tcp -P 443 -m pretty -C 3 HOST` |
| Listening ports (macOS) | `lsof -nP -iTCP -sTCP:LISTEN` |

The `trip` rows use `-u` (unprivileged mode), which only macOS supports. Without it, trippy exits with "privileges are required" when not run as root. On Linux, drop `-u` and run as root or with `CAP_NET_RAW`.

## Quick Reference

### Trippy Flags

| Flag | Long | Description |
|------|------|-------------|
| `-m` | `--mode` | Output: tui, stream, pretty, markdown, csv, json, dot, flows, silent |
| `-p` | `--protocol` | Protocol: icmp (default), udp, tcp |
| | `--icmp` / `--udp` / `--tcp` | Protocol shorthands |
| `-P` | `--target-port` | Target port (tcp/udp, default 80) |
| `-u` | `--unprivileged` | Trace without root (macOS only) |
| `-I` | `--interface` | Source interface |
| `-C` | `--report-cycles` | Rounds to run in a report mode |
| `-c` | `--config-file` | Config file |
| `-t` | `--max-ttl` | Maximum TTL/hops |
| `-f` | `--first-ttl` | Starting TTL |
| | `--packet-size` | IP packet size in bytes |
| `-U` | `--max-inflight` | Maximum in-flight ICMP echo requests |
| `-R` | `--multipath-strategy` | UDP ECMP strategy: classic, paris, dublin (dot/flows need paris or dublin) |
| | `--tui-as-mode` | ASN display: asn, prefix, country-code, registry, allocated, name |
| `-G` | `--geoip-mmdb-file` | GeoIP database for `--tui-geoip-mode` |

### gping Flags

| Flag | Long | Description |
|------|------|-------------|
| `-4` | | Force IPv4 |
| `-6` | | Force IPv6 |
| `-i` | `--interface` | Source interface |
| `-s` | `--simple-graphics` | Dots instead of braille characters |
| `-b` | `--buffer` | Seconds of history in the graph (default 30) |
| `-n` | `--watch-interval` | Interval in seconds (default 0.2 for hosts, 0.5 for `--cmd`) |
| | `--cmd` | Treat every positional as a command and graph its run time (give once) |
| | `--tcp` / `--tcp-port` | TCP connect pings to a port (default 80) instead of ICMP |
| | `--clear` | Clear the graph from the terminal on exit |

### ss Flags

| Flag | Description |
|------|-------------|
| `-t` | TCP sockets |
| `-u` | UDP sockets |
| `-l` | Listening only |
| `-a` | All sockets |
| `-p` | Show process |
| `-n` | Numeric (no DNS) |
| `-e` | Extended info |
| `-o` | Timer info |
| `-m` | Memory usage |
| `-i` | Internal TCP info |
| `-s` | Summary statistics |

### ss State Filters

| State | Description |
|-------|-------------|
| `established` | Active connections |
| `listening` | Listening sockets |
| `time-wait` | Waiting for timeout |
| `close-wait` | Waiting for local close |
| `syn-sent` | Connection initiating |
| `syn-recv` | Connection received |

## Installation

```bash
# macOS
brew install trippy gping

# ss is part of iproute2 on Linux (usually pre-installed)
# On macOS, use netstat instead (ss not available)

# Cargo (cross-platform)
cargo install trippy
cargo install gping

# Verify installations
trip --version
gping --version
ss --version  # Linux only
```

## Platform Notes

- **trippy**: every protocol (ICMP, UDP, TCP) needs root or, on Linux, `CAP_NET_RAW`. On macOS, `-u`/`--unprivileged` traces without elevation; Linux has no unprivileged mode
- **gping**: Works without elevation on all platforms
- **ss**: Linux only. On macOS, list listening TCP sockets with their processes using `lsof -nP -iTCP -sTCP:LISTEN`, or all sockets with `netstat -an`

## Resources

- **Trippy**: https://trippy.cli.rs/ | https://github.com/fujiapple852/trippy
- **gping**: https://github.com/orf/gping
- **ss man page**: https://man7.org/linux/man-pages/man8/ss.8.html
