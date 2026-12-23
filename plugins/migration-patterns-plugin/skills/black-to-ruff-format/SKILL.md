---
name: black-to-ruff-format
description: "Migrate Python formatting from black to ruff-format. Use when psf/black is in .pre-commit-config.yaml or [tool.black] exists in pyproject.toml."
allowed-tools: Read, Write, Edit, Glob, Grep, Bash(find *), Bash(git add *), Bash(uv remove *), Bash(pre-commit *), Bash(uvx ruff *), AskUserQuestion, TodoWrite
model: sonnet
effort: medium
args: "[--check-only] [--fix]"
argument-hint: "[--check-only] [--fix]"
created: 2026-04-14
modified: 2026-12-23
reviewed: 2026-12-23
---

# /migration-patterns:black-to-ruff-format

Migrate from [black](https://github.com/psf/black) to [ruff format](https://docs.astral.sh/ruff/formatter/) — Ruff's drop-in Black-compatible formatter written in Rust. Replaces the `psf/black` pre-commit hook, migrates `[tool.black]` configuration, and removes black from dev dependencies.

## When to Use This Skill

| Use this skill when... | Keep black when... |
|------------------------|-------------------|
| `.pre-commit-config.yaml` contains `psf/black` | Team has strong preference for black's exact output |
| `[tool.black]` exists in pyproject.toml | CI uses `black --check` specifically by name |
| Repo already uses ruff for linting | Project uses black's API in build scripts |
| Wanting to consolidate formatting under ruff | |

## Context

- Pre-commit config: !`find . -maxdepth 1 -name '.pre-commit-config.yaml'`
- pyproject.toml: !`find . -maxdepth 1 -name 'pyproject.toml'`
- ruff.toml: !`find . -maxdepth 1 \( -name 'ruff.toml' -o -name '.ruff.toml' \)`

## Parameters

| Parameter | Description |
|-----------|-------------|
| `--check-only` | Report what would change without modifying files |
| `--fix` | Apply migration automatically |

## Execution

Execute this black-to-ruff-format migration:

### Step 1: Audit current black configuration

1. Read `.pre-commit-config.yaml` and locate `psf/black` entries.
2. Read `pyproject.toml` and extract the `[tool.black]` section.
3. Report findings:
   ```
   black → ruff-format migration audit
   =====================================
   pre-commit hook:  psf/black found at rev <rev>
   pyproject.toml:   [tool.black] section found (line-length=<N>, target-version=<X>)
   existing ruff:     EXISTS / NOT PRESENT
   ```
   If `--check-only`, stop here.

### Step 2: Update .pre-commit-config.yaml

Remove the `psf/black` repo block. If `ruff-pre-commit` is already present, add the `ruff-format` hook ID. Otherwise add the full ruff-pre-commit repo block with both `ruff-check` and `ruff-format` hooks:

```yaml
- repo: https://github.com/astral-sh/ruff-pre-commit
  rev: v0.17.8
  hooks:
    - id: ruff-check
      args: [--fix]
    - id: ruff-format
```

If `ruff-pre-commit` already exists but only has the linter hook (`ruff-check`, or its legacy alias `ruff`), add the `ruff-format` hook ID under the same repo block.

### Step 3: Migrate [tool.black] → [tool.ruff.format] in pyproject.toml

Convert black configuration to ruff format config:

| black key | ruff equivalent | Notes |
|-----------|----------------|-------|
| `line-length` | `[tool.ruff] line-length` | Shared with linter |
| `target-version = ["py311", "py312"]` | `[tool.ruff] target-version = "py311"` | A single string: the lowest version. Drop it when `requires-python` is set |
| `skip-string-normalization` | `[tool.ruff.format] quote-style = "preserve"` | |
| `skip-magic-trailing-comma` | `[tool.ruff.format] skip-magic-trailing-comma = true` | |
| `preview` | `[tool.ruff.format] preview = true` | |
| `exclude`, `extend-exclude`, `force-exclude` (regex) | `[tool.ruff] extend-exclude = [...]` | Rewrite as globs; the pre-commit hook already passes `--force-exclude` |

If `ruff.toml` or `.ruff.toml` exists, write the settings there without the `tool.ruff` prefix: ruff then ignores `pyproject.toml`.

Remove the `[tool.black]` section. Merge settings into `[tool.ruff]` and `[tool.ruff.format]` sections (create if absent, merge if existing).

### Step 4: Remove black from dependencies

Remove `black` from dev/lint dependencies:

```bash
uv remove --dev black     # or --group lint
```

`uv remove` exits 2 when black is not in the named group; read the hint it prints. If not using uv, note it for manual removal.

### Step 5: Verify migration

Run the new hook to confirm it works:

```bash
pre-commit run ruff-format --all-files
```

The hook also formats Python code blocks in `.md` files, which black did not do. To leave them alone, set `types_or: [python, pyi, jupyter]` on the `ruff-format` hook.

If it exits 0, the migration is complete. If it exits 1 with "files were modified by this hook", this is expected on first run (ruff format may reformat some files differently from black). Commit the reformatted files as part of the migration.

### Step 6: Report

Print a summary of changes:

```
Migration complete: black → ruff-format
=======================================
.pre-commit-config.yaml   UPDATED (removed psf/black, added ruff-format hook)
pyproject.toml            UPDATED ([tool.black] → [tool.ruff.format])

Note: ruff-format is Black-compatible (same defaults), but may reformat a small
number of files. Review the diff and include these reformatted files in the
migration commit.

Files to stage:
  git add .pre-commit-config.yaml pyproject.toml
  git add <any reformatted .py and .md files>
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Audit only | `/migration-patterns:black-to-ruff-format --check-only` |
| Apply migration | `/migration-patterns:black-to-ruff-format --fix` |
| Verify after migration | `pre-commit run ruff-format --all-files` |
| Check format directly | `uvx ruff format --check .` |

## Quick Reference

| Item | Value |
|------|-------|
| ruff format docs | https://docs.astral.sh/ruff/formatter/ |
| Black compatibility | ruff format is designed as a Black drop-in with ~99.9% compatible output |
| Config section | `[tool.ruff.format]` in pyproject.toml |
| Pre-commit hook | `ruff-format` in `astral-sh/ruff-pre-commit` |

## See Also

- `/migration-patterns:flake8-to-ruff` — Migrate flake8/isort linting to ruff
- `/migration-patterns:mypy-to-ty` — Migrate mypy to ty
- `/configure:repo` — End-to-end repo config driver
