---
name: finops-cost-optimize
description: "GitHub Actions cost-reduction pass across an owner's repos: billing baseline, trigger/runner/self-hosted findings, verified savings plan. Use when Actions quota or overage is growing."
args: "<owner> [--scope private|public|all] [--since YYYY-MM-DD] [--until YYYY-MM-DD]"
argument-hint: "<owner> [--scope private] [--since 2026-11-16 --until 2026-12-15]"
allowed-tools: Bash(python3 ${CLAUDE_SKILL_DIR}/scripts/ci_cost.py *), Bash(gh api *), Read, Grep, Glob, TodoWrite
model: opus
created: 2026-12-16
modified: 2026-12-23
reviewed: 2026-12-23
---

# /finops:cost-optimize

Find where an owner's GitHub Actions minutes go and produce a verified, ranked plan to cut them without weakening the checks that protect anything. Read-only: it plans changes, it does not make them.

## When to Use This Skill

| Use this skill when... | Use a sibling instead when... |
|---|---|
| Spend or included-minute use is climbing across many repos and you need a ranked plan | One repo's waste (concurrency, path filters, bot guards) — `/finops:waste` |
| Deciding which jobs move to `ubuntu-slim` or a self-hosted runner | A billing and health snapshot only — `/finops:overview` |
| Auditing which workflows hand-roll what a shared reusable workflow does | Reading the billing API by hand — `github-actions-plugin:actions-billing-usage` |

## Parameters

Parse `$ARGUMENTS`:

- `<owner>` (required): user or organization login.
- `--scope private|public|all` (default `private`): private repos spend the included minutes and overage; public-repo minutes on standard runners are free, so run `private` first and carry the portfolio patterns to `public` afterwards.
- `--since` / `--until` (default: the 30 days ending yesterday): the run window. Billing is always read month by month for the 6 months ending at `--until`.

## Execution

Execute this cost review:

### Step 1: Gather the data

```bash
python3 ${CLAUDE_SKILL_DIR}/scripts/ci_cost.py prepare --scratch <abs scratch dir> --owner <owner> --since <since> --until <until> --scope <scope> --reusable-repo <owner>/.github
```

It writes `billing.json` (one billing call per month; the unparameterised endpoint returns a silent window), `summary.json` (per workflow: runs, outcomes, bot share, sampled per-job durations and runner labels, estimated billed minutes with per-job rounding, regex flags from the workflow file), the workflow files fetched through the API, `runners.json`, `reusable.json`, and `units.json`. Check `gather_errors` and `runs_capped` in `units.json`; a capped repo's estimates undercount.

### Step 2: State the baseline

From `billing.json`, report billed minutes and net spend per month for the scope's repos (bare repo names; `netAmount` is the spend), the included minutes for the plan, and the trend. `summary.json` estimates rank workflows; quote billing for money.

### Step 3: Analyze, verify, plan

For a handful of repos, read the top `summary.json` rows and their workflow files and write the findings directly. For more, run the [workflow harness](#workflow-harness-template). Each finding names the workflow key, the concrete YAML change, the evidence, minutes saved per month, and the quality risk. Before proposing a `paths:` filter on a PR workflow, check whether its check is required by branch protection or a ruleset: a filtered required check never reports and blocks the PR.

```bash
gh api repos/<owner>/<repo>/rules/branches/main --jq '[.[] | select(.type=="required_status_checks") | .parameters.required_status_checks[].context]'
```

### Step 4: Check coverage

```bash
python3 ${CLAUDE_SKILL_DIR}/scripts/ci_cost.py check --scratch <abs scratch dir>
```

Report its `STATUS=` line. Every `UNCOVERED` workflow is unanalysed, not clean.

### Step 5: Report

Lead with the baseline and the verified monthly saving, then one PR batch per repo, the patterns that recur across repos (and whether the shared reusable workflow is the place to fix them), reusable-workflow migration candidates, the self-hosted runner plan, and the decisions that are the user's.

## Runner facts

| Runner | Fits | Does not fit |
|---|---|---|
| `ubuntu-slim` (1 vCPU, 5 GB, container; 1/3 the per-minute price) | labelling, PR bots, release-please, small lint, API calls | Docker builds or `services:`/`container:`, heavy compiles, jobs near or over 10 minutes (GitHub ends the job at 15) |
| Self-hosted | private repos with long builds that the host can run | public repos (fork PRs run code on the host); on a personal account each repo needs its own runner registration |

Minutes are billed per job, rounded up: fold tiny jobs into one, and gate a job with a job-level `if:` rather than an early exit.

## Workflow harness (template)

`workflows/ci-cost-optimize.workflow.js` ships beside this skill. **It is a TEMPLATE to adapt, not a script to run verbatim.** Read it, then rewrite it for the work in front of you.

**Adapt freely:** the agent prompts, the account context and runner facts relayed to agents, the unit cap, the finding categories, the report layout.

**Agent budget:** 1 + 2 x <units> — one analyst and one adversarial verifier per `units.json` unit (capped at `max_units`, default 6), then one synthesizer.

**Preserve across any adaptation:** (a) the fan-out width comes from `ci_cost.py`'s `units.json`, never from a prose "for each repo"; (b) the verifier's `confirmed`/`adjusted`/`refuted` enum, with corrected minutes, so a refuted finding never reaches the plan; (c) the synthesis barrier, which needs every verified finding to rank, batch per repo and find cross-repo patterns; (d) coverage is the `ci_cost.py check` STATUS line, not the synthesizer's claim.

**Skip the harness when:** the scope has a few repos with a handful of workflows — read the top `summary.json` rows inline. The steps in this skill remain the authoritative description of *what* each stage must produce; the harness only fixes *how* the work is split.
