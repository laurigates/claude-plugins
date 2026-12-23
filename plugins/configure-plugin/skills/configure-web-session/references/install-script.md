# Install Script Reference

Used by Step 3 (build tool inventory) and Step 4 (create or update `scripts/install_pkgs.sh`).

## Tool inventory (Step 3)

`V` is the version without its `v`. Cloud sessions are x86_64 Linux.

| Tool | Download | Version source |
|------|---------------|----------------|
| `pre-commit` | The PyPI package `pre-commit`, with uv's `tool install` (uv is preinstalled) | latest |
| `helm` | `https://get.helm.sh/helm-v$V-linux-amd64.tar.gz`, binary at `linux-amd64/helm` | latest stable |
| `terraform` | `https://releases.hashicorp.com/terraform/$V/terraform_${V}_linux_amd64.zip` | The project's `required_version`, else latest |
| `tflint` | `https://github.com/terraform-linters/tflint/releases/download/v$V/tflint_linux_amd64.zip` | latest stable |
| `actionlint` | `https://github.com/rhysd/actionlint/releases/download/v$V/actionlint_${V}_linux_amd64.tar.gz` | `.pre-commit-config.yaml` rev |
| `helm-docs` | `https://github.com/norwoodj/helm-docs/releases/download/v$V/helm-docs_${V}_Linux_x86_64.tar.gz` | `.pre-commit-config.yaml` rev |
| `gitleaks` | `https://github.com/gitleaks/gitleaks/releases/download/v$V/gitleaks_${V}_linux_x64.tar.gz` | `.pre-commit-config.yaml` rev |
| `just` | `https://github.com/casey/just/releases/download/$V/just-$V-x86_64-unknown-linux-musl.tar.gz` | latest stable |

The terraform hooks repo (`antonbabenko/pre-commit-terraform`) has its own version: its `rev` is not a terraform or tflint version.

**Network access.** Every host in the table except `get.helm.sh` is on the default allowlist of a "Limited" environment. For helm, ask the user to add `get.helm.sh` to the environment's **Allowed domains**; the `get-helm-3` script downloads from the same host, so it does not avoid this. Without that host, Go's `install` subcommand on `helm.sh/helm/v4/cmd/helm@v$V` builds helm from source through `proxy.golang.org`. The current allowlist is under "Default allowed domains" in the [cloud environments docs](https://code.claude.com/docs/en/cloud-environments).

**Keep the pins fresh, not hand-maintained.** Annotate each `<TOOL>_VERSION="x.y.z"` line with a `# renovate: datasource=... depName=...` comment and add a matching `customManager` to `renovate.json` so the pins are auto-updated rather than rotting. Where a tool's version is also pinned in `.pre-commit-config.yaml` (e.g. `gitleaks`), enable Renovate's `pre-commit` manager and group the dep so both bump in lockstep.

## Required script structure (Step 4)

Create `scripts/install_pkgs.sh` with:

1. **Remote guard** — exit immediately if not in a remote session:
   ```bash
   if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then
     exit 0
   fi
   ```

2. **Idempotency guard** per tool — use `command -v <tool>` before downloading:
   ```bash
   if ! command -v helm >/dev/null 2>&1; then
     # install helm
   fi
   ```

3. **Install to `~/.local/bin`** — writable without sudo regardless of whether the session runs as root. Ensure this directory is on the PATH that *agent subshells* inherit, through a `scripts/path-bootstrap.sh` SessionStart hook. A bare `export PATH=...` inside the install script does **not** persist to later tool calls:
   ```text
   #!/usr/bin/env bash
   # scripts/path-bootstrap.sh
   set -euo pipefail
   [ -n "${CLAUDE_ENV_FILE:-}" ] || exit 0
   mkdir -p "$HOME/.local/bin"
   printf 'export PATH="%s:$PATH"\n' "$HOME/.local/bin" >> "$CLAUDE_ENV_FILE"
   ```
   Inside `install_pkgs.sh`, also run `export PATH="$HOME/.local/bin:$PATH"` near the top, so its own `command -v` guards find tools it has already installed.

4. **Temp directory cleanup** — use a temp dir per download, remove it after:
   ```bash
   tmp_dir=$(mktemp -d)
   # ... download and extract ...
   rm -rf "$tmp_dir"
   ```

5. **`unzip` bootstrap** — terraform and tflint ship as `.zip`; install `unzip` via apt if absent.

6. One install block per tool in this order: `pre-commit`, `helm`, `terraform`, `tflint`, `actionlint`, `helm-docs`, `gitleaks`, `just`.

Make both scripts executable: `chmod +x scripts/install_pkgs.sh scripts/path-bootstrap.sh`
