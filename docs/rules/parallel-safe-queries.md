# Parallel-Safe Queries: verification and scope

The always-loaded rule [`.claude/rules/parallel-safe-queries.md`](../../.claude/rules/parallel-safe-queries.md)
states the rule and the prefer/over table. This page holds the version
history, the verification recipe for skill authors, and why the rule lives
in this repo, moved here verbatim on 2026-12-01 so they no longer load on
every turn.

## What changed, by version

| Version | Changelog |
|---------|-----------|
| 2.1.128 | A failing read-only command (`grep`, `git diff`, `ls`) no longer cancels sibling calls |
| 2.1.161 | A failed Bash command no longer cancels other calls in the same batch; each tool returns its own result |

So on a current version the cost of a non-zero exit is a result that reads as
an error, not a lost batch.

## Verification

When authoring a skill that runs queries in parallel, run the query
against an empty state and check the exit code:

```bash
# Should exit 0 even with no matching tasks
task status:pending export | jq '.[]'
echo "exit: $?"
```

If the exit code is non-zero, an empty result reads as a failure. Switch
to the machine-readable variant.

## Why This Lives Here (for now)

This rule is broadly applicable across many plugins (taskwarrior, gh,
ripgrep, grep). It lives as a claude-plugins project rule first so the
claude-plugins skills that run queries in parallel can cite it while the
pattern is settled. Promote to a shared-rules section of a plugin if it
earns dedicated reference from more than a handful of skills.
