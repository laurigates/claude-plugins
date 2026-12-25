# Merge Shepherd: an Ordered PR List, Merged by a Script

Detail for [the Merge shepherd section of SKILL.md](../SKILL.md#merge-shepherd).
Open it before merging more than one already-verified PR in sequence.

## Why a script, not an agent

The loop is mechanical: update the branch, wait for CI, run the §6 guard, merge
pinned to the head, fetch. Two ad-hoc workflow runs wrote it as agent prose
instead, spending six shepherd agents on 55 PRs across 16 repositories. Each
agent re-derived the loop and the guard from prose, and one run's merge step
omitted `--match-head-commit` entirely. `scripts/merge-chain.sh` runs the
loop the same way every time, and an agent is spent only where judgement is
needed: a conflict or a red check.

## Run it

```bash
REVIEW_TS=2026-10-27T08:00:00Z   # when the last verification of these PRs ended, UTC
bash "${CLAUDE_SKILL_DIR}/scripts/merge-chain.sh" --repo OWNER/REPO --prs 219,220,227 --review-ts "$REVIEW_TS"
```

| Flag | Meaning |
|---|---|
| `--prs` | Merge order. Put a PR that changes a bot which writes to PR branches **last** (§6). |
| `--review-ts` | Required. Any commit newer than this is unreviewed and stops the PR, except a merge commit GitHub made through `update-branch`: two or more parents **and** committer `noreply@github.com`. The subject line does not count, and a merge commit anyone else pushed is unreviewed like any other commit. |
| `--method` | Overrides the method for every PR. Without it, each PR takes the `METHOD=` that `plugins/git-plugin/scripts/pr-merge-method.py` prints after `update-branch`: a branch that gained a merge commit squashes, and one that needed no update follows the rest of the rule table. |
| `--timeout` | Per-PR budget for CI to settle, in seconds (default 1800). |
| `--fetch-dir` | A clone to `git fetch origin` after each merge, so a conflict agent starts from current `main`. |
| `--include-bot-deps` | [Bulk-merge dependency PRs](#bulk-merge-dependency-prs). |
| `--rerun-refused N` | Re-run jobs that never started, at most N times per PR (default 0). Use it once the block is lifted; under a live billing or budget block the new attempt is refused too. |
| `--advisory-check NAME` | A check whose verdict does not count, by exact name; repeatable. [Advisory checks](#advisory-checks). |
| `--no-update-branch` | Skip the first `update-branch`, so CI does not start again on every PR. Only for PRs whose combined tree you already tested (a trial merge of all of them plus the affected suites): each one merges on checks that ran against an older base. A PR that GitHub reports `BEHIND` is updated anyway, because its base requires up-to-date branches. |

Per PR the script reads state and author, runs `gh pr update-branch`, waits
for the head to move off the pre-update head (unless gh reported the branch
already up-to-date), waits until every check on the head has completed and two reads agree, reads
`mergeStateStatus` (§4), applies the §6 guard (no late commit other than
GitHub's own update-branch merges, and the head unchanged since CI settled), resolves the merge method, and merges
with `--match-head-commit` and the **full 40-character** head SHA. GitHub rejects a
short SHA ("Could not coerce value to GitObjectID"). It then reads the state
back and requires `MERGED`.

Several repositories in one sweep: one `merge-chain.sh` invocation per
repository, run as background Bash. Do not dispatch one agent per repository.

## Advisory checks

`--advisory-check "<name>"` is for a check that is not required and gave no
verdict, such as an AI review job that timed out. Read its log first: a review
that did find something is not advisory (`github-actions-plugin:ai-review-max-turns`).
Take the name from `gh pr checks <n> --json name`; it must match exactly.

While that check is red or pending, the script neither stops on it nor waits for
it, and lists it in the PR's `ADVISORY=` line. Every other check is judged as usual.

- **`UNSTABLE` still stops on another red run.** A push run and a pull_request run
  of one workflow share a check name, and the older one can be red behind a newer
  green one. The script cannot tell that from a superseded run, so either stops the
  PR as `CI_RED` with `REASON=unstable: a run hidden by a newer one is red: <names>`.
  Re-run that check, or judge it and merge by hand (SKILL.md §4).
- **A pending advisory check is waited for while it is the only check registered**,
  because the others may not have registered yet. Once another check has
  completed, the merge may come before a non-required check that registers later;
  without the flag, the pending check would have held the wait open.

The script asks GitHub whether the check is required for the PR. If it is, or if
that cannot be determined, the check blocks as it would without the flag, and
`ADVISORY_BLOCKING=` gives the reason.

## Bulk-merge dependency PRs

Add `--include-bot-deps` to merge listed Renovate PRs, which the script skips
otherwise:

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/merge-chain.sh" --repo OWNER/REPO --prs 41,42,57 --review-ts 2026-12-23T09:00:00Z --include-bot-deps
```

A ruleset that requires up-to-date branches leaves every sibling `BEHIND` after
each merge. The chain updates one PR, waits for its CI and merges it before it
updates the next, so no update is wasted. Run one invocation per repository,
in the background; the repositories do not wait for each other.

With the flag, a Renovate or Dependabot PR that ends `CONFLICT`, `CI_RED` or
`GUARD_LATE_COMMIT` is listed in `LEFT_OPEN=` and the chain goes on. A listed PR whose
base is that branch is `SKIPPED` with `REASON=base_left_open`. `REFUSED`,
`DENIED` and `ERROR` still stop it, and so does any status of an ordinary PR. Renovate
rebases its own conflicting PRs, so re-run the list later instead of
dispatching an agent. A `GUARD_LATE_COMMIT` here usually means Renovate
rebased or bumped the PR after your review: read the new diff, then re-run
with a new `--review-ts`.

## No `gh` (cloud session)

In a Claude Code cloud session the GitHub proxy refuses GraphQL and passes
REST. `gh pr view`, `gh pr update-branch`, `gh pr merge` and the §6 guard's
commit query all use GraphQL, so the script cannot run there. It probes once
before touching any PR and stops with `STATUS=ERROR`, `TYPE=CLOUD_RESTRICTED`
and every PR in `REMAINING=`. Re-running does not help; `session-survey.sh`
reports the same condition as `GH_FAIL_REASON=cloud-restricted`.

Merge the list through the GitHub MCP tools instead, one PR at a time in
`--prs` order (laurigates/comfyui-nodes, 2026-11-20: 10 PRs, each landing about
a minute after its required check finished):

1. Read the head SHA (`mcp__github__pull_request_read`, or REST
   `gh api repos/OWNER/REPO/pulls/N --jq .head.sha`).
2. `mcp__github__update_pull_request_branch` with `expectedHeadSha` set to that
   SHA, so a push since the read is refused instead of merged.
3. `mcp__github__enable_pr_auto_merge` with `mergeMethod` from
   `pr-merge-method.py`'s rule table. The tool does nothing when the PR is
   already mergeable (clean status); merge that PR with
   `mcp__github__merge_pull_request` instead, with `expectedHeadSha` set to
   the head SHA read after step 2.
4. Block until it lands: poll `git ls-remote origin refs/heads/main` every 10 s
   until the SHA changes from the previous merge's. There is no `gh pr checks`
   or `gh run watch` to block on, and polling `pull_request_read` adds every
   response to the context.

Gaps against `merge-chain.sh` (from that one run; unverified whether they
bite in practice):

| Gap | Effect | Partial cover |
|---|---|---|
| No §6 guard | Nothing checks for a commit pushed after review before auto-merge fires | The §6 REST commit read in the code block after this table, run before step 3. A push after that read still lands |
| A red required check | Auto-merge keeps waiting; the `ls-remote` wait times out without naming the check | The REST check-run and commit-status reads in the code block after this table, run on timeout |
| Update adds a merge commit | A multi-commit PR that would rebase becomes merge-synced, so the rule table squashes it | None needed: squash is the rule table's answer for a merge-synced branch. Choose `mergeMethod` after step 2, not before |

All three reads go through REST, which the proxy passes, and page with
`--paginate` (`--jq` runs on each page). The commits endpoint lists oldest
first, so without it a PR over 100 commits drops the newest ones, the late
pushes §6 exists for; it stops at 250 commits even when paged. The §6 read must
print nothing; it applies the script's exemption (two or more parents and
committer `noreply@github.com`). The check-run read also lists runs a newer run
of the same check superseded; only the latest run per name counts. A required
check reported through the commit statuses API is not a check run, so the third
read lists those:

```bash
gh api --paginate 'repos/OWNER/REPO/pulls/N/commits?per_page=100' --jq '.[] | select(.commit.committer.date > "REVIEW_TS") | select((.parents | length) < 2 or .commit.committer.email != "noreply@github.com") | "\(.sha[0:8]) \(.commit.message | split("\n")[0])"'
gh api --paginate 'repos/OWNER/REPO/commits/HEAD_SHA/check-runs?per_page=100' --jq '.check_runs[] | select(.status == "completed" and (.conclusion as $c | ["success", "neutral", "skipped"] | index($c) | not)) | .name'
gh api --paginate 'repos/OWNER/REPO/commits/HEAD_SHA/status?per_page=100' --jq '.statuses[] | select(.state != "success") | "\(.context) \(.state)"'
```

## Read the result

Each PR gets an `=== PR <n> ===` section with `STATUS=` and, unless this
script merged it, `REASON=`. The closing `=== MERGE CHAIN ===` section follows the
structured-output contract (`STATUS=OK|WARN|ERROR`, `REASON=`, `ISSUES:`) and
carries `REMAINING=`, the PRs still to merge, with the stopped PR first.

| `STATUS=` | Chain | What to do |
|---|---|---|
| `MERGED` | continues | Nothing. `REASON=auto-merge: …` means the PR had auto-merge enabled and GitHub merged it during the CI wait, so the §6 guard never ran on it; read its commits if a branch-writing bot could have pushed after your review. A PR merged during the wait **without** auto-merge is `SKIPPED` (`already_merged`). |
| `SKIPPED` | continues | Already merged or closed, a draft, release-please, Renovate without `--include-bot-deps`, or a non-self non-bot author. A release-please PR merges via `git-plugin:release-please-pr-workflow`. A stranger's PR is a review, not a merge: `git-plugin:external-pr-trust`. `REASON=base_is_upstream_pr_head` means `--repo` is a fork and the PR's base is the head of the open upstream PR it names, so merging would push into that PR: [fork-upstream-base.md](fork-upstream-base.md). |
| `CONFLICT` | stops (continues for a dependency PR with `--include-bot-deps`) | Dispatch one agent for this PR: [Dispatch only on CONFLICT or CI_RED](#dispatch-only-on-conflict-or-ci_red). |
| `CI_RED` | stops (same exception) | Dispatch one agent for this PR: [Dispatch only on CONFLICT or CI_RED](#dispatch-only-on-conflict-or-ci_red). `REASON=check_failed: <names>`, `ci_timeout`, `unstable` (§4: merging over red needs both checks; a red check that gave no verdict: [Advisory checks](#advisory-checks)), or `still_behind`. |
| `GUARD_LATE_COMMIT` | stops (same exception) | A commit landed after your review, or the head moved after CI settled. Read the commits it names, and verify or revert them, before resuming. Recovery if any already merged: [serial-merge-chain.md](serial-merge-chain.md). |
| `REFUSED` | stops | Every failed check is a job that ran zero steps, so nothing about the PR failed; `REASON=job_never_ran:` quotes GitHub's annotation. No agent. Clear the cause (`github-actions-plugin:actions-billing-usage`), then re-run with `--rerun-refused 1`. |
| `DENIED` | stops | A 403 or branch protection refused the update or merge. Report it and stop: [Denials](#denials). |
| `ERROR` | stops | Fail-closed: a read failed, a state was unexpected, or a merge error was unclassified. Fix the cause named in `REASON=`. Never treat it as clean. `head_not_updated` means `update-branch` reported an update but the head never moved within `--timeout`; check the PR's head on GitHub before re-running. |

## Dispatch only on CONFLICT or CI_RED

1. Dispatch **one** agent, for the stopped PR only. Give it the PR number, the
   `REASON=` line, and the project's conflict rules (a path-scoped rule in that
   repository, if it has one, such as union-merging append-only tables or
   regenerating build output). It brings the branch up to date by merging
   `main` into it and pushes a plain commit: never rebase, amend, or
   force-push. Resolve conflicts with `git-plugin:git-conflicts`; repair a red
   check with `git-plugin:git-fix-pr`.
2. **The resolution is unreviewed code.** Before the chain resumes, route the
   branch through `workflow-orchestration-plugin:workflow-implement-verify`'s
   `repair-round` template, one unit, with a fresh verifier. Its finding names
   the resolution commit. Do not let the script merge an unverified fix. The
   §6 guard refuses it on a re-run with the old `--review-ts`: the agent's
   merge of `main` is a two-parent commit, but its committer is the agent, not
   GitHub, so it is not exempt. That stop is the backstop, not the review.
3. Re-run the script with `--prs` set to `REMAINING=` and a new `--review-ts`
   taken when that verification ended.

The other stopping statuses do not get an agent. `GUARD_LATE_COMMIT` needs a
reviewer, and `DENIED` and `REFUSED` need the user.

## Clean up after merging

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/cleanup-merged.sh" --root <clone> --prs 219,220
bash "${CLAUDE_SKILL_DIR}/scripts/cleanup-merged.sh" --root <clone> --prs 219,220 --apply
```

The first call is a dry run. For each PR that reads `MERGED`, the second removes
the worktrees on its head branch (or detached at its head commit) with
`git worktree remove`, never `--force`, and deletes the local branch only when its
tip is the PR's head commit or an ancestor of it. `BRANCH_SHA=` is the deleted tip:
`git branch <name> <sha>` restores it.

Everything else is `KEPT` with a reason. Report those rows; do not force them.

| Reason | What it means |
|---|---|
| `nested_repo` | Another worktree or git repository is inside it. `git worktree remove` deletes an ignored one without a word, even a locked one |
| `ignored` | An ignored file is neither build output (by name) nor identical in the main checkout, such as an edited `.env`. Once the user has looked at it, `git worktree remove <path>` by hand is enough |
| `dirty` | Changed or untracked files, or edits hidden by assume-unchanged or skip-worktree |
| `in_use` | A process or the caller works in it, or a rebase, merge or bisect is in progress |
| `moved` | The branch has commits the PR does not |
| `protected` | A long-lived branch: the default branch, the PR's base, a common name (`develop`, `staging`, `release/*`), or one that another PR was merged into, so the parent of a stack is kept too |
| `locked`, `main_checkout`, `not_merged`, `head_unavailable`, `missing`, `git_refused` | As named; the reason line has the detail |

Read the dry run for `WORKTREE_REFLOG_ONLY=` too: those commits are named only by the
worktree's own reflog, which goes with it. `BRANCH_STASHES=` counts stashes made on
the branch; they stay in the clone.

Then bring the default branch up to date where it is checked out:
`git -C <clone> pull --ff-only`.

## Denials

The rule, verbatim from the workflow runs this script replaces:

> If a permission or classifier denial blocks a merge command, do NOT retry it
> or route around it. Mark the PR blocked with reason 'permission denied', and
> still prepare the PRs after it (refresh, CI) as far as possible without
> merging them.

The script keeps the first half: it never retries a denied merge and never
passes `--admin`. It does not prepare the later PRs. A denial stops the chain
like every other stopping status, because a later PR may depend on the denied
one, and `REMAINING=` lists them so a re-run can pick them up once the denial
is resolved.

The PreToolUse `external-pr-merge-guard` hook reads `--repo` and `--prs` from
the command and checks every listed PR's author before the script runs, so pass
the numbers as literals; a list it cannot read is denied. Spell the script path
as an absolute path, `~/…`, `$HOME/…` or
`"${CLAUDE_SKILL_DIR}/scripts/merge-chain.sh"`; the hook resolves no other
variable, quoted or not, so `$S/merge-chain.sh` and `"$S/merge-chain.sh"` are denied. The script repeats the
check inside as a second layer, failing closed: it merges only PRs authored by
the authenticated user (`gh api user`) or by a bot, skips a PR whose author
login cannot be read, and stops before touching any PR when its own login
cannot be read. The
`check-pr-merge-method` hook is blind to it for the same reason, so the script
asks `pr-merge-method.py` for the method itself unless `--method` is passed.
