---
name: dns-tools
description: DNS resolution and propagation debugging. Use when looking up A/AAAA/MX/TXT records, verifying DNS changes across resolvers, or querying via DoT/DoH.
user-invocable: false
allowed-tools: Bash(doggo *), Bash(dig *), Bash(drill *), Bash(delv *), Read, Grep, Glob, TodoWrite
created: 2026-01-01
modified: 2026-12-23
reviewed: 2026-12-23
---

# DNS Tools

## When to Use This Skill

| Scenario | Use this skill | Alternative |
|----------|---------------|-------------|
| Look up DNS records (A, MX, TXT, etc.) | Yes | |
| Check DNS propagation across resolvers | Yes | |
| Query via encrypted DNS (DoT/DoH/DoQ) | Yes | |
| Verify email auth records (SPF/DKIM/DMARC) | Yes | |
| Reverse DNS lookup for an IP | Yes | |
| Troubleshoot connectivity or packet loss | | network-diagnostics (trippy, gping) |
| Find hosts or open ports on a network | | network-discovery (RustScan, nmap) |
| Discover devices on local L2 segment | | layer2-discovery (ARP/LLDP) |
| Load test an HTTP endpoint | | http-load-testing (oha) |
| Monitor real-time bandwidth per process | | network-monitoring (bandwhich) |
| Inspect or configure the host's own IPs, links, or routes | | interface-state (ip) |

## Core Expertise

**doggo** ([mr-karan/doggo](https://github.com/mr-karan/doggo)) is a maintained, Go-based DNS client with a human-friendly alternative to `dig`'s output:

- **Readable output**: Colorized table by default
- **Encrypted transports**: DNS-over-TLS, DNS-over-HTTPS (incl. HTTP/3), DNS-over-QUIC and DNSCrypt, chosen by the nameserver's URL scheme
- **JSON output**: `--json` for scripting
- **Free-form arguments**: hostnames, record types, classes and `@nameserver` in any order

> `ogham/dog`, which this skill used to document, has had no release since v0.1.0 (2020). The crates.io package named `dog` is an unrelated Datadog API client, so `cargo install dog` does not install a DNS tool.

### Installation

```bash
# macOS / Linuxbrew
brew install doggo

# Arch Linux
pacman -S doggo
```

Other channels (Go module, Scoop, Winget, Nix, release binaries, container image) are listed in the upstream README.

## Essential Commands

### Basic Queries

```bash
# Query A and AAAA records (default)
doggo example.com

# Query specific record type
doggo example.com MX
doggo example.com AAAA
doggo example.com TXT

# Query multiple record types
doggo example.com A AAAA MX

# Query multiple domains
doggo example.com example.org

# Named arguments instead of free-form
doggo -q example.com -t MX -n 1.1.1.1
```

### Specifying DNS Server

```bash
# Use specific resolver (UDP)
doggo example.com @8.8.8.8
doggo example.com MX @1.1.1.1

# Force TCP
doggo example.com @tcp://1.1.1.1

# Query several resolvers; --strategy picks all (default), first, random, or internal
doggo example.com @1.1.1.1 @9.9.9.9 --strategy=first
```

With no `@nameserver`, doggo uses the system resolver (`/etc/resolv.conf`, honouring its `ndots` and search list).

### Output Formats

```bash
# JSON output for parsing
doggo example.com --json

# Short output (answer data only)
doggo example.com --short

# Show round-trip time per answer
doggo example.com --time
```

## Encrypted DNS

The transport comes from the nameserver's URL scheme; there are no `--tls`/`--https` flags.

### DNS-over-TLS (DoT)

```bash
# Query via DoT (port 853)
doggo example.com @tls://1.1.1.1
doggo example.com @tls://dns.quad9.net

# Verify the certificate against a specific hostname
doggo example.com @tls://1.1.1.1 --tls-hostname=one.one.one.one
```

### DNS-over-HTTPS (DoH)

```bash
# Query via DoH
doggo example.com @https://dns.google/dns-query
doggo example.com @https://cloudflare-dns.com/dns-query

# DoH over HTTP/3
doggo example.com @https://dns.google/dns-query --http3
```

### Transport Comparison

| Transport | Nameserver form | Port | Use Case |
|-----------|-----------------|------|----------|
| UDP | `@1.1.1.1` (default) | 53 | Standard queries |
| TCP | `@tcp://1.1.1.1` | 53 | Large responses, reliability |
| DoT | `@tls://1.1.1.1` | 853 | Encrypted, TLS-based |
| DoH | `@https://host/dns-query` | 443 | Encrypted, HTTPS-based |
| DoQ | `@quic://host` | 853 | Encrypted, QUIC-based |
| DNSCrypt / stamp | `@sdns://...` | varies | DNS stamps |

## Advanced Features

### Query Options

```bash
# Set query timeout (duration)
doggo example.com --timeout=5s

# Disable recursion (ask an authoritative server directly)
# (find one with: doggo example.com NS --short)
doggo example.com --rd=false @ns1.example.com

# Query the zone's authoritative nameservers
doggo example.com -A

# Trace delegation from the root servers
doggo example.com --trace

# Query a specific class (Chaos class for server version)
doggo -q version.bind -t TXT -c CH @9.9.9.9
```

### Reverse DNS

```bash
# PTR lookup for IP address
doggo -x 8.8.8.8
doggo --reverse 1.1.1.1
```

### DNSSEC Queries

```bash
# Set the DNSSEC OK bit (returns RRSIG records)
doggo example.com --do

# Ask for Authenticated Data (validating resolvers set AD)
doggo example.com --ad @1.1.1.1

# Query DNSKEY / DS records directly
doggo example.com DNSKEY
doggo example.com DS
```

doggo shows the records but not a validation verdict; use `delv` or `drill -S` for that.

## Common Patterns

### Troubleshooting DNS

```bash
# Check propagation across multiple resolvers
doggo example.com A @8.8.8.8
doggo example.com A @1.1.1.1
doggo example.com A @9.9.9.9

# Verify MX records for email
doggo example.com MX --json | jq -r '.responses[].answers[]?.address'

# Check SPF/DKIM/DMARC for email auth
doggo example.com TXT | grep -E 'spf|dkim|dmarc'
doggo _dmarc.example.com TXT
doggo selector._domainkey.example.com TXT
```

### Automation and Scripting

```bash
# Extract IP addresses from JSON. `[]?` because answers is null on NXDOMAIN;
# --strategy=first because the default repeats the answer per system resolver
doggo example.com A --strategy=first --json | jq -r '.responses[].answers[]?.address'

# Check if a domain resolves. doggo exits 0 on NXDOMAIN, so test the output
doggo example.com --short | grep -q . && echo "Resolves" || echo "No resolution"

# Batch queries
for domain in example.com example.org; do
  doggo "$domain" A --json
done
```

The JSON shape is `{"responses": [{"answers": [...], "authorities": [...], "questions": [...]}]}`; each answer carries `name`, `type`, `class`, `ttl`, `address`, `status`, `rtt` and `nameserver`.

## Alternative Tools

### dig (Traditional)

Still valuable for advanced debugging:

```bash
# RRSIG records, plus the resolver's own verdict: `ad` in the flags line
# means the resolver validated the answer. dig itself validates nothing
dig +dnssec example.com

# Validate locally (ships with BIND's client tools): prints "fully validated"
delv example.com

# Trace delegation path
dig +trace example.com

# Query with specific options
dig +noall +answer example.com MX
```

### drill (LDNS Project)

DNSSEC-focused tool from NLnet Labs:

```bash
# DNSSEC chase
drill -S example.com

# Trace from root
drill -T example.com
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Parse results | `doggo example.com --json` |
| Quick check | `doggo example.com --short` |
| Extract IPs | `doggo example.com A --strategy=first --json \| jq -r '.responses[].answers[]?.address'` |
| No colour | `doggo example.com --color=false` |
| Batch queries | Loop with `--json` for structured output |
| CI/CD checks | `doggo --json --timeout=5s example.com` for fast, parseable results |

## Quick Reference

### Record Types

| Type | Description | Example |
|------|-------------|---------|
| A | IPv4 address | `doggo example.com A` |
| AAAA | IPv6 address | `doggo example.com AAAA` |
| MX | Mail exchanger | `doggo example.com MX` |
| NS | Name server | `doggo example.com NS` |
| TXT | Text record | `doggo example.com TXT` |
| CNAME | Canonical name | `doggo www.example.com CNAME` |
| SOA | Start of authority | `doggo example.com SOA` |
| PTR | Pointer (reverse) | `doggo -x 8.8.8.8` |
| SRV | Service record | `doggo _sip._tcp.example.com SRV` |
| CAA | Certificate authority | `doggo example.com CAA` |

### Common Flags

| Flag | Short | Description |
|------|-------|-------------|
| `--json` | `-J` | JSON output |
| `--short` | | Answers only |
| `--query` | `-q` | Hostname to query |
| `--type` | `-t` | Record type |
| `--nameserver` | `-n` | Nameserver (scheme selects the transport) |
| `--class` | `-c` | Query class |
| `--reverse` | `-x` | Reverse lookup |
| `--timeout` | | Query timeout (duration, e.g. `5s`) |
| `--do` | | Set the DNSSEC OK bit |
| `--rd=false` | | Disable recursion |
| `--trace` | | Trace delegation from the root |
| `--authoritative` | `-A` | Query the zone's authoritative nameservers |
| `--strategy` | | Nameserver strategy: all, random, first, internal |

`--gp-from` sends the query through the third-party Globalping API; leave it out when a lookup must stay on the local network.

## Error Handling

| Error | Cause | Solution |
|-------|-------|----------|
| NXDOMAIN | Domain does not exist | Verify domain spelling |
| SERVFAIL | Server failure | Try different resolver |
| REFUSED | Query refused | Server policy, try public resolver |
| Timeout | No response | Check network, increase `--timeout` |
| Connection refused | DoT/DoH server unreachable | Verify server address and scheme |
