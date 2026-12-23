---
name: play-bootstrap
description: "Put an Android app's Google Play setup under git: play.toml, listing files, workflows, keys, secrets. Use when onboarding a repo to the playctl pipeline or setting up a new Play app."
allowed-tools: Bash(uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py *), Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/play-doctor.sh *), Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/sa-key.sh list *), Bash(gh secret list *), Read, Write, Edit, Glob, AskUserQuestion
args: "[package-name]"
argument-hint: applicationId of the app, e.g. dev.example.app
created: 2026-12-08
modified: 2026-12-23
reviewed: 2026-12-23
---

# Onboard a repo to the Play pipeline

End state: the repo holds every Play value that has an API, CI pushes the listing on
merge and uploads each release-please release, a weekly run reports drift, and
`play-doctor.sh` passes. The full step list, with the mechanism for each, is
[docs/LIFECYCLE.md](../../docs/LIFECYCLE.md); this skill walks it for one repo.

## When to Use This Skill

| Use this skill when... | Use another skill when... |
|---|---|
| A repo has no `play.toml` yet | Editing listing text or graphics: `play-listing` |
| Setting up a new app on Google Play | A step with no API (create app, testers, App content): `play-console` |
| Moving a hand-run Play pipeline to playctl | Checking track state or drift: `play-status` |

## Execution

Start with the doctor; it says which steps are already done:

```
bash ${CLAUDE_PLUGIN_ROOT}/scripts/play-doctor.sh
```

1. **`play.toml`** at the repo root from [templates/play.toml](../../templates/play.toml):
   `package` (the applicationId, permanent once on Play), `manifest`, `[release]`
   bundle and mapping paths, `[details] default_language`, `[account] developer_id`,
   `[[access]]` for the deploy service account, `[policy] privacy_policy_url`.
   `[release] status = "draft"` until the first rollout.
2. **Listing files.** If the app exists on Play:
   `uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py pull`, then copy the
   `DETAIL` lines into `[details]`. Otherwise write
   `fastlane/metadata/android/<lang>/{title,short_description,full_description}.txt`
   and graphics under `<lang>/images/`. Run `playctl validate` until `STATUS` is
   not `ERROR`.
3. **Workflows.** Copy [play-listing.yml](../../templates/play-listing.yml),
   [play-status.yml](../../templates/play-status.yml) and, when the repo has no
   privacy page yet, [play-privacy-pages.yml](../../templates/play-privacy-pages.yml)
   with [privacy-policy.html](../../templates/privacy-policy.html) as
   `docs/privacy-policy.html`. In the release bundle workflow, upload with the
   plugin action, pinned to the same SHA as the other two:
   ```yaml
   - uses: laurigates/claude-plugins/plugins/android-play-plugin@<sha> # android-play-plugin
     with:
       service-account-json: ${{ secrets.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON }}
       args: upload <aab> --mapping <mapping.txt> --version <release version>
   ```
   Delete any `whatsnew` files and copies of `play_status.py`.
4. **Local recipes.** Give the repo `just` recipes that call the plugin scripts
   (`play`, `keystore`, `sa-key`, `play-doctor`), resolving the plugin the way the
   existing `play` recipe does. Copy them from a repo already on the pipeline.
5. **Keys and secrets: the user runs these** (they touch the Keychain, Google
   Cloud and GitHub secrets). Fill in the values and give them as two lines, each
   stopping at its first failure. Skip the first when the app already has an
   upload keystore. In the second, access comes first: `rotate` tests the new
   key against the app.
   ```
   keystore.sh generate --app <name> && keystore.sh secrets && keystore.sh backup --to <dir>
   playctl access --apply && sa-key.sh rotate --sa <deploy SA> --repo <owner/repo>
   ```
   Check the result with `gh secret list` and
   `bash ${CLAUDE_PLUGIN_ROOT}/scripts/sa-key.sh list --sa <deploy SA> --repo <owner/repo>`.
   Never write a key
   into the repo or a tool argument.
6. **Console-only steps** (create the app, developer profile, App content, testers'
   email lists and opt-in link): `play-console`.
7. **First release** goes through CI as a draft (the API accepts a draft on a
   never-published app); the user rolls it out in the Console once, then
   `[release] status = "completed"`.
8. **Verify.** `play-doctor.sh` reports no ERROR, and `playctl diff` reports
   `DRIFT_COUNT=0` after the first push.

Values chosen in the Console (category, declarations, App content answers) go in
the repo's `docs/PUBLISHING.md`, so the repo still documents them.
