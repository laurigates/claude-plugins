---
created: 2025-12-16
modified: 2026-12-22
reviewed: 2026-12-22
description: "Memory profiling with pytest-memray for Python. Use when setting up memory profiling, adding CI memory regression detection, or setting memory thresholds."
allowed-tools: Glob, Grep, Read, Write, Edit, Bash(find *), Bash(uv add *), Bash(uv run pytest *), Bash(uv run memray flamegraph *), AskUserQuestion, TodoWrite, WebSearch, WebFetch
args: "[--check-only] [--fix] [--threshold <mb>] [--native]"
argument-hint: "[--check-only] [--fix] [--threshold <mb>] [--native]"
name: configure-memory-profiling
---

# /configure:memory-profiling

Check and configure memory profiling infrastructure for Python projects using pytest-memray.

## When to Use This Skill

| Use this skill when... | Use another approach when... |
|------------------------|------------------------------|
| Setting up memory profiling for a Python project from scratch | Project is not Python — memray/pytest-memray are Python-only |
| Adding pytest-memray integration for CI memory regression detection | Profiling CPU performance — use cProfile or py-spy instead |
| Configuring memory leak detection in test suites | Running load/stress tests — use `/configure:load-tests` |
| Setting memory thresholds and allocation benchmarks for CI | Quick one-off memory check — run `uv run pytest --memray` directly |
| Enabling native C extension stack tracking for deep profiling | Profiling production systems live — use memray standalone or Grafana |

## Context

- Project root: !`pwd`
- Python project: !`find . -maxdepth 1 \( -name 'pyproject.toml' -o -name 'setup.py' \)`
- pytest-memray installed: !`find . -maxdepth 1 \( -name 'pyproject.toml' -o -name 'requirements*.txt' \) -exec grep 'pytest-memray' {} +`
- memray installed: !`find . -maxdepth 1 \( -name 'pyproject.toml' -o -name 'requirements*.txt' \) -exec grep 'memray' {} +`
- Conftest fixtures: !`find . -path '*/tests/*' -maxdepth 2 -name 'conftest.py' -exec grep -l 'memray' {} +`
- Memory test files: !`find . -path '*/tests/*' -maxdepth 3 \( -name '*memory*' -o -name '*memray*' \)`
- Benchmark tests: !`find . -path '*/tests/*' -maxdepth 3 -type d -name 'benchmarks'`
- CI workflows: !`find . -path '*/.github/workflows/*' -maxdepth 3 -name '*memory*'`
- Memory reports dir: !`find . -maxdepth 1 -type d -name 'memory-reports'`

## Parameters

Parse from `$ARGUMENTS`:

- `--check-only`: Report memory profiling compliance status without modifications
- `--fix`: Apply all fixes automatically without prompting
- `--threshold <mb>`: Set default memory threshold in MB (default: 100)
- `--native`: Enable native stack tracking for C extensions

**Supported tools:**

| Tool | Best For |
|------|----------|
| pytest-memray (recommended) | Test-integrated profiling, CI/CD memory limits, leak detection |
| memray standalone | Deep analysis, flame graphs, production profiling |
| tracemalloc | Quick debugging, no dependencies, lightweight |

## Execution

Execute this memory profiling configuration check:

### Step 1: Verify this is a Python project

Read the context values. If no `pyproject.toml` or `setup.py` is found, report "Not a Python project" and stop.

### Step 2: Check latest tool versions

Use WebSearch or WebFetch to verify current versions:

1. **pytest-memray**: Check [PyPI](https://pypi.org/project/pytest-memray/)
2. **memray**: Check [PyPI](https://pypi.org/project/memray/)

### Step 3: Analyze current memory profiling setup

Check for complete setup:

- pytest-memray installed as dev dependency
- memray backend installed
- pytest configuration in pyproject.toml (`memray = true`, only if the report is wanted on every run)
- Memory limit tests using `@pytest.mark.limit_memory`
- Leak tests using `@pytest.mark.limit_leaks`
- Native tracking configured (if `--native` flag)
- CI/CD integration configured
- Reports directory exists

### Step 4: Generate compliance report

Print a compliance report covering:
- Installation status (pytest-memray, memray, pytest versions)
- Configuration (pytest integration, markers, leak detection, native tracking)
- Test coverage (memory limit tests, allocation benchmarks)
- CI/CD integration (workflow, threshold, artifact upload, trend tracking)

End with overall issue count and recommendations.

If `--check-only` is set, stop here.

### Step 5: Install and configure pytest-memray (if --fix or user confirms)

1. Install pytest-memray: `uv add --group dev pytest-memray`
2. If `--native`, set `native = true` under `[tool.pytest.ini_options]`, or pass `--native` to pytest. It is an option, not an extra package; stacks are readable only with debug symbols
3. Add `memory-reports/` to `.gitignore` and create it when a report is written

The plugin registers its markers itself. `limit_memory` and `limit_leaks` are enforced
on every run, with or without `--memray`; `--memray` adds the report.

### Step 6: Create memory profiling test files

Put limits on tests of the project's own memory-heavy code, with the threshold from
`--threshold`:

```python
import pytest


@pytest.mark.limit_memory("100 MB")  # peak of everything the test allocates
def test_import_stays_within_budget(large_file):
    import_records(large_file)


@pytest.mark.limit_leaks("1 MB")  # per call site: allocated in the test, never freed
def test_repeated_parse_does_not_leak():
    for _ in range(100):
        parse(SAMPLE)
```

Warm caches and lazy imports before the measured part of a `limit_leaks` test, or they
count as leaks. Set a limit from a measured run plus a margin: memray counts
allocations, not resident memory, so numbers from `top` do not carry over.

### Step 7: Add package scripts

Add memory profiling commands to Makefile or pyproject.toml:
- `test-memory`: `uv run pytest --memray`
- `test-memory-report`: `uv run pytest --memray --memray-bin-path=memory-reports`, then `uv run memray flamegraph` on one of the `.bin` files
- `test-memory-leaks`: `uv run pytest -m limit_leaks`
- `test-memory-native`: `uv run pytest --memray --native`

### Step 8: Configure CI/CD integration

Create `.github/workflows/memory-profiling.yml` with:
- The marked tests on pull requests (`-m "limit_memory or limit_leaks"`); they fail on a regression
- `--memray-bin-path=memory-reports` and an artifact upload with `if: failure()`

`--fail-on-increase` compares with the last successful run stored in `.pytest_cache`,
so in CI it needs that directory restored from a cache.

### Step 9: Update standards tracking

Update `.project-standards.yaml`:

```yaml
components:
  memory_profiling: "2025.1"
  memory_profiling_tool: "pytest-memray"
  memory_profiling_threshold_mb: 100
  memory_profiling_leak_tests: true
  memory_profiling_ci: true
  memory_profiling_native: false
checked:
  memory_profiling: "[YYYY-MM-DD]"
```

### Step 10: Print final compliance report

Print a summary of packages installed, configuration applied, test files created, commands available, CI/CD configured, and next steps for the user.

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick compliance check | `/configure:memory-profiling --check-only` |
| Auto-fix all issues | `/configure:memory-profiling --fix` |
| Run memory tests | `uv run pytest --memray` |
| Detect memory leaks | `uv run pytest -m limit_leaks` |
| Run with native tracking | `uv run pytest --memray --native` |
| Generate flamegraph | `uv run memray flamegraph memory-reports/<file>.bin` |

## Flags

| Flag | Description |
|------|-------------|
| `--check-only` | Report status without offering fixes |
| `--fix` | Apply all fixes automatically without prompting |
| `--threshold <mb>` | Set default memory threshold in MB (default: 100) |
| `--native` | Enable native stack tracking for C extensions |

## Examples

```bash
# Check compliance and offer fixes
/configure:memory-profiling

# Check only, no modifications
/configure:memory-profiling --check-only

# Auto-fix with custom threshold
/configure:memory-profiling --fix --threshold 200

# Enable native tracking for C extensions
/configure:memory-profiling --fix --native
```

## Error Handling

- **Not a Python project**: Skip with message, suggest manual setup
- **pytest not installed**: Offer to install pytest first
- **memray not supported**: Note platform limitations (Linux/macOS only)
- **Native frames without names**: Debug symbols are missing
- **CI workflow exists**: Offer to update or skip

## See Also

- `/configure:tests` - Configure testing frameworks
- `/configure:coverage` - Code coverage configuration
- `/configure:load-tests` - Load and performance testing
- `/configure:all` - Run all compliance checks
- **pytest-memray docs**: https://pytest-memray.readthedocs.io
- **memray docs**: https://bloomberg.github.io/memray
