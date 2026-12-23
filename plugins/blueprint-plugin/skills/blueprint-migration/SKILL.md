---
name: blueprint-migration
description: Versioned migration procedures for blueprint format upgrades (v1.x to v3.5). Use when blueprint-upgrade needs version-specific logic, content hashing, or rollback.
user-invocable: false
allowed-tools: Bash(jq *), Bash(mv *), Bash(mkdir *), Bash(cp *), Bash(rmdir *), Bash(sha256sum *), Bash(cut *), Bash(ls *), Bash(find *), Bash(grep *), Bash(git status *), Bash(basename *), Bash(wc *), Bash(shasum *), Bash(cd *), Bash(dirname *), Bash(echo *), Bash(git log *), Bash(git mv *), Bash(pwd *), Bash(read *), Bash(test *), Bash(tr *), Read, Write, Edit, Glob, Grep, AskUserQuestion, TodoWrite
created: 2025-12-22
modified: 2026-12-23
reviewed: 2026-12-23
---

# Blueprint Migration

Expert skill for migrating blueprint structures between format versions. This skill is triggered by `/blueprint:upgrade` and handles version-specific migration logic.

## When to Use This Skill

| Use this skill when... | Use blueprint-upgrade instead when... |
|---|---|
| You need version-specific migration logic (v3.0→v3.1, v3.2→v3.3, etc.) | You're invoking the user-facing upgrade workflow with prompts |
| You need content hashing to detect manual modifications during migration | You want the high-level "upgrade my blueprint" entry point |
| You're implementing a new migration step between format versions | Use blueprint-init instead when the project has no manifest yet |

## Core Expertise

- Reading and parsing the blueprint manifest (`docs/blueprint/manifest.json` in v3.0+, or legacy `.claude/blueprints/.manifest.json` in v1.x/v2.x) for current version
- Determining appropriate migration path based on version comparison
- Executing versioned migration steps with user confirmation
- Content hashing for detecting manual modifications
- Safe file moves with rollback capability

## Canonical Manifest Filename

- **v3.0+**: `docs/blueprint/manifest.json` (canonical, no dot prefix — produced by `/blueprint:init`). Some repos carry a legacy `docs/blueprint/.manifest.json` from earlier v3.0 migrations; `/blueprint:upgrade` resolves either into `$MANIFEST` (Step 2) and renames the dotted one.
- **v1.x/v2.x (historical)**: `.claude/blueprints/.manifest.json` — references to this path in v1/v2 migration documents are historical and must not be renamed.

## Migration Workflow

```
1. Read current manifest version
2. Compare with target version (latest: 3.5.0)
3. Load migration document for version range
4. Execute migration steps sequentially
5. Confirm each destructive operation
6. Update manifest to target version
7. Report migration summary
```

## Available Migrations

| From | To | Document |
|------|-----|----------|
| 1.0.x | 1.1.x | `migrations/v1.0-to-v1.1.md` |
| 1.x.x | 2.0.0 | `migrations/v1.x-to-v2.0.md` |
| 2.x.x | 3.0.0 | `migrations/v2.x-to-v3.0.md` |
| 3.0.x | 3.1.0 | `migrations/v3.0-to-v3.1.md` |
| 3.1.x | 3.2.0 | inline in `blueprint-upgrade` (step 3a) |
| 3.2.x | 3.3.0 | `migrations/v3.2-to-v3.3.md` |
| 3.3.x | 3.4.0 | `migrations/v3.3-to-v3.4.md` |
| 3.4.x | 3.5.0 | `migrations/v3.4-to-v3.5.md` |

## Version Detection

```bash
# Resolve manifest path — canonical first, then tolerated variants
if [[ -f docs/blueprint/manifest.json ]]; then
  MANIFEST=docs/blueprint/manifest.json
elif [[ -f docs/blueprint/.manifest.json ]]; then
  MANIFEST=docs/blueprint/.manifest.json
elif [[ -f .claude/blueprints/.manifest.json ]]; then
  MANIFEST=.claude/blueprints/.manifest.json
fi

# A v1.0 manifest has no format_version field
jq -r '.format_version // "1.0.0"' "$MANIFEST"
```

## Content Hashing

For detecting modifications to generated content:

```bash
# Bare SHA-256 of a file (macOS without coreutils: shasum -a 256)
sha256sum path/to/file | cut -d' ' -f1

# Stored hash; use $MANIFEST from Version Detection. Up to v2.x the key is
# .generated.skills["name"], from v3.0 it is the rule's filename.
jq -r '.generated.rules["rule-name.md"].content_hash // "" | sub("^sha256:"; "")' "$MANIFEST"
```

An empty result means no hash was recorded: treat the file as user-modified.

## Migration Execution Pattern

When executing migrations:

1. **Announce step** - Explain what will happen
2. **Check prerequisites** - Verify source exists, target doesn't
3. **Confirm with user** - Use AskUserQuestion for destructive operations
4. **Execute** - Perform the migration step
5. **Verify** - Check operation succeeded
6. **Update manifest** - Track completion in manifest

## Error Handling

If migration fails:
- Stop immediately (fail-fast)
- Report which step failed and why
- Preserve original files (don't delete until confirmed)
- Provide manual recovery instructions

## Quick Reference

| Operation | Command |
|-----------|---------|
| Check version | `jq -r '.format_version' "$MANIFEST"` (resolve `$MANIFEST` first; see Version Detection) |
| Hash file | `sha256sum file \| cut -d' ' -f1` |
| Move | `mv source target` (`git mv` for tracked files) |
| Check empty dir | `[ -z "$(ls -A dir)" ]` |
