# Units in several repositories

Detail for [SKILL.md](../SKILL.md) § Inputs.

A unit may name its own repository with `repo` (`owner/name`) and `root` (absolute clone path),
both or neither, so one run can span several repositories. That unit's agents create their own
worktrees under `<root>/.claude/worktrees/` (a harness worktree would be of the session's
repository); the repairer and re-verifier use `<root>/.claude/worktrees/round2/`, so they never
reuse a first-round agent's path. Its `base` and `setup` default to the run's, and the run-level `gates` and `setup`
apply only when `repo` equals the run's `repo`. Finalise pushes and opens each PR in its unit's
repository, and every row carries `repo`, `root` and `base`.

`repair-round` takes the same two fields, so `FIX_NEEDED` rows of several repositories go into one
run as they are. Two things differ:

- A row whose `repo` and `root` are the run's own (a trailing slash aside) keeps harness isolation; only a unit of another
  clone makes its own worktrees.
- Those worktrees are under `<root>/.claude/worktrees/repair-round/`, because the `implement-verify`
  run may have left its own behind. Before a second `repair-round` run on the same unit, remove
  the first run's with `git -C <root> worktree remove <path>`, never `--force`.

One of the two fields without the other, or a relative `root`, aborts the run (`incomplete-repo`).

## Scratch files

Every agent of a run and the session that started it share one scratch directory. Each brief therefore
tells its agent to make a directory with `mktemp -d` and keep its scratch files there; the session does
the same. Observed in #4235: an agent wrote its own `one.sh` over the session's test helper, and the
session's next run of 27 suites printed nothing, which was close to being read as a pass.
