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

This repo squashes with `PR_BODY`: the PR body lands verbatim as the commit
body. Until late 2026 laurigates/gitops set `COMMIT_MESSAGES` on every
release-please repo, because release-please's parser dropped commits on some
bodies (laurigates/.github#40). The fix reached release-please-action in v5.0.2,
and laurigates/gitops#318 tracked the switch. Read on 2027-01-01, ten laurigates
repos, release-please ones included, all had `PR_BODY`. Read the live value with:

```bash
gh api repos/{owner}/{repo} --jq .squash_merge_commit_message
```
