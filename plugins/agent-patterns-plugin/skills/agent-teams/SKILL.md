---
name: agent-teams
description: Configure Claude Code agent teams (implicit team, SendMessage, TaskUpdate). Use when running parallel agents, coordinating with messaging, or setting up a lead/teammate architecture.
user-invocable: false
allowed-tools: Read, Glob, Grep, Agent, SendMessage, ListAgents, TaskCreate, TaskGet, TaskList, TaskUpdate, TaskStop
model: opus
created: 2026-03-03
modified: 2026-12-23
compatibility: claude-code
reviewed: 2026-12-23
---

# Agent Teams

> **Experimental**: Agent teams require `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1` and may change between Claude Code versions.

> **BREAKING (Claude Code 2.1.178)**: The explicit `TeamCreate` / `TeamDelete` tools were **removed**. Every session now has **one implicit team** when `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1` is set — there is nothing to create or tear down. The `team_name` parameter is still **accepted but ignored** on the tools that took it (e.g. `Agent`), so older invocations don't error; omit it in new code. Coordination is otherwise unchanged: spawn teammates with a named `Agent` call, coordinate with `SendMessage`, and track work with `TaskCreate`/`TaskList`/`TaskUpdate`.

> **What makes a teammate.** With teams on, an `Agent` call that carries a `name` launches a teammate, unless the call is a fork or passes `isolation` itself; those run as ordinary subagents. Teammates need an interactive session: under `claude -p` and the Agent SDK a named call is an ordinary subagent. A teammate works in the lead's working directory and cannot spawn teammates of its own.

> **Task tools are opt-in on current models (Claude Code 2.1.233+).** `TaskCreate` / `TaskGet` / `TaskUpdate` / `TaskList` / `TodoWrite` are not exposed on Opus 4.8, Sonnet 5, Fable 5 / 5.1, Mythos 5 or newer unless the session opted in — see `.claude/rules/agentic-permissions.md` § "Standard Permission Sets" → "Task-tool availability" for the three opt-ins and the full semantics. On a session without one, a lead cannot create or assign shared tasks: set the variable, or coordinate via `SendMessage` alone and carry the task list in the lead's own message to each teammate. Check `TaskList` is callable before spawning teammates.

For the worked setup examples, communication snippets, shutdown procedures, the
worktree path-resolution recovery routine, and common dispatch patterns, see
[REFERENCE.md](REFERENCE.md).

## When to Use This Skill

| Use agent teams when... | Use subagents instead when... |
|------------------------|------------------------------|
| Multiple agents need to work in parallel | Tasks are sequential and interdependent |
| Ongoing communication between agents is needed | One focused task produces one result |
| Background tasks need progress reporting | Agent output feeds directly into next step |
| Complex workflows benefit from task coordination | Simple, bounded, isolated execution |
| Changes to the same codebase with a separate set of files per agent | Agents need their own worktree (`isolation: "worktree"`) |

## Sub-Agent Caveat: Spawn Teams from the Main Thread

Only the lead can spawn teammates. A **sub-agent** can start its own sub-agents,
but `Agent` is missing from its tool surface when its definition's `tools` list
omits it, or at the nesting limit (three levels below the main conversation by
default, `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH`). A
sub-agent designed to orchestrate its own team can silently degrade to sequential
single-thread execution — same content, ~5× longer wall-clock — without surfacing
the failure until its post-completion summary.

| Situation | Recommended pattern |
|-----------|---------------------|
| Fan-out from the main conversation | Spawn parallel `Agent` calls directly — full tool surface available |
| Sub-agent orchestrating its own team | Avoid by design: split the work so the main thread does the fan-out |
| Sub-agent must orchestrate a team | Detect tool availability up front; report sequential fallback as a first-class outcome |

**Detection contract** to brief into a coordinating sub-agent: confirm the
`Agent` tool is callable; if not, do **not** silently fall back — report
"Parallel fan-out unavailable in this sandbox; executed sequentially." as the
first line of the summary, then continue sequentially with the same input
contract. Plan top-level orchestration in the main conversation when you can.

## Native Team Tools

The implicit team (2.1.178) needs no create/delete step — these tools operate on
the one team the session already has:

| Tool | Purpose |
|------|---------|
| `Agent` | Spawn a teammate (give it a `name`; `team_name` is accepted but ignored) |
| `SendMessage` | Message one agent; send shutdown requests and plan approvals |
| `TaskCreate` / `TaskList` / `TaskUpdate` | Create, discover, and assign/advance shared tasks |
| `Read` | Get a background agent's output from the file path its spawn result names (`TaskOutput` was removed in 2.1.277) |
| `TaskStop` | Stop a running background agent or teammate (`task_id` takes its name) |
| `ListAgents` | Discover teammates and other sessions reachable via `SendMessage` |

The setup sequence — `TaskCreate` → spawn teammates via the `Agent` tool (with a
`name`) → `TaskUpdate` to assign → receive results automatically — is shown with
full code in [REFERENCE.md → Team setup workflow](REFERENCE.md#team-setup-workflow).
Teammate messages are delivered to the lead's inbox between turns; no polling needed.

## Task Management

| State | Meaning |
|-------|---------|
| `pending` | Not yet started |
| `in_progress` | Assigned and active (one at a time per teammate) |
| `completed` | Finished successfully |

There is no `blocked` status: a task that waits on another stays `pending` and
`TaskList` shows its `blockedBy` IDs. Set the dependency with
`TaskUpdate({ taskId, addBlockedBy: [...] })`; `TaskCreate` has no field for it.

Teammates claim tasks in **ID order** (lowest first) via `TaskList` +
`TaskUpdate`, and skip blocked tasks until their blocker completes.

## Communication (SendMessage)

Every call takes `to` (one agent's **name**) and `message`. `message` is plain
text, or one of these objects:

| `message` | Use When |
|------|----------|
| a string | Direct message; add a short `summary` |
| `{type: "shutdown_request"}` / `{type: "shutdown_response"}` | Graceful teammate exit handshake |
| `{type: "plan_approval_response"}` | Approve or reject a teammate's plan |

There is no broadcast: to reach everyone, send one message per teammate.

Message and discovery (address by spawn-time `name`; enumerate with
`ListAgents`) examples are in
[REFERENCE.md → Communication](REFERENCE.md#communication-sendmessage).

### Key Teammate Rules

- Mark exactly ONE task `in_progress` at a time.
- Use `TaskUpdate` (not `SendMessage`) to report task completion.
- Idle after every turn is normal — idle ≠ unavailable; a message wakes a teammate.
- Anything the lead or a peer must see mid-run goes through `SendMessage`. Plain text reaches the lead only as the final answer in the idle notification, and never reaches peers.
- Put the teammate's **name** in `to`; use the agentId only for an unnamed agent.

## Lead Preflight Checklist

Before drafting the PRP and launching agents, run the 30-second sweep in [references/lead-preflight.md](references/lead-preflight.md): next ADR/PRD/PRP number, filename conflicts, hardware pin budget.

## Out-of-Scope Discovery Protocol

Include the out-of-scope discovery protocol in every agent's prompt when that
agent has an exclusive write scope — it prevents the "investigate out of scope →
exhaust budget → truncated summary" failure mode. Copy the verbatim block from
[REFERENCE.md → Out-of-scope discovery protocol](REFERENCE.md#out-of-scope-discovery-protocol):
the agent **stops immediately** on an out-of-scope dependency, lists it under an
`Out-of-scope dependencies` summary section, and exits for the lead to triage.

## Worktree Isolation Hazard

An `Agent` call with `isolation: "worktree"` is a subagent, not a teammate, but
teams often mix both. Claude Code now blocks a worktree-isolated agent's
`Edit`/`Write` into the main checkout, and Bash commands that visibly redirect git
there. A script, `cp` or a shell redirect can still write to the **parent repo**
([#1091](https://github.com/laurigates/claude-plugins/issues/1091) records the
original leak), landing changes on the wrong branch with no signal. Harden every
worktree-isolated prompt with the absolute-path preamble, run the lead
post-flight check (`git log origin/main..HEAD` + `git status --porcelain` from
the parent), and use the cherry-pick + rebase recovery — all in
[REFERENCE.md → Worktree path resolution](REFERENCE.md#worktree-isolated-editwrite-path-resolution-1091).
See also `.claude/rules/agent-coworker-detection.md`.

## Resuming Worktree-Isolated Agents

`SendMessage`-resume of a completed worktree-isolated agent (`Agent` with `isolation: "worktree"`) re-enters its worktree only if the worktree was kept, which happens when the agent left changes in it. A worktree with no changes is removed when the agent completes, and the resumed run then executes in the orchestrator's main checkout and **loses worktree isolation**. Check `git worktree list` before resuming a file-mutating agent; re-dispatch a fresh `isolation: "worktree"` agent when its worktree is gone. See `parallel-agent-dispatch` → "Resuming agents: SendMessage re-enters only a kept worktree" (issues [#1546](https://github.com/laurigates/claude-plugins/issues/1546), #2330).

## Sandbox Considerations

In web sessions (`CLAUDE_CODE_REMOTE=true`) the lead does every push/PR: see [references/web-sandbox.md](references/web-sandbox.md).

## Quick Reference

### Workflow Checklist

- [ ] `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1` set (the implicit team exists; no create step)
- [ ] Task tools opted in when the lead runs on Opus 4.8+/Sonnet 5/Fable 5.x/Mythos 5 (`.claude/rules/agentic-permissions.md` § "Task-tool availability"); verify `TaskList` is callable before the first `TaskCreate`
- [ ] `TaskCreate` for each work unit
- [ ] Spawn teammates via the `Agent` tool with a `name` (no `team_name` needed)
- [ ] `TaskUpdate` to assign tasks (or let teammates self-assign)
- [ ] Receive messages automatically; respond via `SendMessage`
- [ ] `SendMessage shutdown_request` to each teammate when done (no `TeamDelete`)

### Key Paths and Common Mistakes

On-disk team/task state and the common setup mistakes: [references/troubleshooting.md](references/troubleshooting.md).

## Related Skills and Rules

- `parallel-agent-dispatch` — worktree preflight, scope budgets, and the Return Contract every teammate must emit on exit. Team dispatches are a superset of plain parallel fan-out; follow both.
- `.claude/rules/agent-development.md` — agent file structure, model selection
- `.claude/rules/agent-runtime.md` — worktree isolation, background execution
- `.claude/rules/agentic-permissions.md` — granular tool permission patterns
- `.claude/rules/sandbox-guidance.md` — web sandbox constraints and push delegation
