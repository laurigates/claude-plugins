---
created: 2025-12-16
modified: 2026-12-23
compatibility: claude-code
reviewed: 2026-12-23
allowed-tools: Glob, Read, Bash(claude plugin validate *), Bash(find *)
model: opus
description: Audit Claude subagent configs for completeness, security, and best practices. Use when reviewing agents/ for missing frontmatter, overprivileged tools, or bad model choices.
args: "[--verbose]"
argument-hint: "[--verbose]"
name: meta-audit
---

# meta-audit

## When to Use This Skill

| Use this skill when... | Use custom-agent-definitions instead when... |
|---|---|
| Reviewing existing `.claude/agents/*.md` files for missing frontmatter, overprivileged tools, or wrong models | Authoring a new agent definition file from scratch |
| Validating read-only vs write-enabled agent privilege boundaries before committing | Configuring a single agent's `model`, `tools`, or `isolation` |
| Auditing agents across an entire project for naming and security consistency | Copying or generalising another project's agents (use meta-assimilate) |

## Context

- Agent definitions: !`find . -name "*.md" -path '*/agents/*' -not -path '*/node_modules/*' -not -path '*/.claude/worktrees/*'`
- Settings files: !`find . -maxdepth 3 -path '*/.claude/settings*.json' -type f`

## Your task

### 1. Discovery Phase

- Take the agent definition files from the Context list: project agents in `.claude/agents/` (subfolders included) and plugin agents in a plugin's `agents/`. Skip Markdown without agent frontmatter
- Run `claude plugin validate .claude/agents` for files whose YAML does not parse or that lack a description; it reads only the directory named, not subfolders
- Read each agent file to extract frontmatter and configuration
- Read `.claude/settings.json` and `.claude/settings.local.json` for permission rules

### 2. Frontmatter Validation

`name` and `description` are the only required fields; a file missing either is
skipped by Claude Code. Check the others for valid values:

- ✅ **name**: Agent identifier; required, unique, at most 256 characters, no `:`, no leading `-`. A filename that differs works but is a consistency note
- ✅ **description**: Required. States when to delegate to the agent
- ℹ️ **model**: optional (inherits when omitted); an alias (`opus`, `fable`, `sonnet`, `haiku`, `inherit`) or a current full ID (e.g. `claude-fable-5-2`); a dated ID from a superseded generation (`claude-opus-4-7`, `claude-sonnet-4-6`, `claude-fable-5-1`) is a finding — recommend the alias unless the pin is deliberate
- ℹ️ **effort**: optional `low`…`max` (overrides the session effort while the agent runs; default inherits); recommend `low` where the body describes mechanical work
- ℹ️ **color**: optional; one of `red`, `blue`, `green`, `yellow`, `purple`, `orange`, `pink`, `cyan`. A hex code is not accepted
- ℹ️ **tools**: optional; omitted means every tool available to subagents. `All` is not a tool name

**Flag issues:**

- Missing required fields
- Mismatched name vs filename (note, not an error)
- Invalid model names
- Invalid color values
- `hooks`, `mcpServers`, `permissionMode` or `initialPrompt` on a plugin agent, where Claude Code ignores them
- Keys Claude Code ignores on an agent — skill fields such as `context` or `allowed-tools`, and misspelled fields. An unrecognized key is dropped without an error, so it reads as configuration and does nothing ([sub-agents.md § Supported frontmatter fields](https://code.claude.com/docs/en/sub-agents#supported-frontmatter-fields))

### 3. Tool Assignment Analysis

Classify each agent by the job its body describes, then compare its tools:

| Job | Expected tools | Flag |
|-----|----------------|------|
| Research, analysis, review | `Read`, `Grep`, `Glob`, `LSP`, web tools | `Write`, `Edit`, `NotebookEdit` |
| Scanning, tests, debugging, CI | The read-only set plus `Bash` | `Write`/`Edit` when the body says it only reports |
| Refactoring, documentation, implementation | `Read`, `Edit`, `Write` | MCP servers or web tools the body never uses |

**Special privileges** (validate necessity):

- `Bash`: also writes files and reaches the network, so an agent with it is not read-only
- MCP servers (`mcp__<server>__*`): each should be named in the body
- No `tools` and no `disallowedTools`: the agent inherits everything; should be rare, validate justification
- A `disallowedTools` entry with a specifier (`Bash(git push *)`): removes all of `Bash`, not only that command

### 4. Security Assessment

Check for potential security issues:

**Overprivileged agents:**

- Agents that inherit every tool without clear justification
- Read-only agents with write/edit capabilities
- Unnecessary Bash or GitHub access
- Research agents with modification permissions

**Missing restrictions:**

- `.claude/settings.json` (shared) or `.claude/settings.local.json` should have deny rules for destructive operations; they apply to subagents too
- Allow list should be minimal and specific
- No wildcard tool access unless justified

**Privilege escalation risks:**

- Agents that can modify other agent configs
- Agents with both read and execute permissions
- Cross-agent permission leakage

### 5. Consistency Checks

Validate configuration consistency:

**Naming conventions:**

- Agent names use kebab-case
- Filenames match agent names
- Descriptions follow consistent format

**Model assignments:**

- All agents use appropriate Claude models
- No deprecated model references
- Consistent model selection strategy

**Tool groupings:**

- Similar agents have similar tool sets
- No duplicate or redundant tool assignments
- Clear separation of concerns

### 6. Report Generation

Create comprehensive audit report with:

**Executive Summary:**

- Total agents audited
- Critical issues found
- Security concerns
- Overall health rating

**Detailed Findings:**

- ❌ **Critical**: Missing required fields, security violations
- ⚠️ **Warnings**: Overprivileged agents, inconsistencies
- ℹ️ **Info**: Best practice suggestions, optimization opportunities

**Agent-by-Agent Analysis:**
For each agent, report:

- Configuration completeness (✅/❌ for each required field)
- Tool assignment appropriateness (✅/⚠️/❌)
- Security assessment (safe/review/risk)
- Recommendations for improvement

**Action Items:**

- Immediate fixes required (with file paths and line numbers)
- Optional improvements
- Configuration validation passed/failed

### 7. Output Format

Structure the report as:

```markdown
# Claude Agent Configuration Audit

## Executive Summary

- **Total Agents**: X
- **Configuration Issues**: Y
- **Security Concerns**: Z
- **Health Rating**: [EXCELLENT|GOOD|NEEDS_WORK|CRITICAL]

## Critical Issues

[List any critical problems requiring immediate fix]

## Agent Analysis Table

| Agent      | Model | Tools    | Color | Status    | Notes  |
| ---------- | ----- | -------- | ----- | --------- | ------ |
| agent-name | ✅/❌ | ✅/⚠️/❌ | ✅/❌ | PASS/FAIL | Issues |

## Security Assessment

[Tool privilege analysis and security concerns]

## Recommendations

[Prioritized action items with file paths]

## Detailed Findings

[Per-agent breakdown with specific issues]
```

### 8. Best Practices Reference

**Tool access principles:**

- Least privilege principle for tool access
- Clear separation between read-only and write-enabled agents
- `LSP` for language-specific work
- Minimal Bash access (only when required)
- Restricted GitHub access (only for git-ops and CI/CD)

**Configuration standards:**

- All required frontmatter fields present
- Consistent model selections across agents
- Appropriate tool permissions for agent role
- Clear descriptions that say when to delegate

### 9. Optional: Verbose Mode

If `--verbose` flag is provided:

- Show full frontmatter for each agent
- Display complete tool lists
- Include the permission rules from the settings files
- Provide detailed fix commands for each issue

## Notes

- This is a **read-only audit** - modifications require explicit user request
- Focus on configuration correctness and security implications
- Provide actionable recommendations with specific file locations
- Keep the per-agent status table (§7) as your running record while checking multiple agents; the task/todo tools (TodoWrite, TaskCreate…) are unavailable on Opus 4.8+/Sonnet 5/Fable unless opted in — see `.claude/rules/agentic-permissions.md` § "Task-tool availability"
