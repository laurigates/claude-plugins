---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
description: "release-please workflow file, manifest, and config for a single-package repo — setup and compliance audit. Use when adding release-please or upgrading release-please-action."
allowed-tools: Glob, Grep, Read, Write, Edit, Bash(find *), Bash(curl *), Bash(jq *), AskUserQuestion, TodoWrite, WebSearch, WebFetch
args: "[--check-only] [--fix]"
argument-hint: "[--check-only] [--fix]"
name: configure-release-please
---

# /configure:release-please

Check and configure release-please against project standards.

## When to Use This Skill

| Use this skill when... | Use another approach when... |
|------------------------|------------------------------|
| Setting up release-please for a new project from scratch | Manually editing CHANGELOG.md or version fields — use conventional commits instead |
| Auditing existing release-please configuration for compliance | Creating a one-off release — use `gh release create` directly |
| Upgrading release-please-action to the latest version | Debugging a failed release PR — check GitHub Actions logs directly |
| Ensuring the workflow uses a correct release token (GitHub App token, preferred; or `MY_RELEASE_PLEASE_TOKEN`) | Managing npm/PyPI publishing — configure separate publish workflows |
| Adding a new package to a monorepo release-please configuration | Writing conventional commit messages — use `/git:commit` skill |

## Context

- Workflow file: !`find . -path '*/.github/workflows/*' -maxdepth 3 -name 'release-please*'`
- Config file: !`find . -maxdepth 1 -name 'release-please-config.json'`
- Manifest file: !`find . -maxdepth 1 -name '.release-please-manifest.json'`
- Package files: !`find . -maxdepth 1 \( -name 'package.json' -o -name 'pyproject.toml' -o -name 'Cargo.toml' -o -name 'go.mod' \)`
- Workflows dir: !`find . -maxdepth 2 -type d -path './.github/workflows'`

**Skills referenced**: `git-plugin:release-please-protection` (protected files), `git-plugin:release-please-configuration` (monorepo strategy); standards tables live in [REFERENCE.md](REFERENCE.md)

## Parameters

Parse from command arguments:

- `--check-only`: Report status without offering fixes
- `--fix`: Apply all fixes automatically

## Execution

Execute this release-please configuration check:

### Step 1: Fetch latest action version

Run this command to get the current release-please-action version dynamically:

```bash
curl -s https://api.github.com/repos/googleapis/release-please-action/releases/latest | jq -r '.tag_name'
```

**References**:
- [release-please-action releases](https://github.com/googleapis/release-please-action/releases)
- [release-please CLI releases](https://github.com/googleapis/release-please/releases)

### Step 2: Detect project type

Determine appropriate release-type from detected package files:

- **node**: Has `package.json` (default for frontend/backend apps)
- **python**: Has `pyproject.toml` without `package.json`
- **rust**: Has `Cargo.toml` with a `[package]` version (a `[workspace.package]` version needs `simple`, see [REFERENCE.md](REFERENCE.md) § Rust Workspaces)
- **go**: Has `go.mod`
- **helm**: Infrastructure with Helm charts
- **simple**: Generic projects

### Step 3: Analyze compliance

**Workflow file checks**:
- Action version: `googleapis/release-please-action@v5` (the portfolio
  standard; v5's only breaking change is the node24 runtime, so a v4 workflow
  upgrades without input changes)
- Token: Uses a non-`GITHUB_TOKEN` release token. Accept **either** pattern:
  - **GitHub App token (preferred)** — `actions/create-github-app-token` mints
    a token from `client-id: ${{ vars.RELEASE_PLEASE_CLIENT_ID }}` /
    `private-key: ${{ secrets.RELEASE_PLEASE_PRIVATE_KEY }}`, passed as
    `token: ${{ steps.app-token.outputs.token }}`. Treat this as compliant —
    do **not** flag it to switch to `MY_RELEASE_PLEASE_TOKEN`.
  - **PAT (legacy)** — `token: ${{ secrets.MY_RELEASE_PLEASE_TOKEN }}`.
- Trigger: Push to `main` branch
- Permissions follow the token. With `token: ${{ secrets.MY_RELEASE_PLEASE_TOKEN }}`
  or no `token:` (the action falls back to `GITHUB_TOKEN`), require
  `contents: write` and `pull-requests: write`. With the GitHub App token the
  release step authenticates as the App and `GITHUB_TOKEN` is unused, so
  `permissions: contents: read` (or `{}`) is the least-privilege setting:
  treat it as compliant and do **not** propose write scopes.

**Config file checks**:
- Valid release-type for project
- changelog-sections includes `feat` and `fix`
- Appropriate plugins (`node-workspace` for a repo with npm workspaces; a single package needs none)
- `python` with a committed `uv.lock`: a `toml` extra-file on `uv.lock` that
  selects the project's own `[[package]]` entry. Without it every release PR
  fails `uv sync --locked` / `uv lock --check`. A `release-lock.yml` (or any
  workflow that runs `uv lock` on the release branch and pushes) is a WARN:
  replace it with the extra-file. Entry shape and why:
  `git-plugin:release-please-configuration` (`references/uv-lock.md`)

**Manifest file checks**:
- Valid JSON structure
- Package paths match config
- A `0.0.0` entry with no release tag for that package and no
  `initial-version` on the matching config package is a FAIL: until the first
  tag exists release-please ignores the manifest and falls back to its default
  initial version, so the first release PR proposes `1.0.0`

### Step 4: Generate compliance report

Print a formatted compliance report showing file status and configuration check results. If `--check-only` is set, stop here.

For the report format, see [REFERENCE.md](REFERENCE.md).

### Step 5: Apply configuration (if --fix or user confirms)

1. **Missing workflow**: Create from standard template
2. **Missing config**: Create with detected release-type
3. **Missing manifest**: Create with `0.0.0` and set `initial-version` on the package in `release-please-config.json`
   whenever the repo has no release tag yet: the version already in the
   package file, or `0.1.0` for a pre-1.0 project. Without it the first
   release is `1.0.0`
4. **Outdated action**: Update to v5
5. **Wrong token**: Use the GitHub App-token pattern (preferred) or
   `MY_RELEASE_PLEASE_TOKEN` — never `GITHUB_TOKEN`. A workflow already on
   `create-github-app-token` is compliant; leave it as-is.
6. **`uv.lock` not bumped**: add to the root package's `extra-files`, with
   `<name>` from `pyproject.toml`'s `[project]` table:
   `{"type": "toml", "path": "uv.lock", "jsonpath": "$.package[?(@.name==='<name>' || @.name.value==='<name>')].version"}`.
   Delete a relock workflow it replaces, and update CI comments that named it.

For both token templates (App-token preferred, PAT legacy), see [REFERENCE.md](REFERENCE.md).

### Step 6: Update standards tracking

Update `.project-standards.yaml`:

```yaml
components:
  release-please: "2025.1"
checked:
  release-please: "[YYYY-MM-DD]"
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick compliance check | `/configure:release-please --check-only` |
| Auto-fix all issues | `/configure:release-please --fix` |
| Check latest action version | `curl -s https://api.github.com/repos/googleapis/release-please-action/releases/latest \| jq -r '.tag_name'` |
| Verify config JSON | `jq . release-please-config.json` |
| Verify manifest JSON | `jq . .release-please-manifest.json` |
| Check workflow exists | `find .github/workflows -name 'release-please*'` |

## Important Notes

- **Release token (not `GITHUB_TOKEN`)** — a release PR needs a token that can
  trigger other workflows. Two patterns, App-token preferred:
  - **GitHub App token (preferred)** — `actions/create-github-app-token` reads
    `RELEASE_PLEASE_CLIENT_ID` (a repo/org **variable**) and
    `RELEASE_PLEASE_PRIVATE_KEY` (a **secret**). For the laurigates org these
    credentials are pushed by gitops to repos flagged `release_please = true`,
    so this is the standard that matches every other repo.
  - **`MY_RELEASE_PLEASE_TOKEN` PAT (legacy)** — a personal-access-token secret
    in repository settings. Still valid, but diverges from the org standard.
- **Tag listeners need the release token too** — a tag or release created
  with `GITHUB_TOKEN` starts no other workflow, so a downstream build on
  `push: tags` (binary dist, container publish) never runs. Use the App token
  (or PAT) whenever anything listens on the tag, not only so release PRs get CI
- **First release version** — with no release tag the manifest is ignored;
  set `initial-version` in the config or the first release is `1.0.0`
- **Rust workspaces** — the `# x-release-please-version` marker and the
  `Cargo.lock` extra-file are in [REFERENCE.md](REFERENCE.md) § Rust Workspaces
- CHANGELOG.md is managed by release-please - never edit manually
- Version fields in package.json/pyproject.toml are managed automatically
- Works with `conventional-pre-commit` hook for commit validation

## See Also

- `/configure:pre-commit` - Ensure conventional commits hook
- `/configure:all` - Run all compliance checks
- `release-please-protection` skill - Protected file rules
