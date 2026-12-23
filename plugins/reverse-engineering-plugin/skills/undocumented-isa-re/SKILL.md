---
name: undocumented-isa-re
description: Bootstrap disassembly for undocumented or compressed-mode ISAs and overlaid firmware. Use when Ghidra or objdump fails on a secondary ISA or overlapping overlays.
user-invocable: false
allowed-tools: Read, Grep, Glob
created: 2026-12-14
modified: 2026-12-14
reviewed: 2026-12-23
---

# Undocumented ISA & Mixed-Mode Firmware RE

Analyze firmware where the target architecture has a secondary/compressed ISA mode, missing Ghidra/binutils support, or overlapping memory overlays.

## When to Use This Skill

| Scenario | Focus |
|---|---|
| Mixed 32-bit / 16-bit compressed ISA | Partition regions and build an incremental decoder + oracle |
| Overlapping firmware overlays | Reconstruct memory per module tag and resolve PC/alias scaling |

## Workflow

### 1. Reconstruct Overlays Per Tag (Never Flatten)
- Firmware loaders often pack multiple overlays sharing the same runtime load address.
- Reconstruct memory **per overlay/module tag** rather than flattening all records into a single buffer, so pointers and cross-references resolve against the active module only.

### 2. Partition Mixed-ISA Code Regions
- Use existing binutils/objdump or known prologues/epilogues to map regions decoded cleanly by the primary 32-bit ISA.
- Isolate regions that fail primary decoding (high invalid-opcode density, short alignment, distinct call/return patterns) as candidate secondary/16-bit compressed-ISA segments.

### 3. Account for Address Aliasing & Pointer Scaling
- Check for **bus-alias bits** (e.g., cached vs uncached or instruction vs data DDR aliases differing by a high address bit).
- Check `.data` function-pointer tables for **PC scaling** (e.g., 16-bit compressed modes storing `exec_pc = base + 2 * (stor - region_start)` or LSB thumb/mode tag bits).

### 4. Build an Incremental Decoder & Cross-Reference Oracle
- Start with a deterministic script that sweeps candidate opcode widths, extracts immediate/branch targets, and validates branch-target alignment.
- Anchor unknown instructions using:
  1. Callers/callees in the well-tooled primary ISA (ABI registers, string literals, MMIO addresses)
  2. Standard-library or open-source functions compiled into the same binary (e.g., OpenSSL, lwIP, zlib)
  3. Function-prologue/epilogue frequency histograms
