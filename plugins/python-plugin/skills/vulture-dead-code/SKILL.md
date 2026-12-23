---
created: 2025-12-16
modified: 2026-12-22
reviewed: 2026-12-22
name: vulture-dead-code
description: Vulture and deadcode tools for detecting unused Python code (functions, classes, imports). Use when cleaning up codebases or removing dead code. Triggers vulture, deadcode.
user-invocable: false
allowed-tools: Bash(vulture *), Bash(deadcode *), Read, Grep, Glob
---

# Vulture and deadcode - Dead Code Detection

Tools for finding unused Python code including functions, classes, variables, imports, and attributes.

## When to Use This Skill

| Use this skill when... | Use another tool instead when... |
|------------------------|----------------------------------|
| Detecting unused functions, classes, variables | Finding unused imports only (use `ruff --select F401`) |
| Cleaning up dead code in a codebase | Checking type correctness (use basedpyright) |
| Enforcing code hygiene in CI | Formatting code (use ruff format) |
| Generating whitelists for false positives | Unused imports, locals and arguments with autofix (use ruff `F401`, `F841`, `ARG`) |

## Overview

Both parse the AST and match names across the files they are given; neither runs the code.

| Feature | Vulture | deadcode |
|---------|---------|----------|
| **Findings** | Confidence per kind of code (60, 90 or 100%) | Rule codes (`DC01`-`DC13`) |
| **Suppression** | Whitelist module, `ignore_names`, `ignore_decorators` | `ignore-*` options, `# noqa: DC02` |
| **Unreachable code** | Yes, 100% | Yes, `DC09` and `DC13` |
| **Autofix** | No | `--fix` (preview with `--fix --dry`) |
| **Also finds** | Unused arguments | Commented-out code, empty files |

## Installation

```bash
# Install vulture
uv add --dev vulture

# Install deadcode (newer alternative)
uv add --dev deadcode

# Install both for comparison
uv add --dev vulture deadcode
```

## Vulture

Confidence follows the kind of code, not how sure the analysis is:

| Code | Confidence |
|------|-----------|
| Function argument, unreachable code | 100% |
| Import | 90% |
| Function, class, method, property, attribute, variable | **60%** |

**`--min-confidence` above 60 hides every unused function and class.** Use 80 or
more only as a noise-free gate for imports, arguments and unreachable code. To
find dead functions, keep the default and whitelist the false positives.

```bash
vulture .                                     # everything
vulture src/ tests/                           # pass tests too, or test-only use looks unused
vulture src/ --sort-by-size                   # largest dead code first
vulture src/ --exclude "*/migrations/*,*/conftest.py"
vulture src/ --make-whitelist > vulture_whitelist.py
vulture src/ vulture_whitelist.py             # the whitelist is one more path to scan
```

Exit code: 0 clean, 3 dead code found, 1 or 2 for bad input or arguments.

```toml
[tool.vulture]
paths = ["src", "tests", "vulture_whitelist.py"]
exclude = ["*/migrations/*"]          # matched against absolute paths
ignore_decorators = ["@app.route", "@pytest.fixture"]   # the leading @ is required
ignore_names = ["visit_*", "do_*"]
```

## deadcode

```bash
deadcode .                                    # a path is required
deadcode . --fix --dry                        # preview removals
deadcode . --fix                              # apply them
deadcode . --count                            # number of findings only
deadcode . --ignore-rules DC12                # skip commented-out code
```

Exit code: 0 clean, 1 dead code found, 2 bad arguments.

```toml
[tool.deadcode]
exclude = ["*/migrations/*"]
ignore-names = ["main"]
ignore-names-in-files = ["*/settings.py"]
ignore-names-if-decorated-with = ["@app.*", "@pytest.fixture"]  # the leading @ is required
ignore-definitions-if-inherits-from = ["BaseModel"]
```

## Choosing Between Tools

| Choose Vulture when... | Choose deadcode when... |
|------------------------|------------------------|
| False positives are best listed in one reviewed file | Rules fit decorators, base classes or file globs |
| Unused arguments matter | You want `--fix` |
| A 90%+ gate with no false positives is enough for CI | CI should also fail on unused functions |

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Imports, arguments, unreachable code | `vulture --min-confidence 80 .` |
| Unused functions and classes | `vulture . vulture_whitelist.py` |
| Generate whitelist | `vulture . --make-whitelist > vulture_whitelist.py` |
| Same check with deadcode | `deadcode . --no-color` |
| Preview removals | `deadcode . --fix --dry` |

For detailed examples, advanced patterns, and best practices, see [REFERENCE.md](REFERENCE.md).
