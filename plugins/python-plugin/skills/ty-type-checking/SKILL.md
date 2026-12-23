---
created: 2026-01-29
modified: 2026-12-23
reviewed: 2026-12-23
name: ty-type-checking
description: "ty: Astral's extremely fast Python type checker (mypy/Pyright alternative). Use when checking Python types or setting up type checking. Triggers: ty, mypy alternative."
user-invocable: false
allowed-tools: Bash(ty *), Bash(uv run ty *), Bash(uv *), Read, Edit, Write, Grep, Glob, TodoWrite
---

# ty Type Checking

Expert knowledge for using `ty` as an extremely fast Python type checker from Astral (creators of uv and ruff).

## When to Use This Skill

| Use this skill when... | Use basedpyright instead when... | Use mypy instead when... |
|------------------------|----------------------------------|--------------------------|
| Want fastest type checking (10-100x faster) | Need strictest defaults out of box | Need extensive plugin ecosystem |
| Using Astral toolchain (uv, ruff) | Want a pyright fork with extra checks | Have legacy mypy configuration |
| Need excellent diagnostics | Need Pylance compatibility | Require mypy-specific plugins |
| Want incremental/watch mode | Team prefers Pyright conventions | Need Django/Pydantic mypy plugins |
| Setting up new Python project | Already using basedpyright | Existing mypy expertise |

## Core Expertise

**ty Advantages**
- Extremely fast (10-100x faster than mypy and Pyright)
- Written in Rust for performance
- Best-in-class diagnostic messages inspired by Rust compiler
- Incremental analysis optimized for IDE workflows
- Built-in LSP for editor integration
- First-class intersection types
- Advanced type narrowing and reachability analysis
- Part of Astral ecosystem (uv, ruff)

## Installation

### Via uv (Recommended)

```bash
# Install globally as tool
uv tool install ty@latest

# Run without installing
uvx ty check

# Install as dev dependency
uv add --dev ty
```

### Via pip

```bash
pip install ty
```

### VS Code Extension

Install the `astral-sh.ty` extension from the VS Code marketplace.

## Basic Usage

### Type Checking

```bash
# Check current directory
ty check

# Check specific files or directories
ty check src/
ty check src/ tests/
ty check path/to/file.py
```

### Output Control

```bash
ty check --output-format concise   # one line per diagnostic (also: github, gitlab, junit, sarif)
ty check --no-progress             # no progress bars (CI logs)
ty check --verbose                 # debug: which files, environment and config are used
ty check --watch                   # recheck on change
```

### Exit Codes

| Code | Meaning |
|------|---------|
| 0 | No diagnostics |
| 1 | Any error **or warning** (`--exit-zero-on-warning` makes warnings pass) |
| 2 | Bad arguments or invalid configuration |

## Configuration

### pyproject.toml

```toml
[tool.ty.environment]
# Defaults to the lower bound of project.requires-python
python-version = "3.12"

[tool.ty.src]
# .gitignore'd files and directories such as .venv are excluded already
exclude = ["tests/fixtures/**"]

[tool.ty.rules]
# Severity: "error", "warn", or "ignore"; "all" sets every rule
index-out-of-bounds = "error"
possibly-unresolved-reference = "warn"
division-by-zero = "ignore"

# Different severities for some files
[[tool.ty.overrides]]
include = ["tests/**"]

[tool.ty.overrides.rules]
invalid-assignment = "warn"
```

A key directly under `[tool.ty]` such as `python-version` or `exclude` is an
unknown field and stops ty with exit code 2; a misspelled rule only warns
(`unknown-rule`). Rule names:
`ty explain rule <name>`, or <https://docs.astral.sh/ty/reference/rules/>.

### ty.toml (standalone)

```toml
# Same tables without the tool.ty prefix; takes precedence over pyproject.toml
[environment]
python-version = "3.12"

[src]
exclude = ["tests/fixtures/**"]

[rules]
possibly-unresolved-reference = "warn"
```

### Configuration Hierarchy

1. Command-line arguments (highest priority)
2. `ty.toml` in the project
3. `[tool.ty]` in `pyproject.toml` (ignored when a `ty.toml` sits beside it)
4. User config: `~/.config/ty/ty.toml`, or `%APPDATA%\ty\ty.toml` on Windows
5. ty defaults (lowest priority)

### Suppressing One Diagnostic

```python
value = legacy_call()  # ty: ignore[invalid-assignment]
```

`ty check --add-ignore` adds these comments for every current diagnostic, which
gives an existing codebase a clean start. `# type: ignore` comments are respected too.

## CLI Options

### Core Options

| Flag | Description |
|------|-------------|
| `--python-version <X.Y>` | Python version to check against |
| `--python <PATH>` | Interpreter or virtual environment to resolve third-party imports from |
| `--project <PATH>` | Run within given project directory |
| `--config <KEY=VALUE>` | Override one TOML setting |
| `--config-file <PATH>` | Use this `ty.toml` |
| `--output-format <FORMAT>` | `full`, `concise`, `github`, `gitlab`, `junit`, `sarif` |
| `--fix` | Apply available fixes |
| `--no-progress` | Hide progress bars |

### Rule Configuration

| Flag | Description |
|------|-------------|
| `--error <RULE>` | Treat rule as error severity |
| `--warn <RULE>` | Treat rule as warning severity |
| `--ignore <RULE>` | Ignore rule completely |

### File Selection

| Flag | Description |
|------|-------------|
| `--exclude <PATTERN>` | Glob patterns for files to exclude |
| `--respect-ignore-files` | Respect .gitignore (default) |
| `--no-respect-ignore-files` | Ignore .gitignore files |

## Editor Integration

### VS Code

1. Install extension: `astral-sh.ty`
2. ty provides LSP with:
   - Real-time type checking
   - Go to Definition
   - Auto-complete with type hints
   - Auto-import suggestions
   - Rename symbol
   - Inlay hints
   - Semantic highlighting

### Neovim

```lua
-- Neovim 0.11+ with nvim-lspconfig installed
vim.lsp.enable('ty')
```

### PyCharm

Built in since 2025.3: **Settings → Python → Tools → External Tools** (2026.2+), or
**Settings → Python → Tools → ty** before that.

## CI Integration

### GitHub Actions

```yaml
name: Type Check

on: [push, pull_request]

jobs:
  type-check:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4.4.0

      - name: Install uv
        uses: astral-sh/setup-uv@v2.1.2
        with:
          enable-cache: true

      - name: Run ty
        run: |
          uv sync --locked
          uv run ty check --no-progress --output-format github
```

Run ty inside the project environment. `uvx ty check` in a job that has not
synced the project reports every third-party import as unresolved.

### Pre-commit Hook

```yaml
# .pre-commit-config.yaml
repos:
  - repo: https://github.com/astral-sh/ty-pre-commit
    rev: v1.5.0
    hooks:
      - id: ty
```

The hook is in `ty-pre-commit`; the `ty` repository has no hook file. It checks
the whole project on every commit, not only the staged files.

### GitLab CI

```yaml
ty-check:
  stage: test
  image: python:3.12
  before_script:
    - pip install ty -e .
  script:
    - ty check --no-progress --output-format gitlab > ty-report.json
  artifacts:
    when: always
    reports:
      codequality: ty-report.json
```

## Common Patterns

### Quick Type Check

```bash
# Fast check of current project
ty check

# Check specific module
ty check src/api/

# Check against another Python version
ty check --python-version 3.11
```

### Configuring Rule Severity

```bash
# Make specific rules errors
ty check --error index-out-of-bounds --error possibly-unresolved-reference

# Ignore noisy rules
ty check --ignore possibly-missing-import

# Everything off except one rule (audit a single problem)
ty check --ignore all --error import-not-found
```

### Excluding Files

```bash
# Exclude test fixtures
ty check --exclude "tests/fixtures/**"

# Exclude multiple patterns
ty check --exclude "**/*_test.py" --exclude "**/conftest.py"

# Don't respect .gitignore
ty check --no-respect-ignore-files
```

## Comparison with Other Type Checkers

### Performance

| Type Checker | Relative Speed | Notes |
|--------------|----------------|-------|
| ty | 1x (baseline) | Fastest, Rust-based |
| Pyright | 10-60x slower | Good performance |
| mypy | 10-100x slower | Slower but mature |

In editor (after file edit):
- ty: ~5ms to recompute diagnostics
- Pyright: ~400ms
- mypy: Several seconds

### Feature Comparison

| Feature | ty | basedpyright | mypy |
|---------|----|--------------| -----|
| Speed | Fastest | Fast | Moderate |
| LSP | Built-in | Built-in | dmypy |
| Diagnostics | Excellent | Good | Basic |
| Plugin system | Limited | Limited | Extensive |
| Intersection types | First-class | Partial | Limited |
| Ecosystem | Astral (uv, ruff) | Community fork of Microsoft's Pyright | Standalone |

## Migration

### From mypy

```toml
# Before
[tool.mypy]
python_version = "3.12"
warn_unused_ignores = true
exclude = ["tests/fixtures/"]

# After
[tool.ty.environment]
python-version = "3.12"

[tool.ty.src]
exclude = ["tests/fixtures/**"]

[tool.ty.rules]
unused-ignore-comment = "warn"
unused-type-ignore-comment = "warn"
```

ty has no `strict` switch; raise individual rules, or start from `all = "warn"`
and lower the noisy ones. The full migration, including the pre-commit and CI
cutover, is `migration-patterns-plugin:mypy-to-ty`.

### From Pyright/basedpyright

`pythonVersion` maps to `[tool.ty.environment] python-version`, `exclude` to
`[tool.ty.src] exclude`, and the `report*` settings to `[tool.ty.rules]` entries.
`typeCheckingMode` has no equivalent.

## Best Practices

### 1. Use with Astral Toolchain

```bash
# Combine with uv and ruff for complete workflow
uv init my-project && cd my-project
uv add --dev ty ruff
uv run ty check
uv run ruff check --fix
```

### 2. Incremental Adoption

```bash
# Start by checking new code only
ty check src/new_module/

# Gradually expand coverage
ty check src/
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick check | `ty check` |
| Short output for an agent | `ty check --output-format concise` |
| CI check | `ty check --no-progress --output-format github` |
| Check module | `ty check src/module/` |
| Rule meaning | `ty explain rule invalid-assignment` |
| Another Python version | `ty check --python-version 3.11` |
| Exclude files | `ty check --exclude "tests/fixtures/**"` |

## See Also

- **basedpyright-type-checking** - Alternative type checker with stricter defaults
- **ruff-linting** - Fast linting from same ecosystem
- **ruff-formatting** - Fast formatting from same ecosystem
- **python-development** - General Python development patterns

## References

- Official docs: https://docs.astral.sh/ty/
- GitHub: https://github.com/astral-sh/ty
- Blog announcement: https://astral.sh/blog/ty
- Playground: https://play.ty.dev/
