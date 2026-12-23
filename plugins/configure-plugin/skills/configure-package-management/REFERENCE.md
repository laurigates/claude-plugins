# Package Management Reference

Configuration templates, migration guides, and CI/CD integration for modern package managers.

## Python with uv

### Installation

```bash
# Via mise (recommended)
mise use uv@latest

# Or via curl
curl -LsSf https://astral.sh/uv/install.sh | sh

# Or via homebrew
brew install uv
```

### `pyproject.toml` Template

```toml
[project]
name = "my-project"
version = "0.1.0"
description = "Project description"
readme = "README.md"
requires-python = ">=3.12"
license = "MIT"
authors = [
    { name = "Your Name", email = "you@example.com" }
]
dependencies = [
    # Production dependencies
]

[dependency-groups]
# `uv sync` installs dev; the others need --group <name> or --all-groups
dev = [
    "ruff>=0.8.0",
    "basedpyright>=1.22.0",
]
test = [
    "pytest>=8.0",
    "pytest-cov>=6.0",
    "pytest-asyncio>=0.24",
]
docs = [
    "mkdocs>=1.6",
    "mkdocs-material>=9.5",
]

[build-system]
requires = ["hatchling"]
build-backend = "hatchling.build"


[tool.hatch.build.targets.wheel]
packages = ["src/my_project"]
```

Use `[project.optional-dependencies]` only for extras that users of the published
package install; dependency groups are not part of the package metadata.

### Common uv Commands

```bash
# Install dependencies
uv sync

# Add production dependency
uv add httpx

# Add dev dependency
uv add --group dev pytest

# Run script
uv run python script.py
uv run pytest

# Create virtual environment
uv venv

# Pin Python version
uv python pin 3.12

# Update dependencies
uv lock --upgrade
uv sync
```

### Python `.gitignore` Additions

```gitignore
# Python
.venv/
__pycache__/
*.pyc
.pytest_cache/
.ruff_cache/
dist/
*.egg-info/
```

## JavaScript/TypeScript with bun

### Installation

```bash
# Via mise (recommended)
mise use bun@latest

# Or via curl
curl -fsSL https://bun.sh/install | bash

# Or via homebrew
brew install bun
```

### `package.json` Template

```json
{
  "name": "my-project",
  "version": "0.1.0",
  "type": "module",
  "scripts": {
    "dev": "bun run --watch src/index.ts",
    "build": "bun build src/index.ts --outdir dist",
    "test": "bun test",
    "lint": "biome check .",
    "lint:fix": "biome check --write .",
    "typecheck": "tsc --noEmit"
  },
  "dependencies": {},
  "devDependencies": {
    "@biomejs/biome": "^1.9.0",
    "@types/bun": "latest",
    "typescript": "^5.7.0"
  },
  "engines": {
    "bun": ">=1.1.0"
  }
}
```

### `tsconfig.json` Template

```json
{
  "compilerOptions": {
    "target": "ESNext",
    "module": "ESNext",
    "moduleResolution": "bundler",
    "strict": true,
    "skipLibCheck": true,
    "noEmit": true,
    "esModuleInterop": true,
    "allowSyntheticDefaultImports": true,
    "resolveJsonModule": true,
    "isolatedModules": true,
    "types": ["bun"]
  },
  "include": ["src/**/*"],
  "exclude": ["node_modules", "dist"]
}
```

### Common bun Commands

```bash
# Install dependencies
bun install

# Add dependency
bun add zod

# Add dev dependency
bun add --dev @types/node

# Run script
bun run dev
bun run build

# Run TypeScript directly
bun src/index.ts

# Run tests
bun test

# Update dependencies
bun update
```

### JavaScript `.gitignore` Additions

```gitignore
# JavaScript/TypeScript
node_modules/
dist/
.turbo/
*.tsbuildinfo
```

## Migration: pip/pipenv/poetry to uv

### Step 1: Install uv

```bash
mise use uv@latest
```

### Step 2: Convert the project

[`migrate-to-uv`](https://github.com/mkniewallner/migrate-to-uv) reads Poetry,
Pipenv, pip-tools and pip projects, writes `[project]` and `[dependency-groups]`,
runs `uv lock` with the old locked versions as constraints, and deletes the old
files. Preview first:

```bash
uvx migrate-to-uv --dry-run
uvx migrate-to-uv
```

From a bare `requirements.txt` the result has `name = ""` and no
`requires-python`; fill both in.

By hand, from `requirements.txt` with no `pyproject.toml` yet:

```bash
uv init --bare
uv add -r requirements.txt
uv add --group dev -r requirements-dev.txt
rm requirements.txt requirements-dev.txt
```

`uv init` refuses a directory that already has a `pyproject.toml`, and `uv add`
refuses one without a `[project]` table, so a Poetry project cannot be converted
with those two commands alone.

### Step 3: Update CI/CD

```yaml
# GitHub Actions
- name: Install uv
  uses: astral-sh/setup-uv@v10.4.2

- name: Install dependencies
  run: uv sync --locked

- name: Run tests
  run: uv run pytest
```

## Migration: npm/yarn/pnpm to bun

### Step 1: Install bun

```bash
mise use bun@latest
```

### Step 2: Install with bun

Run this before deleting the old lock file: when no `bun.lock` exists, bun
migrates `package-lock.json`, `yarn.lock` or `pnpm-lock.yaml`, so the resolved
versions stay the same.

```bash
rm -rf node_modules
bun install
```

### Step 3: Remove old lock files

```bash
rm -f package-lock.json yarn.lock pnpm-lock.yaml
```

### Step 4: Update scripts

```json
{
  "scripts": {
    "dev": "bun run --watch src/index.ts",
    "build": "bun build src/index.ts --outdir dist",
    "test": "bun test"
  }
}
```

### Step 5: Update CI/CD

```yaml
# GitHub Actions
- name: Setup Bun
  uses: oven-sh/setup-bun@v2.2.0

- name: Install dependencies
  run: bun install

- name: Run tests
  run: bun test
```

## CI/CD Integration

### GitHub Actions - uv

```yaml
- name: Install uv
  uses: astral-sh/setup-uv@v10.4.2
  with:
    enable-cache: true

- name: Set up Python
  run: uv python install

- name: Install dependencies
  run: uv sync --locked --all-groups

- name: Run tests
  run: uv run pytest
```

### GitHub Actions - bun

```yaml
- name: Setup Bun
  uses: oven-sh/setup-bun@v2.2.0
  with:
    bun-version: latest

- name: Install dependencies
  run: bun install --frozen-lockfile

- name: Run tests
  run: bun test
```
