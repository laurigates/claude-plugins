---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
description: Check and configure MCP servers for project integration. Use when setting up MCP servers, checking MCP status, or adding new servers to a project.
allowed-tools: Glob, Grep, Read, Write, Edit, Bash(find *), Bash(jq *), Bash(sort *), Bash(bash ${CLAUDE_SKILL_DIR}/../../scripts/format-json.sh *), AskUserQuestion, TodoWrite
args: "[--check-only] [--fix] [--core] [--server <name>]"
argument-hint: "[--check-only] [--fix] [--core] [--server <name>]"
name: configure-mcp
---

# /configure:mcp

Check and configure Model Context Protocol (MCP) servers for this project.

**MCP Philosophy:** Servers are managed **project-by-project** (in `.mcp.json`), not user-scoped (in `~/.claude.json`), to keep context clean and dependencies explicit.

For server configurations, environment variable reference, and report templates, see [REFERENCE.md](REFERENCE.md).

## When to Use This Skill

| Use this skill when... | Use another approach when... |
|------------------------|------------------------------|
| Setting up MCP servers for a project | Configuring user-level settings (`/config`, or edit `~/.claude/settings.json`) |
| Checking MCP server status and validating configuration | Just viewing `.mcp.json` contents (use Read tool) |
| Adding specific servers (context7, playwright, sequential-thinking, etc.) | Installing npm/bun packages for non-MCP purposes (use package manager) |
| Ensuring team-shareable MCP setups | Personal-only MCP servers (`claude mcp add --scope user`, stored in `~/.claude.json`; Claude Code reads no `mcpServers` from `settings.json`) |
| Installing core productivity servers | Debugging specific server runtime issues (check server logs, restart Claude Code) |

## Context

- Config exists: !`find . -maxdepth 1 -name '.mcp.json'`
- Git tracking: !`find . -maxdepth 1 -name '.gitignore' -exec grep '.mcp.json' {} +`
- Standards file: !`find . -maxdepth 1 -name '.project-standards.yaml'`
- Has playwright config: !`find . -maxdepth 1 -name 'playwright.config.*' -print -quit`
- Has source files: !`find . -maxdepth 2 \( -name '*.ts' -o -name '*.py' -o -name '*.go' -o -name '*.rs' \) -print -quit`

## Parameters

Parse these from `$ARGUMENTS`:

- `--check-only`: Report current status, do not offer installation
- `--fix`: Install servers without prompting for confirmation
- `--core`: Install every core server (see Core Servers)
- `--server <name>`: Install specific server by name (repeatable)

If no flags provided, run interactive mode (detect → report → offer to install).

## Core Servers

These servers should be installed in **all projects**. The core set is the `mcpServers` object of the [repo baseline policy](../../policy/repo-baseline.json) — `pal` (multi-model gateway), `context7` (library docs) and `sequential-thinking` (reasoning) — and its `settings.floor.enabledMcpjsonServers` approves the same set in `.claude/settings.json` (merged by `/configure:claude-plugins`). Take each entry's config from the policy, not from memory.

## Execution

Execute this MCP configuration workflow:

### Step 1: Detect current state

First, test whether `.mcp.json` exists in the current working directory:

- **If `.mcp.json` is absent** (the `Config exists` context line is empty, or `test -f .mcp.json` would fail): print "No `.mcp.json` found — starting fresh." and treat `mcpServers` as `{}` for the remainder of the workflow. Do **not** abort. Proceed to Step 2 so the user can still install core servers or specific servers via flags / interactive mode; Step 3 will create the file from scratch.
- **If `.mcp.json` exists**: use the `Read` tool to load `.mcp.json` and parse the `mcpServers` object. List all configured servers and surface the result to subsequent steps. For each server, check its command type (`npx`, `bunx`, `uvx`, `go run`) and required env vars. Flag any servers with missing required environment variables.
- **Check `pal` against the policy form.** A `pal` entry is in policy form when its `command` and `args` equal the policy's `mcpServers.pal` and every `env` key the policy names carries the policy's value. Anything else is legacy and needs normalization: a bare `pal-mcp-server` command, a `uvx --from git+…` source, the pre-rename package `pal-mcp-server` (with or without `@latest`), `palaver-mcp-server` without `@latest`, or the previous policy form, a bare `uvx palaver-mcp-server@latest` that takes `GEMINI_API_KEY`/`OPENAI_API_KEY` as `${VAR}` (or `$VAR`) `env` values. The policy entry launches through `fnox exec --only … --replace` when fnox is on PATH and falls back to a plain launch, because a `${VAR}` reference expands only a variable Claude Code itself exports. Report it as `NOT POLICY FORM`.

If `--check-only`, skip to Step 4 (report only).

### Step 2: Identify servers to install

Based on the flags:

- **`--core`**: Select every server in the policy's `mcpServers`.
- **`--server <name>`**: Select the named server(s). Validate against the available servers in [REFERENCE.md](REFERENCE.md).
- **No flags (interactive)**: Show the user what's installed vs available. Use AskUserQuestion to ask which servers to add. Suggest servers based on project context (e.g., suggest `playwright` if `playwright.config.*` exists).

A `pal` entry that is present but not in policy form (Step 1) is selected for normalization in every mode except `--check-only`, whether or not it was requested; in interactive mode, include it in the AskUserQuestion confirmation. If every requested server is present and none needs normalization, report "All servers already configured" and stop.

### Step 3: Install selected servers

For each selected server:

1. Get the server configuration: core servers from the policy's `mcpServers`, every other server from [REFERENCE.md](REFERENCE.md).
2. If `.mcp.json` doesn't exist, create it with `{"mcpServers": {}}`.
3. Merge the server config into the existing `mcpServers` object. Preserve every other server untouched. To normalize a legacy `pal` entry, set its `command` and `args` to the policy's and set each `env` key the policy names to the policy's value; drop `GEMINI_API_KEY`/`OPENAI_API_KEY` `env` keys whose value is a `${VAR}` or `$VAR` reference (the policy's launch command injects them), and keep any other extra `env` keys the existing entry carries.
4. Write the updated `.mcp.json`, then format it to the repo's formatter: `bash "${CLAUDE_SKILL_DIR}/../../scripts/format-json.sh" .mcp.json`. The helper lays the file out as biome and prettier do by default (a short array stays on one line), then runs the repo's biome or prettier at the version the repo resolves, so a formatter-checked repo does not fail CI on the write. Report a `STATUS=ERROR` from it.

Handle git tracking:
- Check if `.mcp.json` is in `.gitignore`.
- If not tracked and not ignored, recommend adding to `.gitignore` for personal projects or tracking for team projects.

### Step 4: Report results

Print a summary using the report format from [REFERENCE.md](REFERENCE.md):
- List all configured servers with their status
- Flag missing secrets and environment variables with how to provide them (a secret-manager wrapper on a workstation, an env var in CI)
- Show git tracking status
- If servers were added, show next steps (restart Claude Code, provide required secrets)

### Step 5: Update standards tracking

If `.project-standards.yaml` exists, update the MCP section with current server list and timestamp.

## Runtime Server Management

After configuring `.mcp.json`, use these `/mcp` commands in Claude Code to manage servers without editing files:

| Command | Description |
|---------|-------------|
| `/mcp` | List all configured servers and connection status |
| `/mcp reconnect <server>` | Retry a server that failed or needs authentication |
| `/mcp enable <server>` | Turn a disabled server back on |
| `/mcp disable <server>` | Stop connecting to a server, keeping its configuration |

**Note**: Enable/disable persist per project for you alone (`disabledMcpServers` in `~/.claude.json`). To change the servers for the whole team, edit `.mcp.json`.

**Under pi**: the `.mcp.json` this skill writes works unchanged once `pi-mcp-adapter` is installed (`pi install npm:pi-mcp-adapter`; pi has no MCP client of its own). Its `/mcp enable|disable` persist in `.pi/mcp.json`. See [docs/pi-export.md § MCP servers](https://github.com/laurigates/claude-plugins/blob/main/docs/pi-export.md#mcp-servers-pi-mcp-adapter).

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick status check | `jq -c '.mcpServers \| keys' .mcp.json 2>/dev/null` |
| Validate JSON syntax | `jq empty .mcp.json 2>&1` |
| List environment variables needed | `jq -r '.mcpServers[] \| .env // {} \| keys[]' .mcp.json 2>/dev/null \| sort -u` |
| Check if server installed | `jq -e '.mcpServers.context7' .mcp.json >/dev/null 2>&1 && echo "installed" \|\| echo "missing"` |
| Core servers install (automated) | `/configure:mcp --core --fix` |
| Specific server install (automated) | `/configure:mcp --server context7 --fix` |
| Check-only mode (CI/reporting) | `/configure:mcp --check-only` |

## Flags

| Flag | Description |
|------|-------------|
| `--check-only` | Report status without offering to install servers |
| `--fix` | Install specified or suggested servers without prompting |
| `--core` | Install every core server in the policy's `mcpServers` |
| `--server <name>` | Install specific server (can be repeated) |

## Error Handling

- **Invalid `.mcp.json`**: Offer to backup and replace with valid template
- **Server already installed**: Skip with informational message
- **Missing env var**: Warn but continue (server may work with defaults)
- **Unknown server**: Report error with available server names
- **Managed settings restrict MCP servers to plugins**: `claude mcp add` refuses and says what to do (2.1.284); before that it reported success and saved a server that never loaded. Report the restriction instead of adding the server another way
- **Settings-file approval lists**: write `enabledMcpjsonServers` / `disabledMcpjsonServers` as arrays; a string value voided the whole settings file before 2.1.299. Client behaviors behind other MCP symptoms (redirects, protocol negotiation, schema rejection): `agent-patterns-plugin:mcp-management` (see its REFERENCE.md)
