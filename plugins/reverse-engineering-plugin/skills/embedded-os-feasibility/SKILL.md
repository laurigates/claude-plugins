---
name: embedded-os-feasibility
description: Assess feasibility of porting Linux, FreeRTOS, Zephyr, or NuttX to a proprietary SoC. Use when auditing MMIO compatibility, closed driver blobs, or OS porting blockers.
user-invocable: false
allowed-tools: Read, Grep, Glob
created: 2026-12-14
modified: 2026-12-14
reviewed: 2026-12-23
---

# Embedded OS Feasibility Assessment

Evaluate whether an alternative operating system (embedded Linux, FreeRTOS, Zephyr, NuttX, or a minimal RTOS) is practical on a proprietary consumer SoC, and identify the hard blockers before committing to a port.

## When to Use This Skill

| Scenario | Focus |
|---|---|
| Alternative OS port evaluation | Check MMU/RAM/flash, upstream DTS match, and driver blockers |
| Proprietary SoC peripheral audit | Separate standard IP from closed PHY/DSP/crypto blobs |

## Workflow

### 1. Inventory Hardware & Boot Chain
- Identify CPU core, MMU/MPU presence, RAM capacity, and flash layout from firmware headers, strings, and bootloaders.
- Map the boot chain from ROM/SPL through any secondary loader to the main application image, noting signature or encryption gates.

### 2. Separate Standard Peripherals from Proprietary Blobs
- Cross-reference MMIO base addresses and register offsets against upstream kernel/RTOS device trees and drivers (e.g., `arch/*/boot/dts`, `drivers/`).
- Flag **matching blocks** (likely reusable upstream drivers) separately from **divergent MMIO ranges** (vendor-custom IP needing clean-room RE).
- Catalog peripherals that require closed-source firmware or calibration blobs (Wi-Fi/BT PHY, audio DSP, hardware crypto, baseband/tuner).

### 3. Evaluate Candidate OS Targets
- **Embedded Linux**: Requires MMU (or uClinux tradeoffs), sufficient RAM/flash, and either open drivers or a shim for storage/network/console.
- **RTOS (Zephyr / FreeRTOS / NuttX)**: Viable on MMU-less or constrained cores; still blocked if RF/PHY/DMA initialization is undocumented.
- **Keep vendor RTOS + surgical patches**: Often best when RF/audio blobs are tightly coupled and only network services or endpoints need replacement.

### 4. Produce a Blocker Matrix
Rank each subsystem (`CPU/IRQ`, `Clock/PLL`, `Flash`, `Network/PHY`, `Audio/UI`) by:
1. Documentation / upstream driver availability
2. Reversibility via static analysis or live probing
3. Whether a missing driver is fatal (no boot/no network) or optional (e.g., unused tuner/display mode)
