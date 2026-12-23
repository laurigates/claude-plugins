# ruff Formatting - Reference

Detailed reference material for ruff format advanced features, integrations, and patterns.

## Advanced Features

### Quote Styles

```bash
# Use single quotes
ruff format --config 'format.quote-style = "single"'

# Use double quotes (Black default)
ruff format --config 'format.quote-style = "double"'

# Leave quotes as written
ruff format --config 'format.quote-style = "preserve"'
```

**Quote Style Behavior**
```python
# double quotes (default)
greeting = "Hello, world!"
name = "Alice"

# single quotes
greeting = 'Hello, world!'
name = 'Alice'

# Triple quotes always use double (Black compatibility)
docstring = """
This is a docstring.
Always uses double quotes.
"""
```

### Indentation Styles

```toml
[tool.ruff.format]
# Space indentation (default, recommended)
indent-style = "space"

# Tab indentation (space is the default and most common)
indent-style = "tab"
```

### Line Endings

```toml
[tool.ruff.format]
# Auto-detect from existing files (default)
line-ending = "auto"

# Force Unix line endings (LF)
line-ending = "lf"

# Force Windows line endings (CRLF)
line-ending = "cr-lf"

# Use platform native
line-ending = "native"
```

### Docstring Code Formatting

```toml
[tool.ruff.format]
# Format code in docstrings (default: false)
docstring-code-format = true

# Control line length for docstring code
docstring-code-line-length = "dynamic"  # Uses main line-length
# or
docstring-code-line-length = 80  # Fixed length
```

**Example**
```python
def example():
    """
    Example function.

    ```python
    # This code will be formatted when docstring-code-format = true
    result = calculate(
        x=1,
        y=2,
        z=3,
    )
    ```
    """
    pass
```

### Magic Trailing Comma

```python
# When skip-magic-trailing-comma = false (default)
# Trailing comma forces multi-line
items = [
    "apple",
    "banana",
    "cherry",  # ← This comma forces expansion
]

# Without trailing comma, can be single-line
items = ["apple", "banana", "cherry"]

# When skip-magic-trailing-comma = true
# Trailing comma is ignored, formatter decides layout
```

## Integration Patterns

### Pre-commit Hook

```yaml
# .pre-commit-config.yaml
repos:
  - repo: https://github.com/astral-sh/ruff-pre-commit
    rev: v0.14.0
    hooks:
      # Lint fixes first, then the formatter
      - id: ruff-check
        args: [--fix]
      - id: ruff-format
```

### GitHub Actions

```yaml
# .github/workflows/format.yml
name: Format Check

on: [push, pull_request]

jobs:
  format:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4.4.0

      - name: Install ruff
        run: pip install ruff

      - name: Check formatting
        run: ruff format --check

```

### GitLab CI

```yaml
# .gitlab-ci.yml
Ruff Format:
  stage: build
  image: ghcr.io/astral-sh/ruff:0.14.0-alpine
  script:
    - ruff format --check --diff
  allow_failure: false
```

### Editor Integration

#### VS Code

```json
// .vscode/settings.json
{
  "[python]": {
    "editor.formatOnSave": true,
    "editor.defaultFormatter": "charliermarsh.ruff"
  },
  "ruff.lineLength": 100
}
```

#### Neovim

```lua
-- Using conform.nvim
require("conform").setup({
  formatters_by_ft = {
    python = { "ruff_format" },
  },
  format_on_save = {
    timeout_ms = 500,
    lsp_format = "fallback",
  },
})
```

## Common Patterns

### Format Check in CI

```bash
# Exit with error if not formatted
ruff format --check

# Show what would change
ruff format --diff

# Both check and show diff
ruff format --check --diff
```

### Format Only Changed Files

```bash
# Git: Format only modified files
git diff --name-only --diff-filter=d | grep '\.py$' | xargs ruff format

# Git: Format files in current branch
git diff --name-only main...HEAD | grep '\.py$' | xargs ruff format

# Git: Format staged files
git diff --cached --name-only --diff-filter=d | grep '\.py$' | xargs ruff format
```

### Combined with Linting

```bash
# Format first, then lint
ruff format && ruff check

# Format and lint with fixes
ruff format && ruff check --fix

# Check both without modifying
ruff format --check && ruff check
```

### Migration from Black

```bash
# 1. Update dependencies
pip uninstall black
pip install ruff

# 2. Port the configuration: ruff ignores [tool.black]
#    line-length     -> [tool.ruff] line-length
#    target-version  -> [tool.ruff] target-version (one version, not a list)
#    skip-string-normalization -> [tool.ruff.format] quote-style = "preserve"
#    extend-exclude  -> [tool.ruff] extend-exclude (globs, not a regex)

# 3. Test formatting
ruff format --diff

# 4. Format entire codebase
ruff format .

# 5. Update pre-commit config
# Replace black with ruff-format
```

## Excluding Files

### Configuration-based

```toml
[tool.ruff.format]
exclude = [
    "*.pyi",                    # Type stubs
    "**/migrations/*.py",       # Django migrations
    "generated/**/*.py",        # Generated code
]
```

### Command-line

`.venv`, `node_modules`, `__pycache__` and other tool directories are excluded by default.
`--exclude` replaces those defaults; `--extend-exclude` adds to them. Neither takes a
`{a,b}` alternation: commas separate patterns, so the braces are a glob error.

```bash
# Exclude patterns
ruff format --exclude "migrations" --exclude "*.pyi"

# Multiple patterns
ruff format --exclude migrations,generated

# Using extend-exclude (add to defaults)
ruff format --extend-exclude "legacy/"
```

## Notebook Support

### Jupyter Notebooks

```bash
# Format Jupyter notebooks
ruff format notebook.ipynb

# Check notebook formatting
ruff format --check *.ipynb

# Exclude notebooks
ruff format --exclude "*.ipynb"
```

**Configuration**
```toml
[tool.ruff.format]
# Include notebooks by default
# Exclude if needed:
exclude = ["*.ipynb"]

[tool.ruff.lint.per-file-ignores]
"*.ipynb" = ["E501"]  # Ignore line length in notebooks
```

## Black Migration Checklist

- [ ] Remove Black from dependencies
- [ ] Add ruff to dependencies
- [ ] Update pre-commit config (black -> ruff-format)
- [ ] Update CI/CD pipelines
- [ ] Test with `ruff format --diff`
- [ ] Format entire codebase
- [ ] Update editor configuration
- [ ] Document in team guidelines
