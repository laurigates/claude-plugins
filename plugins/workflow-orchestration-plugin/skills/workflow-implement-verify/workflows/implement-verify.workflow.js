/**
 * implement-verify.workflow.js — implement a known set of units, verify each
 * with a fresh agent, repair at most once, then land sequentially.
 *
 * TEMPLATE, not a script to run verbatim. See the `## Workflow harness
 * (template)` section of the sibling SKILL.md for what may be rewritten and
 * what must survive any adaptation.
 *
 * Shape: per-unit pipeline, then one sequential finalise agent.
 *   Fan-out unit  — one implementer per unit in its own worktree; a fresh
 *                   verifier per implemented unit; on `fix-needed`, one repair
 *                   agent and one re-verifier.
 *   Loop bound    — `args.units` (or `args.issues`, one unit per issue), capped
 *                   at MAX_UNITS. Above the cap the run aborts; it never
 *                   truncates.
 *   Barrier       — Finalise only. Push order over one remote needs every
 *                   unit's final verdict. Implement → Verify → Repair is a
 *                   pipeline: a verifier starts as soon as its own implementer
 *                   returns.
 *   Stop judge    — the verifier, never the implementer
 *                   (`.claude/rules/loop-integrity.md` Pillar 1).
 *
 * Push, PR creation and every GitHub mutation happen ONLY in the Finalise
 * agent, which runs once, after every pipeline has finished. Implementers,
 * verifiers and repairers are commit-local.
 *
 * A unit may carry its own `repo` and `root` (an absolute clone path), so one run
 * can span several repositories. Such a unit's agents make their own worktrees
 * under `<root>/.claude/worktrees/` instead of using harness isolation, and the
 * finalise agent pushes and opens its PR in that unit's repository.
 *
 * The Verify/Repair half is shared byte-for-byte with repair-round.workflow.js
 * (the region between the `shared:` markers). A repair-round run can take this
 * run's rows unchanged. `scripts/tests/test-templates.sh` fails when the two
 * copies drift.
 */

export const meta = {
  name: 'implement-verify',
  description:
    'Implement caller-supplied units in worktrees, verify each with a fresh agent, repair at most once, and open PRs sequentially.',
  phases: [
    { title: 'Implement' },
    { title: 'Verify' },
    { title: 'Repair' },
    { title: 'Finalise' },
  ],
}

// `args` may arrive stringified — parse defensively.
const INPUT = typeof args === 'string' ? JSON.parse(args) : (args ?? {})

// ADAPT the numbers, PRESERVE the shape. One unit is the linear path: an
// implementer and a verifier dispatched by hand cost the same without a harness.
const FLOOR = 2
// Worst case is 4 agents per unit + 1 finalise, so 5 units is 21 agents.
// Split a larger set into several runs; never truncate silently.
const MAX_UNITS = 5

const CTX = {
  repo: INPUT.repo ?? '<owner>/<repo>',
  root: INPUT.root ?? '<absolute path of the main checkout>',
  base: INPUT.base ?? 'origin/main',
  gates: INPUT.gates ?? [],
  setup: INPUT.setup ?? [],
  skills: INPUT.skills ?? [],
  decisions: INPUT.decisions ?? [],
  contract: INPUT.contract ?? '',
  trailer: INPUT.trailer ?? '',
  // How agents read an issue with its comments. A session without the gh CLI
  // passes its own tool wording (e.g. the GitHub MCP issue_read tool).
  issueRead: INPUT.issueRead ?? 'gh issue view <n> --comments',
  // The issue that lists checks only possible after the merge, as owner/repo#N.
  followupsTracker: INPUT.pr?.followupsTracker ?? '',
}
const LAND = INPUT.land === 'local' ? 'local' : 'pr'
const REPAIR_ROUNDS = INPUT.repairRounds === 0 ? 0 : 1
const PR = { assignee: INPUT.pr?.assignee ?? '@me', labels: INPUT.pr?.labels ?? [], footer: INPUT.pr?.footer ?? '' }

// Units come from the caller. `issues: [n, …]` is shorthand for one standalone
// unit per issue; grouping overlapping issues is the caller's job (or
// git-plugin:git-issue's issue-group-wave).
const UNITS = (INPUT.units ?? (INPUT.issues ?? []).map((n) => ({ id: `issue-${n}`, issues: [Number(n)] })))
  .map((u, i) => ({
    id: String(u.id ?? `unit-${i + 1}`),
    issues: u.issues ?? [],
    branch: u.branch ?? `fix/${u.id ?? `unit-${i + 1}`}`,
    brief: u.brief ?? '',
    owns: u.owns ?? [],
    gates: u.gates ?? [],
    tier: ['sonnet', 'haiku'].includes(u.tier) ? u.tier : 'opus',
    labels: u.labels ?? [],
    // Optional per-unit repository: `repo` (owner/name) and `root` (absolute clone
    // path) together, plus `base` and `setup` for that clone.
    repo: u.repo,
    root: u.root,
    base: u.base,
    setup: u.setup,
  }))

// The context a unit's agents see. A unit in another repository drops the run's
// gates and setup, which are commands for the run's own repository.
const ctxFor = (u) => {
  if (!u.root) return CTX
  const same = u.repo === CTX.repo
  return {
    ...CTX,
    repo: u.repo,
    root: u.root,
    base: u.base ?? CTX.base,
    gates: same ? CTX.gates : [],
    setup: u.setup ?? (same ? CTX.setup : []),
    worktrees: `${u.root.replace(/[\\/]+$/, '')}/.claude/worktrees`,
  }
}

// <shared:begin> — keep byte-identical with repair-round.workflow.js

// PRESERVE the closed enums. `reject` means "wrong approach": it never triggers
// an automatic repair, it goes to a human.
const VERDICT_SCHEMA = {
  type: 'object',
  required: ['unit', 'verdict', 'gates_reproduced', 'claims_not_reproduced', 'mutant_replays', 'new_defects', 'summary'],
  additionalProperties: false,
  properties: {
    unit: { type: 'string' },
    verdict: { type: 'string', enum: ['pass', 'fix-needed', 'reject'] },
    head_sha: { type: 'string', description: 'the commit you verified: the SHA git rev-parse HEAD printed, never a branch name' },
    gates_reproduced: {
      type: 'array',
      items: {
        type: 'object',
        required: ['command', 'exit_code', 'matches_claim'],
        additionalProperties: false,
        properties: { command: { type: 'string' }, exit_code: { type: 'integer' }, matches_claim: { type: 'boolean' } },
      },
    },
    claims_not_reproduced: { type: 'array', items: { type: 'string' } },
    items_not_closed: { type: 'array', items: { type: 'string' }, description: 'findings or criteria the change does not close' },
    mutant_replays: {
      type: 'array',
      items: {
        type: 'object',
        required: ['mutant', 'killed'],
        additionalProperties: false,
        properties: { finding: { type: 'string' }, mutant: { type: 'string' }, killed: { type: 'boolean' } },
      },
    },
    new_defects: {
      type: 'array',
      items: {
        type: 'object',
        required: ['severity', 'where', 'problem', 'fix'],
        additionalProperties: false,
        properties: {
          severity: { type: 'string', enum: ['blocker', 'major', 'minor'] },
          where: { type: 'string', description: 'file:line, "pr_body" for a claim in the author\'s PR body, or "author_report" for a problem only in the author\'s followups or decisions_for_user' },
          problem: { type: 'string' },
          fix: { type: 'string' },
          evidence: { type: 'string', description: 'the command you ran or the line you read' },
        },
      },
    },
    sweep_gaps: { type: 'array', items: { type: 'string' }, description: 'other sites of the same defect class left unfixed' },
    summary: { type: 'string' },
  },
}

const FIX_SCHEMA = {
  type: 'object',
  required: ['unit', 'branch', 'status', 'head_sha', 'commits', 'items', 'gates'],
  additionalProperties: false,
  properties: {
    unit: { type: 'string' },
    branch: { type: 'string' },
    // `no-change`: already correct at the base, with evidence. Distinct from
    // `blocked`; conflating them makes a stale issue read as a failure.
    status: { type: 'string', enum: ['done', 'partial', 'no-change', 'blocked'] },
    head_sha: { type: 'string', description: 'branch tip after your work (the existing tip if you added no commit), or "" if no branch exists' },
    commits: { type: 'array', items: { type: 'string' }, description: '<sha> <subject>' },
    items: {
      type: 'array',
      description: 'one row per issue, criterion or finding you were given',
      items: {
        type: 'object',
        required: ['id', 'action', 'evidence'],
        additionalProperties: false,
        properties: {
          id: { type: 'string' },
          action: { type: 'string', enum: ['fixed', 'rejected', 'deferred', 'not-applicable'] },
          evidence: { type: 'string', description: 'for rejected: why the finding is wrong, with the line or command' },
          pinned_by: { type: 'string', description: 'test or check that fails without this fix' },
        },
      },
    },
    gates: {
      type: 'array',
      items: {
        type: 'object',
        required: ['command', 'exit_code'],
        additionalProperties: false,
        properties: { command: { type: 'string' }, exit_code: { type: 'integer' }, summary: { type: 'string' } },
      },
    },
    fixes_issues: { type: 'array', items: { type: 'integer' }, description: 'fully resolved → Fixes #n' },
    refs_issues: { type: 'array', items: { type: 'integer' }, description: 'partially addressed → Refs #n' },
    pr_title: { type: 'string', description: 'conventional-commit title' },
    pr_body: { type: 'string' },
    followups: { type: 'array', items: { type: 'string' }, description: 'pre-existing problems noticed, not fixed' },
    decisions_for_user: {
      type: 'array',
      items: {
        type: 'object',
        required: ['question', 'recommendation'],
        additionalProperties: false,
        properties: { question: { type: 'string' }, recommendation: { type: 'string' } },
      },
    },
    blockers: { type: 'array', items: { type: 'string' } },
  },
}

// A unit whose clone is not the session's repository sets ctx.worktrees: a
// harness `isolation: 'worktree'` agent would get a worktree of the wrong
// repository, so the agent makes its own under that clone's .claude/worktrees/.
const isolationOf = (ctx) => (ctx.worktrees ? {} : { isolation: 'worktree' })
const worktreeAdd = (ctx, dir, args) => `git -C ${ctx.root} fetch origin -q && git -C ${ctx.root} worktree add ${args.replace('<path>', `${ctx.worktrees}/${dir}`)}`

const listOr = (xs, none) => (xs.length ? xs.map((x) => `  - ${x}`).join('\n') : `  ${none}`)
// A run's agents and its session share one scratch directory, so a fixed file
// name there is overwritten by whoever writes it next (#4235).
const SCRATCH = 'Make a directory of your own with `mktemp -d` and put every scratch file there (helper scripts, logs, snapshots, message drafts), naming it by its full path; other agents of this run write to the shared scratch directory.'
const common = (ctx) => `Repository: ${ctx.repo}. Main checkout: ${ctx.root} — never edit it or change its branch.
${ctx.decisions.length ? `Decisions the user made for this run (relay as given):\n${listOr(ctx.decisions, '')}\n` : ''}${
  ctx.contract ? `Binding design/contract: ${ctx.contract}\n` : ''
}${ctx.skills.length ? `Skills to use: ${ctx.skills.join(', ')}\n` : ''}Report every gate as the exact command and its exit code; never claim a gate you did not run.
${SCRATCH}
Do not ask questions. Anything that is the user's call goes in decisions_for_user with a recommendation.`

const VERIFY_PROMPT = (ctx, u, claims) => `You are a FRESH, ADVERSARIAL VERIFIER of unit ${u.id} on branch \`${u.branch}\`.
You did not write this change and have no stake in it passing.

${common(ctx)}

${ctx.worktrees ? `Create your own detached worktree, work only inside it, and remove it (never --force) when done:
  ${worktreeAdd(ctx, `verify-${u.id}`, `--detach <path> ${u.branch}`)}
` : 'Work in your own worktree. '}Establish the change from refs, never from any checkout:
  git fetch origin -q; git switch --detach ${u.branch}
  git log --oneline ${ctx.base}..${u.branch}; git diff ${ctx.base}...${u.branch}
Do not commit, push, or touch GitHub, the branch, or any other worktree.
${ctx.setup.length ? `Bootstrap the worktree first:\n${listOr(ctx.setup, '')}\n` : ''}
What the change must achieve:
${u.brief || '(see the issues)'}${u.issues.length ? `\nIssues: ${u.issues.map((n) => `#${n}`).join(', ')} — read each with its comments (${ctx.issueRead}).` : ''}
${u.findings?.length ? `Findings that were to be closed:\n${listOr(u.findings.map((f) => `${f.id}: ${f.text}`), '')}\n` : ''}
The author's report — claims, not evidence:
${JSON.stringify(claims ?? {}, null, 1)}

Required checks:
1. Re-run every gate the author reported, plus: ${[...ctx.gates, ...u.gates].join('; ') || 'the project gates'}. Record each in gates_reproduced.
2. For each new or changed test, prove it bites: cp-snapshot the fixed file, revert the fix, run the test, restore from the snapshot (never git checkout --). Record in mutant_replays.
3. Check the change fixes the cause the brief describes, not a symptom, and look for other sites of the same defect (sweep_gaps).
4. Look for wrong logic, missed call sites, negative controls that can never fail, and docs that now contradict the code.
5. Read the author's pr_body against the branch: a test count, gate result or claim in it the branch contradicts is a new_defects entry with where "pr_body".
6. A problem that exists only in the author's followups or decisions_for_user (a stale or wrong entry) is a new_defects entry with where "author_report".
   Report it, but it is not part of the branch or the PR body, so it never makes the verdict "fix-needed".
${ctx.followupsTracker ? `7. Checks that can only run after the merge are tracked in ${ctx.followupsTracker}. Read that issue with its comments in its own repository (${ctx.issueRead}).
   A post-merge check recorded there is tracked: a "Closes #n" whose acceptance includes that check is correct, and is not a defect. One that is not recorded there is still a defect.
` : ''}
Verdict: "pass" only when every claimed gate reproduces and no blocker/major defect remains in the branch or the PR body.
"fix-needed" when it is repairable on this branch. "reject" when the approach is wrong.
A claim that does not reproduce ranks above any code defect, and on its own means "fix-needed".`

const FIX_PROMPT = (ctx, u, findings, prBody = '') => `You repair unit ${u.id} on the EXISTING branch \`${u.branch}\`.

${common(ctx)}

Before any other work, read the branch's PR state (an open PR can merge while its verifier runs, and a reused branch name lists PRs of earlier work):
  gh pr list -R ${ctx.repo} --head ${u.branch} --state all --json number,state,headRefOid
The list holds every PR ever opened from this branch name, so read every entry. An OPEN entry wins → continue.
A MERGED or CLOSED entry counts only when it carries this branch's commits: its headRefOid and the branch tip lie on one line of history.
  First fetch the PR head, which this clone may lack (pushed from another clone, then the branch deleted on merge):
  git -C ${ctx.root} fetch origin -q; git -C ${ctx.root} fetch origin -q pull/<number>/head.
  The entry counts when git -C ${ctx.root} merge-base --is-ancestor <headRefOid> ${u.branch} or git -C ${ctx.root} merge-base --is-ancestor ${u.branch} <headRefOid>
  exits 0, testing origin/${u.branch} when there is no local ${u.branch}. If the fetch fails, the entry counts: a PR head you cannot read is not safe to ignore.
  One that fails the test is earlier work on a reused name: ignore it.
No PR yet, or only ignored entries → continue.
Only when no entry is OPEN and a MERGED or CLOSED entry counts → stop: commit nothing and return status "blocked" with the PR number and state in blockers.
The orchestrator decides whether the findings become a new unit cut from ${ctx.base}; do not open a PR or push.

Work in your own worktree:
  ${ctx.worktrees ? worktreeAdd(ctx, `repair-${u.id}`, `<path> ${u.branch}`) : `git fetch origin -q; git switch ${u.branch}`}
  (If git says the branch is already used by another worktree, a finished agent forgot to detach:
  find it with \`git worktree list\`, run \`git -C <that path> switch --detach\`, and retry.)
${ctx.setup.length ? `Bootstrap:\n${listOr(ctx.setup, '')}\n` : ''}
Findings to close (from an independent verifier or review — verify each against the code before acting;
reviewers can be wrong, so reject a wrong finding with evidence instead of "fixing" it):
${listOr(findings.map((f, i) => `${f.id ?? `F${i + 1}`} [${f.severity ?? '?'}] ${f.where ?? ''} ${f.problem ?? f.text ?? ''}${f.fix ? ` — suggested: ${f.fix}` : ''}`), '(none)')}

Pin each fix with a test that fails without it. Add NEW commits only: never amend, rebase or force.
Stage explicit paths. Run the gates: ${[...ctx.gates, ...u.gates].join('; ') || 'the project gates'}.
${prBody ? `The author drafted this PR body before the verifier ran, so its test counts, gate results and claims describe the branch before your commits:
<<<
${prBody}
>>>
Return pr_body: that body rewritten for the branch as it now stands. Keep its structure, correct every figure your commits changed, and say what this repair fixed.${ctx.followupsTracker ? '\nKeep the last line, `Post-merge checks: …`, as it is.' : ''}
` : ''}${ctx.trailer ? `End every commit message with exactly these lines:\n${ctx.trailer}\n` : ''}Do not push or touch GitHub — a later sequential stage does that.
Finally run \`git switch --detach\` so this worktree no longer holds the branch.
Return one items[] row per finding.`

// What a verdict leaves open besides its new_defects, as findings: everything
// settleVerdict counts as a reason to repair, or the fixer never hears of it.
const openItems = (v) => [
  ...(v.claims_not_reproduced ?? []).map((c) => ({ severity: 'major', problem: `claim did not reproduce: ${c}` })),
  ...(v.items_not_closed ?? []).map((c) => ({ severity: 'major', problem: `not closed: ${c}` })),
  // Each of these alone can make a verdict fix-needed, so a repairer must be told (#4243).
  ...(v.gates_reproduced ?? []).filter((g) => !g.matches_claim)
    .map((g) => ({ severity: 'major', problem: `gate result differs from the author's claim: \`${g.command}\` exited ${g.exit_code}` })),
  ...(v.mutant_replays ?? []).filter((m) => !m.killed)
    .map((m) => ({ severity: 'major', problem: `no test fails for this mutant: ${m.finding ? `${m.finding}: ` : ''}${m.mutant}` })),
  ...(v.sweep_gaps ?? []).map((c) => ({ severity: 'minor', problem: `same defect left at another site: ${c}` })),
]

const hasCommits = (fix) => Boolean(fix && fix.head_sha && !['no-change', 'blocked'].includes(fix.status))

// Finalise pushes head_sha, and a branch name is no commit: it would push whatever
// the branch points at by then. The same test as land-held.sh's commit_of.
const isSha = (s) => /^[0-9a-f]{7,64}$/i.test(s ?? '')

// An author may report the branch name as head_sha (#4243). A pass then lands the
// commit the verifier names; when neither names one, the pass clears nothing.
const settleHead = (r) => {
  if (r.final?.verdict !== 'pass' || !hasCommits(r.merged) || isSha(r.merged.head_sha)) return r
  if (isSha(r.final.head_sha)) return { ...r, merged: { ...r.merged, head_sha: r.final.head_sha } }
  log(`${r.u.id}: passed, but neither the author nor the verifier named a commit (head_sha: ${JSON.stringify(r.merged.head_sha)}) — UNVERIFIED`)
  return { ...r, final: null }
}

// An author that names its branch gets the commit its last verifier checked (#4243).
const pinHead = (fix, verdict) => (fix && !isSha(fix.head_sha) && isSha(verdict?.head_sha) ? { ...fix, head_sha: verdict.head_sha } : fix)
// The author's commit and the verifier's are different ones, so what would land
// is not what was checked. Either may be an abbreviation of the other.
const headMoved = (fix, verdict) => {
  if (!isSha(fix?.head_sha) || !isSha(verdict?.head_sha)) return false
  const [a, b] = [fix.head_sha.toLowerCase(), verdict.head_sha.toLowerCase()]
  return !a.startsWith(b) && !b.startsWith(a)
}

// A null verdict is a dead verifier, never an approval, and neither is a pass on
// a head that nobody named as a commit or on another commit than the author's.
const rowStatus = (fix, verdict, repaired) => {
  if (!fix) return 'FAILED'
  if (fix.status === 'no-change') return 'NO_CHANGE'
  if (!hasCommits(fix)) return 'BLOCKED'
  if (!verdict) return 'UNVERIFIED'
  if (verdict.verdict === 'reject') return 'REJECTED'
  if (verdict.verdict === 'fix-needed') return 'FIX_NEEDED'
  if (!isSha(pinHead(fix, verdict).head_sha) || headMoved(fix, verdict)) return 'UNVERIFIED'
  return repaired ? 'REPAIRED_PASS' : 'PASS'
}

// A defect located only in the author's report: nothing on the branch to repair.
const REPORT_FIELD = String.raw`(?:followups|decisions_for_user)(?:\[\d+\])?(?:\.(?:question|recommendation))?`
// Every place it names must be the report: "author_report and src/a.js:12" is not.
const REPORT_WHERE = new RegExp(`^\\s*(?:(?:the )?author(?:'s)?[ _-]?report(?:\\s*[:.]\\s*${REPORT_FIELD})?|${REPORT_FIELD})\\s*$`, 'i')
const isReportOnly = (d) => REPORT_WHERE.test(d.where ?? '')

// The prompt says a report-only defect never means "fix-needed"; this holds when
// the verifier says so anyway (#4123). Any other reason to repair, such as an
// unmatched gate, a surviving mutant or a sweep gap, keeps the verdict.
const settleVerdict = (v) => {
  if (v?.verdict !== 'fix-needed' || !v.new_defects.length || !v.new_defects.every(isReportOnly)) return v
  const otherReason =
    v.claims_not_reproduced.length ||
    v.items_not_closed?.length ||
    v.sweep_gaps?.length ||
    v.gates_reproduced.some((g) => !g.matches_claim) ||
    v.mutant_replays.some((m) => !m.killed)
  return otherReason ? v : { ...v, verdict: 'pass', overruled: 'fix-needed on author_report defects only' }
}

const verifyStage = (ctx, phase) => async (u, claims, label) =>
  settleVerdict(
    await agent(VERIFY_PROMPT(ctx, u, claims), {
      label,
      phase,
      schema: VERDICT_SCHEMA,
      model: 'opus',
      effort: 'high',
      ...isolationOf(ctx),
    }),
  )

const repairStage = (ctx) => (u, verdict, prBody) => {
  const findings = [
    ...verdict.new_defects.filter((d) => !isReportOnly(d)),
    ...openItems(verdict),
  ]
  return agent(FIX_PROMPT(ctx, u, findings, prBody), {
    label: `repair:${u.id}`,
    phase: 'Repair',
    schema: FIX_SCHEMA,
    model: 'opus',
    effort: 'high',
    ...isolationOf(ctx),
  })
}

// Combine an author's report with a repairer's. Arrays accumulate and the PR
// text survives: a repairer that returns an empty pr_title or fixes_issues must
// not erase what the author drafted. The repairer's head_sha and status win, and
// so does its pr_body, which FIX_PROMPT asks it to rewrite for the repaired
// branch (#3650).
const mergeRepair = (fix, rep) => ({
  ...fix,
  ...rep,
  items: [...(fix.items ?? []), ...(rep.items ?? [])],
  commits: [...(fix.commits ?? []), ...(rep.commits ?? [])],
  gates: [...(fix.gates ?? []), ...(rep.gates ?? [])],
  fixes_issues: [...new Set([...(fix.fixes_issues ?? []), ...(rep.fixes_issues ?? [])])],
  refs_issues: [...new Set([...(fix.refs_issues ?? []), ...(rep.refs_issues ?? [])])],
  followups: [...(fix.followups ?? []), ...(rep.followups ?? [])],
  decisions_for_user: [...(fix.decisions_for_user ?? []), ...(rep.decisions_for_user ?? [])],
  pr_title: rep.pr_title || fix.pr_title,
  pr_body: rep.pr_body || fix.pr_body,
  // A repairer that rejects every finding adds no commit and may say no-change;
  // the branch still carries the author's work, so it is "done" for landing.
  status: rep.status === 'no-change' ? 'done' : rep.status,
})

// Stage 3 of the pipeline. A dead repairer keeps the verifier's fix-needed
// verdict (the verifier did answer), so the row stays FIX_NEEDED.
const repairThenReverify = (ctxOf, rounds) => async (r) => {
  const { u, fix, verdict } = r
  const base = typeof ctxOf === 'function' ? ctxOf(u) : ctxOf
  // Agents that make their own worktrees: the repair round works under round2/,
  // so the repairer and re-verifier never reuse the fixer's or the verifier's
  // path, which may still exist (#3749).
  const ctx = base.worktrees ? { ...base, worktrees: `${base.worktrees}/round2` } : base
  if (!rounds || verdict?.verdict !== 'fix-needed') return settleHead({ ...r, merged: fix, repaired: false, final: verdict })
  const rep = await repairStage(ctx)(u, verdict, fix.pr_body)
  if (!rep) return { ...r, merged: fix, repaired: false, final: verdict }
  const merged = mergeRepair(fix, rep)
  // A repairer that found the PR merged or closed stops without committing:
  // the row is BLOCKED, and re-verifying an unchanged branch spends an agent.
  if (rep.status === 'blocked') return { ...r, merged, repaired: true, final: null }
  const final = await verifyStage(ctx, 'Repair')(u, merged, `reverify:${u.id}`)
  return settleHead({ ...r, merged, repaired: true, final })
}

// <shared:end>

const IMPL_PROMPT = (u, ctx) => `You implement ONE unit of work in a fresh git worktree, test-first.

${common(ctx)}

Unit ${u.id}${u.issues.length ? ` — issues ${u.issues.map((n) => `#${n}`).join(', ')}` : ''}
${u.brief}
${u.issues.length ? `Read each issue with its full comment thread (${ctx.issueRead}) and re-verify cited file:line at HEAD, per git-plugin:git-issue-scoping.` : ''}
${u.owns.length ? `You own these paths; do not edit outside them without saying why: ${u.owns.join(', ')}` : ''}

1. ${ctx.worktrees ? `Create your worktree and work only inside it: ${worktreeAdd(ctx, u.id, `-b ${u.branch} <path> ${ctx.base}`)}` : `git fetch origin -q && git switch -c ${u.branch} ${ctx.base}`}
${ctx.setup.length ? `   then bootstrap:\n${listOr(ctx.setup, '')}` : ''}
2. Write the failing test, run it red, implement, run it green.
3. Run the gates: ${[...ctx.gates, ...u.gates].join('; ') || 'the project gates'}.
4. Commit (conventional subject, body says why; Fixes #n only when fully resolved, otherwise Refs #n).
${ctx.trailer ? `   End every commit message with exactly these lines:\n${ctx.trailer}\n` : ''}5. git log --oneline ${ctx.base}..HEAD must list only your commits.
6. Run \`git switch --detach\` so a verifier can check the branch out next.

Do not push, open PRs, or comment on issues — a later sequential stage does that.
Change only what the unit needs; put pre-existing problems in followups, not the diff. Keep followups to defects worth an issue.
If it is already fixed at the base, return status "no-change" with evidence and commit nothing.
Draft pr_title and pr_body for the finalise stage.${ctx.followupsTracker ? `
If an issue has a check that can only run after the merge, name the check in pr_body and end pr_body with the line:
Post-merge checks: ${ctx.followupsTracker}` : ''}`

const IMPL_OPTS = (u, ctx) => ({ label: `implement:${u.id}`, phase: 'Implement', schema: FIX_SCHEMA, ...isolationOf(ctx) })
// PRESERVE: one literal call site per tier so every model and effort is checkable.
// A cheaper implementer is only acceptable because an opus verifier follows.
const implement = (u) => {
  const ctx = ctxFor(u)
  if (u.tier === 'haiku') return agent(IMPL_PROMPT(u, ctx), { ...IMPL_OPTS(u, ctx), model: 'haiku', effort: 'medium' })
  if (u.tier === 'sonnet') return agent(IMPL_PROMPT(u, ctx), { ...IMPL_OPTS(u, ctx), model: 'sonnet', effort: 'high' })
  return agent(IMPL_PROMPT(u, ctx), { ...IMPL_OPTS(u, ctx), model: 'opus', effort: 'high' })
}

// ---------------------------------------------------------------------------
// Guards — each an explicit, named abort.
// ---------------------------------------------------------------------------

if (UNITS.length < FLOOR) {
  log(`${UNITS.length} unit(s) (< ${FLOOR}) — implement and verify by hand; abort`)
  return { abort: true, reason: 'below-floor', units: UNITS.length }
}
if (UNITS.length > MAX_UNITS) {
  log(`${UNITS.length} units (> ${MAX_UNITS}) — split into several runs; abort without truncating`)
  return { abort: true, reason: 'over-cap', units: UNITS.map((u) => u.id) }
}
// A bare "#12" would resolve in the wrong repository for a cross-repository unit.
if (CTX.followupsTracker && !/^[\w.-]+\/[\w.-]+#\d+$/.test(CTX.followupsTracker)) {
  log(`pr.followupsTracker must be owner/repo#N, got "${CTX.followupsTracker}" — abort`)
  return { abort: true, reason: 'bad-followups-tracker', value: CTX.followupsTracker }
}
// A unit names its repository with `repo` and `root` together, `root` absolute.
const badRepo = UNITS.filter((u) => (u.repo || u.root) && !(u.repo && u.root && /^(\/|[A-Za-z]:[\\/])/.test(u.root)))
if (badRepo.length) {
  log(`units need both repo and an absolute root, or neither: ${badRepo.map((u) => u.id).join(', ')} — abort`)
  return { abort: true, reason: 'incomplete-repo', units: badRepo.map((u) => u.id) }
}
// Two repositories may use the same branch name; one repository may not.
const dupBranches = UNITS.map((u) => `${u.repo ?? CTX.repo}:${u.branch}`).filter((b, i, a) => a.indexOf(b) !== i)
if (dupBranches.length) {
  log(`two units share a branch (${dupBranches.join(', ')}) — make them one unit; abort`)
  return { abort: true, reason: 'shared-branch', branches: dupBranches }
}

// ---------------------------------------------------------------------------
// Implement → Verify → Repair → Re-verify, per unit, no barrier between stages.
// ---------------------------------------------------------------------------

phase('Implement')
log(`${UNITS.length} units, repair rounds ${REPAIR_ROUNDS}, land ${LAND}`)

// A clearing verdict whose defect list names the PR body holds the unit: its
// body describes a branch that no longer exists, and finalise would open the PR
// as drafted (#3650). The repair brief rewrites the body; this catches the rest.
// Anchored at the start, so a file:line such as scripts/pr-body.sh:12 is a code
// defect and does not hold the unit.
const PR_BODY_WHERE = /^\s*(?:pr[ _-]?body|pr description|pull request (?:body|description))\b/i
const flagsPrBody = (v) => (v?.new_defects ?? []).some((d) => PR_BODY_WHERE.test(d.where ?? ''))
const holdStale = (status, v) => (['PASS', 'REPAIRED_PASS'].includes(status) && flagsPrBody(v) ? 'HELD_PR_BODY' : status)

const rows = []
{
  // PRESERVE the literal bound in the fan-out: the scale guard counts it.
  const got = await pipeline(
    UNITS.slice(0, 5),
    (u) => implement(u),
    async (fix, u) => {
      if (!hasCommits(fix)) return { u, fix, verdict: null }
      return { u, fix, verdict: await verifyStage(ctxFor(u), 'Verify')(u, fix, `verify:${u.id}`) }
    },
    repairThenReverify(ctxFor, REPAIR_ROUNDS),
  )
  got.forEach((r, j) => {
    const u = UNITS[j]
    const { repo, root, base } = ctxFor(u)
    if (!r) return rows.push({ unit: u.id, repo, root, base, branch: u.branch, status: 'FAILED', fix: null, verdicts: [] })
    rows.push({
      unit: u.id,
      repo,
      root,
      base,
      branch: u.branch,
      labels: u.labels,
      status: holdStale(rowStatus(r.merged, r.final, r.repaired), r.final),
      fix: pinHead(r.merged, r.final),
      verdicts: [r.verdict, r.repaired ? r.final : null].filter(Boolean),
    })
  })
}

const landable = rows.filter((r) => r.status === 'PASS' || r.status === 'REPAIRED_PASS')
const finalisePlan = landable.map((r) => ({
  unit: r.unit,
  repo: r.repo,
  root: r.root,
  base: r.base,
  branch: r.branch,
  head_sha: r.fix.head_sha,
  labels: r.labels,
  fixes: r.fix.fixes_issues ?? [],
  refs: r.fix.refs_issues ?? [],
  pr_title: r.fix.pr_title ?? '',
  pr_body: r.fix.pr_body ?? '',
}))
const notLanded = rows.filter((r) => !landable.includes(r))
if (notLanded.length) log(`not landable: ${notLanded.map((r) => `${r.unit}=${r.status}`).join(', ')}`)

// ---------------------------------------------------------------------------
// Finalise — BARRIER. One sequential agent; the only stage that pushes.
// ---------------------------------------------------------------------------

if (LAND === 'local' || !finalisePlan.length) return { rows, finalisePlan, prs: [] }

phase('Finalise')
const FINALISE_SCHEMA = {
  type: 'object',
  required: ['prs'],
  additionalProperties: false,
  properties: {
    prs: {
      type: 'array',
      items: {
        type: 'object',
        required: ['unit', 'branch', 'status', 'detail'],
        additionalProperties: false,
        properties: {
          unit: { type: 'string' },
          branch: { type: 'string' },
          status: { type: 'string', enum: ['opened', 'updated', 'skipped', 'failed'] },
          pr_url: { type: 'string' },
          detail: { type: 'string' },
        },
      },
    },
  },
}
const finalised = await agent(
  `You land verified branches one at a time, in the order given. Each entry names its repository (repo) and the clone to run git from (root);
run every git command as git -C <root> without changing that clone's branch or files, and pass -R <repo> to every gh command.
${SCRATCH}

${JSON.stringify(finalisePlan, null, 1)}

For each entry, in order:
1. git -C <root> log --oneline <base>..<branch> must show only that unit's commits, and its tip must equal head_sha. If not, record "skipped" with the reason; do not repair it.
2. gh pr list -R <repo> --head <branch> --state all --json number,state,headRefOid, and read every entry. An OPEN entry wins → push and record "updated".
   Otherwise fetch each MERGED or CLOSED entry's head, which this clone may lack (git -C <root> fetch origin -q pull/<number>/head). An entry whose headRefOid
   and head_sha lie on one line of history (git -C <root> merge-base --is-ancestor <headRefOid> <head_sha> or git -C <root> merge-base --is-ancestor <head_sha> <headRefOid>
   exits 0), or whose head cannot be fetched → "skipped" (do not reopen). One that fails the test is earlier work on a reused branch name: ignore it.
3. git -C <root> push -u origin <head_sha>:refs/heads/<branch> (never force).
4. If no PR exists, or only ignored ones: gh pr create -R <repo> --base <base without its origin/ prefix> --head <branch> --title <pr_title> --body-file <tmp file> -a ${PR.assignee}${PR.labels.length ? ` -l ${PR.labels.join(',')}` : ''} plus the entry's labels. The body is pr_body, then "Fixes #n" / "Refs #n" lines from fixes/refs${PR.footer ? `, then:\n${PR.footer}` : ''}.
Do not merge, approve, or request review from the PR author. Stop at the first push that fails and mark the rest "skipped".`,
  { label: 'finalise', phase: 'Finalise', schema: FINALISE_SCHEMA, model: 'opus', effort: 'medium' },
)
if (!finalised) log('finalise agent returned null — check `gh pr list` per branch before re-running it')
return { rows, finalisePlan, prs: finalised?.prs ?? null }
