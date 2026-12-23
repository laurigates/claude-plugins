---
description: "Bun build: bundle or compile JS/TS to production bundle or standalone binary. Use when the user wants to bundle, compile, or build for browser/bun/node target."
args: <entry> [--compile] [--minify]
allowed-tools: Bash(bun build *), Read
argument-hint: ./src/index.ts [--compile] [--minify]
created: 2025-12-20
modified: 2026-12-23
reviewed: 2026-12-23
name: bun-build
---

# /bun:build

Bundle JavaScript/TypeScript or compile to standalone executable.

## When to Use This Skill

| Scenario | Use this skill | Alternative |
|----------|---------------|-------------|
| Quick production bundle of an entry point | Yes | N/A |
| Compiling to a standalone executable | Yes | N/A |
| Building for a specific target (browser/bun/node) | Yes | N/A |
| Configuring complex build pipelines | No - use `bun-development` | Full build configuration guidance |
| Running project build scripts (`bun run build`) | No - use `bun-development` | N/A |

## Parameters

- `entry` (required): Entry point file
- `--compile`: Create standalone executable
- `--minify`: Minify output

- `--outfile=<name>` (optional, with `--compile`): Name of the executable. Default: the entry file's name without its extension

## Execution

Replace `ENTRY` with the entry file. Add `--minify` only when the caller passed
it, except in the production bundle, which always has it.

**Production bundle:**
```bash
bun build ENTRY --outdir=dist --minify --sourcemap=external
```

**Standalone executable:**
```bash
bun build --compile ENTRY --outfile=app
```

**Development bundle:**
```bash
bun build ENTRY --outdir=dist --sourcemap=inline
```

`external` writes the `.map` file without a `sourceMappingURL` comment, so
browsers do not load it. Use `linked` to add the comment.

## Build Targets

```bash
# Browser (default)
bun build ENTRY --target=browser --outdir=dist

# Bun runtime
bun build ENTRY --target=bun --outdir=dist

# Node.js
bun build ENTRY --target=node --outdir=dist
```

## Post-build

1. Report output file sizes
2. List generated files in output directory
3. For --compile: verify executable runs with `./app --help` or similar
