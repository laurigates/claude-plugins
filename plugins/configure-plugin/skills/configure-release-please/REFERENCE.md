# configure-release-please Reference

Standard release-please configuration (v2025.1) for automated semantic
versioning and changelog generation. (Absorbed the former
`release-please-standards` reference skill; the **monorepo** strategy —
component tags, per-package `extra-files`, tag migration — lives in
`git-plugin:release-please-configuration`.)

## Compliance Report Format

```
Release-Please Compliance Report
====================================
Project Type: node (detected)

File Status:
  Workflow        .github/workflows/release-please.yml  [PASS | MISSING]
  Config          release-please-config.json            [PASS | MISSING]
  Manifest        .release-please-manifest.json         [PASS | MISSING]

Configuration Checks:
  Action version  v5                                    [PASS | OUTDATED]
  Token           App token / MY_RELEASE_PLEASE_TOKEN    [PASS | WRONG TOKEN]
  Release type    node                                  [PASS | WRONG TYPE]
  Changelog       feat, fix sections                    [PASS | INCOMPLETE]
  Plugin          node-workspace (workspaces only)      [PASS | MISSING | N/A]
  First release   tag or initial-version set            [PASS | 1.0.0 RISK]

Overall: Fully compliant | X issues found
```

## Standard Templates

### Workflow Template — GitHub App token (preferred)

This is the laurigates org standard. `create-github-app-token` mints a
short-lived token from the `laurigates-release-please` GitHub App;
`RELEASE_PLEASE_CLIENT_ID` (variable) and `RELEASE_PLEASE_PRIVATE_KEY` (secret)
are provisioned by gitops on repos flagged `release_please = true`. The action
deprecates its older `app-id` input. Keep the SHA pin: actionlint 1.7.12
rejects `client-id` on a version tag.

```yaml
name: Release Please

on:
  push:
    branches:
      - main

# The release step authenticates with the App token; GITHUB_TOKEN is unused,
# so it gets read-only scope.
permissions:
  contents: read

jobs:
  release-please:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/create-github-app-token@acaece7d8da19e4b5d04e168913c70a76932682e # v3.5.0
        id: app-token
        with:
          client-id: ${{ vars.RELEASE_PLEASE_CLIENT_ID }}
          private-key: ${{ secrets.RELEASE_PLEASE_PRIVATE_KEY }}
      - uses: googleapis/release-please-action@v5.0.3
        with:
          token: ${{ steps.app-token.outputs.token }}
```

### Workflow Template — PAT (legacy)

Still valid where the GitHub App isn't set up, but diverges from the org
standard and won't consume the gitops-provisioned App credentials.

```yaml
name: Release Please

on:
  push:
    branches:
      - main

permissions:
  contents: write
  pull-requests: write

jobs:
  release-please:
    runs-on: ubuntu-latest
    steps:
      - uses: googleapis/release-please-action@v5.0.3
        with:
          token: ${{ secrets.MY_RELEASE_PLEASE_TOKEN }}
```

### Config Template (Node)

```json
{
  "packages": {
    ".": {
      "release-type": "node",
      "changelog-sections": [
        {"type": "feat", "section": "Features"},
        {"type": "fix", "section": "Bug Fixes"},
        {"type": "perf", "section": "Performance"},
        {"type": "deps", "section": "Dependencies"}
      ]
    }
  }
}
```

For npm workspaces, add `"plugins": ["node-workspace"]` at the top level and one
`packages` entry per workspace.

### Manifest Template

```json
{
  ".": "0.0.0"
}
```

`0.0.0` is safe only once the repository has a release tag. Before the first
tag, release-please ignores the manifest and falls back to its default initial
version, so the first release PR proposes `1.0.0` even for a 0.x project with
no breaking commits. When bootstrapping a repo with no release tag, also set
`initial-version` on the package in `release-please-config.json` — the version
already in the package file, or `0.1.0` for a pre-1.0 project:

```json
{
  "packages": {
    ".": {
      "release-type": "node",
      "initial-version": "0.1.0"
    }
  }
}
```

After the first release the tag exists, the manifest is authoritative, and
`initial-version` has no further effect.

### Rust Workspaces

A Cargo workspace that keeps its version in `[workspace.package]` uses
`release-type: simple` with `Cargo.toml` as an extra file, and marks the
version line so release-please knows which line to rewrite:

```json
{
  "packages": {
    ".": {
      "release-type": "simple",
      "initial-version": "0.1.0",
      "extra-files": ["Cargo.toml"]
    }
  }
}
```

```toml
[workspace.package]
version = "0.1.0" # x-release-please-version
```

`release-type: simple` does not touch `Cargo.lock`. If CI builds with `--locked`,
the release PR fails until the lockfile matches the bumped version. Add one
`toml` extra-file per workspace member that inherits the version, so the release
PR carries the lockfile edit itself:

```json
{
  "type": "toml",
  "path": "Cargo.lock",
  "jsonpath": "$.package[?(@.name==='<crate>' || @.name.value==='<crate>')].version"
}
```

With too many members to list, use a lock-sync job on the release branch
(`release-please--branches--main` by default) instead: run
`cargo update --workspace`, commit `Cargo.lock`, and push with the release token
so the commit triggers CI on the release PR.

### Downstream Workflows on the Release Tag

A tag or release created with `GITHUB_TOKEN` starts no other workflow. A
release build that listens on `push: tags` or `release: published` (binary
dist, container publish) therefore never runs if release-please used
`GITHUB_TOKEN`. Whenever anything listens on the tag, release-please needs the
App token (or PAT) — see [Token Configuration](#token-configuration).

### Immutable Releases: Draft, Attach, Publish

With GitHub [immutable releases](https://docs.github.com/en/code-security/concepts/supply-chain-security/immutable-releases)
enabled, assets cannot be added to a release after it is published. An upload
step triggered by `release: published` therefore fails, and anything after it
in the job, such as a store or registry publish, is skipped. Follow GitHub's
recommended order instead: create a draft, attach the assets, then publish.

```json
{
  "packages": { ".": { "release-type": "node" } },
  "draft": true,
  "force-tag-creation": true
}
```

- `force-tag-creation` is required with `draft`. GitHub creates no tag for a
  draft until it is published, so without it release-please cannot find the
  previous release on its next run.
- Gate an asset job in the release-please workflow on
  `release_created == 'true'`. It builds from `tag_name`, uploads to the draft,
  runs any external publish, and finally publishes the draft
  (`gh release edit <tag> --draft=false`).
- A release that stays in draft means that job did not finish. Retry it with
  **Re-run failed jobs**. A full re-run recomputes `release_created`, finds
  nothing new to release, and skips the job. Any re-run replays the workflow
  file from the original commit, so a fix merged since then does not apply.
  Rebuild from a new `workflow_dispatch` run instead.
- To rebuild an already-published release, a `workflow_dispatch` run with a
  `tag` input can build it, but the assets can only go to a run artifact.

## Project Type Variations

| Project type | release-type | Updates |
|--------------|--------------|---------|
| Node.js frontend/backend | `node` (+ `node-workspace` plugin for npm workspaces) | `package.json` version field |
| Python service | `python` | `pyproject.toml` version field, `__version__` in code; `uv.lock` via a `toml` extra-file (`git-plugin:release-please-configuration`) |
| Rust crate | `rust` | `Cargo.toml` and `Cargo.lock` |
| Go module | `go` | `CHANGELOG.md` only; the version is the tag |
| Infrastructure (Helm) | `helm` | `Chart.yaml` version field |
| Multi-package repo | per-package `component` + root `include-component-in-tag: true` | See `git-plugin:release-please-configuration` for the full monorepo strategy |

## Token Configuration

The workflow uses a dedicated release token (not `GITHUB_TOKEN`) so release
PRs can trigger other workflows, CI runs on release PRs, and the audit trail
stays clean. Two accepted patterns:

| Pattern | How | When |
|---------|-----|------|
| **GitHub App token (preferred)** | `actions/create-github-app-token` → `client-id: ${{ vars.RELEASE_PLEASE_CLIENT_ID }}`, `private-key: ${{ secrets.RELEASE_PLEASE_PRIVATE_KEY }}`, passed as `token: ${{ steps.app-token.outputs.token }}` | laurigates org standard — credentials are gitops-provisioned on `release_please = true` repos |
| **PAT (legacy)** | `token: ${{ secrets.MY_RELEASE_PLEASE_TOKEN }}` | Where the GitHub App isn't set up |

A workflow already using the App-token pattern is compliant — do not flag it
to switch to `MY_RELEASE_PLEASE_TOKEN`.

## Validation Rules

| Status | Condition |
|--------|-----------|
| PASS | All three files present with valid configuration |
| WARN | Files present but using a deprecated action version (older than v5) |
| FAIL | Missing required files or invalid configuration |

1. **Workflow**: action version v5 (warn if older); token from a secret,
   never hardcoded; triggers on `push` to `main`. v5's one breaking change
   (5.0.0, 2026-04-22) is the move to the node24 runtime: inputs and outputs
   are unchanged, so `@v4` → `@v5` is a ref bump, but a self-hosted runner
   must be new enough to run node24 actions.
2. **Config**: valid release-type (`node`, `python`, `rust`, `go`, `helm`, `simple`, or another type
   release-please registers);
   changelog-sections include at least `feat` and `fix`
3. **Manifest**: valid JSON; packages match the config; a `0.0.0` entry
   with no release tag and no `initial-version` in the config FAILs (the
   first release would be `1.0.0`)

## Protected Files

Release-please manages these automatically — never edit them manually:
`CHANGELOG.md`, version fields in `package.json` / `pyproject.toml` /
`Chart.yaml`, and `.release-please-manifest.json` (initial setup only). See
`git-plugin:release-please-protection` for enforcement.

## Conventional Commits

| Prefix | Release Type | Example |
|--------|--------------|---------|
| `feat:` | Minor | `feat: add user authentication` |
| `fix:` | Patch | `fix: correct login timeout` |
| `feat!:` | Major | `feat!: redesign API` |
| `BREAKING CHANGE:` | Major | In commit body |

## Installation Steps

1. Create workflow, config, and manifest files ([§ Standard Templates](#standard-templates))
2. Provide the release token — preferred: `RELEASE_PLEASE_CLIENT_ID` variable +
   `RELEASE_PLEASE_PRIVATE_KEY` secret (gitops provisions these on
   `release_please = true` repos); legacy: `MY_RELEASE_PLEASE_TOKEN` secret
3. Ensure pre-commit has the conventional-pre-commit hook

## Troubleshooting

| Symptom | Check |
|---------|-------|
| Release PR not created | Conventional commit format; workflow permissions; token has write access |
| Version not updated | Manifest is valid JSON; release-type matches project; release-please logs in Actions |
| CI not running on release PR | Token must be a dedicated release token (App token or PAT), not `GITHUB_TOKEN` |
| Asset upload fails on a published release; later publish steps skipped | Immutable releases are on — use `draft: true` + `force-tag-creation` (see [§ Immutable Releases](#immutable-releases-draft-attach-publish)) |
| Release stuck in draft | The asset/publish job did not finish — **Re-run failed jobs**, not a full re-run |
