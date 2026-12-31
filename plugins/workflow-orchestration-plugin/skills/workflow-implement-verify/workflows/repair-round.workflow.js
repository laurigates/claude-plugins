/**
 * repair-round.workflow.js — close a known finding set on branches that
 * already exist: fix, verify with a fresh agent, repair at most once more, then
 * push sequentially.
 *
 * TEMPLATE, not a script to run verbatim. See the `## Workflow harness
 * (template)` section of the sibling SKILL.md for what may be rewritten and
 * what must survive any adaptation.
 *
 * Shape: per-unit pipeline, then one sequential finalise agent.
 *   Fan-out unit  — one fixer per branch, a fresh verifier per fixed branch,
 *                   and on `fix-needed` one more repair plus re-verify.
 *   Loop bound    — `args.units`, each carrying its findings. The harness never
 *                   invents findings; a run that needs new ones is a review
 *                   (agent-patterns-plugin:adversarial-review), not a repair.
 *                   Capped at MAX_UNITS; above it the run aborts.
 *   Barrier       — Finalise only (push order on one remote).
 *
 * Later rounds are separate runs fed this run's FIX_NEEDED rows — the in-run
 * bound is a constant, and a JS counter would reset on resume.
 *
 * Push and every GitHub mutation happen ONLY in the Finalise agent, never
 * inside a fanned-out agent.
 *
 * A unit may carry its own `repo` and `root` (an absolute clone path), as in
 * implement-verify, so one run can repair branches of several repositories.
 *
 * The region between the `shared:` markers is byte-identical with
 * implement-verify.workflow.js; `scripts/tests/test-templates.sh` enforces it.
 */

export const meta = {
  name: 'repair-round',
  description:
    'Close given findings on existing branches: fix, verify with a fresh agent, repair at most once more, push sequentially.',
  phases: [{ title: 'Fix' }, { title: 'Verify' }, { title: 'Repair' }, { title: 'Finalise' }],
}

const INPUT = typeof args === 'string' ? JSON.parse(args) : (args ?? {})

// ADAPT the numbers, PRESERVE the shape.
const FLOOR = 1 // a single branch still benefits from the independent verifier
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
const LAND = INPUT.land === 'local' ? 'local' : 'push'
const REPAIR_ROUNDS = INPUT.repairRounds === 0 ? 0 : 1

// The fixer answers per finding id, so a finding without one gets a number that is not taken.
const withIds = (findings) => {
  const taken = new Set(findings.map((f) => f.id))
  return findings.map((f, j) => {
    if (f.id) return f
    let n = j + 1
    while (taken.has(`F${n}`)) n++
    taken.add(`F${n}`)
    return { ...f, id: `F${n}` }
  })
}

// Each unit: an existing branch and the findings to close. `findings` rows
// accept a verifier's new_defects shape ({severity, where, problem, fix}) or a
// review's ({id, severity, text}). A row that implement-verify did not land can be
// passed whole, as { ...row, findings: <last verdict>.new_defects }: its `fix`
// carries the PR draft into this run's row, for land-held.sh, and what its
// verdict left open besides new_defects is added below. With `fix` and no findings the
// branch is only verified (a branch that moved, a dead verifier).
const UNITS = (INPUT.units ?? []).map((u, i) => ({
  id: String(u.id ?? u.unit ?? `unit-${i + 1}`),
  // Optional per-unit repository: `repo` (owner/name) and `root` (absolute clone
  // path) together, plus `base` and `setup` for that clone.
  repo: u.repo,
  root: u.root,
  setup: u.setup,
  labels: u.labels ?? [],
  fix: u.fix ?? null,
  // A row passed without `findings` asks for a check only: its verdict adds none.
  heldBy: u.findings && u.verdicts?.length ? u.verdicts[u.verdicts.length - 1] : null,
  branch: u.branch,
  base: u.base ?? CTX.base,
  issues: u.issues ?? [],
  brief: u.brief ?? '',
  gates: u.gates ?? [],
  findings: withIds((u.findings ?? []).map((f) => ({ ...f, text: f.text ?? f.problem ?? '' }))),
}))

const bareRoot = (root) => root.replace(/[\\/]+$/, '')
// A row passed whole names its repository and clone even when they are the run's.
const inRunClone = (u) => (!u.repo || u.repo === CTX.repo) && (!u.root || bareRoot(u.root) === bareRoot(CTX.root))
// The context a unit's agents see. A unit in another clone makes its worktrees
// there, and one in another repository drops the run's gates and setup.
const ctxFor = (u) => {
  if (inRunClone(u)) return { ...CTX, base: u.base, setup: u.setup ?? CTX.setup }
  const same = u.repo === CTX.repo
  return {
    ...CTX,
    repo: u.repo,
    root: u.root,
    base: u.base,
    gates: same ? CTX.gates : [],
    setup: u.setup ?? (same ? CTX.setup : []),
    // Apart from implement-verify's, which may still hold the row's worktrees.
    worktrees: `${bareRoot(u.root)}/.claude/worktrees/repair-round`,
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

// A verdict can be fix-needed over an open item, an unreproduced claim, an
// unmatched gate, a surviving mutant or a sweep gap alone,
// so a held row's new_defects may be empty (#4237).
for (const u of UNITS) {
  if (u.heldBy?.verdict !== 'fix-needed') continue
  const added = openItems(u.heldBy).filter((o) => !u.findings.some((f) => f.text === o.problem))
  u.findings = withIds([...u.findings, ...added.map((o) => ({ ...o, text: o.problem }))])
}

// ---------------------------------------------------------------------------
// Guards — each an explicit, named abort.
// ---------------------------------------------------------------------------

// A bare "#12" would resolve in the wrong repository for a cross-repository unit.
if (CTX.followupsTracker && !/^[\w.-]+\/[\w.-]+#\d+$/.test(CTX.followupsTracker)) {
  log(`pr.followupsTracker must be owner/repo#N, got "${CTX.followupsTracker}" — abort`)
  return { abort: true, reason: 'bad-followups-tracker', value: CTX.followupsTracker }
}
if (UNITS.length < FLOOR) {
  log('no units — nothing to repair; abort')
  return { abort: true, reason: 'no-units' }
}
if (UNITS.length > MAX_UNITS) {
  log(`${UNITS.length} units (> ${MAX_UNITS}) — split into several runs; abort without truncating`)
  return { abort: true, reason: 'over-cap', units: UNITS.map((u) => u.id) }
}
// A unit names another repository with `repo` and `root` together, `root` absolute.
const badRepo = UNITS.filter((u) => !inRunClone(u) && !(u.repo && u.root && /^(\/|[A-Za-z]:[\\/])/.test(u.root)))
if (badRepo.length) {
  log(`units need both repo and an absolute root, or neither: ${badRepo.map((u) => u.id).join(', ')} — abort`)
  return { abort: true, reason: 'incomplete-repo', units: badRepo.map((u) => u.id) }
}
// Two repositories may use the same branch name; one repository may not.
const dupBranches = UNITS.filter((u) => u.branch).map((u) => `${u.repo ?? CTX.repo}:${u.branch}`).filter((b, i, a) => a.indexOf(b) !== i)
if (dupBranches.length) {
  log(`two units share a branch (${dupBranches.join(', ')}) — merge their findings into one unit; abort`)
  return { abort: true, reason: 'shared-branch', branches: dupBranches }
}
const bad = UNITS.filter((u) => !u.branch || !(u.findings.length || u.fix?.head_sha))
if (bad.length) {
  log(`units without a branch, or without findings and a fix to verify: ${bad.map((u) => u.id).join(', ')} — abort`)
  return { abort: true, reason: 'incomplete-units', units: bad.map((u) => u.id) }
}

// ---------------------------------------------------------------------------
// Fix → Verify → Repair → Re-verify, per unit, no barrier between stages.
// ---------------------------------------------------------------------------

phase('Fix')
log(`${UNITS.length} branches, repair rounds ${REPAIR_ROUNDS}, land ${LAND}`)

// `blocked` (the branch's PR already merged or closed) reports the unchanged tip;
// there is nothing for a verifier to check.
const hasCommitsOrRejections = (fix) => Boolean(fix && fix.head_sha && fix.status !== 'blocked')
const fixAgent = (u) =>
  agent(FIX_PROMPT(ctxFor(u), u, u.findings, u.fix?.pr_body), {
    label: `fix:${u.id}`,
    phase: 'Fix',
    schema: FIX_SCHEMA,
    model: 'opus',
    effort: 'high',
    ...isolationOf(ctxFor(u)),
  })
const verifyOnly = (u) => !u.findings.length
const fixStage = async (u) => {
  if (verifyOnly(u)) return { ...u.fix, status: 'done' }
  const fix = await fixAgent(u)
  if (!fix || !u.fix) return fix
  const { pr_title, pr_body, fixes_issues, refs_issues } = u.fix
  return mergeRepair({ pr_title, pr_body, fixes_issues, refs_issues }, fix)
}
// Verify only: the head is the commit the verifier names, because the report's
// head may be older than the branch. A pass that names no commit clears nothing,
// and a branch name is no commit.
const verifyHead = async (u, fix) => {
  const verdict = await verifyStage(ctxFor(u), 'Verify')(u, { ...fix, head_sha: undefined }, `verify:${u.id}`)
  if (verdict?.verdict === 'pass' && !isSha(verdict.head_sha)) {
    log(`${u.id}: the verifier passed it without naming a commit (head_sha: ${JSON.stringify(verdict.head_sha ?? '')}) — UNVERIFIED`)
    return { u, fix, verdict: null }
  }
  return { u, fix: { ...fix, head_sha: isSha(verdict?.head_sha) ? verdict.head_sha : fix.head_sha }, verdict }
}

const got = await pipeline(
  // PRESERVE the literal bound in the fan-out: the scale guard counts it.
  UNITS.slice(0, 5),
  (u) => fixStage(u),
  async (fix, u) => {
    if (!hasCommitsOrRejections(fix)) return { u, fix, verdict: null }
    if (verifyOnly(u)) return verifyHead(u, fix)
    return { u, fix, verdict: await verifyStage(ctxFor(u), 'Verify')(u, fix, `verify:${u.id}`) }
  },
  repairThenReverify(ctxFor, REPAIR_ROUNDS),
)

const rows = got.map((r, j) => {
  const u = UNITS[j]
  const { repo, root, base } = ctxFor(u)
  const unit = { unit: u.id, repo, root, base, branch: u.branch, labels: u.labels }
  if (!r) return { ...unit, status: 'FAILED', fix: null, verdicts: [] }
  return {
    ...unit,
    status: rowStatus(r.merged, r.final, r.repaired),
    fix: pinHead(r.merged, r.final),
    verdicts: [r.verdict, r.repaired ? r.final : null].filter(Boolean),
  }
})

const landable = rows.filter((r) => r.status === 'PASS' || r.status === 'REPAIRED_PASS')
// A unit that brought its `fix` has a whole PR body for a PR still to be opened, not a note.
const drafted = new Set(UNITS.filter((u) => u.fix).map((u) => u.id))
const finalisePlan = landable.map((r) => ({
  unit: r.unit,
  repo: r.repo,
  root: r.root,
  branch: r.branch,
  head_sha: r.fix.head_sha,
  pr_body_note: drafted.has(r.unit) ? '' : (r.fix.pr_body ?? ''),
}))
const notLanded = rows.filter((r) => !landable.includes(r))
if (notLanded.length) log(`not landable: ${notLanded.map((r) => `${r.unit}=${r.status}`).join(', ')}`)

// ---------------------------------------------------------------------------
// Finalise — BARRIER. One sequential agent; the only stage that pushes.
// ---------------------------------------------------------------------------

if (LAND === 'local' || !finalisePlan.length) return { rows, finalisePlan, pushed: [] }

phase('Finalise')
const PUSH_SCHEMA = {
  type: 'object',
  required: ['pushed'],
  additionalProperties: false,
  properties: {
    pushed: {
      type: 'array',
      items: {
        type: 'object',
        required: ['unit', 'branch', 'status', 'detail'],
        additionalProperties: false,
        properties: {
          unit: { type: 'string' },
          branch: { type: 'string' },
          status: { type: 'string', enum: ['pushed', 'skipped', 'failed'] },
          detail: { type: 'string' },
        },
      },
    },
  },
}
const finalised = await agent(
  `You push verified repair commits to their existing branches, one at a time, in the order given.
Each entry names its repository (repo) and the clone to run git from (root); run every git command as git -C <root> without changing that clone's branch or files,
and pass -R <repo> to every gh command.
${SCRATCH}

${JSON.stringify(finalisePlan, null, 1)}

For each entry, in order:
1. gh pr list -R <repo> --head <branch> --state all --json number,state,headRefOid, and read every entry. An OPEN entry wins → continue.
   Otherwise fetch each MERGED or CLOSED entry's head, which this clone may lack (git -C <root> fetch origin -q pull/<number>/head). An entry whose headRefOid
   and head_sha lie on one line of history (git -C <root> merge-base --is-ancestor <headRefOid> <head_sha> or git -C <root> merge-base --is-ancestor <head_sha> <headRefOid> exits 0),
   or whose head cannot be fetched → "skipped" (a merged branch cannot take new commits). One that fails the test is earlier work on a reused branch name: ignore it.
2. git -C <root> fetch origin <branch>. If origin/<branch> does not exist, the branch was never pushed (for example a FIX_NEEDED row from implement-verify): skip this check, push in step 3, and record "pushed" with detail "branch created — no PR open". Otherwise git -C <root> log --oneline origin/<branch>..<head_sha> must list only new commits on top of the remote tip; if the remote moved or the history diverged, record "skipped" with the reason; do not rebase or force.
3. git -C <root> push origin <head_sha>:refs/heads/<branch>.
4. If pr_body_note is non-empty, append it to the PR body (gh pr edit -R <repo> <number> --body-file <file>).
Do not merge or approve. Stop at the first failed push and mark the rest "skipped".`,
  { label: 'finalise', phase: 'Finalise', schema: PUSH_SCHEMA, model: 'opus', effort: 'medium' },
)
if (!finalised) log('finalise agent returned null — check each branch tip against origin before re-running it')
return { rows, finalisePlan, pushed: finalised?.pushed ?? null }
