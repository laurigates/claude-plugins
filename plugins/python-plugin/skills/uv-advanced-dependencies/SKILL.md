---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: uv-advanced-dependencies
description: "Advanced uv dependencies: Git deps, path deps, editable installs, groups, extras, custom indexes. Use when the user mentions git+https deps, editable installs, or private indexes."
user-invocable: false
allowed-tools: Bash(uv add *), Bash(uv sync *), Bash(uv pip compile *), Read, Grep, Glob
---

# UV Advanced Dependencies

Quick reference for advanced dependency scenarios in UV projects.

## When to Use This Skill

| Use this skill when... | Use a focused sibling instead when... |
|---|---|
| Pinning a dependency to a git URL, branch, or tag, or installing in editable mode | Adding a normal PyPI dependency — use uv-project-management |
| Configuring `[tool.uv.sources]`, dependency groups, extras, or custom indexes | Sharing source declarations across workspace members — use uv-workspaces |
| Setting up private package indexes or build-time constraints | Running an ephemeral script with `--with` deps — use uv-run |

## When This Skill Applies

- Git repository dependencies
- Local path dependencies
- Editable installations
- Dependency constraints
- Custom package indexes
- Dependency groups and extras
- Build dependencies

## Quick Reference

### Git Dependencies

```bash
# Add from Git repository
uv add git+https://github.com/psf/requests
uv add git+https://github.com/pallets/flask@main
uv add git+ssh://git@github.com/user/repo.git@v1.0.0

# Specific branch, tag, or commit
uv add git+https://github.com/user/repo@feature-branch
uv add git+https://github.com/user/repo@v2.0.0
uv add git+https://github.com/user/repo@abc123

# Record the kind of ref (@ref is stored as rev)
uv add git+https://github.com/user/repo --tag v2.0.0
uv add git+https://github.com/user/repo --branch main
```

### Path Dependencies

```bash
# Editable: source changes apply without reinstalling
uv add --editable ../another-project

# Not editable (the default outside a workspace)
uv add ../another-project
uv add /absolute/path/to/package
```

A path **inside** the project, such as `uv add ./local-package`, turns the project into a workspace
and adds the package as a member (`{ workspace = true }`, editable). Add `--no-workspace` to keep it
a plain path dependency.

```bash
uv add --no-workspace ./local-package
```

### Dependency Groups

```bash
# Add to named group
uv add --group docs sphinx mkdocs
uv add --group test pytest pytest-cov

# Install specific groups
uv sync --group docs
uv sync --group test --group docs

# Install all groups
uv sync --all-groups
```

### Extras (Optional Dependencies)

```bash
# Install package with extras
uv add 'fastapi[all]'
uv add 'sqlalchemy[postgresql,mypy]'

# Add to one of this project's own extras, and install it
uv add --optional postgres psycopg
uv sync --extra postgres
```

```toml
# Define extras in pyproject.toml
[project.optional-dependencies]
postgres = ["psycopg>=3.1"]
```

### Constraint Files

```bash
# Apply version constraints
uv pip compile requirements.in --constraint constraints.txt

# constraints.txt example:
# numpy<2.0
# pandas==2.0.3
```

### Custom Indexes

```toml
# Searched before PyPI, which stays the default index
[[tool.uv.index]]
name = "internal"
url = "https://pypi.internal.example.com/simple"
```

## Git Dependencies in pyproject.toml

```toml
[project]
dependencies = ["default-branch", "by-branch", "by-tag", "by-commit"]

[tool.uv.sources]
# One line per package: pick the form that fits
default-branch = { git = "https://github.com/user/default-branch" }
by-branch = { git = "https://github.com/user/by-branch", branch = "main" }
by-tag = { git = "https://github.com/user/by-tag", tag = "v1.0.0" }
by-commit = { git = "https://github.com/user/by-commit", rev = "abc123" }
```

## Path Dependencies in pyproject.toml

```toml
[project]
dependencies = [
    "my-local-package",
]

[tool.uv.sources]
my-local-package = { path = "../my-local-package", editable = true }
```

Without `editable = true` uv installs a built copy, and later source changes are not picked up.

## Dependency Groups

```toml
[dependency-groups]
dev = [
    "pytest>=7.0",
    "pytest-cov>=4.0",
    "ruff>=0.1.0",
]
docs = [
    "mkdocs-material>=9.0",
    "mkdocstrings[python]>=0.24",
]
test = [
    "pytest-asyncio>=0.21",
    "pytest-mock>=3.12",
]
```

## URL Dependencies

```bash
# Add from direct URL
uv add https://files.pythonhosted.org/packages/.../requests-2.31.0.tar.gz
```

```toml
# In pyproject.toml
[tool.uv.sources]
my-package = { url = "https://example.com/my-package-1.0.tar.gz" }
```

## Private Package Indexes

```toml
[[tool.uv.index]]
name = "private"
url = "https://pypi.internal.example.com/simple"
explicit = true  # Only for packages that name it

[tool.uv.sources]
my-internal = { index = "private" }

[tool.uv]
# A flat page or directory of wheels
find-links = ["https://download.pytorch.org/whl/cu118"]
```

```bash
# Credentials: UV_INDEX_<NAME>_USERNAME / _PASSWORD
export UV_INDEX_PRIVATE_USERNAME="__token__"
export UV_INDEX_PRIVATE_PASSWORD="secret"
uv sync
```

uv does not expand `${TOKEN}` inside an index URL in `pyproject.toml`; it sends the text literally.

## Build Dependencies

```toml
[build-system]
requires = [
    "setuptools>=68",
    "wheel",
    "Cython>=3.0",
]
build-backend = "setuptools.build_meta"
```

## Common Patterns

### Development from Local Checkout

```bash
# Clone dependency
git clone https://github.com/user/lib.git ../lib

# Add as editable
cd my-project
uv add --editable ../lib
```

### Monorepo Path Dependencies

```toml
[tool.uv.sources]
my-core = { path = "packages/core", editable = true }
my-utils = { path = "packages/utils", editable = true }
```

For packages that share one lockfile, use a workspace instead (`uv-workspaces`).

### Mixed Sources

```toml
[project]
dependencies = [
    "fastapi",          # PyPI
    "my-lib",           # Git
    "my-local",         # Path
]

[tool.uv.sources]
my-lib = { git = "https://github.com/user/my-lib" }
my-local = { path = "../my-local" }
```

## Resolution Strategies

```toml
[tool.uv]
# "highest" (default) | "lowest" | "lowest-direct" (lowest direct, highest transitive)
resolution = "lowest-direct"
```

## See Also

- `uv-project-management` - Basic dependency management
- `uv-workspaces` - Workspace member dependencies
- `python-packaging` - Build system configuration

## References

- Official docs: https://docs.astral.sh/uv/concepts/projects/dependencies/
- Detailed guide: See REFERENCE.md in this skill directory
