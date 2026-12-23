---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: uv-python-versions
description: Install and manage Python interpreter versions with uv. Use when the user mentions installing Python versions, .python-version, uv python, or managing CPython/PyPy.
user-invocable: false
allowed-tools: Bash(uv python install), Bash(uv python list *), Bash(uv python find *), Bash(uv python dir *), Bash(uv venv *), Bash(uv init *), Read, Grep, Glob
---

# UV Python Version Management

Quick reference for installing and managing Python interpreter versions with UV.

## When to Use This Skill

| Use this skill when... | Use a focused sibling instead when... |
|---|---|
| Installing a specific CPython or PyPy interpreter with `uv python install` | Adding a Python library to a project — use uv-project-management |
| Pinning a project to a Python version via `.python-version` or `requires-python` | Installing a global Python CLI tool — use uv-tool-management |
| Switching between multiple installed interpreters for testing | Running a script with auto-managed Python — use uv-run |

## When This Skill Applies

- Installing specific Python versions
- Switching between multiple Python versions
- Pinning Python versions for projects
- Managing CPython and PyPy interpreters
- Finding and listing installed Python versions

## Quick Reference

### Installing Python Versions

```bash
# Install latest Python
uv python install

# Install specific version
uv python install 3.11
uv python install 3.12
uv python install 3.10 3.11 3.12

# Install exact version
uv python install 3.11.5
uv python install cpython@3.11.5

# Install PyPy
uv python install pypy@3.11
```

### Upgrading and Uninstalling

```bash
uv python upgrade 3.12       # install the newest 3.12 patch release
uv python upgrade            # every managed minor version
uv python uninstall 3.11.5
```

`uv python install 3.12` leaves an already installed older 3.12 patch alone.

### Listing Python Versions

```bash
# Installed versions, plus the newest downloadable patch of each minor
uv python list

# List only installed versions
uv python list --only-installed

# Every patch release, or one implementation
uv python list --all-versions 3.12
uv python list pypy
```

### Pinning Python Versions

```bash
# Pin version for current project
uv python pin 3.11
uv python pin 3.12.1

# Pin PyPy
uv python pin pypy@3.11

# Default for directories with no pin of their own
uv python pin --global 3.13
```

`pin` writes `.python-version` and exits 2 when the version is outside the
project's `requires-python`.

### Finding Python Interpreters

```bash
# The interpreter uv would use here (a project's .venv first)
uv python find

# Find specific version
uv python find 3.11
uv python find 3.12

# Find PyPy
uv python find pypy
uv python find pypy@3.11
```

`find` never downloads: it exits 2 when nothing installed matches. `uv run`,
`uv venv` and `uv sync` do download.

### Using Specific Python Versions

```bash
# In project commands
uv run --python 3.11 script.py
uv run --python 3.12 pytest

# Creating virtual environments
uv venv --python 3.11
uv venv --python 3.10 .venv-py310

# Initializing projects
uv init --python 3.12 my-project
```

## How uv Picks a Python

**Which version** is requested, first match wins:

1. `--python` on the command line, or `UV_PYTHON`
2. `.python-version` in the directory or a parent, up to the project root
3. `requires-python` in `pyproject.toml`

**Where** that version is taken from:

1. The project's or active virtual environment, when it satisfies the request
2. uv-managed installations, newest first
3. `python`, `python3`, `python3.x` on `PATH` (first compatible, not newest)
4. A managed download

`--managed-python` skips step 3, `--no-managed-python` skips 2 and 4, and
`UV_PYTHON_DOWNLOADS=never` disables only the download.

## Version Pinning

### .python-version File

```bash
# Pin creates this file
uv python pin 3.11

# File contents
3.11

# Exact version
uv python pin 3.11.5
```

### pyproject.toml

```toml
[project]
requires-python = ">=3.11"

# UV respects this constraint
```

## Integration with Projects

### Project Initialization

```bash
# Initialize with specific Python
uv init --python 3.11 my-project

# Generates .python-version
cat .python-version
# 3.11
```

### Running Commands

```bash
# Use project's pinned Python
uv run python script.py

# Override with specific version
uv run --python 3.12 script.py

# Use system Python
uv run --python python3 script.py
```

## Multi-Version Testing

```bash
uv run --isolated --python 3.11 pytest
uv run --isolated --python 3.12 pytest
```

`--isolated` uses a throwaway environment. Without it each run deletes the
project's `.venv` and recreates it for the other version.

## Key Features

- **Fast downloads**: Parallel downloads with caching
- **Automatic**: Downloads versions on-demand
- **Isolated**: UV-managed versions don't conflict with system Python
- **Portable**: Uses standalone Python distributions
- **Cross-platform**: Works on Linux, macOS, and Windows

## See Also

- `uv-project-management` - Using pinned Python versions in projects
- `uv-workspaces` - Python versions in monorepos
- `python-testing` - Testing across multiple Python versions

## References

- Official docs: https://docs.astral.sh/uv/guides/install-python/
- Python standalone builds: https://github.com/astral-sh/python-build-standalone
- Detailed guide: See REFERENCE.md in this skill directory
