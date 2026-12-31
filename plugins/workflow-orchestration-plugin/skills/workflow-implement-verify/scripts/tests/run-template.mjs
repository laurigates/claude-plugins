// Run a workflow template against a stub runtime and assert on its result.
// Usage: node run-template.mjs <template.workflow.js>
//        node run-template.mjs <template.workflow.js> --print <scenario.json>
// --print runs one scenario, { args, agents: { <label>: <return value> } }, and
// prints what the template returns, so test-land-held.sh reads real rows.
// Each scenario scripts agent() returns by label prefix and checks the rows.
import { readFileSync } from 'node:fs'
import { basename } from 'node:path'

const file = process.argv[2]
const src = readFileSync(file, 'utf8').replace(/^export const meta/m, 'const meta')
const AsyncFunction = Object.getPrototypeOf(async () => {}).constructor
const body = new AsyncFunction('agent', 'parallel', 'pipeline', 'phase', 'log', 'args', src)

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
const parallel = async (thunks) => Promise.all(thunks.map((t) => t().catch(() => null)))

async function run(argsIn, script) {
  const calls = []
  const sent = {}
  const agent = async (prompt, opts) => {
    calls.push(opts.label)
    sent[opts.label] = { prompt, opts }
    const kind = opts.label.split(':')[0]
    const unit = opts.label.split(':')[1]
    const r = script(kind, unit)
    return r === undefined ? null : r
  }
  const result = await body(agent, parallel, pipeline, () => {}, () => {}, argsIn)
  return { result, calls, sent }
}

if (process.argv[3] === '--print') {
  const { args, agents } = JSON.parse(readFileSync(process.argv[4], 'utf8'))
  const { result } = await run(args, (kind, unit) => agents[unit === undefined ? kind : `${kind}:${unit}`])
  console.log(JSON.stringify(result))
  process.exit(0)
}

const fix = (unit, extra = {}) => ({
  unit, branch: `fix/${unit}`, status: 'done', head_sha: 'abc1234', commits: ['abc1234 fix'], items: [], gates: [], ...extra,
})
const verdict = (unit, v) => ({
  unit, verdict: v, gates_reproduced: [], claims_not_reproduced: [], mutant_replays: [],
  new_defects: v === 'fix-needed' ? [{ severity: 'major', where: 'a.js:1', problem: 'p', fix: 'f' }] : [], summary: '',
})

let failed = 0
const check = (name, cond, detail) => {
  console.log(`${cond ? 'PASS' : 'FAIL'} ${basename(file)} ${name}${cond ? '' : ` — ${JSON.stringify(detail)}`}`)
  if (!cond) failed++
}
const statuses = (r) => Object.fromEntries((r.result.rows ?? []).map((x) => [x.unit, x.status]))

const isImpl = basename(file).startsWith('implement-verify')
const first = isImpl ? 'implement' : 'fix'
const units = (ids) =>
  isImpl ? { units: ids.map((id) => ({ id, branch: `fix/${id}` })) }
         : { units: ids.map((id) => ({ id, branch: `fix/${id}`, findings: [{ text: 'x' }] })) }

// 1. A dead verifier is UNVERIFIED, never a pass, and is never landed.
{
  const r = await run(units(['a', 'b']), (k, u) =>
    k === first ? fix(u) : k === 'verify' ? (u === 'a' ? null : verdict(u, 'pass')) : k === 'finalise' ? { prs: [], pushed: [] } : undefined)
  check('null verdict → UNVERIFIED', statuses(r).a === 'UNVERIFIED', statuses(r))
  check('null verdict not in finalisePlan', !r.result.finalisePlan.some((p) => p.unit === 'a'), r.result.finalisePlan)
  check('pass verdict → PASS and landed', statuses(r).b === 'PASS' && r.calls.filter((c) => c === 'finalise').length === 1, r.calls)
}
// 2. fix-needed → one repair + re-verify; a dead re-verifier is UNVERIFIED.
{
  const r = await run(units(['a', 'b']), (k, u) =>
    k === first ? fix(u) : k === 'verify' ? verdict(u, 'fix-needed') : k === 'repair' ? fix(u, { head_sha: 'def5678' })
      : k === 'reverify' ? (u === 'a' ? verdict(u, 'pass') : null) : k === 'finalise' ? { prs: [], pushed: [] } : undefined)
  check('repaired + pass → REPAIRED_PASS', statuses(r).a === 'REPAIRED_PASS', statuses(r))
  check('dead re-verifier → UNVERIFIED', statuses(r).b === 'UNVERIFIED', statuses(r))
  check('exactly one repair per unit', r.calls.filter((c) => c.startsWith('repair:')).length === 2, r.calls)
  check('landed head is the repaired tip', r.result.finalisePlan[0]?.head_sha === 'def5678', r.result.finalisePlan)
}
// 3. reject never triggers a repair.
{
  const r = await run(units(['a', 'b']), (k, u) => (k === first ? fix(u) : k === 'verify' ? verdict(u, 'reject') : undefined))
  check('reject → REJECTED, no repair', statuses(r).a === 'REJECTED' && !r.calls.some((c) => c.startsWith('repair')), r.calls)
}
// 4. repairRounds 0 leaves fix-needed as FIX_NEEDED.
{
  const r = await run({ ...units(['a', 'b']), repairRounds: 0 }, (k, u) => (k === first ? fix(u) : k === 'verify' ? verdict(u, 'fix-needed') : undefined))
  check('repairRounds 0 → FIX_NEEDED', statuses(r).a === 'FIX_NEEDED' && !r.calls.some((c) => c.startsWith('repair')), r.calls)
}
// 5. A dead first-stage agent is FAILED and gets no verifier.
{
  const r = await run(units(['a', 'b']), (k, u) => (k === first ? (u === 'a' ? null : fix(u)) : k === 'verify' ? verdict(u, 'pass') : { prs: [], pushed: [] }))
  check('dead author → FAILED, unverified', statuses(r).a === 'FAILED' && !r.calls.includes('verify:a'), r.calls)
}
// 6. Over the cap: abort before any agent runs.
{
  const r = await run(units(['a', 'b', 'c', 'd', 'e', 'f']), () => fix('x'))
  check('over-cap aborts with zero agents', r.result.abort === true && r.result.reason === 'over-cap' && r.calls.length === 0, r)
}
// 7. land local: no finalise agent.
{
  const r = await run({ ...units(['a', 'b']), land: 'local' }, (k, u) => (k === first ? fix(u) : verdict(u, 'pass')))
  check('land local → no finalise', !r.calls.includes('finalise') && r.result.finalisePlan.length === 2, r.calls)
}
// 7b. An author that reports the branch name as head_sha (#4243): a pass lands the
//     commit the verifier names, and clears nothing when the verifier names none.
{
  const only = (script) => (k, u) => (u === 'z' ? null : script(k, u)) // z is dead: implement-verify needs two units
  const named = (head, seen) => only((k, u) =>
    k === first ? fix(u, { head_sha: head }) : k === 'verify' ? { ...verdict(u, 'pass'), ...(seen ? { head_sha: seen } : {}) } : { prs: [], pushed: [] })
  for (const head of ['fix/a', 'HEAD', 'abc12']) {
    const lands = await run({ ...units(['a', 'z']), land: 'local' }, named(head, 'def5678'))
    check(`author head ${head}: the verifier's commit lands`,
      statuses(lands).a === 'PASS' && lands.result.finalisePlan[0]?.head_sha === 'def5678' && lands.result.rows[0].fix.head_sha === 'def5678', lands.result)
    for (const seen of ['fix/a', '']) {
      const held = await run(units(['a', 'z']), named(head, seen))
      check(`author head ${head}, verifier head ${JSON.stringify(seen)} → UNVERIFIED`,
        statuses(held).a === 'UNVERIFIED' && !held.result.finalisePlan.length && !held.calls.includes('finalise'), held.result)
    }
  }
  const own = await run({ ...units(['a', 'z']), land: 'local' }, named('abc1234', 'fix/a'))
  check('author head that is a commit is kept', statuses(own).a === 'PASS' && own.result.finalisePlan[0].head_sha === 'abc1234', own.result)
  const repaired = (seen) => run({ ...units(['a', 'z']), land: 'local' }, only((k, u) =>
    k === first ? fix(u) : k === 'verify' ? verdict(u, 'fix-needed') : k === 'repair' ? fix(u, { head_sha: 'fix/a' }) : { ...verdict(u, 'pass'), head_sha: seen }))
  const ok = await repaired('eee1111')
  check('repairer head fix/a: the re-verifier\'s commit lands', statuses(ok).a === 'REPAIRED_PASS' && ok.result.finalisePlan[0]?.head_sha === 'eee1111', ok.result)
  const no = await repaired('fix/a')
  check('repairer and re-verifier both name the branch → UNVERIFIED', statuses(no).a === 'UNVERIFIED' && !no.result.finalisePlan.length, no.result)
}

// 7c. A verdict that is fix-needed over a gate, a mutant or a sweep gap alone
//     tells the repairer which (#4243); what matched or was killed is left out.
{
  const r = await run({ ...units(['a', 'z']), land: 'local' }, (k, u) =>
    k === first || k === 'repair' ? fix(u) : k === 'verify'
      ? { ...verdict(u, 'fix-needed'), new_defects: [],
          gates_reproduced: [{ command: 'BAD-GATE', exit_code: 1, matches_claim: false }, { command: 'GOOD-GATE', exit_code: 0, matches_claim: true }],
          mutant_replays: [{ mutant: 'LIVE-MUTANT', killed: false }, { mutant: 'DEAD-MUTANT', killed: true }], sweep_gaps: ['OTHER-SITE'] }
      : verdict(u, 'pass'))
  const p = (r.sent['repair:a']?.prompt ?? '').split('Findings to close')[1] ?? ''
  check('the repairer is told of an unmatched gate, a live mutant and a sweep gap', ['BAD-GATE', 'LIVE-MUTANT', 'OTHER-SITE'].every((x) => p.includes(x)), p)
  check('and not of what held', !p.includes('GOOD-GATE') && !p.includes('DEAD-MUTANT'), p)
}

// 8. A dead repairer keeps the verifier's answer: FIX_NEEDED, not UNVERIFIED.
{
  const r = await run(units(['a', 'b']), (k, u) =>
    k === first ? fix(u) : k === 'verify' ? verdict(u, 'fix-needed') : k === 'repair' ? null : undefined)
  check('dead repairer → FIX_NEEDED', statuses(r).a === 'FIX_NEEDED' && !r.calls.some((c) => c.startsWith('reverify')), statuses(r))
}
// 9. A repairer that rejects every finding (no-change) and then passes re-verify is landed.
{
  const r = await run(units(['a', 'b']), (k, u) =>
    k === first ? fix(u) : k === 'verify' ? verdict(u, 'fix-needed') : k === 'repair' ? fix(u, { status: 'no-change' })
      : k === 'reverify' ? verdict(u, 'pass') : { prs: [], pushed: [] })
  check('repair no-change + pass → REPAIRED_PASS', statuses(r).a === 'REPAIRED_PASS' && r.result.finalisePlan.length === 2, statuses(r))
}
// 10. The author's PR text and issue links survive a repair that returns empty ones.
{
  const r = await run({ ...units(['a', 'b']), land: 'local' }, (k, u) =>
    k === first ? fix(u, { pr_title: 'fix(a): t', pr_body: 'body', fixes_issues: [42], commits: ['abc1234 fix'] })
      : k === 'verify' ? verdict(u, 'fix-needed')
      : k === 'repair' ? fix(u, { head_sha: 'def5678', pr_title: '', pr_body: '', fixes_issues: [], commits: ['def5678 repair'] })
      : verdict(u, 'pass'))
  const row = r.result.rows.find((x) => x.unit === 'a')
  check('repair keeps pr_title/body and Fixes', row.fix.pr_title === 'fix(a): t' && row.fix.pr_body === 'body' && row.fix.fixes_issues.includes(42), row.fix)
  check('repair accumulates commits', row.fix.commits.length === 2 && row.fix.head_sha === 'def5678', row.fix)
}
// 11. Exactly at the cap: every unit gets a row (a narrower slice would drop one silently).
{
  const ids = ['a', 'b', 'c', 'd', 'e']
  const r = await run({ ...units(ids), land: 'local' }, (k, u) => (k === first ? fix(u) : verdict(u, 'pass')))
  check('5 units → 5 PASS rows', ids.every((id) => statuses(r)[id] === 'PASS') && r.result.rows.length === 5, statuses(r))
}
// 12. Only PASS/REPAIRED_PASS reach the landing plan.
{
  const r = await run(units(['a', 'b']), (k, u) => (k === first ? fix(u) : verdict(u, u === 'a' ? 'reject' : 'pass')))
  check('REJECTED not landed', !r.result.finalisePlan.some((p) => p.unit === 'a') && r.result.finalisePlan.length === 1, r.result.finalisePlan)
}
// 13. Two units on one branch abort before any agent runs.
{
  const base = units(['a', 'b'])
  base.units[1].branch = base.units[0].branch
  const r = await run(base, () => fix('x'))
  check('shared branch aborts', r.result.reason === 'shared-branch' && r.calls.length === 0, r.result)
}
// 14. The repair brief reads the branch's PR state before any other work, and
// a merged or closed PR means stop and report, never a new PR (#3589).
{
  const r = await run({ ...units(['a', 'b']), repo: 'o/r', land: 'local' }, (k, u) =>
    k === first ? fix(u) : k === 'verify' ? verdict(u, 'fix-needed') : k === 'repair' ? fix(u) : verdict(u, 'pass'))
  const p = r.sent['repair:a']?.prompt ?? ''
  const at = p.indexOf('gh pr list -R o/r --head fix/a --state all --json number,state,headRefOid')
  check('repair prompt reads PR state first', at !== -1 && at < p.indexOf('Work in your own worktree'), p)
  check('repair prompt: MERGED or CLOSED → blocked, no new PR', /MERGED or CLOSED[^\n]*commit nothing[^\n]*"blocked"/.test(p) && /do not open a PR/.test(p), p)
  // --state all returns every PR ever opened from the branch name, so a reused
  // name can list an old MERGED PR beside the OPEN one: the OPEN entry wins.
  check('repair prompt: an OPEN entry wins over older MERGED/CLOSED ones',
    /An OPEN entry wins/.test(p) && /no entry is OPEN and a MERGED or CLOSED entry counts → stop/.test(p)
      && !/^MERGED or CLOSED → stop/m.test(p), p)
  // The list matches by branch name, not commits: a reused name whose only PR is
  // an old MERGED one must not stop the repair. A MERGED/CLOSED entry counts only
  // when its headRefOid is the branch tip or an ancestor of it.
  check('repair prompt: MERGED/CLOSED counts only when its headRefOid is an ancestor of the branch',
    /merge-base --is-ancestor <headRefOid> fix\/a/.test(p) && /fails the test is earlier work on a reused name: ignore it/.test(p), p)
  // A headRefOid pushed from another clone is not in the local object store and
  // can be ahead of the local tip, so the brief fetches the PR head, tests both
  // directions, and counts an entry it cannot fetch rather than ignoring it (#3642).
  check('repair prompt: fetches the PR head before the ancestry test',
    /fetch origin -q pull\/<number>\/head/.test(p), p)
  check('repair prompt: a PR head ahead of the branch tip also counts',
    /merge-base --is-ancestor fix\/a <headRefOid>/.test(p), p)
  check('repair prompt: an unfetchable PR head counts, not ignored',
    /If the fetch fails, the entry counts/.test(p) && !/a headRefOid git does not have counts as not an ancestor/.test(p), p)
}
// 14b. Both finalise briefs apply the same rule: OPEN wins, and a MERGED/CLOSED
// entry skips the branch only when its headRefOid is head_sha or an ancestor.
{
  const r = await run(units(['a', 'b']), (k, u) => (k === first ? fix(u) : k === 'verify' ? verdict(u, 'pass') : { prs: [], pushed: [] }))
  const p = r.sent.finalise?.prompt ?? ''
  check('finalise reads headRefOid and tests ancestry against head_sha',
    /--state all --json number,state,headRefOid/.test(p) && /merge-base --is-ancestor <headRefOid> <head_sha>/.test(p), p)
  check('finalise fetches the PR head and tests both directions (#3642)',
    /fetch origin -q pull\/<number>\/head/.test(p) && /merge-base --is-ancestor <head_sha> <headRefOid>/.test(p)
      && /cannot be fetched/.test(p) && !/a headRefOid git does not have counts as not an ancestor/.test(p), p)
  check('finalise: OPEN wins; a MERGED/CLOSED entry failing the test is ignored',
    /An OPEN entry wins/.test(p) && /earlier work on a reused branch name: ignore it/.test(p), p)
}
// 15. A repairer that stopped on a merged PR (blocked) is BLOCKED, not re-verified, not landed.
{
  const r = await run(units(['a', 'b']), (k, u) =>
    k === first ? fix(u) : k === 'verify' ? verdict(u, 'fix-needed')
      : k === 'repair' ? fix(u, { status: 'blocked', blockers: ['PR #7 is MERGED'] })
      : k === 'reverify' ? verdict(u, 'pass') : { prs: [], pushed: [] })
  check('blocked repair → BLOCKED', statuses(r).a === 'BLOCKED', statuses(r))
  check('blocked repair → no re-verify', !r.calls.some((c) => c.startsWith('reverify')), r.calls)
  check('blocked repair → not landed', r.result.finalisePlan.length === 0 && !r.calls.includes('finalise'), r.result.finalisePlan)
}
// 16. The issue-reading instruction comes from args.issueRead (#3649): absent, the
// briefs keep the gh wording; supplied, it replaces that wording in every brief
// that tells an agent to read the unit's issues (a cloud session has no gh).
{
  const withIssues = (extra = {}) => {
    const a = units(['a', 'b'])
    a.units.forEach((u, i) => { u.issues = [40 + i] })
    return { ...a, land: 'local', ...extra }
  }
  const script = (k, u) =>
    k === first ? fix(u) : k === 'verify' ? verdict(u, 'fix-needed') : k === 'repair' ? fix(u, { head_sha: 'def5678' }) : verdict(u, 'pass')
  const briefs = isImpl ? ['implement:a', 'verify:a', 'reverify:a'] : ['verify:a', 'reverify:a']
  const gh = 'gh issue view <n> --comments'
  const def = await run(withIssues(), script)
  check('issueRead absent → every issue brief keeps the gh wording',
    briefs.every((l) => (def.sent[l]?.prompt ?? '').includes(gh)), briefs.map((l) => def.sent[l]?.prompt))
  const mcp = 'mcp__github__issue_read with method get, then method get_comments'
  const sub = await run(withIssues({ issueRead: mcp }), script)
  check('issueRead supplied → it replaces the gh wording in every issue brief',
    briefs.every((l) => { const p = sub.sent[l]?.prompt ?? ''; return p.includes(mcp) && !p.includes('gh issue view') }),
    briefs.map((l) => sub.sent[l]?.prompt))
}
// 17. A repair rewrites the PR body (#3650): the author drafts pr_body before its
// verifier runs, so after a repair it can describe the branch before the repair
// commit (stale test counts on mcu-tinkering-lab #1119 and #1121). The repair
// brief carries the author's body and asks for it rewritten; mergeRepair prefers
// the rewrite. The verifier brief names the convention the hold reads.
{
  const stale = 'AUTHOR-BODY: 802 tests, 8 failures and 3 errors at base'
  const r = await run({ ...units(['a', 'b']), land: 'local' }, (k, u) =>
    k === first ? fix(u, { pr_title: 'fix(a): t', pr_body: stale })
      : k === 'verify' ? verdict(u, 'fix-needed')
      : k === 'repair' ? fix(u, { head_sha: 'def5678', pr_body: 'REWRITTEN: 803 tests' })
      : verdict(u, 'pass'))
  const p = r.sent['repair:a']?.prompt ?? ''
  check('repair prompt carries the author\'s pr_body', p.includes(stale), p)
  check('repair prompt asks for pr_body rewritten for the branch as it now stands',
    /pr_body[^\n]*rewritten for the branch as it now stands/.test(p), p)
  const row = r.result.rows.find((x) => x.unit === 'a')
  check('mergeRepair prefers the repairer\'s rewritten pr_body', row.fix.pr_body === 'REWRITTEN: 803 tests', row.fix)
  const v = r.sent['verify:a']?.prompt ?? ''
  check('verify prompt checks pr_body and reports a stale one with where "pr_body"',
    /pr_body[^\n]*where "pr_body"/.test(v), v)
}
// 13. A defect located only in the author's report is reported, never a reason
// to repair, even when the verifier says fix-needed (#4123).
{
  const rep = (where) => ({ severity: 'major', where, problem: 'stale entry', fix: 'drop it' })
  const code = { severity: 'major', where: 'a.js:1', problem: 'CODE-DEFECT', fix: 'f' }
  const go = (v) => run({ ...units(['a', 'b']), land: 'local' }, (k, u) =>
    k === first ? fix(u) : k === 'verify' ? (u === 'a' ? { ...verdict(u, 'fix-needed'), ...v } : verdict(u, 'pass'))
      : k === 'repair' ? fix(u, { head_sha: 'def5678' }) : verdict(u, 'pass'))
  for (const where of ['author_report', 'followups[2]', 'decisions_for_user', "author's report: followups", 'author_report.followups[0]', 'decisions_for_user[1].question']) {
    const r = await go({ new_defects: [rep(where)] })
    const row = r.result.rows.find((x) => x.unit === 'a')
    check(`report-only defect (${where}) → PASS, no repair`, row.status === 'PASS' && !r.calls.includes('repair:a'), r.calls)
    check(`report-only defect (${where}) stays in the row`, row.verdicts[0].new_defects.length === 1 && Boolean(row.verdicts[0].overruled), row.verdicts)
  }
  const keeps = {
    'a file named like the report': { new_defects: [rep('followups.js:3')] },
    'a claim that did not reproduce': { new_defects: [rep('followups')], claims_not_reproduced: ['gate x'] },
    'an open item': { new_defects: [rep('followups')], items_not_closed: ['F1'] },
    'a sweep gap': { new_defects: [rep('followups')], sweep_gaps: ['b.js'] },
    'an unmatched gate': { new_defects: [rep('followups')], gates_reproduced: [{ command: 'x', exit_code: 1, matches_claim: false }] },
    'a surviving mutant': { new_defects: [rep('followups')], mutant_replays: [{ mutant: 'm', killed: false }] },
    'no defect listed': { new_defects: [] },
  }
  for (const where of ['author_report and src/a.js:12', 'author_report, pr_body', 'followups.js', 'followups.md', 'followups.test.js:3', 'followups/a.js']) {
    keeps[`where "${where}"`] = { new_defects: [rep(where)] }
  }
  for (const [name, v] of Object.entries(keeps)) {
    const r = await go(v)
    check(`fix-needed stands with ${name}`, r.calls.includes('repair:a'), r.calls)
  }
  const mixed = await go({ new_defects: [rep('followups'), code] })
  const brief = mixed.sent['repair:a']?.prompt ?? ''
  check('the repair brief gets the code defect, not the report-only one', /CODE-DEFECT/.test(brief) && !/stale entry/.test(brief), brief)
}
// 14. pr.followupsTracker reaches the verifier (and the author), and a value
// that is not owner/repo#N aborts (#4123).
{
  const go = (pr) => run({ ...units(['a', 'b']), land: 'local', pr }, (k, u) => (k === first ? fix(u) : verdict(u, 'pass')))
  const on = await go({ followupsTracker: 'own/repo#7' })
  const off = await go({})
  check('tracker reaches the verify prompt', /tracked in own\/repo#7/.test(on.sent['verify:a']?.prompt ?? ''), on.sent['verify:a'])
  check('no tracker → no tracker text', !/post-merge/i.test(off.sent['verify:a']?.prompt + off.sent[`${first}:a`]?.prompt), off.calls)
  if (isImpl) check('the author brief ends pr_body with the tracker', /^Post-merge checks: own\/repo#7$/m.test(on.sent['implement:a']?.prompt ?? ''), on.sent['implement:a'])
  for (const bad of ['#7', 'repo#7', 'https://github.com/own/repo/issues/7']) {
    const r = await go({ followupsTracker: bad })
    check(`tracker "${bad}" aborts`, r.result.reason === 'bad-followups-tracker' && r.calls.length === 0, r.result)
  }
}
// 15. Every agent of a run shares the session's scratch directory, so a fixed
// file name there is another agent's file too: each brief asks for a directory
// of its own (#4235).
{
  const r = await run({ ...units(['a', 'b']) }, (k, u) =>
    k === first ? fix(u) : k === 'verify' ? verdict(u, 'fix-needed') : k === 'repair' ? fix(u, { head_sha: 'def5678' })
      : k === 'reverify' ? verdict(u, 'pass') : { prs: [], pushed: [] })
  for (const l of [`${first}:a`, 'verify:a', 'repair:a', 'reverify:a', 'finalise']) {
    check(`${l} brief: scratch files go in a directory of the agent's own`,
      /`mktemp -d`[^\n]*every scratch file/.test(r.sent[l]?.prompt ?? ''), r.sent[l]?.prompt)
  }
}
// 16. head_sha from an author or repairer that names its branch (#4243): the
// commit the last verifier checked replaces it, and with none the unit is not landed.
for (const [at, name] of [[first, 'fix/a'], [first, 'HEAD'], ['repair', 'fix/a']]) {
  const go = (sha, of = ['a', 'b']) => run({ ...units(['a', 'b']), land: 'local' }, (k, u) => {
    const head = k === at && u === 'a' ? { head_sha: name } : {}
    if (k === first || k === 'repair') return fix(u, head)
    return { ...verdict(u, k === 'verify' && at === 'repair' ? 'fix-needed' : 'pass'), ...(of.includes(u) ? sha : {}) }
  })
  const none = await go({})
  check(`${at} names ${name}, verifier names no commit → UNVERIFIED, not landed`,
    statuses(none).a === 'UNVERIFIED' && !none.result.finalisePlan.some((p) => p.unit === 'a') && none.result.finalisePlan.length === 1, none.result)
  const pinned = await go({ head_sha: 'def5678' }, ['a'])
  check(`${at} names ${name}, verifier names a commit → that commit is landed`,
    pinned.result.finalisePlan.find((p) => p.unit === 'a')?.head_sha === 'def5678', pinned.result)
  check(`${at} names ${name}: a real SHA in the other unit is kept`,
    pinned.result.finalisePlan.find((p) => p.unit === 'b')?.head_sha === 'abc1234', pinned.result)
}
// The verifier checked another commit than the one the author names: landing the
// author's would land something nobody verified. An abbreviation is the same commit.
for (const [sha, lands] of [['def5678', false], ['ABC1234' + '0'.repeat(33), true]]) {
  const r = await run({ ...units(['a', 'b']), land: 'local' }, (k, u) =>
    k === first ? fix(u) : { ...verdict(u, 'pass'), ...(u === 'a' ? { head_sha: sha } : {}) })
  check(`verifier checked ${sha.slice(0, 12)}, author names abc1234 → ${lands ? 'landed' : 'UNVERIFIED'}`,
    statuses(r).a === (lands ? 'PASS' : 'UNVERIFIED') && r.result.finalisePlan.length === (lands ? 2 : 1), r.result)
}
// 17. A fix-needed verdict that rests only on a gate, a mutant or a sweep gap
// tells the repairer what it is (#4243).
const LONE = {
  gate: { gates_reproduced: [{ command: 'LONE-GATE', exit_code: 1, matches_claim: false }, { command: 'GOOD-GATE', exit_code: 0, matches_claim: true }] },
  mutant: { mutant_replays: [{ mutant: 'LONE-MUTANT', killed: false }, { mutant: 'GOOD-MUTANT', killed: true }] },
  sweep: { sweep_gaps: ['LONE-SWEEP'] },
}
for (const [what, v] of Object.entries(LONE)) {
  const r = await run({ ...units(['a', 'b']), land: 'local' }, (k, u) =>
    k === first || k === 'repair' ? fix(u) : k === 'verify' ? { ...verdict(u, 'fix-needed'), new_defects: [], ...v } : verdict(u, 'pass'))
  const p = (r.sent['repair:a']?.prompt ?? '').split('Findings to close')[1] ?? ''
  check(`repair brief lists a lone ${what}, and not one that is fine`, /LONE-/.test(p) && !/GOOD-/.test(p), p)
}
if (isImpl) {
  // 12. Finalise holds a unit whose clearing verdict flags the PR body (#3650,
  // decision option 3): the rewrite in the repair brief catches most stale
  // bodies; this hold stops the rest from being opened as drafted.
  {
    const bodyDefect = { severity: 'minor', where: 'pr_body', problem: 'says 802 tests; the suite has 803', fix: 'update the count' }
    // A file:line whose path contains pr-body is a code defect, not the body.
    const codeDefect = { severity: 'minor', where: 'scripts/pr-body.sh:12', problem: 'p', fix: 'f' }
    const r = await run(units(['a', 'b', 'c']), (k, u) =>
      k === 'implement' ? fix(u, { pr_body: 'body' })
        : k === 'verify' ? (u === 'c' ? { ...verdict(u, 'pass'), new_defects: [bodyDefect] } : verdict(u, 'fix-needed'))
        : k === 'repair' ? fix(u, { head_sha: 'def5678' })
        : k === 'reverify' ? { ...verdict(u, 'pass'), new_defects: [u === 'a' ? bodyDefect : codeDefect] }
        : k === 'finalise' ? { prs: [] } : undefined)
    check('re-verifier flags pr_body → HELD_PR_BODY', statuses(r).a === 'HELD_PR_BODY', statuses(r))
    check('first verifier flags pr_body on a PASS → HELD_PR_BODY', statuses(r).c === 'HELD_PR_BODY', statuses(r))
    check('a non-body minor defect still lands, even on a path naming pr-body', statuses(r).b === 'REPAIRED_PASS', statuses(r))
    check('held units are not in finalisePlan', r.result.finalisePlan.map((p) => p.unit).join() === 'b', r.result.finalisePlan)
    check('finalise brief never sees a held unit', !/"unit": "(a|c)"/.test(r.sent.finalise?.prompt ?? ''), r.sent.finalise?.prompt)
    // Only held units: no finalise agent at all.
    const only = await run(units(['a', 'b']), (k, u) =>
      k === 'implement' ? fix(u) : k === 'verify' ? { ...verdict(u, 'pass'), new_defects: [{ ...bodyDefect, where: 'PR body' }] } : { prs: [] })
    check('all units held → no finalise agent', !only.calls.includes('finalise') && only.result.finalisePlan.length === 0, only.calls)
  }
  // 8. no-change is its own outcome and skips the verifier.
  const r = await run(units(['a', 'b']), (k, u) => (k === 'implement' ? fix(u, { status: 'no-change' }) : verdict(u, 'pass')))
  check('no-change → NO_CHANGE, unverified', statuses(r).a === 'NO_CHANGE' && !r.calls.some((c) => c.startsWith('verify')), r.calls)
  check('NO_CHANGE not landed', r.result.finalisePlan.length === 0 && !r.calls.includes('finalise'), r.result.finalisePlan)
  // 9. A single unit is below the floor.
  const one = await run(units(['a']), () => fix('a'))
  check('one unit aborts below floor', one.result.reason === 'below-floor' && one.calls.length === 0, one)
  // The implement brief caps follow-up volume: 7 units returned 52 followups
  // without it, about 12 with it (#3605).
  {
    const capped = await run({ ...units(['a', 'b']), land: 'local' }, (k, u) => (k === 'implement' ? fix(u) : verdict(u, 'pass')))
    const p = capped.sent['implement:a']?.prompt ?? ''
    check('implement prompt caps followups', /put pre-existing problems in followups, not the diff\.[^\n]*Keep followups to defects worth an issue/.test(p), p)
  }
  // 10. Units in two repositories: each unit's repo, root and gates reach its own
  // prompts, a foreign unit's agents make worktrees under its root, and the
  // landing plan names each unit's repository.
  {
    const two = {
      repo: 'run/repo', root: '/clones/run', gates: ['bash run-gate.sh'],
      units: [
        { id: 'a', branch: 'fix/a' },
        { id: 'b', branch: 'fix/a', repo: 'other/repo', root: '/clones/other/', gates: ['bash b-gate.sh'] },
      ],
    }
    const r = await run(two, (k, u) =>
      k === 'implement' ? fix(u) : k === 'verify' ? verdict(u, u === 'b' ? 'fix-needed' : 'pass')
        : k === 'repair' ? fix(u, { head_sha: 'def5678' }) : k === 'reverify' ? verdict(u, 'pass') : { prs: [] })
    const p = (label) => r.sent[label]?.prompt ?? ''
    const iso = (label) => r.sent[label]?.opts.isolation
    check('same branch name in two repos is allowed', statuses(r).a === 'PASS' && statuses(r).b === 'REPAIRED_PASS', statuses(r))
    check('run-repo unit keeps harness isolation and run gates',
      iso('implement:a') === 'worktree' && iso('verify:a') === 'worktree' && p('implement:a').includes('Repository: run/repo. Main checkout: /clones/run')
        && p('implement:a').includes('bash run-gate.sh') && !p('implement:a').includes('worktree add'), r.sent['implement:a'])
    check('foreign unit: own repo, root and gates in its implement prompt',
      p('implement:b').includes('Repository: other/repo. Main checkout: /clones/other/') && p('implement:b').includes('bash b-gate.sh')
        && !p('implement:b').includes('bash run-gate.sh'), p('implement:b'))
    check('foreign unit: implementer worktree under its root',
      p('implement:b').includes('git -C /clones/other/ worktree add -b fix/a /clones/other/.claude/worktrees/b origin/main'), p('implement:b'))
    // The repair round works under round2/, so the repairer and re-verifier never
    // reuse a path a first-round agent may still hold (#3749).
    check('foreign unit: verifier, repairer and re-verifier worktrees under its root',
      p('verify:b').includes('worktree add --detach /clones/other/.claude/worktrees/verify-b fix/a')
        && p('repair:b').includes('worktree add /clones/other/.claude/worktrees/round2/repair-b fix/a')
        && p('reverify:b').includes('worktree add --detach /clones/other/.claude/worktrees/round2/verify-b fix/a'), [p('verify:b'), p('repair:b'), p('reverify:b')])
    check('foreign unit: no harness isolation on any of its agents',
      ['implement:b', 'verify:b', 'repair:b', 'reverify:b'].every((l) => r.sent[l] && iso(l) === undefined), r.calls)
    const plan = Object.fromEntries((r.result.finalisePlan ?? []).map((e) => [e.unit, e]))
    check('landing plan names each unit\'s repository and clone',
      plan.a?.repo === 'run/repo' && plan.a?.root === '/clones/run' && plan.b?.repo === 'other/repo' && plan.b?.root === '/clones/other/'
        && plan.b?.head_sha === 'def5678', r.result.finalisePlan)
    check('finalise runs git and gh per entry', p('finalise').includes('git -C <root> push') && p('finalise').includes('gh pr create -R <repo>')
      && p('finalise').includes('"repo": "other/repo"'), p('finalise'))
  }
  // 11. A unit naming a repository needs both repo and an absolute root.
  for (const bad of [{ repo: 'other/repo' }, { root: '/clones/other' }, { repo: 'other/repo', root: 'clones/other' }]) {
    const r = await run({ units: [{ id: 'a' }, { id: 'b', ...bad }] }, () => fix('x'))
    check(`incomplete repo ${JSON.stringify(bad)} aborts`, r.result.reason === 'incomplete-repo' && r.calls.length === 0, r.result)
  }
} else {
  // 8. A unit without findings aborts the run.
  const r = await run({ units: [{ id: 'a', branch: 'fix/a', findings: [] }] }, () => fix('a'))
  check('unit without findings aborts', r.result.reason === 'incomplete-units' && r.calls.length === 0, r)
  // 9. A first-stage fixer that found the PR merged (blocked, tip unchanged) gets no verifier (#3589).
  const m = await run(units(['a', 'b']), (k, u) =>
    k === 'fix' ? (u === 'a' ? fix(u, { status: 'blocked', commits: [] }) : fix(u)) : k === 'verify' ? verdict(u, 'pass') : { pushed: [] })
  check('blocked fixer → BLOCKED, unverified', statuses(m).a === 'BLOCKED' && !m.calls.includes('verify:a'), m.calls)
  // 11. A held implement-verify row is a unit: its PR draft reaches the fixer and
  // survives into the new row, which carries what land-held.sh needs.
  {
    const held = {
      unit: 'a', repo: 'o/r', root: '/c', base: 'origin/dev', branch: 'fix/a', labels: ['bug'], status: 'FIX_NEEDED',
      fix: fix('a', { pr_title: 'fix(a): t', pr_body: 'DRAFT-BODY', fixes_issues: [42], gates: [{ command: 'OLD-GATE', exit_code: 0 }] }),
      verdicts: [],
    }
    const top = { repo: 'o/r', root: '/c' }
    const go = (unit, script, extra = {}) => run({ ...top, units: [unit], ...extra }, script)
    const passing = (k, u) => (k === 'fix' ? fix(u, { head_sha: 'def5678', pr_body: 'REWRITTEN' }) : k === 'verify' ? { ...verdict(u, 'pass'), head_sha: 'def5678' } : { pushed: [] })
    const r = await go({ ...held, findings: [{ text: 'x' }] }, passing)
    const row = r.result.rows[0]
    check('row carries repo, root, base and labels',
      row.repo === 'o/r' && row.root === '/c' && row.base === 'origin/dev' && row.labels.join() === 'bug', row)
    check('the fixer gets the held PR body to rewrite', r.sent['fix:a'].prompt.includes('DRAFT-BODY'), r.sent['fix:a'].prompt)
    check('the held title and issue links survive; the rewritten body wins',
      row.fix.pr_title === 'fix(a): t' && row.fix.fixes_issues.join() === '42' && row.fix.pr_body === 'REWRITTEN' && row.fix.head_sha === 'def5678', row.fix)
    check('the first run\'s gates are not claims of this one', !r.sent['verify:a'].prompt.includes('OLD-GATE'), r.sent['verify:a'].prompt)
    check('a whole PR body is not appended as a note', r.result.finalisePlan[0].pr_body_note === '', r.result.finalisePlan)
    const note = await run(units(['a']), passing)
    check('without a held row the note is kept', note.result.finalisePlan[0].pr_body_note === 'REWRITTEN', note.result.finalisePlan)
    const dead = await go({ ...held, findings: [{ text: 'x' }] }, () => null)
    check('a dead fixer is still FAILED, and its row carries repo and root',
      dead.result.rows[0].status === 'FAILED' && dead.result.rows[0].repo === 'o/r' && dead.result.rows[0].root === '/c', dead.result.rows)
    const same = await go({ ...held, findings: [{ text: 'x' }] }, (k, u) => (k === 'fix' ? fix(u, { status: 'no-change', head_sha: 'def5678' }) : passing(k, u)))
    check('a fixer that rejects every finding of a held row leaves it landable', same.result.rows[0].status === 'PASS', same.result.rows)

    // 12. No findings: only verify. The row's head is the commit the verifier named.
    const v = await go({ ...held, findings: [] }, passing)
    check('a held row without findings is verified, not repaired', v.calls.join() === 'verify:a,finalise' && v.result.rows[0].status === 'PASS', v.calls)
    check('verify only: the head is the verified commit',
      v.result.rows[0].fix.head_sha === 'def5678' && v.result.finalisePlan[0].head_sha === 'def5678', v.result)
    check('verify only: the old head is not given as a claim', !v.sent['verify:a'].prompt.includes('"head_sha": "abc1234"'), v.sent['verify:a'].prompt)
    const anon = await go({ ...held, findings: [] }, (k, u) => (k === 'verify' ? verdict(u, 'pass') : passing(k, u)))
    check('verify only: a pass that names no commit is UNVERIFIED', statuses(anon).a === 'UNVERIFIED' && !anon.calls.includes('finalise'), anon.result.rows)
    const bad = await go({ ...held, findings: [] }, (k, u) =>
      k === 'verify' ? verdict(u, 'fix-needed') : k === 'repair' ? fix(u, { head_sha: 'eee1111' }) : k === 'reverify' ? { ...verdict(u, 'pass'), head_sha: 'eee1111' } : { pushed: [] })
    check('verify only: fix-needed still gets its repair', statuses(bad).a === 'REPAIRED_PASS' && bad.result.rows[0].fix.head_sha === 'eee1111', bad.result.rows)


    // A verifier may name the branch instead of a commit (#4237). Finalise pushes
    // head_sha, so only a hexadecimal SHA counts as one.
    for (const name of ['fix/a', 'HEAD', 'origin/fix/a', 'abc12', 'def5678\n; true']) {
      const n = await go({ ...held, findings: [] }, (k, u) => (k === 'verify' ? { ...verdict(u, 'pass'), head_sha: name } : passing(k, u)))
      check(`verify only: a pass that names ${JSON.stringify(name)} is UNVERIFIED`,
        statuses(n).a === 'UNVERIFIED' && n.result.finalisePlan.length === 0 && !n.calls.includes('finalise'), n.result)
    }
    const named = await go({ ...held, findings: [] }, (k, u) => (k === 'verify' ? { ...verdict(u, 'fix-needed'), head_sha: 'fix/a' } : null))
    check('verify only: a fix-needed that names the branch keeps the report\'s head',
      statuses(named).a === 'FIX_NEEDED' && named.result.rows[0].fix.head_sha === 'abc1234', named.result.rows)

    // A verdict can hold a row over an open item or a claim alone (#4237): with
    // `findings` from new_defects, those entries still reach the fixer and the verifier.
    const open = { ...verdict('a', 'fix-needed'), new_defects: [], items_not_closed: ['OPEN-ITEM'], claims_not_reproduced: ['BAD-CLAIM'] }
    const both = async (unit) => {
      const o = await go(unit, passing)
      return { o, fixer: o.sent['fix:a']?.prompt ?? '', verifier: o.sent['verify:a']?.prompt ?? '' }
    }
    const items = await both({ ...held, verdicts: [verdict('a', 'fix-needed'), open], findings: [] })
    check('open items and claims of a held row are repaired', items.o.calls.join() === 'fix:a,verify:a,finalise', items.o.calls)
    check('the fixer is told of them', /OPEN-ITEM/.test(items.fixer) && /BAD-CLAIM/.test(items.fixer), items.fixer)
    check('the verifier is told of them', /OPEN-ITEM/.test(items.verifier) && /BAD-CLAIM/.test(items.verifier), items.verifier)
    // So can a gate, a mutant or a sweep gap (#4243): without a finding the row
    // was verified again unchanged, and held again.
    for (const [what, extra, text] of [
      ['an unmatched gate', { gates_reproduced: [{ command: 'BAD-GATE', exit_code: 1, matches_claim: false }] }, 'BAD-GATE'],
      ['a live mutant', { mutant_replays: [{ mutant: 'LIVE-MUTANT', killed: false }] }, 'LIVE-MUTANT'],
      ['a sweep gap', { sweep_gaps: ['OTHER-SITE'] }, 'OTHER-SITE'],
    ]) {
      const one = await both({ ...held, verdicts: [{ ...verdict('a', 'fix-needed'), new_defects: [], ...extra }], findings: [] })
      check(`${what} alone of a held row is repaired`, one.o.calls.join() === 'fix:a,verify:a,finalise' && one.fixer.includes(text) && one.verifier.includes(text), one.o.calls)
    }
    for (const [what, v] of Object.entries(LONE)) {
      const l = await both({ ...held, verdicts: [{ ...verdict('a', 'fix-needed'), new_defects: [], ...v }], findings: [] })
      check(`a row held only over a ${what} is repaired, with the reason`,
        l.o.calls[0] === 'fix:a' && /LONE-/.test(l.fixer) && /LONE-/.test(l.verifier) && !/GOOD-/.test(l.fixer), l.fixer)
    }
    const mixed = await both({ ...held, verdicts: [open], findings: [{ severity: 'major', where: 'a.js:1', problem: 'CODE-DEFECT', fix: 'f' }] })
    check('they are added to the defects passed as findings', /F1 [^\n]*CODE-DEFECT/.test(mixed.fixer) && /F2 [^\n]*BAD-CLAIM/.test(mixed.fixer) && /F3 [^\n]*OPEN-ITEM/.test(mixed.fixer), mixed.fixer)
    const once = await both({ ...held, verdicts: [open], findings: [{ text: 'not closed: OPEN-ITEM' }] })
    check('an entry the caller already passed is not repeated', once.fixer.split('OPEN-ITEM').length === 2 && /BAD-CLAIM/.test(once.fixer), once.fixer)
    // The fixer answers per finding id, so two findings must not share one.
    const idsOf = (prompt) => [...prompt.matchAll(/^ *(?:- )?(F\d+)\b/gm)].map((m) => m[1])
    for (const given of [[{ id: 'F2', text: 'x' }], [{ id: 'F3', text: 'x' }, { text: 'y' }], [{ id: 'F2', text: 'x' }, { text: 'y' }]]) {
      const ids = idsOf((await both({ ...held, verdicts: [open], findings: given })).fixer)
      check(`finding ids are unique with ${JSON.stringify(given)}`, ids.length === given.length + 2 && new Set(ids).size === ids.length, ids)
    }
    const old = await both({ ...held, verdicts: [open, { ...verdict('a', 'pass'), head_sha: 'def5678' }], findings: [] })
    check('only the last verdict counts, and only a fix-needed one', old.o.calls.join() === 'verify:a,finalise', old.o.calls)
    // landing.md: a row passed without `findings` lacks only its check.
    const asIs = await both({ ...held, verdicts: [open] })
    check('a row passed without findings is still only verified', asIs.o.calls.join() === 'verify:a,finalise', asIs.o.calls)
  }
  // 13. Units in two repositories (#4235): each unit's repo, root and gates reach
  // its own prompts and landing entry, as in implement-verify.
  {
    const two = {
      repo: 'run/repo', root: '/clones/run', gates: ['bash run-gate.sh'], setup: ['run-setup'],
      units: [
        { id: 'a', branch: 'fix/a', repo: 'run/repo', root: '/clones/run', findings: [{ text: 'x' }] },
        { id: 'b', branch: 'fix/a', repo: 'other/repo', root: '/clones/other/', base: 'origin/dev', setup: ['b-setup'], gates: ['bash b-gate.sh'], findings: [{ text: 'y' }] },
      ],
    }
    const r = await run(two, (k, u) =>
      k === 'fix' ? fix(u) : k === 'verify' ? verdict(u, u === 'b' ? 'fix-needed' : 'pass')
        : k === 'repair' ? fix(u, { head_sha: 'def5678' }) : k === 'reverify' ? verdict(u, 'pass') : { pushed: [] })
    const p = (label) => r.sent[label]?.prompt ?? ''
    const iso = (label) => r.sent[label]?.opts.isolation
    check('same branch name in two repos is allowed', statuses(r).a === 'PASS' && statuses(r).b === 'REPAIRED_PASS', r.result)
    check('a row naming the run\'s own repo and root keeps harness isolation, gates and setup',
      iso('fix:a') === 'worktree' && iso('verify:a') === 'worktree' && p('fix:a').includes('Repository: run/repo. Main checkout: /clones/run ')
        && p('fix:a').includes('bash run-gate.sh') && p('fix:a').includes('run-setup') && !p('fix:a').includes('worktree add'), r.sent['fix:a'])
    const foreign = ['fix:b', 'verify:b', 'repair:b', 'reverify:b']
    check('foreign unit: no harness isolation on any of its agents', foreign.every((l) => r.sent[l] && iso(l) === undefined), r.calls)
    check('foreign unit: own repo, root, base, gates and setup in every prompt',
      foreign.every((l) => p(l).includes('Repository: other/repo. Main checkout: /clones/other/') && p(l).includes('bash b-gate.sh')
        && p(l).includes('b-setup') && !p(l).includes('run-gate.sh') && !p(l).includes('run-setup'))
        && p('verify:b').includes('origin/dev...fix/a') && p('fix:b').includes('gh pr list -R other/repo'), foreign.map(p))
    const paths = foreign.map((l) => (p(l).match(/worktree add (?:--detach )?(\S+)/) ?? [])[1] ?? '')
    // The repair round's agents must not reuse the fixer's or verifier's path (#3749), and
    // implement-verify leaves its worktrees under .claude/worktrees/, so a row it
    // held must not be repaired at a path that still exists.
    check('foreign unit: four worktree paths under its root, apart from implement-verify\'s',
      new Set(paths).size === 4 && paths.every((x) => x.startsWith('/clones/other/.claude/worktrees/repair-round/')), paths)
    const plan = Object.fromEntries((r.result.finalisePlan ?? []).map((e) => [e.unit, e]))
    check('landing plan names each unit\'s repository and clone',
      plan.a?.repo === 'run/repo' && plan.a?.root === '/clones/run' && plan.b?.repo === 'other/repo' && plan.b?.root === '/clones/other/'
        && plan.b?.head_sha === 'def5678', r.result.finalisePlan)
    const row = r.result.rows?.find((x) => x.unit === 'b')
    check('the row names the unit\'s repository, clone and base',
      row?.repo === 'other/repo' && row?.root === '/clones/other/' && row?.base === 'origin/dev', row)
    // No git or gh command in the brief may fall back to one run-level repository.
    const f = p('finalise')
    check('finalise runs git and gh per entry', f.includes('git -C <root> push origin <head_sha>:') && f.includes('gh pr list -R <repo>')
      && f.includes('gh pr edit -R <repo>') && !/\bgit (?!-C <root>)(?:fetch|push|log|merge-base)\b/.test(f) && !/\bgh pr (?:list|edit) (?!-R <repo>)/.test(f), f)
    // The run's own clone, spelled with or without a trailing slash (#4235).
    for (const [runRoot, unit] of [
      ['/clones/run', { root: '/clones/run/' }], ['/clones/run/', { root: '/clones/run' }],
      ['/clones/run', { repo: 'run/repo', root: '/clones/run/' }],
    ]) {
      const s = await run({ ...two, root: runRoot, units: [{ ...two.units[0], repo: undefined, ...unit }] }, (k, u) => (k === 'fix' ? fix(u) : k === 'verify' ? verdict(u, 'pass') : { pushed: [] }))
      check(`run root ${runRoot} and unit ${JSON.stringify(unit)} are one clone`,
        s.result.rows?.[0].status === 'PASS' && s.result.rows[0].root === runRoot && s.sent['fix:a']?.opts.isolation === 'worktree', s.result)
    }
    const shared = await run({ ...two, units: two.units.map((u) => ({ ...u, repo: 'other/repo', root: '/clones/other' })) }, () => fix('x'))
    check('one branch twice in one repository still aborts', shared.result.reason === 'shared-branch' && shared.calls.length === 0, shared.result)
    // A run with no repo of its own takes each unit's.
    const none = await run({ units: [{ ...two.units[1] }], land: 'local' }, (k, u) => (k === 'fix' ? fix(u) : verdict(u, 'pass')))
    check('no run-level repo is needed when the unit names its own', none.result.rows?.[0].repo === 'other/repo' && none.result.rows[0].status === 'PASS', none.result)
    for (const bad of [{ repo: 'other/repo' }, { root: '/clones/other' }, { repo: 'other/repo', root: 'clones/other' }]) {
      const b = await run({ repo: 'run/repo', root: '/clones/run', units: [{ id: 'b', branch: 'fix/b', findings: [{ text: 'x' }], ...bad }] }, () => fix('x'))
      check(`incomplete repo ${JSON.stringify(bad)} aborts`, b.result.reason === 'incomplete-repo' && b.calls.length === 0, b.result)
    }
  }
}

process.exit(failed ? 1 : 0)
