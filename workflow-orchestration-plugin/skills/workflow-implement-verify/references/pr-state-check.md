# Repair PR-state check

Moved from `SKILL.md` to keep the body under the size WARN. The briefs that
apply this rule are in both `workflows/*.workflow.js` templates;
`scripts/tests/test-templates.sh` case 6 and `run-template.mjs` cases 14/14b pin it.

The list matches by branch name, not commits, so it holds every PR ever opened from that name:
an `OPEN` entry wins, and a `MERGED` or `CLOSED` entry counts only when its `headRefOid` and the
branch tip lie on one line of history (`git merge-base --is-ancestor`, both directions, after
`git fetch origin pull/<number>/head`, since a head pushed from another clone may be missing here).
An entry whose head cannot be fetched counts. Only when no entry is `OPEN`
and a `MERGED` or `CLOSED` entry counts does the repairer commit
nothing and return `blocked` with the PR in `blockers`, and the template skips the re-verify.
Both finalise briefs apply the same rule against `head_sha` before pushing.
The template stops and reports rather than opening a follow-up PR: to carry the findings forward,
pass them to the next run as a new unit cut from `base`. Observed 2026-11-10: a repairer told to
continue on a branch whose PR had merged found the remote branch deleted and opened a second PR.
