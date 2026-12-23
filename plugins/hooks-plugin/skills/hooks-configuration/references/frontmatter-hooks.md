# Frontmatter hooks example

```yaml
---
name: my-skill
description: A skill with hooks
allowed-tools: Bash, Read
hooks:
  PreToolUse:
    - matcher: "Bash"
      hooks:
        - type: command
          command: '"${CLAUDE_PROJECT_DIR}"/.claude/skills/my-skill/scripts/check-command.sh'
          timeout: 10
---
```

That path is for a project skill. In a plugin skill, write `'"${CLAUDE_PLUGIN_ROOT}"/skills/my-skill/scripts/check-command.sh'`. `${CLAUDE_SKILL_DIR}` is filled in only in the skill's text and in the Bash rules of `allowed-tools`, not in a hook command: the script would not be found, and a missing script does not block anything.

The hook is active from the moment the skill is invoked until the conversation is left (`/clear`, `/resume`). `once: true` on a handler removes it after its first successful run. An `allow` from a skill's hook is ignored in auto mode.
