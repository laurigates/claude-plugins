# Task Tracking Pattern

Conventions for using taskwarrior as a coordination layer for multi-agent and multi-WO blueprint work. These patterns apply across all `taskwarrior-plugin` skills.

## UDAs (User-Defined Attributes)

Declared in `~/.taskrc`. `task-add` installs them on first use (with confirmation).

| UDA | Type | Purpose |
|-----|------|---------|
| `bpid` | string | Blueprint ID link (WO-NNN, PRP-NNN, FR-NNN) |
| `bpdoc` | string | Repo-relative markdown path for the linked doc |
| `bpms` | string | Milestone tag |
| `ghid` | numeric | Linked GitHub issue number |
| `ghpr` | numeric | Linked GitHub PR number |

## Tags

| Tag | Meaning |
|-----|---------|
| `+wo` | Work order (from blueprint-plugin) |
| `+prp` | PRP implementation plan |
| `+fr` | Feature request |
| `+re` | Research task |
| `+gh` | Linked to a GitHub issue or PR |
| `+pr_ready` | Implementation done, open PR, waiting on merge |
| `+needs_review` | Ready for review |
| `+blocked_on_merge` | Waiting on another PR to merge (prefer `wait:` — see below) |
| `+blocked` | Blocked on external factor |

## Native scheduling fields

Taskwarrior's built-in date fields express deferral and deadlines more precisely
than tags, and the read skills understand them natively. Prefer them over
hand-managed `+blocked*` tags whenever a date is known:

| Field | Meaning | Virtual tag it drives |
|-------|---------|-----------------------|
| `wait:<date>` | Hide the task until the date, then auto-unhide | `+WAITING` (hidden from default reports) |
| `scheduled:<date>` | Earliest sensible start; gates readiness | `+READY` only once passed |
| `due:<date>` | Deadline; feeds urgency | `+DUE` (≤7d), `+OVERDUE` (past) |
| `recur:<freq>` (+ `due:`) | Repeat the task on a cadence | `+PARENT` / `+CHILD` instances |
| `until:<date>` | Auto-delete the task on the date | — |

`task-coordinate` and `task-status` select dispatch candidates from the native
`+READY` set (pending, unblocked, not waiting, scheduled-due) rather than a
hand-rolled `-BLOCKED -ACTIVE` filter — so a task parked with `wait:` until a PR
merges, or `scheduled:` for next week, stays out of the candidate pool until it
is genuinely actionable.

## Lifecycle

### 1. Pre-allocate blueprint IDs

Before filing tasks, pre-allocate WO/PRP IDs in the manifest (e.g., WO-058/059/060). Task IDs assigned by taskwarrior at file-time may differ from blueprint IDs — the `bpid` UDA bridges them. Pre-allocating prevents ID drift and keeps the manifest and task queue in 1:1 correspondence.

### 2. File tasks with `depends:` for sequential ordering

For work orders that must land in sequence, set `depends:` on each downstream task to its predecessor's UUID (not its bpid), read with `task +LATEST uuids` right after each add:

```bash
# File WO-058 first — no depends (it's first in the chain)
task add "WO-058: implement sprite_blit_frame" bpid:WO-058 +wo project:myrepo
task +LATEST uuids

# WO-059 waits for WO-058
task add "WO-059: add CLI subcommand" bpid:WO-059 +wo project:myrepo depends:<uuid-058>
task +LATEST uuids

# WO-060 waits for both
task add "WO-060: document format spec" bpid:WO-060 +wo project:myrepo depends:<uuid-058>,<uuid-059>
```

The native `+READY` virtual tag in `task-coordinate` and `task-status`
automatically hides depends-blocked tasks (and `wait:`-deferred / future-`scheduled:`
tasks) from dispatch candidates — no manual filtering needed.

`depends:` also accepts numeric IDs, but one can renumber between reading it and
using it (`.claude/rules/task-id-stability.md`), silently pointing the chain at
the wrong predecessor.

### 3. ★ KEY: `depends:` + `task done` auto-unblocks the chain

> **This is the single biggest productivity multiplier in multi-WO work.**

When you close a task with `task done`, taskwarrior immediately unblocks every task that listed it in `depends:` and prints a confirmation:

```
$ task <uuid-058> done
Completed task 51 'WO-058: implement sprite_blit_frame'.
Unblocked 52 'WO-059: add CLI subcommand'.
```

No manual intervention. After `task done` on WO-058:

- `task next` surfaces WO-059 as the top dispatch candidate
- `task-coordinate` (`task ... +READY export | jq`) shows WO-059 as ready
- A three-WO chain (058 → 059 → 060) manages itself: each `task done` fires the correct unblock automatically

The agent only needs to call `task done` on the completed task; the queue re-sorts instantly.

### 4. Annotate with the landing commit before closing

Always annotate before calling `done` — if close fails (e.g., remaining unresolved depends), the annotation is still captured:

```bash
task "$TASK_UUID" annotate "landed: $COMMIT_SHORT $COMMIT_SUBJECT"
task "$TASK_UUID" done
```

### 5. Report unblocked siblings after close

After `task done`, query which tasks were unblocked (parallel-safe):

```bash
task depends:"$TASK_UUID" export | jq '.[] | {id, description, urgency}'
```

Include these in the close-out report so the orchestrator knows the next ready task immediately.

### 6. Reconcile linked tasks against GitHub

Tasks that mirror a GitHub issue (`ghid`) or PR (`ghpr`) go stale when the
upstream item closes or merges — and nothing closes them automatically.
`/taskwarrior:task-reconcile` retires that drift: it batch-checks upstream state
and closes the stale set (leaf tasks via a bulk `task export | jq | task import`
round-trip; tasks that block others via per-task `task done`). It defaults to a dry-run preview and never closes a task
whose upstream state could not be read. Run it after a batch of PRs merge, or
when `task-status` flags `drift: stale-open`.

## Parallel-Safe Queries

All taskwarrior queries use `export | jq` — never bare `list`, `next`, or similar commands — because these exit 1 on an empty result, which reads as a failure.

| Use | Never use |
|-----|-----------|
| `task project:X status:pending export \| jq` | `task project:X status:pending list` |
| `task status:pending +READY export \| jq` | `task next` |
| `task depends:"$ID" export \| jq` | `task depends:"$ID" list` |
| `task bpid:WO-012 export \| jq` | `task bpid:WO-012 list` |

See `.claude/rules/parallel-safe-queries.md` for the full rule and rationale.

## Urgency and `task next`

The default urgency formula ranks tasks by project membership, tags, age, and dependencies. In most sessions no per-session priority tuning is needed — the parallel-safe equivalent (`task ... export | jq 'sort_by(-.urgency)'`) surfaces the right candidate.

When urgency rankings feel wrong, the common culprits are missing `project:` tags (task falls outside the scoped filter) or stale `+blocked` tags that should have been removed after the external blocker resolved.

## Related

- `/taskwarrior:task-add` — file tasks with UDA linkage and `depends:` ordering
- `/taskwarrior:task-done` — close + annotate + check unblocked siblings
- `/taskwarrior:task-coordinate` — surface next `+READY` candidates for a wave
- `/taskwarrior:task-status` — full queue audit with drift detection
- `/taskwarrior:task-reconcile` — close tasks whose linked issue/PR closed/merged
- `.claude/rules/parallel-safe-queries.md` — the `export | jq` idiom (zero parallel-batch errors)
- `blueprint-plugin:feature-tracking` — blueprint IDs that `bpid` links to
