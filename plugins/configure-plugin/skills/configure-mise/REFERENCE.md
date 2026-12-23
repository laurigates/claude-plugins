# configure-mise — Reference

Detailed templates and mapping tables for [`/configure:mise`](SKILL.md). Loaded on demand; no size limit.

## Config file resolution

mise merges config from several files, most-specific wins. Project files override the global one; `*.local.toml` overrides its sibling.

| File | Scope | Commit? |
|------|-------|---------|
| `~/.config/mise/config.toml` | global (all projects) | dotfiles only |
| `mise.toml` *(preferred)* / `.mise.toml` / `.config/mise.toml` | project | **yes** |
| `mise.local.toml` / `.mise.local.toml` | project, machine-local | **no** — gitignore |
| `.tool-versions` | asdf | always read |
| `.nvmrc`, `.python-version`, … | nvm/pyenv ("idiomatic" files) | read only for tools listed in `idiomatic_version_file_enable_tools` |

`mise.lock` pins resolved versions+checksums for reproducible installs — commit it, with the sidecar directories `mise lock --sidecars` lists. Regenerate with `mise lock`; move `latest`/prefix requests forward with `mise lock --bump`.

## Backend cheat-sheet

```toml
[tools]
# core runtimes — multi-version as a list
python = ["3.12", "3.13"]
node   = "lts"            # or "latest", "22", "20.11.0"
go     = "1.23"
rust   = "latest"
bun    = "latest"

# Python CLIs. `pipx:` and `pypi:` name the same backend; current mise docs use
# `pypi:`. It installs with uv when uv is available, else with pipx.
"pipx:ruff"       = "latest"
"pipx:pre-commit" = "latest"
"pipx:ansible"    = "latest"
# extra uvx args:
"pipx:mlx-lm"     = { version = "latest", uvx_args = "--prerelease allow" }

# standalone CLI binaries via aqua (checksums + provenance) — org/repo names
"aqua:BurntSushi/ripgrep"           = "latest"   # rg
"aqua:sharkdp/fd"                   = "latest"
"aqua:sharkdp/bat"                  = "latest"
"aqua:jqlang/jq"                    = "latest"
"aqua:mikefarah/yq"                 = "latest"
"aqua:cli/cli"                      = "latest"   # gh
"aqua:kubernetes/kubectl"           = "latest"
"aqua:helm/helm"                    = "latest"
"aqua:hashicorp/terraform"          = "latest"
"aqua:jesseduffield/lazygit"        = "latest"
"aqua:gitleaks/gitleaks"            = "latest"

# other backends when aqua lacks the tool
"npm:typescript-language-server" = "latest"
"go:golang.org/x/tools/gopls"    = "latest"
"cargo:tokei"                    = "latest"
"github:starship/starship"       = "latest"

# short names from mise's registry
just     = "latest"
neovim   = "nightly"
chezmoi  = "latest"
uv       = "latest"          # installed before the pipx: tools that need it
```

### Version pin granularity

| Spec | Allows | Use for |
|------|--------|---------|
| `"latest"` | any new release on upgrade | dev tooling where churn is fine |
| `"3"` | minor + patch within major | loose runtime pin |
| `"3.13"` | patch within minor | typical library runtime |
| `"3.13.2"` | exact | reproducibility-critical tools |
| `mise use --pin` | writes exact resolved version | freeze without hand-editing |

## `[env]` — environment & secrets

```toml
[env]
EDITOR = "nvim"
NODE_ENV = "development"

# prepend to PATH (project-local bin)
_.path = ["./bin", "./node_modules/.bin"]

# load secrets/vars from a gitignored file — NEVER inline secrets
_.file = ".env.local"

# load from multiple files (later wins)
# _.file = [".env", ".env.local"]

# source a script's exports
# _.source = "./scripts/env.sh"
```

`_.file` values are not committed; keep the referenced file in `.gitignore`.

## `[tasks]` — replacing Make/just

```toml
[tasks.test]
description = "Run the test suite"
run = "pytest -x -q"

[tasks.lint]
description = "Lint everything"
run = [
  "ruff check .",
  "ruff format --check .",
]

# aggregate task with dependencies (run after its deps)
[tasks.ci]
description = "Full local CI"
depends = ["lint", "test"]

# alias + multi-line shell
[tasks.check]
alias = "c"
description = "Quick checks"
run = """
#!/usr/bin/env bash
set -euo pipefail
echo "running checks…"
ruff check .
"""

# file-based tasks live in `mise-tasks/<name>` or `.mise/tasks/<name>`
# and are auto-discovered — no [tasks] entry needed.
```

Run with `mise run <name>` (or `mise run c`). List with `mise tasks`. `mise watch <name>` re-runs on file change. `depends` replaces Makefile prerequisites; `run` as a list runs steps sequentially.

### Makefile → `[tasks]` mapping

| Makefile | mise |
|----------|------|
| `target: dep1 dep2` | `[tasks.target]` + `depends = ["dep1","dep2"]` |
| recipe lines (tab-indented) | `run = "…"` or `run = ["…","…"]` |
| `.PHONY` | n/a — tasks aren't files |
| `$(VAR)` | `[env]` var or task-level `env = {…}` |
| `make target` | `mise run target` |

## `[settings]` — common knobs

```toml
[settings]
idiomatic_version_file_enable_tools = ["node", "python"]  # read .nvmrc / .python-version
# lockfile = true            # create mise.lock on install/use, not only on `mise lock`
# activate_aggressive = true # keep mise's tools ahead of PATH entries added after `mise activate`
# experimental = true        # only for a feature whose docs ask for it
```

Settings to remove when found: `legacy_version_file`, `idiomatic_version_file` and `idiomatic_version_file_disable_tools` are deprecated and do nothing. `pipx.uvx` (now `pypi.uvx`) already defaults to `true`, so it is needed only as `false`, to force pipx.

## Migration worked examples

### asdf (`.tool-versions`)

```
# .tool-versions
python 3.13.2
nodejs 20.11.0
terraform 1.7.5
```
→
```toml
[tools]
python = "3.13.2"
node = "20.11.0"
"aqua:hashicorp/terraform" = "1.7.5"
```
asdf plugin name `nodejs` → mise core `node`. Verify with `mise install && mise current`, then delete `.tool-versions`.

### Homebrew CLI tools → mise

Keep in Homebrew: GUI casks, services/daemons (postgresql, mosquitto), build deps (cmake, ninja), platform glue (mas), and bootstrap (mise itself, chezmoi, git). Move *standalone CLI binaries* to mise:

| `brew install …` | mise |
|------------------|------|
| `kubectl` | `"aqua:kubernetes/kubectl"` |
| `ripgrep` | `"aqua:BurntSushi/ripgrep"` |
| `jq` | `"aqua:jqlang/jq"` |
| `gh` | `"aqua:cli/cli"` |
| `terraform` | `"aqua:hashicorp/terraform"` |
| `python@3.13` | core `python = "3.13"` |

### nvm / pyenv

`.nvmrc` `20.11.0` → `node = "20.11.0"`. `.python-version` `3.13.2` (one per line) → `python = ["3.13.2", …]`.

## Verification commands

```bash
mise trust                 # needed once the config has [env], [settings] or templates
mise install               # materialize all tools
mise lock                  # write/refresh mise.lock (commit it)
mise doctor                # health check
mise current               # active versions per tool
mise ls --json             # installed tools (machine-readable, parallel-safe)
mise outdated              # what could upgrade
mise ls-remote <tool>      # available versions before pinning
```

## Gotchas

- **Trust**: in a non-interactive shell mise fails on an untrusted config that has `[env]`, `[settings]` or templates; `mise trust` (or `mise trust --all`) after writing. `mise install`/`mise run` trust their active config themselves.
- **`mise run --dry-run` installs tools**: it prints the task commands without running them, but first installs every missing `[tools]` entry. Use `mise install --dry-run` to preview those.
- **`pipx:` resolution** needs `uv` (or pipx) as a mise tool or on `PATH`.
- **aqua names** are `org/repo` and must match the aqua-registry; otherwise fall back to `github:`/`cargo:`/`go:`.
- **Stale tool copies**: a global tool can reappear from another node version's `node_modules` or from `~/.default-npm-packages` re-seeding — see [Stale tool copies](#stale-tool-copies--a-tool-keeps-coming-back).
- **One-off version**: `mise exec <tool>@<ver> -- <cmd>` scopes a version to a single command; `mise use` *changes the default*.
- **node ≥26** prebuilt binaries need `libatomic.so.1` — absent on some minimal Linux/appliances; gate or pin.

## Stale tool copies — a tool "keeps coming back"

mise keeps a separate global `node_modules` per node version, so an
`npm install -g` binary (notably `claude`) lives per-version: uninstalling it
from the *active* version leaves stale copies under every other installed
version, and the tool "returns" whenever mise activates one of them. No
reinstall is happening — it's leftovers.

Sweep all three locations, not just the active version:

```sh
ls -d ~/.local/share/mise/installs/node/*/lib/node_modules/@anthropic-ai/claude-code
ls -la ~/.local/share/mise/installs/node/*/bin/claude ~/.local/share/mise/shims/claude
for d in ~/.local/share/mise/installs/node/*/lib/node_modules/@anthropic-ai; do [ -d "$d" ] && rm -rf "$d"; done
for s in ~/.local/share/mise/installs/node/*/bin/claude; do rm -f "$s"; done
rm -f ~/.local/share/mise/shims/claude
```

Keep it gone: `~/.default-npm-packages` (deprecated, still read) is installed into
every *new* node version — if the tool is listed there, removal is pointless. Confirm
`which -a claude` resolves only to the native `~/.local/bin/claude`, and
`~/.claude.json` shows `"installMethod": "native"`. Deleting a running process's
files is safe on macOS (the open inode persists until exit).

Same pattern for any mise runtime's globals (pipx, bun): check every installed
version, not just the active one.
