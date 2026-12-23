export const meta = {
  name: 'ci-cost-optimize',
  description: 'Read-only GitHub Actions cost review: per-unit analysis of triggers, runner tier, self-hosted and reusable-workflow moves, adversarial verify, ranked savings plan',
  whenToUse: 'Cost-reduction pass over one owner\'s workflows. Run `python3 <skill>/scripts/ci_cost.py prepare` first and pass its units.json as args.units.',
  phases: [
    { title: 'Analyze', detail: 'one read-only agent per ci_cost.py unit (cap 6), findings written to disk' },
    { title: 'Verify', detail: 'one adversarial verifier per unit, re-derives each claim from the data and workflow files' },
    { title: 'Synthesize', detail: 'ranked plan, PR batches, portfolio patterns, coverage check' },
  ],
}

/*
 * ci-cost-optimize — recon-map shape: the fan-out width comes from ci_cost.py's units,
 * never from a model; the synthesis barrier needs every verified finding to rank and batch.
 *
 *   python3 <skill>/scripts/ci_cost.py prepare --scratch <abs dir> --owner <O> \
 *     --since YYYY-MM-DD --until YYYY-MM-DD [--scope private] [--reusable-repo <O>/.github]
 *
 * args (object or JSON string):
 *   scratch      absolute dir prepare wrote to (required)
 *   units        units.json content, or its `.units` array (required)
 *   script       absolute path to ci_cost.py (required; agents run its `check`)
 *   owner        GitHub owner (required)
 *   context      account background (plan, included minutes, billing trend, runners), relayed verbatim
 *   decisions    the user's binding decisions for this run, relayed verbatim
 *   max_units    default 6
 *
 * Read-only: no agent pushes, comments, re-runs, toggles workflows or edits a checkout.
 * Agents write only <scratch>/findings/*.json, <scratch>/verified/*.json and <scratch>/report.md.
 */

const INPUT = typeof args === 'string' ? JSON.parse(args) : (args || {})
const SCRATCH = INPUT.scratch
const OWNER = INPUT.owner
const SCRIPT = INPUT.script
const UNITS_DOC = Array.isArray(INPUT.units) ? { units: INPUT.units } : (INPUT.units || null)
const MAX_UNITS = INPUT.max_units || 6
const CONTEXT = INPUT.context || '(none given)'
const DECISIONS = INPUT.decisions || '(none given)'

if (!UNITS_DOC || !Array.isArray(UNITS_DOC.units)) { log('aborted: args.units missing'); return { status: 'ABORTED', reason: 'args.units missing' } }
for (const [k, v] of [['scratch', SCRATCH], ['script', SCRIPT]]) {
  if (typeof v !== 'string' || !v.startsWith('/')) { log(`aborted: args.${k} must be absolute`); return { status: 'ABORTED', reason: `args.${k}` } }
}
if (!OWNER) { log('aborted: args.owner missing'); return { status: 'ABORTED', reason: 'args.owner' } }

const DISPATCH = UNITS_DOC.units.slice(0, MAX_UNITS)
const dropped = UNITS_DOC.units.slice(MAX_UNITS)
if (dropped.length) log(`not dispatched (over the ${MAX_UNITS}-unit cap): ${dropped.map(u => u.key).join(', ')}; the coverage check will list their workflows`)

const CATEGORIES = ['trigger-filter', 'concurrency', 'skip-condition', 'slim-runner', 'self-hosted', 'speed-cache',
  'schedule-frequency', 'consolidate-fold', 'delete-disable', 'reusable-migration', 'timeout', 'failing-waste', 'other']

const FINDING = {
  type: 'object',
  properties: {
    id: { type: 'string', description: '<unit>-<n>' },
    workflow_key: { type: 'string', description: 'exactly the summary.json row key: <repo>/<path>' },
    job: { type: 'string', description: 'job name, or "*" for the whole workflow' },
    category: { type: 'string', enum: CATEGORIES },
    change: { type: 'string', description: 'the concrete edit: YAML snippet or precise instruction' },
    evidence: { type: 'string', description: 'numbers from summary.json / billing.json and the workflow-file lines that justify it' },
    est_minutes_saved_month: { type: 'number', description: 'billed minutes per month saved (slim: 2/3 of the job\'s billed minutes, since Slim costs 1/3 of standard Linux)' },
    quality_risk: { type: 'string', enum: ['none', 'low', 'medium', 'high'] },
    risk_note: { type: 'string' },
    portfolio_pattern: { type: 'boolean', description: 'the same fix likely applies across the owner\'s other repos' },
    reusable_target: { type: 'string', description: 'reusable workflow path this should call, or ""' },
  },
  required: ['id', 'workflow_key', 'job', 'category', 'change', 'evidence', 'est_minutes_saved_month', 'quality_risk', 'risk_note', 'portfolio_pattern', 'reusable_target'],
}
const ANALYSIS = {
  type: 'object',
  properties: {
    unit: { type: 'string' },
    findings: { type: 'array', items: FINDING },
    reviewed_no_change: { type: 'array', items: { type: 'object', properties: { workflow_key: { type: 'string' }, why: { type: 'string' } }, required: ['workflow_key', 'why'] } },
    notes: { type: 'string' },
  },
  required: ['unit', 'findings', 'reviewed_no_change', 'notes'],
}
const VERDICTS = {
  type: 'object',
  properties: {
    unit: { type: 'string' },
    verdicts: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          id: { type: 'string' },
          verdict: { type: 'string', enum: ['confirmed', 'adjusted', 'refuted'] },
          reason: { type: 'string' },
          corrected_change: { type: 'string', description: 'the change as it should be made, "" when refuted' },
          corrected_minutes_saved_month: { type: 'number' },
          corrected_risk: { type: 'string', enum: ['none', 'low', 'medium', 'high'] },
          blockers: { type: 'string', description: 'required status checks, branch protection, secrets, runner registration, or ""' },
        },
        required: ['id', 'verdict', 'reason', 'corrected_change', 'corrected_minutes_saved_month', 'corrected_risk', 'blockers'],
      },
    },
    missed: { type: 'array', items: FINDING, description: 'savings the analyst missed in this unit, same shape as findings' },
  },
  required: ['unit', 'verdicts', 'missed'],
}

const DATA_BRIEF = `Data (all under ${SCRATCH}, produced by ci_cost.py; read through jq, do not cat whole files):
- summary.json: .window and .rows[] — one row per workflow: key, repo, visibility, runs, ran, events, conclusions, bot_share, reruns, billed_per_run, est_billed_min_month (estimate from sampled jobs, each job rounded up to a minute, skipped/self-hosted jobs bill 0), jobs[] (median_s, p90_s, labels, billed_share, hosted_linux_std), static (regex flags from the workflow file: paths_filter, concurrency, cancel_in_progress, crons, runs_on, reusable_uses, llm_action, docker_build, services, container, matrix, cache, timeout_minutes), file (relative path of the fetched workflow file).
  e.g. jq '.rows[] | select(.repo=="X")' ${SCRATCH}/summary.json
- repos/<repo>/workflows/*.yml: workflow files at the default branch, fetched through the API (the local checkouts may be stale; do not use them as the source of truth).
- billing.json: per repo x month x SKU minutes/gross/net from the billing API (bare repo names). This is billing truth; summary.json estimates rank, they do not bill.
- reusable.json: reusable workflows in the owner's shared .github repo, with inputs and runs-on.
- runners.json: self-hosted runners registered per repo.
You may run read-only gh api calls (branch protection, rulesets, run logs) for evidence. Never push, comment, re-run, enable/disable a workflow, or edit any checkout.

Account context (relayed verbatim from the orchestrator): ${CONTEXT}
Decisions made by the user for this run (relayed verbatim): ${DECISIONS}

Runner facts (verified 2026-12 against GitHub docs and this account's billing rows):
- ubuntu-slim: 1 vCPU, 5 GB RAM, 14 GB disk, runs in an unprivileged container: no Docker daemon (no docker build/run, no service containers, no job container:), no mounting/kernel features. Meant for short automation jobs (labelling, PR bots, release-please, small lint). Billed $0.002/min vs $0.006/min standard Linux. A reported 15-minute job limit is unconfirmed — treat jobs with p90 > 10 min as ineligible.
- Billing rounds each job up to a whole minute: three 10-second jobs bill 3 minutes. Folding tiny jobs into one, or skipping a job with a job-level if:, saves whole minutes; a job that starts and exits early still bills a minute.
- Self-hosted runners bill 0 minutes. On a personal account there are no account-level runners: each repo needs its own registered runner (or a runner set up per repo). Never propose self-hosted for a public repo (fork PRs can run code on the host). Weigh availability (a home machine may be off), the host's role (GPU box), and secrets exposure.
- A paths filter on a workflow whose check is REQUIRED by branch protection or a ruleset leaves PRs waiting on a check that never reports. Check required checks before proposing a paths filter on a PR workflow, and say how to handle it (job-level if: with a changes job, or drop it from required).`

const analyzePrompt = (u) => `You are a GitHub Actions cost analyst. Read-only. Unit "${u.key}", owner ${OWNER}, repos: ${u.repos.join(', ')} (estimated ${u.est_month} billed min/month).
Workflows in this unit (summary.json keys): ${u.workflows.join(', ')}

${DATA_BRIEF}

Goal: for every workflow in this unit, decide whether it spends minutes without buying value, and propose the concrete change that removes the waste without lowering quality (tests, security scans and release gates must still run where they protect something). Look for:
- triggers that fire when nothing relevant changed (no paths/branches filter, push+pull_request double runs, bot-triggered runs, schedules more frequent than their output is used),
- missing concurrency/cancel-in-progress on PR workflows, missing timeout-minutes on jobs that can hang,
- jobs short and light enough for ubuntu-slim (use p90_s and what the steps do: no docker, no heavy builds),
- jobs that fit the user's self-hosted runner (private repos only; say what registration it needs),
- speed: missing dependency caches, redundant setup, serial jobs that could merge,
- many tiny jobs that each bill a rounded minute and could fold into one,
- workflows that mostly fail or get cancelled (outcomes say whether the minutes buy anything),
- workflows that duplicate a reusable workflow in reusable.json — name the reusable_target even when no cost saving follows (the user wants the migration noted).
Every workflow key of this unit with est_billed_min_month >= 30 must appear in findings or in reviewed_no_change. Quantify savings from the data, never by guess; when a number is an estimate, say from what.

Write your result as JSON to ${SCRATCH}/findings/${u.key}.json (exactly the object you return), then return it.`

const verifyPrompt = (u, a) => `You are an adversarial verifier of GitHub Actions cost findings. Read-only. Unit "${u.key}", owner ${OWNER}.
An analyst proposed the findings below. Your job is to break them: assume each is wrong until the data and the workflow file show otherwise.

${DATA_BRIEF}

For each finding, re-derive it from summary.json, billing.json and the fetched workflow file (not from the analyst's evidence text):
- Does the waste exist? Recompute the minutes saved; correct inflated numbers.
- Would the change break something: a required status check that would never report, a release or deploy path, a job that needs Docker/services/>5 GB RAM on ubuntu-slim, a cancel-in-progress on a push-to-main or release workflow, a self-hosted move on a public repo or on a job that needs secrets the host should not hold?
- Is the proposed YAML correct as written?
Verdict confirmed / adjusted (give the corrected change, minutes and risk) / refuted. Name blockers. Then add anything the analyst missed in this unit under "missed" (same shape as findings, ids "${u.key}-m<n>").

Findings to verify:
${JSON.stringify(a.findings, null, 1)}

Analyst's no-change list: ${JSON.stringify(a.reviewed_no_change)}

Write your result as JSON to ${SCRATCH}/verified/${u.key}.json (exactly the object you return), then return it.`

phase('Analyze')
log(`dispatching ${DISPATCH.length} unit(s): ${DISPATCH.map(u => `${u.key}(${u.repos.length} repos)`).join(', ')}`)
const results = await pipeline(
  DISPATCH,
  (u) => agent(analyzePrompt(u), { label: `analyze:${u.key}`, phase: 'Analyze', schema: ANALYSIS, model: 'opus', effort: 'medium' }),
  (a, u) => a && agent(verifyPrompt(u, a), { label: `verify:${u.key}`, phase: 'Verify', schema: VERDICTS, model: 'opus', effort: 'high' })
    .then(v => ({ unit: u.key, analysis: a, verify: v }), e => ({ unit: u.key, analysis: a, verify: null, error: String(e) })),
)

const done = results.filter(Boolean)
const unverified = done.filter(r => !r.verify).map(r => r.unit)
if (unverified.length) log(`verification missing for: ${unverified.join(', ')} — their findings are reported as unverified`)

const merged = done.flatMap(r => {
  const vmap = Object.fromEntries((r.verify?.verdicts || []).map(v => [v.id, v]))
  const own = r.analysis.findings.map(f => ({ ...f, unit: r.unit, verification: vmap[f.id] || null }))
  const missed = (r.verify?.missed || []).map(f => ({ ...f, unit: r.unit, verification: { verdict: 'verifier-found', reason: 'added by verifier', corrected_change: f.change, corrected_minutes_saved_month: f.est_minutes_saved_month, corrected_risk: f.quality_risk, blockers: '' } }))
  return own.concat(missed)
})
const kept = merged.filter(f => !f.verification || f.verification.verdict !== 'refuted')
const refuted = merged.filter(f => f.verification && f.verification.verdict === 'refuted')
log(`${merged.length} findings: ${kept.length} kept, ${refuted.length} refuted, ${merged.filter(f => !f.verification).length} unverified`)

phase('Synthesize')
const SYNTH = {
  type: 'object',
  properties: {
    report_path: { type: 'string' },
    coverage_status_line: { type: 'string', description: 'the STATUS= line printed by the check command' },
    total_verified_minutes_saved_month: { type: 'number' },
    pr_batches: { type: 'array', items: { type: 'object', properties: { repo: { type: 'string' }, finding_ids: { type: 'array', items: { type: 'string' } }, title: { type: 'string' }, minutes_saved_month: { type: 'number' }, risk: { type: 'string' } }, required: ['repo', 'finding_ids', 'title', 'minutes_saved_month', 'risk'] } },
    portfolio_patterns: { type: 'array', items: { type: 'object', properties: { pattern: { type: 'string' }, fix: { type: 'string' }, where_seen: { type: 'array', items: { type: 'string' } }, reusable_workflow_change: { type: 'string' } }, required: ['pattern', 'fix', 'where_seen', 'reusable_workflow_change'] } },
    reusable_migrations: { type: 'array', items: { type: 'object', properties: { workflow_key: { type: 'string' }, target: { type: 'string' }, gap: { type: 'string' } }, required: ['workflow_key', 'target', 'gap'] } },
    self_hosted_plan: { type: 'string' },
    open_questions: { type: 'array', items: { type: 'string' } },
  },
  required: ['report_path', 'coverage_status_line', 'total_verified_minutes_saved_month', 'pr_batches', 'portfolio_patterns', 'reusable_migrations', 'self_hosted_plan', 'open_questions'],
}
const synth = await agent(`You write the cost-reduction plan for ${OWNER}'s GitHub Actions. Read-only except for the report file.

${DATA_BRIEF}

First run: python3 ${SCRIPT} check --scratch ${SCRATCH}
and report its STATUS line verbatim; list its UNCOVERED rows in the report as not analysed.

Kept findings (verified unless verification is null; use corrected_* values from verification when present):
${JSON.stringify(kept, null, 1)}

Refuted findings (list them in an appendix with the verifier's reason, do not plan them):
${JSON.stringify(refuted.map(f => ({ id: f.id, workflow_key: f.workflow_key, change: f.change, reason: f.verification.reason })), null, 1)}

Units not dispatched: ${JSON.stringify(dropped.map(u => u.key))}

Produce:
1. A ranked plan: group kept findings into one PR batch per repo (titles in conventional-commit form, ci(...)), ordered by verified minutes saved per month, with risk.
2. Portfolio patterns: fixes that recur across repos, and whether each belongs in a reusable workflow in the shared .github repo (so one change fixes many callers) — this is what will be applied to the public repos next.
3. Reusable-workflow migrations: every workflow that hand-rolls what a reusable workflow already does, with the gap that blocks migration if any.
4. Self-hosted runner plan: which private-repo jobs to move, what registering runners per repo costs on a personal account, and the risks.
5. Open questions that are the user's to decide.
Put the baseline first: current billed minutes and net spend per month for the scope from billing.json (state the months and that the current month is partial), and the share of included minutes used, if the account context gives the included amount.
Write the whole report as markdown to ${SCRATCH}/report.md, then return the object.`, { label: 'synthesize', phase: 'Synthesize', schema: SYNTH, model: 'opus', effort: 'medium' })

return {
  status: synth ? 'DONE' : 'SYNTH_FAILED',
  scratch: SCRATCH,
  report: synth?.report_path,
  coverage: synth?.coverage_status_line,
  totals: { findings: merged.length, kept: kept.length, refuted: refuted.length, unverified_units: unverified, undispatched_units: dropped.map(u => u.key) },
  synth,
}
