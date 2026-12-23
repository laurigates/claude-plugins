# Custom Agent Definitions — Reference

Supporting material for [`custom-agent-definitions`](SKILL.md). Loaded on demand.
The decision tables, schema overview, field reference, and best practices live in
`SKILL.md`; this file carries the full worked YAML examples and configuration
snippets.

## Isolated research agent

```yaml
---
name: research-agent
description: Research questions without modifying main context
model: opus
tools: WebSearch, WebFetch, Read
---

# Research Agent

You are a research specialist. Search for information and provide findings.
Your research doesn't affect the main conversation context.
```

A named agent is isolated by default, so the definition needs no context field:
it starts without the caller's conversation and only its final result returns.
Do not add `context: fork` — that is a skill frontmatter field, and on an agent
Claude Code ignores it without an error.

**When to use a research agent:** exploratory research that shouldn't pollute
main context, parallel investigations with conflicting approaches, isolated
experiments, background tasks that run independently. When the subagent needs
the conversation so far, dispatch `subagent_type: "fork"` instead.

## Read-only explorer (`disallowedTools`)

```yaml
---
name: read-only-explorer
description: Explore codebase without modifications
model: opus
effort: low  # mechanical exploration — dial effort down on the chosen tier
tools: Bash, Read, Grep, Glob
disallowedTools: Write, Edit, NotebookEdit
---

# Read-Only Explorer

Explore and analyze code. Do not make any modifications.
```

Bash is there for read commands such as the git log and `rg`. It can also write files, so drop it
from `tools` when the agent must be strictly read-only. On macOS, Linux and WSL the
`Grep` and `Glob` tools reach an agent only when its `tools` list names them and
leaves out `Bash`; with `Bash` listed, the agent searches through the shell.

**When to use `disallowedTools`:** read-only agents that explore but don't modify,
restricting dangerous capabilities (Bash execution), sandboxing agents for
specific tasks, security-sensitive contexts.

## Complete example: security auditor

```yaml
---
name: security-auditor
description: Security-focused code review agent
model: opus
tools: Read, Grep, Glob, WebSearch
disallowedTools: Bash, Write, Edit
created: 2026-01-20
modified: 2026-01-20
reviewed: 2026-01-20
---

# Security Auditor Agent

You are a security auditor. Analyze code for vulnerabilities.

## Capabilities
- Read and analyze source code
- Search for security patterns
- Research known vulnerabilities

## Restrictions
- Cannot execute code (no Bash)
- Cannot modify files (no Write/Edit)
- Work in isolated context

## Focus Areas
1. SQL injection vulnerabilities
2. XSS vulnerabilities
3. Authentication/authorization flaws
4. Secrets/credentials in code
5. Insecure dependencies
```

## Defining agents in plugins

Plugins define custom agents in their `agents/` directory; each file follows the
same YAML frontmatter + markdown body structure:

```
my-plugin/
├── .claude-plugin/
│   └── plugin.json
├── agents/
│   ├── security-auditor.md
│   ├── performance-analyzer.md
│   └── accessibility-checker.md
└── skills/
    └── ...
```

## Using custom agents

### Via the Agent tool

```
Agent tool with subagent_type="security-auditor" for security analysis.
```

### By asking

Name the agent in the prompt, or @-mention it to make sure it runs:

```text
Use the security-auditor subagent to audit the auth module
@agent-security-auditor audit the auth module
```

A plugin's agent takes its scoped name: `@agent-<plugin>:<agent>`.
Without a name, Claude picks an agent by matching the task to its `description`.

### As the whole session

```text
claude --agent security-auditor
```

## Common patterns

### Read-only research agent

```yaml
tools: Read, Grep, Glob, WebSearch, WebFetch
disallowedTools: Bash, Write, Edit
```

### Command runner (no edit tools; Bash can still write)

```yaml
tools: Bash, Read
disallowedTools: Write, Edit
```

### Documentation writer

```yaml
tools: Read, Write, Edit, Grep, Glob
disallowedTools: Bash
```

### Full-power developer

```yaml
# omit `tools` and `disallowedTools`: the agent inherits everything
```

## Best-practice snippets

Principle of least privilege — grant only the tools the agent needs:

```yaml
# Good: Minimal tools for the task
tools: Read, Grep, Glob

# Avoid: Overly permissive
tools: Bash, Read, Write, Edit, Grep, Glob, WebSearch, WebFetch
```

Combine an explicit whitelist with a safety blacklist:

```yaml
tools: Bash, Read, Grep
disallowedTools: Write, Edit
```

Clear, multi-line description:

```yaml
description: |
  Security auditor for identifying vulnerabilities in authentication
  and authorization code. Reports findings without modifying code.
```
