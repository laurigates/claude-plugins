# Configure Plugin

Infrastructure standards enforcement for Claude Code projects.

## Flow

See [`docs/flow.md`](docs/flow.md) for a diagram of how the skills fit together.

## Overview

This plugin provides comprehensive project configuration commands that check and enforce infrastructure standards across multiple domains: CI/CD, testing, code quality, containers, and more.

All commands support two modes:
- `--check-only` - Audit current state without making changes
- `--fix` - Automatically configure to meet standards

Skills that write JSON (`configure-mcp`, `configure-claude-plugins`) finish with
[`scripts/format-json.sh`](scripts/format-json.sh), which applies the
biome/prettier default layout and then runs the repo's own formatter at its
resolved version, so the written file passes a formatter-checked CI.

## Skills

The domain grouping below mirrors the authoritative manifest
[`skills/configure-all/components.yaml`](skills/configure-all/components.yaml);
`scripts/check-configure-components.sh` (repo root) fails CI when they drift.

### Orchestration

| Skill | Description |
|-------|-------------|
| `configure-repo` | **End-to-end driver** — onboard any repo to Claude Code with marketplace enrollment, permissions, SessionStart hook, and health validation |
| `configure-all` | Rank the manifest roster by what the repo has (APPLY / REVIEW / SKIP), check the file-presence components with one script, then run the other applicable checks |
| `configure-select` | Interactively select which manifest domains to configure |
| `configure-status` | Show compliance status (read-only), rolling up component detection scripts |
| `config-sync` | Extract, compare, and propagate tooling improvements across repos |
| `multi-repo-discipline` | Advisory discipline for multi-repo workspaces — read-only fixtures, upstream/downstream pairs, and when sibling-repo commits need user confirmation |

### Reference Skills (loaded by other skills, not user-invoked)

| Skill | Description |
|-------|-------------|
| `ci-workflows` | Canonical YAML for the container-build, test, release-please and auto-fix workflows that `configure-workflows` audits against |
| `claude-security-settings` | Claude Code security settings and wildcard permissions |
| `openfeature` | OpenFeature vendor-agnostic feature-flag SDK reference |
| `go-feature-flag` | GO Feature Flag (GOFF) provider reference |

The former `pre-commit-standards`, `readme-standards`,
`release-please-standards`, and `skaffold-standards` reference skills were
merged into their configure siblings' `REFERENCE.md` files
(`configure-pre-commit`, `configure-readme`, `configure-release-please`,
`configure-skaffold`).

### CI/CD & Version Control

| Skill | Description |
|-------|-------------|
| `configure-workflows` | Whole-repo `.github/workflows/` audit: baseline workflows missing for the project type, and stale action pins |
| `configure-reusable-workflows` | Install pre-built Claude PR scans as `claude-*.yml` callers (security, quality, a11y), and the deterministic `merge-method.yml` PR check |
| `configure-release-please` | Release-please workflow, manifest, and config for a **single-package** repo (monorepo component tags live in `git-plugin:release-please-configuration`) |
| `configure-pre-commit` | Set up `.pre-commit-config.yaml` with hooks for the project type |
| `configure-github-pages` | GitHub Pages deployment |
| `configure-argocd-automerge` | Auto-merge workflow for ArgoCD Image Updater branches |
| `configure-claude-plugins` | Configure Claude Code plugin marketplace and GitHub Actions workflows |
| `configure-completions` | Shell completions for a released CLI: generator subcommand, delivery through Homebrew, archives and installer docs, and a drift test |

### Git Metadata

| Skill | Description |
|-------|-------------|
| `configure-gitattributes` | `.gitattributes`: union-merge append-only tables, linguist-generated build output, LF normalization |
| `configure-gitignore` | `.gitignore`: append managed blocks for Claude Code runtime state (worktrees, scheduled-task lock, local settings) and `.DS_Store` |
| `configure-worktreeinclude` | `.worktreeinclude`: copy gitignored env/secret/config inputs into new worktrees, built from the repo's actual ignored files |

### Containers & Deploy

| Skill | Description |
|-------|-------------|
| `configure-dockerfile` | Dockerfile for project standards (minimal Alpine/slim, non-root, multi-stage) |
| `configure-container` | GHCR image pipeline (multi-platform builds, Trivy/Grype scanning, `.dockerignore`, devcontainer) |
| `configure-skaffold` | Skaffold configuration |

### Testing

| Skill | Description |
|-------|-------------|
| `configure-tests` | Testing frameworks and infrastructure |
| `configure-coverage` | Code coverage thresholds and reporting |
| `configure-api-tests` | API testing configuration |
| `configure-integration-tests` | Integration test configuration |
| `configure-load-tests` | Load/performance test configuration |
| `configure-memory-profiling` | Memory profiling with pytest-memray for Python |
| `configure-ux-testing` | UX testing (Playwright, accessibility, visual regression) |

### Code Quality

| Skill | Description |
|-------|-------------|
| `configure-linting` | Set up linters (Biome, Ruff, Clippy) and wire them into pre-commit and CI |
| `configure-formatting` | Set up formatters (Biome, Ruff format, rustfmt), replacing Prettier or Black |
| `configure-dead-code` | Dead code detection (Knip, Vulture, cargo-machete) |

### Security

| Skill | Description |
|-------|-------------|
| `configure-security` | Security scanning (dependency audits, SAST, secrets) |

### Documentation

| Skill | Description |
|-------|-------------|
| `configure-docs` | Documentation standards and generators |
| `configure-readme` | Slim README.md (header and badges, short description, quick start, docs index, licence) with the detail sections moved into `docs/` pages; link check after the split |
| `configure-surface` | Surface doc↔code drift gate (deterministic, SHA-pinned) |

### Feature Flags

| Skill | Description |
|-------|-------------|
| `configure-feature-flags` | Feature flag infrastructure (OpenFeature + providers) |

### Package Management

| Skill | Description |
|-------|-------------|
| `configure-package-management` | Modern package managers (uv for Python, bun for TypeScript) |
| `configure-mise` | mise tool/runtime version manager — mise.toml, backends, tasks, env, lockfile, migrations |
| `configure-cache-busting` | Cache-busting strategies for Next.js and Vite |

### Editor & Dev Environment

| Skill | Description |
|-------|-------------|
| `configure-editor` | Set up `.editorconfig` and `.vscode/` workspace settings |
| `configure-mcp` | MCP servers for project integration |
| `configure-makefile` | Makefile with standard targets |
| `configure-justfile` | Justfile with standard recipes (simpler alternative to Make) |
| `configure-web-session` | SessionStart hook + install script for Claude Code on the web |

### Instrumentation & Observability

| Skill | Description |
|-------|-------------|
| `configure-instrumentation` | Observability instrumentation — OpenTelemetry traces/metrics, structured logging, OTLP env config; delegates error tracking to `configure-sentry` |
| `configure-sentry` | Sentry error tracking |

## Usage

### Check All Standards

```bash
/configure:status
```

Shows compliance status for all configured standards without making changes.

### Fix All Standards

```bash
/configure:all --fix
```

Automatically configures the project to meet all project standards.

### Select Components Interactively

```bash
/configure:select
```

Presents multi-select menus to choose which components to check/fix.

### Check Specific Domain

```bash
/configure:tests --check-only
/configure:linting --check-only
```

### Fix Specific Domain

```bash
/configure:pre-commit --fix
/configure:dockerfile --fix
```

### Onboard a Repo to Claude Code (end-to-end)

```bash
/configure:repo
```

The recommended starting point for any new repo. Runs the full onboarding workflow:
1. Detects project stack
2. Configures plugins, permissions, and marketplace enrollment in `.claude/settings.json`
3. Creates `scripts/install_pkgs.sh` + `SessionStart` hook for web sessions
4. Optionally offers tooling migrations (mypy→ty, black→ruff-format, etc.)
5. Validates with `/health:check`
6. Stages all files for commit

The `extraKnownMarketplaces` enrollment in `.claude/settings.json` is critical for
ephemeral web sessions (claude.ai/code) — without it, plugins are lost on every new session.

The required `.claude/settings.json` and `.mcp.json` keys (marketplace stanza,
`enabledMcpjsonServers` floor, stack → plugin mapping, core MCP server entries)
live in one machine-readable file, [`policy/repo-baseline.json`](policy/repo-baseline.json),
which `/configure:claude-plugins`, `/configure:mcp` and the portfolio reconciler
all read. `scripts/check-repo-baseline-policy.sh` in the repo root validates it.
Its `blueprint` block is report-only: the reconciler flags a repo whose blueprint
manifest is elsewhere or below `formatVersion`, which must equal the `target=` in
`plugins/blueprint-plugin/skills/blueprint-upgrade/SKILL.md` (bump both together).

### Set Up Claude Code on the Web

```bash
/configure:web-session --fix
```

Creates `scripts/install_pkgs.sh` and configures a `SessionStart` hook in
`.claude/settings.json` so remote sessions auto-install infrastructure tools
(helm, terraform, tflint, actionlint, gitleaks, just, pre-commit) that are
absent from the base image.

## Standards Summary

- **Pre-commit**: Standardized hooks for linting, formatting, security checks
- **CI/CD**: GitHub Actions workflows for testing, building, releasing
- **Containers**: Minimal base images, non-root users, multi-stage builds
- **Testing**: Framework detection, coverage thresholds, tiered execution
- **Code Quality**: Consistent linting/formatting across languages
- **Security**: Dependency audits, SAST scanning, secrets detection

## Installation

```bash
/plugin install configure-plugin@laurigates-claude-plugins
```

## License

MIT
