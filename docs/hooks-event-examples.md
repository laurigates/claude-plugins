# Hook Event Examples

Worked example scripts for the newer hook events. Moved out of [`.claude/rules/hooks-reference.md`](../.claude/rules/hooks-reference.md) to keep that path-scoped rule under the 50,000-char ceiling; the input fields each script reads are documented under "Input Schemas" there. Every script reads the event JSON from stdin and exits 0 when it succeeds. The `TaskCompleted` script blocks by printing a JSON `decision`, not through its exit code.

## WorktreeCreate — Set Up Worktree Environment

```bash
#!/bin/bash
# .claude/hooks/worktree-create.sh
INPUT=$(cat)
NAME=$(echo "$INPUT" | jq -r '.name')
WORKTREE_PATH="$(echo "$INPUT" | jq -r '.cwd')/.claude/worktrees/$NAME"

# This hook replaces Claude Code's own `git worktree add`, so create it here
git worktree add -b "worktree-$NAME" "$WORKTREE_PATH" >&2 || exit 1

# Install dependencies in the new worktree
if [ -f "$WORKTREE_PATH/package.json" ]; then
  (cd "$WORKTREE_PATH" && bun install --frozen-lockfile) >&2
fi

# The last stdout line is the path Claude Code uses; everything else goes to stderr
echo "$WORKTREE_PATH"
```

## WorktreeRemove — Clean Up After Worktree

```bash
#!/bin/bash
# .claude/hooks/worktree-remove.sh
INPUT=$(cat)
WORKTREE_PATH=$(echo "$INPUT" | jq -r '.worktree_path')

echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) | removing $WORKTREE_PATH" >> ~/.claude/worktree-removals.log

exit 0
```

## TeammateIdle — Assign Work to Idle Teammates

```bash
#!/bin/bash
# .claude/hooks/teammate-idle.sh
INPUT=$(cat)
TEAMMATE=$(echo "$INPUT" | jq -r '.teammate_name')

# Log idle event for team lead awareness
echo "$(date -u +%Y-%m-%dT%H:%M:%SZ): Teammate $TEAMMATE is idle" >> ~/.claude/team-activity.log

exit 0
```

## TaskCompleted — Validate Before Accepting

```bash
#!/bin/bash
# .claude/hooks/task-completed.sh
INPUT=$(cat)
TASK_SUBJECT=$(echo "$INPUT" | jq -r '.task_subject')

# Run tests if implementation task
if echo "$TASK_SUBJECT" | grep -Eqi 'implement|add|fix|refactor'; then
  if ! npm test >/dev/null 2>&1; then
    echo '{"decision": "block", "reason": "Tests must pass before task is accepted. Fix failing tests first."}'
    exit 0
  fi
fi

exit 0
```

## ConfigChange — Audit Configuration Changes

```bash
#!/bin/bash
# .claude/hooks/config-change.sh
INPUT=$(cat)
SOURCE=$(echo "$INPUT" | jq -r '.source')
FILE_PATH=$(echo "$INPUT" | jq -r '.file_path // "unknown"')

# Audit log all config changes
echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) | CONFIG | $SOURCE changed: $FILE_PATH" >> ~/.claude/config-audit.log

exit 0
```

## PermissionRequest — Approve or Deny

### Auto-Approve Known Safe Patterns

```bash
#!/bin/bash
INPUT=$(cat)
TOOL=$(echo "$INPUT" | jq -r '.tool_name')
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')

# Compare the whole command. A prefix match such as '^git status' also approves
# `git status && rm -rf build`.
case "$TOOL:$COMMAND" in
  "Bash:git status"|"Bash:git diff"|"Bash:git log"|"Bash:npm test")
    echo '{"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": {"behavior": "allow"}}}'
    exit 0
    ;;
esac

# All other requests: require human approval (default behavior)
exit 0
```

### Auto-Deny Dangerous Patterns

```bash
#!/bin/bash
INPUT=$(cat)
TOOL=$(echo "$INPUT" | jq -r '.tool_name')
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')

# Block destructive filesystem operations
if [ "$TOOL" = "Bash" ] && echo "$COMMAND" | grep -Eq 'rm\s+(-rf|-fr)\s+/'; then
  echo '{"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": {"behavior": "deny", "message": "Destructive root filesystem operation blocked"}}}'
  exit 0
fi

# Block force push to protected branches
if [ "$TOOL" = "Bash" ] && echo "$COMMAND" | grep -Eq 'git push.*--force.*main|git push.*--force.*master'; then
  echo '{"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": {"behavior": "deny", "message": "Force push to protected branch blocked"}}}'
  exit 0
fi

exit 0
```
