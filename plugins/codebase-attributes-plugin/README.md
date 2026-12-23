# codebase-attributes-plugin

Structured codebase health attributes with severity-based agent routing.

## Installation

```bash
/plugin install codebase-attributes-plugin@laurigates-claude-plugins
```

`/attributes:route` delegates to agents from `agents-plugin`; install it too if you want routing.

## Flow

See [`docs/flow.md`](docs/flow.md) for a diagram of how the skills fit together.

## SessionStart Cue

When `.claude/attributes.json` exists in a repo, the plugin injects a one-line `additionalContext` cue at session startup/resume offering to run `/attributes:route` or `/attributes:dashboard`. The cue fires at most once per session and names the highest severity and category found. It never blocks — it is purely informational.

## Skills

| Skill | Description |
|-------|-------------|
| `/attributes:collect` | Collect codebase health attributes as structured JSON |
| `/attributes:route` | Route to specialized agents based on attribute severity |
| `/attributes:dashboard` | Compact text-based health dashboard with findings |

## How It Works

1. **Collect** — `/attributes:collect` scans the codebase for health signals (README, tests, linter, CI, security) and emits structured JSON with severity and remediation actions
2. **Route** — `/attributes:route` reads the attributes and delegates to the right agents (security-audit, test, docs, etc.) based on priority
3. **Dashboard** — `/attributes:dashboard` renders a compact terminal-style health overview

## Attribute Schema

Each attribute contains:

| Field | Type | Description |
|-------|------|-------------|
| `id` | string | Kebab-case identifier (e.g., `missing-readme`) |
| `category` | string | `docs`, `tests`, `security`, `quality`, `ci` |
| `severity` | string | `critical`, `high`, `medium`, `low`, `info` |
| `description` | string | Human-readable finding |
| `source` | string | Collector that produced this attribute |
| `actions` | array | Remediation actions: `type`, `target`, `args`, `auto_fixable` |
| `file` | string | Optional: the file the finding concerns |

## Integration

Works with the [`git-repo-agent`](https://github.com/laurigates/git-repo-agent) Python tool (which produces the same JSON schema) and the `agents-plugin` agents.
