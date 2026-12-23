# Agent Teams — Reference

Supporting material for [`agent-teams`](SKILL.md). Loaded on demand. The
operational workflow and decision tables live in `SKILL.md`; this file carries
the worked setup examples, communication snippets, shutdown procedures, the
worktree path-resolution recovery routine, and common dispatch patterns.

> **BREAKING (Claude Code 2.1.178)**: `TeamCreate` / `TeamDelete` were removed.
> Every session has **one implicit team** when `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1`
> is set — there is no team to create, name, or delete. `team_name` is accepted
> but ignored on the tools that took it; omit it. The examples below use the
> implicit team.

## Team architecture

```
Lead Agent (orchestrator)        [implicit team — CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1]
    ├── Agent tool — a call with a `name` (and no `isolation`) spawns a teammate
    ├── SendMessage — communicates with teammates
    ├── TaskCreate/TaskUpdate — creates and assigns shared tasks
    └── Teammates (run in parallel)
            ├── TaskList/TaskUpdate — claim and complete tasks
            └── SendMessage — report back to lead (by `name`)
```

## Team setup workflow

> **Task tools are opt-in on current models (Claude Code 2.1.233+).** See
> `.claude/rules/agentic-permissions.md` § "Standard Permission Sets" →
> "Task-tool availability" for the three opt-ins. Without one, on Opus 4.8 /
> Sonnet 5 / Fable 5.x / Mythos 5 or newer, skip steps 1 and 3 below and hand
> each teammate its work item in the spawn prompt (step 2).

### 1. Create initial tasks

The team is implicit — start by creating work, not a team:

```
TaskCreate({
  subject: "Implement security review",
  description: "Audit auth module for vulnerabilities"
})
```

A new task starts as `pending`; the result gives its ID.

### 2. Spawn teammates

```
Agent tool with:
  subagent_type: "agents-plugin:security-audit"
  name: "security-reviewer"
  prompt: "Work on the security review task in the shared task list..."
```

(`team_name` is accepted but ignored — there is one implicit team. Omit it.)

### 3. Assign tasks

```
TaskUpdate({
  taskId: "1",
  owner: "security-reviewer"
})
```

### 4. Receive results

Messages arrive in the lead's inbox between turns. When a teammate finishes and
goes idle, the lead also gets a notification with the teammate's final answer. No
polling needed.

## TaskList usage

Teammates check `TaskList` after completing each task to find available work,
claiming tasks in **ID order** (lowest first — earlier tasks set up context):

```
TaskList()
TaskUpdate({ taskId: "N", owner: "my-name", status: "in_progress" })
```

## Communication (SendMessage)

### Direct message

```
SendMessage({
  to: "security-reviewer",  // Use NAME, not agent ID
  summary: "Adding payment module to scope",
  message: "Please also check the payment module"
})
```

`to` and `message` are required. The tool has no `type`, `recipient` or `content`
parameter; a call that uses them is rejected.

### Reaching the whole team

There is no broadcast. Send the same message once per teammate, in one batch of
parallel calls, and only for a genuine team-wide blocker.

### Discovering team members

The reliable handle is the `name` you assign each teammate at spawn — use it
directly as `to`. Membership state lives in
`~/.claude/teams/session-<id>/config.json` while the session runs (members carry
name, agentId, agentType) if you need to enumerate peers, but you should rarely need to read it: spawn with a known
`name` and address by that `name`.

`ListAgents` discovers the sessions and teammates reachable via `SendMessage`:
it reports the session's own name and lists live teammates (2.1.239), and marks
disconnected Remote Control sessions `offline` and cloud sessions `cloud`
(2.1.229).

`ListAgents` is present only where cross-session messaging is available, and not
for background subagents. Without it, keep the names you assigned.

### Authority, reach, and inheritance

- **Relayed messages carry no user authority (2.1.166).** A message relayed via
  `SendMessage` is not a user instruction, and auto mode blocks acting on it as
  one. A teammate cannot use a relayed message to escalate privileges or
  auto-approve actions that the receiving session's own permission mode would
  otherwise gate.
- **Cross-session reach (2.1.224+).** `SendMessage` also reaches **other Claude
  Code sessions on your machines** (not just in-team teammates), discovered via
  `ListAgents` and gated by the `crossSessionInbound` / `dialogExpiry` settings.
  Windows support landed in 2.1.239 (previously macOS/Linux only). `@`-mention a
  session by its unique per-machine name (2.1.232); `notify_when_idle` asks a
  session for a one-shot idle notice (2.1.236). This is the native counterpart of
  the session-marker signal in `.claude/rules/agent-coworker-detection.md`.
- **Permission mode is inherited (2.1.98).** Teammates start in the lead's
  permission mode, including `--dangerously-skip-permissions`; a lead in
  `dontAsk` gets teammates in Manual mode. The mode cannot be set per teammate at
  spawn, and their permission prompts appear in the lead session.
- **Model is inherited (2.1.234).** The "Default teammate model" `/config`
  setting was removed. The first of these that is set wins: the model named in the
  spawn, the agent definition's `model`, `CLAUDE_CODE_SUBAGENT_MODEL`, the lead's
  model.

## Shutdown procedures

### Graceful shutdown (lead → teammate)

```
SendMessage({
  to: "security-reviewer",
  message: { type: "shutdown_request", reason: "All tasks complete, wrapping up" }
})
```

### Teammate approves shutdown

```
SendMessage({
  to: "<lead's name from the request>",
  message: {
    type: "shutdown_response",
    request_id: "<id from shutdown_request JSON>",
    approve: true
  }
})
```

### Cleanup (lead)

There is no team to delete (2.1.178 removed `TeamDelete`). Cleanup **is** the
shutdown handshake: once every teammate has approved its `shutdown_request`, the
team is wound down. Confirm no teammate is still active before ending the
session; use `TaskStop` to halt a background teammate that is not responding to a
shutdown request.

## Out-of-scope discovery protocol

Include this verbatim in every agent's prompt when that agent has an exclusive
write scope:

```markdown
### Out-of-scope discovery protocol

If you discover that a file outside your declared write scope needs to change
for your deliverables to work:

1. **STOP immediately.** Do not read, investigate, or edit the out-of-scope file.
2. In your final summary, include a section titled `Out-of-scope dependencies` that lists:
   - The file(s) that need changes
   - What changes are needed (one line each)
   - Which of your deliverables is blocked without those changes
3. Exit. The lead will triage and either expand your scope, reassign to another agent,
   or handle it directly.
```

This prevents the "investigate out of scope → exhaust budget → truncated
summary" failure mode. The lead addresses the dependency before the next phase
or assigns a follow-up issue.

## Worktree-isolated Edit/Write path resolution (#1091)

> **Known failure mode (worktree isolation):** agents launched with
> `isolation: "worktree"` had `Edit`/`Write` calls silently resolve relative paths
> against the **parent repo** rather than the agent's worktree, so commits landed
> on a sibling agent's branch or in the parent repo's working tree.
>
> Tracking: laurigates/claude-plugins#1091

Claude Code now
[blocks](https://code.claude.com/docs/en/worktrees.md) an isolated agent's
`Edit`, `Write` and `NotebookEdit` on a path in the main checkout, a command whose
working directory is there, and a git redirect it can read from the command text
(`git -C`, `--git-dir`, `GIT_DIR`, `cd` then git). A script, `cp` or a shell
redirect can still write there. Keep the
[preamble](#recommended-agent-prompt-preamble) in every worktree-isolated agent
prompt and run the [post-flight check](#lead-post-flight-check) before merging.

### Recommended agent-prompt preamble

Paste verbatim at the **top** of any worktree-isolated agent's prompt — before
any other instructions:

```
**First action MUST be:**

  pwd
  git rev-parse --show-toplevel
  ls -la

**All file edits must use absolute paths rooted at your worktree.**
**If an edit or command is blocked for, or appears to target, anything outside
your worktree, stop and report — do not retry it another way.**
```

Absolute paths leave nothing to resolve; the "stop and report" clause prevents the
recovery-by-retry loop that compounds the damage.

### Lead post-flight check

After agents return, run from the **parent repo** before merging:

```bash
git log --oneline origin/main..HEAD   # only commits you made on this branch
git status --porcelain                # no straggler edits in parent worktree
```

A commit or a changed file that the lead did not make leaked from an agent.

### Recovery pattern

1. **Cherry-pick** the commit onto the intended branch: `git cherry-pick <stray-sha>`.
2. **Rewrite the wrong branch** to drop the duplicate:
   `git rebase --onto <stray-sha>^ <stray-sha> <wrong-branch>` removes that one
   commit and keeps the commits made after it.
3. **Verify** with `git log --oneline <wrong-branch> ^<intended-branch>` that
   only the wrong-branch's own commits remain.

For the broader concurrency context, see `.claude/rules/agent-coworker-detection.md`.

## Common patterns

### Parallel code review

```
Tasks: security-audit, performance-review, correctness-check (TaskCreate)
Teammates: security-agent, performance-agent, correctness-agent (Agent, all parallel)
Lead: collects results, synthesizes findings
```

### Parallel implementation

```
Tasks: backend-api, frontend-ui, tests (TaskCreate)
Teammates: one per task, each owning a separate set of files (shared checkout)
Lead: commits and pushes
```

When the work items need a checkout of their own, dispatch them as subagents
instead: `Agent` with `isolation: "worktree"` returns its result to the lead and
is not a teammate, even when the call has a `name`.

### Multi-phase architecture refactor

```
(implicit team — CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1)
Phase 1 (3 parallel):  Framework upgrade + new module scaffolding + ADR draft
Phase 2 (1 serialized): Reactive executor — depends on Phase 1 contracts
Phase 3 (1 serialized): Wire-up + legacy deletion — exclusive main.c owner
Phase 4 (2 parallel):  Host tests + documentation finalization

Key rules:
- One owner per file across ALL phases (exclusive write scope per agent)
- "Agent writes, lead commits" — keep branch coherent between phases
- Phase boundaries = commit points (clean checkpoint semantics)
- Phase 3 deletion runs AFTER Phases 1–2 finalize their contracts
```

Real-world outcome: +1850/−1826 lines, zero file-scope collisions across 6
agents, tests exposed a bug on first build.

### Blocked task resolution

Create both tasks, then `TaskUpdate({ taskId: "2", addBlockedBy: ["1"] })`.
Teammates check `TaskList` and skip a task whose `blockedBy` is not empty; it
clears when the blocking task is completed.

## Team roles

| Role | Behavior | Advantages | When to Use |
|------|----------|------------|-------------|
| **Lead** | Orchestrates, assigns tasks, receives results | Coordinates complex workflows | Always — coordinates the team |
| **Teammate** | Parallel execution with messaging | Full context window, can message peers | Ongoing collaboration, progress reporting |
| **Subagent** | Focused, isolated, returns single result | Simple, bounded | Simple bounded tasks, no coordination needed |
