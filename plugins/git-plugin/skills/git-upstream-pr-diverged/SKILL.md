---
name: git-upstream-pr-diverged
description: Submit a diverged-fork commit to upstream as a clean PR via cherry-pick with re-derive fallback, message scrubbing, and regression checks. Use when direct rebase fails.
args: "<sha> [--topic <slug>]"
allowed-tools: Bash(git status *), Bash(git diff *), Bash(git show *), Bash(git remote *), Bash(git checkout *), Bash(git cherry-pick *), Bash(git commit *), Bash(git push *), Bash(git worktree add --detach ../upstream-baseline *), Bash(git worktree remove ../upstream-baseline), Bash(git branch *), Bash(git patch-id *), Bash(gh pr *), Bash(bash ${CLAUDE_SKILL_DIR}/scripts/check-eligibility.sh *), Bash(bash ${CLAUDE_SKILL_DIR}/scripts/prepare-branch.sh *), Bash(bash ${CLAUDE_SKILL_DIR}/scripts/scrub-commit.sh *), Bash(git log *), Bash(git fetch *), Bash(git switch *), Bash(git reset *), Bash(git rev-list *), Bash(git rev-parse *), Bash(git cat-file *), Bash(gh repo *), Bash(uv *), Bash(pytest *), Bash(ruff *), Read, Edit, Write, Grep, Glob, TodoWrite
argument-hint: "<sha-to-send-upstream>"
created: 2026-04-29
modified: 2026-12-23
reviewed: 2026-12-23
---

# /git:upstream-pr-diverged

Submit a single commit from a heavily-diverged fork back to upstream as a clean, regression-free PR. The simpler `/git:upstream-pr` covers aligned-fork cherry-picks; this skill handles the case where direct rebase fails.

## When to Use This Skill

| Use this skill when... | Use `/git:upstream-pr` instead when... |
|------------------------|----------------------------------------|
| Fork has substantially diverged from upstream | Fork and upstream are roughly aligned |
| Cherry-pick may produce many conflicts on shared modules | Single commit applies cleanly |
| You need patch-id matching for already-applied content | You want a quick cherry-pick + cross-fork PR |
| The change touches files that may be fork-only | All touched files exist upstream |
| The PR needs commit-message scrubbing (fork issue refs, Claude trailers) | Commit messages are already upstream-clean |
| Pre-flight regression check against upstream baseline matters | The change is trivial enough to skip pre-flight |

## Configuration

Optional per-project settings live in `.claude/upstream-pr.local.md` (gitignored): `upstream_remote` (default `upstream`), `upstream_repo`, `branch_prefix` (default `pr-upstream/`), `linter_cmd` and `test_cmd` (empty skips the pre-flight), `pr_body_template_path`. Field table, defaults and an example file: [REFERENCE.md § Configuration](REFERENCE.md#configuration).

## Context

- Current branch: !`git branch --show-current`
- Working tree: !`git status --porcelain=v2 --branch`
- Remotes: !`git remote -v`
- Config file: !`find . -path '*/.claude/*' -maxdepth 2 -name 'upstream-pr.local.md'`

## Parameters

Parse from `$ARGUMENTS`:

| Parameter | Required | Description |
|-----------|----------|-------------|
| `<sha>` | Yes | Commit SHA on the fork to send upstream |
| `--topic <slug>` | No | Topic slug for branch name; auto-derived from commit subject if omitted |

## Execution

Execute this upstream-PR workflow:

### Step 1: Check eligibility

Run the eligibility check before touching any branch:

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/check-eligibility.sh" <sha>
```

Exit codes drive next steps:

| Exit | Meaning | Action |
|------|---------|--------|
| `0` | Every touched file exists upstream and content is novel | Proceed to Step 2 |
| `1` | At least one fork-only file | Stop. Tell the user the change isn't standalone-PR-able; predecessor feature must land first |
| `3` | Content already applied upstream under a different SHA | Stop. Report the matching upstream commit; nothing to PR |

The patch-id check (`git patch-id --stable`) catches re-applied content from maintainer re-merges or squashes — even when the SHA differs.

### Step 2: Prepare the branch

Derive a topic slug from the commit subject if `--topic` was not provided. Then:

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/prepare-branch.sh" <topic-slug> <sha>
```

The script:

1. Verifies a clean working tree
2. Re-runs the eligibility check
3. Fetches the upstream remote
4. Creates `<branch_prefix><topic-slug>` from `<upstream_remote>/main` (or `/master`)
5. Cherry-picks `<sha>`
6. Reports any conflict files

### Step 3: Resolve conflicts (if any)

When the cherry-pick produces conflicts, **preserve upstream's surrounding shape**, not the fork's. The goal is the smallest readable diff against upstream — a maintainer must see the change make sense in upstream's current code, not in the fork's.

#### When to abort and re-derive

If the cherry-pick produces dozens of conflict blocks across multiple files (typical when upstream and fork have drifted heavily on shared modules), abort and re-derive instead of fighting hunks:

```bash
git cherry-pick --abort
git checkout -b <branch> <upstream_remote>/main
# Re-apply the change against upstream's actual current files.
```

Re-derive is the right call when:

- The original commit is a **mechanical, re-applicable transform** (e.g. `print()` → logging, deprecation rename, lint-rule auto-fixes) — the rules transfer cleanly even if line numbers don't.
- Upstream's version of the file has **additional lines the fork removed** — re-derive lets you cover them with the same heuristic rather than rationalizing missing hunks.
- The cherry-pick conflict count exceeds roughly **20 blocks across >2 files**.

Heuristic: extract the original commit's `before → after` map (e.g. `git show <sha> | grep -E '^[-+].*pattern'`) and use it as the rulebook when re-applying against upstream. The PR body should disclose the re-derive (see [REFERENCE.md § Built-in PR body template](REFERENCE.md#built-in-pr-body-template)).

### Step 4: Pre-flight regression check

For refactor / cleanup PRs, verify lint and test parity against the **pristine upstream baseline**, not against the fork. This catches stray formatter touches, accidental import reordering, and indentation drift from Edit-tool replacements.

If `linter_cmd` and `test_cmd` are configured, run both against a pristine upstream worktree and compare (the change is already committed, so stashing would not remove it):

```bash
# Baseline (pristine upstream), in the worktree:
git worktree add --detach ../upstream-baseline <upstream_remote>/main
# run there: <linter_cmd> <changed-files>   (error count)
# run there: <test_cmd>                     (pass count)
git worktree remove ../upstream-baseline

# After (with your changes): run the same two commands on the PR branch.
```

Both numbers must match (or improve). Quote both in the PR body's "Testing Performed" section.

For Python files, also run `python3 -c "import ast; ast.parse(open(F).read())"` on every edited file — catches indentation breaks that ruff might miss on already-warning-laden upstream code.

### Step 5: Scrub the commit message

Run the scrub helper:

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/scrub-commit.sh" --check
```

If violations are reported, run without `--check` to amend interactively:

```bash
bash "${CLAUDE_SKILL_DIR}/scripts/scrub-commit.sh"
```

The scrub rules:

- **Strip local issue references** — `Closes #74`, `Addresses #19`, etc. point at the fork's tracker, not upstream's.
- **Strip Claude trailers** — `Co-authored-by: Claude ...`, `Generated with [Claude Code]`. Upstream doesn't follow that convention.
- **Soften fork-specific tooling** — if the body cites a tool upstream doesn't run (`bandit B607`, `ty`, `vulture`), describe the underlying problem instead.
- **Keep the conventional-commit prefix** — `fix(security):`, `feat(parser):`, etc.

The amend wraps `git commit --amend` with `PRE_COMMIT_ALLOW_NO_CONFIG=1` because upstream may have no `.pre-commit-config.yaml` and a locally-installed pre-commit hook would otherwise refuse the commit.

### Step 6: Verify diff hygiene

Before pushing, verify with:

```bash
git diff <upstream_remote>/main..HEAD
```

Every hunk should be defensible to a maintainer who has never seen the fork.

- Don't bundle formatter cleanups with the fix. Keep upstream's existing import order even if the fork's linter would reformat. Upstream may have unusual indentation (e.g. 21-space rather than 20-space blocks) — preserve it; Edit-tool replacements that change leading whitespace by even one character will break the parse.
- One commit per PR. If the cherry-pick produced multiple commits, squash before pushing.

### Step 7: Push and open the PR

```bash
git push origin <branch>

gh pr create --repo <upstream_repo> --base main \
  --head <fork-owner>:<branch> \
  --title "<conventional-commit subject>" \
  --body "<body template: REFERENCE.md>"
```

If `pr_body_template_path` is configured, use that template; otherwise use the built-in one in [REFERENCE.md § Built-in PR body template](REFERENCE.md#built-in-pr-body-template).

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Eligibility check | `bash check-eligibility.sh <sha>` (exit 0/1/3) |
| Prepare branch | `bash prepare-branch.sh <topic> <sha>` |
| Scrub check (CI mode) | `bash scrub-commit.sh --check` |
| Diff against upstream | `git diff <upstream_remote>/main..HEAD --stat` |
| Cross-fork PR | `gh pr create --repo <upstream_repo> --head <fork-owner>:<branch>` |
| Patch-id of HEAD | `git show HEAD \| git patch-id --stable` |

## Related Skills

- [git-upstream-pr](../git-upstream-pr/SKILL.md) — simpler cherry-pick path for low-divergence forks
- [git-fork-workflow](../git-fork-workflow/SKILL.md) — fork management and upstream sync
- [git-conflicts](../git-conflicts/SKILL.md) — conflict resolution patterns
