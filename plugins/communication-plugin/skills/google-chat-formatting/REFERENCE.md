# Google Chat Formatting - Reference

Worked conversions and layout advice for Chat markup. The rules and the converter are in [SKILL.md](SKILL.md).

## Examples

### Meeting Notes

Markdown:

```markdown
# Meeting Notes - 2024-01-15

## Attendees
- Alice Johnson
- Bob Smith

## Decisions
**Priority:** High
**Timeline:** Q1 2024

### Action Items
1. Review proposal
2. Update docs
```

Chat markup:

```
*Meeting Notes - 2024-01-15*

*Attendees*
- Alice Johnson
- Bob Smith

*Decisions*
*Priority:* High
*Timeline:* Q1 2024

*Action Items*
1. Review proposal
2. Update docs
```

### Release Notes

Markdown:

```markdown
# Release v1.2.0

## New Features
- OAuth2 authentication ([guide](https://example.com/oauth))
- Dark mode support

## Bug Fixes
- Fixed timeout issue
- **Critical:** Security patch applied
```

Chat markup:

```
*Release v1.2.0*

*New Features*
- OAuth2 authentication (<https://example.com/oauth|guide>)
- Dark mode support

*Bug Fixes*
- Fixed timeout issue
- *Critical:* Security patch applied
```

### Sending Through a Webhook

Build `payload.json` with the webhook command in [SKILL.md](SKILL.md#convert), then POST it to the webhook URL with `Content-Type: application/json`. Posting is visible to the whole space, so show the text and get a go-ahead first. The URL contains its own key and token: keep it in an environment variable or a secret store.

## Layout

- Put a blank line between sections.
- Write labels the same way throughout: `*Label:* value`.
- Prefer short paragraphs and lists; many people read Chat on a phone.
- Replace a wide table with one `*Label:* value` line per row. A monospace table wraps on a narrow screen.

## Checking the Result

Unconverted Markdown shows up as doubled asterisks or a leading `#` outside code blocks:

```bash
grep -nE '\*\*|^#' output.txt
```

No output (exit 1) means nothing was found.
