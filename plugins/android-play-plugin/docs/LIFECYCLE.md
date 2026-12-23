# Play lifecycle

Every step from an empty Play account to routine releases, and what does it.
`play-doctor.sh` checks the steps a machine can see; the rest are `CONSOLE=`
lines it prints as reminders.

Mechanisms, in order of preference: Play Developer API (`playctl`), a local CLI
script, the Play Console driven in the browser (`play-console` skill).

| # | Step | Mechanism | Command | Verified by |
|---|------|-----------|---------|-------------|
| 1 | Create the app (name, language, package) | Console (no API) | `play-console create_app` | App id in `docs/PUBLISHING.md` |
| 2 | Developer profile, trader / non-trader declaration | Console (no API) | `play-console developer_profile` | No account banner |
| 3 | Upload keystore, password in Keychain / libsecret | CLI | `keystore.sh generate --app <name>` | doctor `keystore` |
| 4 | Keystore backup | CLI | `keystore.sh backup --to <dir>` | `keystore.sh verify` |
| 5 | Signing secrets in GitHub | CLI | `keystore.sh secrets --repo <o/r>` | doctor `secrets` |
| 6 | Service-account key in GitHub, id recorded | CLI | `sa-key.sh rotate --repo <o/r>` (SA from `[[access]]`, or `--sa`) | doctor `sa_key` |
| 7 | Grant the service account access to the app | API (`grants`) | `playctl access --apply` (admin login) | doctor `access` |
| 8 | Listing text, graphics, contact details | API (`edits`) | `playctl push` (CI on merge) | doctor `drift` |
| 9 | Privacy policy page deployed | CI (GitHub Pages) | `templates/play-privacy-pages.yml` | doctor `privacy`, `pages` |
| 10 | Privacy URL and App content declarations | Console (no API) | `play-console app_content` | Console App content page |
| 11 | First release as a draft | API (`edits`) | `android-release.yml publish=true release-status=draft` | `playctl status` |
| 12 | Play App Signing on; upload cert matches the keystore | Console (automatic at first upload) | `play-console app_signing` | SHA-256 equals `keystore.sh verify` |
| 13 | Testers: Google Groups | API (`edits.testers`) | `[testing.<track>] groups`, `playctl push` | doctor `drift` |
| 14 | Testers: email lists, opt-in link | Console (no API) | `play-console tester_lists` | `playctl validate` (link shape), doctor `testing` |
| 15 | Roll out the first draft, then `[release] status = "completed"` | Console once, then `play.toml` | Console Save and publish | doctor `release` |
| 16 | Releases | API | release-please → `playctl upload` | `playctl status` |
| 17 | Promotion, staged rollout | API | `playctl promote --from A --to B [--rollout F]` | `playctl status` |
| 18 | Key rotation | CLI | `sa-key.sh rotate`, a week later `sa-key.sh prune --yes` | `sa-key.sh list` |
| 19 | Weekly health | CI | `templates/play-status.yml` | workflow summary |

## Notes

- The Play API can create a draft release on a never-published app, so the
  first upload goes through CI (step 11). Play App Signing enrols at that upload.
  Google's [edits page](https://developers.google.com/android-publisher/edits)
  still says the first artifact has to be uploaded in the Console: if the API
  refuses the first upload, build with `publish=false` and upload that AAB there.
- Internal testing opt-in link: `https://play.google.com/apps/internaltest/<id>`
  from the Testers tab. `https://play.google.com/apps/testing/<package>` is for
  closed and open tracks only. `playctl validate` enforces both shapes.
- `playctl access` needs a Play Console admin, not the deploy service account:
  `gcloud auth application-default login --scopes=https://www.googleapis.com/auth/androidpublisher,https://www.googleapis.com/auth/cloud-platform`,
  with `GOOGLE_PLAY_SERVICE_ACCOUNT_JSON` and `PLAY_KEY_FILE` unset. If Google
  refuses that scope for the gcloud client, grant in the Console instead
  (`play-console`, Users and permissions); `playctl access` still reports drift.
- One service account serves several apps, with one key per repo. A key's id
  lives in the repo's `GOOGLE_PLAY_SA_KEY_ID` variable, so `sa-key.sh list`
  maps keys to repos and `prune` never deletes a key a repo still records.
- Wear OS: form-factor tracks (`wear:internal`, …) take the same `[testing]`
  tables and `promote` arguments; `wearScreenshots` are already a listing image
  type.
