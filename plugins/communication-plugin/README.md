# Communication Plugin

Formatting and wording for text that leaves the repository: Google Chat messages and tickets.

## Skills

| Skill | Use when |
|-------|----------|
| [`google-chat-formatting`](skills/google-chat-formatting/SKILL.md) | Posting Markdown to Google Chat: decides whether it needs converting at all, and converts it with a script |
| [`ticket-drafting-guidelines`](skills/ticket-drafting-guidelines/SKILL.md) | Wording an issue, PR description or ticket: What/Why/How structure, neutral register, reference links |

Claude loads both on its own when a request matches; neither is a slash command.

### Google Chat Formatting

```
Markdown                              Chat markup
## Project Status                     *Project Status*
**Blockers:** none                    *Blockers:* none
See [the docs](https://example.com)   See <https://example.com|the docs>
```

The Chat API can also render standard Markdown (`"markupSyntax": "MARKUP_SYNTAX_MARKDOWN"`). The skill says when conversion is needed: messages typed by a person, incoming webhooks and older Chat apps.

### Ticket Drafting Guidelines

```markdown
## What
[Concise description of the subject]

## Why
[Context and motivation]

## How
[Implementation approach or resolution steps]
```

Complete feature, bug and refactoring tickets are in [complete-examples.md](skills/ticket-drafting-guidelines/references/complete-examples.md). For the GitHub issue itself (title format, templates, `gh issue create`), use `git-plugin:github-issue-writing`.

## Installation

```bash
claude plugin marketplace add laurigates/claude-plugins
claude plugin install communication-plugin@laurigates-claude-plugins
```

## License

MIT
