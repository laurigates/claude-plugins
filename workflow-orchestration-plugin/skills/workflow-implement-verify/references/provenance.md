# Where these templates came from

Moved from `SKILL.md` to keep the body under the size WARN.

They were distilled from 51 ad-hoc implement runs and 12 ad-hoc repair runs
written on the fly across 14 projects. Measured from the run records:

- 44 of the 51 implement runs added a fresh verifier per unit, and 11 ran a
  repair round in the same run. The existing `git-plugin:git-issue`
  `issue-group-wave` template has neither.
- 20 runs opened PRs from inside the parallel agents, against the
  push-only-in-finalise rule in `.claude/rules/workflow-vs-skill.md`.
- Three repair runs gated with `if (!v || v.approved)`. When the verifier died,
  that check skipped the repair and reported the unit as approved. Here a null
  verdict is `UNVERIFIED` and is never landed.
- Only 1 of the 51 used a grouping stage. Callers almost always knew their units,
  so `units` is the primary input.
