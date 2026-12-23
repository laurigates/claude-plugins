# Android Play Plugin

Google Play as code for Android apps that release with release-please. The app's
repository is the source of truth for every value Play exposes through its API:
store listing text, graphics, contact details, release track, release notes,
tester groups, user grants. CI
pushes them; nobody edits the Play Console by hand, and the weekly status run
reports anything that drifted.

Works for any app that builds an AAB; used with a Tauri and a Gradle project.

## Skills

| Skill | Use when |
|-------|----------|
| [`play-listing`](skills/play-listing/SKILL.md) | Editing listing text, screenshots, icon, feature graphic or contact details, and syncing them |
| [`play-release`](skills/play-release/SKILL.md) | Previewing release notes, re-running an upload, promoting between tracks, staged rollout |
| [`play-status`](skills/play-status/SKILL.md) | A Play check-up: tracks, review state, drift, policy deadlines, pipeline health |
| [`play-bootstrap`](skills/play-bootstrap/SKILL.md) | Onboarding a repo or a new app to the pipeline |
| [`play-console`](skills/play-console/SKILL.md) | Steps with no API, driven in the browser: create app, developer profile, App Signing, tester lists, App content |

Every lifecycle step and what does it: [docs/LIFECYCLE.md](docs/LIFECYCLE.md).

## playctl

`scripts/playctl.py` is a single-file Python CLI (uv inline metadata; google-auth is
imported only by commands that call Play).

| Command | Does | Needs credentials |
|---------|------|-------------------|
| `validate` | Listing limits, image sizes, required graphics, `play.toml` | no |
| `whatsnew [--version X] [--write]` | Release notes from the release-please CHANGELOG, ≤ 500 characters | no |
| `diff [--exit-code]` | Repo vs console for details, listings and graphics (sha256) | yes |
| `push [--dry-run]` | Make the console match the repo; only changed parts, one committed edit | yes |
| `pull` | Import listing text from the console; prints contact details | yes |
| `upload [aab] [--mapping] [--version] [--track] [--status]` | Bundle + R8 mapping + notes to a track | yes |
| `promote --from A --to B [--rollout F]` | Copy the latest release between tracks, optional staged rollout | yes |
| `status [--markdown]` | Tracks, review state, drift, policy deadlines, privacy policy reachability, opt-in links | yes |
| `access [--apply]` | This app's Play Console user grants vs `[[access]]`; invites or patches | yes, a Console admin |

`push` and `diff` also cover tester Google Groups per track (`[testing.<track>] groups`).
`validate` checks opt-in link shapes: `apps/internaltest/<id>` for internal testing,
`apps/testing/<package>` for closed and open tracks.

## Lifecycle scripts

| Script | Does |
|--------|------|
| `scripts/keystore.sh generate\|secrets\|verify\|backup` | Upload keystore with a random password in Keychain / libsecret, the three signing secrets, fingerprint check, backup copy |
| `scripts/sa-key.sh list\|rotate\|prune` | One service-account key per repo, id in the `GOOGLE_PLAY_SA_KEY_ID` variable; rotate proves the new key reads Play before storing it and disabling the old one; prune deletes disabled keys |
| `scripts/play-doctor.sh` | Checks every lifecycle step a machine can see; skips what it lacks tools or logins for |

Output follows the repo's `=== SECTION ===` / `KEY=VALUE` / `STATUS=` contract.
Credentials: `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON`, `PLAY_KEY_FILE`, else Application
Default Credentials (workload identity federation works without a key).

### Repo layout it reads

```
play.toml                                # package, [details], [release], [whatsnew]
fastlane/metadata/android/<lang>/
  title.txt short_description.txt full_description.txt video.txt
  images/icon.png images/featureGraphic.png images/phoneScreenshots/1.png …
CHANGELOG.md                             # release-please; source of release notes
```

`templates/play.toml` is a starting point; `templates/play-privacy-pages.yml` and
`templates/privacy-policy.html` publish a privacy policy on GitHub Pages.

## GitHub Action

The plugin directory is also a composite action, so CI runs the same playctl as the
skills, pinned by commit SHA:

```yaml
- uses: laurigates/claude-plugins/plugins/android-play-plugin@<sha> # android-play-plugin
  with:
    service-account-json: ${{ secrets.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON }}
    args: push --dry-run
```

Commits from before 2026-12-23 hold the action at
`laurigates/claude-plugins/android-play-plugin`, without `plugins/`; a workflow that
moves its pin past that date changes the path in the same edit.

The action runs `uv run --locked --script`, so the Play key is only ever in a process
with the google-auth and requests versions in `scripts/playctl.py.lock`. After
changing the script's dependencies, run `uv lock --script scripts/playctl.py`; the
tests fail on a stale lock.

Outputs: `status`, `version-code`. `templates/play-listing.yml` (validate on PRs,
push on merge) and `templates/play-status.yml` (weekly report) are the workflows the
apps use.

## Tests

`bash plugins/android-play-plugin/scripts/tests/test-playctl.sh` drives the CLI against an
in-memory Play API: push idempotency, dry runs never committing, notes filtering and
the 500-character cap, upload and promote request bodies, tester groups, grants.
`bash plugins/android-play-plugin/scripts/tests/test-play-shell.sh` runs the lifecycle scripts
against stubbed gh, gcloud, keytool and security: no password in any argv, rotate
stores a key only after it read Play, prune never deletes a key in use.
