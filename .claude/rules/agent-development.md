---
created: 2026-02-25
modified: 2026-12-24
reviewed: 2026-09-23
paths:
  - "**/agents/**"
---

# Agent Development (Claude Code 2.1.76+)

Patterns and standards for creating and configuring custom agents in Claude Code plugins.

> **Note (2.1.63)**: The `Task` tool was renamed to `Agent` tool. Existing `Task(...)` references in settings and agent definitions still work as aliases, but new code should use `Agent`.

> **Note (2.1.140)**: The `Agent` tool's `subagent_type` parameter accepts case- and separator-insensitive values. `"Code Reviewer"`, `"code_reviewer"`, and `"code-reviewer"` all resolve to the same agent. Prefer the canonical kebab-case form (`code-reviewer`) in plugin code so grep stays predictable.

> **Note (2.1.143)**: `claude --agent <name>` finds plugin-contributed agents without the `plugin:` prefix. Previously, `claude --agent code-reviewer` only matched user/project agents and silently missed `my-plugin:code-reviewer` even when the plugin was enabled.

> **Note (2.1.139)**: Subagent HTTP requests carry two correlation headers — `x-claude-code-agent-id` identifies the subagent, and `x-claude-code-parent-agent-id` identifies the spawning agent. Use these for tracing in HTTP hooks, MCP servers, and any proxy that wants to attribute traffic to specific agent chains.

> **Note (2.1.157)**: An `agent` field in `settings.json` is honored for dispatched sessions, selecting the named agent definition by default. A `--agent <name>` flag at the call site overrides the settings value.

## Agent vs Skill

| Use Agent When... | Use Skill When... |
|-------------------|-------------------|
| Task requires autonomous multi-step work | Task is a guided workflow with human oversight |
| Context isolation is needed | Context sharing is fine |
| Parallel execution with other agents | Sequential single-session work |
| Task produces self-contained output | Task collaborates with the main session |
| You want to protect the main context window | Main context can absorb the work |

## Agent File Structure

Agents live in `<plugin-name>/agents/<agent-name>.md`.

> **Note (2.1.198)**: The `/agents` wizard was removed; its menu entry followed in 2.1.281. Write `<plugin>/agents/<name>.md` directly (below).

### Required Frontmatter

```yaml
---
name: agent-name
description: What this agent does and when to use it.
model: opus
tools: Glob, Grep, Read, Edit, Write, Bash(npm *)
created: YYYY-MM-DD
modified: YYYY-MM-DD
reviewed: YYYY-MM-DD
---
```

> **Todo/task tools (2.1.233+)**: on current models a subagent has `TaskCreate`/`TaskUpdate`/`TaskList`/`TodoWrite` only when the parent session opted in; listing them in `tools:` does not opt in. An agent body that *depends* on the task list must say what to do without it. Mechanics: `.claude/rules/agentic-permissions.md` § Task-tool availability.

### Optional Frontmatter Fields

```yaml
---
# ... required fields above ...
color: red             # One of eight names, for UI display
isolation: worktree    # Filesystem isolation: give agent its own git worktree
permissionMode: default  # Permission mode: default, acceptEdits, dontAsk, bypassPermissions, plan
maxTurns: 20           # Maximum agentic turns before agent stops
effort: low            # Per-agent effort override (2.1.251+); default inherits session
background: false      # Set true to always run as a background task
memory: user           # Persistent memory scope: user, project, or local
skills:                # Preload skill content into agent context at startup
  - api-conventions
  - error-handling-patterns
mcpServers:            # MCP servers available to this agent
  - slack
hooks:                 # Agent-scoped hooks (active only when agent is running)
  Stop:
    - matcher: ""
      hooks:
        - type: command
          command: 'bash "${CLAUDE_PLUGIN_ROOT}/hooks/verify.sh"'
          timeout: 30
---
```

> **Note**: Agent hooks defined with `Stop` are automatically converted to `SubagentStop` when the agent runs as a subagent, since subagents fire `SubagentStop` instead of `Stop`.

> **Note (2.1.218)**: Agent-frontmatter `hooks:` fire only once the agent file's own containing folder has accepted the workspace-trust dialog.

### Complete Field Reference

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `name` | string | Yes | Agent identifier (kebab-case); `:` is rejected (2.1.218) — reserved for plugin namespacing (`plugin:agent-name`); at most 256 characters, a longer name is rejected (2.1.292) |
| `description` | string | Yes | Purpose and use cases for agent selection |
| `model` | string | Yes | `opus`, `sonnet`, `haiku`, `fable` (2.1.255+), `inherit`, or a full model ID (e.g. `claude-fable-5-2`). Aliases resolve to the current generation (`opus` → Opus 5.6, `sonnet` → Sonnet 5.6 on most plans and providers since 2.1.354, `haiku` → Haiku 5.5 since 2.1.293, `fable` → Fable 5.2 since 2.1.321). Per provider (2.1.354): Agent Platform and most Bedrock regions → 5.6 (Bedrock `sonnet`/`opusplan` was Sonnet 4.5); Bedrock in the EU, Japan and Australia stays on older models; Foundry defaults to Sonnet 5.6; Bedrock Mantle has no 5.6 yet; Enterprise gets 5.6 only after an admin turns it on, and its default stays Opus 5.5; the Claude apps gateway stays on 5.5. Full IDs honoured since 2.1.74 |
| `effort` | string | No | `low`, `medium`, `high`, `xhigh`, or `max` (2.1.251+) — overrides the session effort while this agent runs; default inherits. This is the per-agent cost lever the Model Selection section refers to |
| `tools` | comma-list | Yes | Tools the agent can use; use `Agent(name)` to restrict spawnable subagents |
| `isolation` | string | No | `worktree` to run agent in an isolated git worktree |
| `color` | string | No | Display color: `red`, `blue`, `green`, `yellow`, `purple`, `orange`, `pink` or `cyan`; a hex value is not accepted |
| `permissionMode` | string | No | `default`, `acceptEdits`, `dontAsk`, `bypassPermissions`, or `plan`. Before 2.1.292, `auto` entered auto mode even where auto mode was unavailable (disabled by settings, circuit breaker, or an unsupported model) |
| `maxTurns` | number | No | Maximum agentic turns before agent stops. The cap ends the run with no report, so an agent that sets it needs a `## Turn Budget` section (stop at about 80%, deliver the report, mark unfinished work Not verified); `scripts/check-agent-turn-budget.sh` enforces it (#3152) |
| `background` | bool | No | Set `true` to always run as a background task |
| `memory` | string | No | Persistent memory scope: `user`, `project`, or `local` |
| `skills` | list | No | Skill names to preload into agent context at startup; at most 32, each once (2.1.295) |
| `autoCompactWindow` | not stated upstream | No | Auto-compact the subagent earlier than the main conversation's window (2.1.296); also accepted in `--agents` definitions. Since 2.1.312 it also lowers a window set by `CLAUDE_CODE_AUTO_COMPACT_WINDOW`; it never raises one. Not yet in `check-agent-frontmatter-keys.sh`'s `DOCUMENTED_FIELDS`, so an agent using it fails that check until the list is refreshed from the docs |
| `mcpServers` | list | No | MCP server names or inline configs available to this agent |
| `hooks` | object | No | Agent-scoped hooks (same schema as settings.json hooks) |
| `disallowedTools` | comma-list | No | Tools to deny even if in the inherited list |
| `experimental.cacheTtl` | string | No | `5m` or `1h` (2.1.248+), written as a nested map (`experimental:` → `cacheTtl: 1h`) — prompt-cache TTL for the agent's own requests when no subagent TTL setting is configured; ignored on usage credits. Cache reads on Fable 5.1 are $0.25/MTok, so `1h` is cheap for agents re-spawned across a session |
| `omitClaudeMd` | bool | No | Run the subagent without user/project/local CLAUDE.md files (2.1.271+); managed policy files still load |
| `created` | date | Recommended | Initial creation date |
| `modified` | date | Recommended | Last substantive change |
| `reviewed` | date | Recommended | Last verified against current docs |

Claude Code ignores an agent frontmatter key it does not recognize, without an error ([sub-agents.md § Supported frontmatter fields](https://code.claude.com/docs/en/sub-agents#supported-frontmatter-fields)); since 2.1.296, `--debug` names unrecognized fields with a typo hint. That includes the skill-only fields `context`, `agent`, and `allowed-tools`, which read as if they configure the agent and do nothing on one. `scripts/check-agent-frontmatter-keys.sh` fails on any key outside the documented set plus the three lifecycle dates above. It also scans the fenced YAML examples in the docs listed in its `AGENT_EXAMPLE_DOCS` (the custom-agent-definitions skill) and fails on a skill-only key such as `allowed-tools:` in an agent-shaped fence (#2723).

### `tools` vs `allowed-tools`

| Field | Used In | Supports |
|-------|---------|----------|
| `tools` | Agent `.md` files in `agents/` | Tool names, `Bash(command *)` patterns, `Agent(name)` to restrict spawning when the agent runs as the main thread |
| `allowed-tools` | Skill `SKILL.md` files | Tool names, `Bash(command *)` patterns |

Both support granular Bash permission patterns like `Bash(git status *)`.

To restrict which subagents an agent can spawn (when running as main thread with `claude --agent`):

```yaml
tools: Agent(worker, researcher), Read, Bash
```

This is an allowlist — only `worker` and `researcher` can be spawned. It applies only under `claude --agent`: when the same definition runs as a **subagent**, the names in the parentheses are ignored and `Agent` lets it spawn any type ([sub-agents.md](https://code.claude.com/docs/en/sub-agents)). To allow any subagent without restriction, use `Agent` without parentheses. If `Agent` is omitted, the agent cannot spawn any subagents. Every entry of a multi-entry `Agent(a, b)` list is honored as of 2.1.147; earlier releases kept only the last.

Since 2.1.299 a `tools:` entry for an MCP server covers only the server it names, as MCP allow rules do (`agentic-permissions.md`). A server whose normalized name contains `__` must be listed as `mcp__<whole name>__*`; the shorter prefix `mcp__a` no longer matches a server named `a__b` or `a_`.

#### Pin a deliberate roster with the allowlist, not prose

When you have designed a fixed set of domain agents (frontend, database, security, …) and want the orchestrator to delegate **only** to them, encode that intent as the `Agent(name1, name2, …)` allowlist above — not as a prose instruction like "please only use my agents." Under `claude --agent` the allowlist is harness-enforced and non-negotiable; a prose preference is a wish the model can override the moment it decides an ad-hoc agent fits the task better. This is the difference between an **invariant** (a boundary stated as a rule) and a **heuristic** (a suggestion the model weighs): models adhere to the former far more reliably, so the roster you actually depend on belongs in frontmatter.

| You want… | Express it as | Why |
|-----------|---------------|-----|
| Delegation pinned to a known roster | `tools: Agent(frontend, database, security)` | Harness-enforced; ad-hoc agents outside the set cannot be spawned |
| Roster plus a deterministic fan-out | The allowlist **and** an orchestration skill that spawns one declared agent per domain | Removes roster choice from the model entirely (see `agent-patterns-plugin:parallel-agent-dispatch`) |
| Truly open-ended delegation | `Agent` without parentheses | Intentional — only when no fixed roster exists |

The failure this prevents: an orchestrator that "used to respect my agents" starts inventing its own the moment the roster lives only in prose. If the model is spawning agents you didn't intend, the fix is to move the roster from instruction into the `Agent(...)` allowlist.

### Subagent Nesting Depth (2.1.219+)

Sub-agents can spawn their own sub-agents **up to 3 levels deep by default**, governed by `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH`. Set it to `1` to disable nesting entirely, or higher to allow deeper chains. Design delegation chains against 3, not against the old 5 — a chain built for five levels is refused at four, and the refusal surfaces as a failed spawn partway through a wave rather than as a configuration error.

The ceiling moved twice in quick succession, so a rule or skill citing 5 is reading a superseded changelog:

| Version | Default nesting depth |
|---------|----------------------|
| 2.1.172 | 5 (background subagents) |
| 2.1.181 | 5 (extended to foreground subagents) |
| 2.1.217 | **none** — nesting off by default, `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` introduced to re-enable |
| 2.1.219 | **3** (current, verified against the changelog through 2.1.258) |

> **Why this went stale:** 2.1.217 and 2.1.219 fall inside 2.1.186–2.1.231, a band that no changelog review ever covered. The automated review filed its last issue on 2026-06-21 (#1733, 2.1.138 → 2.1.185) and then ran green for 13 weeks filing nothing, while `.claude-code-version-check.json` was advanced by hand to 2.1.257. `scripts/check-audit-liveness.sh` now watches for the silent-green half of that.

> **Note (2.1.178)**: Under auto mode, subagent spawns are now evaluated by the classifier **before launch** — an `Agent(...)` call that auto mode would not permit is blocked up front rather than after the subagent starts. Pair with the `Agent(model:opus)`-style parameter rules in `.claude/rules/agentic-permissions.md` to constrain which subagents may be spawned.

> **Note (2.1.116+)**: Agent frontmatter `hooks:` and `mcpServers:` are active when the agent runs as a main-thread session via `claude --agent`, not just as subagents.

### Concurrency Cap (2.1.217+)

Distinct from nesting depth above, Claude Code also caps how many subagents may run **concurrently** in one session — default **64**, or **32** with 4 GB of memory or less (2.1.349; 20 before), override with `CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS`. A `Workflow`/parallel fan-out beyond the cap queues rather than fails, but design large fan-outs (`agent-patterns-plugin:parallel-agent-dispatch`) with this ceiling in mind. `--max-budget-usd`, once hit, halts running background subagents and denies further spawns (2.1.217) — a budget-capped session's fan-out can die mid-wave for a reason unrelated to depth or concurrency.

### Subagent Fixes (2.1.340–2.1.353)

- `claude --agent` with `model: opus` (or another family) steps down to an older model when that one is unavailable (2.1.352); it failed before.
- Subagents can write `.md` files whose names start with report, summary, findings or analysis (2.1.347). On older clients, name the file otherwise or return the text.
- A subagent no longer ends early, without a result, after starting a Monitor (2.1.346), and no longer restarts on a late message after being stopped (2.1.347).

## Model Selection for Agents

**Pick the model by task shape, and make the pick explicit.** On bounded work with a skill to follow, Sonnet 5.6 passed every golden-set run Opus 5.6 passed (294 of 294) at half the price, and Haiku 5.5 passed 98% at about 1/35 of it (2026-12, `docs/benchmarks/2026-12-model-tiers/`), so a blanket Opus minimum overpays there. Those cases were too easy to rank Sonnet against Opus, so they do not move the judgement tier. The concern behind the old minimum stays: a subagent's output re-enters the main loop as a tool result, so a weaker model's output needs a check that a wrong answer cannot pass. The tiers encode where that check exists.

| Tier | Model | Fits | Requirement |
|------|-------|------|-------------|
| Judgement | `opus` (default) | Review, debugging, design, multi-file edits, adversarial verification, acting on untrusted text, and any output nothing downstream checks | `effort:` optional (inherits) |
| Hardest | `fable` | Long-horizon, multi-file or adversarial reasoning where Opus falls short. No plan defaults to Fable. Per token it costs 2.5x Opus 5.5, the Opus default before 2.1.354 | `effort:` optional |
| Bounded | `sonnet` | One file or function, a known fix, a rename, a lookup, a format change, a checklist with a pass/fail check. The test: the done check fits in one sentence, and a wrong answer is cheap to catch (a test, a script, a stronger stage) | Explicit `effort:` |
| Mechanical | `haiku` | Verbatim extraction, closed-enum classification, a script runner, whose output a stronger stage or a script checks | See below |

**Escalate, do not retry.** Sonnet or Haiku output that misses its check goes again on `opus`, not on the same model.

**Haiku stays narrower than Sonnet.** The 2026-10 re-evaluation (`docs/audits/haiku-5.5-reevaluation-2026-10-10.md`) measured Haiku 5.5 directly: it read files reliably, but only 46% of its judgement calls held under Opus verification. Its sanctioned uses:

- The `agent-patterns-plugin:cold-read-gate` reader, a *measurement instrument*, not a delegate.
- A **lean read-only agent file** (see [Lean subagents](#lean-subagents-omitclaudemd--a-narrow-tools-list); `scripts/check-agent-model.sh` enforces its shape).
- A **workflow `agent()` stage** that is mechanical and feeds a stronger stage or a script that would notice a bad result, with an explicit `effort` (`scripts/check-workflow-js-model.sh`). Noticing has to cover omission too: a stage whose dropped item never reaches a later stage (an extraction lane, a filter or triage that discards) stays on a stronger model, because nothing downstream can see what it left out.
- `.github/workflows` invocations only per workflow, after a replay passes (`workflow-model-effort.md`).

**Existing agents keep `model: opus`.** Moving one down a tier is a per-agent change backed by a Tier 2 matrix run or a replay against its opus output (`skill-evaluation.md`). Two were measured on Haiku 5.5 in 2026-12 (#3017): `test-runner` passed 36 of 36 runs, so a caller may dispatch it with `Agent(model: 'haiku')`, as `test-quick` does; its frontmatter stays on opus for the callers that also ask for a diagnosis; `search-replace` failed 6 of 30 while reporting success (it dropped a space beside the renamed name) and stays on opus. To cut cost, change the model first: `low` against `medium` effort saved 5% at most on short tasks. Higher levels were not measured.

**`inherit` is not used for plugin agents.** It hides the pick and ties the agent's quality and cost to whatever session calls it. `scripts/check-agent-model.sh` accepts `opus`, `fable`, `sonnet` with an explicit `effort:`, and `haiku` in the lean-reader shape.

**Resolution order (2.1.251+):** per-spawn `Agent(model: …)` > agent frontmatter `model:` > `CLAUDE_CODE_SUBAGENT_MODEL` > the main session model. `CLAUDE_CODE_SUBAGENT_MODEL_FORCE` (2.1.257) overrides all of these, so a frontmatter `model: opus` is a default, not a guarantee, when a user or CI environment sets the force variable; `scripts/check-agent-model.sh` checks the frontmatter only. The model actually used is reported in the `SubagentStart` hook's `subagent_model` field (`.claude/rules/hooks-reference.md`).

**Effort resolution (2.1.316+):** per-spawn `Agent(effort: …)` > agent frontmatter `effort:` > `CLAUDE_CODE_SUBAGENT_EFFORT` > the session's effort. Before 2.1.316 a subagent that no layer named an effort for inherited the session's. Since 2.1.317 the last layer depends on the model: a subagent or teammate on a **different model** from the main conversation uses that model's saved effort level or its default, not the session's effort. `CLAUDE_CODE_EFFORT_LEVEL` overrides the per-spawn and frontmatter values (see [Lean subagents](#lean-subagents-omitclaudemd--a-narrow-tools-list)). Opus 5.6 and Sonnet 5.6 start at `medium` effort, and a level saved for a 5.5 model does not carry over (2.1.354). Sonnet 5.6 errors if `CLAUDE_CODE_EXTRA_BODY` sets thinking to `disabled` or `between_tools`; drop the setting, or pin Sonnet 5.5, which accepts `between_tools` (2.1.354).

When "Switch models when a message is flagged" is set to "Ask each time", a subagent stops instead of switching models (2.1.318). After safeguards stop a subagent, Claude is told to retry with a narrower prompt or tell the user, not to do the work itself (2.1.319), so a dispatching skill should expect that retry rather than an inline fallback.

Subagents with their own model are no longer moved to the plan-mode model under `opusplan`/`haiku`, and a subagent on a different model summarizes reads and MCP results with its own model (2.1.325). A subagent cut off at the output-token limit is asked for the whole answer again, more briefly (2.1.325). `CLAUDE_CODE_DISABLE_AGENT_PROGRESS_SUMMARIES=1` turns off subagent progress summaries (available since 2.1.318, documented in 2.1.323). The `subagentStatusLine` setting was removed in 2.1.323: subagent rows always use the default look, and a settings file that still holds the key loads as before. OTel `agent.name` reports `custom` for a user-defined subagent launched by an official plugin's skill (2.1.323).

Model carry-over (2.1.327–2.1.330): a subagent launched without a model stays on its starting model when resumed, including after `/model`, and the first subagent on a model waits up to 1.5 s (10 s in `-p`) for that model's settings (2.1.327). A finished subagent no longer resumes on a messaging sibling's model or effort, and in-process teammates on a different model use their own context limit and model (2.1.327). A subagent resumed by a sibling's message follows the session's permission settings, so it may ask, or be refused where nobody can answer (2.1.327). A subagent's model fallback carries over: agents with no model, and the forks it starts, run on the fallback, and the agents they start use its Bedrock region; its own subagents and forks no longer run on the plan-mode model under `opusplan`/`haiku` (2.1.330). The Agent tool's `effort` parameter is honoured for named teammates in agent teams (2.1.329). A permission rule on a subagent's model, such as `Agent(model:*)`, no longer blocks Claude's follow-up message to a subagent started with no model named, and Claude is told when Agent-tool permission rules drop its queued message to a subagent that has already ended (2.1.331). A Bedrock subagent with no profile for its model in the parent's region uses the model's own profile, which can be outside that region (2.1.332). `--model default` and a Default pick step down to an older model instead of erroring (2.1.332). A subagent whose `disallowedTools` lists `Artifact` is no longer offered artifact tools (2.1.326).

Since 2.1.339 Claude is less likely to pick a costlier model than the session's for a subagent unless asked. An agent that needs a stronger model than a cheap session must therefore say so in its `model:` frontmatter, or the dispatching skill must name it. A Haiku, Sonnet or Opus subagent model set in project settings applies in Desktop's Code tab too (2.1.334), and an in-process teammate with its own effort compacts at that effort, not the lead's (2.1.337).

On an org account that restricts model choice, an agent's `model: opus` frontmatter steps down to the newest org-allowed model in the Opus family rather than falling back to the parent session's model (2.1.222); a hard-restricted request instead warns and runs the parent's model (2.1.223).

> **Note (fast mode)**: Fast mode is available only on Opus 5.5 and Opus 5, and on Opus 5.6 on Google Cloud's Agent Platform and Claude Models on Google Cloud (2.1.354); Fable 5.1 has no fast mode. Opus 4.8 fast mode was removed on 2026-11-30. New fast-mode sessions in the terminal and VS Code stay on Opus 5.5 where Opus 5.6 can't run fast (2.1.354). The legacy fast-mode override env var has been a no-op since 2.1.160 — delete it from agent launch scripts.

> **Mentions and listing (2.1.334–2.1.339)**: `@agent-name` works when a period follows (2.1.339) and for agents whose name contains `agent-` (2.1.334). `claude plugin details` lists agents that `plugin.json` names by file (2.1.334).

## Context Isolation

Every named agent is context-isolated by default: it starts in a fresh context window with its own system prompt, the brief the parent writes, the CLAUDE.md hierarchy, a git status snapshot, and any preloaded `skills:` ([sub-agents.md § What loads at startup](https://code.claude.com/docs/en/sub-agents#what-loads-at-startup)). A named agent does not see the parent's conversation history, and no agent frontmatter field changes that. Its tool calls stay out of the parent's context, and only its final result comes back.

### Lean subagents: `omitClaudeMd` + a narrow `tools:` list

A default subagent here starts at ~124k tokens before reading anything, and most of that is context it never uses. Two frontmatter fields remove it. Each row below is a measured first request from Haiku 5.5 probe subagents in this repo (2026-10-10). Both fields work on plugin-shipped agents and through a workflow's `opts.agentType`:

| Agent shape | First request | What it dropped |
|---|---|---|
| Default (CLAUDE.md + every inherited tool) | ~124,000 | — |
| `tools: Read` only | ~75,300 | ~49k of tool schemas: the skill listing (~33k, carried by the `Skill` tool), MCP (~6k), the other built-ins |
| `omitClaudeMd: true` | ~51,800 | ~72k of CLAUDE.md + unscoped rules (`~/.claude`, `~/repos`, `laurigates`, this repo) |
| Built-in `Explore` (skips CLAUDE.md by design) | ~50,200 | CLAUDE.md, git status, write tools |
| `omitClaudeMd: true` + `tools: Read` | **~3,000** | Both |

The size matters most on Haiku 5.5. It bills $0.10/$0.50 per Mtok up to 100k prompt tokens and $0.50/$2.50 above, and a default subagent is past that step on its first request. It also matters on Opus, as context room and cost.

**Use a lean agent when the brief carries the whole job**: a rubric, a file list, an output schema, and a stronger stage or a script that checks the result. Read-and-classify fan-outs, verbatim extraction and closed-enum routing are the fits. The docs say it directly: the main loop still holds the full CLAUDE.md when it reads the result, so restate in the brief only the rule the subagent itself needs.

**Keep the full context for agents that edit, commit, push, open PRs, or act on untrusted text.** The always-loaded rules carry the hazards those jobs hit: explicit-path `git add`, conventional-commit titles, worktree and coworker handling, ignoring hidden instructions in comments. PreToolUse hooks still fire in a lean agent, so the deterministic guards stay. The judgement-level rules go.

`omitClaudeMd` needs Claude Code 2.1.271+ and still loads managed policy files. A missing `tools:` field inherits every tool, skill listing and MCP included. The narrow list does as much work as `omitClaudeMd`.

The shipped instance is `agents-plugin:lean-reader`: Haiku 5.5, `effort: low`, tools limited to Read/Grep/Glob. Point a workflow stage at it with `opts.agentType: 'agents-plugin:lean-reader'`; `testing-plugin:test-analyze`'s `parse` stage is the first user. A stage that needs a shell, like `evaluate-plugin-batch`'s `inventory`, cannot use it. `check-agent-model.sh` keeps lean haiku agents read-only: it also rejects `mcpServers:`, `skills:`, `hooks:` and a second `tools:` key. `check-subagent-types.sh` resolves each quoted `agentType:` literal in a bundled workflow, so renaming the agent fails CI.

Effort on a lean agent: the Agent tool's per-call `effort` overrides the agent file's `effort:` (Claude Code v2.1.292+), and `CLAUDE_CODE_EFFORT_LEVEL` overrides both ([sub-agents docs](https://code.claude.com/docs/en/sub-agents.md), "Choose an effort level"). The docs give no such order for a workflow `agent()`'s `opts.effort`, so a stage that asks for more effort than the file sets may run at the file's level.

### `context: fork` is a skill field, not an agent field

Three mechanisms share the word "fork", and only the last one hands a subagent the parent's conversation:

| Mechanism | Where it is set | What the subagent sees |
|-----------|-----------------|------------------------|
| `context: fork` in **skill** frontmatter | a `SKILL.md` | Only the skill body, run in a new subagent of the `agent:` type — it does not see the conversation history ([skills.md § Run skills in a subagent](https://code.claude.com/docs/en/skills#run-skills-in-a-subagent)). Isolation, despite the name. See `.claude/rules/skill-fork-context.md` |
| `context:` in **agent** frontmatter | an `agents/*.md` | Nothing changes. It is absent from the subagent frontmatter table, and Claude Code ignores unrecognized fields without an error. Measured inert in #2646: agents with and without it returned bit-identical `subagent_tokens` (2549), both blind to the parent turn |
| The runtime `fork` subagent type | the `Agent` call, `subagent_type: "fork"` | The parent's whole conversation, system prompt, tools, and model ([sub-agents.md § Fork the current conversation](https://code.claude.com/docs/en/sub-agents#fork-the-current-conversation)) |

A research agent that should keep verbose output out of the main window needs no field: a named agent already does. For work that needs the conversation so far, dispatch a fork instead of a named agent. A fork runs under its parent's permission mode (plan, `dontAsk`) and cannot exit plan mode (2.1.285). Fork availability per surface (on by default in `-p`, the SDK, desktop and VS Code since 2.1.302; `CLAUDE_CODE_FORK_SUBAGENT=0` turns it off; `claude mcp serve` never offers it) lives in [`agent-runtime.md`](agent-runtime.md) § Runtime fork vs named agent.

> **Runtime behaviour lives in [`agent-runtime.md`](agent-runtime.md):** runtime fork vs named agent, the subagent context budget, worktree isolation and `worktree.baseRef` (gitignored inputs such as `.env` reach a worktree only via `.worktreeinclude` — see `/configure:worktreeinclude`), background execution, dynamic-workflow caveats, `worktree.bgIsolation`, MCP policy for frontmatter servers, and the `claude agents` CLI.

## Preloading Skills into Agents

Use the `skills` field to inject full skill content into an agent's context at startup. Unlike the main session where skill descriptions are loaded and full content loads on invocation, preloaded skills are fully injected immediately.

```yaml
---
name: api-developer
description: Implement API endpoints following team conventions
skills:
  - api-conventions
  - error-handling-patterns
---
Implement API endpoints. Follow the conventions and patterns from the preloaded skills.
```

Agents do **not** inherit skills from the parent session — they must be listed explicitly.
> **Note (2.1.133+)**: Subagents can discover project, user, and plugin skills via the `Skill` tool. Skills listed in `skills:` frontmatter are preloaded; the `Skill` tool discovers others on demand. Since 2.1.295 at most 32 listed skills are preloaded, each once; a subagent with the `Skill` tool can still invoke the rest.

## Persistent Agent Memory

> **This repo deliberately does not use agent `memory:` (and keeps Claude's auto
> memory disabled).** Durable knowledge lives in **curated rules and skills** —
> version-controlled, reviewable, and deliberately steerable — not in an opaque
> per-agent `MEMORY.md` that accretes without a gate. This is `docs/PRINCIPLES.md`
> §5 ("Codify the fix; don't promise to remember"): the substrate remembers so
> the agent doesn't have to. The section below documents the Claude Code feature
> for completeness; treat it as reference, not a recommendation. No agent in this
> repo sets `memory:`, and no `MEMORY.md` is tracked.

When `memory` is set (scope `user` → `~/.claude/agent-memory/<name>/`, `project` → `.claude/agent-memory/<name>/`, `local` → `.claude/agent-memory-local/<name>/`, not committed), Read/Write/Edit are auto-enabled for that directory and the first 200 lines of its `MEMORY.md` are injected into the agent's system prompt.

## Agent Memory (Session Hierarchy)

Agents participate in Claude Code's memory hierarchy (CLAUDE.md files, rules, auto memory).

**For agents:**
- Agents inherit the full memory hierarchy of their parent session in principle, but **in practice user-level rules under `~/.claude/rules/*.md` do not reliably hold across agent threads** (issue #1109 measured 200+ weekly hook-block reminders even though the rules existed at the user scope).
- A named (non-fork) agent loads the parent's CLAUDE.md hierarchy but not its conversation or its auto memory; `omitClaudeMd: true` drops the CLAUDE.md files, and the `memory:` field gives the agent persistent memory of its own ([sub-agents.md § What loads at startup](https://code.claude.com/docs/en/sub-agents#what-loads-at-startup))
- Auto memory in `~/.claude/projects/<project>/memory/` persists across all sessions

### Bake Tool-Selection Rules into Agent Bodies

For rules an agent **must not forget** between threads — the friction-mining ones, like "use Glob, not find" — embed them directly in the agent's body so they live in the system prompt rather than depending on inherited memory. Every plugin agent in this repo carries a `## Tool Selection` section that lists the bash idioms the harness blocks and the dedicated tool to use instead. New plugin agents must include the same section; `scripts/check-agent-tool-selection.sh` enforces it.

## Agent Teams (Multi-Agent Collaboration)

Team mechanics — the implicit team (2.1.178), `SendMessage` / `ListAgents` and cross-session messaging, team roles, and when to choose teams over subagents — live in the `agent-patterns-plugin:agent-teams` skill. Before 2.1.288, a plugin-defined agent spawned by name into a team ran with the default prompt, tools, `disallowedTools` and effort instead of its own. `SendMessage` finds a subagent by name again after a CLI restart and resume (2.1.299); a name given before the last compaction still needs the agent ID. Fixed too: background subagents in auto mode sent their final report twice (2.1.299), and messaged subagents vanished from `/tasks` after finishing (2.1.300). Security fix (2.1.309): split-pane teammates inherit the tool deny rules and `--tools` rules from the leader's command line; before, they did not, so a leader's command-line deny did not bind them. Split-pane teammates check that requests come from their team lead: a teammate that outlives its lead has its asks refused, and plan approvals must be re-sent after `/clear` or `/resume` (2.1.323). tmux/iTerm2 teammates start in the session's folder (2.1.325). Foreground/background defaults per surface: `agent-runtime.md` § Background Execution. What stays here is the per-agent body convention:

### Team Configuration

Each agent's `## Team Configuration` section should document its optimal team role:

```markdown
## Team Configuration

**Recommended role**: Teammate (preferred) or Subagent

| Mode | When to Use |
|------|-------------|
| Teammate | Multi-aspect tasks: spawn parallel specialists |
| Subagent | Single focused task producing one result |
```

## Tool Restrictions

### `disallowedTools` Field

Explicitly block specific tools while allowing everything else:

```yaml
---
name: read-only-explorer
description: Explore codebase without modifications
model: opus
tools: Bash, Read, Grep, Glob
disallowedTools: Write, Edit, NotebookEdit
---
```

### Restriction Patterns

| Pattern | Configuration | Use Case |
|---------|---------------|----------|
| Read-only research | `tools: Read, Grep, Glob, WebSearch` | Analysis without side effects |
| Safe code executor | `tools: Bash, Read` + `disallowedTools: Write, Edit` | Run but not modify |
| Documentation writer | `tools: Read, Write, Edit, Grep, Glob` + `disallowedTools: Bash` | Write docs safely |
| Full-power developer | `tools: Bash, Read, Write, Edit, Grep, Glob` | Complete implementation |

## Agent Directory Layout

```
my-plugin/
├── .claude-plugin/
│   └── plugin.json
├── agents/
│   ├── specialist-agent.md    # Custom agent definition
│   └── another-agent.md
├── skills/
│   └── ...
└── README.md
```

Plugin agents are auto-discovered by Claude Code from the `agents/` directory.

User-level custom agents can be placed in `~/.claude/agents/`.

### Scope Priority

When multiple agents share the same name, higher-priority location wins:

| Location | Scope | Priority |
|----------|-------|----------|
| `--agents` CLI flag (JSON) | Current session only | 1 (highest) |
| `.claude/agents/` | Current project | 2 |
| `~/.claude/agents/` | All projects | 3 |
| Plugin `agents/` directory | Where plugin is enabled | 4 (lowest) |

> **Note (2.1.178)**: With **nested** `.claude/` directories, the agent (and workflow / output-style) **closest to the working directory wins** on a name collision. A repo-root `.claude/agents/reviewer.md` is shadowed by a `subdir/.claude/agents/reviewer.md` when working inside `subdir/`. Project-scope workflow saves now target the closest existing `.claude/workflows/`.

Within one scope, the choice between two user or project agent files that declare the same `name` is deterministic since 2.1.330; before, it depended on file-search order.

CLI-defined agents use `--agents` flag with JSON (same frontmatter fields, use `prompt` for body). With `-p` it also takes a JSON file path (2.1.281):
```bash
claude --agents '{"my-agent": {"description": "...", "prompt": "...", "tools": ["Read"]}}'
```

## Checklist for New Agents

- [ ] Agent name is kebab-case
- [ ] `description` matches real user intents (not just tool jargon)
- [ ] `model:` picked by task shape from the Model Selection for Agents table (`opus`, `fable`, `sonnet` with an explicit `effort:`, or `haiku` in its sanctioned shapes), never `inherit`
- [ ] `tools` uses principle of least privilege
- [ ] Granular `Bash(command *)` patterns used instead of bare `Bash`
- [ ] Frontmatter uses only documented subagent fields — no skill fields such as `context:` or `allowed-tools:` (`scripts/check-agent-frontmatter-keys.sh`)
- [ ] `isolation: worktree` added if agent needs filesystem-level git isolation
- [ ] `permissionMode` set if non-default permission behavior is needed
- [ ] `maxTurns` set if agent should be bounded
- [ ] `## Turn Budget` section if `maxTurns` is set: names `maxTurns: <N>`, stops investigating at about 80%, delivers the report in the agent's own output format (`scripts/check-agent-turn-budget.sh`)
- [ ] `memory` scope set if agent needs cross-session persistence
- [ ] `skills` list populated if agent needs specific domain knowledge preloaded
- [ ] `## Team Configuration` section documents teammate vs subagent recommendation
- [ ] `## Scope` section defines input/output/step count
- [ ] Date fields set (`created`, `modified`, `reviewed`)
- [ ] Agent added to plugin `README.md` agents table
- [ ] If relevant, `color` field set for UI display

---

## Claude Agent SDK (Python)

For Python apps built on `claude-agent-sdk` — `query()` vs `ClaudeSDKClient`, the two-phase interaction pattern that replaces `AskUserQuestion` in subprocess mode, and running the agent in a worktree without losing uncommitted work — see the `agent-patterns-plugin:agent-cli-worktree-safety` skill.

## Related Rules

- `.claude/rules/agentic-permissions.md` — Granular tool permission patterns
- `.claude/rules/skill-development.md` — Skill creation (use when agent is not needed)
- `.claude/rules/agentic-optimization.md` — CLI output optimization for agent consumption
- `.claude/rules/agent-runtime.md` — runtime behaviour of dispatched agents: fork vs briefed agent, worktree isolation, background execution, dynamic-workflow caveats, `claude agents` CLI
- `.claude/rules/agent-coworker-detection.md` — Detecting in-flight coworker changes before destructive git ops
