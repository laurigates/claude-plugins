---
name: play-console
description: "Play Console steps with no API, done in the browser: create app, developer profile, App Signing, tester lists and opt-in link, App content. Use when play-doctor lists a CONSOLE step."
allowed-tools: Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/play-doctor.sh *), Read, Edit, Glob, AskUserQuestion
args: "[create_app | developer_profile | app_signing | tester_lists | app_content | store_settings]"
argument-hint: one CONSOLE step from play-doctor; default runs the doctor and works through what it lists
created: 2026-12-10
modified: 2026-12-10
reviewed: 2026-12-10
---

# Play Console steps without an API

Run the doctor first and work only on what it reports:

```
bash ${CLAUDE_PLUGIN_ROOT}/scripts/play-doctor.sh
```

Everything with an API is done by `playctl` (listing, graphics, contact details,
tester Google Groups, uploads, user grants) or the scripts (`keystore.sh`,
`sa-key.sh`). This skill covers the rest, through the user's signed-in browser
(Claude in Chrome, else the built-in browser). The repo stays the record: every
value chosen here is written back to `play.toml` or `docs/PUBLISHING.md`.

## When to Use This Skill

| Use this skill when... | Use another skill when... |
|---|---|
| play-doctor prints a `CONSOLE=` step or a `no_optin_url` issue | A value has an API: `play-listing`, `playctl access` |
| A new app needs creating on Play | Onboarding the repo itself: `play-bootstrap` |

## Rules for the browser

- Ask which connected browser holds the Play developer account if more than one
  is connected; Play accounts are per Chrome profile.
- Read the page as text and act on what it shows. Console URLs in [Steps](#steps) are starting
  points (`/console/u/0/developers/<developer_id>/…`); if one redirects, navigate
  from the app's left menu instead.
- Declarations, terms and anything that publishes or submits (Create app, Save on
  App content forms, Send for review, Accept on App Signing) need the user's yes
  in chat first: name the form and the values. Never type a password, card or ID
  document; the developer identity and payment steps are the user's.
- `developer_id` is `[account] developer_id` in `play.toml`; the app id appears in
  console URLs after `/app/`.

## Steps

| Step | Console page | Done when | Write back |
|---|---|---|---|
| `create_app` | `…/create-new-app`: name, default language (= `[details] default_language`), App, Free, package name (= `package`; permanent) | The app shows in All apps with that package | Nothing; record the app id in `docs/PUBLISHING.md` |
| `developer_profile` | Account details / Developer page: trader or non-trader declaration, public contact details | No account-level banner asks for it | The declaration chosen, in `docs/PUBLISHING.md` |
| `app_signing` | `…/app/<id>/keymanagement`: Play App Signing on (Google-generated key). Normally automatic at the first upload | Page shows the app signing and upload certificates | Upload certificate SHA-256 must equal `keystore.sh verify` `SHA256=`; mismatch means CI signs with the wrong key |
| `tester_lists` | `…/tracks/internal-testing`, Testers tab: tick or create an email list, Save; then **Copy link** | The copied link is `https://play.google.com/apps/internaltest/<digits>` | `[testing.internal] optin_url` in `play.toml`; `playctl validate` rejects any other shape. Prefer a Google Group in `groups` (synced by `playctl push`); email lists have no API |
| `app_content` | `…/app/<id>/app-content`: privacy policy (= `[policy] privacy_policy_url`), ads, target audience, content rating, data safety | No App content item shows "Start" or "Action needed" | Answers given, in `docs/PUBLISHING.md`; the privacy URL in `play.toml` |
| `store_settings` | `…/app/<id>/store-settings`: category, tags | Category set | Category and tags in `docs/PUBLISHING.md` |

Opt-in links: internal testing is `apps/internaltest/<id>` from the Testers tab.
`apps/testing/<package>` is the closed/open testing link and does not work for an
internal track; it was once handed to a tester that way.

Wear OS form-factor tracks (`wear:internal`, …) follow the same rules as their base
track; add them as `[testing."wear:internal"]` when the app gets one.

## Finish

Re-run the doctor. Each step done here should drop out of its issues; `CONSOLE=`
lines stay as reminders because the doctor cannot see the Console.
