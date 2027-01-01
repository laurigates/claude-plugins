---
created: 2026-06-18
modified: 2026-12-29
reviewed: 2027-01-01
---

# PR-Branch Sync

Before building **further** on a branch that already has a PR — especially on an
*additional in-session request* that seems related to earlier work — confirm the
branch is still **live and in sync** with the remote. The failure this prevents:
a multi-request session keeps committing onto a PR branch after that branch's
reality changed underneath it.

Unscoped on purpose: the hazard fires on `git commit`/`git push`, which no
`paths:` glob can see. This is the *remote* sibling of
`agent-coworker-detection.md`: that rule asks "is another agent editing my
working tree?"; this one asks "did the branch I'm building on merge or drift?".

Run `git-plugin:git-pr-sync-check` (`/git:pr-sync-check`) before building on a
PR branch and act on its `VERDICT`; the skill holds the verdict-to-action table.
Two verdicts are hard stops: on `pr_merged`, branch off the updated default and
add no commits to the merged branch; on `behind`, reconcile before committing,
**except** after a rebase, where the remote commits are your own rewritten
history and a pull would re-introduce them.

A `--force-with-lease=<branch>:<sha>` push against the freshly-fetched tip
silences the hook's `behind` nudge; a bare `--force-with-lease` does not (#2672).
The three drifts, the guard trio (skill, `check-branch-sync-on-push.sh` hook,
SessionStart probe), the hook's opt-out variables, its mechanics
(refspec-destination parsing, the lease rule), the field-name discipline, the `/git:pr-watch` subscription path and why a skill body
recommends a gated sibling instead of delegating to it are in
[`docs/rules/pr-branch-sync.md`](../../docs/rules/pr-branch-sync.md).

## Related

- `.claude/rules/agent-coworker-detection.md` — local-checkout sibling (uncommitted-file collisions)
- `.claude/rules/gh-json-fields.md` — `state`/`mergedAt`/`statusCheckRollup`, the `merged`-field trap
- `.claude/rules/parallel-safe-queries.md` — `--json` + `jq`, exit-0-on-empty
- `git-plugin:git-pr-sync-check` — the advisory check and its `VERDICT` block
