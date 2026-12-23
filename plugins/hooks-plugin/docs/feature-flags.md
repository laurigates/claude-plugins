# Feature Flags Catalog

A single index of the **environment variables that toggle or tune plugin
behavior** across this marketplace. Without it, the flags are discoverable only
by grepping the hook sources — exactly the drift
`documentation-plugin:docs-single-source` warns against.

Each row points at its **source file**, which is the authoritative definition
(default value + logic). This catalog is a signpost, not a second copy of the
logic — when a flag's behavior is in question, read the source.

Three shapes:

- **Opt-in** — the feature is **off** until you set the flag. New experimental /
  teaching behaviors default off so they don't surprise.
- **Opt-out** — the feature is **on** until you set the flag. Guardrails default
  on, with the flag as an escape hatch.
- **Tunable** — a value (path, timeout, threshold), not a boolean on/off.

> Scope: only plugin-defined flags are cataloged. Claude Code **harness** flags
> (`CLAUDE_CODE_*`, `ENABLE_TOOL_SEARCH`, `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS`,
> …) are documented by Claude Code, not here.

## Opt-in (OFF by default → `export <FLAG>=1` to enable)

| Flag | Enables | Plugin · source |
|---|---|---|
| `CLAUDE_HOOKS_ENABLE_AUTO_CHECKPOINT` | Auto-stash checkpoint before destructive git/`rm -rf` ops, and the stash reminder's report of those `auto-checkpoint before …` entries. Opt-in since #2652, when the former `CLAUDE_HOOKS_DISABLE_AUTO_CHECKPOINT` opt-out was retired | hooks · `hooks/auto-checkpoint.sh` |
| `CLAUDE_HOOKS_ENABLE_BASH_ANTIPATTERNS_TEACH` | PostToolUse "teach" hook — augments tool output with a non-blocking nudge instead of blocking (carries the `find→Glob` and other soft nudges) | hooks · `hooks/bash-antipatterns-teach.sh` |
| `CLAUDE_HOOKS_ENABLE_CALENDAR_ESTIMATES` | Stop hook nudging the agent to restate estimates in tokens / effort tiers instead of calendar time | hooks · `hooks/no-calendar-estimates.sh` |
| `CLAUDE_HOOKS_ENABLE_EVENT_LOGGER` | Dev/debug hook logging every hook event to a file | hooks · `hooks/event-logger.sh` |
| `CLAUDE_HOOKS_ENABLE_PERMISSION_AUTO_APPROVE` | Auto-approve of read-only git, test, lint and gh read commands at PermissionRequest; the same hook's auto-deny is on without it | hooks · `hooks/permission-auto-approve.sh` |
| `CLAUDE_HOOKS_ENABLE_PROSE_CHECK` | PostToolUse nudge running the house prose rubric over a `.md` file just written, and over a `gh pr create` / `gh issue create` `--body-file`. Augments tool output with the candidate sentences it found; never blocks. Needs the sibling `prose-plugin` for `skills/prose-check/scripts/prose-check.sh` | hooks · `hooks/prose-house-style-nudge.sh` |
| `CLAUDE_HOOKS_ENABLE_SKILL_USAGE_LOG` | Appends one JSONL record per skill invocation to `~/.claude/skill-usage.jsonl` (`PreToolUse: Skill\|SlashCommand` + `UserPromptSubmit`), so usage outlives transcript retention. Read by `plugins/feedback-plugin/scripts/skill_usage_report.py` | feedback · `hooks/skill-usage-log.sh` |
| `CLAUDE_HOOKS_BASH_ANTIPATTERNS_NO_ASTGREP` | Forces the bash-antipatterns read/write detectors' no-op (ast-grep-absent) path even when ast-grep is installed — the structural cat/head/tail-read, echo/printf/cat-write, sed -i, and task-output detectors are skipped; safety/regex blocks still fire. Used by the regression suite to exercise fail-open (#2008) | hooks · `hooks/bash-antipatterns.sh` |
| `CLAUDE_HOOKS_TERRAFORM_APPLY_NO_ASTGREP` | Forces the terraform apply gate's no-op (ast-grep-absent) path even when ast-grep is installed, so the hook exits 0 on every command. Its regression suite sets it to pin the fail-open half, and asserts the same command blocks without it — the pair is what keeps the suite from passing over a hook that no-ops (#2506) | terraform · `hooks/validate-terraform-apply.sh` |
| `CLAUDE_HOOKS_TERRAFORM_LOCK_PIPE_NO_ASTGREP` | Forces the terraform state-lock pipe guard's no-op (ast-grep-absent) path even when ast-grep is installed, so the hook exits 0 on every command. Its regression suite sets it to pin the fail-open half and asserts that `tofu plan \| head` blocks without it (#3849) | terraform · `hooks/terraform-lock-pipe-guard.sh` |
| `CLAUDE_HOOKS_PARSED_TRIGGER_NO_ASTGREP` | Forces the git-plugin PreToolUse hooks (PR-issue links, PR metadata on push, branch sync) onto their no-parser path even when ast-grep is installed, so the original raw-text regex decides the `gh pr create` / `git push` / `git commit` trigger instead of parsed command nodes. Used by their regression suites to pin the fallback (#2737) | git · `hooks/lib/parsed-commands.sh` |
| `CLAUDE_HOOKS_SECRET_PROTECTION_NO_ASTGREP` | Forces secret-protection's no-parser floor even when ast-grep is installed: no mention in commit/PR text is exempted, and every Bash regex block stands as before #2737. Used by its regression suite to pin the floor (#2737) | hooks · `hooks/secret-protection.sh` |

**Non-env opt-in:** the taskwarrior **native hooks** (`on-modify`, `on-exit`
ghsync queue) are installed by running `/taskwarrior:install-native-hooks` — an
explicit action, not an env flag. Their own opt-out knobs are listed below.

## Opt-out (ON by default → `export <FLAG>=1` to disable)

### hooks-plugin

| Flag | Disables | Source |
|---|---|---|
| `CLAUDE_HOOKS_DISABLE_SECRET_PROTECTION` | Blocking access to secret files / env-var exposure | `hooks/secret-protection.sh` |
| `CLAUDE_HOOKS_DISABLE_BRANCH_PROTECTION` | Blocking writes on `main`/`master` (**human-operator only** — inline prefixes are ignored so agents can't self-serve) | `hooks/branch-protection.sh` |
| `CLAUDE_HOOKS_DISABLE_REPO_DELETION_SAFETY` | Blocking `rm -rf` of a git repo with no remote / an unpushed remote (**human-operator only** — inline prefixes are ignored so agents can't self-serve) | `hooks/repo-deletion-safety.sh` |
| `CLAUDE_HOOKS_DISABLE_WORKFLOW_SCALE_GUARD` | The `ask` before a Workflow run whose counted agents exceed the limit or whose agent count the script does not bound (**human-operator only** — a hook runs as its own process, so no inline prefix reaches it) | `hooks/workflow-scale-guard.sh` |
| `CLAUDE_HOOKS_DISABLE_BRANCH_BASE_GUARD` | The `ask` nudge before cutting a branch from a local default branch that is ahead of its remote (**human-operator only**; the documented answer for a repo that legitimately develops on its default branch) | `hooks/branch-base-guard.sh` |
| `CLAUDE_HOOKS_DISABLE_WORKTREE_LOCATION_GUARD` | The deny on a `git worktree add` path outside the target repo's `.claude/worktrees/` (**human-operator only**) | `hooks/worktree-location-guard.sh` |
| `CLAUDE_HOOKS_DISABLE_BARE_DECLARATION_GUARD` | Blocking an Edit or Write that adds, to a shell file or the shell lines of a Makefile, justfile or workflow YAML, a `local`/`typeset`/`declare`/`export` whose arguments are all expansions, and the matching note on a Bash command (**human-operator only** — a hook runs as its own process, so no inline prefix reaches it; the per-line `# allow-bare-decl` comment is the agent-side escape) | `hooks/bare-declaration-guard.sh` |
| `CLAUDE_HOOKS_DISABLE_EXTERNAL_PR_MERGE` | Blocking merges of PRs authored by someone other than you or a bot (**human-operator only** — inline prefixes are ignored so agents can't self-serve) | `hooks/external-pr-merge-guard.sh` |
| `CLAUDE_HOOKS_DISABLE_PERMISSION_AUTO` | The whole PermissionRequest hook: auto-deny of dangerous ops, and auto-approve where opted in | `hooks/permission-auto-approve.sh` |
| `CLAUDE_HOOKS_DISABLE_PERMISSION_REQUEST` | The permission-request hook | `skills/hooks-permission-request-hook/` |
| `CLAUDE_HOOKS_DISABLE_TASK_COMPLETENESS` | Stop-hook heuristics for incomplete work (TODO/conflict markers/debug artifacts) | `hooks/task-completeness.sh` |
| `CLAUDE_HOOKS_DISABLE_TEST_VERIFICATION` | TaskCompleted hook that runs the project's fast test recipe | `hooks/test-verification.sh` |
| `CLAUDE_HOOKS_DISABLE_GIT_STASH_REMINDER` | Stop-hook reminder about stashes created during the session (#2686) | `hooks/git-stash-reminder.sh` |
| `CLAUDE_HOOKS_DISABLE_SUBAGENT_COUNT` | Counting subagents at SubagentStart and the Stop `systemMessage` when the session's count crosses the limit or a doubling of it | `hooks/subagent-count-tripwire.sh` |
| `CLAUDE_HOOKS_DISABLE_CONTEXT_THRESHOLD` | The PostToolUse `additionalContext` telling the agent its prompt has passed a size threshold (80K/95K on Claude Haiku 5.5 by default) | `hooks/context-threshold-nudge.sh` |
| `CLAUDE_HOOKS_DISABLE_DRIFT_NUDGE` | The consolidated drift-aggregator SessionStart nudge | `hooks/drift-aggregator.sh` |
| `CLAUDE_HOOKS_DISABLE_README_CURRENCY` | Advisory nudge to update a changed plugin's README.md | `scripts/check-plugin-readme-currency.sh` |

### git-plugin

| Flag | Disables | Source |
|---|---|---|
| `CLAUDE_HOOKS_DISABLE_BRANCH_SYNC` | PreToolUse nudge when a PR branch is behind / merged before commit/push | `plugins/git-plugin/hooks/check-branch-sync-on-push.sh` |
| `CLAUDE_HOOKS_DISABLE_WORKTREES_IGNORE_NUDGE` | The `worktrees_not_ignored` SessionStart drift signal alone (main checkout's `.claude/worktrees/` not git-ignored; `CLAUDE_HOOKS_DISABLE_DRIFT_NUDGE` also silences it, via the aggregator) | `plugins/git-plugin/hooks/git-drift-probe.sh` |

### session-plugin

| Flag | Disables | Source |
|---|---|---|
| `CLAUDE_HOOKS_DISABLE_SESSION_LEDGER` | The Stop/SessionEnd ledger of sessions closed without an end-of-session skill (and so the spinup nudge's report of them) | `plugins/session-plugin/hooks/session-ledger.sh` |

### taskwarrior-plugin

| Flag | Disables | Source |
|---|---|---|
| `CLAUDE_TASKWARRIOR_DRIFT_NO_RECONCILE` | The reconcile dry-run portion of the drift probe | `hooks/taskwarrior-drift-probe.sh` |
| `CLAUDE_TASKWARRIOR_DRIFT_NO_STALE_CLAIMS` | The stale-`+ACTIVE`-claim portion of the drift probe | `hooks/taskwarrior-drift-probe.sh` |
| `CLAUDE_TASKWARRIOR_NO_GHSYNC_QUEUE` | Draining the on-exit ghsync queue in the probe | `hooks/taskwarrior-drift-probe.sh` |
| `CLAUDE_TASKWARRIOR_NO_SCHEDULED_RECONCILE` | The scheduled (LaunchAgent) reconcile run | `scripts/scheduled-reconcile.sh` |
| `CLAUDE_TASKWARRIOR_RECONCILE_NO_DESKTOP` | Desktop notification from scheduled reconcile | `scripts/scheduled-reconcile.sh` |
| `CLAUDE_TASKWARRIOR_RECONCILE_NO_TELEGRAM` | Telegram notification from scheduled reconcile | `scripts/scheduled-reconcile.sh` |
| `CLAUDE_TASKWARRIOR_NO_MARKER_UPKEEP` | Session-marker upkeep in the native `on-exit` hook | `skills/install-native-hooks/templates/on-exit-taskwarrior-plugin` |
| `CLAUDE_TASKWARRIOR_NO_CLAIM_EXPIRY` | Claim-expiry handling in the native `on-modify` hook | `skills/install-native-hooks/templates/on-modify-taskwarrior-plugin` |

### health-plugin

| Flag | Disables | Source |
|---|---|---|
| `CLAUDE_HOOKS_DISABLE_CONFIG_DRIFT` | The rules/skills config-drift SessionStart probe alone (`CLAUDE_HOOKS_DISABLE_DRIFT_NUDGE` also silences it, via the aggregator) | `plugins/health-plugin/hooks/config-drift-probe.sh` |

### documentation-plugin

| Flag | Disables | Source |
|---|---|---|
| `CLAUDE_HOOKS_DISABLE_PUBLIC_LEAK_GATE` | The PreToolUse ask before a commit, `gh pr`/`gh issue` write or GitHub MCP write to a public repo whose text matches an internal-identifier pattern | `plugins/documentation-plugin/hooks/public-repo-leak-gate.sh` |

## Tunables (a value, not on/off)

| Flag | Default | Controls | Source |
|---|---|---|---|
| `CLAUDE_HOOKS_EVENT_LOG` | `~/.claude/hook-events.log` | Event-logger output path | `hooks/event-logger.sh` |
| `CLAUDE_HOOKS_EVENT_LOGGER_VERBOSE` | off | Log full JSON input (vs one-line summary) | `hooks/event-logger.sh` |
| `CLAUDE_SKILL_USAGE_LOG` | `~/.claude/skill-usage.jsonl` | Skill-usage log path (rotates to `<path>.1` at 16 MB) | `plugins/feedback-plugin/hooks/skill-usage-log.sh` |
| `CLAUDE_HOOKS_TEST_TIMEOUT` | `45` (s) | Test-verification timeout | `hooks/test-verification.sh` |
| `CLAUDE_HOOKS_BRANCH_SYNC_TTL` | `300` (s) | Per-session+branch sync-check cache TTL | `plugins/git-plugin/hooks/check-branch-sync-on-push.sh` |
| `CLAUDE_HOOKS_BRANCH_BASE_TTL` | `300` (s) | Per-session+repo+default branch-base nudge dedup window | `hooks/branch-base-guard.sh` |
| `CLAUDE_HOOKS_BRANCH_BASE_FETCH` | `0` | `1` runs `git fetch --quiet origin <default>` on a cache miss for a fresher ahead-count | `hooks/branch-base-guard.sh` |
| `CLAUDE_HOOKS_REPO_DELETION_TMP_EXEMPT` | `1` | `0` also guards repos under `/tmp`, `/private/tmp`, `/var/folders`, `$TMPDIR` | `hooks/repo-deletion-safety.sh` |
| `CLAUDE_HOOKS_REPO_DELETION_WARN_DIRTY` | `0` | `1` enables the tier-2 `ask` on a remote-backed repo carrying uncommitted/unpushed/stashed work | `hooks/repo-deletion-safety.sh` |
| `CLAUDE_HOOKS_WORKFLOW_MAX_AGENTS` | `10` | Read by two hooks, differently; the default matches the `medium` `workflowSizeGuideline`. **Guard:** asks when a Workflow script's counted agents exceed it, so a total equal to it is silent; `0` asks on any counted agent; a value that is not all digits means `10`. **Tripwire:** the first threshold, reported at the `Stop` after the session's distinct subagents reach it (a count equal to it reports), then at each doubling; `0`, or a value that is not all digits, means `10` | `hooks/workflow-scale-guard.sh`, `hooks/subagent-count-tripwire.sh` |
| `CLAUDE_HOOKS_WORKFLOW_PARSE_TIMEOUT` | `2` (s) | Seconds per acorn parser attempt in the Workflow estimator (two attempts before `ANALYSIS_ERROR`); a value that is not a positive finite number means `2`. `scripts/check-workflow-js-model.sh` runs the estimator with `30` unless the variable is already set, since a CI guard has no interactive latency budget (#3005, #2975) | `hooks/workflow-scale-estimate.py`, `scripts/check-workflow-js-model.sh` |
| `CLAUDE_HOOKS_WORKFLOW_ASSUMED_WIDTH` | `8` | Items each runtime-length fan-out is costed at by the no-`node` fallback estimator; with `node` such a fan-out is unbounded and the guard asks | `hooks/workflow-scale-guard.sh` |
| `CLAUDE_HOOKS_SUBAGENT_COUNT_DIR` | `$TMPDIR/claude-subagent-count-<uid>` | Per-session subagent-count state directory (the test suite points it at a scratch dir). Ignored unless owned by the current user and not a symlink; stale-file cleanup runs only in a directory the hook created | `hooks/subagent-count-tripwire.sh` |
| `CLAUDE_HOOKS_CONTEXT_THRESHOLDS` | unset (`80000,95000` on Claude Haiku 5.5 only) | Comma-separated prompt-token thresholds; with at least one all-digit entry they apply to every model. Other entries are dropped | `hooks/context-threshold-nudge.sh` |
| `CLAUDE_HOOKS_CONTEXT_THRESHOLD_DIR` | `$TMPDIR/claude-context-threshold-<uid>` | Per-session (and per-subagent) reported-threshold state (the test suite points it at a scratch dir). Ignored unless owned by the current user and not a symlink | `hooks/context-threshold-nudge.sh` |
| `SESSION_LEDGER_MIN_TURNS` | `3` | Genuine user turns before a session gets a ledger entry | `plugins/session-plugin/hooks/session-ledger.sh` |
| `SESSION_LEDGER_DIR` | `${XDG_STATE_HOME:-~/.local/state}/claude-session-plugin/unfinished` | Ledger directory, read by `scripts/unfinished-sessions.sh` too | `plugins/session-plugin/hooks/session-ledger.sh` |
| `CLAUDE_REPO_BACKUP_DIR` | `$HOME/Backups` | Where an existing `<basename>-*.tar.*` clears the repo-deletion block; also the dir named in the block message | `hooks/repo-deletion-safety.sh` |
| `CLAUDE_TASKWARRIOR_DRIFT_STALE_TTL` | `14400` (s) | Age before a `+ACTIVE` claim counts as stale | `hooks/taskwarrior-drift-probe.sh` |
| `CLAUDE_TASKWARRIOR_DRIFT_STALE_LIMIT` | `50` | Max stale claims reported | `hooks/taskwarrior-drift-probe.sh` |
| `CLAUDE_TASKWARRIOR_DRIFT_CACHE_DIR` | `$TMPDIR/claude-taskwarrior-drift` | Drift-probe cache location | `scripts/drain-ghsync-queue.sh` |
| `CLAUDE_TASKWARRIOR_GHSYNC_QUEUE` | (unset) | ghsync queue file path | `scripts/drain-ghsync-queue.sh` |
| `CLAUDE_TASKWARRIOR_CLAIM_TTL_HOURS` | see source | Native-hook claim TTL | `skills/install-native-hooks/templates/on-modify-taskwarrior-plugin` |

## Keeping this current

This table is a hand-maintained index, so it could drift from the sources — but
the drift is **enforced deterministically**, not left to memory. A pre-commit
guard fails the commit when any flag read in a plugin source is missing a row
here:

```
scripts/check-feature-flags-catalog.sh --strict
```

It runs automatically (pre-commit id `check-feature-flags-catalog`) whenever a
plugin `*.sh`, a native-hook template, or this file changes. So adding a flag to
a hook without documenting it here is a red commit, not a silent gap. To re-derive
the raw flag set by hand:

```
rg -oN --no-filename 'CLAUDE_HOOKS_[A-Z_]+|CLAUDE_TASKWARRIOR_[A-Z_]+' -g '*.sh' -g '**/templates/*' -g '!**/tests/**' plugins/*/ | sort -u
```

## Related

- `plugins/hooks-plugin/README.md` — per-hook behavior tables (the deep detail each row here points at)
- `plugins/hooks-plugin/docs/teach-mode-experiment.md` — rationale for the opt-in teach hook
- `.claude/rules/bash-tool-replacements.md` — what the teach hook nudges toward
- `.claude/rules/pr-branch-sync.md` — the branch-sync guard family
- `.claude/rules/drift-detection-triggering.md` — the taskwarrior drift-probe design
