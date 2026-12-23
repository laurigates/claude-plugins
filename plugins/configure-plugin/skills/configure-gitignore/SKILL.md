---
name: configure-gitignore
description: "Manage .gitignore's managed blocks — Claude Code worktrees, scheduled-task lock, local settings, and macOS .DS_Store. Use when onboarding a repo or .gitignore lacks them."
args: "[--check-only] [--fix]"
argument-hint: "[--check-only] [--fix]"
allowed-tools: Glob, Grep, Read, Write, Edit, Bash(git add *), Bash(git status *), Bash(git check-ignore *), Bash(find *), AskUserQuestion, TodoWrite
created: 2026-06-24
modified: 2026-12-16
compatibility: claude-code
reviewed: 2026-06-24
---

# /configure:gitignore

Append two managed blocks to a repo's `.gitignore`: **Claude Code runtime
state**, so the files Claude Code writes during a session — agent worktrees, the
scheduled-task lock, the per-user local settings overlay — never get committed,
and **OS metadata**, so a contributor on macOS without a global ignore cannot
commit Finder's `.DS_Store`. The blocks are added non-destructively: every other
line in the repo's `.gitignore` is left untouched.

## When to Use This Skill

| Use this skill when... | Use another approach when... |
|------------------------|------------------------------|
| Onboarding a repo to Claude Code (also reachable via `/configure:repo`) | Ignoring a project-specific build artifact — edit `.gitignore` directly |
| A repo's `.gitignore` is missing the Claude Code runtime-state entries | Configuring `.gitattributes` — use `/configure:gitattributes` |
| `.claude/worktrees/`, `settings.local.json` or `.DS_Store` keeps showing as untracked | Configuring Claude Code settings — use `/configure:repo` |

## The managed blocks

```
# Claude Code runtime state (managed by /configure:gitignore)
.claude/worktrees/
/worktrees/
.claude/scheduled_tasks.lock
.claude/settings.local.json

# OS metadata (managed by /configure:gitignore)
.DS_Store
```

| Entry | Why it's ignored |
|-------|------------------|
| `.claude/worktrees/` | Agent worktree checkouts created by `Agent(isolation: "worktree")` and Wave dispatch |
| `/worktrees/` | Repo-root variant some workflows use for the same agent worktrees |
| `.claude/scheduled_tasks.lock` | Scheduled-task lock — pure runtime state |
| `.claude/settings.local.json` | Per-user local settings overlay — personal, not shared |
| `.DS_Store` | macOS Finder metadata, written into any folder Finder opens. A global excludes file covers it on one machine; the repo entry covers every contributor |

The blocks are **additive only** — they never remove or reorder existing lines,
and a project that wants more ignored (e.g. OpenCode export artifacts) keeps
those entries alongside them.

## Context

- Existing gitignore: !`find . -maxdepth 1 -name .gitignore -type f`
- Claude dir present: !`find . -maxdepth 2 -type d -name .claude`

## Parameters

| Parameter | Description |
|-----------|-------------|
| `--check-only` | Report which managed entries are missing without writing any file |
| `--fix` | Append the missing entries without prompting |

Default (no flag): report the missing entries, append them, and `git add` the file (staged, not committed).

## Execution

Execute this `.gitignore` configuration workflow:

### Step 1: Read existing state

Parse `$ARGUMENTS` for `--check-only` / `--fix`. If a `.gitignore` exists (from
Context), Read it and record which managed entries are already present —
counting an entry as covered when its exact line appears **or** a broader
existing pattern already ignores it (e.g. a bare `.claude/` covers
`.claude/worktrees/`). Otherwise plan to create `.gitignore`.

### Step 2: Compute the missing entries

From the managed blocks above, build the set of entries not already covered,
per block. If every entry is present, report "already configured" and stop.

### Step 3: Write or report

- `--check-only`: print the missing entries as a diff-style block; write nothing.
- Otherwise: for each block with missing entries, append its header comment
  (only if not already present) followed by its missing entries to the end of
  `.gitignore` (or create the file with the blocks). Preserve all existing
  content verbatim. Then `git add .gitignore`.

### Step 4: Verify

Confirm the blocks took effect: `git check-ignore -v .claude/worktrees/probe .DS_Store`
should report a match for each against a `.gitignore` line. (The probe paths need
not exist — `git check-ignore` matches patterns, not files.) A match from the
global excludes file (`core.excludesFile`) instead means the repo entry is
still missing for other contributors.

### Step 5: Report

Print a summary: entries added vs already-present, the file path, and the
`git diff --cached` hint. If `--check-only`, prefix with "DRY RUN — no files modified".

## Important Notes

- **Additive only.** Never remove, reorder, or rewrite existing `.gitignore`
  lines — append the managed blocks at the end. This makes the skill safe to
  re-run (idempotent) and safe alongside project-specific ignores.
- **Respect broader existing patterns.** If the repo already ignores a parent
  (`.claude/`), don't add the narrower child — it's redundant.
- **`.claude/worktrees/` is the load-bearing entry.** Agent worktrees are full
  repo clones; committing one is a large accidental diff. This is the entry the
  cross-repo rollout exists to guarantee.
- Never auto-commit; stage and let the user review with `git diff --cached`.

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Propose + append the managed blocks | `/configure:gitignore` |
| Dry-run, no file changes | `/configure:gitignore --check-only` |
| Append headless (no prompt) | `/configure:gitignore --fix` |
| Confirm the entries took effect | `git check-ignore -v .claude/worktrees/probe .DS_Store` |
| Review staged change | `git diff --cached` |

## See Also

- `/configure:repo` — full repo onboarding (offers this skill)
- `/configure:gitattributes` — the sibling skill for `.gitattributes`
- `.claude/rules/agent-coworker-detection.md` (claude-plugins) — why `.claude/worktrees/` matters in shared checkouts
