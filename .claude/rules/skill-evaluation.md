---
created: 2026-05-30
modified: 2026-12-31
reviewed: 2026-09-02
paths:
  - "**/skills/**"
  - "**/SKILL.md"
---
# Skill Effectiveness Measurement

How we know our skills actually work — and keep working as new Claude models
ship. This rule is the methodology; the tooling lives in `evaluate-plugin`, and
the full design is
[`plugins/evaluate-plugin/docs/cross-model-evaluation.md`](../../plugins/evaluate-plugin/docs/cross-model-evaluation.md).

`regression-testing.md` keeps a *fixed* bug from recurring. This rule measures
whether a skill still *adds value* — a different question that the static
compliance checks (structure, description length, size) can't answer.

## Principle 0 — screen on paper before testing

A skill earns its place when it tells the model **something it could not know**.
Neither the tool nor the complexity decides that. Sort the skill's statements by
what they supply; only traps need a run.

| The statement supplies | Passed without the skill: Claude / qwen4 | Do |
|---|---|---|
| **Private**: own formats, names, facts, scripts | 6% / 17% | Keep while the convention is wanted |
| **House**: a choice among common conventions | 47% / 80% | Keep, as short as the choice itself |
| **Trap**: a tool behaves unexpectedly, often without an error | 43% / 40% | Test it, then keep or cut |
| **Public**: documented usage, ordinary craft, judgement from facts in the request | 89% / 95% | Leave out |
| **Abstain**: say so when it cannot be done | 97% / 95% | Leave out |

The qwen4 figures count correct answers that a check rejected as passes. Method
and limits: [`2026-12-skill-value`](../../docs/benchmarks/2026-12-skill-value/README.md).

1. List what the skill tells the model to do differently, and give each a kind.
2. **Only public and abstain:** do not write the skill. If it exists, delete it
   (`skill-consolidation.md` § 3).
3. **Private or house:** ask whether the convention is still wanted. A pass rate
   cannot answer that, because its test checks for the convention itself.
4. **Trap:** write one task that hits the hardest one and run it three times on
   the benchmark model **without** the skill, with tools off or the skill files
   out of reach. Three passes: cut the statement. Otherwise keep it. Read each
   failure first: a strict pattern rejects correct answers.

**The benchmark model is qwen4 35b-a3b**, the local model used through pi. Claude
models cannot stand in for it: in #2144 they passed every hard git and jq case
without the skill, and qwen4 failed five of 24 runs.

**Complexity counts in one case.** A documented format that takes many steps to
work out is a trap for a small model, so test it as one: without the skill, qwen4
hit its limits on the rename line of `git status --porcelain=v2`, although
`git status --help` documents it. A flag or field that can be used as soon as its
documentation is read stays public.

## The tiered cost model

Measurement is tiered so only the top tier spends model tokens. Run the cheap
tiers always; reserve the expensive tier for a small golden set.

| Tier | Cost | Scope | Cadence | Tooling |
|------|------|-------|---------|---------|
| 0 — static | free | all skills | every PR | `scripts/plugin-compliance-check.sh`, the lints |
| 1 — deterministic evals | ~free (no judge) | skills with an `evals.json` | CI on changed skill | `plugins/evaluate-plugin/scripts/grade_deterministic.py` |
| 1.5 — trigger evals | cents (haiku, killed at first `Skill` call) | skills with a `triggers` block | on description edits; manual | `run_trigger_evals.py`, `/evaluate:skill --triggers-only` |
| 2 — cross-model matrix | budgeted | **golden set only**, opus/sonnet/haiku/fable | monthly + on model release; one CI job per canary | `/evaluate:matrix`, `render_matrix_report.py` |

Tier 0 catches structural rot for free. Tier 1.5 asks whether description
routing picks the skill (recall) and leaves its near-misses alone (false
positives) through real headless `claude -p` children, with per-prompt and total
spend caps. Results at n=1 are noisy (a miss is WARN), so use `--runs 3` before
acting. Tier 2 is the main token spend, and it is bounded to the canary set.

## Principle 1 — grade deterministically, judge only the fuzzy

Most expectations are machine-checkable (`starts with feat(`, `references #42`,
`no trailing period`). Encode those as **typed checks** (`regex`, `substring`,
`absent_regex`) so they grade for zero model tokens. Reserve the LLM judge for
genuinely fuzzy expectations (tone, mood, "provides context"). On a typical eval
set ~70% of assertions grade for free.

A bare-string expectation defaults to `judge`, so this is opt-in and backward
compatible. See the typed-check schema in
[`plugins/evaluate-plugin/references/schemas.md`](../../plugins/evaluate-plugin/references/schemas.md).

## Principle 2 — the signal is the with-skill − baseline *delta*, per model

A bare pass rate means nothing; the delta against the model's own baseline
(same prompt, no skill) does. Interpret it as a 2×2:

| | baseline already high | baseline low |
|---|---|---|
| **with-skill high** | possibly **redundant** — the model already knows; candidate to slim or drop | **earns its keep** |
| **with-skill low** | **fighting the model** — adds noise | **ineffective** — rewrite |

A multi-agent or fan-out variant spends more samples and tokens than one pass,
so also run a **compute-matched baseline**: best-of-N or self-consistency at the
same sample count and token budget. Credit the variant only with its delta over
that arm. Across 516 multi-agent configurations, most gains reported against a
single greedy pass disappeared at matched compute (arXiv 2611.17610).

Two derived signals:

- **Portability** — a skill that scores ≥20 points higher on opus than haiku
  leans on reasoning the cheap model lacks. Simplify the skill, or pin `model:`
  in its frontmatter (see `skill-development.md` for when `haiku` is allowed).
- **Drift on a new model** — store each matrix run; on a model release, re-run
  the golden set and diff the delta column. A canary whose delta collapsed is
  the trigger to audit: either the new model does it unaided (redundant) or does
  it worse (needs adjusting).

## Principle 3 — a golden set, not all 348 skills

Cross-model runs target ~15–25 canary skills chosen to be representative,
high-traffic, or high-risk — covering distinct patterns (CLI wrapper,
multi-step orchestrator, `AskUserQuestion` skill, file generator,
convention-enforcer). The canaries are the weathervane: when a new model
degrades them, that's the cue to sweep the long tail. Everything else stays on
Tier 0/1.

## Principle 4 — reproducibility and cadence

- **Pin full model ids (never aliases)** in the result file, single-turn
  prompts, version-controlled `evals.json`. Pin the **effort level** beside the
  model id too: level names do not map across generations, so `opus/low` on
  one model generation and `fable/low` on another are not the same treatment.
- **Cache the baseline per model-version** — baseline only changes when the
  model changes, so a skill edit re-runs only the with-skill side.
- **Trigger on cadence, not per-PR** — monthly cron plus a manual run whenever a
  new model ships. Tier 2 is too expensive for the per-PR path.

## When to apply this

| Situation | Tier to run |
|-----------|-------------|
| Authoring or editing a skill | Tier 0 (always) + Tier 1 if it has `evals.json` |
| Improving a skill that has `evals.json` | Tier 1 best-of-N: `/evaluate:improve --apply --best-of 3` ranks candidate edits by re-running the deterministic evals and applies the winner |
| Adding a skill to the golden set | Write its `evals.json` with typed checks |
| A new Claude model is released | Tier 2 sweep of the golden set; diff deltas vs last run |
| A skill feels redundant or noisy | Tier 2 with `--baseline` to see if it beats the model alone |

## Related

- `.claude/rules/context-engineering.md` — the *context-cost* axis: how the corpus measures against the Claude 5 context-engineering rules, and why ablation (Tier 2) is what would turn those judgments into measurements
- [`plugins/evaluate-plugin/docs/cross-model-evaluation.md`](../../plugins/evaluate-plugin/docs/cross-model-evaluation.md) — full design, run engine, token math
- `evaluate-plugin` — the skills and scripts that implement this
- `.claude/rules/regression-testing.md` — keeping a fixed bug fixed (the complement to effectiveness)
- `.claude/rules/skill-quality.md` — the static-quality axis (Tier 0)
- `.claude/rules/skill-development.md` — model-selection rules referenced by the portability signal
