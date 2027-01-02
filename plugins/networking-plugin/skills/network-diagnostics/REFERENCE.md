# Network Diagnostics: Flag Reference

Flags for the tools in [SKILL.md](SKILL.md).

## Trippy Flags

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

## gping Flags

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

## ss Flags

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

## ss State Filters

| State | Description |
|-------|-------------|
| `established` | Active connections |
| `listening` | Listening sockets |
| `time-wait` | Waiting for timeout |
| `close-wait` | Waiting for local close |
| `syn-sent` | Connection initiating |
| `syn-recv` | Connection received |
