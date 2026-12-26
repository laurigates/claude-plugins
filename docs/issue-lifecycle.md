# Issue lifecycle: machine-filed and feedback issues

Workflows and the `feedback-session` and `session-workflow-capture` skills
file issues on a schedule or at session end, and `session-distill` comments on
a standing one. Each one
needs a consumer and a close rule, or it stays open and the daily
issue-resolving Routine either skips it or asks about it (#3346). This page is
the single statement of who processes each type, what "completed" means, and
when it closes. Every generator writes the same three facts into the issue it
files, under `## Processing`.

The labels below are the exempt list in
[`scripts/issue-grouping-exempt.txt`](../scripts/issue-grouping-exempt.txt):
each issue stands alone, so none is grouped under an epic.

## Types

Drift audits file under one label family, `drift:<surface>` (`drift:config`,
`drift:fleet`, `drift:docs-index`, and `drift:rules` / `drift:docs` in
laurigates/repos-claude-config and laurigates/dotfiles). The workflow applies
that label to its own report only, so it is never a routing tag on related
work, and the weekly context-diet routine reads the open `drift:*` issues as
extra candidates.

| Type (label) | Generator | Processed by | Completed means | Closes |
|---|---|---|---|---|
| `session-feedback` | `feedback-session` ([issue format](../plugins/feedback-plugin/skills/feedback-session/references/issue-format.md)) | `friction-learner` reads it weekly as corroboration; the fix comes from the daily Routine or Lauri | A PR that fixes it has merged, or it was closed with a stated reason | When that PR merges (`Fixes #N`) |
| `positive-feedback` | `feedback-session` | `friction-learner` Step 0 ([agent](../plugins/feedback-plugin/agents/friction-learner.md)) | A weekly `friction-learner` PR cites it under `## Fast-loop signal` | `friction-learner` closes it after citing it. It keeps reading positive issues in any state from the last 6 months, so a closed one still guards the behaviour it praises |
| `workflow-capture` | `session-workflow-capture` ([issue format](../plugins/session-plugin/skills/session-workflow-capture/references/issue-format.md)), run by `session-end` or by hand | The daily Routine or Lauri: a pattern issue is a proposal to save or template a Workflow script, a friction issue a fix request for a workflow saved in this repo | A PR adding or changing the workflow has merged, or it was closed with a stated reason | When that PR merges (`Fixes #N`) |
| `research-radar` | [`research-radar.yml`](../.github/workflows/research-radar.yml) (weekly) | The daily Routine (one report per run, step 4a of `docs/routines/resolve-claude-plugins-issues.md`); Lauri merges the adoption PRs | Every candidate has a verdict comment (adopt, or reject with a one-line reason), and every adopted candidate is merged, one PR per target file | The Routine closes it once every PR naming it is merged or closed, or nothing was adopted. Radars are not superseded: each week lists different papers |
| `agentic-audit`, `infra-compliance`, `blueprint-health`, `audit-liveness`, `drift:docs-index` | [`scheduled-audits.yml`](../.github/workflows/scheduled-audits.yml) (monthly) | Lauri, or an agent asked to act on it | Superseded by the next month's report | The generator closes it when the next month's report opens, and that report carries forward the items still open. A next run that finds nothing closes it too |
| `golden-set-eval` | [`golden-set-evaluation.yml`](../.github/workflows/golden-set-evaluation.yml) (monthly) | Lauri | Superseded by the next month's sweep | As above |
| `workflow-model-audit` | [`workflow-model-audit.yml`](../.github/workflows/workflow-model-audit.yml) (monthly) | Lauri | Superseded by the next month's audit | As above |
| `stranded-work` | [`stranded-work-audit.yml`](../.github/workflows/stranded-work-audit.yml) (weekly) | Lauri | Every listed branch has been landed, deleted, or kept on purpose | By hand once processed. The audit files no new report while this one is open |
| `drift:fleet` | [`fleet-drift-audit.yml`](../.github/workflows/fleet-drift-audit.yml) (weekly) | Lauri | Every listed divergence has been fixed or accepted as intended, or the report is superseded by next week's | The generator closes it when next week's report opens; the audit re-detects, so that report carries forward what is still open. A next run that finds nothing closes it too. Under close-by-hand, #2852 (2026-09-28) blocked every run for over two months |
| `changelog-review` | [`changelog-review.yml`](../.github/workflows/changelog-review.yml), body written by `laurigates/.github` `reusable-changelog-review.yml` | The daily Routine (step 4a, as for `research-radar`); Lauri merges the edit PRs. The ratchet PR auto-merges | Every listed action has been applied, filed or dismissed | The Routine closes it once every PR naming it is merged or closed, or nothing was adopted |
| `drift:config` | [`config-drift-audit.yml`](../.github/workflows/config-drift-audit.yml) (twice weekly) | Lauri reads each run's comment | Each finding is fixed or waived (`plugins/health-plugin/README.md`) | Never: it is a rolling issue. If it is closed, the next run with findings opens a new one |
| `fleet-drift`, `config-drift` | The same audits, before 2026-11-28 | As the `drift:` rows above | As above | Still exempt so reports filed under the old names are not grouped. `fleet-drift` stays a routing label for related work; the audits read only `drift:<surface>` |
| Dependency Dashboard (title) | Renovate | Renovate | Not applicable | Never; Renovate owns it |
| `Verification queue:` (title prefix) | By hand, from the 2026-11-26 convergence pass (#3868) | Lauri, or a session with the needed machine or account | Each line is ticked with a comment giving its evidence | When every line is ticked; new verification-only checks are added as lines, not filed as issues |
| `Coverage gaps:` (title prefix, label `epic`) | Opened once by hand from the [register body](../plugins/session-plugin/skills/session-distill/references/coverage-gaps.md#register-body); `session-distill` adds one comment per gap and run, and never opens it | `session-distill` proposes a `[PROMOTE]` PR once a gap has two distinct runs; Lauri approves or declines it | Each gap has a `resolved:` comment naming the merged PR or the reason it was declined | Never: it is a rolling issue |

"Monthly report" means a dated report from a monthly schedule. The supersede
rule is Lauri's decision on #3346 (2026-11-01, decision 2, option A); the
`positive-feedback` rule is decision 1 on the same issue.

The three Claude-written monthly reports (`agentic-audit`, `golden-set-eval`,
`workflow-model-audit`) end with a `### Denied tool calls` section before
`## Processing`: the tool and a redacted, truncated input summary for up to 20
calls the run's Claude step was denied, or one line saying none were.
[`scripts/claude-denials-section.sh`](../scripts/claude-denials-section.sh)
writes it from the step's execution file, so the list stays readable after the
45-day transcript artifact expires (#3661). The `golden-set-eval` report has one
such list per canary, as `#### Denied tool calls` inside the canary's section,
because each canary runs in a job of its own (#4031).

## How the supersede rule runs

A monthly report that waited for a person blocked every later month: the
duplicate guard skipped a run while any earlier report was open. Supersede mode
turns that around.

| Step | Mechanism |
|---|---|
| Only this period's report blocks the run | The guard of the shared `script-to-issue` action in `laurigates/.github` (`guard.sh --current-title`), through its `supersede: 'true'` input or the workflow's own guard |
| Script-built reports carry forward by recomputation | The audit script re-detects whatever is still wrong, so an unfixed item reappears in the new report |
| Claude-written reports carry forward explicitly | The workflow writes the previous report to `previous-report.md`, and the prompt lists its still-open recommendations under `### Carried forward from #N` |
| Earlier reports close after the new one is filed | `scripts/close-superseded-reports.sh` here (the shared action carries its own copy), which closes nothing if the new report is missing, and closes them with `--clean` when the run found nothing |
| A run that filed nothing without a reason fails | Each `scheduled-audits.yml` job ends with `scripts/assert-audit-outcome.sh`, which writes the outcome to the job summary (filed, this period's report already open, or a clean sweep with no earlier report left open) and fails the job otherwise. The 2026-11-01 run filed nothing and went green because the guard, before supersede mode, matched the open October reports (#3773) |

A finding that needs more than a month of work belongs in its own issue, filed
from the report, so it does not depend on being carried forward.

## Open questions

- The weekly report `stranded-work` keeps the close-by-hand rule. Whether the supersede rule also applies to it is not
  decided. `drift:fleet` moved to supersede on 2026-12-03.
- The `changelog-review` body is written in `laurigates/.github`, so its
  `## Processing` section has to be added there; this repository cannot change
  it.

## Enforcement

`scripts/check-issue-processing.sh` fails when a generator's issue-body
template has no `## Processing` section, when a workflow that files issues is
neither checked nor exempted with a reason, or when a label on the exempt list
is missing from the table above.
