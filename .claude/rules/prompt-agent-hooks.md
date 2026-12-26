---
created: 2026-02-27
modified: 2026-12-24
reviewed: 2026-09-16
paths:
  - ".claude/hooks/**"
  - "**/.claude-plugin/plugin.json"
  - ".claude/settings*.json"
---

# Prompt-Based and Agent-Based Hooks

When to use LLM-powered hooks (`type: "prompt"` and `type: "agent"`), HTTP hooks (`type: "http"`), or deterministic command hooks (`type: "command"`).

## Hook Type Decision

| Choose... | When... | Example |
|-----------|---------|---------|
| `type: "command"` | Logic is deterministic: regex, field presence, exit codes | Frontmatter validation, anti-pattern regex, git stash check |
| `type: "http"` | Logic is deterministic but handled by a **remote service** | Centralized policy enforcement, external audit logging, webhook integrations |
| `type: "prompt"` | Decision requires **judgment** and the hook input data is sufficient | Task completeness evaluation, prompt classification, output quality |
| `type: "agent"` | Decision requires judgment **and** inspecting files or running commands | Test verification, code review, implementation quality checks |
| `type: "mcp_tool"` (2.1.118+) | The check needs to call an MCP tool directly, without prompt/agent overhead | MCP-server-backed lookups or validations |

> **Note (2.1.118)**: Hooks can invoke MCP tools directly via `type: "mcp_tool"`. The changelog names the capability but not its config schema (which server/tool fields it takes) or which events accept it — confirm against code.claude.com/docs before authoring one. Not yet folded into the decision tree below.

### Quick Decision Tree

```
Does the check have a deterministic rule?
├─ Yes →
│   Is the logic handled by a remote service?
│   ├─ Yes → type: "http" (webhook, centralized policy)
│   └─ No → type: "command" (regex, field check, exit code)
└─ No, requires judgment →
    Does verification need to read files or run commands?
    ├─ No, hook input data is enough → type: "prompt"
    └─ Yes, needs filesystem/tool access → type: "agent"
        (not on PermissionRequest — refused there since 2.1.280;
         use a command or http hook that does the inspection itself)
```

## Supported Events

Not all events support prompt/agent hooks.

### Events supporting all three types

| Event | Typical Use |
|-------|-------------|
| `PermissionRequest` | Auto-approve/deny based on intent (`prompt` only; `agent` refused since 2.1.280, use `command`/`http`) |
| `PreToolUse` | Block unsafe tool calls based on context |
| `PostToolUse` | Evaluate tool output quality |
| `PostToolUseFailure` | Decide whether to retry or abort |
| `Stop` | Task completeness gates |
| `SubagentStop` | Subagent output quality verification |
| `TaskCompleted` | Implementation completeness checks |
| `UserPromptSubmit` | Prompt classification, context injection |
| `Elicitation` | Auto-accept/decline MCP input requests |
| `ElicitationResult` | Override MCP input results before sending |
| `MessageDisplay` (2.1.152+) | Judgment-based redaction or rewriting of assistant message text before it is displayed |

> **Note (2.1.152)**: `MessageDisplay` fires as an assistant message is about to be rendered and can transform or hide the displayed text (see `docs/rules/hooks-reference.md`). Because deciding *what* to redact or rewrite is often a judgment call, it belongs with the judgment-capable events above rather than the command-only list — though a deterministic redaction (regex over the text) is still a `type: "command"` job. Follow the decision tree: deterministic rule → `command`; needs judgment on the message text alone → `prompt`.

### Events supporting only `type: "command"`

| Event | Reason |
|-------|--------|
| `SessionStart` | Environment setup is mechanical |
| `SessionEnd` | Cleanup is mechanical |
| `Setup` | Environment bootstrap is mechanical |
| `PreCompact` | Context preservation is data extraction |
| `SubagentStart` | Prompt injection is mechanical |
| `TeammateIdle` | Task assignment is mechanical |
| `WorktreeCreate` | Dependency installation is mechanical |
| `WorktreeRemove` | Cleanup is mechanical |
| `ConfigChange` | Audit logging is mechanical |
| `Notification` | Notification routing is mechanical |
| `DirectoryAdded` (2.1.219+) | Directory registration is mechanical, similar to WorktreeCreate/Remove — placed here by analogy; the changelog does not state its supported hook types explicitly, confirm against code.claude.com/docs |

> **`PreSkillShellCommand` (2.1.332)**: a new event that can refuse a skill's or command's inline `!` shell lines as the skill loads. It gives skill-embedded shell its own gate, separate from `UserPromptSubmit` (which runs before expansion and stops the whole prompt). It and `Interrupt` (2.1.335) take `command`, `http` and `mcp_tool` hooks, not `prompt` or `agent` ones. A `prompt` or `agent` hook on `PreSkillShellCommand` cannot run and blocks each command it matches.

> **Note (2.1.142)**: Attempting to register a prompt- or agent-type hook for `SessionStart`, `Setup`, or `SubagentStart` now fails fast with a clear "use a command-type hook instead" error. Previously these registrations were silently dropped, making misconfiguration hard to diagnose. If you need LLM judgment at session start, run a command hook that shells out to `claude --print` or another deterministic invocation.

> **Note (2.1.152)**: Although `SessionStart` is command-only, its command hooks gained two `hookSpecificOutput` fields — `reloadSkills: true` (re-scan skill directories mid-session) and `sessionTitle` (set the session title on startup/resume). See `docs/rules/hooks-reference.md` for the schema.

## Configuration Schema

> **Command-hook exec form (2.1.139)**: command-type hooks accept an `args: string[]`
> field as an alternative to a `command` string. The exec form spawns the command
> directly without a shell wrapper, so path placeholders (e.g. `${CLAUDE_PLUGIN_ROOT}`)
> need no quoting and shell-metacharacter escaping is avoided. Prefer `args` when an
> argument may contain spaces or special characters.

### Prompt Hook

Single-turn LLM evaluation. Haiku by default, 30-second timeout.

```json
{
  "type": "prompt",
  "prompt": "Evaluate whether... $ARGUMENTS",
  "model": "haiku",
  "timeout": 30
}
```

| Field | Required | Default | Description |
|-------|----------|---------|-------------|
| `type` | Yes | — | `"prompt"` |
| `prompt` | Yes | — | Prompt text. `$ARGUMENTS` is replaced with hook input JSON |
| `model` | No | Fast model (Haiku) | Model for evaluation. Accepts aliases such as `haiku` or `sonnet` since 2.1.330; on older clients give a full model ID |
| `timeout` | No | 30s | Seconds before canceling |
| `statusMessage` | No | — | Custom spinner message while running |

### Agent Hook

Multi-turn subagent with tool access (Read, Grep, Glob, Bash). 60-second default timeout.

```json
{
  "type": "agent",
  "prompt": "Verify that... $ARGUMENTS",
  "model": "haiku",
  "timeout": 60
}
```

| Field | Required | Default | Description |
|-------|----------|---------|-------------|
| `type` | Yes | — | `"agent"` |
| `prompt` | Yes | — | Prompt describing what to verify. `$ARGUMENTS` is replaced with hook input JSON |
| `model` | No | Fast model (Haiku) | Model for the agent |
| `timeout` | No | 60s | Seconds before canceling |
| `statusMessage` | No | — | Custom spinner message while running |

An agent hook honours its `model` since 2.1.300: aliases such as `haiku` resolve, and a subagent's model no longer overrides the hook's. If the model is unavailable the hook falls back to the **caller's** model; before 2.1.300 it fell back to **allowing the action**, a fail-open bug, so an older agent-hook gate with a `model` that might be unavailable was not a gate. Since 2.1.327 an agent hook no longer runs past its timeout while compacting after a too-large refusal, so `timeout` bounds it in that case too.

### MCP Tool Hook (2.1.118+)

Hooks can invoke an MCP tool directly via `type: "mcp_tool"` instead of running a shell command or an LLM evaluation. The changelog entry names the capability but not its field-level config shape (e.g. which fields identify the target server and tool, or how arguments are supplied) — confirm the exact schema against code.claude.com/docs before authoring one.

On blocking events (`PreToolUse` etc.), an `mcp_tool` hook waits for a still-connecting MCP server, up to the MCP connect timeout (2.1.281). Before that it was skipped, so a gate backed by a slow-starting server silently passed. When the server restarts or its connection keeps dropping, the hook is retried since 2.1.354, so it may run twice, and the action goes ahead if the retry fails. Set `"onFailure": "block"` on a gate. Only 2.1.353 blocked by default there.

## Response Schema

Both prompt and agent hooks return the same JSON:

```json
{"ok": true}
```

```json
{"ok": false, "reason": "Explanation of what's wrong or what remains"}
```

- `ok: true` → action proceeds
- `ok: false` → action is blocked; `reason` is fed back to Claude as feedback

> **`continueOnBlock` for PostToolUse (2.1.139)**: by default an `ok: false` from a
> PostToolUse hook halts the turn. Setting `"continueOnBlock": true` on a PostToolUse
> hook instead feeds the rejection `reason` back to Claude and lets the turn continue —
> Claude can react to the feedback without the turn being terminated.

> **`additionalContext` for Stop/SubagentStop (2.1.163)**: instead of `ok: false`
> (which surfaces as a hook block), a `Stop` or `SubagentStop` hook can return
> `hookSpecificOutput.additionalContext` to feed Claude feedback and keep the turn
> going **without being labeled a hook error**. Reach for it for soft nudges that
> should steer the next turn but shouldn't read as a failure; reserve `ok: false`
> for genuine gates. See `hooks-reference.md` § Stop / SubagentStop for the schema.

## Stop Hook Loop Prevention

Stop hooks fire **every time** Claude finishes responding, including after it acts on a Stop hook's feedback. Prevent infinite loops by checking the `stop_hook_active` field. Since 2.1.274, repeat blocks from a Stop prompt hook no longer re-send its whole prompt; they name the condition with a 500-character label.

```json
{
  "type": "prompt",
  "prompt": "First check: if stop_hook_active is true in the input, respond with {\"ok\": true} immediately — Claude is already addressing a previous stop hook. Otherwise, evaluate whether all tasks are complete. $ARGUMENTS"
}
```

For command hooks, check the field in your script:
```bash
if [ "$(echo "$INPUT" | jq -r '.stop_hook_active')" = "true" ]; then
  exit 0
fi
```

## Writing Effective Prompts

### Prompt Hook Prompts

Keep prompts focused on a single judgment call. The model receives the hook input JSON via `$ARGUMENTS`.

**Effective pattern:**
```
You are evaluating whether [specific condition]. Context: $ARGUMENTS

Check if:
1. [Specific criterion]
2. [Specific criterion]

Respond with {"ok": true} if [condition met], or {"ok": false, "reason": "what's wrong"}.
```

**Avoid:**
- Vague instructions ("check if things look good")
- Multiple unrelated checks in one prompt
- Instructions that require filesystem access (use agent hooks instead)

Before 2.1.294, `prompt` and `agent` hooks phrased as instructions ("Block commands that…") **allowed what they should block**; 2.1.294 also improved how instruction-phrased Stop/SubagentStop `prompt` hooks are judged, so Claude is less likely to stop early. A gate of that shape on an older client failed open without any error, so phrase it as the condition-and-verdict pattern above when older clients must be supported. Prompt hooks also failed on Mantle and on gateways that reject structured outputs until 2.1.288, which added `CLAUDE_CODE_DISABLE_STRUCTURED_OUTPUTS`; `CLAUDE_CODE_DISABLE_EXPERIMENTAL_BETAS` strips the structured-output format from prompt-hook requests since 2.1.287.

### Agent Hook Prompts

Give the agent clear verification steps and tell it what tools to use.

**Effective pattern:**
```
Verify [condition] by:
1. Read [specific files]
2. Check [specific conditions]
3. Run [specific command] if needed

Context: $ARGUMENTS

Respond with {"ok": true} if [all checks pass], or {"ok": false, "reason": "specific failures"}.
```

## Cost and Latency Considerations

| Hook Type | Latency | Cost | Use When |
|-----------|---------|------|----------|
| `command` | ~10ms | Free | Deterministic checks |
| `http` | ~50-500ms | Free (self-hosted) | Remote/centralized deterministic checks |
| `prompt` | ~1-3s | Low (Haiku) | Judgment on hook input data |
| `agent` | ~5-60s | Medium | Verification needing file/tool access |

### Optimization Tips

- Default to `command` hooks — free and instant
- Convert `agent` hooks to `command` hooks when the logic is deterministic (e.g., test verification: `git diff` + test runner detection is a bash script, not an LLM task)
- Use `prompt` hooks sparingly on high-frequency events (`PreToolUse` fires often)
- Reserve `agent` hooks for checks that genuinely require LLM judgment AND tool access
- Set appropriate timeouts (don't use 120s when 30s suffices)
- Use the `model` field to pick the cheapest model that works
- Prompt and agent hooks run at most **24 at a time per session**, sub-agents included, plus at most 12 that have waited longer than their event's timeout (2.1.312; this replaced the 2.1.302 cap of 12 per event). The rest queue, so a prompt/agent hook on a high-fan-out event (`PreToolUse` during parallel tool calls) adds queueing latency on top of its own 1-60s. A `timeout` under 1 second counts as 1 second (2.1.312)

### Anti-Patterns

- **SessionEnd hooks that mutate git state**: Hooks that run `git switch main`, `git pull`, or auto-commit affect every repository and cause unintended side effects across unrelated sessions. Keep SessionEnd hooks to cleanup only (temp files, logs).

## Plugin Integration Patterns

### Layered Validation

Combine command hooks (fast/free structural checks) with prompt/agent hooks (judgment-based quality checks):

```json
{
  "PreToolUse": [
    {
      "matcher": "Write|Edit",
      "hooks": [
        {
          "type": "command",
          "if": "Write(docs/prps/**)",
          "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/check-prp-structure.sh\"",
          "timeout": 10
        },
        {
          "type": "agent",
          "if": "Write(docs/prps/**)",
          "prompt": "Read the PRP being written and evaluate content quality...",
          "timeout": 30
        }
      ]
    }
  ]
}
```

The command hook runs first (fast structural validation). If it passes, the agent hook evaluates content quality. Both must pass for the action to proceed.

**The `matcher` sees only the tool name.** A value such as `"Skill(prp-execute)"` or
`"Write(docs/prps/**)"` is not a filter: it is a regex tested against `Skill` or
`Write`, and never matches — blueprint-plugin shipped this example's earlier form
and its hooks never ran. Scope by path with the handler's `if` field (one
permission rule per handler; path patterns fixed in 2.1.176), or filter inside a
command hook. `scripts/check-hook-matchers.sh` rejects the permission-rule form.

**An agent hook cannot filter itself**, so give it only a matcher (plus `if`) whose
every hit is worth an agent run. `if` does not cover every tool: on 2.1.295 neither
`Skill(name)` nor `Skill(skill:name*)` matched a Skill call, so an agent hook for
one specific skill has no cheap trigger — put the check in the skill body, or in a
command hook that filters `tool_input.skill`.

### Event-Specific Patterns

| Event | Recommended Type | Pattern |
|-------|-----------------|---------|
| `Stop` | `prompt` | Task completeness evaluation |
| `Stop` | `command` | Test suite verification (deterministic: `git diff` → detect test runner → run tests) |
| `SubagentStop` | `prompt` | Output completeness check |
| `TaskCompleted` | `agent` | Implementation quality gate |
| `UserPromptSubmit` | `prompt` | Intent classification, safety check |
| `PreToolUse` | `command` + `prompt` | Structural check + judgment |

## Checklist for New Prompt/Agent Hooks

- [ ] Event supports `type: "prompt"` or `type: "agent"` (see Supported Events; no `agent` on `PermissionRequest`)
- [ ] Hook type matches the decision complexity (see Decision Tree)
- [ ] Prompt includes `$ARGUMENTS` placeholder for hook input
- [ ] Stop hooks check `stop_hook_active` to prevent infinite loops
- [ ] Timeout is set explicitly and appropriate for the task
- [ ] Prompt is specific and includes clear success/failure criteria
- [ ] Agent hooks describe what files to read or commands to run
- [ ] Model is appropriate (Haiku for simple judgment, Sonnet for complex)
- [ ] High-frequency events prefer `command` or `prompt` over `agent`

> **Note (2.1.229)**: Self-hosted runner sessions can also receive **server-supplied hooks** — hooks injected by the runner infrastructure itself, matching how managed environments already deliver hooks. See `.claude/rules/hooks-reference.md` § Self-Hosted Runner Lifecycle.

## Related Rules

- `.claude/rules/hooks-reference.md` — Complete hook event reference and schemas
- `.claude/rules/handling-blocked-hooks.md` — How to respond when hooks block actions
- `.claude/rules/agentic-permissions.md` — Granular tool permission patterns
- `.claude/rules/agent-development.md` — Agent configuration patterns
