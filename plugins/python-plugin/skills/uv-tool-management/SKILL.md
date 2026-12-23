---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: uv-tool-management
description: Install and manage global Python CLI tools with uv (pipx alternative). Use when the user mentions uv tool, uvx, installing CLI tools globally, or pipx replacement.
user-invocable: false
allowed-tools: Bash(uv tool install *), Bash(uv tool list *), Bash(uv tool upgrade *), Bash(uv tool uninstall *), Bash(uv tool dir *), Bash(uvx ruff *), Bash(uvx black *), Read, Grep, Glob
---

# UV Tool Management

Quick reference for installing and managing global Python tools with UV (pipx alternative).

## When to Use This Skill

| Use this skill when... | Use a focused sibling instead when... |
|---|---|
| Installing a global CLI tool (ruff, black, ipython) with `uv tool install` as a pipx replacement | Running a project script inside its venv — use uv-run |
| Running a one-off CLI invocation via `uvx tool` without installing | Adding the tool as a project dev dependency — use uv-project-management |
| Listing, upgrading, or uninstalling globally installed tools | Pinning the Python version a tool runs on — use uv-python-versions |

## When This Skill Applies

- Installing command-line tools globally (like pipx)
- Managing tool installations and updates
- Running tools ephemerally without installation
- Listing and removing installed tools
- Tool version management

## Quick Reference

### Installing Tools

```bash
# Install tool globally
uv tool install ruff
uv tool install black
uv tool install pytest

# Pin one version (upgrade then leaves it alone) or set a range
uv tool install ruff@0.17.8
uv tool install 'ruff>=0.17,<0.18'

# Install from Git
uv tool install git+https://github.com/astral-sh/ruff

# Install with extras
uv tool install 'mkdocs[i18n]'
uv tool install 'fastapi[all]'

# Add a plugin to the tool's environment (pipx inject)
uv tool install mkdocs --with mkdocs-material
```

### Running Tools

```bash
# Run without installing (ephemeral)
uvx pycowsay "hello world"
uvx ruff check .
uvx black --check .

# uvx is alias for:
uv tool run pycowsay "hello world"

# Run with specific version
uvx ruff@0.17.8 check .

# Command name differs from the package name
uvx --from build pyproject-build

# Run from Git
uvx --from git+https://github.com/user/project tool script.py
```

### Managing Tools

```bash
# List installed tools
uv tool list

# Update within the version range given at install time
uv tool upgrade ruff
uv tool upgrade --all

# Drop a pin and move to the newest release
uv tool install ruff@latest

# Remove tool
uv tool uninstall ruff

# Remove all tools
uv tool uninstall --all
```

### Tool Information

```bash
# Check tool version
ruff --version

# Where each tool and its executables live
uv tool list --show-paths

# Tools with a newer release
uv tool list --outdated
```

## uvx vs uv tool run

These commands are equivalent:

```bash
uvx ruff check .
uv tool run ruff check .
```

`uvx` is a convenient shorthand for ephemeral tool execution.

## Installation Locations

| | Linux and macOS | Show | Override |
|---|---|---|---|
| Tool environments | `~/.local/share/uv/tools/` | `uv tool dir` | `UV_TOOL_DIR` |
| Executables | `~/.local/bin/` | `uv tool dir --bin` | `UV_TOOL_BIN_DIR` |

macOS uses the same XDG paths, not `~/Library`. `uv tool update-shell` puts the
executables directory on `PATH`.

## Common Tools

```bash
# Code quality
uv tool install ruff
uv tool install black
uv tool install ty

# Documentation
uv tool install mkdocs
uv tool install sphinx

# Testing
uv tool install tox

# Publishing (uv build and uv publish cover most cases)
uv tool install twine

# Utilities
uv tool install httpie
uv tool install pipx
uv tool install cookiecutter
```

## UV Tool vs Project Dependencies

**Use `uv tool` for:**
- Command-line applications
- Global development tools
- Utilities used across projects

**Use `uv add` for:**
- Project-specific dependencies
- Libraries imported in code
- Tools that import the project: pytest, mypy, ty, sphinx, ipython. Installed as
  a tool they run in their own environment and cannot see the project's packages

```bash
# Global tool (any project)
uv tool install ruff

# Project dependency (one project)
uv add --dev ruff
```

## Tool Isolation

Each tool gets its own virtual environment:

```bash
# Each tool is isolated
~/.local/share/uv/tools/
├── ruff/           # Isolated environment for ruff
└── black/          # Isolated environment for black

# No dependency conflicts between tools
```

## Common Workflows

### Setup Development Tools

```bash
# Install common development tools globally
uv tool install ruff
uv tool install pre-commit
uv tool install httpie

# ruff, pre-commit and http are now available in any project
ruff check .
```

### One-Off Tool Usage

```bash
# Run without installing
uvx pycowsay "Temporary tool!"
uvx httpie https://api.github.com

# No cleanup needed
```

### Replace pipx

```bash
# Old (pipx)
pipx install black
pipx run pycowsay "hello"

# New (uv)
uv tool install black
uvx pycowsay "hello"
```

## Key Features

- **Fast**: 10-100x faster than pipx
- **Isolated**: Each tool in separate environment
- **Ephemeral**: Run tools without installation
- **Version control**: Pin tool versions
- **Git support**: Install from repositories

## See Also

- `uv-project-management` - Project-specific dependencies
- `uv-python-versions` - Python versions for tools
- `python-code-quality` - Using ruff, ty, black

## References

- Official docs: https://docs.astral.sh/uv/guides/tools/
- Detailed guide: See REFERENCE.md in this skill directory
