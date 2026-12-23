---
created: 2026-04-30
modified: 2026-12-23
reviewed: 2026-12-23
name: file-history
description: "Obsidian File Recovery and Sync history: inspect, diff, restore previous note versions. Use when undoing edits, restoring versions, or recovering files."
user-invocable: false
allowed-tools: Bash(obsidian *), Bash(echo *), Bash(read *), Read, Grep, Glob
---

# Obsidian File History & Recovery

## When to Use This Skill

| Use this skill when... | Use the alternative instead when... |
|---|---|
| Recovering an overwritten or accidentally deleted note | Editing a current note — use `vault-files` |
| Diffing what changed between two versions of a note | Searching the current vault state — use `search-discovery` |
| Auditing the history of a single file before a destructive edit | Restoring a deleted file from disk-level backups — use OS tools |

Obsidian keeps two parallel version stores:

- **File Recovery** — local snapshots, configurable in Settings → File Recovery (`history:*`).
- **Sync history** — server-side versions, available with Obsidian Sync (`sync:history`, `sync:read`, `sync:restore`).

File Recovery takes a snapshot at most every few minutes (5 by default) and
keeps them for a limited time (7 days by default), so the newest version can be
older than the text an edit is about to replace.

`diff` unifies both: by default it lists every available version (newest = 1)
across both stores. `filter=local|sync` narrows the source.

## Prerequisites

- Obsidian desktop 1.12.7+ installer with CLI enabled
- Obsidian must be running
- Read the output, not the exit code: a failed command prints `Error: …` to stdout and still exits 0 (only an unreachable app exits 1)
- File Recovery enabled (Settings → File Recovery) for local history
- Active Obsidian Sync subscription for `sync:*` commands

## Diff Versions

```bash
# List all available versions of the active file
obsidian diff

# List versions of a specific file
obsidian diff file=Recipe

# Compare the latest version (1) to current state
obsidian diff file=Recipe from=1

# Compare two specific versions (newest = 1)
obsidian diff file=Recipe from=2 to=1

# Restrict to one source
obsidian diff file=Recipe filter=local
obsidian diff file=Recipe filter=sync
```

## Local File Recovery

```bash
# History entries for a file
obsidian history file=Recipe

# Every file that has local history
obsidian history:list

# Read a specific version (default: version=1, newest)
obsidian history:read file=Recipe version=3

# Open the File Recovery view in the GUI
obsidian history:open file=Recipe

# Restore a previous version (overwrites current)
obsidian history:restore file=Recipe version=3
```

## Sync Version History

```bash
# Sync versions for a file
obsidian sync:history file=Recipe
obsidian sync:history file=Recipe total

# Read a specific sync version
obsidian sync:read file=Recipe version=2

# Restore a sync version (overwrites current)
obsidian sync:restore file=Recipe version=2

# Open the sync history view in the GUI
obsidian sync:open file=Recipe

# Files deleted via sync (recoverable)
obsidian sync:deleted
```

## Common Patterns

### "Show me what an agent changed since I last reviewed"

```bash
# Diff the most recent saved version against the current state
obsidian diff file="Notes/Project" from=1
```

### "Restore yesterday's version after a bad edit"

```bash
# 1. List versions to identify the right one (newest = 1)
obsidian history path=Daily/2026-04-29.md
# 2. Read it to confirm
obsidian history:read path=Daily/2026-04-29.md version=2
# 3. Restore
obsidian history:restore path=Daily/2026-04-29.md version=2
```

### "Audit history for every file an agent touched in this session"

```bash
# Given a list of changed paths in $changed_files
while read -r note; do
  echo "=== $note ==="
  obsidian diff path="$note" filter=local </dev/null
done <<< "$changed_files"
```

Inside a `while read` loop, give each `obsidian` call `</dev/null`: the CLI reads
stdin and otherwise swallows the remaining lines, so the loop stops after one item.

### "Recover a deleted note"

`delete` moves the note to the trash, so look there first. File Recovery keeps
the versions of a deleted path, but the CLI refuses to read them ("not found")
until a file exists at that path again:

```bash
obsidian history:list                              # deleted paths still appear here
obsidian create path="Notes/Important.md" content=
obsidian history path="Notes/Important.md"         # pick the version
obsidian history:restore path="Notes/Important.md" version=1
```

### Pre-flight before destructive edits

For agentic workflows that overwrite or delete notes, keep your own copy.
`history` only lists snapshots: it takes none, an edit within the snapshot
interval leaves none, and version numbers shift when a new one is added.

```bash
# Is the newest snapshot identical to the current text?
obsidian diff path="Notes/Important.md" from=1

# Copy the file on disk, then edit
cp "$(obsidian vault info=path)/Notes/Important.md" /tmp/Important.bak.md
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| List all versions of a file | `obsidian diff file=X` |
| Diff latest version vs current | `obsidian diff file=X from=1` |
| Diff two specific versions | `obsidian diff file=X from=2 to=1` |
| Local-only versions | `obsidian diff file=X filter=local` |
| Read a local version | `obsidian history:read file=X version=N` |
| Restore a local version | `obsidian history:restore file=X version=N` |
| Read a sync version | `obsidian sync:read file=X version=N` |
| Restore a sync version | `obsidian sync:restore file=X version=N` |
| Files deleted via sync | `obsidian sync:deleted` |

## Related Skills

- **vault-files** — Read or write the current state of a note
- **publish-sync** — Sync service status (pause/resume) and published-file workflows
- **vault-management** — Switch vaults before inspecting their history
