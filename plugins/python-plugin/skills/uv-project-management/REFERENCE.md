# UV Project Management - Comprehensive Reference

Complete guide to UV project lifecycle and dependency management.

## Table of Contents

1. [Project Initialization](#project-initialization)
2. [Dependency Management](#dependency-management)
3. [Lockfile Operations](#lockfile-operations)
4. [Environment Synchronization](#environment-synchronization)
5. [Running Scripts](#running-scripts)
6. [Configuration](#configuration)
7. [Common Workflows](#common-workflows)
8. [Troubleshooting](#troubleshooting)
9. [Best Practices](#best-practices)
10. [Migration Guides](#migration-guides)

---

## Project Initialization

### Creating New Projects

```bash
# Basic project initialization
uv init my-project

# Initialize in existing directory
cd existing-project   # Must not contain a pyproject.toml
uv init

# Specify Python version
uv init --python 3.11 my-app
uv init --python 3.12 my-app

# Initialize application (default: src layout and a command)
uv init --app my-application

# Initialize library (src layout and a py.typed marker, no command)
uv init --lib my-library
```

### Generated Project Structure

**Application (default):**
```
my-project/
├── .git/, .gitignore    # Unless already inside a repository
├── .python-version
├── pyproject.toml
├── README.md
└── src/
    └── my_project/
        └── __init__.py  # Defines main(), the [project.scripts] entry
```

**Library:**
```
my-library/
├── .git/, .gitignore
├── .python-version
├── pyproject.toml
├── README.md
└── src/
    └── my_library/
        ├── __init__.py
        └── py.typed
```

Older uv releases default to a flat `main.py` without a build system; run `uv init --help` to see
which flags the installed version has.

### Initial pyproject.toml

```toml
[project]
name = "my-project"
version = "0.1.0"
description = "Add your description here"
readme = "README.md"
requires-python = ">=3.11"
dependencies = []

[project.scripts]
my-project = "my_project:main"

[build-system]
requires = ["uv_build>=0.14.0,<0.15.0"]
build-backend = "uv_build"
```

---

## Dependency Management

### Adding Dependencies

**Basic Addition:**
```bash
# Add single package (latest version)
uv add requests

# Add with version constraint
uv add 'flask>=2.0'
uv add 'django>=4.0,<5.0'
uv add 'requests==2.31.0'

# Add multiple packages
uv add httpx aiohttp requests
```

**Development Dependencies:**
```bash
# Add to dev dependencies
uv add --dev pytest
uv add --dev pytest pytest-cov black ruff ty
```

**Dependency Groups:**
```bash
# Add to named group
uv add --group docs sphinx sphinx-rtd-theme
uv add --group test pytest pytest-asyncio

# Groups are defined in pyproject.toml:
# [dependency-groups]
# docs = ["sphinx>=7.0", "sphinx-rtd-theme"]
# test = ["pytest>=7.0", "pytest-asyncio"]
```

**Extras (Optional Features):**
```bash
# Install package with extras
uv add 'fastapi[all]'
uv add 'mkdocs[i18n]'
uv add 'sqlalchemy[postgresql,mypy]'
```

### Removing Dependencies

```bash
# Remove single dependency
uv remove requests

# Remove multiple dependencies
uv remove flask requests django

# Remove from specific group (required: a bare remove reads project.dependencies only)
uv remove --group docs sphinx
```

### Migrating from requirements.txt

```bash
# Add all requirements
uv add -r requirements.txt

# Add dev requirements
uv add --dev -r requirements-dev.txt

# Add optional group
uv add --group test -r requirements-test.txt
```

### Updating pyproject.toml Manually

After manual edits to `pyproject.toml`, synchronize:

```bash
# Update lockfile and install
uv sync

# Just update lockfile
uv lock
```

**Example pyproject.toml with dependencies:**
```toml
[project]
dependencies = [
    "fastapi>=0.110.0",
    "uvicorn[standard]>=0.27.0",
    "pydantic>=2.0.0",
    "sqlalchemy>=2.0.0",
]

[dependency-groups]
dev = [
    "pytest>=7.4.0",
    "pytest-asyncio>=0.21.0",
    "ruff>=0.1.0",
    "ty>=0.0.10",
]
docs = [
    "mkdocs-material>=9.0.0",
    "mkdocstrings[python]>=0.24.0",
]
```

---

## Lockfile Operations

### Understanding uv.lock

The `uv.lock` file:
- **Pins exact versions** of all dependencies (direct and transitive)
- **Ensures reproducibility** across environments
- **Tracks package hashes** for security
- **Auto-generated** - use uv commands to update
- **Should be committed** to version control

### Creating and Updating Lockfiles

```bash
# Create or update lockfile
uv lock

# Update specific package
uv lock --upgrade-package requests

# Update multiple packages
uv lock --upgrade-package requests --upgrade-package flask

# Upgrade all dependencies
uv lock --upgrade
```

`uv lock` never installs anything; `uv sync` does.

### Lockfile Behavior

| Command | Lockfile out of date | Installs |
|---------|----------------------|----------|
| `uv lock --check` (same as `--locked`) | Error | No |
| `uv sync --locked` | Error | Yes |
| `uv sync --frozen` | Not detected: installs the old lock | Yes |

### Lockfile in CI/CD

**Recommended CI approach:** one step that verifies the lockfile and installs from it:

```yaml
- name: Install dependencies
  run: uv sync --locked
```

Use `--frozen` where the lockfile was already checked, or where the project files it is checked
against are absent (a Docker dependency layer).

---

## Environment Synchronization

### sync Command

The `uv sync` command:
1. Reads `uv.lock` (creating it if needed)
2. Creates or updates `.venv/`
3. Installs all locked dependencies
4. Removes packages not in lockfile

```bash
# Standard sync (default behavior)
uv sync

# Sync from the lockfile as it is, without checking it
uv sync --frozen

# Error if lockfile needs update
uv sync --locked

# Add groups to the default set (project + dev)
uv sync --group docs
uv sync --group docs --group test

# Only one group, without the project
uv sync --only-group docs

# Sync without dev dependencies
uv sync --no-dev

# Sync and include all groups
uv sync --all-groups
```

### Virtual Environment Management

UV automatically manages virtual environments:

```bash
# Environment created at
.venv/

# Activate manually (optional)
source .venv/bin/activate  # Unix
.venv\Scripts\activate     # Windows

# Deactivate
deactivate
```

**UV handles activation automatically** with `uv run`, so manual activation is rarely needed.

### Clean Reinstall

```bash
# Remove virtual environment
rm -rf .venv

# Recreate from lockfile
uv sync
```

---

## Running Scripts

For running Python scripts, see the **uv-run** skill which covers:
- `uv run script.py` - Direct script execution
- `uv run --with pkg script.py` - Temporary dependencies
- PEP 723 inline script dependencies
- Shebang patterns for executable scripts

---

## Configuration

### pyproject.toml Structure

```toml
[project]
name = "my-project"
version = "0.1.0"
description = "Project description"
readme = "README.md"
requires-python = ">=3.11"
license = "MIT"
authors = [
    {name = "Your Name", email = "you@example.com"}
]
keywords = ["python", "package"]
classifiers = [
    "Programming Language :: Python :: 3",
]

# Core dependencies
dependencies = [
    "fastapi>=0.110.0",
    "uvicorn[standard]>=0.27.0",
]

# Entry points
[project.scripts]
my-cli = "my_project.cli:main"

# Optional features that users can install (my-project[postgres])
[project.optional-dependencies]
postgres = ["psycopg>=3.1"]

# Development-only dependencies, not published
[dependency-groups]
dev = ["pytest>=7.0", "ruff>=0.1"]
docs = ["mkdocs-material>=9.0"]
```

`[tool.uv] dev-dependencies` is the deprecated predecessor of `[dependency-groups] dev`.

### UV Configuration Options

```toml
[tool.uv]
required-version = ">=0.14"            # uv itself; Python goes in requires-python
default-groups = ["dev", "docs"]       # Installed by uv sync/run; each must exist
no-build-package = ["numpy", "scipy"]  # Wheels only for these
no-binary-package = ["pillow"]         # Build these from source
cache-dir = "./.uv-cache"

# Extra index; PyPI stays the default
[[tool.uv.index]]
name = "internal"
url = "https://pypi.internal.example.com/simple"
```

`no-build` and `no-binary` are booleans that apply to every package. An unknown key in `[tool.uv]`
produces only a warning, so check the output after an edit.

---

## Common Workflows

### Starting a New Web Application

```bash
# Initialize project
uv init my-api && cd my-api

# Add framework and dependencies
uv add fastapi 'uvicorn[standard]' pydantic sqlalchemy

# Add development tools
uv add --dev pytest pytest-asyncio pytest-cov ruff ty

# Add documentation
uv add --group docs mkdocs-material mkdocstrings

# Run development server
uv run uvicorn my_api.main:app --reload
```

### Daily Development Workflow

```bash
# Pull latest changes
git pull

# Sync dependencies
uv sync

# Run tests
uv run pytest

# Run linter
uv run ruff check

# Run type checker
uv run ty check src/
```

### Updating Dependencies

```bash
# Check for updates
uv lock --upgrade --dry-run

# Update specific package
uv lock --upgrade-package fastapi
uv sync

# Update all packages
uv lock --upgrade
uv sync

# Verify tests still pass
uv run pytest
```

### Preparing for Production

```bash
# Lock dependencies
uv lock

# Verify lockfile is valid
uv sync --locked

# Run full test suite
uv run pytest

# Commit lockfile
git add uv.lock pyproject.toml
git commit -m "chore: update dependencies"
```

### CI/CD Pipeline

```yaml
name: CI

on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4.4.0

      - name: Install UV
        uses: astral-sh/setup-uv@v1.0.7

      - name: Install dependencies
        run: uv sync --locked

      - name: Run tests
        run: uv run pytest

      - name: Run linter
        run: uv run ruff check

      - name: Type check
        run: uv run ty check src/ --no-progress
```

---

## Troubleshooting

### Common Issues

**Issue: `uv.lock` out of date**
```bash
# Solution: Regenerate lockfile
uv lock
```

**Issue: Dependency conflicts**
```bash
# Check resolution
uv lock --verbose

# Try upgrading conflicting packages
uv lock --upgrade-package problematic-package
```

**Issue: Virtual environment corrupted**
```bash
# Recreate environment
rm -rf .venv
uv sync
```

**Issue: Package not found**
```bash
# Check package name and version
uv add 'package-name>=1.0'

# Try explicit index
uv add --index internal=https://pypi.internal.example.com/simple package-name
```

**Issue: Slow dependency resolution**
```bash
# Use existing lockfile
uv sync --frozen

# Rule out a bad cache entry
uv cache clean package-name
uv sync
```

### Debugging

```bash
# Verbose output
uv add requests --verbose

# Very verbose (includes HTTP)
uv sync -vv

# Check environment
uv run python -c "import sys; print(sys.executable)"
uv run python -c "import requests; print(requests.__version__)"
```

### Cache Management

```bash
# Show cache location
uv cache dir

# Clear cache
uv cache clean

# Show cache size
du -sh $(uv cache dir)
```

---

## Best Practices

### 1. Commit Lock Files

**Always commit `uv.lock`** to version control:
```bash
git add uv.lock pyproject.toml
git commit -m "chore: update dependencies"
```

### 2. Use Dependency Groups

Keep development tools in `[dependency-groups]`. `[project.optional-dependencies]` is published
metadata, for features your users install:

```toml
[dependency-groups]
dev = ["pytest", "ruff", "ty"]
docs = ["mkdocs-material"]
```

### 3. Pin Python Version

Specify required Python version:
```toml
[project]
requires-python = ">=3.11"
```

Or pin exact version:
```bash
uv python pin 3.11
```

### 4. Use Version Constraints

```toml
dependencies = [
    "fastapi>=0.110.0,<1.0.0",  # Allow minor updates
    "pydantic>=2.0.0,<3",        # Allow all 2.x versions
    "requests==2.31.0",          # Pin exact version (rare)
]
```

### 5. Separate Dev Dependencies

```toml
[dependency-groups]
dev = [
    "pytest>=7.4.0",
    "pytest-cov>=4.1.0",
    "ruff>=0.1.0",
]
```

### 6. Use `uv sync --locked` in CI

Installs the exact locked versions, and fails when `uv.lock` does not match `pyproject.toml`:
```yaml
- run: uv sync --locked
```

### 7. Regular Updates

```bash
# Weekly dependency updates
uv lock --upgrade
uv sync
uv run pytest
```

### 8. Document Custom Indexes

```toml
[[tool.uv.index]]
name = "corporate"                 # Corporate packages
url = "https://pypi.internal.example.com/simple"
explicit = true                    # Used only by packages that name it in [tool.uv.sources]
```

---

## Migration Guides

### From pip + requirements.txt

**Before (pip):**
```bash
pip install -r requirements.txt
pip install -r requirements-dev.txt
```

**After (UV):**
```bash
# One-time migration
uv init
uv add -r requirements.txt
uv add --dev -r requirements-dev.txt

# Delete old files
rm requirements.txt requirements-dev.txt

# Daily use
uv sync
uv run pytest
```

### From Poetry

**Before (Poetry):**
```bash
poetry install
poetry add requests
poetry run pytest
```

**After (UV):**
```bash
# One-time migration: converts [tool.poetry] in pyproject.toml, then locks
uvx migrate-to-uv
uv sync

# Daily use
uv add requests
uv run pytest
```

`uv init` refuses to run here, because `pyproject.toml` already exists.

### From Pipenv

**Before (Pipenv):**
```bash
pipenv install
pipenv install --dev pytest
pipenv run python script.py
```

**After (UV):**
```bash
# One-time migration: reads Pipfile and Pipfile.lock.
# A Pipfile has no project name, so set `name` in the result before locking.
uvx migrate-to-uv --skip-lock
uv lock

# Daily use
uv add --dev pytest
uv run python script.py
```

---

## Performance Tips

### 1. Use `--frozen` When Possible

Skip the lockfile check for faster installs:
```bash
uv sync --frozen
```

### 2. Leverage Cache

UV caches wheels and built packages:
```bash
# Cache location
uv cache dir

# In CI: drop what is cheap to download again before saving the cache
uv cache prune --ci
```

### 3. Parallelize CI Jobs

```yaml
strategy:
  matrix:
    python-version: ["3.11", "3.12"]
```

### 4. Use Wheels

uv prefers wheels. To fail instead of compiling a large source distribution, name the packages:
```toml
[tool.uv]
no-build-package = ["numpy", "scipy"]
```

`no-build = true` covers every package, local path dependencies included, so those stop installing.

---

## Advanced Topics

### Resolution Strategies

| `[tool.uv] resolution` | Picks |
|---|---|
| `"highest"` (default) | Newest compatible versions |
| `"lowest"` | Oldest compatible versions, direct and transitive |
| `"lowest-direct"` | Oldest for direct dependencies, newest for transitive ones |

### Private Package Indexes

```toml
[[tool.uv.index]]
name = "private"
url = "https://pypi.internal.example.com/simple"
```

Pass credentials through variables named after the index:
```bash
export UV_INDEX_PRIVATE_USERNAME="__token__"
export UV_INDEX_PRIVATE_PASSWORD="secret"
uv sync
```

uv does not expand `${VAR}` inside an index URL; it sends the text literally.

---

## Related Skills

- **uv-python-versions** - Installing and managing Python interpreters
- **uv-workspaces** - Monorepo and multi-package management
- **uv-advanced-dependencies** - Git, path, and constraint dependencies
- **uv-tool-management** - Global tool installation
- **python-testing** - Testing with pytest
- **python-code-quality** - Linting and formatting
- **python-packaging** - Building and publishing packages

---

## References

- **Official Documentation**: https://docs.astral.sh/uv/
- **GitHub Repository**: https://github.com/astral-sh/uv
- **PEP 723** (Inline Script Metadata): https://peps.python.org/pep-0723/
- **pyproject.toml Spec**: https://packaging.python.org/specifications/pyproject-toml/
