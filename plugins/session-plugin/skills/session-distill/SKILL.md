---
name: session-distill
description: "This session's durable learnings, each routed to one home: a rule, recipe, local skill, or plugin PR. Use when a session taught something worth keeping, or asked to distill or codify it."
allowed-tools: Bash(bash ${CLAUDE_SKILL_DIR}/../../scripts/distill-survey.sh *), Bash(bash ${CLAUDE_SKILL_DIR}/../../scripts/coverage-gap-register.sh *), Bash(bash ${CLAUDE_SKILL_DIR}/../../scripts/promote-push.sh *), Bash(mktemp *), Bash(echo *), Bash(git log *), Bash(git clone *), Bash(git add *), Bash(git commit *), Bash(just *), Bash(mkdir *), Bash(git diff *), Bash(git status *), Bash(git fetch *), Bash(git switch *), Bash(git checkout *), Bash(git branch *), Bash(gh label *), Bash(gh repo list *), Bash(gh issue list *), Read, Grep, Glob, Edit, Write, Skill, AskUserQuestion, TodoWrite
argument-hint: "--rules | --skills | --recipes | --process | --all | --dry-run | --orchestrated"
args: "[--rules] [--skills] [--recipes] [--process] [--all] [--dry-run] [--orchestrated]"
created: 2026-02-11
modified: 2026-12-23
reviewed: 2026-12-23
---

# session-distill

Distill session insights into reusable project knowledge.

## When to Use This Skill

| Use this skill when... | Use alternative when... |
|------------------------|------------------------|
| End of session, want to capture learnings | Full end-of-session pass (wrap + distill + feedback) -> `session-plugin:session-end` |
| Discovered a project pattern worth codifying | Capturing loose threads to taskwarrior -> `session-plugin:session-wrap` |
| Want learnings as rules/recipes in *this* repo | Need to write a blog post -> `/blog:post` |
| Discovered a pattern worth reusing | Need to analyze git history for docs gaps -> `/git:derive-docs` |
| Found a CLI workflow worth saving as a recipe | Need to configure a justfile from scratch -> `/configure:justfile` |
| Want to update rules based on session experience | Need to check project infrastructure -> `/configure:status` |
| Asked to "codify the workflow" or "analyze and promote session patterns to rules" | Need a one-off implementation, not a reusable rule -> implement directly |
| A pattern is reusable **beyond this repo** and belongs in a shared plugin/skill | The learning is project-specific -> keep it in this repo's `.claude/rules` |
| The session **invented a technique** with no home skill yet, or one a named plugin's skill is missing | Reporting friction/errors for triage -> `feedback-plugin:feedback-session` (the error loop) |
| The session did a multi-step operation **by hand that no skill covers**, not worked out enough to promote | A skill covered it but was not loaded -> nothing to record |

Reached via the end-of-session flow: [references/auto-surfacing.md](references/auto-surfacing.md).

## Core Principle: Update Over Add

Before proposing any artifact, evaluate: Does it update an existing one? Does an existing one already cover this? Is this genuinely new and reusable? See [REFERENCE.md](REFERENCE.md) for detailed evaluation criteria.

## Context

- Git repo detected: !`find . -maxdepth 1 -name '.git'`
- Justfile: !`find . -maxdepth 1 \( -name 'justfile' -o -name 'Justfile' \) -print -quit`
- Rules directory: !`find . -path '*/.claude/rules/*' -name '*.md' -type f -not -path '*/.claude/worktrees/*'`

Harnesses that don't execute `` !`…` `` context commands show these lines as
text; in that case run the three `find` commands yourself before Step 1.

## Parameters

| Parameter | Description |
|-----------|-------------|
| `--rules` | Only analyze potential rule updates |
| `--skills` | Only analyze potential skill updates |
| `--recipes` | Only analyze potential justfile recipe updates |
| `--process` | Only analyze potential process/methodology captures (script+recipe or project-local `.claude/skills/` skill) |
| `--all` | Analyze all categories (default) |
| `--dry-run` | Show proposals without applying changes |
| `--orchestrated` | Set by `session-plugin:session-end`. Apply `[UPDATE]` / `[NEW]` without any `AskUserQuestion`, whatever the permission mode; return each `[PROMOTE]` and `[REDUNDANT]` proposal as a `DEFERRED: <proposal>` line in the Step 5 report instead of asking — session-end confirms them in its single question. A `[GAP]` record is posted when its gates pass, and otherwise returned the same way |

## Tool Call Efficiency

Minimize LLM round-trips: batch file reads in a single response, combine evaluation and redundancy checking in one pass, complete one category before starting the next.

## Execution

Execute this session distillation workflow:

### Step 1: Run the distill collector, then read conversation for rules

Run the read-only collector — the distill-side analogue of `session-survey.sh`.
It mines this session's transcript (and the cross-session window) for the
mechanical signals, so you don't re-read the whole conversation for
commands/edits or re-run `just --dump` from memory:

```sh
bash "${CLAUDE_SKILL_DIR}/../../scripts/distill-survey.sh" \
  --session-id "${CLAUDE_SESSION_ID}" --window-sessions 10
```

Consume the digest (`RECIPE_CANDIDATES`, `HOT_FILES`, `HAND_ROLLED`, `COMMIT_INTERVALS` +
`COMMAND_DIGEST`, `RULE_HINTS_FROM_TOOLING`); field meanings and the pi fallback:
[references/collector-digest.md](references/collector-digest.md).

When `TRANSCRIPT_AVAILABLE=false` / `STATUS=SKIP` (fresh clone, remote sandbox,
mid-conversation flush, or no `--session-id`), fall back to reading the
conversation history directly for commands and edits.

**Durable rules live in conversation *reasoning*, not `tool_use` mining.** For
the rules category always read the conversation's decisions, corrections, and
constraints yourself — the collector deliberately does not pre-compute rules
beyond the narrow `RULE_HINTS_FROM_TOOLING` denial signal.

### Step 2: Evaluate and check redundancy (single pass per category)

When `--all`: complete rules -> skills -> recipes/process. Do not interleave.

**Rules** (`.claude/rules/*.md`): from the conversation reasoning (plus any
`RULE_HINTS_FROM_TOOLING` signal), Glob rule files and Read only the *subset*
the learning touches — the `HOT_FILES` paths and the rules adjacent to them —
then evaluate each insight in one pass (update/skip/remove/merge/add). Do not
glob-read every rule when the collector already narrowed the surface.

**Skills**: Glob relevant skill files (target specific plugins from Step 1),
Read in one response, evaluate in one pass.

**Recipes / process**: the collector already ran `just --dump`, so
`RECIPE_CANDIDATES` are already novel (not existing recipes). Route each per the
[destination table](references/routing.md) — a recurring single
command → a `just` recipe; a multi-step workflow → a script or a project-local
skill (see `--process`).

**Coverage gaps** (`--all` and `--orchestrated`): take the list session-end
passed, or build it from `HAND_ROLLED` and the conversation. When only gaps
qualified, skip the rule, skill and recipe reading.

### Step 3: Present proposals

Categorize as: `[UPDATE]`, `[SKIP]`, `[NEW]`, `[REDUNDANT]`, `[PROMOTE]` or `[GAP]` with file paths and reasons.

`[GAP]` is an operation done by hand that no skill covers and another repo could
need. What qualifies, the record and its gates are in
[references/coverage-gaps.md](references/coverage-gaps.md).

`[PROMOTE]` is the additive, cross-repo category: it targets a marketplace
plugin and is applied as a PR, never an edit to the current repo. When it
applies is in [references/promote.md](references/promote.md#when-to-promote).

### Step 4: Apply changes

If `--dry-run`: skip this step. If `--orchestrated`: apply `[UPDATE]` / `[NEW]`
directly and defer `[PROMOTE]` / `[REDUNDANT]` as `DEFERRED:` lines — no
`AskUserQuestion` in this step.

Record each `[GAP]` with `coverage-gap-register.sh`, as
[references/coverage-gaps.md](references/coverage-gaps.md#recording-it) says.
The script decides whether it may be posted without a question; anything it did
not post is a `DEFERRED:` line, or a question when this skill runs on its own.
A gap seen in two runs is also proposed as a `[PROMOTE]`.

Apply per the active permission mode — auto mode applies directly but **retains
`AskUserQuestion` for destructive `[REDUNDANT]` removals**; manual mode confirms
each category with `AskUserQuestion`; plan mode writes the proposals to the plan
file and calls `ExitPlanMode`. Where `AskUserQuestion` is unavailable, use the harness's
own question tool, or ask in plain text and end the turn. The full per-mode rules are in
[references/apply-modes.md](references/apply-modes.md).

For `[PROMOTE]` proposals, do **not** edit the current repo. Apply them via the
cross-repo PR hand-off below — gate it behind `AskUserQuestion` in every mode
(opening a PR against another repo is outward-facing), and never push to that
repo's default branch.

### Step 5: Report summary

Output concise summary of changes made, including any `[PROMOTE]` PRs opened
(with their URLs) so the promotion is traceable. List each `[GAP]` as recorded
(comment URL), deferred or dropped, with the reason.

## Routing a learning to a destination

Each surviving insight goes to exactly one home (rule, `just` recipe, script +
recipe, project-local `.claude/skills/` skill, `[PROMOTE]` PR, or `[GAP]` record); table and
`--process` split: [references/routing.md](references/routing.md).

## Cross-Repo Promotion ([PROMOTE])

### Routing: which plugin/skill should own it

Owner-by-domain table and new-vs-edit rule:
[references/promote.md](references/promote.md#routing-which-pluginskill-should-own-it).

### The PR hand-off (isolated clone — never edit cwd, never push to default)

The plugin source lives in its own repo; open a PR there and match its
conventions — listed in [references/promote.md](references/promote.md#plugin-repo-conventions).

**Do the whole promote in a throwaway clone, never in a long-lived local
checkout of the plugins repo.** A concurrent session can move `HEAD` under a shared
checkout and silently drop the edit (issue #2113 — see
[references/promote.md](references/promote.md#why-a-throwaway-clone-issue-2113)). `git worktree add` is **not** equivalent — it
registers in the shared checkout's `.git` and was itself observed failing
(`already used by worktree`) once `HEAD` had moved.

Clone first and note the printed directory. Shell variables do not survive to
the next Bash call, so write that literal path wherever `<work>` appears:

```bash
WORK=$(mktemp -d) && git clone --depth 1 --single-branch --branch main https://github.com/laurigates/claude-plugins.git "$WORK/claude-plugins" && echo "$WORK"
git -C <work>/claude-plugins switch -c <type>/<short-slug>
```

Write/Edit the SKILL.md and README under `<work>/claude-plugins` (absolute
paths) and the PR body in `<work>/pr-body.md`. Stage, then commit. The commit is
its own Bash call, with no pipe or `;` after it, so its exit code shows
([why](references/promote.md#commit-on-its-own-then-hand-off)):

```bash
git -C <work>/claude-plugins add <paths>
```

```bash
git -C <work>/claude-plugins commit -m "<conventional message>"
```

When the commit exited 0, hand off with the script, which pushes, opens the PR
and reads it back:

```bash
bash "${CLAUDE_SKILL_DIR}/../../scripts/promote-push.sh" --clone <work>/claude-plugins --title "<conventional title>" --body-file <work>/pr-body.md --label <plugin>
```

The clone is the only copy of the work. Remove it (`rm -rf <work>`) only when
the script printed `CLONE_REMOVABLE=true`; on anything else keep it, fix what
`REASON=` names and run the script again.

Cross-references for the shared-checkout hazard this avoids:
`repos/.claude/rules/shared-checkout-branch-isolation.md` (the
`git log --oneline origin/main..HEAD` check — a branch must contain only your own
commits; the script lists them as `COMMIT=` lines), `repos/.claude/rules/concurrent-session-pr-check.md`
(before recreating work that "vanished", check whether a peer session already
opened a PR for it — never pop a shared stash), and `git-plugin:git-coworker-check`
(run it before any operation that genuinely must touch a shared checkout).

Write the PR body per [references/promote.md](references/promote.md#pr-body).

## Agentic Optimizations

Command forms for the collector, git history, and justfile/rule discovery are in
[references/commands.md](references/commands.md).
