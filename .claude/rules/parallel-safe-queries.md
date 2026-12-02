---
created: 2026-04-24
modified: 2026-12-01
reviewed: 2026-09-16
---

# Parallel-Safe Queries

Commands that **exit 1 on empty result** silently cancel every sibling tool
call in the same parallel Bash batch. The failure is invisible — no error
message, no partial results, just missing tool outputs.

Unscoped on purpose: the hazard fires on a query **command** in a parallel
batch, which no `paths:` glob can see (`.claude/rules/context-engineering.md`).

Since 2.1.128 a failing read-only command (`grep`, `git diff`, `ls`) no longer
cancels its siblings; application-level exit-1-on-empty tools (`task list`,
`gh pr list`) still do. Any other command is unverified, so default to the
machine-readable variant.

## The Rule

> In a parallel Bash batch, always use the variant of a query command that
> emits empty-but-valid output and exits 0 — not the variant that exits 1
> when there is "nothing to report."

Parallel batches die at the first non-zero exit. A zero-result `task list`
or `gh pr list` looks identical to a failure, and the harness reaps the
whole batch.

## The Pattern

| Prefer | Over | Why the alternative was unsafe in parallel |
|--------|------|---------------------------------------|
| `task <filter> export \| jq …` | `task <filter> list` | `list` exits 1 when the filter matches nothing — application-level, unaffected by 2.1.128 |
| `gh pr list --json … \| jq …` | `gh pr list` with no matches | Exits 1 on empty; also sensitive to rate limits — application-level, unaffected by 2.1.128 |
| `gh issue list --json … \| jq …` | `gh issue list` when filter may be empty | Same class of empty-result exit code — application-level, unaffected by 2.1.128 |
| `rg -q pattern; echo $?` (explicit) | `rg pattern` (bare) | `rg` exits 1 by design when no matches; since 2.1.128 that no longer cancels siblings, but the explicit form is still the least-surprising one to read |
| `grep -c … \|\| echo 0` | bare `grep -c` on a possibly-empty input | `grep` exits 1 on no match; since 2.1.128 that no longer cancels siblings — kept here because `\|\| echo 0` is still the simplest way to get a clean `0` instead of a bare non-zero exit |
| `find <path> -name …` | `ls <glob>` | `ls` fails on missing glob expansion; since 2.1.128 `ls`'s failure no longer cancels siblings, but `find` still avoids the failure outright |

The common fix: pick the machine-readable variant (`--json`, `export`,
`--output=json`) and post-process with `jq`. Empty JSON (`[]` or `{}`) is
exit-0 and valid input for `jq`.

How to verify a query's empty-state exit code, the full 2.1.128 scope note,
and why this rule lives here: [`docs/rules/parallel-safe-queries.md`](../../docs/rules/parallel-safe-queries.md).

## Related

- `agent-patterns-plugin:parallel-agent-dispatch` — the broader
  orchestrator contract that this rule slots into
