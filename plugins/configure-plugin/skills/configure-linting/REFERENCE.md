# Linting Configuration Reference

Detailed configuration templates, migration guides, and integration patterns for linting tools.

## Biome Configuration (JavaScript/TypeScript)

### Installation

```bash
npm install --save-dev --save-exact @biomejs/biome
# or
bun add --dev --exact @biomejs/biome
```

### biome.json Template

For Biome 2. A 1.x file (`files.include`/`ignore`, top-level `organizeImports`,
`noConsoleLog`) is rejected; `biome migrate --write` converts it.

```json
{
  "$schema": "./node_modules/@biomejs/biome/configuration_schema.json",
  "vcs": {
    "enabled": true,
    "clientKind": "git",
    "useIgnoreFile": true
  },
  "files": {
    "includes": ["**", "!**/dist", "!**/build", "!**/.next", "!**/coverage"]
  },
  "formatter": {
    "enabled": true,
    "formatWithErrors": false,
    "indentStyle": "space",
    "indentWidth": 2,
    "lineWidth": 100
  },
  "linter": {
    "enabled": true,
    "rules": {
      "preset": "recommended",
      "suspicious": {
        "noExplicitAny": "warn",
        "noConsole": "warn"
      },
      "complexity": {
        "noExcessiveCognitiveComplexity": "warn",
        "noForEach": "off"
      },
      "style": {
        "useConst": "error",
        "useTemplate": "warn"
      },
      "correctness": {
        "noUnusedVariables": "error"
      }
    }
  },
  "javascript": {
    "formatter": {
      "quoteStyle": "single",
      "semicolons": "always",
      "trailingCommas": "all",
      "arrowParentheses": "always"
    }
  }
}
```

`useIgnoreFile` needs a `.gitignore` to exist. Import sorting and JSON formatting
are on by default. Warnings do not fail
`biome ci`: use `"error"` for rules that must block, or `--error-on-warnings`.

### npm Scripts

```json
{
  "scripts": {
    "lint": "biome check .",
    "lint:fix": "biome check --write .",
    "format": "biome format --write .",
    "check": "biome ci ."
  }
}
```

## Ruff Configuration (Python)

### Installation

```bash
uv add --group dev ruff
```

### pyproject.toml Template

```toml
[tool.ruff]
# Target Python version
target-version = "py312"

# Line length
line-length = 100

# Exclude directories
exclude = [
    ".git",
    ".venv",
    "__pycache__",
    "dist",
    "build",
    "*.egg-info",
]

[tool.ruff.lint]
# Rule selection
select = [
    "E",      # pycodestyle errors
    "F",      # pyflakes
    "I",      # isort
    "N",      # pep8-naming
    "UP",     # pyupgrade
    "B",      # flake8-bugbear
    "C4",     # flake8-comprehensions
    "SIM",    # flake8-simplify
    "TC",     # flake8-type-checking
    "PTH",    # flake8-use-pathlib
    "RUF",    # Ruff-specific rules
]

# Rules to ignore
ignore = [
    "E501",   # Line too long (handled by formatter)
    "B008",   # Function call in default argument
]

# Per-file ignores
[tool.ruff.lint.per-file-ignores]
"__init__.py" = ["F401"]  # Unused imports
"tests/**/*.py" = ["S101"]  # Use of assert; matters only if "S" is selected

[tool.ruff.lint.isort]
known-first-party = ["your_package"]
force-sort-within-sections = true

[tool.ruff.lint.mccabe]
max-complexity = 10

[tool.ruff.format]
# Formatter options
quote-style = "double"
indent-style = "space"
line-ending = "auto"
```

## Clippy Configuration (Rust)

### Cargo.toml Template

```toml
[lints.clippy]
# Enable pedantic lints
pedantic = { level = "warn", priority = -1 }

# `all` covers correctness, suspicious, complexity, perf and style. Groups need a
# lower priority than single lints: Cargo ignores the order of the table, and
# clippy's lint_groups_priority reports a group left at priority 0
all = { level = "warn", priority = -1 }

# Allow some pedantic lints that are too noisy
module-name-repetitions = "allow"
missing-errors-doc = "allow"
missing-panics-doc = "allow"

# Deny specific dangerous patterns
unwrap-used = "deny"
expect-used = "deny"
panic = "deny"

[lints.rust]
unsafe-code = "deny"
missing-docs = "warn"
```

`unwrap-used` and `expect-used` also fire in tests. Allow them there:

```toml
# clippy.toml
allow-unwrap-in-tests = true
allow-expect-in-tests = true
allow-panic-in-tests = true
```

### Workspace Configuration

```toml
[workspace.lints.clippy]
pedantic = { level = "warn", priority = -1 }
all = { level = "warn", priority = -1 }

[workspace.lints.rust]
unsafe-code = "deny"
```

```toml
# Each member crate: without this the workspace lints do not apply to it
[lints]
workspace = true
```

### Run Command

```bash
cargo clippy --all-targets --all-features -- -D warnings
```

## Migration Guides

### Flake8/isort/black to Ruff

1. Install Ruff: `uv add --group dev ruff`
2. Configure in `pyproject.toml` (see [§ pyproject.toml Template](#pyprojecttoml-template))
3. Remove old tools: `uv remove flake8 isort black pyupgrade`
4. Remove old config files: `rm .flake8 .isort.cfg`
5. Update pre-commit hooks (see [§ Pre-commit Integration](#pre-commit-integration))

### ESLint to Biome

1. Install Biome: `bun add --dev --exact @biomejs/biome`
2. Import the rules while ESLint is still installed: `bunx biome init`, then `bunx biome migrate eslint --write` and `bunx biome migrate prettier --write`
3. Check `linter.includes`: one `"**"`, first, then only `!` entries (a second `"**"` re-includes excluded files)
4. Remove ESLint: `bun remove eslint @typescript-eslint/parser @typescript-eslint/eslint-plugin`
5. Remove its config files (`.eslintrc*`, `eslint.config.*`, `.eslintignore`)
6. Update npm scripts and pre-commit hooks

Plugin coverage and the full procedure: `migration-patterns-plugin:eslint-to-biome`.

## Pre-commit Integration

### Biome

```yaml
repos:
  - repo: local
    hooks:
      - id: biome-check
        name: biome check
        entry: npx --no-install @biomejs/biome check --write --files-ignore-unknown=true --no-errors-on-unmatched
        language: system
        types: [text]
        files: "\\.(jsx?|tsx?|[cm][jt]s|jsonc?|css)$"
```

It runs the version pinned in `package.json`. In a repo without one, use the
`biomejs/pre-commit` mirror with `rev` alone: each tag installs the Biome of the
same number.

### Ruff

```yaml
repos:
  - repo: https://github.com/astral-sh/ruff-pre-commit
    rev: v0.17.8
    hooks:
      - id: ruff-check
        args: [--fix]
      - id: ruff-format
```

### Clippy

```yaml
repos:
  - repo: local
    hooks:
      - id: clippy
        name: clippy
        entry: cargo clippy --all-targets --all-features -- -D warnings
        language: system
        types: [rust]
        pass_filenames: false
```

## CI/CD Integration

### GitHub Actions - Biome

```yaml
- name: Run Biome
  run: npx @biomejs/biome ci .
```

### GitHub Actions - Ruff

```yaml
- name: Run Ruff
  run: |
    uv run ruff check .
    uv run ruff format --check .
```

### GitHub Actions - Clippy

```yaml
- name: Run Clippy
  run: cargo clippy --all-targets --all-features -- -D warnings
```

## Compliance Report Template

```
Linting Configuration Compliance Report
========================================
Project: [name]
Language: [TypeScript | Python | Rust]
Linter: [Biome 2.x | Ruff 0.x | Clippy 1.x]

Configuration:
  Config file             biome.json                 [EXISTS | MISSING]
  Linter enabled          true                       [ENABLED | DISABLED]
  Rules configured        recommended + custom       [CONFIGURED | MINIMAL]
  Formatter integrated    biome format               [CONFIGURED | SEPARATE]
  Ignore patterns         node_modules, dist         [CONFIGURED | INCOMPLETE]

Rules:
  Recommended             enabled                    [ENABLED | DISABLED]
  Suspicious              enabled                    [ENABLED | DISABLED]
  Complexity              enabled                    [ENABLED | DISABLED]
  Performance             enabled                    [ENABLED | N/A]
  Style                   enabled                    [ENABLED | N/A]

Scripts:
  lint command            package.json scripts       [CONFIGURED | MISSING]
  lint:fix                package.json scripts       [CONFIGURED | MISSING]

Integration:
  Pre-commit hook         .pre-commit-config.yaml    [CONFIGURED | MISSING]
  CI/CD check             .github/workflows/         [CONFIGURED | MISSING]

Overall: [X issues found]
```
