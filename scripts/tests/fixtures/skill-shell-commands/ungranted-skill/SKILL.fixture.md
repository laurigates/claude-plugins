---
name: ungranted-skill
description: Fixture for the ungranted_command finding in test-skill-shell-commands.sh (#3755). Use when testing.
allowed-tools: Bash(git status *), Bash(gh label list *), Bash(grep -q *), Read
---

# Ungranted commands

```bash
git status --porcelain
gh label list --json name --jq '.[].name' | grep -q session-feedback
git diff --stat
```

Undo a local edit with `git restore README.md`.

Publish only when the user asks: `git push origin main`.
