---
created: 2026-04-24
modified: 2026-12-01
reviewed: 2026-09-16
---

# Parallel-Safe Queries

A query that **exits 1 on an empty result** reads as a failure. Before Claude
Code 2.1.161 it also cancelled every sibling call in the same parallel Bash
batch, with no error message.

Unscoped on purpose: the hazard fires on a query **command** in a parallel
batch, which no `paths:` glob can see (`.claude/rules/context-engineering.md`).

Since 2.1.161 a failed Bash command no longer cancels the other calls in its
batch. Shipped skills still run on older versions and in other harnesses, and
a non-zero exit still aborts a skill's `!` context command and a `set -e`
script, so default to the machine-readable variant.

## The Rule

> In a parallel Bash batch, always use the variant of a query command that
> emits empty-but-valid output and exits 0 — not the variant that exits 1
> when there is "nothing to report."

A zero-result `task list` looks identical to a failure, and on a version
before 2.1.161 the harness reaps the whole batch.

## The Pattern

| Prefer | Over | Why |
|--------|------|-----|
| `task <filter> export \| jq …` | `task <filter> list` | `list` exits 1 when the filter matches nothing |
| `gh pr list --json …`, `gh issue list --json …` | `gh pr list`, `gh issue list` | Both forms exit 0 with no matches, but the plain form prints nothing at all to a pipe; `--json` prints `[]` |
| `rg -q pattern; echo $?` (explicit) | `rg pattern` (bare) | `rg` exits 1 by design on no match; the explicit form says so |
| `grep -c … \|\| true` | bare `grep -c` on a possibly-empty input | `grep -c` prints `0` and exits 1 on no match. Not `\|\| echo 0`: grep already printed the `0`, so the output is two lines and `[ "$n" -eq 0 ]` fails |
| `find <path> -name …` | `ls <glob>` | `ls` fails when the glob matches nothing (zsh stops before running it) |

The common fix: pick the machine-readable variant (`--json`, `export`,
`--output=json`) and post-process with `jq`. Empty JSON (`[]` or `{}`) is
exit-0 and valid input for `jq`.

How to verify a query's empty-state exit code, the version history,
and why this rule lives here: [`docs/rules/parallel-safe-queries.md`](../../docs/rules/parallel-safe-queries.md).

## Related

- `agent-patterns-plugin:parallel-agent-dispatch` — the broader
  orchestrator contract that this rule slots into
