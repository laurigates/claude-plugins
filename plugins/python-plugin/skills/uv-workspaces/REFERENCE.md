# UV Workspaces - Comprehensive Reference

Complete guide to managing monorepo and multi-package projects with UV workspaces.

## Table of Contents

1. [Overview](#overview)
2. [Workspace Types](#workspace-types)
3. [Workspace Configuration](#workspace-configuration)
4. [Member Management](#member-management)
5. [Inter-Package Dependencies](#inter-package-dependencies)
6. [Source Inheritance](#source-inheritance)
7. [Dependency Resolution](#dependency-resolution)
8. [Syncing Workspaces](#syncing-workspaces)
9. [Building Packages](#building-packages)
10. [Testing Workspaces](#testing-workspaces)
11. [Docker Integration](#docker-integration)
12. [Common Patterns](#common-patterns)
13. [Troubleshooting](#troubleshooting)
14. [Best Practices](#best-practices)

---

## Overview

UV workspaces enable managing multiple related packages in a single repository (monorepo) with shared dependency resolution and a unified lockfile. Inspired by [Cargo workspaces](https://doc.rust-lang.org/cargo/reference/workspaces.html).

### Key Benefits

- **Single lockfile**: All packages use same dependency versions
- **Efficient development**: Workspace members are always editable
- **Consistent testing**: Test all packages together
- **Simplified CI/CD**: Build and deploy multiple packages in sync

### When to Use Workspaces

**Use workspaces for:**
- Monorepo with multiple Python packages
- Library with example applications
- Plugins/extensions architecture
- Shared internal packages

**Use path dependencies instead when:**
- Members have conflicting dependency requirements
- Members need separate virtual environments
- Packages are truly independent

---

## Workspace Types

### Standard Workspace

The root is both the workspace definition and a member:

```toml
# Root pyproject.toml
[project]
name = "my-workspace"
version = "0.1.0"
requires-python = ">=3.11"

[tool.uv.workspace]
members = ["packages/*"]
```

- Root is a workspace member
- `uv sync` defaults to syncing the root package only
- Root can have its own dependencies

### Virtual Workspace

The root is purely organizational — no `[project]` table:

```toml
# Root pyproject.toml — virtual workspace
[tool.uv.workspace]
members = ["packages/*"]
```

- Root is **not** a workspace member
- No root package to sync or build
- A bare `uv sync` or `uv run` covers all members; `--package` narrows it
- Common for monorepos where each package is independently versioned

### Choosing Between Types

| Scenario | Type |
|----------|------|
| Monorepo with a "main" app + libraries | Standard |
| Collection of independent packages | Virtual |
| Library with examples | Standard (library as root) |
| Microservices sharing utilities | Virtual |

---

## Workspace Configuration

### Root pyproject.toml

```toml
[tool.uv.workspace]
members = [
    "packages/*",
]

# Optional: exclude specific paths
exclude = [
    "packages/experimental/*",
    "packages/archived",
]
```

### Directory Structure

**Standard workspace layout:**
```
my-workspace/
├── pyproject.toml              # Workspace root
├── uv.lock                     # Shared lockfile
├── README.md
├── packages/
│   ├── core/
│   │   ├── pyproject.toml
│   │   ├── README.md
│   │   └── src/
│   │       └── my_core/
│   │           └── __init__.py
│   ├── api/
│   │   ├── pyproject.toml
│   │   └── src/
│   │       └── my_api/
│   │           └── __init__.py
│   └── cli/
│       ├── pyproject.toml
│       └── src/
│           └── my_cli/
│               └── __init__.py
├── apps/
│   └── web/
│       ├── pyproject.toml
│       └── src/
└── tools/
    └── scripts/
```

**Virtual workspace layout (flat):**
```
my-monorepo/
├── pyproject.toml              # Virtual root (no [project])
├── uv.lock
├── packages/
│   ├── service-a/
│   │   ├── pyproject.toml
│   │   └── src/
│   ├── service-b/
│   │   ├── pyproject.toml
│   │   └── src/
│   └── shared-lib/
│       ├── pyproject.toml
│       └── src/
```

### Member Discovery

```toml
[tool.uv.workspace]
members = [
    "packages/*",      # Glob: all direct children
    "tools/special",   # Explicit path
]

# Exclusions
exclude = [
    "packages/archived",
    "packages/experimental/*",
]
```

Every matched directory must contain a `pyproject.toml` file.

---

## Member Management

### Creating Workspace Members

```bash
# Create workspace root
mkdir my-workspace && cd my-workspace

# Create root config
cat > pyproject.toml << 'EOF'
[tool.uv.workspace]
members = ["packages/*"]
EOF

# Create members; the path is the directory, --name the package
uv init --lib packages/core --name my-core
uv init --lib packages/api --name my-api
```

`uv init` run inside `packages/core` with a name creates `packages/core/my-core` instead, so pass
the path from the root. A new member outside the existing globs is appended to `members`.

### Member pyproject.toml

```toml
[project]
name = "my-core"
version = "0.1.0"
description = "Core library"
requires-python = ">=3.11"
dependencies = [
    "pydantic>=2.0",
]

[dependency-groups]
dev = [
    "pytest>=7.0",
]

[build-system]
requires = ["uv_build>=0.14.0,<0.15.0"]
build-backend = "uv_build"
```

### Workspace Operations

```bash
# From workspace root:

# Install root member's deps (standard workspace)
uv sync

# Install ALL members' deps
uv sync --all-packages

# Install specific member's deps
uv sync --package my-core

# Update lockfile
uv lock

# Run command in workspace context
uv run python script.py

# Run in specific package
uv run --package my-core python script.py
```

---

## Inter-Package Dependencies

### Declaring Workspace Dependencies

**In member pyproject.toml:**
```toml
[project]
name = "my-api"
version = "0.1.0"
dependencies = [
    "my-core",        # Workspace member
    "fastapi>=0.110.0",  # External dependency
]

# Mark as workspace dependency
[tool.uv.sources]
my-core = { workspace = true }
```

### Multiple Workspace Dependencies

```toml
[project]
name = "my-app"
dependencies = [
    "my-core",
    "my-utils",
    "my-shared",
]

[tool.uv.sources]
my-core = { workspace = true }
my-utils = { workspace = true }
my-shared = { workspace = true }
```

### Adding Workspace Dependencies

```bash
# Method 1: Navigate to member directory
cd packages/api
uv add ../core

# UV automatically detects workspace member
# and adds to [tool.uv.sources]

# Method 2: Manual edit
# Edit packages/api/pyproject.toml as shown above
```

### Editable Installations

Workspace members are **always editable**:
- Changes to source code immediately available
- No reinstallation needed
- Ideal for development

---

## Source Inheritance

### How It Works

Any `tool.uv.sources` definitions in the workspace root apply to **all members**, unless overridden:

```toml
# Root pyproject.toml
[tool.uv.sources]
my-utils = { workspace = true }
my-config = { workspace = true }
```

All members that depend on `my-utils` or `my-config` will resolve them as workspace members without needing their own `[tool.uv.sources]` entry.

### Override Behavior

If a member provides `tool.uv.sources` for a dependency, it **completely ignores** the root source for that same dependency:

```toml
# Root pyproject.toml
[tool.uv.sources]
tqdm = { git = "https://github.com/tqdm/tqdm", tag = "v4.67.1" }

# packages/special/pyproject.toml
[tool.uv.sources]
tqdm = { git = "https://github.com/tqdm/tqdm", branch = "master" }
```

The override is **per-dependency and total** — even if the member's source is limited by a marker, the root source is still ignored.

Two limits apply:

- All members share one lockfile. Two Git refs for the same package, as here when `my-core` uses the
  root source and `special` its own, fail with `Requirements contain conflicting URLs` unless only one
  member depends on the package or the members are declared as conflicting (`[tool.uv] conflicts`).
  A Git source in one member also wins, silently, over an index source in another.
- A dependency that is a workspace member takes `{ workspace = true }` everywhere. A path source for
  it fails with `Workspace members must be declared as workspace sources`. To pin an old copy of an
  internal package, publish it to an index or take the consuming package out of the workspace.

---

## Dependency Resolution

### Unified Lockfile

```bash
# Single lockfile for entire workspace
uv.lock

# Contains all dependencies for all members
# Ensures version consistency
```

### requires-python Intersection

The workspace enforces a single `requires-python` by taking the **intersection** of all members' values:

```toml
# packages/core: requires-python = ">=3.10"
# packages/api:  requires-python = ">=3.11"
# packages/cli:  requires-python = ">=3.10,<3.13"
# Effective:     requires-python = ">=3.11,<3.13"
```

All members must have compatible Python version ranges. Incompatible ranges cause resolution errors.

### Resolution Strategy

```bash
# All workspace members must use compatible versions
# UV resolves to satisfy all constraints

# Example:
# packages/core: requests>=2.30
# packages/api:  requests>=2.28,<3.0
# Resolution:    the newest requests 2.x (satisfies both)
```

### Conflicting Requirements

```toml
# packages/core/pyproject.toml
[project]
dependencies = ["numpy>=2.0"]

# packages/api/pyproject.toml
[project]
dependencies = ["numpy<2.0"]  # Conflict!

# UV will error — must resolve manually
```

**Resolution options:**
1. Align requirements across workspace
2. Declare the members as conflicting in `[tool.uv] conflicts`; they then cannot be installed together
3. Take the conflicting package out of the workspace and use a path dependency

### Upgrading Dependencies

```bash
# Upgrade specific package across entire workspace
uv lock --upgrade-package requests

# All members get same version
uv sync --all-packages
```

---

## Syncing Workspaces

### Default Behavior

`uv sync` operates on the **workspace root only** by default. A virtual workspace has no root project, so there it syncs all members.

### Scope Flags

```bash
# Sync root package only (default for standard workspace)
uv sync

# Sync ALL workspace members
uv sync --all-packages

# Sync specific member
uv sync --package my-api

# Sync multiple specific members
uv sync --package my-core --package my-api
```

### Partial Installation Flags

Control what gets installed for Docker layer caching and CI:

| Flag | Effect |
|------|--------|
| `--no-install-project` | Skip current project, install its deps only |
| `--no-install-workspace` | Skip all workspace members, install external deps only |
| `--no-install-package <name>` | Skip specific package(s) |
| `--frozen` | Skip lockfile up-to-date check |
| `--inexact` | Keep packages not in lockfile (default is exact/remove) |

### Dependency Groups

```bash
# Include all dependency groups
uv sync --all-packages --all-groups

# Include specific group
uv sync --all-packages --group test

# Exclude default groups
uv sync --all-packages --no-default-groups --group prod
```

---

## Building Packages

### Build Commands

```bash
# Build the package in the current directory
uv build

# Build all workspace members
uv build --all-packages

# Build specific package
uv build --package my-core

# --package takes one name; run it once per package
uv build --package my-core && uv build --package my-api

# Output location: dist/ at the workspace root
```

### Build Configuration

```toml
# Per-member build config
[build-system]
requires = ["uv_build>=0.14.0,<0.15.0"]
build-backend = "uv_build"
```

```toml
# Alternative backend
[build-system]
requires = ["setuptools>=68", "wheel"]
build-backend = "setuptools.build_meta"
```

### Publishing Workflow

```bash
# Build specific packages
uv build --package my-core
uv build --package my-api

# Publish: uv publish takes files, not packages (default dist/*)
uv publish dist/my_core-*
uv publish dist/my_api-*
```

---

## Testing Workspaces

### Testing All Packages

```bash
# Run tests for all members
uv run --all-packages pytest

# From workspace root
uv run pytest packages/*/tests/

# With coverage
uv run --all-packages pytest --cov
```

### Testing Specific Packages

```bash
# Run tests for specific package
uv run --package my-core pytest

# Navigate and test
cd packages/core
uv run pytest

# Test multiple specific packages
uv run pytest packages/core/tests packages/api/tests
```

### CI/CD Testing

```yaml
# .github/workflows/test.yml
name: Test Workspace

on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4.4.0

      - uses: astral-sh/setup-uv@v5.4.2

      - name: Install dependencies
        run: uv sync --all-packages --frozen

      - name: Test all packages
        run: uv run --all-packages pytest -x -q

      - name: Test specific packages
        run: |
          uv run --package my-core pytest -x -q
          uv run --package my-api pytest -x -q
```

---

## Docker Integration

### Basic Workspace Dockerfile

```dockerfile
FROM python:3.12-slim

COPY --from=ghcr.io/astral-sh/uv:latest /uv /usr/local/bin/uv

WORKDIR /app

# --frozen reads uv.lock only, so the members' pyproject.toml files are not needed yet
COPY pyproject.toml uv.lock ./

# Install external deps only (cached layer)
RUN uv sync --frozen --no-install-workspace

# Copy source code
COPY . .

# Install workspace members
RUN uv sync --frozen --package my-api
```

### Multi-Stage Build

```dockerfile
# Build stage
FROM python:3.12-slim AS builder

COPY --from=ghcr.io/astral-sh/uv:latest /uv /usr/local/bin/uv

WORKDIR /app
COPY pyproject.toml uv.lock ./
COPY packages/ packages/

RUN uv sync --frozen --all-packages --no-dev

# Runtime stage
FROM python:3.12-slim

COPY --from=builder /app/.venv /app/.venv
COPY --from=builder /app/packages /app/packages

ENV PATH="/app/.venv/bin:$PATH"
```

### Layer Caching Strategy

| Layer | Contents | Cache hit when... |
|-------|----------|-------------------|
| 1 | pyproject.toml + uv.lock | Deps unchanged |
| 2 | `uv sync --frozen --no-install-workspace` | Deps unchanged |
| 3 | Source code COPY | Never (code changes) |
| 4 | `uv sync --frozen` | Always rebuilds |

---

## Common Patterns

### Library with Examples

```
my-library/
├── pyproject.toml
├── packages/
│   └── mylib/
│       ├── pyproject.toml      # Main library
│       └── src/mylib/
└── examples/
    ├── basic/
    │   ├── pyproject.toml      # Example app
    │   └── src/
    └── advanced/
        ├── pyproject.toml      # Example app
        └── src/
```

```toml
# Root pyproject.toml
[tool.uv.workspace]
members = [
    "packages/mylib",
    "examples/*",
]
```

### Plugin Architecture

```
my-app/
├── pyproject.toml
├── packages/
│   ├── core/              # Core application
│   └── plugins/
│       ├── auth/          # Authentication plugin
│       ├── logging/       # Logging plugin
│       └── metrics/       # Metrics plugin
```

```toml
# Root
[tool.uv.workspace]
members = [
    "packages/core",
    "packages/plugins/*",
]

# Plugin pyproject.toml
[project]
dependencies = ["my-app-core"]

[tool.uv.sources]
my-app-core = { workspace = true }
```

### Microservices (Virtual Workspace)

```
my-company/
├── pyproject.toml          # Virtual workspace (no [project])
├── uv.lock
├── packages/
│   ├── shared/            # Shared utilities
│   ├── service-a/         # Microservice A
│   ├── service-b/         # Microservice B
│   └── service-c/         # Microservice C
```

```toml
# Root pyproject.toml — virtual workspace
[tool.uv.workspace]
members = ["packages/*"]

# Root sources inherited by all members
[tool.uv.sources]
my-company-shared = { workspace = true }
```

```bash
# Sync everything
uv sync --all-packages

# Run specific service
uv run --package service-a python -m service_a

# Build specific service for deployment
uv build --package service-a
```

---

## Troubleshooting

### Common Issues

**Workspace not detected:**
```bash
# Ensure pyproject.toml in root has workspace table
grep -A 5 "\[tool.uv.workspace\]" pyproject.toml

# Check member paths exist with pyproject.toml
ls packages/*/pyproject.toml
```

**Virtual workspace builds `unknown-0.0.0`:**
```bash
# The virtual root is not a package
uv build --all-packages          # All members
uv build --package my-api        # One member
```

**Dependency resolution conflicts:**
```bash
# Identify conflict
uv lock --verbose

# Align requirements across members
# Edit conflicting pyproject.toml files

# Retry
uv lock
```

**requires-python incompatibility:**
```bash
# Error looks like:
# error: Found conflicting Python requirements:
# - my-core: >=3.13
# - my-api: <3.12

# Check each member's requires-python
grep "requires-python" packages/*/pyproject.toml

# Ensure ranges have a valid intersection
```

**Member not found:**
```bash
# Verify member in workspace config
grep -A 10 "members" pyproject.toml

# Check member has pyproject.toml
ls packages/my-member/pyproject.toml

# Resync workspace
uv sync --all-packages
```

**Build failures:**
```bash
# Build specific package with verbose output
uv build --package my-core --verbose

# Check build-system configuration
grep -A 3 "\[build-system\]" packages/my-core/pyproject.toml
```

---

## Best Practices

### 1. Consistent Naming

```toml
# Use consistent prefix for all workspace members
[project]
name = "myproject-core"
# name = "myproject-api"
# name = "myproject-cli"
```

### 2. Use --all-packages in CI

```bash
# Ensures consistent environment regardless of working directory
uv sync --all-packages --frozen
uv run --all-packages pytest
```

### 3. Define Sources in Root

```toml
# Root pyproject.toml — single source of truth
[tool.uv.sources]
myproject-core = { workspace = true }
myproject-utils = { workspace = true }
myproject-config = { workspace = true }
```

Members inherit these automatically — only override when truly needed.

### 4. Shared Development Dependencies

```toml
# Root pyproject.toml
[dependency-groups]
dev = [
    "pytest>=7.0",
    "ruff>=0.1.0",
]
```

### 5. Clear Member Organization

```
packages/     # Library packages
apps/         # Applications
tools/        # Development tools
examples/     # Example applications
```

### 6. Commit uv.lock

```bash
# Single source of truth for all workspace deps
git add uv.lock
git commit -m "chore: update dependencies"
```

### 7. Align requires-python

Keep all members at the same `requires-python` to avoid intersection surprises:

```toml
# All members
requires-python = ">=3.11"
```

---

## Related Skills

- **uv-project-management** — Managing individual packages
- **uv-advanced-dependencies** — Path and Git dependencies
- **python-packaging** — Building and publishing packages

---

## References

- **Official Docs**: https://docs.astral.sh/uv/concepts/projects/workspaces/
- **Syncing Docs**: https://docs.astral.sh/uv/concepts/projects/sync/
- **Project Init Docs**: https://docs.astral.sh/uv/concepts/projects/init/
