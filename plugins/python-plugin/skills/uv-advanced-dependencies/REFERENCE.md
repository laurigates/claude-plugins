# UV Advanced Dependencies - Comprehensive Reference

Complete guide to advanced dependency scenarios in UV projects.

## Table of Contents

1. [Git Dependencies](#git-dependencies)
2. [Path Dependencies](#path-dependencies)
3. [URL Dependencies](#url-dependencies)
4. [Dependency Groups](#dependency-groups)
5. [Optional Dependencies (Extras)](#optional-dependencies-extras)
6. [Constraint Files](#constraint-files)
7. [Custom Package Indexes](#custom-package-indexes)
8. [Build Dependencies](#build-dependencies)
9. [Resolution Strategies](#resolution-strategies)
10. [Best Practices](#best-practices)

---

## Git Dependencies

### Adding Git Dependencies

```bash
# HTTPS
uv add git+https://github.com/psf/requests

# SSH
uv add git+ssh://git@github.com/user/repo.git

# With subdirectory
uv add 'git+https://github.com/user/mono.git#subdirectory=packages/lib'
```

### Specifying Refs

```bash
# Branch
uv add git+https://github.com/user/repo@main
uv add git+https://github.com/user/repo@develop

# Tag
uv add git+https://github.com/user/repo@v1.0.0

# Commit SHA
uv add git+https://github.com/user/repo@abc1234567890

# @ref is stored as `rev`; these record the kind of ref
uv add git+https://github.com/user/repo --branch main
uv add git+https://github.com/user/repo --tag v1.0.0
```

### pyproject.toml Configuration

```toml
[project]
dependencies = ["default-branch", "by-branch", "by-tag", "by-commit", "in-subdir"]

[tool.uv.sources]
default-branch = { git = "https://github.com/user/default-branch" }
by-branch = { git = "https://github.com/user/by-branch", branch = "main" }
by-tag = { git = "https://github.com/user/by-tag", tag = "v2.0.0" }
by-commit = { git = "https://github.com/user/by-commit", rev = "abc1234" }
in-subdir = { git = "https://github.com/user/mono", subdirectory = "packages/lib" }
```

### Authentication

```bash
# SSH keys (recommended)
uv add git+ssh://git@github.com/user/private-repo.git

# HTTPS with token
export GIT_TOKEN="ghp_..."
uv add git+https://${GIT_TOKEN}@github.com/user/private-repo.git
```

uv strips the token before it writes `pyproject.toml` and `uv.lock`. Every other machine, CI included,
therefore needs its own Git credentials: an SSH key, the GitHub CLI as credential helper, or a credential helper.

---

## Path Dependencies

### Adding Path Dependencies

```bash
# Editable: source changes apply without reinstalling
uv add --editable ../my-local-package

# Not editable (the default outside a workspace)
uv add ../my-local-package
uv add /home/user/projects/my-package

# Inside the project tree: becomes a workspace member (editable)
uv add ./local-lib

# Inside the project tree, but a plain path dependency
uv add --no-workspace ./local-lib
```

### pyproject.toml Configuration

```toml
[project]
dependencies = ["my-local"]

[tool.uv.sources]
my-local = { path = "../my-local", editable = true }
```

`editable` defaults to `false` for a path source: uv installs a built copy.

### Use Cases

**Development workflow:**
```bash
# Clone dependency
git clone https://github.com/user/lib.git ../lib

# Add as editable
uv add --editable ../lib

# Changes to ../lib immediately available
```

**Monorepo:**
```toml
[tool.uv.sources]
my-core = { path = "packages/core", editable = true }
my-utils = { path = "packages/utils", editable = true }
```

---

## URL Dependencies

### Direct URLs

```bash
# HTTP/HTTPS URL
uv add https://example.com/package-1.0.tar.gz

# Wheel file
uv add https://example.com/package-1.0-py3-none-any.whl
```

### pyproject.toml Configuration

```toml
[project]
dependencies = ["my-package"]

[tool.uv.sources]
my-package = { url = "https://example.com/my-package-1.0.tar.gz" }
```

### Find Links

```toml
[tool.uv]
find-links = [
    "https://download.pytorch.org/whl/cu118",
    "file:///local/packages/",
]
```

---

## Dependency Groups

### Modern Dependency Groups

```toml
[dependency-groups]
dev = [
    "pytest>=7.0",
    "pytest-cov>=4.0",
    "ruff>=0.1.0",
    "mypy>=1.7",
]
docs = [
    "mkdocs-material>=9.0",
    "mkdocstrings[python]>=0.24",
]
test = [
    "pytest-asyncio>=0.21",
    "httpx>=0.25",
]
```

### Installing Groups

```bash
# Install specific group
uv sync --group docs

# Multiple groups
uv sync --group dev --group test

# All groups
uv sync --all-groups

# Exclude dev (production)
uv sync --no-dev
```

### Groups Compared With Extras

`[dependency-groups]` stays in the repository. `[project.optional-dependencies]` is published
metadata: users install it as `my-project[extra]`.

---

## Optional Dependencies (Extras)

### Defining Extras

```toml
[project.optional-dependencies]
postgresql = ["psycopg2>=2.9"]
mysql = ["PyMySQL>=1.1"]
all = [
    "psycopg2>=2.9",
    "PyMySQL>=1.1",
]
```

### Installing with Extras

```bash
# This project's own extras
uv sync --extra postgresql
uv sync --all-extras

# Single extra of a dependency
uv add 'sqlalchemy[postgresql]'

# Multiple extras
uv add 'fastapi[all]'
uv add 'sqlalchemy[postgresql,mypy]'

# In requirements
uv pip install 'package[extra1,extra2]'
```

---

## Constraint Files

### Creating Constraints

```
# constraints.txt
numpy<2.0
pandas==2.0.3
scipy>=1.11,<2.0
```

### Applying Constraints

```bash
# During compilation
uv pip compile requirements.in --constraint constraints.txt

# During installation
uv pip install -r requirements.txt --constraint constraints.txt
```

### Build Constraints

```
# build-constraints.txt
setuptools==75.0.0
wheel==0.42.0
```

```bash
uv pip compile pyproject.toml --build-constraint build-constraints.txt
```

---

## Custom Package Indexes

### Configuration

```toml
# Searched in order, before the default index
[[tool.uv.index]]
name = "internal"
url = "https://pypi.internal.example.com/simple"

# Optional: replaces PyPI as the last index searched
[[tool.uv.index]]
name = "mirror"
url = "https://mirror.example.com/simple"
default = true
```

uv takes a package from the **first** index that has it and does not compare versions across
indexes (`index-strategy = "first-index"`), which prevents dependency confusion.
`index-url` and `extra-index-url` are the older pip-style keys; uv still reads them.

### Private Indexes with Authentication

Credentials come from variables named after the index, in upper case with `_` for other characters:

```bash
export UV_INDEX_INTERNAL_USERNAME="__token__"
export UV_INDEX_INTERNAL_PASSWORD="secret-token"
uv sync
```

uv does not expand `${PRIVATE_TOKEN}` inside a URL in `pyproject.toml`; the server receives the
literal text.

### Per-Package Index

```toml
[tool.uv.sources]
my-package = { index = "custom-index" }

[[tool.uv.index]]
name = "custom-index"
url = "https://pypi.internal.example.com/simple"
explicit = true  # Ignored for every package that does not name it
```

---

## Build Dependencies

### Build System Configuration

```toml
[build-system]
requires = [
    "setuptools>=68",
    "setuptools-scm>=8",
    "wheel",
]
build-backend = "setuptools.build_meta"
```

### Build Dependencies with Constraints

```toml
[build-system]
requires = [
    "hatchling>=1.18",
    "numpy>=2.0; python_version>='3.9'",
]
```

---

## Resolution Strategies

### Configuration

```toml
[tool.uv]
# "highest" (default) | "lowest" | "lowest-direct" (lowest direct, highest transitive)
resolution = "lowest-direct"
```

### Use Cases

**Highest (default):**
- Normal development
- Get latest features and fixes

**Lowest:**
- Test minimum supported versions
- Ensure compatibility

**Lowest-direct:**
- Test that the lower bounds of your own requirements are honest
- Avoids failures caused by very old transitive packages

---

## Best Practices

### 1. Prefer PyPI When Possible

```bash
# ✅ Good
uv add requests

# ⚠️ Use only when needed
uv add git+https://github.com/psf/requests
```

### 2. Pin Git Dependencies

```toml
# ❌ Bad - unstable
my-package = { git = "https://github.com/user/pkg", branch = "main" }

# ✅ Good - stable
my-package = { git = "https://github.com/user/pkg", tag = "v1.0.0" }
# or
my-package = { git = "https://github.com/user/pkg", rev = "abc1234" }
```

### 3. Document Custom Sources

```toml
# pyproject.toml
[tool.uv.sources]
# Corporate package repository
my-internal = { index = "corporate" }

# Development dependency from local checkout
my-dev-lib = { path = "../my-dev-lib", editable = true }
```

### 4. Use Dependency Groups

```toml
[dependency-groups]
dev = ["pytest", "ruff"]
docs = ["mkdocs"]
```

### 5. Secure Private Indexes

```bash
# Use environment variables
export UV_INDEX_INTERNAL_PASSWORD="..."

# Never commit tokens. uv does not load .env for sync or lock; source it or use direnv.
echo ".env" >> .gitignore
```

---

## Related Skills

- **uv-project-management** - Basic dependency management
- **uv-workspaces** - Workspace dependencies
- **python-packaging** - Build configuration

---

## References

- **Official Docs**: https://docs.astral.sh/uv/concepts/projects/dependencies/
- **Git URLs**: https://pip.pypa.io/en/stable/topics/vcs-support/
- **PEP 508**: https://peps.python.org/pep-0508/ (dependency specification)
