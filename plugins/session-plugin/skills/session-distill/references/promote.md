# session-distill — Cross-Repo Promotion ([PROMOTE])

## Why promote

The other categories keep knowledge in *this* repo. `[PROMOTE]` is how a
session-invented pattern reaches the **shared plugin marketplace** so every repo
benefits — the additive complement to `feedback-plugin`'s error loop (which only
fires on friction). A near-zero-friction session can still produce several
`[PROMOTE]` candidates.

## When to promote

`[PROMOTE]` is the **additive, cross-repo** category — distinct from the others,
which all write *this* repo's `.claude/`. Use it when the insight is reusable
**beyond this repo** and belongs in a marketplace plugin: either a pattern the
session invented that has **no home skill yet** (→ propose a new skill), or a
capability an **existing named skill is missing** (→ propose an edit to it). A
`[PROMOTE]` does not require anything to have gone wrong — a smooth session that
produced a strong reusable technique is exactly its trigger. Each `[PROMOTE]`
names a target `<plugin>/skills/<skill>` (new or existing) and is applied as a
**PR against the plugin repo**, never an edit to the current repo (see
[Cross-Repo Promotion](../SKILL.md#cross-repo-promotion-promote)).

## Routing: which plugin/skill should own it

Pick the target by the pattern's domain, most specific first:

| Pattern is about… | Likely owner |
|-------------------|--------------|
| A language/tool's build/test/lint (cargo, uv, biome…) | that language plugin (`rust-plugin`, `python-plugin`, …) |
| Multi-agent orchestration, waves, worktrees, dispatch | `agent-patterns-plugin` / `workflow-orchestration-plugin` |
| Git, PRs, merges, rebases, conflicts | `git-plugin` |
| CI/infra/repo configuration | `configure-plugin` / `github-actions-plugin` |
| Nothing fits, but it's clearly reusable | propose a new skill in the closest plugin and flag the routing choice for review |

Then decide **new skill vs. edit existing**: glob the owner plugin's `skills/`,
read the closest few, and prefer extending an existing skill (a new section +
cross-link) over a new skill unless the pattern is genuinely its own topic
(`Update Over Add` still applies — across repos now).

## Plugin repo conventions

The plugin source lives in its own repo. Open a PR there; the human reviews and
merges. Match the repo's conventions: skills are auto-discovered (add
`skills/<name>/SKILL.md` with dated frontmatter + `user-invocable`/`allowed-tools`),
update the plugin README's skill catalog, keep `!`-context commands free of pipes/
redirects, use a conventional commit (`feat(<plugin>):` for a new skill,
`docs(<plugin>):` for an edit — release-please versions from it), and apply the
existing `build:<plugin>` routing label (a bare `<plugin>` label does not exist,
so opening the PR fails on it).

## Why a throwaway clone (issue #2113)

That checkout is frequently contended by a
concurrent Claude session: a coworker's operation can autostash your in-flight
edit and move `HEAD` between two of your calls, so the next `git add`/`commit`
reports *"nothing to commit, working tree clean"* and the edit is silently gone
(issue #2113). A fresh clone shares no `.git` with that checkout, so no coworker
can move `HEAD` under it.

## Commit on its own, then hand off

The commit runs as its own Bash call, and you read its exit code before the next
step. A commit hook can reject the commit, and a pipe (`| tail`), a `;` or an
`echo` after it replaces that exit code with the last command's. In one session
the commit failed that way, the next commands pushed an empty branch, and the
clone was deleted.

`promote-push.sh` does the rest. It refuses, before pushing anything:

| `REASON=` | Do |
|---|---|
| `no_commits` | The commit did not happen. Run it again on its own and read the error |
| `uncommitted_changes` | Something is staged, unstaged or untracked. Commit it, or delete it if it is not part of the work |
| `default_branch`, `detached_head` | `git switch -c <type>/<short-slug>`, then run the script again |

After the push it opens the PR and compares the PR's head and commit count with
the clone's. `CLONE_REMOVABLE=true` means both match and the script found nothing
else in the clone. It does not look at the reflog: a commit that only the reflog
still reaches, after a reset or a deleted branch, goes with the clone. `other_work`
means the PR is complete, but the clone also has a stash, another unpushed branch,
a commit only a local tag reaches, a local tag on a file or tree, a linked worktree, a nested git repository or
gitignored files. Each `NESTED_REPO=` line (the first 20) names a repository whose
own commits this PR does not carry: push or move what it holds, then remove it.
Read the `IGNORED=` lines (the first 20; `node_modules`, `.venv`, `__pycache__`, tool
caches and `.DS_Store` are left out): commit a file that belongs in the PR with
`git add -f`, delete the ones that do not, and run the script again. After a push, PR or read-back
failure (a missing label is a common one), fix the cause and run the script
again: it reuses the pushed branch and an open PR.

## PR body

The PR body should cite the session as evidence (what the pattern is, why it's
reusable, where it was used) — the additive analogue of the friction loop's
evidence summary.

## The shared-checkout hazard the clone avoids

Related checks:
`repos/.claude/rules/shared-checkout-branch-isolation.md` (the
`git log --oneline origin/main..HEAD` check — a branch must contain only your own
commits; the script lists them as `COMMIT=` lines), `repos/.claude/rules/concurrent-session-pr-check.md`
(before recreating work that "vanished", check whether a peer session already
opened a PR for it — never pop a shared stash), and `git-plugin:git-coworker-check`
(run it before any operation that genuinely must touch a shared checkout).
