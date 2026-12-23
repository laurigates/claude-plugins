---
name: task-claim
description: Claim a taskwarrior task as in-flight (+ACTIVE) and write a coworker marker. Use when picking up a task from task-coordinate output before starting implementation.
args: "<task-id> [--no-coworker-marker] [--force]"
allowed-tools: Bash(task *), Bash(jq *), Bash(bash ${CLAUDE_SKILL_DIR}/../../scripts/ensure-udas.sh *), Bash(bash ${CLAUDE_SKILL_DIR}/../../scripts/claim-identity.sh *), Skill(git-plugin:git-coworker-check *), AskUserQuestion, Read, TodoWrite
argument-hint: task id (required)
created: 2026-05-09
modified: 2026-12-23
reviewed: 2026-12-23
---

# /taskwarrior:task-claim

Take ownership of a pending task. Stamps the task with this agent's identity and marks it `+ACTIVE` so concurrent agents see it is in flight and `/taskwarrior:task-coordinate` skips it on the next wave.

## When to Use This Skill

| Use this skill when... | Use a sibling skill instead when... |
|---|---|
| Starting work on a task surfaced by `/taskwarrior:task-coordinate` | Filing a brand-new task — use `/taskwarrior:task-add` |
| Resuming a task after a context break (re-stamps `started` time) | Pausing for handoff without closing — use `/taskwarrior:task-release` |
| Forcing a stale claim onto yourself with `--force` | The task is done and ready to land — use `/taskwarrior:task-done` |

## Context

- Task CLI available: !`task --version`
- Git repo detected: !`find . -maxdepth 1 -name '.git' -print -quit`

A Context command that exits non-zero aborts the skill before its body runs, so
the UDA, git and identity probes (which fail without an rc file or a repo) run
in the body.

## Parameters

Parse `$ARGUMENTS`:

- `$0` — task ID (required).
- `--no-coworker-marker` — skip the `/git:coworker-check --claim` step (use when the repo is intentionally shared and another agent will claim its own scope).
- `--force` — claim even when the task is already `+ACTIVE` (the previous claim is overwritten with an annotation noting the takeover).

## Execution

Execute this claim workflow:

### Step 1: Ensure identity UDAs exist

The identity UDAs (`agent` / `pid` / `host` / `branch` / `worktree`) are part of
the canonical set in the shared `ensure-udas.sh` script. Check for missing UDAs:

```bash
bash "${CLAUDE_SKILL_DIR}/../../scripts/ensure-udas.sh" --check
```

If it reports `UDAS_MISSING` greater than 0, confirm with the user (declarations
persist in `~/.taskrc`) and install — the script is idempotent and installs the
full linkage + identity set in one pass:

```bash
bash "${CLAUDE_SKILL_DIR}/../../scripts/ensure-udas.sh"
```

### Step 2: Load the task and check active state

```bash
task "$TASKID" export | jq '.[0] | {id, uuid, description, status, start, agent, pid, host, branch, worktree}'
```

Use `export | jq` — never `task <id> info` or `task <id> list` (both exit 1 on empty / closed tasks, which reads as a failure; see `.claude/rules/parallel-safe-queries.md`).

Capture the `uuid` field as `$TASK_UUID` — every mutating call from Step 3
onward addresses the task by `$TASK_UUID`, never `$TASKID`. `$TASKID` may be a
numeric ID that renumbers if another agent closes an unrelated task during the
coworker-check pause in Step 3; `$TASK_UUID` does not (see
`.claude/rules/task-id-stability.md`).

Read the JSON. Decide:

| Condition | Action |
|---|---|
| `status` is not `pending` | Abort. Tasks must be pending to claim. |
| `start` is set and `--force` not passed | Abort. Report current `agent` / `pid` / `host` / `branch` so the user can either `--force` or pick another task. |
| `start` is set and `--force` passed | Annotate with takeover notice (Step 6) and proceed. |
| `start` is unset | Proceed cleanly. |

#### Read a task's annotations before working it

`task list` truncates them, hiding what past sessions established:
`task <uuid> export | jq -r '.[0].annotations[].description'`. 2026-08: a
session re-derived and announced a finding task 48517b52 already held.

### Step 3: Coworker-check claim (default on)

Unless `--no-coworker-marker` was passed, write the session marker so destructive git ops in this clone (stash, reset, checkout --) trigger the cross-agent guard:

Invoke the `git-plugin:git-coworker-check` skill with the Skill tool, args `--claim`.

The git-side marker (`<git-dir>/.claude-session-<pid>`) and the taskwarrior `+ACTIVE` claim are independent signals. Together they reinforce: a stash hook can read either one, and either is enough to pause a destructive op.

If git-plugin is not installed, skip this step and say so in the report; the taskwarrior claim still stands.

### Step 4: Resolve identity values

```bash
bash "${CLAUDE_SKILL_DIR}/../../scripts/claim-identity.sh"
```

| Value | What it is |
|---|---|
| `AGENT` | `claude-<first 8 characters of the session id>`, stable for the session |
| `PID` | The Claude Code process. Never `$$`: each Bash call is a new shell, so that PID is dead at once and `release-stale-claims.sh` would release the claim |
| `HOST` | `hostname` |
| `BRANCH` | Empty on a detached HEAD — leave the UDA unset |
| `WORKTREE` | The git toplevel, empty outside a repo — leave the UDA unset |

Shell variables do not survive between Bash calls either: write the printed
values, and the task's UUID, into the commands of the next two steps in place of
`$AGENT`, `$PID`, `$HOST`, `$BRANCH`, `$WORKTREE` and `$TASK_UUID`.

### Step 5: Start the task and stamp identity

Two calls — start first so `+ACTIVE` is set even if the modify step fails:

```bash
task "$TASK_UUID" start
task "$TASK_UUID" modify \
  agent:"$AGENT" \
  pid:"$PID" \
  host:"$HOST" \
  branch:"$BRANCH" \
  worktree:"$WORKTREE"
```

Omit `branch:` when `BRANCH` is empty (detached HEAD) and `worktree:` when `WORKTREE` is. Quote every value — `worktree:` paths frequently contain spaces.

### Step 6: Annotate the claim

```bash
task "$TASK_UUID" annotate "claimed by $AGENT (pid $PID) on $BRANCH from $HOST:$WORKTREE"
```

When `--force` is used over an existing claim, annotate the takeover separately first so the previous owner's identity is preserved in the audit trail:

```bash
task "$TASK_UUID" annotate "force-claim by $AGENT — previous: agent=$PREV_AGENT pid=$PREV_PID host=$PREV_HOST"
```

### Step 7: Report

Print:

- Task ID, description, urgency
- Identity stamp: `agent` / `pid` / `host` / `branch` / `worktree`
- Coworker-check status: claim written / skipped
- Suggested next step:
  - implementation work
  - `/taskwarrior:task-release <id>` to hand off without closing
  - `/taskwarrior:task-done <id>` once the work has landed

## Agentic Optimizations

| Context | Command |
|---|---|
| Active filter (parallel-safe) | `task +ACTIVE export \| jq '.[] \| {id, agent, branch, host}'` |
| Single-field DOM read | `task _get "$TASKID".agent` (exit 0 even when unset) |
| Cross-project active scan | `task status:pending +ACTIVE export \| jq` |
| Stale-claim probe | `task +ACTIVE start.before:now-4h export \| jq` |
| Skip empty-result failures | Always `export \| jq`, never `task active list` |

## Quick Reference

| Field | Type | Source on claim |
|---|---|---|
| `agent` | string | `claim-identity.sh` `AGENT=` (session id) |
| `pid` | numeric | `claim-identity.sh` `PID=` (the Claude Code process) |
| `host` | string | `claim-identity.sh` `HOST=` |
| `branch` | string | `claim-identity.sh` `BRANCH=` (omit when empty) |
| `worktree` | string | `claim-identity.sh` `WORKTREE=` (omit when empty) |
| `start` (built-in) | date | Set automatically by `task start`; cleared by `task stop` |

| Tag (virtual) | Set by | Cleared by |
|---|---|---|
| `+ACTIVE` | `task start` | `task stop` / `task done` |

## Related

- `/taskwarrior:task-coordinate` — surfaces unblocked candidates to claim
- `/taskwarrior:task-release` — release without closing (handoff)
- `/taskwarrior:task-done` — close after landing (auto-releases the claim)
- `/git:coworker-check` — sister signal: process-scan + session marker
- `git-plugin:git-coworker-check` (REFERENCE.md § Signal design) — combined-signal rationale
- `.claude/rules/parallel-safe-queries.md` — `export | jq` idiom
- `.claude/rules/task-id-stability.md` — why this skill resolves `$TASK_UUID` once and mutates by UUID
