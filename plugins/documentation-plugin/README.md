# Documentation Plugin

Documentation generation, synchronization, and knowledge management for Claude Code projects.

## Overview

Comprehensive documentation tooling for generating API references, maintaining README files, synchronizing docs with codebase, creating decommission plans, converting Markdown to LaTeX PDFs, and keeping published docs honest — link to the single source of truth, verify machine-read facts, and recover failed doc fetches.

## Skills

| Skill | Description |
|-------|-------------|
| `/docs:sync` | Synchronize documentation with actual skills, commands, and agents in codebase |
| `/docs:generate` | Update project documentation from code annotations |
| `/docs:decommission` | Generate comprehensive service decommission documentation |
| `/docs:latex` | Convert Markdown documents to professional LaTeX with TikZ visualizations and compile to PDF |
| `/docs:reference-check` | Flag markdown that names repo paths or relative links that no longer exist (`check-doc-references.py`); advisory or `--strict`, allowlist, chezmoi-aware |
| `/docs:fetch-fallbacks` | Recover a failed or empty WebFetch: strip the query, `raw.githubusercontent`, `gh api`, docs source at a pinned tag, context7/WebSearch |
| `claude-blog-sources` | Access Claude Blog for latest features, patterns, and best practices |
| `docs-single-source` | Link docs to the single source of truth instead of restating it |
| `docs-claim-hygiene` | Keep doc claims honest — write the command, not a moving reading; scope every measurement; a correction must reach the summaries, not only the argument |
| `docs-verify-machine-facts` | Verify machine-read values (`scutil`, `route`, `ifconfig`, local config) against the authoritative IaC before publishing |
| `public-export-sanitization` | Scan an internal-to-public export for leaked identifiers and repo-escaping links (`check-public-export.sh`), then genericize |

## Hooks

| Hook | Event | Behaviour |
|------|-------|-----------|
| `public-repo-leak-gate.sh` | PreToolUse (Bash, GitHub MCP writes) | On `git commit`, `gh pr`/`gh issue` writes and GitHub MCP writes whose destination repo is **public** (or of unreadable visibility), scans the outbound text with `check-public-export.sh` and asks before publishing anything that matches an internal-identifier pattern. Silent for private, internal and local-only repos and for clean text. Opt out: `CLAUDE_HOOKS_DISABLE_PUBLIC_LEAK_GATE=1`. Design: [ADR-0025](../../docs/adrs/0025-visibility-gated-public-leak-nudge.md) |

`repo-visibility.sh` resolves a repo's visibility through `gh api` with a 24 h cache (`CLAUDE_REPO_VISIBILITY_TTL`); the gate is its only caller.

## Agents

This plugin ships no agents. `/docs:generate` delegates to `agents-plugin:docs`, and `claude-blog-sources` suggests `agents-plugin:research`, so install **agents-plugin** for those.

## Usage Examples

### Sync Documentation

Keep your documentation in sync with the actual codebase:

```bash
# Sync all documentation
/docs:sync

# Sync only skills documentation
/docs:sync --scope skills

# Preview changes without modifying
/docs:sync --dry-run
```

### Generate Project Documentation

Create comprehensive documentation from your code:

```bash
# Generate all documentation
/docs:generate

# Generate API reference only
/docs:generate --api

# Update README from code analysis
/docs:generate --readme

# Generate changelog from git history
/docs:generate --changelog
```

### Create Decommission Plan

Generate a decommission checklist for a service:

```bash
/docs:decommission my-service-name
```

Creates `DECOMMISSION-my-service-name.md` with comprehensive checklists for:
- Infrastructure resources
- Data management
- Access and security
- DNS and networking
- Integration dependencies
- Monitoring cleanup
- Documentation archival

### Convert Markdown to LaTeX PDF

Convert Markdown documents to professional, print-ready LaTeX PDFs with visualizations:

```bash
# Convert a roadmap document with visualizations
/docs:latex docs/ROADMAP.md --visualizations --report-type=roadmap

# Convert a project lifecycle report
/docs:latex docs/PROJECT_REPORT.md --report-type=lifecycle

# Generate LaTeX source only (no PDF compilation)
/docs:latex docs/DOCUMENT.md --no-compile
```

Produces professional documents with:
- TikZ timeline diagrams and charts
- Color-coded priority indicators
- Styled callout boxes (info, warning, success)
- Professional tables with booktabs
- Hyperlinked table of contents

### Recover a Failed Doc Fetch

When a `WebFetch` returns 404/403 or times out, walk the fallback ladder instead of retrying the same URL:

```bash
/docs:fetch-fallbacks
```

Reads the failure signature and applies the matching fallback — strip the query string, rewrite to `raw.githubusercontent.com`, fall back to `gh api repos/<owner>/<repo>/contents/<path>`, then context7 or `WebSearch`. Stops at two attempts.

### Catch Dangling Doc References

After a refactor moves or deletes files, find every doc still pointing at the old paths:

```bash
/docs:reference-check            # advisory: STATUS=WARN, exit 0
/docs:reference-check --strict   # CI gate: STATUS=ERROR, exit 1
```

Docs that describe another repo's layout, or immutable records such as ADRs, go in `.doc-reference-allow`. The skill also covers copying the script into a repo and wiring it as a pre-commit hook and a lint task.

### Keep Published Docs Honest

Three reference skills load automatically while you write:

- `docs-single-source` — link to the single source of truth rather than restating it, so the copy cannot drift
- `docs-claim-hygiene` — write the command that takes a moving reading instead of the reading, scope every recorded measurement, and grep for a corrected claim across its summaries
- `docs-verify-machine-facts` — check values read off your own host (`ifconfig`, `scutil --dns`, `route get`, local config) against the authoritative IaC before they reach shared docs

## Workflow Integration

### Documentation-First Development

1. Create documentation before implementation
2. Use `/docs:generate` to extract API docs from code
3. Keep docs in sync with `/docs:sync` after changes
4. Research patterns with `claude-blog-sources` skill
5. Link rather than duplicate (`docs-single-source`) and verify host-read facts (`docs-verify-machine-facts`) before publishing

### Service Lifecycle

1. **Deployment**: Create decommission plan with `/docs:decommission`
2. **Development**: Generate docs with `/docs:generate`
3. **Maintenance**: Sync docs with `/docs:sync`
4. **Decommissioning**: Follow the decommission checklist

### Research Workflow

Use the `agents-plugin:research` agent for:
- Finding up-to-date library documentation
- Searching implementation guides
- Retrieving technical specifications
- Comparing technologies

## Companion Plugins

Works well with:
- **agents-plugin** - Provides the docs and research agents
- **project-plugin** - For project initialization and structure
- **git-plugin** - For committing documentation changes
- **testing-plugin** - For documenting test strategies
- **blog-plugin** - For technical write-ups that can be converted to LaTeX

## Installation

```bash
/plugin install documentation-plugin@laurigates-claude-plugins
```

## License

MIT
