---
created: 2026-10-02
modified: 2026-12-24
reviewed: 2026-10-02
paths:
  - "**/agents/**"
---

# Agent Runtime Behaviour

How a dispatched agent behaves once it runs: fork vs briefed agent, the subagent context budget, worktree isolation, background execution, dynamic workflows, MCP policy for frontmatter servers, and the `claude agents` CLI. Writing the agent file itself (frontmatter, model selection, context isolation, memory, the team-role convention) is [`agent-development.md`](agent-development.md); this file was split out of it to keep both under the per-rule size ceiling (#2857).

## Dispatch: Context and Isolation

### Runtime fork vs named agent (2.1.232+; per-surface default 2.1.302)

The `Agent` tool's `subagent_type: "fork"` inherits the parent's full conversation and its prompt cache — no re-briefing, and cache reads on Fable 5.1 cost $0.25/MTok. Fork mode is on by default in interactive sessions since 2.1.232, and since 2.1.302 also in `-p`, the Agent SDK, the desktop app and VS Code. `CLAUDE_CODE_FORK_SUBAGENT=0` turns it off, after which requesting `fork` fails with `Agent type 'fork' not found`; `claude mcp serve` never offers it ([sub-agents.md § Turn fork mode on or off](https://code.claude.com/docs/en/sub-agents#turn-fork-mode-on-or-off)). Before 2.1.302, `-p` and the SDK needed `CLAUDE_CODE_FORK_SUBAGENT=1`, so a client pinned older than that still fails on `fork` without it. A named plugin agent starts cold with only its brief, whatever its frontmatter says. **Default to a briefed agent**; fork only when the task depends on implicit conversation state that costs more to write down than to inherit. A fork of a 400k parent starts with all 400k, stale and abandoned reasoning included; a brief bounds the task and doubles as its hand-off contract. A named agent is also the only choice when the tool boundary (`tools:`), model, or preloaded `skills:` is the point. A fork has read the user's request verbatim; a briefed agent only has the parent's paraphrase, and Fable 5.1 has a slightly higher propensity to distort user intent when briefing subagents (system card §6.2.1) — so a named-agent brief quotes the user's request rather than paraphrasing it.

### Subagent context budget

No agent frontmatter field caps a subagent's context or tunes its compaction: per agent only `maxTurns`, `model` (window size), `effort` and `omitClaudeMd` (startup size) bound it, and env vars such as `CLAUDE_AUTOCOMPACT_PCT_OVERRIDE` apply process-wide. Bound subagents by **task size**: scope each brief to finish well under half the window, require a state-packet return (`loop-integrity.md` Pillar 2), give an early-exit rule, and verify reports against artefacts. One haiku 200k run (2026-09-23) auto-compacted at ~75% and returned its compaction summary as a false completion report; treat that as a failure mode to design around. Baseline, open questions and the probe: `experiments/subagent-compaction/README.md`.

### Worktree Isolation

For filesystem-level isolation, give agents their own git worktree so they work on an isolated copy of the repository. The worktree is automatically cleaned up if the agent makes no changes; if changes are made, the worktree path and branch are returned.

> **Note (2.1.157)**: Claude-managed worktrees are left **unlocked** when the agent finishes, so `git worktree remove` / `git worktree prune` can clean them up directly (previously the lock blocked manual cleanup). `EnterWorktree` can also now switch between Claude-managed worktrees mid-session, rather than being a one-way entry.

> **Note (2.1.203–2.1.222, isolation hardening)**: Several releases closed escape vectors where an `isolation: worktree` subagent could still touch the parent checkout: shell commands running in the parent checkout instead of the isolated worktree (2.1.203), git-mutating commands against the main repo checkout (2.1.210), and `git -C` / `--git-dir` / `GIT_DIR` / `GIT_WORK_TREE` redirection out of the isolated worktree (2.1.216). As of 2.1.222, isolation applies to both file edits and Bash in every session type, and isolated sessions can no longer run destructive git commands against the main checkout. Treat isolation as materially more trustworthy on 2.1.222+ than on older installs — see `.claude/rules/agent-coworker-detection.md` § Bare flip for how this narrows that hazard. Before 2.1.295, a subagent in its own linked worktree was shown the parent session's git branch, status and recent commits, so its own git context read as the parent's.

> **Note (2.1.311, 2.1.314)**: A subagent's isolated worktree is no longer removed while a background subagent it started is still working in it (2.1.311). Background diff refreshes no longer take `.git/index.lock` (2.1.314), so a concurrent git command no longer fails with "File exists" for that reason; other index-modifying commands still contend for the lock (`agent-coworker-detection.md`).

> **Note (2.1.323, 2.1.325)**: An isolated worktree session or agent is refused `git bisect run`, `git maintenance register|start` and `scalar` set-up commands (2.1.325). Worktree creation refuses a checkout whose `.git` folder is a link or holds hard links (git-new-workdir, `cp -al`), so use a plain clone (2.1.323). Subagent transcripts are no longer saved apart from the session after entering a `WorktreeCreate`-hook or nested-repo worktree, and `ExitWorktree`/`/resume` handle a deleted pre-worktree folder (2.1.323). Under the Bash sandbox, `git worktree add` itself fails read-only (`sandbox-guidance.md`).

**Two ways to enable worktree isolation:**

1. **Agent frontmatter** — baked into the agent definition:
   ```yaml
   ---
   name: implementer
   isolation: worktree
   ---
   ```

2. **Task tool parameter** — set per invocation:
   ```
   Task tool with isolation: "worktree"
   ```

> **Note (2.1.212, deprecated)**: A call-site `mode:` parameter on `Agent`/`Task` is deprecated and silently ignored — a spawned subagent always inherits the parent session's permission mode. Use the agent-frontmatter `permissionMode:` field (`agent-development.md` § Complete Field Reference) to set a fixed mode for a *named* agent; there is no way to override the mode for an ad-hoc/inline spawn.

**Use worktree isolation when:**
- Agent will make commits on a separate branch
- Multiple agents need to work on independent changes simultaneously
- You want changes isolated until explicitly merged

**Comparison:**

| Isolation Type | Mechanism | Isolates | Use Case |
|----------------|-----------|----------|----------|
| Any named agent (default) | Fresh subagent context | Context window (no parent history) | Research, exploration |
| `isolation: worktree` | Git worktree | Filesystem + Git | Implementation, commits |
| Manual worktree | `git worktree add` | Filesystem + Git | Complex multi-issue parallel work |

### `worktree.baseRef` Setting (2.1.133+)

Controls the branch base for `--worktree`, `EnterWorktree`, and agent-isolation worktrees:

| Value | Base Branch | Notes |
|-------|-------------|-------|
| `fresh` (default) | `origin/default-branch` | Unpushed local commits NOT included |
| `head` | Local `HEAD` | Includes unpushed commits; pre-2.1.133 default |

Set `worktree.baseRef: head` to keep unpushed commits in new worktrees. Under `--worktree` in a bare repository the fallback base is the current checkout's HEAD (2.1.300).

> **Note (2.1.299–2.1.302, worktree fixes)**: isolation refused to create or resume worktrees under git 2.56+ when a stray `.git` file points nowhere (fixed 2.1.302). The isolation guard accepted some `awk` programs it should refuse (fixed 2.1.299). Reftable repositories had `--worktree` failures fixed in 2.1.299 and 2.1.300.

## Background Execution

Non-teammate spawns run in the background by default (2.1.232+); pass `run_in_background: false` to block on the result. The Agent tool's `run_in_background` parameter (previously `Task tool`) controls this explicitly:

```
Agent tool with run_in_background: true
```

**Background execution behavior (2.1.232+: background is the default for non-teammate spawns):**
- The spawn returns immediately; the agent's result is delivered to the main session as a notification when it finishes — the main session does not poll.
- To block on a specific result before proceeding, spawn with `run_in_background: false`, or `Read` the output file path the spawn result names once its completion notification arrives; the blocking `TaskOutput` tool was removed in 2.1.277.
- Use `TaskStop` to stop a background agent.
- Defaults per surface (2.1.302): the main conversation's subagents run in the background by default in the terminal, the desktop app and VS Code (2.1.302 brought desktop and VS Code in line with the terminal). A **subagent's own** `Agent` calls run in the **foreground** by default in `-p`, the SDK, desktop and VS Code, so a nested fan-out there blocks its parent on each call; pass `run_in_background: true` to fan out.
- A subagent's result reaches the main agent under a header marking it as subagent output, indented, so its text cannot pass as the session's own instructions (2.1.277, after 2.1.210 hardened the Agent tool against indirect prompt injection); background notifications between turns arrive inside `<system-reminder>` tags (2.1.234).
- A subagent cut off by a rate limit or server error returns its partial work to the parent instead of failing silently (2.1.199).
- A background Bash or PowerShell **command** (not an agent) stops at its `timeout` with `run_in_background`, default 30 min, max 2 h, and Claude is notified (2.1.285). Since 2.1.288 the limit applies only in unattended sessions (`-p`, Agent SDK, CI, cloud), so it still binds every `.github/workflows` run; terminal, desktop and VS Code sessions have none. When a shell command reaches its timeout, the result shows the output so far and says the command is still running in the background (2.1.311).
- Background agents in auto mode that wait on their own shells no longer start a new main turn on every wake (2.1.311). "Continue automatically at usage limit" is capped at three continues even when a task restarts itself between waits (a `/goal` check-in, a background or scheduled task; 2.1.314).
- Under `--bare` (2.1.286), only the MCP servers named on the command line connect, the model gets no system reminders, no background tasks start, and a shell command that reaches its timeout stops instead of moving to the background.

**When to use background execution:**
- Independent work that doesn't need to block the main session
- Long-running tasks where you want to continue other work
- Parallel agent pipelines where results are collected later

**When to run in the foreground instead:** only when the very next action consumes the result and nothing else can proceed meanwhile (a single blocking lookup). Otherwise spawn in the background and wait for the result at the step that needs it — a research agent's findings can be awaited when you reach that step rather than blocking the session from the moment of spawn. Asynchronous delegation outperforms synchronous delegation on Fable 5.1 (system card §8.13).

### Background Session Behavior (2.1.141+ / 2.1.143+ / 2.1.169+)

| Version | Change |
|---------|--------|
| 2.1.141 | Background agents launched via `/bg` or `←←` preserve the current permission mode (no longer silently demoted to `default`) |
| 2.1.143 | `/bg` preserves `--mcp-config`, `--settings`, `--add-dir`, `--plugin-dir`, and `--strict-mcp-config` across respawn |
| 2.1.169 | Background sessions are now told that edits to the shared checkout are blocked until `EnterWorktree` is called — the session gets explicit guidance to enter a worktree before writing, instead of silently failing edits |

### Loops, Task List and Background Agents (2.1.317+)

- **Self-paced `/loop` ends when a turn finishes without rescheduling** (2.1.319). It no longer schedules a fallback wakeup, so a self-paced loop that must keep going has to reschedule on every turn. `CLAUDE_CODE_LOOP_KEEPALIVE=1` restores the old fallback-wakeup behaviour.
- `/tasks` gains an "Earlier in this session" row: a finished subagent can be reopened and messaged after it leaves the list or after a restart (2.1.319). `/clear` no longer kills the running commands of background agents, teammates and workflows that keep running (2.1.319).
- `SendMessage` to a running background agent arrives sooner: its running command moves to the background without being stopped (2.1.317).
- Background subagents move a shell command to the background after 3 minutes on every provider (2.1.318). `claude -p` no longer tells Claude that background commands get 30 minutes when they are stopped after 10 (2.1.321); the 30-minute default above is the `run_in_background` command timeout, which this message had misstated for `-p`.
- Background command notifications and `TaskStop` results show only the start and end of a command over 1,000 characters (2.1.321).
- Background-agent reports: a report lost when compaction ran before Claude answered is fixed (2.1.321); a refused later report says so and how to ask for it (2.1.319); waiting reports in headless, desktop and VS Code sessions are answered in one call (2.1.321).
- Workflows: Claude is told when a running workflow is stopped or paused (2.1.321); a workflow resumed after a usage limit no longer re-runs finished agents (2.1.318).
- Worktrees: a sandbox escape when creating a worktree is fixed (2.1.319, security); a `claude --bg --worktree` setup failure shows the full error in agent view (2.1.321).
- **Recurring scheduled tasks and `/loop` run up to 30 days** while their session keeps running (2.1.330); before, 7. Tasks created before 2.1.330 still end at 7 days. Saved scheduled tasks from earlier versions mostly need re-scheduling in new signed-in sessions, 'Exit and stop tasks' ends this session's scheduled tasks, and `/tasks` lists scheduled tasks, `/loop` wakeups, the goal and forks (2.1.329).
- With `CLAUDE_CODE_FORK_SUBAGENT=0`, subagents in `-p`/SDK/desktop/VS Code wait for their own subagents by default, and `-p` counts the whole chain against one 10-minute wait, `CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS` (2.1.328).
- A stopped background subagent stays stopped; an MCP server declared by several subagents is no longer shut down when one of them finishes; concurrent task updates no longer lose dependencies or metadata (2.1.330). Workflow resume tells Claude how many results were reused and where reuse stopped (2.1.326).
- 2.1.331–2.1.332: a Workflow agent's background shells and MCP servers are no longer left running after it hands back its report (2.1.331); headless and cloud sessions no longer report a foreground fork's Agent call as finished the moment the fork starts (2.1.332); task IDs are no longer reused, deleted tasks no longer come back when several tasks are deleted or updated at once, and `TaskGet` no longer lists completed tasks as blockers (2.1.332); auto mode no longer refuses Claude's call to stop a `/loop` (2.1.331). CLAUDE.md and rules are no longer sent a second time after a session moves into `.claude/worktrees` through `EnterWorktree` or resumes there (2.1.332). The UI now says "cloud scheduled task" for what it called a routine, and `/routines` still works (2.1.332); this repo's `docs/routines/` naming is unaffected.
- Later (2.1.323–2.1.325): a prompt that an app marks as not typed no longer reaches workflow agents as the user's request, and Desktop Code-tab workflows pause at a usage limit (2.1.323). Sessions on one machine can send each other about 100,000 messages without a prompt, up from about 20 (2.1.323). Code Mode, an experimental opt-in where Claude writes JavaScript to call its tools, arrived in 2.1.323; 2.1.325 fixed it ignoring `EnterWorktree`.
- Agent teams (2.1.317): late messages no longer re-create a deleted inbox, an old shutdown approval no longer removes a re-created teammate, and tmux/iTerm2 teammates no longer start in auto mode under a manual-mode lead.

- 2.1.333–2.1.339:
  - Claude can stop one agent of a running workflow while the others continue (2.1.333), and a workflow's progress survives the session moving to another folder or worktree (2.1.334).
  - A background subagent that waits on a Monitor wakes when the watch ends (2.1.337). A teammate's permission prompt can be answered over Remote Control (2.1.336).
  - SDK sessions end background commands, monitors and wakeups once the host is gone and no subagent runs; `CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS=0` opts out (2.1.333).
  - `BASH_DEFAULT_BACKGROUND_TIMEOUT_MS` lengthens the default limit of background shell commands in Agent SDK and cloud sessions (2.1.336).
  - `CLAUDE_CODE_RETRY_WATCHDOG_MAX_SUBAGENT_MODEL_LIMIT_WAIT_MS` lets unattended retry mode end a subagent's wait at some usage limits (2.1.336).
  - Code Mode has `/fork` and `/background` (2.1.339).

- 2.1.340–2.1.353:
  - Workflow agents continue from where they stopped after a usage-limit reset or a resume (2.1.352), and a failed or stopped workflow resumes with `p` in `/workflows` (2.1.345). Finished agents do not run again.
  - `claude -p --output-format json` has `earlier_results`, the answers of earlier turns when background work starts another turn (2.1.353). A CI job that reads only `result` can miss them.
  - Worktree sessions and subagents no longer refuse ordinary Bash such as loops and `source` (2.1.345).
  - Claude asks before it uses a worktree of an untrusted repository, such as a submodule (2.1.341).

> **Note (2.1.154)**: `claude agents` accepts `! <command>` to run a shell command as a background session (equivalently `claude --bg --exec '<command>'`). Use it to fire off a one-shot background job from the dashboard without a full interactive session.

### Dynamic Workflows (`/workflows`, 2.1.154+)

`/workflows` orchestrates work across tens to hundreds of background agents from a single session — a fan-out scale beyond manual `/bg` dispatch. Reach for it when a task decomposes into many independent units that each warrant their own background agent; the framework manages the dispatch and result collection.

`CLAUDE_CODE_WORKFLOW_SUBAGENT_MODEL` (2.1.296) runs every workflow agent on one model while other subagents keep theirs; see `workflow-model-effort.md` for how it interacts with the per-call model. Before 2.1.295, a `context: fork` skill invoked from a Workflow subagent delivered its result to the main conversation instead of the invoking agent.

A background session resumes a carried workflow through the Workflow tool's approval rather than running it from the handoff file (2.1.300). Fixed in 2.1.301: workflow agents sometimes skipped their step, with the run still reporting success, after reading the harness note that their task text carries no user authority (so a green run does not prove every step ran; check each agent's output), and workflow scripts asked for permission after a Bash `cd`. `ScheduleWakeup` did not fire while a background task ran in SDK, IDE and remote-control sessions before 2.1.299.

> **Resume and completion caveats** — `resumeFromRunId` re-runs already-succeeded worktree agents and opens duplicate PRs (#1868). Claude Code 2.1.305 says resume serves completed `pipeline()`/`parallel()` agents from the run's journal instead of re-running them; that is unverified here for `isolation: "worktree"` agents, so the #1868 re-dispatch-fresh guidance stays; `Workflow` agents are not `SendMessage`-addressable and their worktrees pin branches until a scoped, non-force removal gated on the run's completion notification (#2614). Full mechanics: `agent-patterns-plugin:parallel-agent-dispatch` § "Resuming a workflow: `resumeFromRunId` re-runs succeeded worktree agents" and its `references/worktree-hazards.md` § "Workflow agents are unreachable and their worktrees pin branches"; cleanup scoping in `.claude/rules/agent-coworker-detection.md`.

> **Script-authoring caveat — a `.then` wrapper hides `agent()` failures from `filter(Boolean)`.** A failed/killed `agent()` resolves to `null`, but the idiomatic label-attaching wrapper `agent(...).then(r => ({ pair, judge, r }))` re-wraps that `null` in a **truthy object**, so `results.filter(Boolean)` passes it straight through and the `null` payload explodes later (e.g. `jr.dimensions` at the final rollup — this crashed a 24-agent run at the last step, after all judging cost was spent). Filter on the payload field, not the wrapper: `results.filter(x => x && x.r)` — and guard rollup loops (`jr && jr.dimensions`) so one dead agent degrades to a gap instead of aborting the run. (Benchmark run `wf_9e402a8b`, 2026-07-03.)

> **Resume caveat — delete dead agents' output files before resuming.** An agent killed mid-run (session limit, API error) may have died **after** `Write`-ing its output file but **before** returning structured output. The workflow marks it failed, but its complete-looking file remains on disk. On `resumeFromRunId`, the re-run agent's `Write` to that same path fails with *"File has not been read yet"* (fresh subagents must Read an existing file before overwriting). Before resuming: delete output files belonging to **failed** agents; keep files from cached-successful ones (they won't re-run). Cross-check the failure list against the files on disk — "wrote its file" and "counted as done" are different claims. (Same run: 2 of 6 wave-1 judges died between `Write` and structured output.)

### `worktree.bgIsolation: "none"` (2.1.143+)

By default, background sessions launch into a fresh `EnterWorktree`. For repositories where worktrees are impractical (submodule-heavy repos, repos with paths longer than the OS-permitted symlink depth, host machines that share the worktree directory with other tools), set:

```json
{
  "worktree": {
    "bgIsolation": "none"
  }
}
```

The background session then edits the working copy directly. Trade-off: concurrent edits between the foreground and background sessions are no longer isolated — see `.claude/rules/agent-coworker-detection.md` for how to detect and avoid clobbering a coworker's in-flight changes.

### Worktree Cleanup Safety (2.1.143+)

`ExitWorktree` now guards removal itself (2.1.326–2.1.330): it refuses removal while a background subagent or shell may still run in the worktree unless `discard_changes` is passed (2.1.326); it asks before removing a worktree that may hold unsaved work, and is refused in `dontAsk` mode or with nobody to answer unless an allow rule or auto/bypass mode allows it (2.1.327); it and the worktree exit dialog no longer delete a worktree another running session is working in (2.1.330). These match the never-force-remove-a-peer's-worktree rule in `agent-coworker-detection.md`; on an older client the harness offers none of these guards. Worktree-isolated subagents refuse, in any repository, Bash git commands that can rewrite branches shared with the checkout (2.1.326). Worktree creation, `/teleport` and IDE checkouts run git with a stricter `PATH`, so a git filter or helper may need its full path (2.1.326).


Later fixes: a worktree is no longer removed when work was just saved in it, a workflow runs in it, or the session was launched in it (2.1.339). Remove at the exit question no longer deletes files or commits made while it was open, and resuming an unchanged worktree keeps an unpushed commit that only its branch holds (2.1.334). Older clients lose that work, so gate removal on the agent's completion (`agent-coworker-detection.md` § Cleanup). Starting several isolated agents at once no longer fails with "failed to read commondir" (2.1.335), and isolated sessions no longer refuse commands that name a path or branch such as `tests/eval` (2.1.337).

A subagent's worktree is no longer deleted when a message arrives as it finishes, and no longer stays locked after its background work ends (2.1.345). Deleting a background session no longer deletes a worktree that another session uses (2.1.346), and removing a worktree no longer deletes the files of a disk or folder mounted inside it (Linux and WSL, 2.1.352).

When `git worktree remove` fails (e.g., gitignored build artifacts or in-progress files in the worktree), the harness used to fall back to `rm -rf` — silently destroying any non-tracked work. As of 2.1.143, the fallback is gone: the cleanup logs the failure and leaves the worktree in place. Inspect manually with `git worktree list` and remove with `git worktree remove --force <path>` once you have rescued any wanted files.

## MCP Servers Declared in Agent Frontmatter (2.1.153+)

Subagent-frontmatter `mcpServers` respect `--strict-mcp-config`, `--bare`, remote mode, enterprise managed MCP config, and managed-settings MCP allow/deny policies — before 2.1.153 these constraints were ignored for servers declared in agent frontmatter. `--strict-mcp-config` no longer strips inline `mcpServers` from explicitly-passed agent definitions (`--agents` / SDK `agents`), and a subagent MCP server blocked by policy surfaces a visible warning instead of failing silently.

## `claude agents` CLI (2.1.139+, Research Preview)

`claude agents` opens a dashboard listing all Claude Code sessions on the host — running, blocked on a permission prompt, or finished. Use it to attach to a background session, surface a blocked prompt, or list sessions per directory.

```bash
claude agents                              # full dashboard
claude agents --cwd ~/projects/my-repo     # scope list to a single directory (2.1.141+)
```

### Launch Flags (2.1.142+ / 2.1.143+)

The dashboard's "new session" launcher accepts the same flags as the top-level `claude` CLI, so a background session can match the foreground's configuration exactly:

| Flag | Effect |
|------|--------|
| `--add-dir <path>` | Add an extra directory to the session's working set |
| `--settings <file>` | Use a non-default settings.json |
| `--mcp-config <file>` | Load an MCP server config file |
| `--plugin-dir <path>` | Add a plugin directory (in addition to discovered ones) |
| `--permission-mode <mode>` | Start in `default`, `acceptEdits`, `dontAsk`, `bypassPermissions`, or `plan` |
| `--model <model>` | Pick the model (`opus`, `sonnet`, `haiku`, `fable`, `best`, or a full ID such as `claude-fable-5-2`) |
| `--effort <level>` | Set effort (`low`, `medium`, `high`, `xhigh`, `max`) |
| `--dangerously-skip-permissions` | Skip permission prompts — use only in trusted sandboxes |

Since 2.1.321, `claude agents` also honours `--permission-mode`, `--dangerously-skip-permissions`, `--model`, `--effort` and `--agent` given **before** the `agents` subcommand (`claude --model opus agents`); earlier versions ignored them there.

Pair `--cwd` with the launch flags to spin up isolated, per-directory background sessions without leaving the dashboard.

## Related Rules

- `.claude/rules/agent-development.md` — agent file structure, model selection, context isolation, memory, team-role convention
- `.claude/rules/agent-coworker-detection.md` — detecting in-flight coworker changes before destructive git ops (relevant when `worktree.bgIsolation: "none"`)
- `.claude/rules/skill-fork-context.md` — the skill-frontmatter `context: fork` background default, distinct from `Agent`-tool background execution
- `agent-patterns-plugin:parallel-agent-dispatch` — fan-out contract, worktree hazards, workflow resume/cleanup
