# Landing the PRs

Moved from `SKILL.md` to keep the body under the size WARN. Tests in
`scripts/tests/test-templates.sh` pin the trial-integration recipe here.

Neither template merges; land from the main session.

## Held units

`implement-verify`'s finalise opens PRs for `PASS` and `REPAIRED_PASS` rows only, and `repair-round`'s opens
none. `scripts/land-held.sh` opens the rest once a person has settled them, from the run id, the run's task output file, or the `result.json`
that `workflow-scale-budget`'s `workflow-run-report.sh` writes:

1. `land-held.sh <run-id> --units a,b --bodies <dir>` is a dry run (`SKILL.md` has the full path).
   It pushes nothing, prints one line per unit, and writes each unit's drafted PR body to
   `<dir>/<unit>.md`, with a copy in `<unit>.md.draft` that shows whether you edited it. It never
   overwrites an edited file.
2. Read the row's last `new_defects`, and correct the body file. The file is used exactly as written,
   so keep its `Fixes #n` lines, or remove one the defect says is wrong. Add the run's `pr.footer` here.
3. Repeat the command with `--apply`, plus `--label <name>` for each run-level `pr.labels` entry; the
   result holds only the unit's own labels.

| `ACTION` | Meaning |
|---|---|
| `would-open` / `opened` | ready in a dry run / pushed by SHA and opened in the unit's `repo` |
| `needs-body` | a PR body defect, and the body file is not edited; or the file was edited from another run's draft. `--apply` refuses both |
| `skipped` | a PR in any state already has this branch as head, so a second run is safe. A reused branch name is skipped too: push it and open its PR yourself after the ancestry test in [pr-state-check.md](pr-state-check.md) |
| `refused` | the verdict is `reject` or missing, the status is one that never lands, the branch moved, or the verdict was given on another commit or names none: see [Refused units](#refused-units). Or the row lacks a field, which `DETAIL` names |
| `failed` | the PR lookup, the push (never forced) or `gh pr create` failed; fix the cause and run it again |

A `FIX_NEEDED` unit lands only because it was named: ask the user first, and put the defects that
remain in its PR body.

### Refused units

Do not edit the result to get past a refusal. Pass the whole row to a `repair-round` run (rows of
several repositories can share one), then run `land-held.sh` on that run's id:

- To close its defects, the unit is `{ ...row, findings: <last verdict>.new_defects }`, also when
  `new_defects` is empty. The template adds whatever else held the row as findings, so the fixer and
  the verifier are told of it: `items_not_closed`, `claims_not_reproduced`, unmatched gates,
  surviving mutants and `sweep_gaps`.
- When only the check is missing (the branch moved, no verdict, no commit in the verdict), the unit is
  the row itself. With no `findings` field the branch is verified, and repaired only on `fix-needed`.
  The verdict must name a hexadecimal commit SHA; a pass that names a branch is `UNVERIFIED`.

Add `brief` or `issues`, which a row does not carry, so the verifier knows what the change must achieve.
The row's `fix` holds the PR title, body and issue links; the fixer rewrites the body, and the new row
keeps the rest. Leave `fix` out when the branch already has a PR: its body is then a note to append.
A `repair-round` row whose unit had no `fix` has no title, so `land-held.sh` refuses it: open that PR with
`gh pr create`. A `reject` is a person's decision, not a repair.

## Trial integration and merge order

**Trial-integrate the landable branches before the first merge.** A verifier and a PR's CI each see
one branch on the base, so units that pass alone can break each other at landing. Two branches
can conflict in a registration file every unit legitimately edits (`.pre-commit-config.yaml`,
`CLAUDE.md`), which `owns` globs do not prevent. Two can also merge cleanly and fail, as when one
unit's new check calls a helper another unit removed. Observed 2026-11-10: four of seven landable branches conflicted
with each other, and two more merged cleanly and then failed tests. In a throwaway worktree
(`git worktree add --detach <tmp> origin/main`), merge each landable branch in landing order with
`git -C <tmp> merge --no-ff --no-edit <branch>`, and stop at the first conflict with
`git -C <tmp> merge --abort`: a conflicted merge leaves modified files that the final remove
refuses without `--force`. Run the run's `gates` on the result, then `git worktree remove <tmp>`.

**When branches conflict or break together, stack them.** Merge the base into the first branch,
the first into the second, and so on, pushing each, so every PR's CI runs on the cumulative
content. Once a lower PR is squash-merged, the next one reads as conflicting, because its history
holds the same change as separate commits. Re-sync it with the no-force route for a stacked
base in `git-plugin:git-merge-hazards`, which decides whether `-X ours` is lossless before using
it: a bare `-X ours` drops any change main made to a line the branch also edited.

When the trial integration is clean, land one PR at a time:

1. Update the branch from main (`gh pr update-branch <n>`, or a rebase in its worktree) and
   confirm `git merge-base origin/main <head>` equals `git rev-parse origin/main`. Checks that
   ran on an older base say nothing about the merged result.
2. When main moved only by a release-please commit, confirm the update touched only release
   files: `git diff --name-only <old head> <updated head>` lists none of the files in
   `gh pr diff <n> --name-only`. Then merge on the required checks of the updated head.
3. After each merge, update the next PR from the new main and repeat from step 1.

For a cross-repository run, land each repository's PRs separately. Chains and
`merge-chain.sh`: `git-plugin:git-merge-hazards`. Update-branch versus rebase, and when a
stale base is safe to leave: `git-plugin:worktree-stale-base-merge`.

## Sessions without the `gh` CLI

A cloud session reaches GitHub through the GitHub MCP tools, not `gh`. Pass the tool wording
in `issueRead` instead of editing the shared region, and run with `land: 'local'`:

```js
args: {
  issueRead: 'mcp__github__issue_read with method get for the issue, then method get_comments',
  land: 'local',
  // repo, root, units, gates, trailer as usual
}
```

`land: 'local'` skips the finalise agent, whose brief runs `gh pr list` and `gh pr create`.
`land-held.sh` needs `gh` too. The main session then pushes each `finalisePlan` branch (it leaves out `HELD_PR_BODY` rows) with git and opens its PR through the MCP
tool (`mcp__github__create_pull_request`), using the row's `pr_title`, `pr_body`, `fixes` and
`refs`. `issueRead` covers issue reading only: the repair brief's PR-state read still names
`gh pr list`; in `implement-verify` no PR exists yet, so that read guards only a reused branch name.
Observed 2026-11-11: a 7-unit cloud run with the MCP wording and `land: 'local'` had every
implementer read its issues; the `gh` wording was not run in a cloud session.

## `pr_body` in `repair-round`

For a `repair-round` unit without `fix`, the value passed in is the first fixer's `pr_body`, which its brief never asks for, and finalise appends the rewrite to the existing PR as `pr_body_note`, so treat it as a note to append, not a whole PR body. With `fix` it is the whole body of a PR still to be opened, and nothing is appended. `repair-round` does not hold a unit over it; `land-held.sh` does.

Observed 2026-11-11: two repaired units' bodies kept pre-repair test counts (#3650), which is why a verifier holds a unit over a contradicted body claim.
