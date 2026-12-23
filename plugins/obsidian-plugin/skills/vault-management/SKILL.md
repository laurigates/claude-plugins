---
created: 2026-04-30
modified: 2026-12-23
reviewed: 2026-12-23
name: vault-management
description: "Obsidian vault inspection and cross-vault routing via `vault=` prefix. Use when checking vault info (path, size, file count) or targeting a non-active vault."
user-invocable: false
allowed-tools: Bash(obsidian *), Bash(cd *), Bash(echo *), Bash(read *), Read, Grep, Glob
---

# Obsidian Vault Management

## When to Use This Skill

| Use this skill when... | Use the alternative instead when... |
|---|---|
| Listing every vault Obsidian knows about | Listing files inside the active vault — use `vault-files` |
| Targeting a non-active vault for one command | Switching the active vault permanently — `vault:open` (TUI only) |
| Reporting vault info (path, file count, size) for diagnostics | Reading a specific note — use `vault-files` |

The CLI defaults to the **active vault** (the one currently focused in the
Obsidian app), unless your terminal's working directory is itself inside a
vault folder — in which case that vault wins. The `vault=` prefix overrides
both, scoped to a single command invocation.

## Prerequisites

- Obsidian desktop 1.12.7+ installer with CLI enabled
- Obsidian must be running
- Read the output, not the exit code: a failed command prints `Error: …` to stdout and still exits 0 (only an unreachable app exits 1)

## Vault Info

```bash
# Active vault overview
obsidian vault

# Specific fields only
obsidian vault info=name
obsidian vault info=path
obsidian vault info=files
obsidian vault info=folders
obsidian vault info=size
```

## Enumerate Known Vaults

```bash
# All known vaults (name only)
obsidian vaults

# Include vault paths (verbose)
obsidian vaults verbose

# Just the count
obsidian vaults total
```

## Target a Specific Vault

`vault=` is a **global prefix** — it must come before the command, not as
a normal parameter:

```bash
# Run against a specific vault by name
obsidian vault=Notes daily
obsidian vault="My Vault" search query="meeting"

# By vault ID (the keys under "vaults" in the app's obsidian.json)
obsidian vault=abc123def files
```

In the TUI, `vault:open name=Notes` switches the active vault for the rest
of the session. Outside the TUI, prefer the `vault=` prefix per command.

## Working-Directory Default

If the terminal is `cd`-ed into a vault folder, that vault is the default —
no `vault=` needed:

```bash
cd ~/vaults/Work
obsidian search query="[status:active]"   # runs against ~/vaults/Work
```

This is convenient for shell scripts that live alongside a specific vault.

## Common Patterns

### "Diagnostic snapshot of every vault"

```bash
# Tab-separated: name, path. </dev/null keeps the CLI from eating the loop's input
obsidian vaults verbose | while IFS=$'\t' read -r vault_name vault_path; do
  echo "=== $vault_name ($vault_path) ==="
  obsidian vault="$vault_name" vault info=files </dev/null
  obsidian vault="$vault_name" vault info=size </dev/null
done
```

Targeting a vault that is not open opens its window, and commands sent while it
loads can answer `Command "…" not found`; retry after a few seconds. An unknown
name prints `Vault not found.` and exits 0.

### "Search across one vault while a different one is active"

```bash
obsidian vault=Personal search query="trip ideas" format=json
```

### "Confirm which vault a script will hit"

```bash
obsidian vault info=name
obsidian vault info=path
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Active vault summary | `obsidian vault` |
| Active vault path only | `obsidian vault info=path` |
| Active vault file count | `obsidian vault info=files` |
| List vaults (verbose) | `obsidian vaults verbose` |
| Vault count | `obsidian vaults total` |
| Run command against a vault | `obsidian vault=NAME <command>` |

## Related Skills

- **vault-files** — File operations within the active or targeted vault
- **publish-sync** — Per-vault Obsidian Sync configuration and status
- **search-discovery** — Search inside a (possibly `vault=`-prefixed) vault
