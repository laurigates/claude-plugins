// Run git-issue-converge's classify.workflow.js against a stub runtime and assert
// on its result. Usage: node run-classify.mjs <classify.workflow.js>
import { readFileSync } from 'node:fs'
import { basename } from 'node:path'

const file = process.argv[2]
const src = readFileSync(file, 'utf8').replace(/^export const meta/m, 'const meta')
const AsyncFunction = Object.getPrototypeOf(async () => {}).constructor
const body = new AsyncFunction('agent', 'parallel', 'pipeline', 'phase', 'log', 'args', src)
const parallel = async (thunks) => Promise.all(thunks.map((t) => t().catch(() => null)))
// Same contract as the runtime: stage(prev, item, index); a later stage still
// runs when an earlier one returned null.
const pipeline = async (items, ...stages) =>
  Promise.all(
    items.map(async (item, i) => {
      let r = item
      for (const [k, s] of stages.entries()) {
        try {
          r = await s(k === 0 ? item : r, item, i)
        } catch {
          return null
        }
      }
      return r
    }),
  )

// script(kind, chunkName, opts, prompt) returns the agent's answer; undefined → null.
async function run(argsIn, script) {
  const sent = []
  const agent = async (prompt, opts) => {
    sent.push({ prompt, opts })
    const [kind, name] = opts.label.split(':')
    const r = script(kind, name, opts, prompt)
    return r === undefined ? null : r
  }
  const result = await body(agent, parallel, pipeline, () => {}, () => {}, argsIn)
  return { result, sent }
}

const item = (ref, bucket = 'actionable_code', extra = {}) => ({
  ref, title: 't', bucket, evidence: 'e', fold_into: '', subsystem: '', size: 's', person_need: '', ...extra,
})

let failed = 0
const check = (name, cond, detail) => {
  console.log(`${cond ? 'PASS' : 'FAIL'} ${basename(file)} ${name}${cond ? '' : ` — ${JSON.stringify(detail)}`}`)
  if (!cond) failed++
}

const REPOS = [
  { repo: 'acme/app', root: '/clones/app', alias: 'app' },
  { repo: 'acme/docs', root: '/clones/docs' },
]
const refs = (n, repo = 'acme/app', from = 1) => Array.from({ length: n }, (_, i) => `${repo}#${from + i} [bug] title ${from + i}`)

// 1. A flat list is cut into chunks of 40; one classifier and one skeptic per
//    chunk; prompts name the right clones; every agent pins model and effort.
{
  const issues = [...refs(50), ...refs(10, 'acme/docs')]
  const r = await run({ repos: REPOS, issues }, (kind, name, opts, prompt) => {
    if (kind === 'classify') {
      const mine = [...prompt.matchAll(/^- (acme\/\w+#\d+)/gm)].map((m) => m[1])
      return { items: mine.map((ref) => item(ref, ref === 'acme/app#1' ? 'fixed_on_main' : 'actionable_code')) }
    }
    return { checks: [{ ref: 'acme/app#1', upheld: true, corrected_bucket: '', reason: 'ok' }] }
  })
  const cls = r.sent.filter((s) => s.opts.label.startsWith('classify:'))
  const ver = r.sent.filter((s) => s.opts.label.startsWith('verify:'))
  check('60 issues → 2 classifiers', cls.length === 2, cls.map((s) => s.opts.label))
  check('first chunk holds 40 issues', (cls[0].prompt.match(/^- acme\/\w+#/gm) ?? []).length === 40, cls[0].prompt)
  check('only the chunk with a closing verdict gets a skeptic', ver.length === 1 && ver[0].prompt.includes('acme/app#1'), ver.map((s) => s.opts.label))
  check('classifier prompt lists each clone', cls[1].prompt.includes('/clones/app') && cls[1].prompt.includes('/clones/docs'), cls[1].prompt)
  check('read-only and no-switch clauses', cls[0].prompt.includes('READ-ONLY') && cls[0].prompt.includes('never check out') && ver[0].prompt.includes('READ-ONLY'), cls[0].prompt)
  check('every agent pins model and effort', r.sent.every((s) => s.opts.model === 'opus' && ['medium', 'high'].includes(s.opts.effort)), r.sent.map((s) => s.opts))
  check('all 60 rows, none unclassified', r.result.rows.length === 60 && r.result.unclassified.length === 0, r.result.unclassified)
  const one = r.result.rows.find((x) => x.ref === 'acme/app#1')
  check('upheld closure keeps its bucket', one.final_bucket === 'fixed_on_main' && one.verified === 'upheld', one)
  check('non-closing rows are not_checked', r.result.rows.filter((x) => x.verified === 'not_checked').length === 59, r.result.rows.slice(0, 2))
  check('no session paths or owner hardcoded', !/laurigates|\/tmp\/claude|\/home\//.test(src), 'source mentions a session path or owner')
}

// 2. The skeptic overturns a verdict; a missing check is unverified; a dead
//    classifier is a missing chunk; a dropped issue is unclassified.
{
  const chunks = [
    { name: 'a', issues: ['app#1', 'app#2', 'app#3', 'app#4'] },
    { name: 'b', issues: ['acme/docs#5'] },
  ]
  const r = await run({ repos: REPOS, chunks }, (kind, name) => {
    if (kind === 'classify' && name === 'b') return undefined
    if (kind === 'classify')
      return { items: [item('acme/app#1', 'parked'), item('acme/app#2', 'plan_item', { fold_into: 'acme/app#90' }), item('acme/app#3'), item('acme/app#77')] }
    return { checks: [{ ref: 'acme/app#1', upheld: false, corrected_bucket: 'actionable_code', reason: 'still reproduces' }] }
  })
  const row = (ref) => r.result.rows.find((x) => x.ref === ref)
  check('overturned verdict takes the corrected bucket', row('acme/app#1')?.final_bucket === 'actionable_code' && row('acme/app#1')?.verified === 'overturned', row('acme/app#1'))
  check('overturned listed', r.result.overturned.length === 1 && r.result.overturned[0].ref === 'acme/app#1', r.result.overturned)
  check('closure without a check is unverified', row('acme/app#2')?.verified === 'unverified' && r.result.unverified.includes('acme/app#2'), row('acme/app#2'))
  check('dead classifier → missing chunk', JSON.stringify(r.result.missing_chunks) === '["b"]', r.result.missing_chunks)
  check('dropped issue → unclassified', r.result.unclassified.includes('acme/app#4') && r.result.unclassified.includes('acme/docs#5'), r.result.unclassified)
  check('ref outside the chunk is dropped', !row('acme/app#77'), row('acme/app#77'))
}

// 3. A dead skeptic leaves every closure in its chunk unverified, and an
//    overturn with no corrected bucket goes to needs_person.
{
  const issues = refs(25)
  const r1 = await run({ repos: REPOS, issues }, (kind) =>
    kind === 'classify' ? { items: issues.map((l) => item(l.split(' ')[0], 'parked')) } : undefined)
  check('dead skeptic → all closures unverified', r1.result.unverified.length === 25, r1.result.unverified.length)
  const r2 = await run({ repos: REPOS, issues }, (kind) =>
    kind === 'classify'
      ? { items: issues.map((l) => item(l.split(' ')[0], 'parked')) }
      : { checks: [{ ref: 'acme/app#1', upheld: false, reason: 'unsure' }] })
  check('overturn without a corrected bucket → needs_person', r2.result.rows.find((x) => x.ref === 'acme/app#1').final_bucket === 'needs_person', r2.result.rows[0])
  const r3 = await run({ repos: REPOS, issues }, (kind) =>
    kind === 'classify'
      ? { items: issues.map((l) => item(l.split(' ')[0], 'fixed_on_main')) }
      : { checks: [{ ref: 'acme/app#1', upheld: false, corrected_bucket: 'parked', reason: 'unsure' }] })
  check('overturn into another closing bucket → needs_person', r3.result.rows.find((x) => x.ref === 'acme/app#1').final_bucket === 'needs_person', r3.result.rows[0])
}

// 4. Chunks named in an issue file are read by the agent, not by the script.
{
  const r = await run({ repos: REPOS, chunks: ['c1', 'c2'], issue_file: '/data/chunks.json' }, (kind) =>
    kind === 'classify' ? { items: [item('acme/app#1')] } : { checks: [] })
  const cls = r.sent.filter((s) => s.opts.label.startsWith('classify:'))
  check('one classifier per named chunk', cls.length === 2 && cls[0].prompt.includes('/data/chunks.json') && cls[0].prompt.includes('"c1"'), cls.map((s) => s.prompt.slice(0, 80)))
  check('file chunks report no unclassified', r.result.unclassified.length === 0, r.result.unclassified)
}

// 5. The bucket enum is closed and shared by both schemas; context reaches the prompt.
{
  const issues = refs(20)
  const r = await run({ repos: REPOS, issues, context: 'CUSTOM-CONTEXT' }, (kind) =>
    kind === 'classify' ? { items: [item('acme/app#1', 'fixed_on_main')] } : { checks: [] })
  const cs = r.sent[0].opts.schema
  const vs = r.sent.find((s) => s.opts.label.startsWith('verify:')).opts.schema
  const enumC = cs.properties.items.items.properties.bucket.enum
  check('eight buckets', JSON.stringify(enumC) === JSON.stringify(['fixed_on_main', 'plan_item', 'verification_only', 'followup_of_merged_pr', 'parked', 'actionable_code', 'needs_person', 'standing_queue']), enumC)
  check('skeptic shares the enum', JSON.stringify(vs.properties.checks.items.properties.corrected_bucket.enum.filter(Boolean)) === JSON.stringify(enumC), vs)
  check('context reaches the prompt', r.sent[0].prompt.includes('CUSTOM-CONTEXT'), r.sent[0].prompt)
}

// 6. Guards abort before any agent runs.
const guard = async (name, a, reason) => {
  const r = await run(a, () => ({ items: [] }))
  check(name, r.result.abort === true && r.result.reason === reason && r.sent.length === 0, r.result)
}
await guard('over the chunk cap aborts without truncating', { repos: REPOS, issues: refs(201) }, 'over-cap')
await guard('a small backlog is below the floor', { repos: REPOS, issues: refs(5) }, 'below-floor')
await guard('a repository with no clone aborts', { repos: REPOS, issues: [...refs(20), 'other/x#2'] }, 'no-clone')
await guard('an unparseable reference aborts', { repos: REPOS, issues: [...refs(20), 'nonsense'] }, 'bad-issues')
await guard('named chunks without an issue file abort', { repos: REPOS, chunks: ['c1'] }, 'no-issue-file')
await guard('both issues and chunks abort', { repos: REPOS, issues: refs(20), chunks: [{ name: 'a', issues: ['app#1'] }] }, 'bad-input')
await guard('neither issues nor chunks abort', { repos: REPOS }, 'bad-input')

// 7. Exactly at the cap every chunk gets a classifier.
{
  const r = await run({ repos: REPOS, issues: refs(200) }, (kind) => (kind === 'classify' ? { items: [] } : { checks: [] }))
  check('200 issues → 5 classifiers', r.sent.filter((s) => s.opts.label.startsWith('classify:')).length === 5, r.sent.length)
}

process.exit(failed ? 1 : 0)
