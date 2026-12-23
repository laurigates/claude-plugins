---
created: 2026-03-19
modified: 2026-12-23
reviewed: 2026-12-23
name: playwright-cli
description: "Playwright CLI browser automation — navigate, screenshot, fill forms, click. Use when automating browser tasks from the shell; 4-10x more token-efficient than Playwright MCP."
user-invocable: false
allowed-tools: Bash(playwright-cli goto *), Bash(playwright-cli click *), Bash(playwright-cli dblclick *), Bash(playwright-cli fill *), Bash(playwright-cli type *), Bash(playwright-cli press *), Bash(playwright-cli keydown *), Bash(playwright-cli keyup *), Bash(playwright-cli hover *), Bash(playwright-cli drag *), Bash(playwright-cli select *), Bash(playwright-cli check *), Bash(playwright-cli uncheck *), Bash(playwright-cli upload *), Bash(playwright-cli snapshot *), Bash(playwright-cli screenshot *), Bash(playwright-cli pdf *), Bash(playwright-cli mousemove *), Bash(playwright-cli go-back *), Bash(playwright-cli go-forward *), Bash(playwright-cli reload *), Bash(playwright-cli close *), Bash(playwright-cli close-all *), Bash(playwright-cli kill-all *), Bash(playwright-cli list *), Bash(playwright-cli open), Bash(playwright-cli open --headed), Bash(playwright-cli open --persistent), Bash(playwright-cli find *), Bash(playwright-cli tab-new *), Bash(playwright-cli tab-list *), Bash(playwright-cli tab-select *), Bash(playwright-cli --version), Bash(npx --no-install playwright-cli --version), Read, Grep, Glob, TodoWrite
---

# Playwright CLI

Playwright CLI (`@playwright/cli`) is a terminal-first browser automation tool designed for AI coding agents. It provides shell commands for browser control, saving snapshots and screenshots to disk instead of injecting them into the LLM context window.

## When to Use This Skill

| Use this skill when... | Use another skill instead when... |
|------------------------|----------------------------------|
| Automating browser tasks from CLI | Writing E2E test suites (use playwright-testing) |
| Navigating pages, clicking, filling forms | Sandboxed env without shell access (use Playwright MCP) |
| Taking screenshots or PDFs of web pages | Testing across multiple browsers systematically (use playwright-testing) |
| Verifying UI state during development | Setting up testing infrastructure (use configure-ux-testing) |
| Scraping or inspecting page content | Short exploratory sessions needing rich DOM inspection (use MCP) |

## CLI vs MCP

| Factor | Playwright CLI | Playwright MCP |
|--------|---------------|----------------|
| Token cost per task | ~27K tokens | ~114K tokens |
| Schema overhead | ~68 tokens (SKILL.md) | ~3,600 tokens (26 tools) |
| Requires | Shell/Bash access | MCP server config |
| Output | Files on disk | Inline in context |
| Best for | AI agents with shell (Claude Code, Copilot) | Sandboxed envs (Claude Desktop, Cursor) |

**Rule of thumb**: If the agent has Bash access, use CLI. If not, use MCP.

## Installation

```bash
# Global install
npm install -g @playwright/cli@latest

# Project-local
npm install --save-dev @playwright/cli@latest

# Verify
playwright-cli --version

# Project-local install: --no-install, because the unscoped npm package
# `playwright-cli` is a different, deprecated one
npx --no-install playwright-cli --version

# No browser yet: download one
playwright-cli install-browser chromium
```

Snapshots, console logs and unnamed screenshots go to `.playwright-cli/` in the working directory; add it to `.gitignore`. Launch settings (a browser's `executablePath`, launch arguments) are read from `.playwright/cli.config.json`.

## Core Workflow

The typical agent loop is: **open → snapshot → find ref → interact → snapshot again**. Every session starts with `open`; without it `goto` and the rest fail with `The browser 'default' is not open`.

```bash
# 1. Start the browser on a page; the output names the snapshot file it wrote
playwright-cli open https://example.com

# 2. Find element refs (e21, e35): print the whole snapshot, or search it
playwright-cli snapshot
playwright-cli find "Email"

# 3. Interact using element refs
playwright-cli fill e35 "user@example.com"
playwright-cli click e21

# 4. Verify result
playwright-cli snapshot

# 5. Shut the browser down
playwright-cli close
```

## Essential Commands

### Navigation

```bash
playwright-cli open [url]           # Start the browser, optionally navigate
playwright-cli goto <url>           # Navigate the open browser
playwright-cli go-back              # Browser back
playwright-cli go-forward           # Browser forward
playwright-cli reload               # Reload page
playwright-cli close                # Close the browser
```

### Interaction (using element refs from snapshots, or a unique selector)

```bash
playwright-cli click <ref>          # Click element
playwright-cli dblclick <ref>       # Double-click
playwright-cli fill <ref> <text>    # Fill input field
playwright-cli type <text>          # Type into focused element
playwright-cli hover <ref>          # Hover over element
playwright-cli select <ref> <val>   # Select dropdown option
playwright-cli check <ref>          # Check checkbox
playwright-cli uncheck <ref>        # Uncheck checkbox
playwright-cli drag <start> <end>   # Drag and drop
playwright-cli upload <abs-path>    # Fill the file chooser that a click just opened
```

### Keyboard & Mouse

```bash
playwright-cli press Enter          # Press key
playwright-cli press Tab
playwright-cli keydown Shift        # Hold key
playwright-cli keyup Shift          # Release key
playwright-cli mousemove 150 300    # Move mouse to coordinates
```

### Snapshots & Screenshots

```bash
playwright-cli snapshot                        # Print the page snapshot (YAML)
playwright-cli snapshot --filename=login.yaml  # Write it to ./login.yaml instead
playwright-cli screenshot                      # PNG in .playwright-cli/
playwright-cli screenshot --filename=home.png  # PNG at ./home.png
playwright-cli pdf --filename=output.pdf       # PDF at ./output.pdf
```

### Session Management

```bash
playwright-cli -s=myapp open https://app.com  # Start a named session
playwright-cli -s=myapp snapshot               # Snapshot in session
playwright-cli list                            # List all sessions
playwright-cli -s=myapp close                  # Close session browser
playwright-cli close-all                       # Close all browsers
playwright-cli kill-all                        # Force kill all
```

### Browser Options

```bash
playwright-cli open --headed             # Visible browser (needs a display)
playwright-cli open --persistent         # Keep cookies across restarts
playwright-cli -s=name delete-data       # Delete a persistent session's profile
```

## Common Patterns

### Form Submission

```bash
playwright-cli open https://app.com/login
playwright-cli snapshot
# Read snapshot, find email/password/submit refs
playwright-cli fill e12 "user@example.com"
playwright-cli fill e15 "password123"
playwright-cli click e18
playwright-cli snapshot  # Verify redirect
```

### Page Verification

```bash
playwright-cli open https://app.com/dashboard
playwright-cli screenshot
playwright-cli snapshot
# Read snapshot to verify expected elements are present
```

### Two Pages at Once

```bash
# Tabs of one browser: shared cookies
playwright-cli open https://app.example.com
playwright-cli tab-new https://docs.example.com
playwright-cli tab-list
playwright-cli tab-select 0

# Separate browsers: isolated cookies (two users, two apps)
playwright-cli -s=docs open https://docs.example.com
playwright-cli -s=app open https://app.example.com
playwright-cli -s=docs snapshot
playwright-cli -s=app fill e5 "value from docs"
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Start and verify | `playwright-cli open <url> && playwright-cli snapshot` |
| Quick visual check | `playwright-cli open <url> && playwright-cli screenshot` |
| Find one element's ref | `playwright-cli find '<text>'` |
| Value only, no status text | `playwright-cli --raw <command>` |
| Fill form field | `playwright-cli fill <ref> '<value>'` |
| Click and snapshot | `playwright-cli click <ref> && playwright-cli snapshot` |
| Save page as PDF | `playwright-cli pdf --filename=out.pdf` |
| Persistent session | `playwright-cli open --persistent <url>` |
| Named session | `playwright-cli -s=name open <url>` |
| Clean up | `playwright-cli close-all` |

## Output Behavior

| Command Type | Output |
|--------------|--------|
| snapshot | YAML printed to stdout; a file with `--filename` |
| screenshot, pdf | File in `.playwright-cli/`, or at `--filename` relative to the working directory |
| open, goto, reload, click | Playwright code, page URL and title, and the path of a fresh snapshot file |
| fill, type, press | Playwright code that ran |
| list | Session list to stdout |

After a navigation, read the snapshot file the output names instead of calling `snapshot` again. A failed command exits 1 with `### Error`.

## See Also

- **playwright-testing** — E2E test framework patterns (`@playwright/test`)
- **configure-ux-testing** — Set up Playwright infrastructure
- Official docs: https://playwright.dev
- CLI repo: https://github.com/microsoft/playwright-cli
- npm: https://www.npmjs.com/package/@playwright/cli
