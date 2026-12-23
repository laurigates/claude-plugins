# UV Python Versions - Reference

Install locations, environment variables, multi-version testing, CI and
troubleshooting. The everyday commands are in [SKILL.md](SKILL.md).

## Contents

- [Requesting a version](#requesting-a-version)
- [Install locations](#install-locations)
- [Settings and environment variables](#settings-and-environment-variables)
- [.python-version and requires-python](#python-version-and-requires-python)
- [Multi-version testing](#multi-version-testing)
- [CI](#ci)
- [Troubleshooting](#troubleshooting)

---

## Requesting a Version

Every `--python` option, `UV_PYTHON`, `.python-version` and `uv python …`
argument takes the same forms:

| Form | Example |
|------|---------|
| Minor or patch version | `3.12`, `3.12.4` |
| Range | `'>=3.11,<3.14'` |
| Implementation | `cpython@3.12`, `pypy@3.11`, `graalpy` |
| Free-threaded build | `3.14t` |
| Full key from `uv python list` | `cpython-3.12.4-linux-x86_64-gnu` |
| Interpreter path or command | `/usr/bin/python3`, `python3` |

A partial version such as `3.12` is satisfied by any installed 3.12 patch
release; it does not trigger an upgrade to the newest one.

CPython builds come from
[python-build-standalone](https://github.com/astral-sh/python-build-standalone):
relocatable, with no system dependencies. The last part of the key is the libc:
`gnu` for glibc, `musl` for Alpine, `none` on macOS and Windows.

---

## Install Locations

```bash
uv python dir          # interpreters
uv python dir --bin    # python3.x executables
uv python update-shell # put that bin directory on PATH
```

| | Linux and macOS | Override |
|---|---|---|
| Interpreters | `~/.local/share/uv/python/` | `UV_PYTHON_INSTALL_DIR` |
| Executables | `~/.local/bin/` | `UV_PYTHON_BIN_DIR` |

uv follows the XDG directories on macOS too, not `~/Library`. On Windows ask
`uv python dir`.

`uv python install 3.12` also links `python3.12` into the bin directory. Add
`--default` to link `python` and `python3` as well. `--force` replaces an
executable there that uv did not create; `--reinstall` downloads the version again.

A managed CPython takes roughly 90 MB. Remove one with `uv python uninstall 3.11.5`
rather than `rm -rf`, so the executables go with it.

---

## Settings and Environment Variables

| Variable | `[tool.uv]` setting | Effect |
|---|---|---|
| `UV_PYTHON` | — | Same as `--python` |
| `UV_PYTHON_DOWNLOADS` | `python-downloads` | `automatic`, `manual` (only `uv python install`) or `never` |
| `UV_PYTHON_PREFERENCE` | `python-preference` | `managed`, `only-managed`, `system`, `only-system` |
| `UV_MANAGED_PYTHON` / `UV_NO_MANAGED_PYTHON` | — | Same as `--managed-python` / `--no-managed-python` |
| `UV_PROJECT_ENVIRONMENT` | — | Path of the project environment instead of `.venv` |

A `python` key does not exist under `[tool.uv]`; uv warns and ignores it. State
the supported range in `[project] requires-python`.

`UV_SYSTEM_PYTHON=1` makes uv's pip interface install into the system interpreter. It does
not change which Python a project uses.

---

## `.python-version` and `requires-python`

| | `.python-version` | `requires-python` |
|---|---|---|
| Says | Which interpreter to develop with | Which interpreters the project supports |
| Used by | `uv run`, `uv sync`, `uv venv`, pyenv | Those, plus the resolver and installers |
| Written by | `uv python pin`, `uv init` | `uv init`, by hand |

```bash
uv init --python 3.12 my-project
cat my-project/.python-version             # 3.12
grep requires-python my-project/pyproject.toml   # requires-python = ">=3.12"
```

To support older versions, lower `requires-python` first and pin afterwards; the
pin must be inside the range.

`uv.lock` is resolved once for the whole `requires-python` range, so there is no
lock per Python version. `uv lock --python 3.11` only chooses the interpreter that
runs the resolution.

---

## Multi-Version Testing

```bash
#!/usr/bin/env bash
set -euo pipefail
for version in 3.11 3.12 3.13; do
    echo "=== Python $version ==="
    uv run --isolated --python "$version" pytest
done
```

To keep one environment per version between runs, name it:

```bash
UV_PROJECT_ENVIRONMENT=.venv-py311 uv run --python 3.11 pytest
```

Activating a hand-made environment and running `uv sync` does not install into
it: uv ignores the active environment, warns, and syncs `.venv`. Pass `--active`
when that is what you want.

---

## CI

```yaml
name: Test

on: [push, pull_request]

jobs:
  test:
    runs-on: ubuntu-latest
    strategy:
      matrix:
        python-version: ["3.11", "3.12", "3.13"]
    env:
      UV_PYTHON: ${{ matrix.python-version }}

    steps:
      - uses: actions/checkout@v4.4.0

      - name: Install UV
        uses: astral-sh/setup-uv@v1.0.7

      - name: Install dependencies
        run: uv sync --locked

      - name: Run tests
        run: uv run pytest
```

`UV_PYTHON` overrides `.python-version` for every step, and uv downloads the
interpreter when the runner has none. Without it a matrix over a pinned project
tests the pinned version in every job.

---

## Troubleshooting

| Symptom | Check | Fix |
|---|---|---|
| `No interpreter found for Python 3.x` | `uv python list --only-installed`; is `UV_PYTHON_DOWNLOADS` `never`? | `uv python install 3.x` |
| A new patch release is not listed | The download list ships inside uv | `self update` for a standalone uv, or upgrade uv with the tool that installed it |
| Wrong Python in a project | `uv python find --verbose`, `cat .python-version` | `uv python pin 3.x` |
| `incompatible with the project requires-python` | The pin or `--python` is outside the range | Change `requires-python` or the pin |
| Download fails behind a proxy | `uv python install 3.12 --verbose` | `--mirror` / `UV_PYTHON_INSTALL_MIRROR` |
| `python3.12: command not found` after install | `uv python dir --bin` is not on `PATH` | `uv python update-shell` |

---

## References

- [Installing Python](https://docs.astral.sh/uv/guides/install-python/)
- [Python versions](https://docs.astral.sh/uv/concepts/python-versions/)
- [Storage locations](https://docs.astral.sh/uv/reference/storage/)
