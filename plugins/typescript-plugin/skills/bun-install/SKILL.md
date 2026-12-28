---
description: "Bun install: install all deps from package.json. Use when bootstrapping a checkout, running a reproducible CI install (--frozen-lockfile), or deploying (--production)."
args: "[--frozen-lockfile] [--production]"
argument-hint: "--frozen-lockfile for CI, --production for deployment"
allowed-tools: Bash(bun install *), Bash(bun prune --production), Bash(bun pm untrusted *), Read
created: 2025-12-20
modified: 2026-12-23
reviewed: 2026-12-23
name: bun-install
---

# /bun:install

Install all dependencies from package.json using Bun.

## When to Use This Skill

| Use this skill when... | Use bun-add instead when... |
|---|---|
| Bootstrapping a fresh checkout from existing package.json | Adding a new dependency to package.json |
| Running a CI install with `--frozen-lockfile` | Installing a single package with version pinning |
| Preparing a production deployment with `--production` | Updating an existing dependency (use bun-lockfile-update) |
| Restoring node_modules after deletion | Auditing what could be upgraded (run `bun outdated`) |

## Context

```
Package file: `find . -maxdepth 1 -name "package.json" | head -1`
Lock file: `find . -maxdepth 1 -name "bun.lock*" -o -name "bun.lockb" | head -1`
```

## Execution

1. Check if package.json exists
2. Run installation with appropriate flags:

**Development (default):**
```bash
bun install
```

**CI/Reproducible builds:**
```bash
bun install --frozen-lockfile
```

**Production deployment** (also refuses to change the lockfile):
```bash
bun install --production
```

It skips devDependencies but does not remove any that are already in
`node_modules`; `bun prune --production` does.

3. Report installed package count and any warnings

## Post-install

- Verify node_modules exists
- Check for peer dependency warnings
- `bun install` has already run the project's own `postinstall` and `prepare`
  scripts, so do not run `prepare` again
- "Blocked N postinstall" means a dependency's script was skipped. List them
  with `bun pm untrusted`, and let the user decide which to trust
