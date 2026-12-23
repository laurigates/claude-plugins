---
created: 2026-07-29
modified: 2026-11-14
reviewed: 2026-11-14
paths:
  - "*/skills/**/workflows/*.js"
  - "*/skills/**/SKILL.md"
---

# Workflow vs Skill — when a bundled `.js` harness earns its tokens

This repo now has **three** authoring substrates, not two:

| Substrate | Good at | Cost |
|---|---|---|
| A `check-*.sh` / `*.py` script | mechanical, repeatable, byte-stable work | ~free per run |
| A prose `SKILL.md` | judgement, ordering, "what each stage must produce" | one skill listing entry; body loads on invoke |
| A **dynamic-workflow `.js`** | *splitting* judgement work across agents with a real barrier and a schema-forced verdict | **one opus agent per fan-out unit, every invocation** |

The third is the new one, and it is the expensive one. This rule is the gate.
It sits directly under [`offload-to-deterministic-substrate.md`](offload-to-deterministic-substrate.md)
as a sibling of [`loop-integrity.md`](loop-integrity.md) and
[`structured-script-output.md`](structured-script-output.md): those three say
*push mechanical work out of the agent loop*; this one says **a workflow harness
is not that push — it is more agents, and it must be paid for.**

Evidence base: [`docs/plans/dynamic-workflow-migration.md`](../../docs/plans/dynamic-workflow-migration.md)
— 47 skills evaluated, 18 nominated, 21 refutations raised, **6 killed on cost**,
5 shipped. Read its §"Rejected, and why" before proposing a harness for anything
not already listed there.

## The three gating axes

Answer all three **before** writing any `.js`. A "no" on any one of them means
the harness is overhead.

| Axis | The question | A "no" looks like |
|---|---|---|
| **1. Enumerable N** | Is the fan-out width already enumerable by something *other than the model*? | The design invents its own N ("6 clusters × 3 lenses", "40 plugin agents") |
| **2. Load-bearing barrier** | Does a stage genuinely need *all* of the previous stage's output before it can start? | The "barrier" is a summary the last agent could have written inline |
| **3. Script-decidable bound** | Is the loop bound decidable by a script, and does it live somewhere that survives a `--continue`? | The bound is a JS local (`stuck[p.n]`, `maxPhases`) that silently resets on resume |

## The separating criterion

> **The fan-out width must already be enumerable by something other than the model.**

This is the single pattern that separated the five movers from the 42 stayers.
Every mover reads its N from a source that already exists:

| Mover | Where N comes from |
|---|---|
| `configure-all` | `list-components.sh`'s `COMPONENT=` rows |
| `workflow-verify-before-filing` | the candidate manifest passed in as `args` |
| `evaluate-skill` | `len(evals) × runs × configs` — a cartesian product |
| `evaluate-plugin-batch` | the plugin's `skills/*/SKILL.md` glob |
| `blueprint-story-audit` | the per-PRD and per-test-root split |

Every rejection failed one of two ways: it **invented** its N, or the "loop
bound" the workflow would own was **already enforced** by a shell script or a CI
compliance pin.

## The cost rule that killed 6 of 18

> If the fan-out width, the classification, or the gate is **already computed by
> a `check-*.sh` / `.py` or pinned by a compliance check**, then a workflow that
> re-derives it in agents is `offload-to-deterministic-substrate.md` **run
> backwards** — it moves byte-stable work back into a non-deterministic loop and
> bills it at opus rates.

Worked instances, all from the migration eval:

- **`code-review`** — 1 agent today → up to 69, on the flagship many-times-daily
  skill. 24 of those 69 apply a 4-row severity rubric.
- **`evaluate-improve`** — the proposed tournament reproduces `sorted[0]`;
  `grade_deterministic.py` already resolved the ranking, and the delta-verify
  gate it claimed to add is *already compliance-pinned*.
- **`blueprint-autopilot`** — the design calls `recordManifest()` as plain JS,
  but the workflow API has **no filesystem**, and `blueprint-autorun.sh` already
  performs that exact `jq` write.
- **`evaluate-matrix`** — self-refuting: its own sketch says "deliberately NO
  `parallel()`". A strictly sequential `for … await` is a loop, not a harness.
- **`workflow-checkpoint-refactor`** — see the loop section below.
- **`adversarial-review`** — a skill whose stated precondition is "stakes are
  high, spend deliberately" would pay an opus gate agent on every invocation,
  *including the ones it refuses*.
  Reopened 2026-10-27: the shipped `find-verify` and `design-review` templates
  keep the gate in prose before the harness and abort below two lenses (see the
  plan's rejected-table row).

## Platform guideline agrees (2.1.219+)

Claude Code itself now ships a `workflowSizeGuideline` setting (`/config` →
Dynamic workflow size; hidden once a settings file sets it), defaulting
dynamic workflows to a **medium** guideline — aim for fewer than 15 agents.
This is advisory, not an enforced cap, but it independently corroborates the
enumerable-N bar above: a workflow whose design invents an N in the dozens
("40 plugin agents") is already fighting the platform default, not just this
repo's cost rule.

## The two shapes with no fit here

Of the six shapes in the source taxonomy, two have **no** instance among this
repo's own skills. That is a finding, not a gap to close later — do not go
looking for one.

**Tournament — no fit for this repo's own skills; consumer projects ship
`compete-and-judge`, provided the winner comes from JS aggregation or a metric
script, never from a model reading the verdicts.** This repo's ranking signals
are **deterministic scores** (`grade_deterministic.py`), not judgements. A
comparator agent asked to rank an already-sorted list can only change the order
on an exact tie, so the bracket launders a coin-flip into a decision that looks
researched. The one skill whose thesis sounds tournament-shaped,
`multi-model-delegation`, is the *inverse* of a judge: its value is the
**disagreement**, resolved against the codebase, never by picking the more
confident model.

Consumer projects are different: 4 ad-hoc runs across 4 projects were
tournaments judged on taste or on a shared metric, where no score existed before
the judges looked. `workflow-orchestration-plugin:workflow-bake-off` ships the
template for them. Its judges rank and measure, and plain JS computes the winner
(Borda, or a lexicographic metric rule) with deterministic tiebreaks; a behaviour
test pins that. An adaptation that hands the pick to a synthesizer agent "starting
from the entry the judges favour" brings the coin-flip back.

**Loop-until-done — no fit.** Every loop here is bounded by an **enumerable set
before it starts** — that is a fan-out with a ceiling, not unknown-size work. The
one genuine loop, `workflow-checkpoint-refactor`, was rejected for a structural
reason worth internalising: **a workflow script runs inside one invocation**, and
that loop's state packet must survive **session** boundaries. Its ceiling in JS
locals would reset on every `--continue`, defeating the exact runaway the ceiling
exists to prevent. Where this repo needs loop discipline it uses
`loop-integrity.md` plus a plan file, correctly.

## The `context: fork` corollary

`context: fork` **already spends the context-pressure argument.** A skill that
holds `fork` cannot use *"the harness keeps the output out of the main window"*
as its justification — `fork` bought that isolation, for free, with zero extra
agents.

Eight skills are CI-pinned to `context: fork` in `plugin-compliance-check.sh`
(the `for fork_skill in` loop inside `check_skill_body()` — cited by name, because a
line number in that file drifts every time a regression guard is inserted):
`code-quality-plugin/code-review`,
`agents-plugin/agents-analyze`, `testing-plugin/test-analyze`,
`testing-plugin/test-full`, `documentation-plugin/claude-blog-sources`,
`documentation-plugin/docs-generate`, `evaluate-plugin/evaluate-skill`,
`code-quality-plugin/dry-consolidation`. For any of these, a harness proposal
must argue **splitting**, never context relief.

Two further constraints on that list:

- The pin and [`skill-fork-context.md`](skill-fork-context.md) must agree.
  Changing `context:` on a pinned skill is **never a silent frontmatter edit** —
  it requires editing the rule *and* the guard list in the **same commit**.
- The criterion is **unbounded width, not fan-out as such**. The skills that keep
  `fork` **off** (`git-plugin/git-pr-feedback`,
  `evaluate-plugin/evaluate-plugin-batch`, `code-quality-plugin/code-antipatterns`)
  are absent from the pin because their width is *caller-chosen* — one agent per PR,
  per skill, per file, with no ceiling the script decides. A harness whose width is
  **statically bounded** (a fixed table, a cap constant such as `cellCap`, a
  script-enumerated set) keeps the pin: `testing-plugin/test-analyze` and
  `evaluate-plugin/evaluate-skill` are both pinned *and* ship such a harness. See
  [`skill-fork-context.md`](skill-fork-context.md) § Current Status (the bounded-width carve-out) —
  a harness only moves a skill across that line when it makes the width unbounded.

## Layout convention

A workflow ships **bundled beside its `SKILL.md`**, never in `~/.claude/workflows`
alone:

```
<plugin>/skills/<skill-name>/
├── SKILL.md
└── workflows/
    └── <purpose>.workflow.js
```

A registered file reads as *runnable*, and these templates are deliberately
incomplete — invoking one against empty `args` spends real worktree agents (some
capable of opening PRs) to discover it was a template. Register a name **only**
when another harness must call it by name via `workflow('<name>', …)`
(`docs/dynamic-workflow-registration.md` holds the one exception).

Where Claude Code 2.1.325 finds a workflow by name, read from its binary:

| Location | Runs as | Loaded when |
|---|---|---|
| `.claude/workflows/*.js` in the project (the `/workflows` save dialog's project scope) | `meta.name` | always |
| `~/.claude/workflows/*.js` | `meta.name` | always |
| `<plugin-root>/workflows/*.js` | `<plugin>:<meta.name>` | the directory exists and `plugin.json` has no `workflows` field |
| `plugin.json` `"workflows"`: a path, or a list of directories and `.js` files | `<plugin>:<meta.name>` | replaces the default directory |
| `<plugin>/skills/<skill>/workflows/*.js` | — | never; a bundled template is reached only through its `SKILL.md` |

Every registered workflow appears in the model's skill listing with its
`meta.description`, and no meta field hides it. The loader skips a file whose
`meta` lacks a non-empty `name` or `description`, so
`scripts/check-workflow-js-model.sh` requires both in every bundled and
repo-saved file, with `meta.name` equal to the filename stem. No plugin here
registers through the two plugin rows yet, so they are unexercised (#3684).

**A bundled workflow must be reachable from a `## Workflow harness (template)`
section in its sibling `SKILL.md`.** An orphan `.js` is dead weight — nothing
tells a reader it exists, and nothing tells an adapter what may be rewritten.

## The framing snippet (copy verbatim)

Fill the three bracketed slots. Slot 3 is what makes it a template rather than a
script: naming what an adapter is *allowed to rewrite* implies everything else is
structure.

```markdown
## Workflow harness (template)

`workflows/<name>.workflow.js` ships beside this skill. **It is a TEMPLATE to adapt,
not a script to run verbatim.** Read it, then rewrite it for the work in front of you.

**Adapt freely:** [the agent prompts, the partition/fan-out width, the filter rules,
the project-specific commands].

**Agent budget:** [N | C + k x <items>] — [which agents spend it].
<!-- Several templates in one skill: one line per file instead, e.g.
**Agent budget (<name>.workflow.js):** [N | C + k x <items>] -->

**Preserve across any adaptation:** [(a) the loop bound comes from <the deterministic
source>, never from a prose "for each"; (b) <the schema/enum that forces a determinate
verdict>; (c) <the barrier and why it is a barrier>].

**Skip the harness when:** [<the modal small case>] — that is a linear pass and the
harness is pure overhead. The steps below remain the authoritative description of
*what* each stage must produce; the harness only fixes *how* the work is split.
```

`scripts/check-workflow-js-model.sh` checks the budget line against
`plugins/hooks-plugin/hooks/workflow-scale-estimate.py`, the estimator the runtime scale
guard uses: a bare integer equal to its count when every `agent()` site is
counted, otherwise a per-item formula whose integer terms equal the counted
part. A template whose list comes from the caller has uncounted sites, so the
guard asks before every run of it. What makes a run silent is a bound written
in the fan-out itself — `for (const x of items.slice(0, N))`,
`items.slice(0, N).map(...)`, or a `for` loop bounded by a literal; a capped
copy held in a variable still asks, because the estimator does not resolve
variables.

When a skill bundles several templates, give each its own line,
`**Agent budget (<name>.workflow.js):**`, and the gate checks each file against
the line naming it (#3265). A file with no per-file line falls back to the first
bare `**Agent budget:**` line, so a single-template skill needs nothing new.
Before the per-file form, two templates had to share one budget, and authors
hid `agent()` calls in helper functions to make the estimates agree, which made
the scale guard ask before every run.

A finalise agent inside the harness may push and open PRs, but it cannot merge
them: auto mode denies a `gh pr merge` whose authorisation reaches the agent
only through a workflow script ("relayed authorisation is not user consent").
Return the PR numbers and merge from the main session, one literal
`gh pr merge` per PR or a literal `merge-chain.sh --prs` list.

Two clauses every template that dispatches `isolation:'worktree'` agents must
**also** carry:

> Never `Workflow({resumeFromRunId})` to retry a few failed worktree agents — a
> resume re-runs agents that already succeeded and opens duplicate PRs (#1868).
> Re-dispatch the failed units fresh and sequentially after checking
> `gh pr list --head <branch> --state all --json number,state`.

> Push, PR creation, and GitHub mutations happen **only** in the single sequential
> finalise stage, never inside a fanned-out agent.

## Agent-output schemas

An `agent()` schema exists to force a determinate verdict, not to budget prose.
Schema rejections were the largest new friction signature in the W32–W38
readings (#2280): unparseable 11–49 KB payloads, `maxLength` overflows, and
agents missing a `required` field their brief never mentioned, often resent
unchanged after the rejection.

- **Size each constraint to the job or omit it.** A verdict field takes an
  `enum`. A prose field takes no `maxLength`: a tight cap is where the overflows
  clustered, and a generous one only moves the cliff.
- **Put large prose in a file and return the path.** Anything long, or carrying
  paths or code, goes to a file the agent writes; the JSON field holds the path.
  Multi-KB strings with unescaped backslashes caused the parse failures.
- **State every `required` field and every `additionalProperties: false` in the
  prose brief.** The agent sees the brief, and a contract only the validator
  knows can be met only by guessing.
- **Tell the agent that a rejection means shrink or restructure, not resend.**
  An identical retry fails identically.

## Landing discipline

- **Each template lands in the same commit as its `SKILL.md` framing section**
  (`docs-currency.md`). A `.js` with no framing is exactly the "script to run
  verbatim" the source guidance warns against.
- Shipped `.js` is `feat(<plugin>): …` (minor bump on the published plugin); the
  rule, the `CLAUDE.md` row, and any guard script are `chore` / `ci`.
- A harness that encodes a bug fix needs a script check like any other
  (`regression-testing.md`) — the template is not the guard.
- **Enforced by `scripts/check-workflow-js-model.sh --strict`** (+
  `scripts/tests/test-check-workflow-js-model.sh`), wired into
  `.pre-commit-config.yaml` and `plugin-pr-checks.yml`. It is the only gate that
  sees a bundled `.js` at all, and it asserts the mechanically checkable half of
  this rule: every `agent()` call pins a tier model — `opus`, `fable` or
  `sonnet` (or inherits); `haiku` only as a cold-read reader or a stage with an
  explicit effort — and an explicit valid `effort`; the file is named
  `<purpose>.workflow.js`; it is reachable from a sibling
  `## Workflow harness (template)` section that names it; and a template
  dispatching `isolation:'worktree'` agents carries the two clauses above.
  The three gating axes stay a judgement call — no script can decide them.

## Related

- `.claude/rules/offload-to-deterministic-substrate.md` — the parent law this rule guards against being run backwards
- `.claude/rules/loop-integrity.md` — independent stop conditions and the state packet; why loop-until-done has no fit here
- `.claude/rules/structured-script-output.md` — the `STATUS=` / `KEY=VALUE` contract a script-enumerated N usually arrives in
- `.claude/rules/skill-fork-context.md` — the `context: fork` rule the compliance pin must agree with
- `.claude/rules/plugin-structure.md` — the `workflows/` directory in the plugin layout
- `.claude/rules/regression-testing.md` — a template encoding a bug fix still needs a script check
- `docs/plans/dynamic-workflow-migration.md` — the 47-skill evaluation this rule distils
- `agent-patterns-plugin:parallel-agent-dispatch` — the prose dispatch contract a harness makes enforceable
