# /evaluate:improve — `--best-of N` candidate ranking

Generating N alternative revisions and letting evaluation pick the winner,
plus the history entry that records the ranking. Only needed when `--best-of`
is passed with N > 1. Entry point: [`../SKILL.md`](../SKILL.md) § Step 5a.


Instead of drafting the approved edits once, generate N alternative drafts and
let evaluation pick the winner.

1. **Generate candidates.** Write N complete candidate revisions of the
   SKILL.md to `plugins/<plugin>/skills/<skill>/eval-results/candidates/candidate-<i>.md`
   (the `eval-results/` tree is gitignored). Each candidate implements the
   approved suggestions with a genuinely different strategy — different
   instruction placement, phrasing, or example choice — not paraphrases of one
   draft.

2. **Rank with real grading when evals exist.** If the skill has `evals.json`:
   - For each candidate, run one pass per eval case: spawn a Task subagent
     (`subagent_type: general-purpose`) that receives the **candidate**
     content as the skill context and executes the eval prompt (mirrors
     `/evaluate:skill` Step 4; use `prepare_run.sh` for the run directories).
   - Grade each transcript with
     `python3 plugins/evaluate-plugin/scripts/grade_deterministic.py` — typed checks
     grade for zero judge tokens; defer fuzzy assertions to the `eval-grader`
     agent.
   - Score each candidate on the held-out slice
     ([§ Held-out slice](#held-out-slice)) with the same rollout and grading.
     A candidate whose held-out pass rate is below the live skill's is
     disqualified and cannot win.
   - Rank the remaining candidates by **source-failure delta first** (how many
     of the Step 1 source-failure cases each candidate fixes — the Delta-verify
     gate signal), then by mean golden-set pass rate, so a candidate that lifts
     the aggregate while leaving the motivating failures broken never wins.
     Break remaining ties with the `eval-comparator` agent: blind pairwise
     comparison of the tied candidates' transcripts. Discard any candidate with
     `delta <= 0` unless `--force-apply` is set.
   - Report one row per candidate with three columns: source-failure delta,
     golden-set pass rate, held-out pass rate (marked `regressed` when below
     the live skill's).

3. **Fall back to blind self-preference when no evals exist.** Without
   `evals.json` there are no prompts to roll out. Rank via the
   `eval-comparator` agent — pairwise, candidates presented as Output A/B,
   the analyzer's weakness list passed as the assertions. Flag this in the
   report as a weaker signal and suggest re-running `/evaluate:skill` with
   `--create-evals` first.

4. **Apply the winner** through the Step 5 apply flow, and record the ranking
   in the history entry ([§ Step 5b](#step-5b-record-history)): a `candidates` array with each
   candidate's id, pass rate (or comparison score), and a `selected` flag.

Token cost is bounded at N × eval cases × 1 run plus grading (the held-out
cases are part of the golden set, so they add no rollouts); treat `--best-of`
without a number as N=3. Prefer this mode for skills that have `evals.json` —
deterministic ranking of real rollouts is the point; text-only self-preference
is the fallback.

### Held-out slice

A revision drafted against the cases it was shown can pass those cases and
still regress on cases it was not shown. OWE-Bench (`2611.30017`) scores each
solution on visible and unseen cases for this reason; the held-out slice
applies the same split to `--best-of`.

- **Selection.** Sort the IDs of the golden `evals.json` cases that are not in
  the Step 1 source-failure set (plain string sort on `evals[].id`), and take
  every fifth one: the 5th, 10th, 15th, and so on. Source-failure cases stay
  visible because they are what the edit targets. The rule reads only the
  existing `id` field, so `evals.json` needs no new field, and an unchanged
  `evals.json` yields the same slice on every run.
- **Isolation.** The held-out IDs, prompts, expectations and transcripts are
  left out of the benchmark and run directories given to the `eval-analyzer`
  (Step 2), the suggestions shown in Step 4, and the context used to draft
  candidates.
- **Bar.** The live skill's held-out pass rate is the mean `with_skill` pass
  rate of the held-out cases in the Step 1 benchmark.
- **Win condition.** A candidate whose held-out pass rate is below that bar is
  disqualified before ranking. `--force-apply` does not lift this; it covers
  only the delta-verify gate. When every candidate is disqualified, apply
  nothing and report the per-candidate rows.
- **Too few cases.** With fewer than 5 cases in `evals.json`, or an empty slice
  after removing source-failure cases, skip the held-out gate and state
  `held-out gate skipped: <reason>` in the report and the history entry.
- **No-evals fallback.** Without `evals.json` there is no slice; the
  comparator fallback runs unchanged.

### Step 5b: Record history

After applying changes, update (or create) the history file at:
```
plugins/<plugin-name>/skills/<skill-name>/eval-results/history.json
```

Add a new iteration entry recording:
- Version number (increment from previous)
- Timestamp
- Pass rate from current benchmark
- Summary of changes made
- Delta-verify result: `source_failures_before`, `source_failures_after`, and the resulting `source_failure_delta` (and whether `--force-apply` overrode a non-positive delta)
- Candidate ranking when `--best-of` was used: a `candidates` array of `{id, pass_rate, source_failure_delta, held_out_pass_rate, selected}` (use `comparison_score` instead of `pass_rate` for the no-evals fallback), plus `held_out_ids` and `held_out_bar`, or `held_out_skipped` with its reason

