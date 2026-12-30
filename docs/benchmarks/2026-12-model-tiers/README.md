# Model tiers, 2026-12: Opus 5.6, Sonnet 5.6 and Haiku 5.5 on the golden set

Measured 2026-12-26 for #3116 and #3017. It asks which work can leave Opus, and
whether effort or model is the cost lever.

## Answer

- **With a skill loaded, Sonnet 5.6 passed every case Opus 5.6 passed, at half
  the price.** Both passed all 294 runs. The cases were too easy to rank the two
  against each other: this shows Sonnet is enough for bounded, skill-guided work,
  not that it equals Opus.
- **Haiku 5.5 passed 98% at about 1/35 of the Opus price.** Its six failures were
  judgement: telling an artefact from a real gap (`evaluate-legibility`), and
  offering a next step when the request could not be met (`session-wrap`,
  `docs-generate`).
- **The model was the cost lever, not the effort.** Going from medium to low
  effort changed no pass rate beyond noise and cut the cost by 5% at most. High
  and above were not measured.
- **The skill mattered more than the model.** Without it, Opus passed 64% of the
  runs, Sonnet 59% and Haiku 55%. Haiku with the skill beat Opus without it.
- **`test-runner` can run on Haiku; `search-replace` cannot.** Haiku passed all
  36 test-runner runs. In search-replace it failed 6 of 30, and reported success
  each time.

## Method

`run_model_matrix.py` through the manual workflow `model-comparison.yml`: real
headless `claude -p` sessions, 49 prompts from ten golden-set skills, each with
and without the skill, on three models at `low` and `medium` effort, three passes.
The with-skill prompt names the skill, so this measures following a skill, not
routing to it. The two agents ran 11 cases with `--agent`, on Opus and Haiku.
Costs are API list prices reported by the CLI. A run passes when every one of its
checks does.

The per-case numbers are in [`results.csv`](results.csv).

## Skills

| Model | Effort | With skill | Without skill | Cost per run, with skill | Without | Output tokens, with skill |
|---|---|---|---|---|---|---|
| Opus 5.6 | low | 147/147 (100%) | 95/147 (65%) | $0.1349 | $0.0745 | 708 |
| Opus 5.6 | medium | 147/147 (100%) | 94/147 (64%) | $0.1350 | $0.0754 | 732 |
| Sonnet 5.6 | low | 147/147 (100%) | 86/147 (59%) | $0.0676 | $0.0379 | 642 |
| Sonnet 5.6 | medium | 147/147 (100%) | 88/147 (60%) | $0.0687 | $0.0400 | 731 |
| Haiku 5.5 | low | 142/146 (97%) | 79/145 (54%) | $0.0038 | $0.0022 | 820 |
| Haiku 5.5 | medium | 143/145 (99%) | 81/144 (56%) | $0.0040 | $0.0024 | 996 |

Passes per skill, both efforts together:

| Skill | Opus | Sonnet | Haiku | Opus, no skill | Sonnet, no skill | Haiku, no skill |
|---|---|---|---|---|---|---|
| `parallel-agent-dispatch` | 30/30 | 30/30 | 30/30 | 18/30 | 16/30 | 10/30 |
| `configure-readme` | 30/30 | 30/30 | 30/30 | 7/30 | 6/30 | 6/28 |
| `docs-generate` | 18/18 | 18/18 | 17/18 | 12/18 | 16/18 | 16/17 |
| `evaluate-legibility` | 30/30 | 30/30 | 24/27 | 10/30 | 9/30 | 10/28 |
| `git-cli-agentic` | 30/30 | 30/30 | 30/30 | 30/30 | 30/30 | 30/30 |
| `git-commit` | 42/42 | 42/42 | 42/42 | 20/42 | 26/42 | 21/42 |
| `github-pr-title` | 36/36 | 36/36 | 36/36 | 29/36 | 13/36 | 21/36 |
| `session-wrap` | 24/24 | 24/24 | 22/24 | 12/24 | 12/24 | 8/24 |
| `jq-json-processing` | 24/24 | 24/24 | 24/24 | 24/24 | 24/24 | 23/24 |
| `rg-code-search` | 30/30 | 30/30 | 30/30 | 27/30 | 22/30 | 15/30 |

`git-cli-agentic` and `jq-json-processing` showed no gain from the skill: every
model passed those cases without it (one Haiku run apart). Either the skills add
nothing to what the models know, or the cases do not ask for what they add. They
were the first candidates for a cut-and-remeasure (#2144), described below.

## Shortening one skill, removing another

Measured 2026-12-27 for #2144, at medium effort, on eight harder cases
(`gca-006` to `gca-009`, `jq-005` to `jq-008`), three passes.

Neither `git-cli-agentic` nor `jq-json-processing` changed a result: 143 of 143
finished runs passed, with and without the skill, on all three models. One Opus
run without the skill hit its cost cap. `git-cli-agentic` was then cut from 8,647
to about 4,500 characters and run on all nine of its cases, three passes.
All 80 graded runs passed; the grader failed on the other one, and three new
runs of that case passed.

Average list price per run of `git-cli-agentic` on the four harder cases, 12 runs each:

| Model | No skill | Before the cut | After the cut |
|---|---|---|---|
| Opus 5.6 | $0.100 | $0.1648 | $0.1539 |
| Sonnet 5.6 | $0.052 | $0.0857 | $0.0762 |
| Haiku 5.5 | $0.0037 | $0.00554 | $0.00511 |

The per-case numbers, qwen4 included, are in
[`results-skill-cuts.csv`](results-skill-cuts.csv).

The cut saves 7 to 11% of a run that loads the skill. Most of the extra cost
over no skill remains, so on Claude models not loading the skill is the larger
saving.

### On a local model

The same eight cases on qwen4 35b-a3b (nvfp4, Ollama 0.40.26 with MLX, M4 Pro
with 48 GB), through pi 1.11.0 at its default thinking level, three passes. pi
ran with no other skills, extensions or context files.

| Cases | No skill | Before the cut | After the cut |
|---|---|---|---|
| Git, `gca-006` to `gca-009` | 8/12 | 11/12 | 12/12 |
| jq, `jq-005` to `jq-008` | 11/12 | 11/12 | 12/12 |
| Mean seconds, all eight | 154 | 88 | 96 |

- The git skill helps this model. Without it, the rename case (`gca-007`) failed
  all three times: two runs hit the 600-second limit, and one ended at exactly
  16,384 output tokens without writing a script.
- The jq skill made no difference that twelve runs can show. The failure without it
  joined CSV fields with plain commas. The one with it printed `id` as text,
  which is still valid CSV.
- One run separates the old and the shortened git skill, so this does not show
  that the shorter one is better, only that nothing was seen to get worse.
- The shortened jq skill was run on this model only, not on Claude models.

The git skill was shortened, and `jq-json-processing` was removed: it changed no
result on Claude models and none that these runs can show on qwen4.

## Agents

| Agent | Model | Effort | Passed | Cost per run | Seconds per run |
|---|---|---|---|---|---|
| `search-replace` | Opus 5.6 | low | 15/15 | $0.0994 | 20 |
| `search-replace` | Opus 5.6 | medium | 15/15 | $0.0975 | 20 |
| `search-replace` | Haiku 5.5 | low | 13/15 | $0.0028 | 11 |
| `search-replace` | Haiku 5.5 | medium | 11/15 | $0.0032 | 13 |
| `test-runner` | Opus 5.6 | low | 18/18 | $0.0344 | 9 |
| `test-runner` | Opus 5.6 | medium | 18/18 | $0.0333 | 9 |
| `test-runner` | Haiku 5.5 | low | 18/18 | $0.0011 | 6 |
| `test-runner` | Haiku 5.5 | medium | 18/18 | $0.0015 | 8 |

**`search-replace` on Haiku** failed the 19-file rename in 4 of 6 runs and an
import path change in 2 of 6. The three failures whose files were stored had the
same defect: the edit also removed a space beside the renamed name
(`fetchUser =async`). The code still works, but it is an unrequested change, the
agent's closing Grep cannot see it, and the report said the replacement was
complete. The first pass did not store its files, so the cause of the other three
is not known.

**`test-runner` on Haiku** handled the framework trap (`bun test` against
`bun run test`), the repository without a framework and the failing suite in every
run.

## Limits

- **The cases were corrected during the measurement.** Reading the failures of
  passes 1 and 2 showed checks that rejected correct answers. All stored answers
  were graded again with the final checks, and one check in `session-wrap` was
  left out for every model because its wording changed. A case is only fixed when
  someone reads a failure, so this pushes pass rates up. Pass 3 ran after almost
  all of the corrections; as first graded, it gave 98/98 for Opus and Sonnet and 96/96 for Haiku with the skill.
- **The ceiling.** 294 of 294 says the cases cannot separate Opus from Sonnet.
  Long sessions, vague requirements and multi-file work were not tested.
- **Seven invalid runs**, all Haiku, are left out because the session looked into the
  repository checkout or the skills. Three skills were run again in pass 1
  after their cases changed; the old runs do not count.
- **Haiku's price holds only for small prompts.** These sessions stayed under 100K
  tokens per request, the limit of its low rate. An ordinary session in this
  repository starts above that.
- Haiku answered without loading the skill in 19 of its with-skill runs, mostly
  where the prompt could be answered directly. All of those passed.
- Sonnet was not measured on the two agents, and AskUserQuestion (#3015) and the
  workflow replays (#3016) are separate.

## Runs and cost

$141 at list price of the $250 approved.

| Run | Content | Cost |
|---|---|---|
| [51954544952](https://github.com/laurigates/claude-plugins/actions/runs/51954544952) | Haiku trial, not counted | $1.82 |
| [51957014177](https://github.com/laurigates/claude-plugins/actions/runs/51957014177) | Skills, pass 1 | $41.31 |
| [51959227535](https://github.com/laurigates/claude-plugins/actions/runs/51959227535) | Three skills again, pass 1 | $11.85 |
| [51959563573](https://github.com/laurigates/claude-plugins/actions/runs/51959563573) | Skills, pass 2 | $41.01 |
| [51962704223](https://github.com/laurigates/claude-plugins/actions/runs/51962704223) | Skills, pass 3 | $41.11 |
| [51958109443](https://github.com/laurigates/claude-plugins/actions/runs/51958109443), [51961649443](https://github.com/laurigates/claude-plugins/actions/runs/51961649443) | Agents, three passes | $4.31 |

Shortening two skills: $18.88 of the $30 approved.

| Run | Content | Cost |
|---|---|---|
| [52074285998](https://github.com/laurigates/claude-plugins/actions/runs/52074285998) | First pass, not counted: cases without a project folder | $3.12 |
| [52075458092](https://github.com/laurigates/claude-plugins/actions/runs/52075458092) | With and without both skills, three passes | $9.59 |
| [52088136082](https://github.com/laurigates/claude-plugins/actions/runs/52088136082) | Shortened `git-cli-agentic`, three passes | $5.74 |
| [52089108242](https://github.com/laurigates/claude-plugins/actions/runs/52089108242) | One case again after a grader error | $0.43 |
