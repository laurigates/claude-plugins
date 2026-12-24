---
name: task-bulk-ops
description: Batch taskwarrior operations without the ID-renumbering and stdin foot-guns. Use when closing/triaging/modifying many tasks in one pass, bulk `task done` loops, or scripting task queries.
args: "[filter]"
allowed-tools: Bash(task *), Bash(jq *), Bash(xargs -I {} task *), Bash(read *), AskUserQuestion, Read, TodoWrite
argument-hint: optional filter, e.g. project:foo +bulk or a status/tag filter
created: 2026-07-05
modified: 2026-12-24
reviewed: 2026-12-23
---

# /taskwarrior:task-bulk-ops

Operate on **many** taskwarrior tasks in one pass — queue cleanup, a PR-merge
sweep, a project wrap-up — without hitting the four foot-guns that make the
obvious loop over a list of IDs silently do the wrong thing. Every foot-gun fails
**invisibly**: the loop reports success and the wrong tasks (or no tasks) were
touched.

## When to Use This Skill

| Use this skill when... | Use a sibling skill instead when... |
|---|---|
| Closing / annotating / modifying **many** tasks in one pass | Closing **one** task with a landing commit — use `task-done` |
| Running a bulk `task done` loop over a queue | Retiring tasks whose GitHub issue/PR closed — use `task-reconcile` |
| Scripting a query over the queue (`export \| jq`, tag/project filters) | Reading a consolidated queue report — use `task-status` |
| Any state-changing op iterated over a **set** of tasks | Filing / claiming / releasing a single task — use `task-add` / `task-claim` / `task-release` |

## Context

- Task CLI available: !`task --version`
- Pending task count: !`task status:pending count`

## Parameters

Parse `$ARGUMENTS` as an **optional taskwarrior filter** that narrows the set to
operate on (e.g. `project:foo`, `+bulk status:pending`, `+gh`). When empty, ask
the user which set to target before mutating anything — never bulk-mutate an
unfiltered queue by default.

## Execution

Execute bulk operations under these four rules. They are not optional style
preferences — skipping any one silently corrupts the batch.

### Rule 1 — Address tasks by UUID, never numeric ID

Taskwarrior numeric IDs are a **display index over pending tasks**: once a task
has completed, the next report or `export` renumbers every higher ID. That
report can come from the loop itself, a hook, or another session, so a numeric
ID is stale across *any* gap between reading and acting.

Resolve the immutable UUID **at read time**, then use only UUIDs for every later
op:

```sh
# Loop over a set — UUIDs are read once, up front (they never shift)
task status:pending project:foo export | jq -r '.[].uuid' \
  | xargs -I {} task rc.confirmation=no {} done
```

```sh
# Acting later? Resolve the UUID the moment you know you'll act, not the number.
PROMOTE=$(task _get 169.uuid)          # 169 is valid RIGHT NOW, at read time
# ...any number of turns / unrelated closes later...
task "$PROMOTE" done </dev/null        # still the right task
```

A shell variable lives only within one Bash call; across calls, write the UUID
itself into the command.

If you only have a numeric ID and a gap has passed, **re-derive it** (re-run the
`export`/`list`, re-match on description) before acting — do not trust the
cached number. The same applies to `annotate` / `modify` / `delete`: any
state-changing op iterated over a set references UUIDs.

**The `+LATEST _get` trap.** `_get` is a **DOM accessor** taking an
`<id>.<attribute>` reference — given a *filter* (a tag like `+LATEST`) it
silently returns empty (exit 0) and captures nothing. To grab the UUID of the
task you just added, use the `+LATEST`-aware accessor or `export | jq`:

```sh
task +LATEST uuids                          # → UUID of the just-added task
task +LATEST export | jq -r '.[0].uuid'     # always exit-0, parallel-safe
```

> **Do not** reach for the `_get` DOM accessor with a tag filter to grab that
> UUID — `task +LATEST _get uuid` silently returns empty (exit 0). `_get` needs
> an `<id>.<attribute>` reference: `task _get <id>.uuid` works for a known
> numeric id, but the just-added task's UUID comes from `task +LATEST uuids`.

### Rule 2 — Feed UUIDs line by line, with stdin redirected and confirmation off

- **Never loop with `for u in $UUIDS`.** zsh does not split an unquoted variable
  into words, so the loop runs once with every UUID in one string and closes
  nothing. `while read` and `xargs -I` take one line at a time in every shell.
- **Redirect stdin (`</dev/null`) in a `while read` loop.** A command that prompts
  (`delete`, `done` in a dependency chain, `modify` of many tasks) reads its answer
  from the loop's own input: it swallows the next UUID and refuses the current one.
- **Pass `rc.confirmation=no`** so nothing prompts at all.

```sh
# Form A — several commands per task
task project:foo +bulk status:pending export | jq -r '.[].uuid' \
  | while IFS= read -r u; do
      task rc.confirmation=no "$u" annotate "swept in cleanup" </dev/null
      task rc.confirmation=no "$u" done </dev/null
    done
```

```sh
# Form B — one command per task
task project:foo +bulk status:pending export | jq -r '.[].uuid' \
  | xargs -I {} task rc.confirmation=no {} done
```

Prefer Form B when one command per task is enough. The skill's grant covers
exactly `xargs -I {} task …`, so it runs without a prompt. In the default
permission mode Claude Code asks for a `while` loop even when each command in it
is allowed, and `claude -p` refuses it (measured on 2.1.358).

**`task config` has the same confirmation hazard — and it's worse.**
`task config <name> <value>` prompts to confirm by default; non-interactively
(a script, this Bash tool, a hook, chezmoi) the un-answered prompt makes it
**exit 0 without writing the value**. The failure is invisible. The sharpest
bite is **declaring UDAs**:

```sh
# WRONG — exits 0 but the UDA is NOT written; next `task add foo ghid:1417`
# appends the literal "ghid:1417" to the description instead of setting the UDA
task config uda.ghid.type numeric

# RIGHT — rc.confirmation=no makes the write happen; </dev/null guards stdin
task rc.confirmation=no config uda.ghid.type numeric </dev/null
task rc.confirmation=no config uda.ghid.label "GH Issue" </dev/null
```

Verify the write landed rather than trusting the exit code:

```sh
task _udas | grep -qx ghid && echo "declared" || echo "MISSING — config did not persist"
```

### Rule 3 — Find tasks with `export | jq`, and mind the filter caveats

Prefer `task <filter> export | jq` over `task <filter> list`: `export` emits
`[]` and exits 0 on an empty result (parallel-safe), while `list` exits 1 —
which reads as a failure (and before Claude Code 2.1.161 cancelled the
other calls in a parallel batch).

- **Tasks without a project**: `task project: status:pending export`, or in jq
  `select(.project == null)`.

- **Escape `+` in `test()`** when matching a tag-style marker that lives in the
  **description text** (not a real tag):

  ```sh
  task status:pending export | jq -r '.[] | select(.description | test("\\+upstream_issue")) | .uuid'
  ```

- **Real taskwarrior tags** (set via `+tag` at creation, listed in `.tags`) filter
  through the CLI: `task +upstream_issue status:pending export`. Use underscores or
  camelCase in tag names, not hyphens: before Taskwarrior 3.5 a hyphenated tag
  silently never lands.

### Rule 4 — Annotate before `done`, not after

Once a task is `completed` its `id` becomes 0 and `task <id>` no longer addresses
it (only the UUID does). Add annotations **before** closing so the annotate/done
workflow stays uniform and the annotation lands on the still-pending task that
`task <id> info` shows.

Form A shows the order: `annotate`, then `done`.

### Report

After the pass, re-query and report what actually changed — never trust the loop
count. For a close sweep, confirm the pending count dropped by the expected
amount and no stray tasks were touched:

```sh
task status:pending count
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Snapshot a set as UUIDs | `task <filter> export \| jq -r '.[] \| .uuid'` |
| Bulk close | `task <filter> export \| jq -r '.[].uuid' \| xargs -I {} task rc.confirmation=no {} done` |
| UUID of just-added task | `task +LATEST uuids` |
| UUID of a known numeric id | `task _get <id>.uuid` |
| Tasks without a project | `task project: status:pending export \| jq -r '.[].uuid'` |
| Description-text marker (escape `+`) | `task status:pending export \| jq -r '.[] \| select(.description \| test("\\+marker")) \| .uuid'` |
| Declare a UDA non-interactively | `task rc.confirmation=no config uda.<name>.type <type> </dev/null` |
| Verify a UDA landed | `task _udas \| grep -qx <name>` |

## Quick Reference

| Foot-gun | Symptom | Fix |
|----------|---------|-----|
| Numeric IDs renumber at the next report after a `done` | Closes the wrong tasks | Address by **UUID**; resolve at read time |
| `+LATEST _get uuid` returns empty | Captures nothing (exit 0); next op no-ops/misfires | `task +LATEST uuids` |
| `for u in $UUIDS` in zsh | One iteration, nothing closed | `while IFS= read -r u` or `xargs -I {}` |
| A prompting command reads the `while read` input | Every other UUID swallowed, nothing deleted | `rc.confirmation=no` and `</dev/null` |
| `task config` prompts, exits 0 without writing | UDA silently not declared; value lands in description text | `rc.confirmation=no ... </dev/null`; verify with `task _udas` |
| Annotating after `done` | `id` is 0; `task <id>` can't address it | Annotate **before** `done` |

## Related

- `/taskwarrior:task-done` — close one task with a landing commit (single-task path)
- `/taskwarrior:task-reconcile` — close tasks whose linked GitHub issue/PR closed (bulk, but GitHub-driven)
- `/taskwarrior:task-status` — read-only consolidated queue report
- `/taskwarrior:task-add` — file a single linked task (the `+LATEST uuids` capture pattern originates here)
- `.claude/rules/parallel-safe-queries.md` — the `export | jq` (exit-0-on-empty) idiom
