---
name: firmware-inplace-patch-safety
description: Design and validate surgical in-place patches in compressed firmware without shifting boundaries. Use when patching flash images, assembling hooks, or verifying invariants.
user-invocable: false
allowed-tools: Read, Grep, Glob
created: 2026-12-14
modified: 2026-12-14
reviewed: 2026-12-14
---

# Firmware In-Place Patch Safety

Apply surgical code or data patches inside containerized/compressed firmware images while preserving bootability and container invariants.

## When to Use This Skill

| Scenario | Focus |
|---|---|
| Surgical patch inside compressed chunk | Fit within existing `uncomp_size` without shifting neighbors |
| Pre-flash validation gate | Require backup/DFU recovery, round-trip pack, and boundary checks |

## Safety Gate (Before Any Hardware Flash)

- **Recovery prerequisite**: Do not flash a modified image to physical hardware until a full flash backup or working recovery path (DFU, JTAG/SWD, or external programmer) is verified.
- **Never mutate early boot**: Leave ROM/SPL/bootloader records, flash partition tables, and critical init sequences untouched unless recovery is proven.

## Single-Chunk In-Place Discipline

1. **Stay inside one chunk/record**: Target a single compressed block's uncompressed payload so total uncompressed size, neighbor chunk offsets, and loader record boundaries do not shift.
2. **Respect container bounds**: Confirm the re-compressed chunk fits within the container's flash window and does not collide with adjacent partitions or overlays.
3. **Preserve container metadata**: Recompute per-chunk checksums/CRCs and container headers deterministically using a verified packer.

## Mandatory Verification Checklist

1. **Round-trip pack/unpack**: Unpack the patched image and verify every chunk decompresses with exact `uncomp_size` match.
2. **Boundary check**: Verify no loader/LDR record is split or corrupted across modified chunk boundaries.
3. **Instruction & ABI check**: Disassemble the patched bytes at their runtime address and verify register/stack preservation and branch offsets.
4. **Offline delivery dry run**: Test the update server or flash-staging workflow in an isolated/mock environment before any live device test.
