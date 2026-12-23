---
name: mypy-to-ty
description: "Migrate Python type checking from mypy to ty (Astral). Use when mirrors-mypy is in .pre-commit-config.yaml or [tool.mypy] config exists."
allowed-tools: Read, Write, Edit, Glob, Grep, Bash(find *), Bash(git rm mypy.ini), Bash(git rm .mypy.ini), Bash(git add *), Bash(uv remove *), Bash(pre-commit *), Bash(uvx ty *), AskUserQuestion, TodoWrite
model: sonnet
effort: medium
args: "[--check-only] [--fix]"
argument-hint: "[--check-only] [--fix]"
created: 2026-04-14
modified: 2026-12-23
reviewed: 2026-12-23
---

# /migration-patterns:mypy-to-ty

Migrate from mypy to [ty](https://github.com/astral-sh/ty) — Astral's new fast Python type checker. Replaces the `mirrors-mypy` pre-commit hook with the official `ty-pre-commit` hook, translates the mypy config to `[tool.ty.*]`, and removes `mypy.ini`.

## When to Use This Skill

| Use this skill when... | Keep mypy when... |
|------------------------|-------------------|
| `.pre-commit-config.yaml` contains `mirrors-mypy` | You rely on a mypy plugin: ty has no plugin system, only [built-in support for a few libraries](https://docs.astral.sh/ty/features/third-party/) |
| `[tool.mypy]` section exists in `pyproject.toml` | CI pipeline depends on mypy-specific exit codes |
| You want faster type checking (ty is written in Rust) | Project uses mypy daemon (`dmypy`) for incremental checks |
| Repo uses uv and the astral stack already | Team prefers mypy's error message format |

## Context

- Pre-commit config: !`find . -maxdepth 1 -name '.pre-commit-config.yaml'`
- pyproject.toml: !`find . -maxdepth 1 -name 'pyproject.toml'`
- Other mypy config: !`find . -maxdepth 1 \( -name 'mypy.ini' -o -name '.mypy.ini' -o -name 'setup.cfg' \)`
- Existing ty.toml: !`find . -maxdepth 1 -name 'ty.toml'`
- uv lockfile: !`find . -maxdepth 1 -name 'uv.lock'`

## Parameters

| Parameter | Description |
|-----------|-------------|
| `--check-only` | Report what would change without modifying files |
| `--fix` | Apply migration automatically |

## Execution

Execute this mypy-to-ty migration:

### Step 1: Audit current mypy configuration

1. Read `.pre-commit-config.yaml` and locate any `mirrors-mypy` or `mypy` entries.
2. Read `pyproject.toml` and extract the `[tool.mypy]` section and every `[[tool.mypy.overrides]]`.
3. Read `mypy.ini`, `.mypy.ini` and the `[mypy]` / `[mypy-<module>]` sections of `setup.cfg`. mypy uses the first of `mypy.ini`, `.mypy.ini`, `pyproject.toml`, `setup.cfg` that has mypy settings; that one is the config to translate.
4. Report findings:
   ```
   mypy → ty migration audit
   ==========================
   pre-commit hook:   mirrors-mypy found at rev <rev>
   pyproject.toml:    [tool.mypy] section found (N lines)
   mypy.ini:          FOUND / NOT FOUND
   uv.lock:           EXISTS / MISSING
   ```
   If `--check-only`, stop here.

### Step 2: Update .pre-commit-config.yaml

Remove the `mirrors-mypy` repo block. Add the [official ty hook](https://github.com/astral-sh/ty-pre-commit):

```yaml
- repo: https://github.com/astral-sh/ty-pre-commit
  rev: v1.5.0
  hooks:
    - id: ty
```

The hook runs uv's preview `check` command, which resolves the project's own dependencies, so drop the stub packages that `mirrors-mypy` listed under `additional_dependencies` and add them to the project instead (`uv add --dev types-PyYAML`). It can create or update `uv.lock` and `.venv`; add `args: [--isolated]` to prevent that.

If an `entry: mypy` hook in a non-mirrors-mypy repo exists, replace it similarly.

### Step 3: Translate the mypy config to [tool.ty.*] in pyproject.toml

ty's settings are not mypy's renamed: `[tool.ty]` holds only sub-tables, and an unknown key (`strict`, `python-version`, `disallow-untyped-defs` directly under `[tool.ty]`) makes ty exit 2 without checking anything. Convert key by key:

| mypy key | Replacement |
|----------|-------------|
| `python_version` | Drop it when `requires-python` is set (ty uses its lower bound); else `python-version` in `[tool.ty.environment]` |
| `strict` | No equivalent flag; ty's defaults are already strict. Add the rules in the TOML example |
| `warn_return_any` | `unsound-return = "error"` in `[tool.ty.rules]` |
| `disallow_any_generics` | `missing-type-argument = "error"` in `[tool.ty.rules]` |
| `disallow_untyped_decorators` | `dynamic-function-decorator-return = "error"` in `[tool.ty.rules]` |
| `warn_unused_ignores` | `unused-type-ignore-comment` in `[tool.ty.rules]` |
| `disallow_untyped_defs`, `disallow_incomplete_defs` | Ruff: add `"ANN"` to `[tool.ruff.lint] extend-select` |
| `check_untyped_defs` | Drop; ty always checks unannotated functions |
| `ignore_missing_imports` | `allowed-unresolved-imports` in `[tool.ty.analysis]`, only for modules ty still reports |
| `disable_error_code` | `<rule> = "ignore"` in `[tool.ty.rules]` |
| `exclude` (regex) | `exclude` in `[tool.ty.src]`, rewritten as gitignore-style globs |
| `plugins` | No equivalent; report it |
| Per-module `[[tool.mypy.overrides]]` (`module = "a.b.*"`) | `[[tool.ty.overrides]]` with file globs in `include` and a `rules` sub-table |

For any other key or error code, look up the row in ty's [mypy mapping table](https://docs.astral.sh/ty/coming-from-mypy-or-pyright/).

```toml
[tool.ty.src]
exclude = ["tests/fixtures"]

[tool.ty.rules]
# approximates mypy --strict
dynamic-function-decorator-return = "error"
missing-type-argument = "error"
possibly-unresolved-reference = "warn"
unsound-return = "error"

[[tool.ty.overrides]]
include = ["legacy/**"]

[tool.ty.overrides.rules]
all = "ignore"
```

Remove `[tool.mypy]` and every `[[tool.mypy.overrides]]`. If the repo has a `ty.toml`, write the settings there without the `tool.ty` prefix, because `ty.toml` takes precedence over `pyproject.toml`.

Existing suppressions carry over only in part: a bare `# type: ignore` still silences ty, but one with a mypy code (`# type: ignore[arg-type]`) does not. Rewrite those that are still needed as `# ty: ignore[<rule>]`, or as `# type: ignore[arg-type, ty:invalid-argument-type]` while both checkers run.

### Step 4: Remove the old config files

Once its content is translated, run `git rm mypy.ini` (or `git rm .mypy.ini`). In `setup.cfg`, delete only the `[mypy*]` sections.

### Step 5: Remove mypy from dependencies

If `mypy` appears in `pyproject.toml`, remove it from the group that lists it:

```bash
uv remove --dev mypy            # [dependency-groups] dev
uv remove --group lint mypy     # any other group
```

`uv remove` exits 2 when the package is not in the named group; read the hint it prints. If not using uv, note it for manual removal.

### Step 6: Verify migration

Run the new hook to confirm it works:

```bash
pre-commit run ty --all-files
```

If it exits 0, the migration is complete. Exit 2 is a config error: fix the key it names. On exit 1:
- Summarize ty errors
- Suggest addressing them before committing, or `uvx ty check --add-ignore` to record the existing ones as `# ty: ignore[<rule>]` comments

### Step 7: Report

Print a summary of all changes made and list files to commit:

```
Migration complete: mypy → ty
===============================
.pre-commit-config.yaml   UPDATED (removed mirrors-mypy, added ty-pre-commit)
pyproject.toml            UPDATED ([tool.mypy] → [tool.ty.*])
mypy.ini                  DELETED / NOT FOUND

Manual review needed:
  - <each mypy option or plugin with no ty equivalent>

Files to stage:
  git add .pre-commit-config.yaml pyproject.toml uv.lock
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Audit only | `/migration-patterns:mypy-to-ty --check-only` |
| Apply migration | `/migration-patterns:mypy-to-ty --fix` |
| Verify after migration | `pre-commit run ty --all-files` |
| Test ty directly | `uvx ty check` |
| One line per error | `uvx ty check --output-format concise` |

## Quick Reference

| Item | Value |
|------|-------|
| Migration guide | https://docs.astral.sh/ty/coming-from-mypy-or-pyright/ |
| Pre-commit hook | `id: ty` in `astral-sh/ty-pre-commit` |
| Config sections | `[tool.ty.environment]`, `.src`, `.rules`, `.analysis`, `[[tool.ty.overrides]]` |
| Missing annotations | Not a ty check; Ruff's `ANN` rules |

## See Also

- `/migration-patterns:black-to-ruff-format` — Migrate from black to ruff format
- `/migration-patterns:flake8-to-ruff` — Migrate flake8/isort to ruff
- `/configure:repo` — End-to-end repo config driver
