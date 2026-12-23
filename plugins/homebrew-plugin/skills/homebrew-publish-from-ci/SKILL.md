---
created: 2026-12-04
modified: 2026-12-23
reviewed: 2026-12-23
name: homebrew-publish-from-ci
description: "Publish Homebrew formulae to a tap from a release workflow with a GitHub App token. Use when wiring a dist publish job, or a formula push fails."
user-invocable: false
allowed-tools: Bash(gh variable list *), Bash(gh secret list *), Bash(gh api *), Bash(git remote get-url *), Bash(dist generate *), Bash(dist plan *), Read, Write, Edit, Grep, Glob, AskUserQuestion
---

# Homebrew Publish from CI

After a release builds its archives, a publish job copies the generated
formula into the tap repository and pushes it. That push crosses repositories,
so `GITHUB_TOKEN` cannot do it. Use a GitHub App installation token scoped to
the tap rather than a long-lived personal access token: it expires within the
hour and reaches only the repositories it is minted for.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|------------------------|---------------------|
| Adding a job that pushes formulae to a tap after a release | Setting up dist itself (`dist-workspace.toml`, targets, `release.yml`): `rust-plugin:cargo-dist` |
| Replacing a PAT-based tap push with a GitHub App token | Creating the tap repository: `homebrew-plugin:homebrew-tap` |
| A release uploaded binaries but the formula never reached the tap | Fixing the formula's content: `homebrew-plugin:homebrew-formula-authoring` |
| | Release PRs and tags: `configure-plugin:configure-release-please` |

## Take project facts from the project, or ask

Nothing here assumes an owner, tap, App or secrets layout.

| Fact | Where to look first |
|------|---------------------|
| Tap repository | `tap = "<owner>/homebrew-<name>"` in `dist-workspace.toml` |
| Owner | `git remote get-url origin` |
| App ID variable and key secret names | Existing workflows; otherwise propose `HOMEBREW_TAP_APP_ID` / `HOMEBREW_TAP_PRIVATE_KEY` |
| How the App's credentials reach repo settings | **Ask**: by hand in the repo settings, as organization secrets, or through infrastructure as code. Users differ |

When an answer holds across the user's repositories (the App, the secret
names, how they are provisioned), offer to save it as a user-level rule so the
next run reads it instead of asking.

## Step 1: The App

The App needs **Contents: read and write** on the tap repository, and must be
installed on it. Nothing else. Record its App ID and generate a private key.

## Step 2: Credentials before the first release that runs the job

The publish job runs after the archives are uploaded. If the credentials are
missing it fails at token minting, leaving a release with binaries and no
formula. Check before the release PR merges:

```bash
gh variable list --json name --jq '.[].name'
gh secret list --json name --jq '.[].name'
```

Both names must appear (the variable for the App ID, the secret for the
private key). If they do not, stop and have them added the way the user
provisions secrets.

## Step 3: The publish job

With dist, list a custom job and keep `homebrew` in `installers` so the
formula is still built as an artifact:

```toml
[dist]
installers = ["shell", "homebrew"]
tap = "<owner>/homebrew-tap"
publish-jobs = ["./publish-homebrew"]
```

`dist generate` then calls `.github/workflows/publish-homebrew.yml` as a
reusable workflow with a `plan` input. Write that file:

```yaml
name: Publish to Homebrew tap
on:
  workflow_call:
    inputs:
      plan:
        required: true
        type: string

jobs:
  homebrew:
    runs-on: ubuntu-latest
    env:
      PLAN: ${{ inputs.plan }}
    steps:
      - id: app-token
        uses: actions/create-github-app-token@v3.5.0
        with:
          app-id: ${{ vars.HOMEBREW_TAP_APP_ID }}
          private-key: ${{ secrets.HOMEBREW_TAP_PRIVATE_KEY }}
          owner: <owner>
          repositories: homebrew-tap
      - uses: actions/checkout@v7.0.1
        with:
          repository: <owner>/homebrew-tap
          token: ${{ steps.app-token.outputs.token }}
      - uses: actions/download-artifact@v8.0.2
        with:
          pattern: artifacts-*
          path: Formula/
          merge-multiple: true
      - name: Commit identity
        env:
          GH_TOKEN: ${{ steps.app-token.outputs.token }}
          APP_SLUG: ${{ steps.app-token.outputs.app-slug }}
        run: |
          user_id=$(gh api "/users/${APP_SLUG}%5Bbot%5D" --jq .id)
          git config user.name "${APP_SLUG}[bot]"
          git config user.email "${user_id}+${APP_SLUG}[bot]@users.noreply.github.com"
      - name: Commit formulae
        run: |
          for release in $(echo "$PLAN" | jq -c '.releases[] | select([.artifacts[] | endswith(".rb")] | any)'); do
            file=$(echo "$release" | jq -r '.artifacts[] | select(endswith(".rb"))')
            version=$(echo "$release" | jq -r .app_version)
            git add "Formula/${file}"
            git commit -m "${file%.rb} ${version}"
          done
          git push
```

The loop handles a workspace that ships several binary crates: dist makes one
release, and one formula, per shipped crate, and each gets its own commit.
`download-artifact` drops non-formula artifacts into `Formula/` too, but only
the `.rb` files are staged.

Notes on the job:

- **`app-id:` vs `client-id:`.** `create-github-app-token` marks `app-id` as
  deprecated in favour of `client-id`, but actionlint 1.7.12 rejects
  `client-id` as an unknown input and requires `app-id`. Use whichever the repo's lint accepts, and
  note the other in a comment.
- **Commit identity.** Keep the `Commit identity` step: a runner has no git
  identity, so the commit step fails without one. The `app-slug` output plus the bot user id makes them read as
  `<slug>[bot]` and link to the App.
- **Pins.** Write action refs in tag form as shown and let Renovate pin them,
  or follow the repo's existing pinning convention.

## Step 4: Branch protection on the tap

If the tap's default branch requires pull requests, the direct `git push`
fails. Add the App as a bypass actor on the ruleset rather than turning
protection off, which would also drop the force-push and deletion rules:

| Field | Value |
|-------|-------|
| `actor_type` | `Integration` |
| `actor_id` | the App ID |
| `bypass_mode` | `always` |

GitHub accepts this on personal-account repositories as well as organization
ones. Inspect the current rules with
`gh api repos/<owner>/homebrew-tap/rulesets`. Apply the change the way the user
manages repository settings (by hand, or in their infrastructure as code).

## Verify

| Check | Command |
|-------|---------|
| Release plan lists the formula artifacts | `dist plan --output-format=json` |
| Generated `release.yml` calls the custom job | `dist generate --check` |
| Credentials exist before release | `gh variable list` and `gh secret list` |
| After a release: formula landed | `gh api repos/<owner>/homebrew-tap/commits --jq '.[0].commit.message'` |
| Install works | `brew install <owner>/tap/<formula>` on a clean machine |
