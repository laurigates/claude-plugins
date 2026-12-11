# session-workflow-capture — collector digest

`scripts/workflow-capture-survey.sh` is read-only. It extracts and counts; the
skill decides what is reusable and where it belongs.

## Where the data comes from (Claude Code 2.1.325)

| Path under `~/.claude/projects/<slug>/` | Holds |
|---|---|
| `<session-id>.jsonl` | The main transcript. A `Workflow` tool_use carries `script`, `scriptPath` or `name` (plus `resumeFromRunId`); its tool result carries `runId`, `scriptPath`, `workflowName`, `status` |
| `<session-id>/workflows/scripts/<slug>-<runId>.js` | Every script the harness ran, persisted per run. The collector treats these files as the list of runs |
| `<session-id>/subagents/workflows/<runId>/journal.jsonl` | One `{"type":"started"}` line per agent spawned and one `{"type":"result"}` line per agent that returned |

The harness names a saved workflow by its `meta.name`, never by its filename,
and loads any `*.js` from `.claude/workflows/` (project) and
`~/.claude/workflows/` (user). Plugin workflows load from a plugin-root
`workflows/` directory or a `plugin.json` `workflows` field, named
`<plugin>:<meta.name>`.

## Session mode sections

| Section | Key | Meaning |
|---|---|---|
| `WORKFLOW CAPTURE SURVEY` | `TRANSCRIPT_AVAILABLE` | `false` with `SKIP_REASON` when the session was not found; the reason names each lookup tried (the projects dir, then `PI_SESSION_FILE` when it is set). Judge from the conversation |
| | `TRANSCRIPT_FORMAT` | `claude-code` for a transcript under the projects dir, `pi` for the `PI_SESSION_FILE` fallback (see "Other harnesses") |
| | `CALLING_REPO` | `owner/name` of the `origin` remote (or the first remote when there is no `origin`), only when its host is github.com or `GH_HOST`; `unknown` otherwise, because `gh issue create -R` would resolve the name on GitHub |
| | `CALLING_REPO_HOST` | The remote's host, or `none` |
| | `PLUGINS_REPO`, `PLUGINS_REPO_SOURCE` | The tracker for generic patterns: `workflow_capture_repo:` from `.claude/session-plugin.local.md` (`settings-project`, `settings-user`) or the `repository` in session-plugin's own `plugin.json` (`manifest`) |
| `SESSION RUNS` | `RUN_n_NAME` | `meta.name`, or `unnamed-<hash prefix>` for a script without one |
| | `RUN_n_MODE` | `inline`, `scriptPath` (a re-run of a persisted file), `name` (a saved or plugin workflow), or `unknown` when the transcript has no record |
| | `RUN_n_AGENTS_SPAWNED`, `RUN_n_AGENTS_RETURNED` | From the run's journal. A gap means agents were killed, failed or skipped |
| | `RUN_n_MATCH` | `verbatim\|<scope>:<name>` (same bytes, or run by name), `adapted\|<scope>:<name>` (same `meta.name`, different bytes), `none\|-`. Scopes are tried in the order project, plugin, bundled, user, so a user-scope copy of a plugin template matches the plugin's original |
| `SESSION WORKFLOWS` | `WORKFLOW_n_ORIGIN` | `authored` (no run matched a known workflow), `verbatim` (every run did), `adapted` (otherwise) |
| | `WORKFLOW_n_MATCH_REPO` | The repository that ships the matched workflow: the owning plugin's `plugin.json` `repository`, the calling repo for a project-saved workflow, `none` for user scope |
| | `WORKFLOW_n_SIGNALS` | `reran` (more than one run), `unfinished_agents`, `resumed`, `adapted_known`; `none` otherwise |
| | `WORKFLOW_n_AGENT_SITES`, `WORKFLOW_n_PHASE_CALLS` | `agent(` and `phase(` call sites in the latest script |
| `KNOWN WORKFLOWS` | `KNOWN_n` | `scope\|meta.name\|owning repo\|path`, one row per scope and name. Scopes: `project`, `user`, `plugin` (plugin-root `workflows/`), `bundled` (`*/skills/*/workflows/*.js` in an installed plugin or the project tree) |
| | `SAVED_*_COUNT`, `PLUGIN_REGISTERED_COUNT`, `BUNDLED_TEMPLATE_COUNT` | Distinct names per scope. Plugins are read only at the version Claude Code loads: the `installPath` in `~/.claude/plugins/installed_plugins.json` (a project-scope entry for this project first, else the user entry), or the newest cached version when the registry cannot be read. The cache keeps every old version, so scanning it whole would count each template once per version |
| `SUMMARY` | `CAPTURE_CANDIDATE_COUNT` | Workflows whose origin is `authored` or `adapted` |
| | `FRICTION_SIGNAL_COUNT` | Workflows with at least one signal |
| | `WORKFLOW_RESULT_COUNT` | Distinct `runId`s among the transcript's Workflow tool results (needs `jq`; `0` without it) |
| | `STATUS`, `REASON` | `WARN` with `REASON=layout_unrecognized: ...` when `WORKFLOW_RESULT_COUNT` > 0 but no run script sits at the paths in the "Where the data comes from" table, which is what a release that moves them looks like; the reason says whether a journal for a result `runId` was still found (only the scripts dir moved). `OK` otherwise: a run script present for any run counts as a recognised layout. A `pi` transcript always reports `WARN` with `REASON=layout_unrecognized: ...` (the same text in `SKIP_REASON`) and zero counts |

`--summary` prints only the survey header and `SUMMARY`, which is what
`session-plugin:session-end` reads to decide whether the pass qualifies.

## Usage mode

`--usage` scans the newest `--window-sessions` (default 50) main transcripts
of the current project, or of every project with `--all-projects`.

| Key | Meaning |
|---|---|
| `SESSIONS_SCANNED`, `SESSIONS_WITH_WORKFLOW` | Transcripts read, and how many contain a Workflow call |
| `WORKFLOW_CALLS` | Workflow tool_use count |
| `CALLS_INLINE`, `CALLS_SCRIPT_PATH`, `CALLS_BY_NAME`, `CALLS_RESUME` | The split by invocation mode; `CALLS_BY_NAME` is the count of saved or plugin workflows actually run by name |
| `NAMED_n` | `<name>\|<count>` per name passed to `Workflow({name})` |
| `RUN_NAME_n` | `<meta.name>\|<count>` per run, any mode |
| `RUNS_MATCHING_KNOWN_NAME` | Runs whose `meta.name` equals a known saved or bundled workflow |

Transcripts expire under the harness's retention policy, so a zero is a floor
for the window scanned, not a verdict on all time.

## Other harnesses

The Claude Code projects dir is always tried first. When it yields nothing
and `PI_SESSION_FILE` (exported into bash calls by the pi adapter) names a file
whose first line is a pi `{"type":"session",…}` header — the probe
`distill-survey.sh` uses — the transcript resolves with
`TRANSCRIPT_AVAILABLE=true` and `TRANSCRIPT_FORMAT=pi`. Where pi stores Workflow
scripts and run journals is not confirmed yet (#4003), so the collector reads
nothing past the transcript and reports `STATUS=WARN` with
`REASON=layout_unrecognized`: its zero counts mean the layout is unknown, not
that no workflow ran. Judge the pass from the conversation.

OpenCode has no Workflow tool and keeps no `~/.claude/projects` transcript, so
the collector reports `STATUS=SKIP` there and the pass is judged from the
conversation, which normally means it does not qualify.
