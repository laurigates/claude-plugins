# /taskwarrior:task-done - Reference

Batch-close guidance for the `task-done` skill.

## Bulk-close patterns

Closing many tasks in one pass has two silent foot-guns: numeric IDs that move, and loops that do not iterate. `taskwarrior-plugin:task-bulk-ops` carries the full rules for any batch operation.

### Use UUIDs

Numeric IDs are a display index over **pending** tasks. After a close, the next report or `export` (from the loop, a hook or another session) shifts every higher ID down, and a loop over numeric IDs then closes the wrong tasks with no error. UUIDs never change. The same applies to `annotate`, `modify` and `delete`.

### Feed them line by line

`for u in $UUIDS` runs once with all UUIDs in one string under zsh, which does not split unquoted variables, and closes nothing. Pipe the list into `xargs -I {}` or `while IFS= read -r u` instead. In a `while read` loop, redirect each command's stdin (`</dev/null`) and pass `rc.confirmation=no`, or a prompt reads the next UUID as its answer.

### Annotate before `done`, not after

Once `completed`, a task's `id` becomes 0 and `task <id>` no longer addresses it — only the UUID does. Annotate first to keep the UUID-or-ID workflow uniform.

### Finding tasks for the bulk close

Use `export | jq` (never `list` — it exits 1 on empty filters; see `.claude/rules/parallel-safe-queries.md`):

```sh
task status:pending project:myrepo +pr_ready export | jq -r '.[].uuid'

# Tasks with no project
task project: status:pending export | jq -r '.[].uuid'

# Substring matches on description (for markers that aren't real tags)
task status:pending export \
  | jq -r '.[] | select(.description | test("\\[triage\\]")) | .uuid'
```

### Canonical pattern

```sh
task status:pending project:myrepo +pr_ready export | jq -r '.[].uuid' \
  | xargs -I {} task rc.confirmation=no {} done
```
