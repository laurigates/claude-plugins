# Sync Notes for git-merge-hazards

Maintainer notes on [SKILL.md](../SKILL.md). Its numbered sections (§1 to §6) are
the verbatim text of the promoted `~/.claude/rules/pr-merge-hazards.md` rule, with
the exceptions listed in this file. Read it when syncing that rule.

- The `## Agentic Optimizations` table is this skill's own command index; leave it
  out when syncing with `pr-merge-hazards.md`.
- §5's follow-on subsections moved verbatim into `references/`; they are still
  rule text when syncing. §3's pointer moved too, but its registration-race text
  diverged (see **Diverged, not yet mirrored: §3's registration race**).
- §2's **Nothing tells you this happened** and **Telling an accident from a
  decision** bullets moved verbatim into
  [stranded-child-audit.md](stranded-child-audit.md) (#3644); they are still
  rule text when syncing, and SKILL.md keeps a one-line pointer.
- The `## Rebase or squash` section is skill-only (#3644): it names the
  `single_concern` case the rule's one-line summary omits. Mirror its
  single-concern clause into `pr-merge-hazards.md`, or the next sync leaves the
  rule reading two same-`type(scope)` commits as rebase-eligible.
- The `## Merge shepherd` section is skill-only: it points at
  `scripts/merge-chain.sh`, `scripts/cleanup-merged.sh` and
  [merge-shepherd.md](merge-shepherd.md). SKILL.md
  has to fit the 12,000-character band that `test-no-force-stack.sh` pins, so longer
  text goes in `references/`.
- Skill-only, not in `pr-merge-hazards.md`: §4's multi-PR routing sentence (a
  ruleset requiring up-to-date branches sends a batch to `scripts/merge-chain.sh`;
  the `Repository rule violations found` tell is in
  [serial-merge-chain.md](serial-merge-chain.md), #3285). Mirror it into the
  chezmoi rule and its stub's §4 copy, or the next sync removes it from this skill.
- Skill-only, not in `pr-merge-hazards.md`: §6, §4's merge-endpoint pointer, and
  the three §2 bullets **Check the base first**, **No-force alternative** and
  **Delta-apply**. The chezmoi rule does not carry those three §2 bullets yet. Mirror them there, or the
  next sync removes them from this skill.
- Skill-only, not in `pr-merge-hazards.md`: §2's **Fork PR on an open upstream
  PR's head** bullet and [fork-upstream-base.md](fork-upstream-base.md) (#3445).
  Mirror the bullet into the chezmoi rule, or the next sync removes it from this
  skill. The Agentic Optimizations table dropped its merge-over-red row to make
  room under the size band (10,000 characters then); §4's prose carries the same two checks.
- Skill-only, not in the body of `pr-merge-hazards.md`: §1's REVIEW-bucket sentence,
  the last sentence of the **Fix** bullet (#2268). The chezmoi rule keeps that
  sentence in its notes outside the body. Move it into the body there, or the next
  sync deletes it from this skill, and `scripts/check-branch-containment-guidance.sh`
  then fails on `branch_audit_uncaveated`.
- **Diverged, not yet mirrored: §3's registration race.** The CI-registration
  bullet in [stacked-chain-push.md](stacked-chain-push.md) replaces the chezmoi
  copy's expected-count gate with a pointer to `scripts/merge-chain.sh`, which
  waits for every check to complete on a head two reads agree on and keeps only
  the latest run of each check. It once carried a hand-written rollup poll
  (#2826), removed because it read a superseded cancelled run as a failure
  (#3380). Mirror the pointer into `pr-merge-hazards.md`, or the next sync
  reinstates the count gate that broke on path-filtered workflows.
- Two gates, §1's merged-ness authority order and §4 (minus its skill-only
  merge-endpoint pointer), are also reproduced verbatim in the
  `pr-merge-hazards.md` stub, because they are read *while* the decision is being
  made. Edit both copies together.
- §1 overlaps `git-plugin:deadbranch` Step 1.5, which carries the same three
  signals scoped to branch cleanup.
- §2 and §3 describe **ad-hoc** chains, meaning PRs whose base is another PR's
  branch. A stack **registered with GitHub** (`gh stack`) retargets its upper PRs
  itself on merge, so the auto-close hazard and the manual retarget/rebase
  ordering do not apply there. See `git-plugin:git-stacked-prs`.
- The two encoded recipes cited in §1 and §2 are the author's own (a `just -g`
  recipe in `laurigates/dotfiles`, and a sweep script in
  `laurigates/claude-plugins`), not commands a plugin consumer already has. Read
  the authority ladder in §1 as the instruction. The recipe is a convenience, and
  its REVIEW bucket measured ~90% false positives (#2268).
