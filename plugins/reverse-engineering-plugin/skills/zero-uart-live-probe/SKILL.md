---
name: zero-uart-live-probe
description: Repurpose an existing network handler in embedded firmware as a read-only live probe or hardware oracle. Use when UART, JTAG, or shell access is unavailable on a target device.
user-invocable: false
allowed-tools: Read, Grep, Glob
created: 2026-12-14
modified: 2026-12-14
reviewed: 2026-12-14
---

# Zero-UART Live Probe (Network Oracle)

When a target device lacks an exposed UART, JTAG header, or debug shell, use an existing non-critical network request handler to expose a read-only diagnostic oracle over the local network.

## When to Use This Skill

| Scenario | Focus |
|---|---|
| No UART, JTAG, or debug shell | Expose a bounded read-only memory/register oracle over HTTP |
| Repurposing an existing handler | Preserve URI, response buffer, length, and status-code ABI |

## Workflow

### 1. Select a Low-Risk Handler
- Identify an HTTP, ZeroConf, UPnP, or secondary control-plane handler that:
  - Is reachable on the LAN without breaking core device boot or media/control paths
  - Has a clean, statically verified calling convention (URI/query input, response buffer, length pointer, HTTP status out-param)
  - Lives inside a single replaceable firmware block

### 2. Design a Read-Only Probe ABI
- Keep the probe strictly **read-only and bounded**:
  - Read memory words/ranges with explicit address/alignment/length bounds
  - Read safe CPU/MMIO status registers or return decoded instruction words
  - Format deterministic text/hex output into the caller's response buffer and set `200 OK`
- Never allow arbitrary writes, flash erases, or unbounded loops inside the network handler thread (avoid watchdog resets).

### 3. Assemble, Patch, and Verify Offline
- Assemble the small position-independent or fixed-address stub and verify it fits inside the target handler's existing footprint.
- Pair with the in-place patch safety workflow (round-trip unpack, boundary check, disassembly audit) before testing on hardware.

### 4. Query from a Controlled Client
- Run queries only on an isolated/owner-controlled network.
- Log all responses and use them to confirm static-analysis hypotheses (MMIO layout, undocumented opcodes, runtime pointers).
