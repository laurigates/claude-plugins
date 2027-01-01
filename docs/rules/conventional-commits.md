# Conventional Commits: release-routing incidents and squash settings

The always-loaded rule [`.claude/rules/conventional-commits.md`](../../.claude/rules/conventional-commits.md)
keeps the format, the type-to-bump table, the scope-versus-files invariant, the
merge-method table and the closing-keyword rule. This page holds the incidents
behind the scope invariant and the squash-setting status, moved here verbatim
on 2026-12-29 so they no longer load on every turn.

## A scope matching no package does not suppress the release

`release-please-config.json` routes a commit to every package whose directory
it touches, whatever the scope says:

| Commit | Released |
|--------|----------|
| `fix(testing-plugin): …` (#2196) | code-quality-plugin, documentation-plugin, testing-plugin — patch |
| `feat(scripts): …` (#2254) | comfyui-plugin, migration-patterns-plugin, testing-plugin — minor |
| `feat(repo): …` (#1971) | all five plugin dirs it touched — minor |

A wrong scope mislabels every package the commit touched: `code-quality-plugin`
1.22.1 carries `**testing-plugin:**`.

## Squash commit message setting

This repo squashes with `PR_BODY`, set in laurigates/gitops `main.tf`, so the PR
body lands verbatim. It used `COMMIT_MESSAGES` until release-please-action
shipped the fix for laurigates/.github#40, where a code fence in a PR body made
release-please drop the release without an error.
