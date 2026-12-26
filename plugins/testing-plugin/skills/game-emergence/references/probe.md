# The Probe

A probe is the small program in the game's repository that lets
`emergence.py` play it.

## Contract

- Reads jobs from stdin, one JSON object a line, until the end of input:
  `{"habits": ["oil", "spark"], "seed": 3}`. No habits means the baseline.
- Writes one line for each job, in the same order:
  `{"habits": ["oil", "spark"], "seed": 3, "metrics": {"score": 4.5}, "events": {"fire": 2}}`.
- `metrics` are finite numbers, the same names in every line. `events` count
  things that happened, and those that did not can be left out.
- Exits with an error on an unknown habit or a run that broke. Logs go to stderr.
- The same job gives the same line. `run` plays five jobs twice, in another
  process, and stops when they differ.

`run` starts `--jobs` probes at once and splits the work, so a probe needs no
threads of its own.

## The baseline player

Habits are added to a player who already plays sensibly. With a player who does
nothing, most verbs have nothing to act on. With one who is near perfect, the
figures sit at their ceiling and nothing can show. Set the difficulty so that
the baseline gets most of the way, not all.

A habit adds to the baseline or replaces one decision of it. When two habits
replace the same decision, one of them wins: that pair says nothing.

## Metrics

Take more than the score. Include:

- each goal on its own, before it is cut off at a limit
- how the others fare: mood, crowd, enemies, the state of the world
- activity: how often each system did anything
- events by name, most of all those that start in one system and end in another

## Seeds and randomness

Draw random numbers by what they are for (a generator keyed by seed, purpose and
day), not from one shared stream. With one stream, any extra draw changes every
later one, and each habit looks connected to everything. If the game has a
shared stream, the `control` shows it: use more seeds.

A seed has to change something that matters. A fixed test map with a fixed storm
gives one sample however many seeds are run.

## Size

Runs = (1 + habits + pairs) x seeds. 18 habits on 8 seeds are 1,376 runs. If that
takes over a few minutes, use fewer habits before fewer seeds.

## Games that only run live

| The game has | Use it as |
|---|---|
| A headless simulation | The probe itself |
| A server that takes scripted clients | The probe starts a server for each job |
| A debug or command interface | The probe sends commands and reads the state; expect dozens of runs, not thousands |
| Only a screen | An agent with a motive plays and logs its guesses. No pairs: look for leads, then ask for a headless hook |

With few runs, test only the pairs that a lead names, and use the seeds for
confirming.
