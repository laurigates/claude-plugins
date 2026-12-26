# What the Method Rests On

Read on 2026-12-26. Each entry says what was taken from it.

## Design

- Harvey Smith and Randy Smith, [Practical Techniques for Implementing Emergent
  Gameplay](https://mirror.deusexnetwork.com/planetdeusex.com/witchboy/GDC04_Emergence/index.htm),
  GDC 2004, from the makers of Deus Ex and Thief. They define emergence as a
  second-order dynamic from the interaction of first-order mechanics: the test
  for a pair. Their litmus test (second order, common enough, perceptible, fits
  the fantasy) is the first four questions of the verdict. Also theirs: add
  indirect connections, invest in mechanics that have many, connect through a
  general stimulus system, and put the parts near each other. In one game, fire
  elementals relit torches near guards, but no level had both.
- The chemistry engine of Breath of the Wild, [as reported from GDC
  2017](https://www.thumbsticks.com/gdc-17-breath-of-the-wild-science-lies):
  elements change materials, elements change each other, materials do not change
  each other. A few general rules instead of one for each pair.
- [When bugs become
  features](https://pcgamer.com/when-bugs-become-features-why-dynamic-game-systems-surprise-their-creators),
  PC Gamer. Players of Wildfire stacked frozen enemies into stairs and the
  makers supported it. A MUD whose giant wind chimes crashed the server removed
  them. Keep, bound and fix come from cases like these.
- Raph Koster, [Depth and
  design](https://www.raphkoster.com/wp-content/uploads/2026/07/Depth-and-design.pdf).
  A measure of depth needs a filter for people, or it rewards what interests a
  machine. Hence a person gives the verdict.

## Machines that play

- Baker et al. 2019, [Emergent tool use](https://arxiv.org/pdf/1909.07528).
  Hide-and-seek agents went through six strategies. Reward did not show when a
  new one appeared; figures such as how far boxes moved did. Hence metrics
  beyond the score.
- Lehman et al. 2018, [The Surprising Creativity of Digital
  Evolution](https://arxiv.org/pdf/1803.03453). Surprises are common, treated as
  obstacles and lost. Hence the findings file, and writing down what a fix
  removed.
- Bravi and Lucas 2021, [Rinascimento](https://ar5iv.labs.arxiv.org/html/2106.08371).
  Searching for different ways of playing, not only the best, showed players who
  hoard and swap coins forever. Hence `room`.
- Gordillo et al. 2021, [Curiosity-driven
  playtesting](https://ar5iv.labs.arxiv.org/html/2103.13798). Agents rewarded
  only for new places climbed out of the map and reached areas meant to be shut.
  Hence motives other than winning.
- Silva et al. 2018, [Exploring Gameplay With AI
  Agents](https://ar5iv.arxiv.org/html/1811.06962). For The Sims Mobile the
  rules were rebuilt as a separate simulator, about a thousand times faster than
  the game. Hence the headless probe.

## Language models as players

- [Leveraging LLM Agents for Automated Video Game
  Testing](https://arxiv.org/html/2509.22170v1), 2025. The agent found more
  seeded bugs than the other testers did, and 30% of its alarms were false.
  Hence an agent's report is a lead and not a finding.
- [SpeedrunBench](https://arxiv.org/pdf/2610.08076), 2026. No agent reached a
  human record. The one glitch in it was found by a person. Expect agents to
  cover breadth, and people to find what takes skill.

## Not from the literature

The kinds of interaction, the thresholds (`--min-effect 1`, `--min-t 4`,
`--apart 2`) and the size of the screen are judgement, tried on two games. The
planted cases in `scripts/tests` show what they catch and what they miss.
