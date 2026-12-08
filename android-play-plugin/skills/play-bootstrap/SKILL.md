---
name: play-bootstrap
description: "Put an Android app's Google Play setup under git: play.toml, listing files, workflows, secrets. Use when onboarding a repo to the playctl pipeline or setting up a new Play app."
allowed-tools: Bash(uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py *), Bash(gh secret list *), Read, Write, Edit, Glob, AskUserQuestion
args: "[package-name]"
argument-hint: applicationId of the app, e.g. dev.example.app
created: 2026-12-08
modified: 2026-12-08
reviewed: 2026-12-08
---

# Onboard a repo to the Play pipeline

End state: the repo holds every Play value that has an API, CI pushes the listing on
merge and uploads each release-please release, and a weekly run reports drift. The
pipeline already in use: laurigates/CleanScope (Tauri) and laurigates/catchpad
(Gradle). Copy from those rather than inventing.

## When to Use This Skill

| Use this skill when... | Use another skill when... |
|---|---|
| A repo has no `play.toml` yet | Editing listing text or graphics: `play-listing` |
| Setting up a new app on Google Play | Shipping or promoting a build: `play-release` |
| Moving a hand-run Play pipeline to playctl | Checking track state or drift: `play-status` |

## Steps

1. **`play.toml`** at the repo root. Start from
   [templates/play.toml](../../templates/play.toml); set `package` (the
   applicationId, permanent once on Play), `manifest`, `[release] bundle` and
   `mapping` paths for the build system, and `[details] default_language`.
2. **Listing files.** If the app already exists on Play, import its text:
   `uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py pull`, then copy the `DETAIL`
   lines the repo should own into `[details]`. Otherwise write
   `fastlane/metadata/android/<lang>/{title,short_description,full_description}.txt`.
   Graphics go in `<lang>/images/`. Run `playctl validate` until `STATUS` is not
   `ERROR`.
3. **Workflows.** Copy [templates/play-listing.yml](../../templates/play-listing.yml)
   and [templates/play-status.yml](../../templates/play-status.yml) into
   `.github/workflows/`. In the repo's release bundle workflow, replace any
   third-party Play upload step with the plugin action, pinned to the same commit
   SHA as the other two (Renovate bumps all three together):
   ```yaml
   - uses: laurigates/claude-plugins/android-play-plugin@<sha> # android-play-plugin
     with:
       service-account-json: ${{ secrets.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON }}
       args: upload <aab> --mapping <mapping.txt> --version <release version>
   ```
   Delete any `whatsnew` files and any copy of `play_status.py`; notes come from
   `CHANGELOG.md` and status from `playctl status`.
4. **Secrets.** Check with `gh secret list`. Required: `ANDROID_KEY_BASE64`,
   `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` (upload keystore) and
   `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`. One service account can serve several apps;
   grant it, per app in Play Console → Users and permissions: *View app information*,
   *Release apps to testing tracks*, *Manage store presence*. Never write a key into
   the repo or a tool argument; the user sets secrets themselves.
5. **First upload is manual.** Play's API cannot create the first release. Build the
   signed AAB in CI with publishing off, then the user uploads it in Play Console →
   Testing → Internal testing. Every later release goes through the pipeline.
6. **Verify.** `playctl diff` reports `DRIFT_COUNT=0` after the first push, and the
   weekly `play-status.yml` run passes.

## Console-only settings

Category and tags, app content declarations (target audience, ads, content rating),
pricing and countries, and testers' opt-in have no API here. Record the chosen values
in the repo's `docs/PUBLISHING.md` so the repo still documents them, and tell the
user these are set in the Play Console.
