---
created: 2026-09-02
modified: 2026-12-23
reviewed: 2026-12-23
name: typer-cli-completion
description: Generate Typer/Click shell completions from a non-shell parent, bypassing shellingham. Use when `--install-completion` prints "Shell None is not supported", or when generating them in CI or Docker.
user-invocable: false
allowed-tools: Glob, Grep, Read, Edit, Write
---

# Typer/Click CLI Completion: Bypass shellingham

Python CLIs built on [Typer] (and [Click] under it) ship `--install-completion`
and `--show-completion`, which rely on
[`shellingham`](https://github.com/sarugaku/shellingham) to detect the parent
shell. `shellingham` walks up the **process tree** (at most 10 ancestors) and
returns the nearest one whose name is a known shell. When there is none, Typer
exits 1:

```
Shell None is not supported.      # --install-completion
Shell  not supported.             # --show-completion
```

Setting `SHELL=/bin/zsh` does **not** help: `shellingham` reads it only when the
ancestor is a login shell.

## When the failure mode bites

| Nearest shell ancestor | Outcome |
|---|---|
| zsh, bash or fish (typed in a terminal, also through `python`, `node` or `chezmoi` started from one) | Works, for *that* shell — an install run from bash never produces the zsh script |
| `sh` (`sh -c` in a Docker `RUN` or entrypoint, a Makefile recipe) | Fails — `Shell sh not supported.` |
| None (a service, an agent runtime or container entrypoint that execs the CLI directly) | Fails — `Shell None is not supported.` |

The common shape: **anything that generates completions non-interactively**. The
result depends on who launched the process, which is why it works when tried by
hand and fails in the container build.

## The fix: name the shell yourself

Typer answers `--show-completion` itself, but the same script is available
through the completion environment variable, which takes the shell name and never
calls `shellingham`. It needs no code in the CLI:

```bash
_MY_CLI_COMPLETE=source_zsh my-cli > ~/.zfunc/_my-cli   # also source_bash, source_fish
```

The variable is `_<PROG_NAME>_COMPLETE`: the installed command name, uppercased,
with `-` replaced by `_`.

| CLI built on | Instruction | Example |
|---|---|---|
| Typer | `source_<shell>` | `_MY_CLI_COMPLETE=source_zsh my-cli` |
| Click alone | `<shell>_source` | `_MY_CLI_COMPLETE=zsh_source my-cli` |

The two orders are not interchangeable, and that is the trap in calling Click's
`get_completion_class(...).source()` from a Typer app. The script it prints calls
back with `bash_complete`, Typer answers `Shell complete not supported.`, and the
installed completion offers nothing. Since Typer 0.26, which bundles its own copy
of Click, `import click` also fails unless the project depends on Click itself.

### An explicit `completion <shell>` subcommand

Add one when users should find it in `--help`. Use Typer's own generator, so the
script and the callback agree:

```python
import typer
from typer._completion_shared import get_completion_script

app = typer.Typer(name="my-cli")


@app.command()
def completion(
    shell: str = typer.Argument(..., help="Shell type: bash, zsh, or fish."),
) -> None:
    """Print a shell completion script to stdout."""
    # Exits 1 with "Shell <name> not supported." for an unknown shell.
    typer.echo(
        get_completion_script(
            prog_name="my-cli",
            complete_var="_MY_CLI_COMPLETE",
            shell=shell,
        )
    )
```

Typer runs an app's only command without its name, so `my-cli completion zsh`
works once the app has a second command or an `@app.callback()`.

`get_completion_script` lives in a private module, so ship the regression
test from this skill with it. A wrong `complete_var` fails silently: the script installs and
never completes.

## Wiring to a completion registry

A dotfiles-style registry that iterates a `tool → command` table and writes
`~/.zfunc/_<tool>` needs one line per CLI. The
chezmoi form (`.chezmoidata/completions.toml`):

```toml
[packages.completion_tools.zsh_completions]
  "my-cli" = "my-cli completion zsh"
```

No bespoke parser is needed, because Typer already knows every flag the CLI
exposes.

## Required regression test

Checking that a script is printed is not enough: a script whose callback does not
match prints just as well. Run the callback the script will use:

```python
import pytest
from typer.testing import CliRunner
from my_cli.main import app

runner = CliRunner()


@pytest.mark.parametrize("shell", ["bash", "zsh", "fish"])
def test_completion_emits_script(shell: str) -> None:
    result = runner.invoke(app, ["completion", shell])
    assert result.exit_code == 0, result.output
    assert f"_MY_CLI_COMPLETE=complete_{shell}" in result.output


def test_completion_callback_offers_commands() -> None:
    result = runner.invoke(
        app,
        [],
        prog_name="my-cli",
        env={
            "_MY_CLI_COMPLETE": "complete_bash",
            "COMP_WORDS": "my-cli comp",
            "COMP_CWORD": "1",
        },
    )
    assert "completion" in result.output.split()


def test_completion_unsupported_shell_exits_nonzero() -> None:
    result = runner.invoke(app, ["completion", "tcsh"])
    assert result.exit_code != 0
    assert "not supported" in result.output
```

## Why not patch Typer's `--install-completion`?

`--install-completion` calls `shellingham` directly and has no argument for the
shell, so overriding that path means monkey-patching. The `_MY_CLI_COMPLETE`
variable already covers the non-interactive case.

## Related

- `python-plugin:python-packaging` — `[project.scripts]` entry points, which is what gives the CLI a `prog_name` to complete
- `agent-patterns-plugin:agent-cli-worktree-safety` — sibling conventions for Typer CLIs that drive an agent SDK

[Typer]: https://typer.tiangolo.com/
[Click]: https://click.palletsprojects.com/
