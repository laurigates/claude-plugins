---
name: claude-security-settings
description: "Claude Code security settings: permission wildcards, shell operator protections, project-level allowlists. Use when auditing or hardening .claude/settings.json permissions."
user-invocable: false
allowed-tools: Bash(jq *), Read, Write, Edit, Glob, Grep, TodoWrite
created: 2026-01-20
modified: 2026-12-23
compatibility: claude-code
reviewed: 2026-12-23
---

# Claude Code Security Settings

## When to Use This Skill

| Use this skill when... | Use `configure-claude-plugins` instead when... |
|---|---|
| You need the permission-wildcard syntax, shell-operator protections, and project-level allowlist patterns | You want to wire a project's `.claude/settings.json` to the marketplace and enable plugins end-to-end |
| You are auditing or hardening an existing `.claude/settings.json` against the documented security conventions | You want runtime detection of marketplace enrollment and `enabledPlugins` before changing settings |
| Another skill needs to cite the canonical permission-wildcard reference | The user asked you to actually onboard a project to the laurigates/claude-plugins marketplace |

Expert knowledge for configuring Claude Code security and permissions.

## Core Concepts

Claude Code provides multiple layers of security:
1. **Permission wildcards** - Granular tool access control
2. **Compound-command matching** - Each part of a chained command is checked on its own
3. **Project-level settings** - Scoped configurations

## Permission Configuration

### Settings File Locations

Settings precedence, highest first ([settings docs](https://code.claude.com/docs/en/settings#settings-precedence)):

| Rank | Level | Source |
|------|-------|--------|
| 1 | **Managed** | `managed-settings.json`, an MDM policy, or server-managed settings. No other level overrides it |
| 2 | **Command line** | `--settings <file-or-json>`, for that session only |
| 3 | **Project local** | `.claude/settings.local.json` (kept out of git) |
| 4 | **Shared project** | `.claude/settings.json` (committed) |
| 5 | **User** | `~/.claude/settings.json` (all projects) |

What matters for hardening: `permissions.allow`/`deny` lists **merge** across levels rather than override, and a tool denied at any level cannot be allowed by any other level. A user-level deny blocks a project-level allow, and the reverse ([permissions docs](https://code.claude.com/docs/en/permissions#settings-precedence)). Put a guarantee in `deny` at the widest level you control; put an org-wide guarantee in managed settings. The full hierarchy, trust rules and per-key exceptions are in `health-plugin:settings-configuration`.

### Permission Structure

```json
{
  "permissions": {
    "allow": [
      "Bash(git status *)",
      "Bash(npm run *)"
    ],
    "deny": [
      "Bash(rm -rf *)",
      "Bash(sudo *)"
    ]
  }
}
```

## Wildcard Permission Patterns

### Syntax

```
Bash(command *)
```

- `Bash()` - Tool identifier
- `command` - Command prefix to match
- `*` - Wildcard suffix matching any arguments
- No `:ask` suffix exists: `Bash(git push *):ask` is ignored. Put the pattern in the `ask` list instead

### Permission Tiers

| Tier | Behavior | Example |
|------|----------|---------|
| `allow` | Auto-allowed, no prompt | `"allow": ["Bash(git status *)"]` |
| `ask` | Always prompts for confirmation | `"ask": ["Bash(git push *)"]` |
| `deny` | Auto-denied, blocked | `"deny": ["Bash(rm -rf *)"]` |

### Pattern Examples

| Pattern | Matches | Does NOT Match |
|---------|---------|----------------|
| `Bash(git *)` | `git status`, `git diff HEAD` | `git-lfs pull` |
| `Bash(npm run *)` | `npm run test`, `npm run build` | `npm install` |
| `Bash(gh pr *)` | `gh pr view 123`, `gh pr create` | `gh issue list` |
| `Bash(./scripts/*)` | `./scripts/test.sh`, `./scripts/build.sh` | `/scripts/other.sh` |

### Pattern Best Practices

**Granular permissions:**
```json
{
  "permissions": {
    "allow": [
      "Bash(git status *)",
      "Bash(git diff *)",
      "Bash(git log *)",
      "Bash(git add *)",
      "Bash(git commit *)"
    ]
  }
}
```

**Tool-specific patterns:**
```json
{
  "permissions": {
    "allow": [
      "Bash(bun test *)",
      "Bash(bun run *)",
      "Bash(biome check *)",
      "Bash(prettier *)"
    ]
  }
}
```

### Flag-Scoped Deny Rules: Use the Space Form

When a deny rule targets a specific flag (a force-push backstop is the canonical case), write it in **space form** — the trailing ` *` enforces a word boundary, so the prefix must be followed by a space or end-of-string and the rule stops at the exact flag:

```json
{
  "permissions": {
    "deny": [
      "Bash(git push --force *)",
      "Bash(git push -f *)"
    ]
  }
}
```

> **Gotcha — colon form widens to longer flags.** The `:*` suffix (`"Bash(git push --force:*)"`) has been observed prefix-matching the raw command string, so it also matched `git push --force-with-lease …` — silently hard-blocking the safe recovery form that stacked-PR workflows depend on. A deny rule blocks in every permission mode, `bypassPermissions` included, so the widening is a hard block, not a prompt (laurigates/claude-plugins#2038). Current official docs state an end-of-pattern `:*` is equivalent to the trailing space form, but the equivalence is not version-pinned in the changelog and the widening was observed in practice — the space form's word-boundary semantics are explicit, stable, and match what the permission dialog itself writes when you approve a prefix.

When auditing or generating deny entries, flag any entry ending in a flag followed by `:*` (e.g. `--force:*`, `-f:*`) and rewrite it to the space form.

## Shell Operator Protections

Operators are not blocked. An allow rule for one command does not extend to
whatever is chained after it.

### Security Behavior

Claude Code splits a compound command on `&&`, `||`, `;`, `|`, `|&`, `&` and newlines, and matches each subcommand separately ([permissions docs](https://code.claude.com/docs/en/permissions#compound-commands)):

1. An allow rule such as `Bash(git status *)` approves `git status && rm -rf build` only if every subcommand is allowed (by a rule or as a built-in read-only command); otherwise the command prompts.
2. A deny or ask rule applies when any subcommand matches it, including one inside a subshell, a command substitution or a `for` body.
3. An output redirect (`>`, `>>`) adds a check of the target against the `Edit` rules, protected paths and working directories. `Bash(git commit *)` allows the command, not the file it is redirected to ([redirections](https://code.claude.com/docs/en/permissions#redirections)).

Bash rules match the command text, so they are not a security boundary:
`Bash(rm *)` in `deny` does not match `/bin/rm`, and `Bash(curl *)` does not match
`sh -c 'curl …'`. Where a command must be impossible rather than unprompted, add
the [sandbox](https://code.claude.com/docs/en/sandboxing) or a PreToolUse hook.

### Auto mode (the default permission mode)

In auto mode there is no approval prompt for most actions. A command matching
a narrow `allow` rule (`Bash(git status *)`) runs immediately; `deny` and `ask`
rules still resolve first in every mode. Anything else — including
shell-operator compounds that no wildcard matches — goes to the safety
classifier, which allows or blocks it; on a block Claude receives the reason
and tries an alternative (3 consecutive or 20 total blocks pause auto mode and
resume prompting). Broad rules (`Bash(*)`, `Bash(python*)`, `Agent`) are
**dropped** on entering auto mode, so they buy nothing. Audit for: broad allow
rules (dead weight), and destructive commands that rely on a prompt rather
than a `deny` — under auto mode a prompt is not guaranteed. See the
[permission modes docs](https://code.claude.com/docs/en/permission-modes).

### Safe Compound Commands

To run a fixed sequence without a prompt per part, put it in a script:

```bash
#!/bin/bash
# scripts/deploy.sh
npm test && npm run build && npm run deploy
```

Then allow the script:
```json
{
  "permissions": {
    "allow": ["Bash(./scripts/deploy.sh *)"]
  }
}
```

## Common Permission Sets

Ready-made `allow` lists for read-only development, full git workflow, CI/CD, testing & linting, and security scanning live in [references/permission-sets.md](references/permission-sets.md) — read it when composing an allowlist for one of those workflows.

## Project Setup Guide

The four-step bootstrap (create `.claude/`, write project settings, gitignore the local file, add local settings) is in [references/project-setup.md](references/project-setup.md) — read it when setting up a project's settings files from scratch.

## Agentic Optimizations

| Context | Command |
|---------|---------|
| View project settings | `jq '.permissions' .claude/settings.json` |
| View user settings | `jq '.permissions' ~/.claude/settings.json` |
| Check loaded settings sources | `/status` (the `Setting sources` line) |
| Validate JSON | `jq . .claude/settings.json` |

## Quick Reference

### Permission Priority

See the [Settings File Locations](#settings-file-locations) table: managed, command line, project local, shared project, user. Permission lists merge across those levels, and a deny at any level wins.

### Wildcard Syntax

| Syntax | Meaning |
|--------|---------|
| `Bash(cmd *)` | Match `cmd` with any arguments |
| `Bash(cmd arg *)` | Match `cmd arg` with any following |
| `Bash(./script.sh *)` | Match specific script |

### Deny Patterns

Block specific commands:
```json
{
  "permissions": {
    "deny": [
      "Bash(rm -rf *)",
      "Bash(sudo *)",
      "Bash(chmod 777 *)"
    ]
  }
}
```

Flag-scoped deny rules (blocking a specific flag such as `--force`) must use the space form, never `:*` — see [Flag-Scoped Deny Rules](#flag-scoped-deny-rules-use-the-space-form).

## Error Handling

| Error | Cause | Fix |
|-------|-------|-----|
| Permission denied | Pattern doesn't match | Add more specific pattern |
| Compound command prompts | One of its parts matches no allow rule | Allow that part, or use a script wrapper |
| Settings not applied | Wrong file location | Check path and syntax |
| JSON parse error | Invalid JSON | Validate with `jq .` |

## Best Practices

1. **Start restrictive** - Add permissions as needed
2. **Use project settings** - Keep team aligned
3. **Use specific Bash patterns** - `Bash(git status *)` over `Bash`
4. **Script compound commands** - For fixed `&&` and `|` sequences
5. **Review periodically** - Remove unused permissions
