---
created: 2026-06-22
modified: 2026-12-29
reviewed: 2026-09-16
paths:
  - ".github/workflows/**"
---
# Workflow Model + Effort

The model/effort standard for every Claude invocation in `.github/workflows/*.yml`.
The sibling of `agent-development.md` § "Model Selection for Agents" — same task-shape
tiers, different surface (workflow `--model`/`--effort` args, not agent frontmatter),
and a **different justification** spelled out below.

## The rule

> Every workflow that invokes Claude pins **`--model opus`**, **`fable`** or
> **`sonnet`** and sets an **explicit `--effort`** level. No `haiku` until a per-workflow replay
> passes; no implicit model or effort.

Enforced by `scripts/check-workflow-model.sh` (+ `scripts/tests/test-check-workflow-model.sh`),
wired into `.pre-commit-config.yaml` and the `Plugin: PR checks` workflow.

## Justification (honest version)

The agent-model standard rests on a contamination argument: a subagent's output
re-enters the main loop as a tool result, so a weak delegate degrades everything
downstream. **That argument does not apply here** — a workflow is a *top-level*
Claude invocation, not a subagent feeding a parent loop. The pick for a
workflow is a **cost and quality trade**, judged per workflow:

- **Opus by default, Sonnet for bounded jobs.** The earlier opus-only rule
  rested on Opus 4.8 at low effort beating Sonnet 4.6 at high effort on quality
  and tokens. On the current generation it does not hold: Sonnet 5.6 matched
  Opus 5.6 on 294 short skill-guided runs at half the cost
  (`docs/benchmarks/2026-12-model-tiers/`; no workflow was replayed there). A
  workflow whose job is a fixed checklist or a mechanical transformation, with a
  failure that a required check or a human sees, may run `--model sonnet`.
  Moving an existing row is a measured change: compare a replayed run against the
  opus output first, and record the pick in the table below. The monthly audit
  below is what checks the picks still hold.
- **Haiku stays off workflows until a candidate is measured.** The original
  reason, that Haiku had no `--effort`, ended with Haiku 5.5 (the `haiku`
  alias since 2.1.293). The 2026-10 re-evaluation
  (`docs/audits/haiku-5.5-reevaluation-2026-10-10.md`) rated every invoking
  workflow here *keep* or *needs-test*. The nearest candidates are
  `scheduled-audits`, `research-radar` and `skill-splitter`
  (`plugin-pr-checks` and `release-pr-doc-audit` were candidates until their
  Claude steps were removed, #3199 and #3205). Each needs a replayed run
  against the opus output. Lift the
  guard per workflow when a replay passes, not before.

State it plainly when editing: we are not claiming workflows contaminate a
main loop. The tiers are a cost and quality trade, judged per workflow.

## The `--effort` mechanism

`--effort <level>` is passed in the `claude_args` string (for
`anthropics/claude-code-action@v1`) or as a raw flag to `npx @anthropic-ai/claude-code`.
Valid levels: `low`, `medium`, `high`, `xhigh`, `max`. The default differs by
model (Opus 5 `high`; Opus 5.5 `medium` at the API; Opus 5.6 and Sonnet 5.6
`medium`, and a level saved for 5.5 does not carry over, 2.1.354) and has moved
between releases, so effort must be set *explicitly* or the pick is not ours (this is
what the guard's `missing_effort` check enforces). Since 2.1.280 an effort saved
before `/effort` became per-model no longer applies to new models, and Opus
4.7/4.8 and Fable 5 no longer hold their launch default over `-p` / settings
`effortLevel`; an explicit `--effort` flag is unaffected by either. Ultracode is
not an effort level: since 2.1.284 it is a separate toggle (`/effort ultracode
[on|off]`) that no longer forces `xhigh` and stays on at any effort, so pinning
`--effort` neither enables nor rules it out.

`CLAUDE_CODE_WORKFLOW_SUBAGENT_MODEL` (2.1.296) runs every agent of a `Workflow`
tool run on one model while other subagents keep theirs. It applies to
`Workflow` scripts inside a session, not to the `--model` flag of a
`.github/workflows` invocation, so `check-workflow-model.sh` does not read it.

An org-level `maxEffortLevel` setting (2.1.267+, top-level or per model under
`modelSettings`) can cap the effective effort on every provider including
Bedrock, Vertex and Foundry — a workflow requesting `--effort xhigh` can
silently run at a lower capped level. `check-workflow-model.sh` only validates
the requested flag, not the effective post-cap level, so factor this in when
the monthly workflow-model audit finds a workflow's real-world cost or output
quality looks off from its declared effort.

## Effort by job shape

| Job shape | Effort | Examples |
|-----------|--------|----------|
| Mechanical / pre-computed (checklist, compliance enumeration, content split) | `low` | `scheduled-audits`, `skill-splitter` |
| Structured triage / transformation with light judgment | `medium` | `changelog-review`, `obsidian-cli-changelog`, `research-radar` |
| Open-ended reasoning (diagnose-and-fix, merge-intent reconciliation) | `medium` | `github-workflow-auto-fix`, `auto-resolve-conflicts` |
| Interactive / human-facing | `medium` (never `low`; no `--max-turns` cap) | `claude` (@mentions) |

A green run at the chosen effort does not show that effort was needed: effort is a credence good, and arXiv 2610.34491 measures its counterfactual effect on agent tasks for that reason. When raising a workflow's effort, or choosing one off this table's default, replay a few recent runs one level lower and record the pass and cost delta in the workflow's Rationale cell.

`--max-turns` bounds tool-call I/O, not reasoning depth — effort is the depth lever (`low` against `medium` saved 5% at most on short tasks; the model decides most of the cost). Re-check the cap when moving a workflow to Fable 5.1: it runs longer agentic turns, so a cap tuned on Opus 4.x can truncate a job that was completing; when a run exits on `max_turns`, use `ai-review-max-turns` (the `is_error` discriminator) before treating it as a task failure.

## Unattended prompts

Every non-interactive workflow prompt (all rows except `claude.yml` @mentions) runs with nobody to answer a question, so it carries one autonomy sentence, because Fable 5.1 occasionally announces a step ("I'll now run the tests") and ends the turn without the call: "This run is unattended: continue until the task is complete or blocked by something you cannot resolve; if you say you will run something, run it; do not end the turn with a question."

## Per-workflow table (canonical)

| Workflow | Model + effort | Rationale |
|----------|----------------|-----------|
| `scheduled-audits.yml` | `opus` / `low` | Data pre-computed; Claude only formats |
| `skill-splitter.yml` | `opus` / `low` | Mechanical content split |
| `research-radar.yml` | `opus` / `medium` | Judging paper relevance is real reasoning |
| `golden-set-evaluation.yml` | `opus` / `medium` | Cross-model sweep; a script runs the headless sessions, and interpreting the delta is real judgment (one job per canary, `--max-turns 40` each, #4031, #2917) |
| `model-comparison.yml` | — | **Out of scope**: a measurement, started by hand. The models under test are its input, haiku included, and `run_model_matrix.py` runs them under a hard budget (#3116); its judge is `opus` / `low` |
| `workflow-model-audit.yml` | `opus` / `medium` | Recommends effort changes from run health and sampled output (`--max-turns 60`, #2493) |
| `changelog-review.yml` | — | **Out of scope**: invocation lives in the external `laurigates/.github` reusable workflow (`reusable-changelog-review.yml`), pinned there to opus/medium via input defaults (severity triage, the #1638 deprecation-miss class); the guard skips the thin caller (classification, not allowlist) |
| `obsidian-cli-changelog.yml` | `opus` / `medium` | Structured doc-to-skill transformation |
| `feature-flag-upstream-review.yml` | `opus` / `medium` | Release-notes-to-skill transformation; read-only token, publication is a deterministic job |
| `github-workflow-auto-fix.yml` | `opus` / `medium` | Diagnose + fix CI failures |
| `auto-resolve-conflicts.yml` (CLI) | `opus` / `medium` | Merge must understand both intents |
| `claude.yml` (@mentions) | `opus` / `medium` | Interactive; pinned explicitly, no turn cap |

The recurring `Plugin: Workflow model audit` workflow re-evaluates these picks
monthly against real run health, measured per-run cost and turn draw, and
output samples, and opens an issue with up/down effort recommendations ranked
by measured spend. The cost input comes from `scripts/workflow-run-cost.sh`
(#2669), which reads each run's `total_cost_usd` / `num_turns` /
`permission_denials_count` from its job log (claude-code-action exposes them
nowhere else) and flags a run within two turns of the `--max-turns` it ran
with, or past it. A run whose log has no accounting object reports
`COST_USD=unknown`, never `0`, and so does a run whose job list cannot be
matched to a Claude job or step: it is kept in the sample rather than dropped.
A run whose job list shows its Claude job, or its Claude step, skipped by its
own `if:` is counted in `GATED_OFF_RUNS` and left out of the sample, unless its
log carries accounting: a billed run is never dropped, so the log backstops any
invocation the job list misreads.

## Enforcement: classification

`check-workflow-model.sh` classifies each workflow file:

| Class | Detected by | Action |
|-------|-------------|--------|
| **Invoking** | `anthropics/claude-code-action` or `npx @anthropic-ai/claude-code` | Assert `--model opus`, `fable` or `sonnet` + a valid explicit `--effort` (checked per file, not per step: a workflow with two Claude steps needs a per-step review) |
| **Reusable-only** | `uses: …/.github/…reusable-*.yml` with no direct invocation | Skip (model is upstream) |
| **No-invocation** | neither | Skip silently |

Failure types: `missing_model`, `disallowed_model`, `missing_effort`,
`invalid_effort`. Output follows `.claude/rules/structured-script-output.md`
(`=== WORKFLOW MODEL/EFFORT ===` / `STATUS=` / `ISSUE_COUNT=`).

The guard also cross-checks the canonical per-workflow table above: every
**invoking** workflow needs a row whose first cell names it
(`missing_table_row`), and a table that parses to zero rows is reported as
`rule_table_unparsed` rather than passed. The table mirrors a scanned set, so it
lands in the same commit as a new invoking workflow (#2630 found it two rows
behind).

## Related

- `.claude/rules/agent-development.md` § "Model Selection for Agents" — the subagent sibling (task-shape tiers in agent frontmatter)
- `.claude/rules/skill-development.md` — when a skill pins `model: sonnet`, and what effort saves within a model
- `.claude/rules/workflow-naming.md` — the `<Domain>: <Action>` naming for the same workflow surface
- `.claude/rules/github-actions-security.md` — least-privilege + script-injection baseline for these workflows
- `.claude/rules/regression-testing.md` — the guard is this migration's regression check
