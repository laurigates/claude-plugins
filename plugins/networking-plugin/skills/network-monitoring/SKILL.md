---
created: 2026-01-01
modified: 2026-12-24
reviewed: 2026-12-23
name: network-monitoring
description: Real-time network traffic and per-process bandwidth monitoring. Use when finding which app consumes bandwidth, inspecting active connections, or capturing traffic samples.
user-invocable: false
allowed-tools: Bash(sudo bandwhich *), Bash(bandwhich *), Bash(rustnet *), Bash(getcap *), Read, Grep, Glob, TodoWrite
---

# Network Monitoring

## When to Use This Skill

| Scenario | Use this skill | Alternative |
|----------|---------------|-------------|
| Find which process is consuming bandwidth | Yes (bandwhich) | |
| Monitor per-connection bandwidth in real time | Yes (bandwhich) | |
| Visually inspect traffic with protocol filtering | Yes (Sniffnet) | |
| Capture a script-friendly sample of bandwidth data | Yes (bandwhich -r, rustnet --headless JSON) | |
| Identify unexpected outbound connections | Yes (bandwhich) | |
| Scan for open ports on a remote host | | network-discovery (RustScan, nmap) |
| Trace the route or diagnose packet loss | | network-diagnostics (trippy) |
| Look up DNS records for a domain | | dns-tools (doggo, dig) |
| Discover devices on the local L2 segment | | layer2-discovery (ARP/LLDP) |
| Load test an HTTP endpoint | | http-load-testing (oha) |
| Inspect or configure the host's own IPs, links, or routes | | interface-state (ip) |

Expert knowledge for real-time network traffic monitoring using modern Rust-based tools: bandwhich for CLI-based per-process bandwidth analysis and Sniffnet for visual traffic inspection.

## Core Expertise

### Why These Tools

| Tool | Type | Best For |
|------|------|----------|
| bandwhich | CLI | Per-process bandwidth, quick diagnostics, scripting |
| rustnet | CLI/TUI | Per-connection monitoring with JSON snapshots for scripts |
| Sniffnet | GUI | Visual analysis, long-term monitoring, filtering |

bandwhich's last release is v0.23.1 (2024-10). [rustnet](https://github.com/domcyrus/rustnet) is actively released, emits versioned JSON in headless mode, and is the better fit when a script consumes the result.

### Key Advantages

- **Per-process visibility**: See which applications consume bandwidth (unlike traditional `iftop`)
- **Connection-level detail**: Track individual connections to remote hosts
- **Modern Rust performance**: Minimal overhead, safe memory handling
- **Cross-platform**: Works on Linux, macOS, Windows

### Privilege Requirements

Both tools require elevated privileges to capture network traffic:

```bash
# Run with sudo
sudo bandwhich

# Or grant capabilities (Linux, avoids sudo). Without the first two,
# bandwhich cannot attribute traffic to processes of other users
sudo setcap cap_sys_ptrace,cap_dac_read_search,cap_net_raw,cap_net_admin+ep $(which bandwhich)
```

## Essential Commands

### bandwhich - CLI Bandwidth Monitor

#### Basic Usage

```bash
# Start monitoring (requires sudo or capabilities)
sudo bandwhich

# Monitor specific interface
sudo bandwhich -i en0
sudo bandwhich -i eth0

# Raw mode (no TUI, machine-readable)
sudo bandwhich -r

# Disable DNS resolution (faster startup)
sudo bandwhich -n
```

#### Output Modes

```bash
# Default TUI with three panels:
# - Processes (bandwidth by application)
# - Connections (bandwidth by socket)
# - Remote addresses (bandwidth by host)

# Raw output for scripting (format under Raw Output Format)
sudo bandwhich -r

# Combined options
sudo bandwhich -i en0 -n -r
```

#### TUI Navigation

| Key | Action |
|-----|--------|
| `Tab` | Rearrange the tables |
| `Space` | Pause |
| `q` | Quit |

### rustnet - Connection Monitor with JSON Output

Capture needs privileges: on macOS a person runs the capture commands as
root (PKTAP); on Linux, configure capabilities per the upstream install
guide. Without them rustnet stops with `INSUFFICIENT PRIVILEGES`. Listing
interfaces needs none.

```bash
# List capture interfaces as JSON and exit (no privileges needed)
rustnet --list-interfaces

# Interactive TUI on one interface (needs privileges)
rustnet -i en0

# Headless: one final JSON snapshot after 10 seconds (needs privileges)
rustnet --headless --duration 10 --output json > /tmp/rustnet.json

# Headless: stream JSON Lines snapshots (or jsonl-delta for changes only)
rustnet --headless --duration 30 --output jsonl

# Skip reverse DNS and restrict the capture with a BPF filter
rustnet --headless --duration 10 --output json --no-resolve-dns -f "tcp port 443"
```

On macOS a BPF filter disables PKTAP, so process names fall back to `lsof`.

### Sniffnet - GUI Traffic Monitor

#### Installation

```bash
# macOS
brew install sniffnet

# Cargo
cargo install sniffnet

# Or download from GitHub releases
# https://github.com/GyulyVGC/sniffnet/releases
```

#### Features

- Real-time traffic charts
- Filter by protocol, port, IP
- Domain and provider identification
- Geo-location of remote hosts
- Export reports

#### Launch

```bash
# GUI application (requires sudo or admin)
sudo sniffnet

# On macOS, may need to grant network access in System Preferences
```

## Common Patterns

### Diagnose High Bandwidth Usage

```bash
# Quick check: which process is using bandwidth?
sudo bandwhich -n

# Watch specific interface during download
sudo bandwhich -i en0
```

### Script-Friendly Monitoring

```bash
# Capture 10 seconds of raw data (Linux)
sudo timeout 10 bandwhich -r > /tmp/bandwidth.log

# macOS ships no `timeout`; coreutils installs it as gtimeout
brew install coreutils
sudo gtimeout 10 bandwhich -r > /tmp/bandwidth.log

# Count samples per process (the name is the first quoted field)
grep '^process:' /tmp/bandwidth.log | cut -d'"' -f2 | sort | uniq -c | sort -rn
```

### Compare Interface Traffic

```bash
# Monitor WiFi
sudo bandwhich -i en0

# Monitor Ethernet (separate terminal)
sudo bandwhich -i en1
```

### Identify Unexpected Connections

```bash
# Raw mode shows all connections
sudo bandwhich -r -n | grep -v "127.0.0.1" | head -20
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick bandwidth check | `sudo bandwhich -n` (no DNS delay) |
| Machine-readable output | `sudo bandwhich -r` |
| Specific interface | `sudo bandwhich -i <iface> -n` |
| Capture sample | `sudo timeout 5 bandwhich -r > /tmp/bw.log` (macOS: `gtimeout`) |
| Parse top processes | `grep '^process:' /tmp/bw.log \| cut -d'"' -f2 \| sort \| uniq -c` |
| JSON snapshot (rustnet, needs privileges) | `rustnet --headless --duration 10 --output json` |

## Quick Reference

### bandwhich Flags

| Flag | Long | Description |
|------|------|-------------|
| `-i` | `--interface` | Monitor specific network interface |
| `-r` | `--raw` | Machine-readable output (no TUI) |
| `-n` | `--no-resolve` | Skip DNS resolution (faster) |
| `-p` / `-c` / `-a` | `--processes` / `--connections` / `--addresses` | Show only that table |
| `-h` | `--help` | Show help |
| `-V` | `--version` | Show version |

### Raw Output Format

Each refresh prints `Refreshing:`, then one line per process, connection and
remote address (bandwhich v0.23.1, `src/display/ui.rs`). Rates are bytes per
second, upload first:

```
Refreshing:
process: <1734441600> "firefox" up/down Bps: 65536/1048576 connections: 3
connection: <1734441600> <en0>:51234 => 93.184.215.14:443 (tcp) up/down Bps: 65536/1048576 process: "firefox"
remote_address: <1734441600> 93.184.215.14 up/down Bps: 65536/1048576 connections: 1
```

`-p`, `-c` and `-a` restrict the output to processes, connections or
remote addresses.

## Installation

### bandwhich

```bash
# macOS
brew install bandwhich

# Cargo
cargo install bandwhich
```

### rustnet

```bash
# macOS
brew install rustnet
```

Linux packages (PPA, COPR, Arch) are listed in the rustnet README.

### Sniffnet

```bash
# macOS
brew install sniffnet

# Cargo
cargo install sniffnet

# GitHub releases (pre-built binaries)
# https://github.com/GyulyVGC/sniffnet/releases
```

## Troubleshooting

### Permission Denied

```bash
# Verify capabilities (set them as in Privilege Requirements, or use sudo)
getcap $(which bandwhich)
```

### Interface Not Found

```bash
# List available interfaces
ip link show        # Linux
networksetup -listallhardwareports  # macOS
ifconfig -l         # BSD/macOS

# Then specify
sudo bandwhich -i <interface_name>
```

### DNS Resolution Slow

```bash
# Disable DNS lookup
sudo bandwhich -n
```

## Resources

- **bandwhich**: https://github.com/imsnif/bandwhich
- **rustnet**: https://github.com/domcyrus/rustnet
- **Sniffnet**: https://github.com/GyulyVGC/sniffnet
- **Sniffnet Wiki**: https://github.com/GyulyVGC/sniffnet/wiki
