# Units in several repositories

Detail for [SKILL.md](../SKILL.md) § Inputs.

A unit may name its own repository with `repo` (`owner/name`) and `root` (absolute clone path),
both or neither, so one run can span several repositories. That unit's agents create their own
worktrees under `<root>/.claude/worktrees/` (a harness worktree would be of the session's
repository); the repairer and re-verifier use `<root>/.claude/worktrees/round2/`, so they never
reuse a first-round agent's path. Its `base` and `setup` default to the run's, and the run-level `gates` and `setup`
apply only when `repo` equals the run's `repo`. Finalise pushes and opens each PR in its unit's
repository, and every row carries `repo`, `root` and `base`. `repair-round` has no per-unit
repository yet, so a cross-repository `FIX_NEEDED` row needs its own `repair-round` run with
that unit's `repo` and `root` as the run-level values; a row that names another repository aborts
the run (`other-repository`).
