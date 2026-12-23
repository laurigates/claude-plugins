# Vulture and deadcode - Reference

Suppression, CI and pre-commit setup for [SKILL.md](SKILL.md). Checked against
vulture 2.16 and deadcode 2.7.

## Vulture whitelist

`--make-whitelist` prints one line per finding: `_.name` for methods and instance
attributes, the bare name for everything else. It is a Python module that *uses*
each name, so keep only real false positives and say why each is one:

```python
# vulture_whitelist.py
handle_event  # unused function (src/plugin.py:12): loaded by entry point
db_table  # unused variable (src/models.py:30): read by Django
_.on_load  # unused method (src/plugin.py:20): called by the host
```

Pass the file as a path (`vulture src/ vulture_whitelist.py`) or list it in
`[tool.vulture] paths`. A name deleted from the code stays in the whitelist
without a warning, so regenerate and diff it now and then.

## False positives

| Pattern | Vulture | deadcode |
|---------|---------|----------|
| Route handler, fixture, CLI command | `ignore_decorators = ["@app.route"]` | `ignore-names-if-decorated-with = ["@app.*"]` |
| ORM or Pydantic model fields | whitelist the names | `ignore-bodies-if-inherits-from = ["BaseModel"]` |
| `getattr()` or plugin lookup | whitelist, or `ignore_names` | `ignore-names` |
| Public API of a library | whitelist, or scan the tests too | `ignore-names-in-files` |
| `setUp`, `tearDown` | whitelist | ignored in test files already |
| Unused argument kept for a signature | prefix `_`, or `del arg` | not reported |
| One line | `# noqa: F401` (import), `# noqa: F841` (local) | `# noqa: DC02`, or `# noqa: DC` for the whole expression |

`@abstractmethod` and `@override` definitions are always ignored by deadcode.

## deadcode rules

| Code | Finds | Code | Finds |
|------|-------|------|-------|
| DC01 | variable | DC07 | import |
| DC02 | function | DC08 | property |
| DC03 | class | DC09 | unreachable body of a condition or loop |
| DC04 | method | DC11 | empty file |
| DC05 | attribute | DC12 | commented-out code |
| DC06 | name | DC13 | code after `return`, `raise`, `continue`, `break` |

## Cleaning up a codebase

```bash
vulture . --min-confidence 80                      # 1. imports, arguments, unreachable code
vulture . --sort-by-size                           # 2. functions and classes, largest first
vulture . --make-whitelist > vulture_whitelist.py  # 3. what is left; delete the true findings
vulture . vulture_whitelist.py                     # 4. the gate
```

Run it again after deleting: code used only by dead code shows up in the next
vulture run. deadcode reports such chains in one run. Before deleting a public
name, check for use outside the scanned paths (templates, config, other repos).

## CI

```yaml
name: Dead code
on: [push, pull_request]
jobs:
  vulture:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4.4.0
      - uses: astral-sh/setup-uv@v2.1.2
      - run: uv sync --dev
      - run: uv run vulture        # paths come from [tool.vulture]
      # or: uv run deadcode . --no-color
```

## Pre-commit

The vulture hook passes no file names, because a check of only the changed
files would report everything they define. Set `paths` in `[tool.vulture]`. The
deadcode hook does pass changed files, so override that:

```yaml
# .pre-commit-config.yaml
repos:
  - repo: https://github.com/jendrikseipp/vulture
    rev: v2.16
    hooks:
      - id: vulture

  - repo: https://github.com/albertas/deadcode
    rev: v2.7.0
    hooks:
      - id: deadcode
        args: ['.']
        pass_filenames: false
```
