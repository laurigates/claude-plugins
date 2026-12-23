---
name: binary-analysis
description: "Binary analysis: strings, binwalk, hexdump, xxd, file, objdump. Use when identifying unknown files, extracting strings, hunting credentials, or entropy analysis."
user-invocable: false
allowed-tools: Bash(file *), Bash(xxd *), Bash(hexdump *), Bash(strings *), Bash(objdump *), Bash(readelf *), Bash(nm *), Bash(cut *), Bash(tail *), Read, Grep, Glob
created: 2025-12-27
modified: 2026-12-23
reviewed: 2026-12-23
---

# Binary Analysis

Tools for exploring and reverse engineering binary files, firmware, and unknown data.

## When to Use This Skill

| Use this skill when... | Use rg-code-search instead when... |
|---|---|
| Identifying unknown or non-text file types (`file`, `xxd`) | Searching tracked source files for a regex |
| Extracting strings or symbols from compiled binaries / firmware | Auditing a repo's text-encoded files for hardcoded patterns |
| Inspecting raw hex layout of an ELF, Mach-O, or `.bin` blob | The input is human-readable code or markdown |

| Use this skill when... | Use jq-json-processing instead when... |
|---|---|
| Reverse-engineering an opaque binary format | The data is already structured JSON awaiting transformation |
| Hunting embedded files with `binwalk -e` | A field needs extraction from a parsed JSON payload |

## Quick Reference

| Tool | Purpose | Install |
|------|---------|---------|
| `strings` | Extract printable text from binaries | binutils; Xcode CLT on macOS |
| `binwalk` | Firmware analysis, file extraction | Homebrew or crates.io package `binwalk` (v3; PyPI only has the old v2) |
| `hexdump` | Hex/ASCII dump | Built-in |
| `xxd` | Hex dump with reverse capability | Built-in (vim) |
| `file` | Identify file type | Built-in |

## strings - Extract Text from Binaries

Find human-readable strings embedded in binary files.

```bash
# Basic usage - find all printable strings (min 4 chars)
strings binary_file

# Set minimum string length
strings -n 10 binary_file          # Only strings >= 10 chars

# Show file offset of each string
strings -t x binary_file           # Hex offset
strings -t d binary_file           # Decimal offset

# Search for specific patterns
strings binary_file | grep -i password
strings binary_file | grep -E 'https?://'
strings binary_file | grep -i api_key

# Wide character strings (UTF-16), GNU strings only
strings -e l binary_file           # Little-endian 16-bit
strings -e b binary_file           # Big-endian 16-bit
strings -e L binary_file           # Little-endian 32-bit

# Scan entire file (not just initialized data sections)
strings -a binary_file
```

**Common discoveries with strings:**
- Hardcoded credentials, API keys
- URLs and endpoints
- Error messages (hints at functionality)
- Library versions
- Debug symbols and function names
- Configuration paths

## binwalk - Firmware Analysis

Identify and extract embedded files, analyze entropy, find hidden data.

```bash
# Signature scan - identify embedded files/data
binwalk firmware.bin

# Extract all identified files
binwalk -e firmware.bin            # Extract to extractions/firmware.bin.extracted/
binwalk -e -C out firmware.bin     # Extract under out/ instead

# Recursive extraction (extract files within extracted files)
binwalk -Me firmware.bin

# Entropy analysis - find compressed/encrypted regions
binwalk -E firmware.bin            # Writes the graph to firmware.bin.png

# Only look for, or skip, named signatures (names from `binwalk --list`).
# The file goes first: -y and -x take every word after them as a signature name
binwalk firmware.bin -y squashfs
binwalk firmware.bin -x lzma

# Every signature at every offset (slow; more false positives)
binwalk -a firmware.bin

# Machine-readable results
binwalk -q -l scan.json firmware.bin
```

These are the v3 (Rust) options. The Python v2 that some distributions still
package extracts to `_firmware.bin.extracted/`, and v3 has no counterpart for its
`-A`/`--opcodes`, `--dd` and `--raw`. Check with `binwalk --version` (v2 has no
such flag). `-e` calls external tools (`7z`, `unsquashfs`, …); a missing one is
logged as an error and that file stays unextracted.

**binwalk output interpretation:**
```
DECIMAL       HEXADECIMAL     DESCRIPTION
--------------------------------------------------------------------------------
0             0x0             TRX firmware header
28            0x1C            LZMA compressed data
1835008       0x1C0000        Squashfs filesystem, little endian
```

## hexdump / xxd - Raw Hex Analysis

```bash
# Hex + ASCII dump
hexdump -C binary_file
xxd binary_file

# Dump specific byte range
xxd -s 0x100 -l 256 binary_file    # 256 bytes starting at offset 0x100

# Just hex, no ASCII
hexdump -v -e '/1 "%02x "' binary_file

# Create hex dump that can be reversed
xxd binary_file > hex.txt
xxd -r hex.txt > reconstructed_binary

# Find specific bytes, with offsets. Grepping xxd output misses a match that
# starts at an odd offset or crosses a line
rg -a -o -b '(?-u)PK\x03\x04' binary_file | cut -d: -f1
```

## file - Identify File Types

```bash
# Basic identification
file unknown_file
file --mime unknown_file           # MIME type (-i on Linux, -I on macOS)

# Check multiple files
file *

# Follow symlinks
file -L symlink
```

## Common Analysis Workflows

### Unknown Binary Exploration
```bash
# 1. Identify file type
file mystery_file

# 2. Check for embedded files
binwalk mystery_file

# 3. Extract strings
strings -n 8 mystery_file | head -100

# 4. Look at hex header
xxd mystery_file | head -20

# 5. Check entropy (compressed/encrypted?)
binwalk -E mystery_file
```

### Firmware Analysis
```bash
# 1. Initial scan
binwalk firmware.bin

# 2. Extract everything
binwalk -Me firmware.bin

# 3. Explore extracted filesystem
find extractions -type f -name "*.conf"
find extractions -type f -name "passwd"

# 4. Search for secrets
grep -r "password" extractions/
strings -n 10 firmware.bin | grep -i -E "(pass|key|secret|token)"
```

### Finding Hidden Data
```bash
# Check for data after end of file
binwalk -E file.jpg               # Entropy spike at end = appended data

# Look for embedded archives
binwalk file.jpg | grep -iE "(zip|rar|7-zip|gzip)"

# Extract from decimal offset 12345 to the end (tail counts from 1)
tail -c +$((12345 + 1)) file.jpg > hidden.zip
```

## File Signatures (Magic Bytes)

| Signature | Hex | File Type |
|-----------|-----|-----------|
| `PK` | `50 4B 03 04` | ZIP archive |
| `Rar!` | `52 61 72 21` | RAR archive |
| `7z` | `37 7A BC AF` | 7-Zip |
| `ELF` | `7F 45 4C 46` | Linux executable |
| `MZ` | `4D 5A` | Windows executable |
| `PNG` | `89 50 4E 47` | PNG image |
| (none) | `FF D8 FF` | JPEG image (`E0` next for JFIF, `E1` for Exif) |
| `sqsh` | `73 71 73 68` | SquashFS (BE) |
| `hsqs` | `68 73 71 73` | SquashFS (LE) |

## Tips

- **Start with entropy**: High entropy = compressed or encrypted
- **Look for strings first**: Often reveals purpose quickly
- **Check file headers**: First 16 bytes often identify format
- **Use recursive extraction**: Firmware often has nested archives
- **Save offsets**: Note interesting locations for targeted extraction
