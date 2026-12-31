---
name: workflow-implement-verify
description: Workflow templates for 2–5 worktree implementers, each freshly verified and repaired once. Use when asked to implement several issues, a spec or milestones in parallel, or repair branches.
user-invocable: false
allowed-tools: Bash(gh issue view *), Bash(gh pr *), Bash(git fetch *), Bash(git diff *), Bash(git merge-base *), Bash(git rev-parse *), Bash(git worktree *), Bash(bash ${CLAUDE_SKILL_DIR}/scripts/land-held.sh *), Read, TodoWrite
model: opus
created: 2026-10-26
modified: 2026-12-29
reviewed: 2026-12-23
---

# Implement, Verify, Repair

Two `Workflow` templates for the most common multi-agent job: change code on
several branches at once, and do not trust any of it until an agent that did not
write it has checked it.

| Template | Input | Output |
|---|---|---|
| `implement-verify` | units of work (issues, tasks, work packages) | verified branches, opened as PRs |
| `repair-round` | existing branches plus the findings to close on each | verified repair commits, pushed to those branches |

Both share one Verify/Repair stage, byte-identical between the two files. A
`FIX_NEEDED` row from `implement-verify` is a valid `repair-round` unit
(`{ ...row, findings: verdict.new_defects }`), so a second round is a second
run, not a bigger loop.

The measurements behind the design are in [references/provenance.md](references/provenance.md).

## When to Use This Skill

| Use this skill when… | Use instead… |
|---|---|
| 2–5 units with known scope, each needing an independent check | One unit: implement it and dispatch one verifier by hand |
| Branches already exist and a verifier or review listed what to fix | Nobody has looked for the defects yet: `agent-patterns-plugin:adversarial-review` |
| Issues that may overlap and need partitioning first | `git-plugin:git-issue --parallel` (`issue-group-wave`), then this template per group set |
| Several waves that depend on each other's merged results | `workflow-wave-dispatch` schedules the waves; run this template once per wave with `base` set |
| Merging the resulting PRs | `git-plugin:git-merge-hazards` — neither template merges |

## Inputs

Shared `args` (both templates):

| Field | Meaning | Default |
|---|---|---|
| `repo` | `owner/name` | — |
| `root` | absolute path of the main checkout; agents never edit it | — |
| `base` | diff and branch base | `origin/main` |
| `gates` | commands every unit must pass | `[]` |
| `setup` | worktree bootstrap commands (lockfile install, …) | `[]` |
| `skills`, `decisions`, `contract` | skills to name, user decisions to relay verbatim, a binding design doc path | — |
| `trailer` | lines every commit message must end with (session-specific, so the caller supplies it) | none |
| `issueRead` | how implementers and verifiers read an issue and its comments | `gh issue view <n> --comments` |
| `repairRounds` | `1` or `0`. A second round is a separate `repair-round` run | `1` |
| `pr.followupsTracker` | `owner/repo#N`, the issue where you record post-merge checks before the run. The verifier accepts `Closes #n` with a check recorded there still open, and the author ends `pr_body` with `Post-merge checks: <tracker>`. Another shape aborts | none |
| `land` | `implement-verify`: `pr` or `local`; `repair-round`: `push` or `local` | `pr` / `push` |

`implement-verify` units: `{ id, issues: [n], branch, brief, owns: [globs], gates, tier: opus|sonnet|haiku, labels, repo?, root?, base?, setup? }`,
or `issues: [n, …]` as shorthand for one unit per issue. `pr: { assignee, labels, footer, followupsTracker }` sets PR metadata.
A `sonnet` or `haiku` implementer is acceptable only because an opus verifier follows it.

A unit may name its own repository with `repo` (`owner/name`) and `root` (absolute clone path),
both or neither, so one run of either template can span several repositories. Inheritance and
worktrees: [references/multi-repo.md](references/multi-repo.md).

`repair-round` units: `{ id, branch, findings: [{ id?, severity, where?, text | problem, fix? }], brief?, issues?, gates?, labels?, repo?, root?, base?, setup?, fix? }`.
`fix` is a held row's report; with it `findings` may be empty: [Refused units](references/landing.md#refused-units).

Without the `gh` CLI (a cloud session), pass the GitHub MCP wording, such as
`issueRead: 'mcp__github__issue_read, methods get and get_comments'`, and `land: 'local'`; the main
session then pushes and opens the PRs ([references/landing.md](references/landing.md#sessions-without-the-gh-cli)).

## Result rows

| Status | Meaning | Landed |
|---|---|---|
| `PASS` | verifier passed it first time | yes |
| `REPAIRED_PASS` | one repair, then a fresh re-verify passed it | yes |
| `HELD_PR_BODY` | `implement-verify` only: passed, but the clearing verdict lists a defect whose `where` starts with the PR body (`pr_body`, `PR body`, `PR description`; not a pr-body file path); fix the body, then [`land-held.sh`](references/landing.md#held-units) | no |
| `FIX_NEEDED` | still failing after the allowed rounds; feed it to `repair-round` | no |
| `REJECTED` | verifier judged the approach wrong; a human decides | no |
| `UNVERIFIED` | no verifier answer or no matching SHA | no |
| `NO_CHANGE` | already correct at `base`, with evidence | no |
| `BLOCKED` / `FAILED` | the author could not proceed (including a repairer that found the branch's PR already merged or closed), or returned nothing | no |

Every repair brief reads the branch's PR state first (`gh pr list --head <branch> --state all`).
In `repair-round` the branch already has a PR, which can merge while its verifier runs.
In `implement-verify` no PR exists before finalise, so the check fires only on a reused branch name.
Which entries block the repair, the ancestry test and the incident behind it:
[references/pr-state-check.md](references/pr-state-check.md).

The repair brief passes in the author's `pr_body`, drafted before any verifier ran, and asks for it
rewritten for the repaired branch; the rewrite replaces it. A verifier reports a body claim the
branch contradicts with `where: "pr_body"`, which holds the unit (`HELD_PR_BODY`; #3650).
A defect only in the author's `followups` or `decisions_for_user` (`where: "author_report"`) is
reported but never repaired; a `fix-needed` for such defects alone becomes `pass`, noted in the
verdict's `overruled` (#4123).
`repair-round` treats `pr_body` as a note to append: [references/landing.md](references/landing.md).

Each row carries the author's report (`fix`, including `followups` and
`decisions_for_user`) and every verdict, so a re-dispatch starts from the state
packet rather than from memory (`.claude/rules/loop-integrity.md` Pillar 2).
The implement brief keeps `followups` to defects worth an issue: one 7-unit run without that
line returned 52, mostly pre-existing lint notes and restatements of the brief, and the next
run with it returned about 12.

Read every verdict's defect list before integrating, including on a `PASS`. A
verifier can pass the code and still report a defect outside it, such as an open
PR elsewhere that already carries the same fix. A gate on the status or on a
defect count misses that (2026-11-04: two duplicate PRs, named in a passing verdict).

## Landing the PRs

Finalise opens no PR for a held unit. Correct its PR body, or have the user accept a `FIX_NEEDED`
unit's defects, then run `bash "${CLAUDE_SKILL_DIR}/scripts/land-held.sh" <run-id> --units a,b --bodies <dir>`
(a dry run until `--apply`). Details and merge order (trial-integrate, then one PR at a time):
[references/landing.md](references/landing.md).

## Workflow harness (template)

`workflows/implement-verify.workflow.js` and `workflows/repair-round.workflow.js` ship beside
this skill. **Each is a TEMPLATE to adapt, not a script to run verbatim.**

**Adapt freely:** the agent prompts, the per-project gates and bootstrap, the implementer tier,
`MAX_UNITS` and `FLOOR`, the PR metadata, and which repositories the units target.

**Agent budget:** 1 + 4 x units — the finalise agent is counted; per unit, an author, a verifier, and on `fix-needed` a repairer and a re-verifier. At the cap of 5 units the worst case is 21.

**Preserve across any adaptation:** (a) the loop bound is the caller's `units`, cut by
`UNITS.slice(0, 5)` in the fan-out after an explicit over-cap abort, never a prose "for each" and
never a silent truncation; (b) the closed `pass | fix-needed | reject` verdict, with a null
verdict mapped to `UNVERIFIED` and never landed, and `reject` never auto-repaired; (c) the
verifier is a fresh agent working from refs, never the author; (d) the Verify/Repair region is
byte-identical in both files (`scripts/tests/test-templates.sh`); (e) Finalise is the only
barrier, because push order on one remote needs every unit's final verdict; (f) a unit in another
repository gets its prompts, worktrees and landing from its own `repo` and `root`, never the
run's (the two-repository scenarios in `scripts/tests/run-template.mjs`).

Never `Workflow({resumeFromRunId})` to retry a few failed worktree agents — a resume re-runs
agents that already succeeded and opens duplicate PRs (#1868). Re-dispatch the failed units fresh
and sequentially after checking `gh pr list --head <branch> --state all --json number,state`.

Push, PR creation, and GitHub mutations happen **only** in the single sequential finalise stage,
never inside a fanned-out agent.

**Skip the harness when:** there is one unit, or the work is a docs-only edit with no gate to
re-run.

## Related

- `git-plugin:git-issue` — `issue-group-wave` partitions overlapping issues before this runs
- `workflow-wave-dispatch` — ordering several runs whose bases depend on earlier merges
- `agent-patterns-plugin:execution-grounded-review`, `agent-patterns-plugin:adversarial-review` — what the verifier prompt asks for
- `agent-patterns-plugin:parallel-agent-dispatch` — worktree hazards and the resume rule
- `workflow-scale-budget` — sizing a run before it starts
