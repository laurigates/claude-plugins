# Python Development - Detailed Reference

## Complete pyproject.toml Configuration

```toml
[project]
name = "my-awesome-project"
version = "0.1.0"
description = "A modern Python project"
readme = "README.md"
authors = [
    { name = "Your Name", email = "you@example.com" }
]
license = "MIT"
requires-python = ">=3.10"
keywords = ["python", "modern", "uv"]
classifiers = [
    "Development Status :: 4 - Beta",
    "Programming Language :: Python :: 3",
    "Programming Language :: Python :: 3.10",
    "Programming Language :: Python :: 3.11",
    "Programming Language :: Python :: 3.12",
]

dependencies = [
    "requests>=2.31.0",
    "pydantic>=2.0.0",
]

[dependency-groups]
dev = [
    "pytest>=8.0.0",
    "pytest-cov>=4.0.0",
    "ty>=0.0.10",
    "ruff>=0.1.0",
]
docs = [
    "sphinx>=7.0.0",
    "sphinx-rtd-theme>=2.0.0",
]
security = [
    "bandit>=1.7.0",
    "safety>=3.0.0",
]

[project.urls]
Homepage = "https://github.com/user/project"
Documentation = "https://project.readthedocs.io"
Repository = "https://github.com/user/project.git"
Issues = "https://github.com/user/project/issues"

[build-system]
requires = ["hatchling"]
build-backend = "hatchling.build"

[tool.hatch.build.targets.wheel]
packages = ["src/my_awesome_project"]
```

## Advanced ruff Configuration

```toml
[tool.ruff]
target-version = "py310"
line-length = 88
fix = true

[tool.ruff.lint]
select = [
    "E",    # pycodestyle errors
    "W",    # pycodestyle warnings
    "F",    # pyflakes
    "I",    # isort
    "B",    # flake8-bugbear
    "C4",   # flake8-comprehensions
    "UP",   # pyupgrade
    "ARG",  # flake8-unused-arguments
    "SIM",  # flake8-simplify
    "TC",   # flake8-type-checking
    "PTH",  # flake8-use-pathlib
]
ignore = [
    "E501",  # line too long, handled by formatter
    "B008",  # do not perform function calls in argument defaults
]

[tool.ruff.lint.per-file-ignores]
"__init__.py" = ["F401"]  # unused imports in __init__.py
"tests/**/*.py" = ["ARG", "S101"]  # allow assert statements in tests

[tool.ruff.lint.isort]
known-first-party = ["my_awesome_project"]

[tool.ruff.format]
quote-style = "double"
indent-style = "space"
skip-magic-trailing-comma = false
```

## Type Checking Configuration

```toml
[tool.ty.environment]
python-version = "3.10"

[tool.ty.src]
exclude = ["tests/fixtures/**"]

[tool.ty.rules]
possibly-unresolved-reference = "warn"
```

## pytest Configuration

```toml
[tool.pytest.ini_options]
minversion = "8.0"
addopts = [
    "--strict-markers",
    "--strict-config",
]
testpaths = ["tests"]
markers = [
    "slow: marks tests as slow",
    "integration: marks tests as integration tests",
]
```

Pass coverage flags in CI (`--cov=src --cov-report=xml --cov-fail-under=95`).
In `addopts` the threshold also fails every single-test run.

## Advanced Debugging Patterns

```python
# Strategic debugging with pdb
import pdb

def problematic_function(data):
    pdb.set_trace()  # Breakpoint for interactive debugging
    # Or use breakpoint() in Python 3.7+
    result = complex_operation(data)
    return result

# Conditional breakpoints
if suspicious_condition:
    breakpoint()  # Only debug when condition is met

# Post-mortem debugging
import sys
import pdb

try:
    risky_operation()
except Exception:
    pdb.post_mortem()  # Debug at exception point

# Memory leak detection
import tracemalloc
tracemalloc.start()

# ... code to profile ...

current, peak = tracemalloc.get_traced_memory()
print(f"Current memory usage: {current / 10**6:.1f} MB")
tracemalloc.stop()

# Exception context preservation
import traceback

try:
    problematic_code()
except Exception as e:
    tb_str = traceback.format_exc()
    # Log or analyze the complete traceback
```

## Django/Flask Debugging

```python
# Django settings.py for debugging
DEBUG = True
INTERNAL_IPS = ['127.0.0.1']  # For debug toolbar

# Django debug toolbar
INSTALLED_APPS += ['debug_toolbar']
MIDDLEWARE += ['debug_toolbar.middleware.DebugToolbarMiddleware']

# Flask debugging
app = Flask(__name__)
app.debug = True
app.config['PROPAGATE_EXCEPTIONS'] = True

# Werkzeug debugger PIN
import os
os.environ['WERKZEUG_DEBUG_PIN'] = 'off'  # Disable PIN in development
```

## CI/CD Integration

### Pre-commit Configuration

```yaml
# .pre-commit-config.yaml
repos:
  - repo: https://github.com/astral-sh/ruff-pre-commit
    rev: v0.17.8
    hooks:
      - id: ruff-check
        args: [--fix]
      - id: ruff-format

  - repo: https://github.com/astral-sh/ty-pre-commit
    rev: v1.5.0
    hooks:
      - id: ty

  - repo: https://github.com/PyCQA/bandit
    rev: 1.9.4
    hooks:
      - id: bandit
        args: ["-c", "pyproject.toml"]
```

### GitHub Actions Workflow

```yaml
# .github/workflows/ci.yml
name: CI

on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest
    strategy:
      matrix:
        python-version: ["3.10", "3.11", "3.12"]

    steps:
      - uses: actions/checkout@v4.4.0

      - name: Install uv
        uses: astral-sh/setup-uv@v3.2.4
        with:
          version: "latest"

      - name: Set up Python
        run: uv python install ${{ matrix.python-version }}

      - name: Install dependencies
        run: uv sync --all-extras --dev

      - name: Run ruff
        run: uv run ruff check .

      - name: Run type checking
        run: uv run ty check --no-progress

      - name: Run tests
        run: uv run pytest --cov --cov-report=xml

      - name: Upload coverage
        uses: codecov/codecov-action@v3.1.6
```

## Migration from Poetry

```bash
uvx migrate-to-uv --dry-run   # print the converted pyproject.toml
uvx migrate-to-uv             # rewrite it and create uv.lock
```

`uv init` refuses to run where a `pyproject.toml` already exists. Commit first:
the tool edits `pyproject.toml` in place and removes `poetry.lock`.

## Troubleshooting Guide

```bash
# Dependency conflicts
uv lock --resolution=highest           # Prefer newer versions
uv add package --no-sync              # Add without syncing

# Environment issues
uv cache clean                         # Clean cache
uv python install --reinstall 3.12     # Reinstall Python

# Build issues
uv build --sdist                       # Build source distribution only
uv build --wheel                       # Build wheel only
```
