# UV Tool Management - Reference

Version pinning, sources, plugins, migration from pipx, CI, Docker and
troubleshooting. The everyday commands are in [SKILL.md](SKILL.md).

## Contents

- [Versions and upgrades](#versions-and-upgrades)
- [Installation sources](#installation-sources)
- [Extra packages in a tool environment](#extra-packages-in-a-tool-environment)
- [uvx](#uvx)
- [Migration from pipx](#migration-from-pipx)
- [A shared tool list](#a-shared-tool-list)
- [CI and Docker](#ci-and-docker)
- [Troubleshooting](#troubleshooting)

---

## Versions and Upgrades

The specifier given at install time is recorded, and `uv tool upgrade` stays
inside it:

| Installed as | `uv tool upgrade ruff` |
|---|---|
| `uv tool install ruff` | Newest release |
| `uv tool install 'ruff>=0.14,<0.15'` | Newest 0.14.x |
| `uv tool install ruff@0.14.0` | `Nothing to upgrade` (exact pin) |

```bash
uv tool install ruff@latest        # replace any pin with the newest release
uv tool upgrade --all              # every tool, each within its range
uv tool upgrade --all --python 3.13   # rebuild the environments on another Python
uv tool install ruff --reinstall   # same version, fresh environment
```

One version of a tool is installed at a time; there is no pipx-style `--suffix`.
For a second version use uvx: `uvx ruff@0.14.0 check .`.

---

## Installation Sources

```bash
uv tool install httpie                                        # PyPI
uv tool install git+https://github.com/user/tool@v1.0.0       # Git: tag, branch or commit
uv tool install --editable ./my-tool                          # local, follows source edits
uv tool install 'mkdocs[i18n]'                                # with an extra
uv tool install --python 3.12 my-tool                         # specific interpreter
```

A package without console scripts is refused: `uv tool install requests` ends in
`No executables are provided by package` and removes the environment again. Use
`uv add` for libraries.

---

## Extra Packages in a Tool Environment

```bash
# Plugin that the tool imports
uv tool install mkdocs --with mkdocs-material

# Also expose another package's executables
uv tool install ansible --with-executables-from ansible-core
```

`--with` replaces `pipx inject`. Repeat the full list when reinstalling; it is
part of the tool's definition, not an addition to the existing environment.

---

## uvx

`uvx` is `uv tool run`. It uses a cached throwaway environment, and an installed
tool of the same name when no version is given.

```bash
uvx ruff@latest check .                      # ignore the installed version and the cache
uvx 'ruff>=0.14,<0.15' check .               # version range
uvx --from build pyproject-build             # command name differs from the package
uvx --from git+https://github.com/user/project tool --help
uvx --with rich python -c 'import rich'      # python with extra packages
echo 'print("hello")' | uvx python -         # script on stdin
```

Options for uvx go before the tool name; everything after it goes to the tool.

---

## Migration from pipx

| pipx | uv |
|------|----|
| `pipx install tool` | `uv tool install tool` |
| `pipx run tool` | `uvx tool` |
| `pipx run --spec pkg cmd` | `uvx --from pkg cmd` |
| `pipx inject tool dep` | `uv tool install tool --with dep` |
| `pipx upgrade-all` | `uv tool upgrade --all` |
| `pipx list` | `uv tool list` |
| `pipx uninstall tool` | `uv tool uninstall tool` |
| `pipx ensurepath` | `uv tool update-shell` |

Both put executables in `~/.local/bin`, so uv stops with `Executable already
exists` while the pipx copy is there:

```bash
#!/usr/bin/env bash
set -euo pipefail
pipx list --short > pipx-tools.txt   # One "name version" per line
while read -r tool _version; do
    uv tool install --force "$tool"
done < pipx-tools.txt
uv tool list
# After checking the tools: `pipx uninstall-all`. It leaves the executables that uv
# has taken over in place.
```

Injected packages are not in that list; `pipx list --include-injected` shows them.

---

## A Shared Tool List

```bash
#!/usr/bin/env bash
set -euo pipefail
tools=(
    "ruff>=0.17"
    "pre-commit>=4"
    "httpie"
)
for tool in "${tools[@]}"; do
    uv tool install "$tool"
done
```

For tools that belong to one repository, `uv add --dev` records them in `uv.lock`
and needs no script.

---

## CI and Docker

```yaml
# GitHub Actions, after astral-sh/setup-uv
- name: Lint
  run: uvx ruff@0.17.8 check .
```

In an image, install into a directory already on `PATH`; the default
`/root/.local/bin` is not:

```dockerfile
FROM python:3.13-slim
COPY --from=ghcr.io/astral-sh/uv:latest /uv /usr/local/bin/uv
ENV UV_TOOL_BIN_DIR=/usr/local/bin UV_TOOL_DIR=/opt/uv/tools
RUN uv tool install ruff
CMD ["ruff", "check", "."]
```

`UV_TOOL_DIR` and `UV_TOOL_BIN_DIR` are environment variables only. There are no
`tool-dir` or `tool-bin-dir` keys in `uv.toml` or `[tool.uv]`; uv ignores them
with a warning.

---

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Shell cannot find the command after install | Executables directory not on `PATH` | `uv tool update-shell`, then a new shell |
| `Executable already exists` | Another installer owns that file | Uninstall that copy, or `--force` |
| `uv tool upgrade` says `Nothing to upgrade` | Exact pin or range from install time | `uv tool install <tool>@latest` |
| Old version still runs | Another copy earlier on `PATH` | `type -a ruff`, `uv tool list --show-paths` |
| Tool cannot import your project | Tools are isolated | `uv add --dev <tool>` and `uv run <tool>` |

---

## References

- [Tools guide](https://docs.astral.sh/uv/guides/tools/)
- [Tools concepts](https://docs.astral.sh/uv/concepts/tools/)
