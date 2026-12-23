---
name: play-release
description: "Ship an Android app via release-please to Google Play: preview notes, re-run an upload, promote tracks, stage a rollout. Use when releasing, promoting or rolling out a Play build."
allowed-tools: Bash(uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py *), Bash(gh workflow run *), Bash(gh run list *), Read, Glob
args: "[notes | upload | promote <from> <to> | rollout <fraction>]"
argument-hint: what to do with the release; default shows the next release's notes and track state
created: 2026-12-08
modified: 2026-12-23
reviewed: 2026-12-23
---

# Releasing to Google Play

The pipeline in each app repo: conventional commits → release-please PR → merge →
GitHub release → `android-bundle.yml` builds the signed AAB and runs
`playctl upload`, which uploads the bundle and R8 mapping to `[release] track` in
`play.toml` with notes rendered from that version's `CHANGELOG.md` entry. Nobody
edits release notes by hand: the CHANGELOG is the source.

In this skill, `playctl` is short for `uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py`.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|---|---|
| Previewing notes, re-running a failed publish, promoting, rolling out | Changing listing text or graphics: `play-listing` |
| | Checking which release is on which track and its review state: `play-status` |

## Release notes

```
uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py whatsnew              # latest CHANGELOG version
uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py whatsnew --version 1.4.0
```

Features become `New:`, fixes `Fixes:`, performance `Faster:`. Entries whose scope
is in `[whatsnew] exclude_scopes` (default: build, ci, deps, release, play-store,
docs, test, chore) are dropped; if nothing is left the note is "Bug fixes and
improvements.". Output is capped at Play's 500 characters on a line boundary. To
change a note, edit the CHANGELOG entry in the release PR just before merging it
(release-please rewrites it on the next push to main), not the Play Console.

## Re-running a publish

A failed `Publish to Google Play` job is re-run from Actions; to rebuild as well,
dispatch the repo's manual workflow:

```
gh workflow run android-release.yml -f track=internal -f release-status=completed
```

Play rejects a versionCode it already has, so a version that published cannot be
re-published; that needs a new release. For an app that has never been rolled out
Play accepts only `release-status=draft`. If the API refuses the first ever upload,
dispatch with `-f publish=false` and upload the artifact in Play Console
([LIFECYCLE.md](../../docs/LIFECYCLE.md#notes)).

## Promote and roll out

Always dry-run first and show the user `VERSION_CODES`, `TARGET` and
`RELEASE_STATUS`, then ask before running it for real: a production promotion is
visible to users and is not undone by deleting anything.

```
uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py promote --from internal --to alpha --dry-run
uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py promote --from alpha --to production --rollout 0.1
uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py promote --from alpha --to production   # complete rollout
```

`promote` copies the source track's highest-versionCode release with its name and
notes. `--rollout` takes a fraction in (0, 1]: below 1 it sets `inProgress` with
that user fraction, and it cannot be combined with `--status`. `upload` sends a new
release only as `completed` or `draft`; stage a rollout by promoting it afterwards. A personal
developer account needs a 14-day closed test with 12 opted-in testers before
production access; `play-status` reports whether that is the blocker.

## Agentic Optimizations

| Context | Command |
|---|---|
| Last release runs | `gh run list --workflow release-please.yml --limit 3` |
| Upload plan without network | `uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py upload app.aab --version X --dry-run` |
