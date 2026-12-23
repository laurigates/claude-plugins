# networking-plugin

Modern network discovery, diagnostics, monitoring, and load testing tools - prioritizing Rust-based alternatives for performance.

## Skills

| Skill | Description |
|-------|-------------|
| [network-discovery](skills/network-discovery/SKILL.md) | Host and port discovery using RustScan, arp-scan-rs, and nmap |
| [network-diagnostics](skills/network-diagnostics/SKILL.md) | Connectivity troubleshooting with trippy, gping, and ss |
| [network-monitoring](skills/network-monitoring/SKILL.md) | Real-time traffic monitoring with bandwhich and Sniffnet |
| [dns-tools](skills/dns-tools/SKILL.md) | Modern DNS queries with doggo (DoT/DoH/DoQ support) |
| [layer2-discovery](skills/layer2-discovery/SKILL.md) | Layer 2 topology mapping with LLDP/CDP and ARP scanning |
| [interface-state](skills/interface-state/SKILL.md) | Local interface, address, route, and neighbor state with iproute2 (`ip`) |
| [http-load-testing](skills/http-load-testing/SKILL.md) | HTTP load testing with oha (coordinated omission handling) |
| [network-health-check](skills/network-health-check/SKILL.md) | `/networking:network-health-check` — one-run local network health and safety check (latency, Wi-Fi, DNS, gateway exposure, baseline anomalies), graded OK/WARN/ERROR with KV or JSON output; macOS and Linux |

## Tool Categories

### Discovery & Scanning
| Tool | Purpose | Language |
|------|---------|----------|
| RustScan | Fast TCP port discovery (65k ports in seconds) | Rust |
| arp-scan-rs | Local network host discovery via ARP | Rust |
| nmap | Deep service detection, OS fingerprinting | C |

### Diagnostics & Troubleshooting
| Tool | Purpose | Language |
|------|---------|----------|
| trippy | Modern traceroute/mtr with TUI, ASN/geo | Rust |
| gping | Graphical ping with multi-host comparison | Rust |
| ss | Socket statistics (netstat replacement) | C |
| doggo | DNS queries with DoT/DoH/DoQ support | Go |

### Monitoring & Analysis
| Tool | Purpose | Language |
|------|---------|----------|
| bandwhich | Per-process bandwidth monitoring | Rust |
| Sniffnet | GUI traffic monitor with geo-location | Rust |
| lldpd | LLDP/CDP neighbor discovery | C |
| iproute2 (`ip`) | Local interface/address/route/neighbor state (net-tools replacement) | C |

### Load Testing
| Tool | Purpose | Language |
|------|---------|----------|
| oha | HTTP load testing with latency correction | Rust |

## Installation

```bash
# Core Rust tools (via Homebrew or Cargo)
brew install rustscan arp-scan-rs trippy gping doggo bandwhich oha

# Or via Cargo (doggo is a Go tool: use brew or a release binary)
cargo install rustscan trippy gping bandwhich oha arp-scan

# Traditional tools
brew install nmap lldpd
```

## Quick Examples

```bash
# Fast port scan → deep analysis
rustscan -a 192.168.1.100 -- -sV -sC

# Network path analysis with ASN info
trip --tui-as-mode asn example.com

# Compare latency to multiple hosts
gping 8.8.8.8 1.1.1.1 9.9.9.9

# DNS query with DoH
doggo example.com @https://dns.google/dns-query

# Per-process bandwidth
sudo bandwhich

# HTTP load test
oha -z 30s -c 50 https://api.example.com/health
```
