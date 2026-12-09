---
name: play-status
description: "Check an app's Google Play state: tracks, review state, listing drift, policy deadlines, pipeline health. Use when asked for a Play check-up, release state or why an upload failed."
allowed-tools: Bash(uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py *), Bash(gh api *), Read, Grep, Glob
args: "[--markdown]"
argument-hint: --markdown for a report; default JSON
created: 2026-12-08
modified: 2026-12-08
reviewed: 2026-12-08
---

# Google Play check-up

```
uv run ${CLAUDE_PLUGIN_ROOT}/scripts/playctl.py status --markdown
```

One throwaway Play edit (never committed) reads every track's releases, their review
lifecycle state, and the repo/console drift for details, listings and graphics. The
public Play policy-deadlines table is parsed and each deadline is flagged when it
names a permission declared in the manifest set as `manifest` in `play.toml`, or
applies to all apps (target API level, Play Console requirements). Exit 2 means the
Play API call failed (refused credentials or an API error); the report, with the
error and the deadlines, is still written.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|---|---|
| A health check, "what's live where", a failed upload or listing sync | Fixing a drifted listing: `play-listing` (`push`, or `pull` to keep the console's version) |
| | Promoting the release the report shows: `play-release` |

## Reading the report

| Finding | Meaning | Next step |
|---|---|---|
| `drift details/listing/images …` | The console differs from the repo | Decide which side is right; `play-listing` |
| `No closed-testing release` | Personal accounts need a 14-day, 12-tester closed test for production | `play-release` promote internal → alpha, recruit testers |
| `…_NOT_APPROVED` / `NOT_SENT_FOR_REVIEW` | A release is stuck in review | Play Console inbox; nothing via API |
| Deadline mentions a declared permission | A policy change applies to this app | Read the policy before the date |
| `HTTP 403` | Service account lost a permission | Play Console → Users and permissions |

The API cannot see the dashboard checklist, policy status, app content declarations,
the closed-test tester count, the inbox, or category and tags; the report lists them
under "Not visible via API". Look at those in the Play Console when the user asks for
a full check-up, and say they were not checked otherwise.

## Pipeline health

For a whole-pipeline check, also read the last runs of the release and listing
workflows and the weekly status workflow:

```
gh api 'repos/{owner}/{repo}/actions/runs?per_page=20' --jq '.workflow_runs[] | [.name,.conclusion,.created_at[:10]] | @tsv'
```

A `Publish to Google Play` failure with `versionCode … has already been used` is a
re-upload of a published version, not a pipeline fault.
