---
created: 2026-12-04
modified: 2026-12-23
reviewed: 2026-12-23
name: embedded-toolchain-verification
description: "Verify cross-compiled firmware with the real cross-toolchain, not host clangd. Use when LSP diagnostics flag embedded code (ESP32, ARM) the build accepts."
user-invocable: false
allowed-tools: Bash(idf.py build *), Bash(west build *), Bash(pio run *), Bash(cmake --build *), Bash(jq -r *), Read, Grep, Glob
---

# Embedded Toolchain Verification

For code built for a non-host target (ESP32/Xtensa, ARM Cortex-M, RISC-V,
AVR), the language server running in the session — usually the host's clangd
— parses each file against **host** assumptions: host system headers, host
type widths, host predefined macros, a host target triple. It then reports
errors the real cross-toolchain never raises, and misses errors it would
raise. The verification of record is the project's own cross-compiler.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|------------------------|---------------------|
| In-session diagnostics flag every file of a firmware project (`unknown type name 'size_t'`, `'stdbool.h' file not found`, `NULL undeclared`) | The code builds for the host and clangd agrees with the compiler: ordinary linting, `code-quality-plugin:code-lint` |
| Deciding whether a C/C++ change to target code is correct | The build itself fails and the cause is unknown: `code-quality-plugin:debugging-methodology` |
| Setting up clangd for a cross-compiled project | |

## The rule

- **Leave the code alone when only the language server complains.** Stripping
  includes, swapping `NULL` or `size_t`, adding host headers, or casting to
  quiet a diagnostic changes code the real build accepted, and those edits
  are what break it. An editor configuration problem is not a reason to
  rewrite source.
- **Verify every C/C++ change with the cross-toolchain**: a per-file syntax
  check for fast feedback, then the project's full build.
- **Report which signal you trusted.** When the language server and the
  toolchain disagree, say so and name the toolchain result as the verdict.
- **Do not block on the diagnostics.** If they persist after a clangd
  configuration change, suggest restarting the language server (clangd reads
  its configuration and compile database at startup), and carry on with
  toolchain verification meanwhile.

## Per-file syntax check

The build's compile database records the exact cross-compiler command for
each file. Re-run that command with `-fsyntax-only` in place of its output.

### 1. Find or generate `compile_commands.json`

| Build system | Where it comes from |
|--------------|---------------------|
| ESP-IDF | Written to the build directory by every `idf.py build` |
| Zephyr | `build/compile_commands.json` after `west build` |
| Plain CMake | Configure with `-DCMAKE_EXPORT_COMPILE_COMMANDS=ON` |
| PlatformIO | `pio run -t compiledb` (written to the project root, not `build/`) |
| Make | `bear -- make` |

Projects with several build directories (debug, release, per-board) have one
database each; use the one for the configuration being changed.

### 2. Extract the entry and re-run it

```bash
jq -r --arg f "main/app.c" '.[] | select(.file | endswith($f)) | .command // (.arguments | @sh)' build/compile_commands.json
```

`.file` is not always absolute: bear and PlatformIO databases can store it
relative to the entry's `directory`, so an exact match on `$PWD/main/app.c`
prints nothing for a file that is in the database. Match on the path suffix
instead, and make the suffix long enough to pick one entry when two
components share a file name.

`@sh` quotes the elements of an `arguments` array, so a define or path with
spaces survives the re-run. In the printed command, delete the `-o <object>` pair, put `-fsyntax-only`
before `-c`, and run it from the entry's `directory`. Run it inside the
toolchain's environment, which puts the cross-compiler on `PATH`. For
ESP-IDF that means sourcing `export.sh` from the IDF checkout (`$IDF_PATH`);
other SDKs ship an equivalent script, or the build tool sets it up itself.

A clean exit with no output means the real compiler accepts the file.
Errors here are real; fix those.

### 3. Full build

Run the project's build, build-only (no flash, no monitor):

| Build system | Command |
|--------------|---------|
| ESP-IDF | `idf.py -B <build-dir> build`, with the project's `-D SDKCONFIG=…` options when it uses several configs |
| Zephyr | `west build -b <board>` |
| PlatformIO | `pio run -e <env>` |
| CMake | `cmake --build <build-dir>` |

Prefer the project's own recipe (`just`, `make`, a script) when one wraps
these, since it carries the right configuration and defaults.

## Making clangd agree (optional)

The language server can be pointed at the target; this cuts the noise but does
not replace the toolchain check.

| Setting | Effect |
|---------|--------|
| `--query-driver=<glob of the cross-compiler path>` | clangd asks the cross-compiler for its system include paths and target |
| `.clangd` `CompileFlags: Remove: [...]` | Drops GCC-only flags clang rejects (for Xtensa, `-mlongcalls`, `-fstrict-volatile-bitfields`) |
| A vendor clangd build (Espressif's `esp-clangd`) | Knows targets upstream clang does not |
| `--compile-commands-dir=<build-dir>` | Selects which build configuration's database clangd reads |

These take effect when clangd starts. A session that began before the change
keeps its old diagnostics until the language server restarts.

## Worked example: ESP-IDF on an Xtensa target

Symptom: every file under the ESP-IDF component directories shows loops of
`unknown type name 'size_t'`, `NULL undeclared` and `'stdbool.h' file not
found` from the in-session diagnostics, while `idf.py build` succeeds.

Cause: the host clangd (Apple's, in the case this came from) cannot resolve
the Xtensa newlib headers; the chain breaks at a missing `sys/features.h`.
No include-graph edit fixes it, because the headers are correct for the
target.

What worked: a repo-local clangd setup (`esp-clangd` with `--query-driver`
pointing at the `xtensa-*-elf-gcc` toolchain, plus a stub directory for the
headers it still could not resolve), loaded at session start; and, for every
change, the per-file `-fsyntax-only` check from the debug build's
`compile_commands.json` under the IDF environment, followed by a build-only
`idf.py` run with the project's debug sdkconfig.
