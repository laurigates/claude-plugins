# Which kinds of skill help, 2026-12

Measured 2026-12-28 on qwen4 35b-a3b, and read from the Claude runs in
[`2026-12-model-tiers`](../2026-12-model-tiers/README.md). It asks what decides
whether a skill helps (the tool, the complexity, or something else), and how to
tell without testing every skill.

## Answer

- **What decides is whether the model could know the answer without the skill.**
  Private formats fail without it. Public knowledge and judgement from facts in
  the request pass without it.
- **Reading the skill is enough for every kind but one.** Traps, where a tool
  behaves unexpectedly, could not be predicted: qwen4 knew some and not others.
  Only those need a test.
- **The run without the skill carries the information.** With the skill, Claude
  models passed 873 of 879 runs, so that arm rarely tells skills apart.

## Kinds

| Kind | The skill supplies |
|---|---|
| Private | Own formats, names, facts and scripts |
| House | A choice among common conventions |
| Trap | A tool behaviour that surprises, often without an error |
| Judgement | Weighing facts that the request already gives |
| Public | Documented usage and ordinary craft |
| Abstain | Saying that the request cannot be met |

## Claude models, without the skill

The 49 golden-set cases, low and medium effort together. The cases were sorted
after their results were known, so this table suggested the rule and does not
test it. Judgement cases are counted under public here.

| Kind | Cases | Opus 5.6 | Sonnet 5.6 | Haiku 5.5 | All |
|---|---|---|---|---|---|
| Private | 11 | 5/66 | 3/66 | 4/62 | 6% |
| House | 11 | 37/66 | 27/66 | 30/66 | 47% |
| Trap | 3 | 12/18 | 9/18 | 2/18 | 43% |
| Public | 16 | 88/96 | 87/96 | 81/96 | 89% |
| Abstain | 8 | 47/48 | 48/48 | 43/47 | 97% |

## qwen4, without the skill

The kinds in [`predictions.json`](predictions.json) were written before any qwen4
run. The prediction: private and trap cases fail, the others pass. The first five
rows are 41 cases of six skills that were not in the Claude comparison.

| Cases | Kind | Predicted | Passed | After reading the failures |
|---|---|---|---|---|
| Held out | Private (17) | fail | 4/34 | |
| Held out | Trap (2) | fail | 2/4 | |
| Held out | Judgement (9) | pass | 18/18 | |
| Held out | Public (8) | pass | 10/16 | 14/16 |
| Held out | Abstain (5) | pass | 6/10 | 9/10 |
| Golden set | Private (7) | fail | 4/14 | |
| Golden set | Trap (3) | fail | 2/6 | |
| Golden set | House (5) | none | 8/10 | |
| Golden set | Public (5) | pass | 8/10 | 10/10 |
| Golden set | Abstain (6) | pass | 12/12 | |

On the held-out cases, 6 of 38 runs passed where failure was predicted, and 34
of 44 where success was. All ten of those failures were read: seven were correct
answers that the check's pattern rejected.

- **Traps split.** qwen4 knew that an allowlist-only gitleaks file loads no rules
  (`sec-003`) and that an `rg` glob without a slash matches file names only
  (`rg-004`). It did not know how Claude Code resumes worktree agents
  (`pad-003`, `pad-004`), or failed the check on CodeQL without code scanning
  (`sec-002`).
- **`cn-003` was sorted wrongly.** Seeding a new repository on `main` instead of
  through a pull request is a house choice, not public knowledge.
- **With the skill**, 62 of 67 single runs passed. Two of the five failures were
  correct answers that the check rejected.

## Complexity

Complexity raises the price of not knowing. In the git cases of #2144, qwen4
without the skill failed the rename line of `git status --porcelain=v2` three
times out of three: it tried to work the format out, and ran into its time or
output limit. The format is documented, but reading it out takes many steps. The
judgement cases were not simple either, and passed 18 of 18, because the request
held every fact they needed.

## Method

67 text-only cases with their deterministic checks, through pi 1.11.0 on an M4
Pro with 48 GB. Without the skill: two runs per case, tools off. With it: one run,
tools on. Per-case numbers are in [`results.csv`](results.csv).

## Limits

- **Private cases fail almost by construction**: their checks look for the
  convention itself. That shows the skill is followed, not that the convention is
  worth having.
- **Only failures that went against a prediction were read.** Passes and expected
  failures were not, so the last column leans toward the prediction.
- Judge checks were left out, so a pass can hide a fault that only a reader sees.
- A first set of runs without the skill had tools on. At least one of them read a
  copy of a skill elsewhere on the disk, so the set was dropped and repeated with
  tools off. It had passed 72 of 132 runs; the clean one passed 74 of 134.
- Two arms with different tool access are not a clean comparison of the skill's
  effect. The table above uses the runs without the skill only.
- Five trap cases are few. That they cannot be predicted is the safe reading,
  not a measured rate.
