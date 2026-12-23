---
created: 2025-12-16
modified: 2026-12-22
reviewed: 2026-12-22
name: basedpyright-type-checking
description: Basedpyright static type checker for Python. Use when setting up type checking, configuring LSP, or comparing type checkers (basedpyright, pyright, mypy alternative).
user-invocable: false
allowed-tools: Bash(basedpyright *), Bash(uv run basedpyright *), Read, Grep, Glob
---

# Basedpyright Type Checking

Basedpyright is a fork of Pyright with additional features and stricter defaults, designed for maximum type safety and performance.

## When to Use This Skill

| Use this skill when... | Use another tool instead when... |
|------------------------|----------------------------------|
| Setting up type checking for Python | Formatting code (use ruff format) |
| Configuring strict type validation | Linting for style issues (use ruff check) |
| Comparing type checkers (basedpyright vs mypy) | Detecting unused code (use vulture/deadcode) |
| Setting up LSP for type-aware editor support | Running tests (use pytest) |

## Installation

### Via uv (Recommended)
```bash
# Install globally
uv tool install basedpyright

# Install as dev dependency
uv add --dev basedpyright

# Run with uv
uv run basedpyright
```

### Via pipx
```bash
pipx install basedpyright
```

## Basic Usage

```bash
# Check entire project
basedpyright

# Check specific files/directories
basedpyright src/ tests/

# Watch mode for development
basedpyright --watch

# Output JSON for tooling integration
basedpyright --outputjson

# Verbose diagnostics
basedpyright --verbose
```

## Configuration

### Minimal Strict Configuration (pyproject.toml)

```toml
[tool.basedpyright]
typeCheckingMode = "strict"
pythonVersion = "3.12"
include = ["src"]

# Rules that strict mode leaves off
reportUnusedCallResult = "error"
reportImplicitStringConcatenation = "error"
reportMissingSuperCall = "error"
reportUninitializedInstanceVariable = "error"
```

## Type Checking Modes

| Mode | Description | Use Case |
|------|-------------|----------|
| `off` | No type checking | Legacy code, migration start |
| `basic` | Basic type checking | Gradual typing adoption |
| `standard` | Standard strictness | Pyright's default |
| `strict` | Strict type checking | Type-safe codebases |
| `recommended` | Every rule on, the less severe ones as warnings; warnings also fail the run (`failOnWarnings`) | **basedpyright's default** when no mode is set |
| `all` | Every rule on, as errors | High-assurance systems |

### Adopting on an Existing Codebase

Baseline the current errors instead of lowering the mode. Only new errors are
then reported, and the file shrinks by itself as old ones are fixed:

```bash
basedpyright --writebaseline      # writes .basedpyright/baseline.json; commit it
```

## Choosing a Type Checker

| Factor | Basedpyright | Pyright | mypy |
|--------|-------------|---------|------|
| **Default mode** | `recommended` (all rules) | `standard` | Non-strict |
| **LSP Support** | Built-in | Built-in | None (dmypy is a daemon, not a language server) |
| **Baseline file** | Built-in | No | No |
| **Plugin System** | None | None | Yes |

**Choose Basedpyright** for stricter defaults, a baseline, and Pylance features outside VS Code.
**Choose Pyright** for Microsoft's official support and VS Code Pylance compatibility.
**Choose mypy** for extensive plugin ecosystem (django-stubs, pydantic-mypy).

## Inline Error Suppression

```python
result = unsafe_operation()  # pyright: ignore[reportUnknownVariableType]
```

- The comment is `# pyright: ignore[rule]`. `# basedpyright: ignore` is not
  recognised, and it covers one line, not a function body.
- `# type: ignore` is **off by default** (`enableTypeIgnoreComments = false`), so
  a codebase coming from mypy or pyright sees those errors again.
- `reportIgnoreCommentWithoutRule` flags an ignore that names no rule.

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick check | `basedpyright` |
| JSON output | `basedpyright --outputjson` |
| Watch mode | `basedpyright --watch` |
| CI check | `uv run basedpyright` |
| Errors only | `basedpyright --level error` |

## Quick Reference

| Flag | Description |
|------|-------------|
| `--watch` | Watch mode for development |
| `--outputjson` | JSON output for tooling |
| `--verbose` | Verbose diagnostics |
| `--pythonversion X.Y` | Override Python version |
| `--level <error\|warning>` | Minimum severity to report (not the checking mode, which is config-only) |
| `--writebaseline` | Record current errors in `.basedpyright/baseline.json` |

For detailed configuration options, LSP integration, migration guides, CI setup, and best practices, see [REFERENCE.md](REFERENCE.md).
