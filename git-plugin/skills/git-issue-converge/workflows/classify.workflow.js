/**
 * classify.workflow.js — put every open issue of a backlog in one convergence
 * bucket, then have a skeptic try to refute each close or fold verdict, for
 * Step 2 of `git-plugin:git-issue-converge`.
 *
 * TEMPLATE, not a script to run verbatim. See the `## Workflow harness
 * (template)` section of the sibling SKILL.md for what may be rewritten and
 * what must survive any adaptation.
 *
 * Shape: a two-stage pipeline per chunk.
 *   Classify — one read-only agent per chunk of up to 40 issues. It reads each
 *              issue's whole thread, re-verifies cited evidence at the base ref
 *              in a local clone, and returns one bucket per issue.
 *   Verify   — one fresh read-only skeptic per chunk that has any close or fold
 *              verdict. It tries to refute each one and defaults to "not
 *              upheld" when it cannot confirm. Its barrier is the chunk's
 *              classification: it checks the verdicts, not the issues.
 *   Loop bound — the chunk list from args, cut by `CHUNKS.slice(0, 5)` in the
 *              fan-out after an explicit over-cap abort. It never truncates
 *              silently.
 *
 * Landing: none. No agent edits a file, comments, labels, closes, pushes or
 * creates anything. The rows go back to the caller, who writes the Step 3 plan.
 *
 * args: {
 *   repos:  [{ repo: 'owner/name', root: '/absolute/clone/path', alias?: 'short' }],
 *   // exactly one of:
 *   issues: ['owner/name#12 [labels] title', 'short#34', ...] | 'owner/name#12 short#34',
 *                                        // cut into chunks of 40 by the script
 *   chunks: [{ name: 'a', issues: [...same forms...] }]
 *         | ['name', ...],               // names of entries in issue_file
 *   issue_file?: '/absolute/path.json',  // JSON array [{ name, issues: [...] }];
 *                                        // read by the agents (the script has no filesystem)
 *   base?:    'origin/main',             // ref the evidence is re-verified at
 *   context?: '<queue issues, open epics, who decides what — anything the buckets need>',
 * }
 *
 * Returns { rows, overturned, unverified, unclassified, missing_chunks }.
 * Each row carries `bucket` (the classifier's), `final_bucket` and `verified`:
 * upheld | overturned | unverified (a close/fold verdict no skeptic checked)
 * | not_checked (a bucket that closes nothing). Act on `final_bucket`, and
 * re-check every `unverified` row before closing it. `unclassified` lists input
 * issues no row came back for (inline issues only: the script cannot read
 * issue_file); `missing_chunks` names chunks whose classifier returned nothing.
 */

export const meta = {
  name: 'classify',
  description:
    'Sort every open issue of a backlog into convergence buckets (fixed on main, plan item, verification only, follow-up, parked, actionable, needs a person, standing queue), one classifier per chunk, then a skeptic per chunk re-checks every close or fold verdict.',
  phases: [
    { title: 'Classify', detail: 'one read-only agent per chunk of up to 40 issues' },
    { title: 'Verify', detail: 'one skeptic per chunk re-checks every close/fold verdict' },
  ],
}

const RAW = typeof args === 'string' && !args.trim().startsWith('{') ? { issues: args } : args
const INPUT = typeof RAW === 'string' ? JSON.parse(RAW) : (RAW ?? {})
const BASE = INPUT.base ?? 'origin/main'

// ADAPT the numbers, PRESERVE the shape. Below the floor, one session (or
// git-plugin:git-triage) classifies the list without a harness.
const CHUNK_SIZE = 40
const FLOOR = 20
// Two opus agents per chunk at most. Above the cap, split into several runs, or
// raise the cap AND the literal in the fan-out together.
const MAX_CHUNKS = 5

// ---------------------------------------------------------------------------
// Buckets — ADAPT the definitions, PRESERVE the closed set and which buckets
// close or fold an issue (those are the ones the skeptic re-checks).
// ---------------------------------------------------------------------------

const BUCKET_DEFS = {
  fixed_on_main: `what it asks is already done at ${BASE}. Evidence names the commit SHA or merged PR and what you checked.`,
  plan_item: 'an unstarted idea that belongs to an epic or plan; fold_into names the epic (prefer an existing open one).',
  verification_only: "only needs a check on hardware, on someone's machine or by a person after merged work; fold_into names the repository's verification-queue issue.",
  followup_of_merged_pr: 'a small leftover of a merged PR, better as a line on a subsystem rollup; fold_into names an open rollup or proposes one.',
  parked: 'no activity, low value or superseded; close as not planned.',
  actionable_code: 'an agent can fix it in code now; give subsystem, size and the files to change in evidence.',
  needs_person: 'needs a person: a decision (give the question and a recommended option), hands-on work on their machine, or an outside dependency; say which in person_need.',
  standing_queue: 'an intentional long-lived issue (dependency dashboard, a log, a verification queue, an epic with a live checklist); leave open.',
}
const BUCKETS = Object.keys(BUCKET_DEFS)
const CLOSING = ['fixed_on_main', 'parked', 'plan_item', 'verification_only', 'followup_of_merged_pr']

// ---------------------------------------------------------------------------
// Inputs — repositories, chunks and issues all come from args.
// ---------------------------------------------------------------------------

const REPOS = new Map()
const ALIASES = new Map()
for (const r of Array.isArray(INPUT.repos) ? INPUT.repos : []) {
  if (!r?.repo) continue
  REPOS.set(String(r.repo), { repo: String(r.repo), root: r.root ? String(r.root) : '' })
  if (r.alias) ALIASES.set(String(r.alias), String(r.repo))
}

const unparsed = []
const seen = new Set()
// 'owner/name#12 [labels] title' → { ref, line }, with the alias resolved.
const parseIssue = (x) => {
  const m = String(x).trim().match(/^([^#\s]+)#(\d+)(.*)$/)
  const repo = m ? (ALIASES.get(m[1]) ?? m[1]) : ''
  if (!m || !repo.includes('/') || Number(m[2]) < 1) return unparsed.push(String(x)), null
  const ref = `${repo}#${Number(m[2])}`
  if (seen.has(ref)) return null
  seen.add(ref)
  return { repo, ref, line: `${ref}${m[3]}` }
}
const listOf = (v) => (typeof v === 'string' ? v.split(/[\s,]+(?=[^\s#]+#\d)/).filter(Boolean) : Array.isArray(v) ? v : [])

const hasIssues = INPUT.issues != null
const hasChunks = INPUT.chunks != null
const CHUNKS = []
if (hasIssues && !hasChunks) {
  const all = listOf(INPUT.issues).map(parseIssue).filter(Boolean)
  for (let i = 0; i < all.length; i += CHUNK_SIZE) CHUNKS.push({ name: `chunk-${i / CHUNK_SIZE + 1}`, issues: all.slice(i, i + CHUNK_SIZE) })
} else if (hasChunks && !hasIssues && Array.isArray(INPUT.chunks)) {
  INPUT.chunks.forEach((c, i) => {
    if (typeof c === 'string') CHUNKS.push({ name: c, file: true })
    else CHUNKS.push({ name: String(c?.name ?? `chunk-${i + 1}`), issues: listOf(c?.issues).map(parseIssue).filter(Boolean) })
  })
}
const INLINE = CHUNKS.filter((c) => !c.file).flatMap((c) => c.issues)

// ---------------------------------------------------------------------------
// Schemas — PRESERVE the closed bucket enum, shared by both stages.
// ---------------------------------------------------------------------------

const ITEM = {
  type: 'object',
  required: ['ref', 'title', 'bucket', 'evidence', 'size'],
  properties: {
    ref: { type: 'string', description: 'owner/name#N exactly as listed' },
    title: { type: 'string' },
    bucket: { type: 'string', enum: BUCKETS },
    evidence: { type: 'string', description: 'commit SHA, PR, file:line or comment supporting the bucket; for actionable_code the files to change' },
    fold_into: { type: 'string', description: 'plan_item / verification_only / followup_of_merged_pr: the open epic, rollup or queue issue (owner/name#N), or a proposed rollup name; else ""' },
    subsystem: { type: 'string', description: 'actionable_code: the subsystem or package, for batching; else ""' },
    size: { type: 'string', enum: ['xs', 's', 'm', 'l', 'n/a'] },
    person_need: { type: 'string', description: 'needs_person: decision | hands-on | outside-dependency, the concrete question or task, and a recommended option; else ""' },
  },
}
const CLASSIFY = { type: 'object', required: ['items'], properties: { items: { type: 'array', items: ITEM } } }
const VERDICT = {
  type: 'object',
  required: ['checks'],
  properties: {
    checks: {
      type: 'array',
      items: {
        type: 'object',
        required: ['ref', 'upheld', 'reason'],
        properties: {
          ref: { type: 'string' },
          upheld: { type: 'boolean' },
          corrected_bucket: { type: 'string', enum: [...BUCKETS, ''] },
          reason: { type: 'string' },
        },
      },
    },
  },
}

// ---------------------------------------------------------------------------
// Prompts — ADAPT the reading commands and context. Keep the read-only clause,
// the read-from-the-ref clause, the never-switch-branches clause, the
// whole-thread clause, and the skeptic's default-to-refuted clause.
// ---------------------------------------------------------------------------

const CLONES = () => [...REPOS.values()].map((r) => `- ${r.repo}: ${r.root}`).join('\n')
const READING = `How to read (READ-ONLY: do not edit files, comment, label, close, push or create anything):
- Each issue and its whole comment thread: gh api repos/<owner>/<name>/issues/<n> and gh api 'repos/<owner>/<name>/issues/<n>/comments?per_page=100'. A later comment often narrows, reverses or settles the scope (git-plugin:git-issue-scoping).
- Code at ${BASE} in the local clones below: git -C <clone> show ${BASE}:<path>, git -C <clone> log ${BASE}, git -C <clone> grep <pattern> ${BASE}. never check out or switch branches in a clone; other sessions use it.
- Open epics: gh api 'repos/<owner>/<name>/issues?labels=epic&state=open'. Merged PRs naming an issue: gh api -X GET search/issues -f q='repo:<owner>/<name> is:pr is:merged <n>' (rate limited; use sparingly).
Local clones:
${CLONES()}${INPUT.context ? `\nContext: ${INPUT.context}` : ''}`

const CLASSIFY_PROMPT = (c) => {
  const work = c.file
    ? `Read ${INPUT.issue_file} (a JSON array). Take the entry whose "name" is ${JSON.stringify(c.name)}; its "issues" list is your work, one "owner/name#N [labels] title" per line.`
    : `Your issues:\n${c.issues.map((it) => `- ${it.line}`).join('\n')}`
  return `Classify open GitHub issues for an issue-backlog convergence pass (git-plugin:git-issue-converge, Step 2).

${work}

${READING}

For EVERY issue return one item with exactly one bucket:
${BUCKETS.map((b) => `- ${b}: ${BUCKET_DEFS[b]}`).join('\n')}
Labels such as agent-ready or needs:decision are claims to verify, not verdicts. Keep evidence concrete and short; return "" for fields that do not apply.
If the schema rejects your answer, shorten or restructure it; an identical retry fails the same way.`
}

const VERIFY_PROMPT = (closing) => `You are an adversarial verifier. Another agent proposed closing or folding these issues. For each, try to REFUTE the verdict.

${READING}

- fixed_on_main is refuted if any acceptance point in the issue is not met at ${BASE}.
- parked is refuted if the issue has recent activity, is a bug that still reproduces from the code, or is named as a blocker by an open issue.
- a fold (plan_item, verification_only, followup_of_merged_pr) is refuted if its fold_into target does not exist or is closed, or the item is substantive code work that should not be a checklist line.
Default to upheld=false when you cannot confirm. When refuting, give corrected_bucket (one of ${BUCKETS.join(', ')}). Return one check per verdict, with ref exactly as given.
If the schema rejects your answer, shorten or restructure it; an identical retry fails the same way.

Verdicts to check (JSON):
${JSON.stringify(closing, null, 1)}`

// ---------------------------------------------------------------------------
// Guards — each an explicit, named abort before any agent runs.
// ---------------------------------------------------------------------------

if (hasIssues === hasChunks || (hasChunks && !Array.isArray(INPUT.chunks))) {
  log('give exactly one of args.issues (a flat list) or args.chunks (a list); abort')
  return { abort: true, reason: 'bad-input' }
}
if (unparsed.length) {
  log(`unparseable issue references: ${unparsed.join(' ')} — use owner/name#N or alias#N, optionally followed by labels and title; abort`)
  return { abort: true, reason: 'bad-issues', issues: unparsed }
}
if (CHUNKS.some((c) => c.file) && !INPUT.issue_file) {
  log('args.chunks names chunks but args.issue_file is missing; abort')
  return { abort: true, reason: 'no-issue-file' }
}
const noClone = [...new Set(INLINE.filter((it) => !REPOS.get(it.repo)?.root).map((it) => it.repo))]
if (noClone.length || !REPOS.size) {
  log(`no clone path in args.repos for: ${noClone.join(', ') || '(no repos given)'} — evidence is read from a local clone; abort`)
  return { abort: true, reason: 'no-clone', repos: noClone }
}
if (hasIssues && INLINE.length < FLOOR) {
  log(`${INLINE.length} issue(s) (< ${FLOOR}) — classify them in the main session; abort`)
  return { abort: true, reason: 'below-floor', issues: INLINE.length }
}
if (CHUNKS.length > MAX_CHUNKS) {
  log(`${CHUNKS.length} chunks (> ${MAX_CHUNKS}) — split into several runs; abort without truncating`)
  return { abort: true, reason: 'over-cap', chunks: CHUNKS.length, cap: MAX_CHUNKS }
}

// ---------------------------------------------------------------------------
// Classify, then Verify — one pipeline per chunk.
// ---------------------------------------------------------------------------

phase('Classify')
log(`${CHUNKS.length} chunk(s)${INLINE.length ? `, ${INLINE.length} listed issue(s)` : ''} across ${REPOS.size} repositories`)

// PRESERVE the literal bound and the two inline agent() calls: the scale guard
// counts 5 chunks x 2 stages (10, the default scale-guard limit).
const results = await pipeline(
  CHUNKS.slice(0, 5),
  (c) => agent(CLASSIFY_PROMPT(c), { label: `classify:${c.name}`, phase: 'Classify', schema: CLASSIFY, model: 'opus', effort: 'medium' }),
  async (res, c) => {
    if (!res || !Array.isArray(res.items)) return { name: c.name, items: null, checks: [] }
    // PRESERVE: a row outside its chunk is dropped, never trusted.
    const allowed = c.file ? null : new Set(c.issues.map((it) => it.ref))
    const items = res.items.filter((i) => i && BUCKETS.includes(i.bucket) && (!allowed || allowed.has(i.ref)))
    const closing = items.filter((i) => CLOSING.includes(i.bucket))
    if (!closing.length) return { name: c.name, items, checks: [] }
    const v = await agent(VERIFY_PROMPT(closing), { label: `verify:${c.name}`, phase: 'Verify', schema: VERDICT, model: 'opus', effort: 'high' })
    return { name: c.name, items, checks: v && Array.isArray(v.checks) ? v.checks : null }
  },
)

// ---------------------------------------------------------------------------
// Merge — PRESERVE: a missing check is `unverified`, never upheld; an overturn
// with no corrected bucket goes to a person, never back to a close.
// ---------------------------------------------------------------------------

const rows = []
const missing_chunks = []
CHUNKS.forEach((c, i) => {
  const r = results[i]
  if (!r || !r.items) return missing_chunks.push(c.name)
  const checks = new Map((r.checks ?? []).filter((k) => k && k.ref).map((k) => [k.ref, k]))
  for (const it of r.items) {
    const row = { ...it, chunk: c.name, final_bucket: it.bucket, verified: 'not_checked', check_reason: '' }
    if (CLOSING.includes(it.bucket)) {
      const k = checks.get(it.ref)
      if (!k) row.verified = 'unverified'
      else if (k.upheld === true) Object.assign(row, { verified: 'upheld', check_reason: String(k.reason ?? '') })
      else {
        // A corrected bucket that is itself closing is the skeptic's guess, and nobody
        // re-checks it: route it to a person rather than act on it.
        const to = BUCKETS.includes(k.corrected_bucket) && !CLOSING.includes(k.corrected_bucket) ? k.corrected_bucket : 'needs_person'
        Object.assign(row, { verified: 'overturned', final_bucket: to, check_reason: String(k.reason ?? ''), corrected_bucket: k.corrected_bucket ?? '' })
      }
    }
    rows.push(row)
  }
})

const got = new Set(rows.map((r) => r.ref))
const unclassified = INLINE.filter((it) => !got.has(it.ref)).map((it) => it.ref)
const overturned = rows.filter((r) => r.verified === 'overturned').map((r) => ({ ref: r.ref, from: r.bucket, to: r.final_bucket, reason: r.check_reason }))
const unverified = rows.filter((r) => r.verified === 'unverified').map((r) => r.ref)

const counts = BUCKETS.map((b) => `${b} ${rows.filter((r) => r.final_bucket === b).length}`).join(', ')
log(`${rows.length} row(s): ${counts}; overturned ${overturned.length}, unverified ${unverified.length}`)
if (missing_chunks.length) log(`classifier returned nothing for: ${missing_chunks.join(' ')}`)
if (unclassified.length) log(`no row for: ${unclassified.join(' ')}`)
return { rows, overturned, unverified, unclassified, missing_chunks }
