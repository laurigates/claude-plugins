---
name: play-listing
description: Edit a Google Play listing, graphics or contact details in the repo and sync them with playctl. Use when changing Play listing text, screenshots, icon, feature graphic or contact email.
allowed-tools: Bash(uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py *), Read, Edit, Write, Glob
args: "[validate | diff | push | pull]"
argument-hint: playctl subcommand; default is validate then diff
created: 2026-12-08
modified: 2026-12-08
reviewed: 2026-12-08
---

# Play store listing as code

The repository is the source of truth for everything Play exposes through its API.
`play.toml` holds the package and `[details]` (default language, contact email,
website, phone); `fastlane/metadata/android/<lang>/` holds `title.txt`,
`short_description.txt`, `full_description.txt`, `video.txt` and `images/`
(`icon.png`, `featureGraphic.png`, `phoneScreenshots/1.png`…). The repo's
`play-listing.yml` pushes them on merge to main. Never edit these in the Play
Console: the next push overwrites the edit, and the weekly status run reports it as
drift.

`playctl` is `${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py`; it finds `play.toml` by
searching upwards from the working directory.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|---|---|
| Rewording the listing, swapping screenshots, setting a contact field | Uploading a build or promoting a release: `play-release` |
| A console edit needs to come back into the repo (`pull`) | Weekly health, policy deadlines, review state: `play-status` |
| | The repo has no `play.toml` yet: `play-bootstrap` |

## Workflow

1. **Edit the files.** Limits: title 30, short description 80, full description
   4000 characters. Icon 512×512, feature graphic 1024×500, 2–8 phone screenshots
   (PNG or JPEG), file order is display order (`1.png`, `2.png`…).
2. **Validate offline.** Needs no credentials:
   ```
   uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py validate
   ```
   `STATUS=ERROR` blocks a push; `STATUS=WARN` (missing screenshots) does not.
3. **Show the plan.** Needs Play credentials ([Credentials](#credentials)):
   ```
   uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py push --dry-run
   ```
   Each `PLAN=` line is one change: `details <field>`, `listing <lang>.<field>` or
   `images <lang>.<type>`. Images are compared by sha256, so only changed sets are
   re-uploaded.
4. **Commit and open a PR.** The PR's `play-listing.yml` run repeats steps 2–3.
   Merging pushes. Push from the CLI (`push` without `--dry-run`) only when the user
   asks to publish now; it commits a Play edit and is visible to users at once.

## Bringing console state into the repo

`pull` writes each console listing's text into `fastlane/metadata/android/<lang>/`
and prints the console's contact details as `DETAIL key=value` lines. Copy the ones
the user wants owned by the repo into `play.toml` `[details]`; a key left out of
`[details]` is never compared or pushed. Images are not pulled.

## Credentials

First match wins: `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` (key JSON), `PLAY_KEY_FILE` or
`--key-file`, then Application Default Credentials. A `403 The caller does not have
permission` means the service account lacks *Manage store presence* for the app in
Play Console → Users and permissions.

## Agentic Optimizations

| Context | Command |
|---|---|
| Lint before commit | `uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py validate` |
| Drift as a CI gate | `uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py diff --exit-code` |
| Status line only | append `\| grep -E '^(STATUS\|REASON)='` |
