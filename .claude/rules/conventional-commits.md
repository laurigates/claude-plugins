---
created: 2026-02-14
modified: 2026-10-26
reviewed: 2026-08-07
---

# Conventional Commits Standards

Commit messages **and PR titles** follow `<type>(<scope>): <subject>`. This is
not cosmetic: release-please parses them to decide version bumps, and a
**squash-merge lands the PR title** — not the individual commit subjects — as
the commit message on `main`. So a non-conventional PR title silently breaks
release automation even when every commit inside it was perfectly formatted.

Subjects are imperative, lowercase after the colon, no trailing period.

## Types and the bump each triggers

| Type | Use case | release-please bump |
|------|----------|---------------------|
| `feat` | New feature | **Minor** |
| `fix` | Bug fix | **Patch** |
| `perf` | Performance improvement | **Patch** |
| `refactor` | Code restructure, no behaviour change | None |
| `docs` | Documentation only | None |
| `test` | Test changes | None |
| `ci` | CI/CD configuration | None |
| `build` | Build system or dependencies | None |
| `chore` | Maintenance, tooling | None |
| `revert` | Revert a previous commit | Varies with the reverted type |

A `!` before the colon (`feat(api)!: redesign endpoints`) or a
`BREAKING CHANGE:` footer forces a **major** bump regardless of type.

## Scope is a label; the files touched decide what releases

Three inputs, routinely conflated:

| Input | Decides |
|-------|---------|
| Commit **type** (`feat`, `fix`, …) | the bump **size** |
| **Files touched** | **which packages** bump |
| **Scope** | the changelog label — nothing else |

`release-please-config.json` is a 44-package manifest keyed by plugin
directory, so a commit is routed to **every package whose directory it
touches**. A scope matching no package does *not* suppress the release:

| Commit | Released |
|--------|----------|
| `fix(testing-plugin): …` (#2196) | code-quality-plugin, documentation-plugin, testing-plugin — patch |
| `feat(scripts): …` (#2254) | comfyui-plugin, migration-patterns-plugin, testing-plugin — minor |
| `feat(repo): …` (#1971) | all five plugin dirs it touched — minor |

Still write the scope as the plugin directory name: it is what readers see, and
a wrong one mislabels every package the commit touched (`code-quality-plugin`
1.22.1 carries `**testing-plugin:**`). But do not rely on it to *contain* a
release. To keep a plugin unpublished, change no files under its directory, or
use a type that does not bump.

## Merge method decides which text is parsed

Rebase is the default; a PR squashes when the decision rule in
`git-plugin/skills/github-pr-title/merge-strategies.md` gives a reason
(one commit, merge commits, fixups or churn, a single concern, an in-PR
correction, a bot or release PR).

| Method | release-please reads | PR title | PR body |
|--------|---------------------|----------|---------|
| Squash | One commit: title as subject, the branch commits' messages as body (this repo's `squash_merge_commit_message` is `COMMIT_MESSAGES`) | Decides the bump | Ignored here; parsed on `PR_BODY` repos, where `BREAKING CHANGE:`, `Release-As:`, and footer lines like `fix(x): …` all take effect |
| Rebase | Every branch commit individually | Ignored | Ignored |

So every commit on a PR branch must be conventional and correctly scoped (it
lands as-is under rebase), the PR title must be too (it lands under squash),
and the PR body is written as a commit body (prose + footers, no checklists).
This repo squashes with `COMMIT_MESSAGES`, set in laurigates/gitops `main.tf`
for every release-please repo; laurigates/gitops#318 moves it to `PR_BODY`
once release-please-action ships the fix for laurigates/.github#40, and the
body then lands verbatim. Details, the repo settings, and post-merge repair
are in the same file.

## Issue references

**Closing keywords go in the PR body, never in a commit message.** GitHub
closes an issue when a commit carrying `close`/`fix`/`resolve` (any form) plus
a reference lands on `main`, whatever the PR body says, and under
`COMMIT_MESSAGES` squash every branch commit message lands in the squash body
(#3801 closed that way under a `Refs` PR body).

| Where | Keyword | Effect |
|-------|---------|--------|
| Commit message | `Refs #N` | Links without closing |
| PR body | `Fixes #N` (bugs) / `Closes #N` (features) | Closes the issue when the PR merges |

The `no-closing-keywords` commit-msg hook (laurigates/.github, wired in
`.pre-commit-config.yaml`) rejects a closing keyword in a commit message, and
`enforce-conventional-commits.yml` fails a PR whose commits carry one.

## Related

- `git-plugin:git-commit-workflow` — staging, composing a message, repairing a wrong one
- `git-plugin:github-pr-title` — PR-title checklist and repair
- `git-plugin:git-commit-trailers` — `BREAKING CHANGE`, `Co-authored-by`, `Signed-off-by`
- `git-plugin:release-please-configuration` — adding a package so a new scope can release
