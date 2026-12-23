---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: google-chat-formatting
description: Convert Markdown to Google Chat formatting. Use when formatting messages for Google Chat or converting Markdown documents to Google Chat syntax.
user-invocable: false
allowed-tools: Read, Write, Edit, Bash(python3 ${CLAUDE_SKILL_DIR}/scripts/md_to_gchat.py *), Bash(jq *), Bash(grep *), Bash(pbpaste *), Bash(pbcopy *)
---

# Google Chat Formatting

Google Chat has two text syntaxes. Which one a message needs depends on how it is sent.

## When to Use This Skill

| Use this skill when... | Use ticket-drafting-guidelines instead when... |
|---|---|
| Converting Markdown to Google Chat's single-asterisk bold | Drafting a GitHub issue, PR description, or technical ticket |
| Formatting status updates, meeting notes, or release notes for posting in Google Chat | Writing a structured What/Why/How bug report or feature request |
| Stripping headers and tables for a chat-channel announcement | Producing prose intended for a GitHub or docs surface (keep standard Markdown) |

## Pick the Syntax First

| How the message is sent | Syntax | What to do |
|---|---|---|
| A person types or pastes it into Chat | Chat markup | Convert |
| Incoming webhook | Chat markup by default | Convert |
| Chat API, app configured before Markdown became the default | Chat markup by default | Convert, or set `markupSyntax` |
| Chat API with `"markupSyntax": "MARKUP_SYNTAX_MARKDOWN"`, or a newly created app | Markdown (CommonMark plus tables) | Send the Markdown as it is; do not convert |

In Markdown mode, escape literal tildes (`\~30`): a pair of single tildes in one paragraph strikes out the text between them. Headings work for levels 1 to 3.

## Convert

```bash
python3 ${CLAUDE_SKILL_DIR}/scripts/md_to_gchat.py input.md > output.txt
```

It reads stdin when no file is given, so on macOS the clipboard converts in place:

```bash
pbpaste | python3 ${CLAUDE_SKILL_DIR}/scripts/md_to_gchat.py | pbcopy
```

For a webhook, let `jq` build the payload. It escapes the newlines and quotes that a hand-built JSON string would break on:

```bash
python3 ${CLAUDE_SKILL_DIR}/scripts/md_to_gchat.py notes.md | jq -Rs '{text: .}' > payload.json
```

Use the script instead of a `sed` chain. `sed` rewrites `# comment` lines inside code blocks, and after `**bold**` has become `*bold*` it cannot tell it from Markdown's `*italic*`.

For a short message written by hand, apply the table directly.

## Conversion Rules

| Markdown | Chat markup | Notes |
|----------|-------------|-------|
| `# Header` (any level) | `*Header*` | No headings in Chat markup |
| `**bold**`, `__bold__` | `*bold*` | |
| `*italic*`, `_italic_` | `_italic_` | |
| `~~strike~~` | `~strike~` | |
| `[text](url)` | `<url\|text>` | A bare URL links itself |
| `` `code` `` | `` `code` `` | Unchanged |
| Fenced block | Fenced block | Drop the language tag |
| `- item`, `* item` | `- item` | Chat renders these as bullets |
| Nested item | Four spaces per level | Two spaces do not nest |
| `1. item` | `1. item` | Shown as plain text |
| `> quote` | `> quote` | Supported |
| Table | Monospace block, or `*Label:* value` lines | No tables in Chat markup |
| Image | `<url\|alt text>` | |

One message holds at most 32,000 bytes, text and cards together. The script warns on stderr above that; split the text into several messages.

For worked examples (meeting notes, status updates, release notes) and layout advice, see [REFERENCE.md](REFERENCE.md).

## Resources

- **Message formatting (both syntaxes)**: https://developers.google.com/workspace/chat/format-messages
- **Formatting for people typing in Chat**: https://support.google.com/chat/answer/7649118
