---
name: flake8-to-ruff
description: "Migrate Python linting from flake8/isort to ruff. Use when pycqa/flake8 or PyCQA/isort is in .pre-commit-config.yaml or [tool.flake8]/[tool.isort] config exists."
allowed-tools: Read, Write, Edit, Glob, Grep, Bash(find *), Bash(git rm .flake8), Bash(git rm .isort.cfg), Bash(git add *), Bash(uv remove *), Bash(pre-commit *), Bash(uvx ruff *), AskUserQuestion, TodoWrite
model: sonnet
effort: medium
args: "[--check-only] [--fix]"
argument-hint: "[--check-only] [--fix]"
created: 2026-04-14
modified: 2026-12-23
reviewed: 2026-12-23
---

# /migration-patterns:flake8-to-ruff

Migrate from [flake8](https://flake8.pycqa.org/) and/or [isort](https://pycqa.github.io/isort/) to [ruff](https://docs.astral.sh/ruff/) — consolidating linting and import sorting into a single, fast Rust-based tool. Replaces pre-commit hooks, migrates rule configuration, and removes old dependencies.

## When to Use This Skill

| Use this skill when... | Keep flake8/isort when... |
|------------------------|--------------------------|
| `.pre-commit-config.yaml` contains `pycqa/flake8` or `PyCQA/isort` | You rely on a flake8 plugin with no ruff equivalent |
| `[tool.flake8]` or `[tool.isort]` config exists | Team uses flake8 API in custom scripts |
| Looking to consolidate linting tooling | CI requires specific flake8 exit codes |
| Using ruff format and wanting a unified tool | |

## Context

- Pre-commit config: !`find . -maxdepth 1 -name '.pre-commit-config.yaml'`
- pyproject.toml: !`find . -maxdepth 1 -name 'pyproject.toml'`
- setup.cfg: !`find . -maxdepth 1 -name 'setup.cfg'`
- Other config: !`find . -maxdepth 1 \( -name '.flake8' -o -name 'tox.ini' -o -name '.isort.cfg' \)`
- ruff.toml: !`find . -maxdepth 1 \( -name 'ruff.toml' -o -name '.ruff.toml' \)`

## Parameters

| Parameter | Description |
|-----------|-------------|
| `--check-only` | Report what would change without modifying files |
| `--fix` | Apply migration automatically |

## Execution

Execute this flake8/isort-to-ruff migration:

### Step 1: Audit current configuration

1. Read `.pre-commit-config.yaml` and locate `pycqa/flake8`, `PyCQA/isort`, and `pycqa/pep8-naming` entries.
2. Read all config sources: `pyproject.toml` (`[tool.flake8]`, `[tool.isort]`), `setup.cfg` and `tox.ini` (`[flake8]`, `[isort]`), `.flake8`, `.isort.cfg` (`[settings]`).
3. Report findings:
   ```
   flake8/isort → ruff migration audit
   =====================================
   pre-commit hooks:  pycqa/flake8 v<rev>, PyCQA/isort v<rev>
   flake8 config:     [tool.flake8] max-line-length=<N>, extend-ignore=[E501,W503], per-file-ignores=<...>
   isort config:      [tool.isort] profile=black, known-first-party=[...]
   existing ruff:      EXISTS / NOT PRESENT
   ```
   If `--check-only`, stop here.

If `ruff.toml` or `.ruff.toml` exists, write every `[tool.ruff…]` setting there without the `tool.ruff` prefix: ruff then ignores `pyproject.toml`.

### Step 2: Build ruff rule selection

Map flake8 plugins and ignore rules to ruff equivalents:

| flake8 config | ruff equivalent |
|---------------|----------------|
| `max-line-length = N` | `[tool.ruff] line-length = N` (unset means 79 in flake8, 88 in ruff) |
| `ignore` / `extend-ignore = E501` | `[tool.ruff.lint] ignore = ["E501"]` |
| `exclude` / `extend-exclude` | `[tool.ruff] extend-exclude = [...]` |
| `max-complexity = N` | add `"C90"` to `select`; `[tool.ruff.lint.mccabe] max-complexity = N` |
| `per-file-ignores = path:E501` | `[tool.ruff.lint.per-file-ignores] "path" = ["E501"]` |
| `pep8-naming` plugin | add `"N"` to `select` |
| `flake8-bugbear` plugin | add `"B"` to `select` |
| `flake8-annotations` plugin | add `"ANN"` to `select` |

For isort config:

| isort config | ruff equivalent |
|--------------|----------------|
| `profile = black` | None needed; ruff's default |
| `known_first_party` | `[tool.ruff.lint.isort] known-first-party = [...]` |
| `multi_line_output = 3` | None needed; ruff's default |
| `force_sort_within_sections` | `[tool.ruff.lint.isort] force-sort-within-sections = true` |

Baseline ruff rule selection (add to existing if present), plus one code per flake8 plugin the project used:

```toml
[tool.ruff.lint]
select = ["E", "W", "F", "I"]
# E/W = pycodestyle, F = pyflakes, I = isort (only if the project used isort)
```

Carry over the flake8 ignores, **except codes ruff does not have**: `W503`, `W504`, `E121`, `E123`, `E126`, `E133` and other unimplemented codes make every ruff run fail with `Unknown rule selector` (exit 2). Drop them; ruff has no such check to ignore. Test each doubtful code with `uvx ruff rule <CODE>`.

### Step 3: Update .pre-commit-config.yaml

Remove `pycqa/flake8`, `PyCQA/isort`, and any flake8 plugin repos. Add or extend the ruff pre-commit block:

```yaml
- repo: https://github.com/astral-sh/ruff-pre-commit
  rev: v0.17.8
  hooks:
    - id: ruff-check
      args: [--fix]
    - id: ruff-format  # include if also migrating from black
```

An existing `id: ruff` is a legacy alias of `ruff-check` and still works.

### Step 4: Update pyproject.toml

1. Remove `[tool.flake8]` and `[tool.isort]` sections.
2. Add/merge `[tool.ruff]`, `[tool.ruff.lint]`, and `[tool.ruff.lint.isort]` sections with converted config.
3. Remove `flake8*` and `isort` from the dependency group that lists them. Name only packages that are in the group: one missing name makes `uv remove` exit 2 and remove nothing.
   ```bash
   uv remove --dev flake8 flake8-bugbear isort     # or --group lint
   ```

### Step 5: Remove other config files

- `git rm .flake8`, `git rm .isort.cfg` (config is now in `pyproject.toml`)
- `setup.cfg`, `tox.ini` → remove only the `[flake8]`/`[isort]` sections

### Step 6: Verify migration

Run the new hook to confirm it works:

```bash
pre-commit run ruff-check --all-files
```

Note any new lint errors introduced by ruff's stricter defaults. Decide whether to:
- Fix them immediately
- Add temporary ignore rules in `[tool.ruff.lint] ignore`
- Accept them as a follow-up

### Step 7: Report

Print a summary:

```
flake8/isort → ruff migration complete
========================================
.pre-commit-config.yaml   UPDATED (removed flake8/isort hooks, added ruff hook)
pyproject.toml            UPDATED ([tool.flake8]+[tool.isort] → [tool.ruff.lint])
.flake8                   DELETED / NOT FOUND
setup.cfg                 UPDATED (removed [flake8]/[isort] sections) / NOT FOUND

Note: Ruff may surface new lint errors not caught by flake8. Review with:
  uvx ruff check . --statistics

Files to stage (`git rm` already staged the deletions):
  git add .pre-commit-config.yaml pyproject.toml <each edited file>
```

`git add` fails and stages nothing when one named path does not exist, so list only files you changed.

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Audit only | `/migration-patterns:flake8-to-ruff --check-only` |
| Apply migration | `/migration-patterns:flake8-to-ruff --fix` |
| Verify after migration | `pre-commit run ruff-check --all-files` |
| Check with specific rules | `uvx ruff check . --select E,W,F,I` |

## Quick Reference

| Item | Value |
|------|-------|
| ruff rule docs | https://docs.astral.sh/ruff/rules/ |
| isort equivalent | select `"I"` in ruff |
| pep8-naming equivalent | select `"N"` in ruff |
| Config section | `[tool.ruff.lint]` and `[tool.ruff.lint.isort]` |

## See Also

- `/migration-patterns:black-to-ruff-format` — Migrate black to ruff format
- `/migration-patterns:mypy-to-ty` — Migrate mypy to ty
- `/configure:repo` — End-to-end repo config driver
