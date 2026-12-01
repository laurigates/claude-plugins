# Parallel-Safe Queries: verification and scope

The always-loaded rule [`.claude/rules/parallel-safe-queries.md`](../../.claude/rules/parallel-safe-queries.md)
states the rule and the prefer/over table. This page holds the full 2.1.128
scope note, the verification recipe for skill authors, and why the rule lives
in this repo, moved here verbatim on 2026-12-01 so they no longer load on
every turn.

## What 2.1.128 narrowed

> **Narrowed by 2.1.128.** A failing **read-only** command — the changelog
> names `grep`, `git diff`, and `ls` — no longer cancels sibling calls in a
> parallel batch. The strongest form of this rule's premise, below, now
> applies mainly to *application-level* exit-1-on-empty results (`task list`,
> `gh pr list`) rather than to a plain read command's failure in general. The
> changelog does not spell out the harness's exact scope of "read-only"
> detection beyond those three examples, so treat any other command as
> unverified and keep using the machine-readable variant as the safe default.

## Verification

When authoring a skill that runs queries in parallel, run the query
against an empty state and check the exit code:

```bash
# Should exit 0 even with no matching tasks
task status:pending export | jq '.[]'
echo "exit: $?"
```

If the exit code is non-zero, the command will cancel siblings. Switch
to the machine-readable variant.

## Why This Lives Here (for now)

This rule is broadly applicable across many plugins (taskwarrior, gh,
ripgrep, grep). It lives as a claude-plugins project rule first so the
claude-plugins skills that run queries in parallel can cite it while the
pattern is settled. Promote to a shared-rules section of a plugin if it
earns dedicated reference from more than a handful of skills.
