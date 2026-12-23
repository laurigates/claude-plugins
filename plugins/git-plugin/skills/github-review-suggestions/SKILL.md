---
name: github-review-suggestions
description: Post PR review change requests as GitHub suggested changes — one review, suggestion blocks, diff-line limits. Use when reviewing someone else's PR.
allowed-tools: Read, Write, Bash(gh pr view *), Bash(gh pr diff *), Bash(gh api *), TodoWrite
created: 2026-12-15
modified: 2026-12-15
reviewed: 2026-12-15
---

# Post Small Review Changes as Suggested Changes

When a review of someone else's PR asks for a change that is small and
self-contained (a line, a comment, a deleted block, a matching doc edit), post
it as a GitHub suggested change. The author then applies it with the **Commit
suggestion** button instead of retyping it.

Promoted from an always-loaded user rule; the rule keeps a one-line pointer.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|---|---|
| Reviewing someone else's PR and asking for small, line-level edits | Applying suggestions a reviewer left on *your* PR → `git-plugin:git-pr-feedback` |
| Turning a drafted review into one posted review with inline comments | Deciding what a PR comment should say at all → `git-plugin:github-comment-content` |

## Execution

1. **Confirm the review is to be posted.** Post only when the user asked for a
   posted review. Otherwise show the suggestions as a draft (path, line range,
   replacement text) and stop.
2. **Sort each requested change.**
   - Small and self-contained → a suggested change.
   - Needs judgment, spans several files, or is a design choice → a normal
     comment, no suggestion block.
   - On a line outside the PR diff → plain text in the review body, saying it
     is outside the diff. Only lines in the diff (changed lines and the context
     around them) can carry a comment.
3. **Keep dependent edits together.** When one change makes another line wrong
   (a removal that leaves a doc line stale), add a second suggestion on that
   line in the same review.
4. **Read the head SHA**: `gh pr view <n> --json headRefOid --jq .headRefOid`.
5. **Write one review payload** to the scratchpad, one `comments[]` entry per
   change, as in [Payload shape](#payload-shape).
6. **Post it as a single review**:
   `gh api repos/<owner>/<repo>/pulls/<n>/reviews --method POST --input <file>`.
   The `gh` login is the reviewer.
7. **Report** the review URL from the response (`.html_url`).

## Payload shape

```json
{
  "commit_id": "<headRefOid>",
  "event": "COMMENT",
  "body": "Review summary. Changes outside the diff go here as plain text.",
  "comments": [
    {
      "path": "docs/setup.md",
      "line": 42,
      "side": "RIGHT",
      "body": "Typo.\n\n```suggestion\nThe corrected line, indentation included.\n```"
    },
    {
      "path": "src/app.py",
      "start_line": 10,
      "start_side": "RIGHT",
      "line": 14,
      "side": "RIGHT",
      "body": "This block is dead since the refactor.\n\n```suggestion\n```"
    }
  ]
}
```

- The `suggestion` block holds the **full replacement** for the selected lines,
  indentation included.
- An **empty** `suggestion` block deletes the selected lines.
- A range uses `start_line` / `start_side` for its first line and `line` /
  `side` for its last.
- `event: COMMENT` leaves the verdict out. Use `REQUEST_CHANGES` or `APPROVE`
  only when the user asked for that verdict.

## Agentic Optimizations

| Context | Command |
|---|---|
| Head SHA | `gh pr view <n> --json headRefOid --jq .headRefOid` |
| Lines a comment may target | `gh pr diff <n>` |
| Post the review | `gh api repos/<o>/<r>/pulls/<n>/reviews --method POST --input review.json --jq .html_url` |

## Notes

- The `gh api` route worked where a GitHub MCP server's review tools returned
  401 (observed 2026-12), so prefer it for posting.
