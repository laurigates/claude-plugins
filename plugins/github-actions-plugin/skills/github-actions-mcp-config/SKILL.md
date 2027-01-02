---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: github-actions-mcp-config
description: "MCP server config for GitHub Actions — tool permissions, env vars, multi-server setups. Use when configuring MCP servers in GitHub Actions workflows."
user-invocable: false
allowed-tools: Bash(actionlint *), Bash(gh run list *), Read, Write, Edit, Grep, Glob, WebFetch
---

# GitHub Actions MCP Configuration

## When to Use This Skill

| Use this skill when... | Use claude-code-github-workflows instead when... |
|---|---|
| Wiring `--mcp-config` JSON into `anthropics/claude-code-action@v1` | Designing the workflow trigger, permissions block, or job structure |
| Constraining tool access via `--allowedTools` / `--disallowedTools` patterns | Authoring PR-review, issue-triage, or CI-failure-autofix prompts |
| Adding a Python (uvx) or Node MCP server with secret-backed env vars | Setting up the auth method (API key vs Bedrock vs Vertex) — see github-actions-claude-auth |

Expert knowledge for configuring MCP (Model Context Protocol) servers in GitHub Actions workflows, including tool permissions and multi-server coordination.

## Rules for `claude_args`

| Rule | What happens otherwise |
|------|------------------------|
| Name the server's tools in `--allowedTools` (`mcp__<server>__*`) | The server starts, but each call waits on auto mode's safety review, or is denied under `acceptEdits`/`default` |
| Pass `--allowedTools` as one quoted, comma-separated value: `--allowedTools 'Bash(npm *),mcp__db__*'` | Unquoted, `Bash(npm *)` splits at the space; since Claude Code 2.1.333 some lists given as several values stop the launch |
| Comments go on their own line | An inline `#` drops every later argument |
| No apostrophe inside `--mcp-config '…'` JSON, secrets included | The quote ends early and the JSON breaks |
| Inline JSON or a config file, not both | The action merges inline JSON with its own servers; a file path given beside it can be dropped |
| Do not call your server `github` | The action has built-in servers whose names start with `github` |

## MCP Server Configuration

### Multiple MCP Servers with Secrets
```yaml
- uses: anthropics/claude-code-action@v1.0.298
  with:
    anthropic_api_key: ${{ secrets.ANTHROPIC_API_KEY }}
    claude_args: |
      --mcp-config '{
        "mcpServers": {
          "tracker": {
            "command": "node",
            "args": ["./tracker-mcp/dist/index.js"],
            "env": {"TRACKER_TOKEN": "${{ secrets.TRACKER_TOKEN }}"}
          },
          "postgres": {
            "command": "uvx",
            "args": ["postgres-mcp", "--access-mode=restricted"],
            "env": {"DATABASE_URI": "${{ secrets.DATABASE_URI }}"}
          }
        }
      }'
      --allowedTools 'mcp__tracker__*,mcp__postgres__*'
```

Pass credentials through `env`, not `args`: arguments show in process listings.
A `uvx` server needs uv on the runner (`astral-sh/setup-uv` before this step);
a Node server from the repository needs its install and build steps first.

### Python MCP Server from a Package
```yaml
- uses: anthropics/claude-code-action@v1.0.298
  with:
    anthropic_api_key: ${{ secrets.ANTHROPIC_API_KEY }}
    claude_args: |
      --mcp-config '{
        "mcpServers": {
          "data-processor": {
            "command": "uvx",
            "args": ["--from", "my-mcp-package", "run-server"],
            "env": {"API_KEY": "${{ secrets.API_KEY }}"}
          }
        }
      }'
      --allowedTools 'mcp__data-processor__*'
```

## Tool Access Control

By default the session runs in auto mode: file edits in the workspace run, a
safety review decides every other call no rule covers, a narrow allow rule skips
the review, and a broad one (`Bash(*)`, `Bash(npm run *)`) is ignored. For a
strict list, add `--permission-mode acceptEdits`, which denies what no rule
covers.

### Allow Test and Lint Commands
```yaml
claude_args: |
  --permission-mode acceptEdits
  --allowedTools 'Bash(npm test *),Bash(npm run lint *),Bash(pre-commit run *)'
```

### Allow Build Commands with Restrictions
```yaml
claude_args: |
  --allowedTools 'Bash(docker build *)'
  --disallowedTools 'Bash(docker push *)' 'Bash(curl *)' 'Bash(wget *)'
```

A deny rule matches the command as written. It is a guard against accidents, not
a sandbox: `Bash(make *)` still runs whatever the Makefile says.

### Enable GitHub Actions Access

`gh` in the session uses the Claude App token, so the job permission alone is
not enough. `additional_permissions` is a block string, not a map:

```yaml
jobs:
  claude:
    permissions:
      actions: read
      # plus the permissions the workflow already has
    steps:
      - uses: anthropics/claude-code-action@v1.0.298
        with:
          anthropic_api_key: ${{ secrets.ANTHROPIC_API_KEY }}
          additional_permissions: |
            actions: read
          claude_args: |
            --allowedTools 'Bash(gh run view *),Bash(gh run list *)'
```

## Tool Permission Reference

### Servers the Action Starts Itself

Read, Edit, Write, Glob and Grep need no configuration. The action's own MCP
servers start only when something asks for them:

| Server | Starts when |
|--------|-------------|
| `mcp__github_inline_comment__*` | `--allowedTools` names it, on a PR |
| `mcp__github__*` (GitHub MCP server, needs Docker) | `--allowedTools` names a `mcp__github__` tool |
| `mcp__github_ci__*` | On a PR with `actions: read`; with a `prompt`, also only when named |

### Command Patterns

`Bash(<command> *)` covers the command with any arguments, or none:
`'Bash(npm test *)'`, `'Bash(pytest *)'`, `'Bash(go test *)'`,
`'Bash(git diff *)'`, `'Bash(pre-commit run *)'`, `'Bash(actionlint *)'`,
`'Bash(gh pr view *)'`, `'Bash(terraform plan *)'`.

Grant the subcommand, not the tool: `Bash(kubectl *)` or `Bash(gh *)` includes
every destructive and publishing command it has.

## Organization-Wide Template

```yaml
# .github/workflows/claude-template.yml
name: Claude Code Template

on:
  workflow_call:
    secrets:
      ANTHROPIC_API_KEY:
        required: true
      MCP_CONFIG:
        description: 'JSON: {"mcpServers": {...}}'
        required: true

jobs:
  claude:
    runs-on: ubuntu-latest
    permissions:
      contents: write
      pull-requests: write
      issues: write
      id-token: write
    steps:
      - uses: actions/checkout@v5.1.0
      - uses: anthropics/claude-code-action@v1.0.298
        with:
          anthropic_api_key: ${{ secrets.ANTHROPIC_API_KEY }}
          claude_args: |
            --mcp-config '${{ secrets.MCP_CONFIG }}'
```

The calling job needs the same `permissions:`; a called workflow cannot raise
them.

## Troubleshooting

### MCP Server Errors
```yaml
# Fail early, before Claude starts: does the command resolve, is the secret set?
- env:
    API_KEY: ${{ secrets.API_KEY }}
  run: |
    uvx --from my-mcp-package run-server --help
    [ -n "$API_KEY" ] || { echo "::error::API_KEY is not set"; exit 1; }
```

Check a variable with `[ -n "$NAME" ]`, not `env | grep`: masking hides only the
exact secret value, so an encoded or derived form would reach the log.

The first record of the action's execution log lists each server with its status:

```yaml
- if: always() && steps.claude.outputs.execution_file != ''
  env:
    EXEC_FILE: ${{ steps.claude.outputs.execution_file }}
  run: jq -c '.[] | select(.subtype == "init") | .mcp_servers' "$EXEC_FILE"
```

### Tool Access Issues
- A tool was denied: list the denials from the execution log
  (claude-code-github-workflows `REFERENCE.md` § Denials are a count)
- Reading a run with gh returns 403: set `additional_permissions`
- `Unexpected input(s)` in the log: the input was removed; use `claude_args`

### Configuration Validation
```bash
# Validate workflow syntax
actionlint .github/workflows/claude.yml

# Check recent runs
gh run list --workflow=claude.yml
```

For authentication methods, see the github-actions-claude-auth skill; for security practices, github-actions-hardening. For workflow design patterns, see the claude-code-github-workflows skill.
