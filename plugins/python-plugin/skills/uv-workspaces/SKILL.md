---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: uv-workspaces
description: Manage multi-package Python projects with uv workspaces. Use when the user mentions uv workspaces, Python monorepo, shared lockfiles, or member dependencies.
user-invocable: false
allowed-tools: Bash(uv sync *), Bash(uv lock *), Bash(uv build *), Bash(uv add *), Bash(uv init *), Bash(uv run pytest *), Bash(uv run --package my-core pytest *), Read, Grep, Glob
---

# UV Workspaces

Quick reference for managing monorepo and multi-package projects with UV workspaces.

## When to Use This Skill

| Use this skill when... | Use another skill instead when... |
|------------------------|-----------------------------------|
| Setting up a Python monorepo with shared deps | Managing a single package (`uv-project-management`) |
| Configuring workspace members and inter-package deps | Adding git/URL dependencies (`uv-advanced-dependencies`) |
| Using `--package` or `--all-packages` flags | Building/publishing to PyPI (`python-packaging`) |
| Creating virtual workspaces (root with no project) | Managing Python versions (`uv-python-versions`) |
| Debugging workspace dependency resolution | Running standalone scripts (`uv-run`) |

## Quick Reference

### Workspace Structure

```
my-workspace/
├── pyproject.toml          # Root workspace config
├── uv.lock                 # Shared lockfile (all members)
├── packages/
│   ├── core/
│   │   ├── pyproject.toml
│   │   └── src/core/
│   ├── api/
│   │   ├── pyproject.toml
│   │   └── src/api/
│   └── cli/
│       ├── pyproject.toml
│       └── src/cli/
└── README.md
```

### Root pyproject.toml

```toml
[project]
name = "my-workspace"
version = "0.1.0"
requires-python = ">=3.11"

[tool.uv.workspace]
members = ["packages/*"]

# Optional: exclude specific members
exclude = ["packages/experimental"]
```

### Virtual Workspace (No Root Package)

When the root is purely organizational and not a package itself, omit the `[project]` table:

```toml
# Root pyproject.toml — virtual workspace (no [project] table)
[tool.uv.workspace]
members = ["packages/*"]
```

- The root is **not** a workspace member
- All members live in subdirectories
- With no root project to select, a bare `uv sync` or `uv run` covers **all** members; narrow it with `--package`
- A bare `uv build` at the root builds a meaningless `unknown-0.0.0`; use `uv build --all-packages`

### Member pyproject.toml

```toml
[project]
name = "my-api"
version = "0.1.0"
requires-python = ">=3.11"
dependencies = [
    "my-core",       # Workspace member
    "fastapi",       # External (PyPI)
]

[tool.uv.sources]
my-core = { workspace = true }
```

## Common Commands

| Operation | Command |
|-----------|---------|
| Sync workspace root | `uv sync` |
| Sync all members | `uv sync --all-packages` |
| Sync specific member | `uv sync --package my-api` |
| Run in member context | `uv run --package my-api python script.py` |
| Lock entire workspace | `uv lock` |
| Upgrade a dependency | `uv lock --upgrade-package requests` |
| Build specific package | `uv build --package my-core` |
| Build all members | `uv build --all-packages` |
| Add dep to member | `cd packages/api && uv add requests` |
| Add workspace dep | `cd packages/api && uv add ../core` |

## Key Behaviors

### Source Inheritance

Root `tool.uv.sources` apply to **all members** unless overridden.

**Use case**: Define a source once in the root, override it only where one member needs something different:

```toml
# Root pyproject.toml — applies to all members
[tool.uv.sources]
tqdm = { git = "https://github.com/tqdm/tqdm" }

# packages/legacy/pyproject.toml — overrides the root source entirely
[tool.uv.sources]
tqdm = { git = "https://github.com/tqdm/tqdm", tag = "v4.67.1" }
```

The lockfile is shared, so this resolves only while no other member needs `tqdm` from the root source.

A dependency that is itself a workspace member always takes `{ workspace = true }`; uv rejects a path source for it.

Override is **per-dependency and total** — if a member defines a source for a dependency, the root source for that dependency is ignored completely.

### requires-python Resolution

The workspace enforces the **intersection** of all members' `requires-python`:

```toml
# packages/core: requires-python = ">=3.10"
# packages/api:  requires-python = ">=3.11"
# Effective:     requires-python = ">=3.11"
```

All members must have compatible Python version requirements.

### Editable Installations

Workspace member dependencies are **always editable** — source changes are immediately available without reinstallation.

### Default Scope

| Command | Default scope | Override |
|---------|---------------|----------|
| `uv lock` | Entire workspace | — |
| `uv sync` | Root project (virtual root: all members) | `--package`, `--all-packages` |
| `uv run` | Root project (virtual root: all members) | `--package`, `--all-packages` |
| `uv build` | Package in the current directory | `--package`, `--all-packages` |

## Workspace vs Path Dependencies

| Feature | `{ workspace = true }` | `{ path = "../pkg" }` |
|---------|------------------------|------------------------|
| Shared lockfile | Yes | No |
| Always editable | Yes | Optional |
| Must be workspace member | Yes | No |
| `--package` flag works | Yes | No |
| Conflicting deps allowed | No | Yes |

Use path dependencies when members need conflicting requirements or separate virtual environments.

## Docker Layer Caching

```dockerfile
# Install deps first (cached layer)
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-install-workspace

# Then install project (changes frequently)
COPY . .
RUN uv sync --frozen --all-packages
```

The members' `pyproject.toml` files are not needed for the first step. Copying them with
`packages/*/pyproject.toml ./` flattens the paths and overwrites the root `pyproject.toml`.

| Flag | Effect |
|------|--------|
| `--no-install-project` | Skip current project, install deps only |
| `--no-install-workspace` | Skip all workspace members, install deps only |
| `--no-install-package <name>` | Skip specific package(s) |
| `--frozen` | Skip lockfile freshness check |

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Sync all members | `uv sync --all-packages` |
| CI sync (frozen) | `uv sync --all-packages --frozen` |
| Test specific member | `uv run --package my-core pytest -x -q` |
| Test all members | `uv run --all-packages pytest -x -q` |
| Lock with upgrade | `uv lock --upgrade-package <dep>` |
| Build one package | `uv build --package my-core` |
| Docker deps layer | `uv sync --frozen --no-install-workspace` |

## See Also

- `uv-project-management` — Managing individual packages
- `uv-advanced-dependencies` — Path and Git dependencies
- `python-packaging` — Building and publishing workspace packages

For detailed workspace patterns (virtual workspaces, Docker integration, source inheritance, syncing strategies), CI/CD examples, and troubleshooting, see [REFERENCE.md](REFERENCE.md).
