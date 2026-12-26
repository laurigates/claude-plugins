---
name: game-emergence
description: Find emergent gameplay with agent playtests and leave room for it. Use when asking which game mechanics combine, what players might invent, or whether to keep or fix an exploit.
allowed-tools: Bash(python3 -I ${CLAUDE_SKILL_DIR}/scripts/emergence.py *), Read, Write, Edit, Grep, Glob, TodoWrite
created: 2026-12-26
modified: 2026-12-26
reviewed: 2026-12-26
---

# Emergent Gameplay

Emergent gameplay is what the rules do together that no rule says. That can be
measured: play habit A, habit B, both and neither on the same seeds. What both
do, less what each does alone, is the part that came from their meeting.

Agents play and scripts measure. A person decides what is fun, because neither
the numbers nor an agent can tell.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|---|---|
| Asking what players could do that nobody planned | Checking a planned rule works: an ordinary test |
| A strategy or bug turned up: keep it or fix it? | The game crashes or the state is corrupt: fix it |
| Choosing which mechanic to add or connect next | Checking whether one strategy wins too much: balance bots and win rates |
| | Judging whether another experiment is sound: `measurement-controls` |

## 1. Write down what is planned

Copy [assets/EMERGENCE.md](assets/EMERGENCE.md) to the game's `docs/`. Fill in,
before anything is played:

- **What surprises are for** in this game, in one or two sentences: clever
  solutions, comic accidents, a living world. Take them from the design docs.
- **What is off limits**: the game's own rules on tone, safety and fairness.
- **Combinations the designer already knows.** Only what is not on this list can
  be a discovery.

## 2. List the habits

A habit is one thing a player might keep doing, small enough to combine with
others. Take them from the verbs in the code, not from the strategy guide:

- each verb used too much, and each never used
- each verb used at the wrong time or on the wrong thing
- motives other than winning: to be kind, tidy, lazy, greedy, or to see what
  breaks

Ten to twenty is enough. Add a `control`: something that costs nothing and
should not matter. Its hits show the false alarm rate.

## 3. Let agents play

**Breadth: habits in pairs.** For a game that runs without a screen, write a
probe: a command that reads `{"habits": ["a", "b"], "seed": 3}` lines on stdin
and answers each with the same plus `metrics` and `events`. The contract, and
what to do for a game that only runs live, is in
[references/probe.md](references/probe.md).

```bash
python3 -I ${CLAUDE_SKILL_DIR}/scripts/emergence.py run --probe "CMD" --habits control,a,b,c \
  --seeds 1-8 --out screen.jsonl
python3 -I ${CLAUDE_SKILL_DIR}/scripts/emergence.py pairs screen.jsonl --control control --save candidates.json
python3 -I ${CLAUDE_SKILL_DIR}/scripts/emergence.py run --probe "CMD" --candidates candidates.json \
  --seeds 101-124 --out fresh.jsonl
python3 -I ${CLAUDE_SKILL_DIR}/scripts/emergence.py confirm fresh.jsonl --candidates candidates.json
```

**Depth: an agent with a motive.** Pairs find only what the habits hold. Have an
agent play as somebody: a child who ignores the goal, a player who hates one
rule, a friend who only helps. Before each move that matters it writes what it
expects. Every wrong guess is a lead. Turn each lead into a habit and run it
through the commands: an agent's account of what happened is not evidence, the
game's log is.

Read the output in this order:

1. `INERT`: a habit the game never applied. Fix the probe before reading on.
2. `DISTINCT_SEEDS`: when all seeds play the same, the result is exact for that
   one start and says nothing about others. Vary the map or the start.
3. `CONTROL_HITS`: above 0, raise `--min-effect` or `--seeds`.
4. The kinds: `unlock` and `reversal` first, then `amplify` and `cancel`.
   `dampen` is often only a shared budget. `overlap` is counted, not listed.
5. The list of connections: a mechanic with none is an island (step 6).

## 4. Explain it, or drop it

For every candidate that held, find the chain in the code or the event log and
write it as "A, so B, so C". Then test the explanation with one more run: take
out the middle link, or change the timing. Common dull explanations:

| Looks like | Is |
|---|---|
| One habit cancels the harm of another | It stopped the activity altogether: no bids, so no bad bids |
| Two habits dampen each other | Both spend the same points, money or time |
| Two habits contradict | The last one to act wins |
| A combination does nothing new | The figure is at its ceiling. Make the game harder and measure again |

## 5. Decide with the person

Put each explained finding through five questions, and record the answers:

1. **Second order?** No single rule says it.
2. **Seen?** The player can see it happen and see why.
3. **Common enough?** It comes up in ordinary play, not once in a thousand runs.
4. **In the fiction?** It is something this world would do.
5. **Does it open or close?** Afterwards there are more good ways to play, or one.

| Verdict | When | Do |
|---|---|---|
| Keep | Yes to all, and it opens | Pin it with a test, so that a later balance change does not remove it unnoticed |
| Show | Good, but nobody would notice | Add a sign: a sound, a line of text, a reaction |
| Feed | Good, but rare | Put the parts near each other more often |
| Bound | Good, but it crowds out the rest | Give it a cost or a counter, not a ban |
| Fix | It breaks the game, the fiction or somebody's evening | Fix it, and write down what was lost |

The verdict is the person's. Recommend one, with a way to see it for themselves:
a seed, a clip or steps to repeat.

## 6. Leave room

```bash
python3 -I ${CLAUDE_SKILL_DIR}/scripts/emergence.py room screen.jsonl --score METRIC --by A,B,C
```

This counts the clearly different ways to play that do about as well as the best.
`--by` takes the few figures by which a player would call two games different. With
every figure, chance events make each run look like a style of its own.

Save `DIFFERENT` and the list of connections with the version. After a new
mechanic or a balance change, both should hold or grow. When they fall, the
change closed something.

- **Connect islands before adding mechanics.** Give an existing one a second
  effect or a second thing it reacts to.
- **Connect through shared state** (wet, on fire, tired, noisy), not with a rule
  for each pair. Then the next mechanic meets all the others for free.
- **Let everybody obey the same rules**: players, others and things.
- **Refuse with a reason from the world** ("too heavy"), not with a list of
  allowed uses.
- **Put things that react to each other in the same place.**
- **Leave slack**: some time, money and space the goal does not need.

The reasons and sources are in [references/research.md](references/research.md).

## What This Cannot Tell

- Whether it is fun. Only people can say, and what they do without being asked
  counts for more than what they answer.
- What needs three habits, exact timing or skilled hands. Pairs find pairs.
- Anything the metrics leave out. If a finding by hand was not in the list, add
  the figure that would have shown it.
