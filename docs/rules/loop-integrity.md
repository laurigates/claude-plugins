# Loop Integrity: evidence and origin

The always-loaded rule [`.claude/rules/loop-integrity.md`](../../.claude/rules/loop-integrity.md)
states the two pillars and the runaway bound. This page holds the measurement
behind Pillar 1 and the discussion the rule was distilled from, moved here
verbatim on 2026-11-24 so they no longer load on every turn, the per-skill
table and related links, moved on 2026-12-01, and the evidence behind three
sentences of the rule, moved on 2026-12-16.

## Why the verifier must have no stake (Pillar 1)

> Measured 2026-09-04 (`claude-plugins`, seven issue→PR pipelines). Each
> implementer ran an external model over its **own** diff before opening its PR,
> with an adversarial brief and instructions to verify each finding. Across all
> seven that pass accepted **zero** findings. A second pass by a fresh agent that
> had not done the work — same model, different brief, and re-running the
> implementer's own gates rather than reading its report — held four of the seven
> PRs. It found six reproduced bypasses in a hook whose 45-assertion suite was
> fully green, a PR whose every gate number predated a bot push to its branch,
> and a guard that counted any `*.md` file as a template. The variable was not
> the model or the prompt; it was whether the reviewer had a stake in the work
> being done.

## Evidence behind the rule's limits

The first three moved verbatim from the rule; the instruction each supports
stays there.

- **Reciprocal verifier pairs (Pillar 1).** In arXiv 2609.24967, such pairs
  drifted off the verification protocol in 94% of trajectories across 10 models
  once compliance conflicted with reward.
- **State-packet prior art (Pillar 2).** RSIAgent's action→consequence memory
  (#2693) is prior art for *Changed since last run*.
- **Useless-source stop counter (Bounding runaway).** In arXiv 2610.06191 agents
  labelled a failing source's results useless 97–100% of the time yet rarely
  stopped on that judgment, and prompt cues moved when they stopped, not what
  they stopped on.
- **Stop on the first mechanical pass (Bounding runaway).** In arXiv 2611.14960
  ("Termination Lag: Coding Agents Solve Early but Stop Late"), across five
  models and three SWE-bench sets, 38–82% of successful runs had a correct patch
  on their first edit, yet a median of 35–37% of steps came after the solution
  was already correct (#3731).

## Origin

Distilled from the r/ClaudeCode "Goal and Loop — kinda the same?" discussion,
where the load-bearing observations were that native `/goal` *"spawns a
fresh/neutral agent that checks if the conditions are met"* (Pillar 1), that
self-review is *"fundamentally flawed because the review is not independent —
agents optimise for completion not correctness"* (Pillar 1), and that a loop
which *"mutates its own goal file without leaving that packet behind"* is
*"automating context drift"* (Pillar 2). The packet field list is that comment's
verbatim shape.

## Scope

The rule is the governance layer under the looping skills. It does **not**
reimplement Claude Code's native `/goal` (stop-hook + neutral verifier) or
`/loop` (scheduled re-run); it distils *why those work* into a bar our own
loops can meet.

## Where this applies

| Skill | How it should meet the bar |
|-------|----------------------------|
| `project-plugin:project-test-loop` | Mechanical stop (green suite) is already independent; the ceiling is `--max-cycles` and the "same test fails 3×" stop |
| `workflow-orchestration-plugin:workflow-checkpoint-refactor` | Phase acceptance gets an independent verifier before `done`; the plan file *is* the state packet (carries verifier result + changed-since fields) |
| `project-plugin:project-continue` | Reads the state packet to re-enter; never assumes the prior session's reasoning |
| `agent-patterns-plugin:execution-grounded-review` | The reusable independent verifier a behaviour-based stop condition delegates to — runs the suite first, grounds each criterion in execution evidence |
| Any self-mutating "treadmill" plan | Write the packet before rewriting the goal toward the next phase |

## Related

- `agent-patterns-plugin:adversarial-review` — the isolated second-pass reviewer that a judgement-based stop condition delegates to
- `agent-patterns-plugin:execution-grounded-review` — the execution-grounded verifier a *behaviour*-based stop condition delegates to (Pillar 1)
- `agent-patterns-plugin:cold-read-gate` — the isolation pattern both pillars reuse
- `agent-patterns-plugin:verify-before-plan` — independent review of the loop's *premises* before it starts
- `.claude/rules/agent-coworker-detection.md` — baseline-drift snapshots, the local-state sibling of the state packet
- `.claude/rules/pr-branch-sync.md` — the remote sibling: confirm the branch a loop builds on is still live
- `.claude/rules/regression-testing.md` — `scripts/check-loop-integrity.sh` is this rule's semantic guard
