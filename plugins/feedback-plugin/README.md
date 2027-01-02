# feedback-plugin

Session feedback analysis — capture per-session skill bugs as GitHub issues, and learn recurring friction across a week of sessions via the `friction-learner` agent.

## Installation

```bash
/plugin install feedback-plugin@laurigates-claude-plugins
```

## Skills

| Skill | Description |
|-------|-------------|
| `/feedback:session` | Analyze session for skill feedback and create GitHub issues |

Every draft is scanned for private detail before it is filed: secrets, home
paths, session ids, email addresses, hosts, and the name of the repository the
session ran in. A flagged draft is never filed unseen. The skill asks, or with
`--confirmed` it holds the draft and returns it as a `DEFERRED:` line. To add
your own terms, list them under `private_terms:` in the frontmatter of
`~/.claude/session-plugin.local.md`. `scripts/check-issue-draft.sh` is a copy of
session-plugin's; edit it there.

## Agents

| Agent | Description |
|-------|-------------|
| `friction-learner` | The **slow loop**: read open `session-feedback` issues as pre-registered signal and `positive-feedback` issues (any state, last 6 months) as stability markers, closing each newly read one once its weekly PR cites it, parse last week of transcripts, cluster interruptions/hook-blocks/rejections, corroborate/escalate clusters against the fast-loop issues, propose rule/skill/hook fixes, reproduce-and-verify each fix where safe, open one PR per target repo cross-linking the fast-loop issues |

## Hooks

| Hook | Event | Default |
|------|-------|---------|
| `check-open-pr.sh` | `PreToolUse: Bash` | Enabled |
| `skill-usage-log.sh` | `PreToolUse: Skill\|SlashCommand` + `UserPromptSubmit` | **Opt-in** |

### Open-PR force-push guard

Fires only on an **unconditional** force push — `--force`, a short bundle
containing `f` (`-f`, `-fu`), or a leading `+` on a refspec — to a branch that
has an open PR. Everything else passes silently:

| Command shape | Outcome |
|---|---|
| `git push origin feature/x` (fast-forward) | silent — adding commits is what a PR is for |
| `git push --force-with-lease …` / `--force-if-includes …` | silent — the lease *is* the check |
| `git push --force …`, no open PR on the target branch | silent |
| `git push --force …`, open PR, `[force-push-ok]` in the last commit message | silent |
| `git push --force …`, open PR | **`deny`** → the model is told to re-run with `--force-with-lease` |

Two deliberate choices:

**`deny`, not `ask`.** `permissionDecision: "ask"` renders a confirmation prompt
for the *human*; the model never sees `permissionDecisionReason`, and a "No"
reaches the agent as a bare permission denial that ends its turn — in a workflow
subagent that means a stalled run needing a manual nudge. `deny` returns the
reason to the model as tool feedback, so it reads the remedy and retries itself.
The remedy here is one flag, so the decision belongs to the agent.

**`--force-with-lease` is exempt.** The lease performs exactly the check the old
version asked a human to perform: git refuses the push if the remote ref moved
since the last fetch, so it cannot silently discard a reviewer suggestion, a CI
auto-fix, or a coworker agent's commit. Gating it added a prompt and no safety.

The `[force-push-ok]` escape hatch is keyed on the commit message rather than
the command, so the model cannot self-serve it
(`.claude/rules/handling-blocked-hooks.md`).

Regression suite: `plugins/feedback-plugin/hooks/test-check-open-pr.sh`.

### Skill-usage log (opt-in)

```bash
export CLAUDE_HOOKS_ENABLE_SKILL_USAGE_LOG=1
```

Appends one JSONL record per skill invocation to `~/.claude/skill-usage.jsonl`,
so usage history outlives transcript retention. Opt-in because every turn pays a
`UserPromptSubmit` fire and the log is only useful to someone who intends to
analyse it later; custom path via `CLAUDE_SKILL_USAGE_LOG`.

It fires on **two** events, because skills arrive by two different paths:

| Event | Path | Record `src` |
|-------|------|--------------|
| `PreToolUse` (`Skill`, `SlashCommand`) | The model invokes a skill | `tool` |
| `UserPromptSubmit` | The user types `/plugin:skill` | `slash` |

A user-typed slash command never reaches a tool — the client expands it into the
prompt itself — so a `PreToolUse` hook alone misses every one of them. In a
1,134-session transcript sweep, 11 of the 57 used skills appeared *only* by that
path.

Each record carries `ts`, `src`, `skill`, `plugin`, `args` (+ untruncated
`args_len`), `session`, `cwd`, `repo`, `branch`, `permission_mode`, `effort`.
The hook never writes to stdout — a `UserPromptSubmit` hook's stdout is injected
into the model's context — and rotates at 16 MB.

### Skill usage report

From a clone of this repository:

```bash
python3 plugins/feedback-plugin/scripts/skill_usage_report.py --since 30d --include-transcripts
```

Merges the durable log with the (expiring) transcripts and buckets the installed
catalog into `active` / `dormant` / `never`, emitting the `KEY=VALUE` diagnostic
convention plus `--json` for an agent. `friction-learner` Step 1b reads it to
decide **which** skills are worth analysing — see the caveats there; `never` is a
floor bounded by `COVERAGE_SINCE`, not a verdict.

### Friction learner

Spawn via the Agent tool or wire to a weekly cron:

```
Agent({
  subagent_type: "friction-learner",
  prompt: "Analyze the last 7 days of sessions. Target repo: laurigates/claude-plugins. Open a PR with proposed rule edits.",
})
```

Dry-run the pipeline manually, from a clone of this repository:

```bash
python3 plugins/feedback-plugin/scripts/friction_parse.py --since 7d --out /tmp/frictions.jsonl
python3 plugins/feedback-plugin/scripts/friction_cluster.py --in /tmp/frictions.jsonl --min-count 3 \
  --render-pr-body /tmp/pr-body.md --out /tmp/clusters.json
python3 plugins/feedback-plugin/scripts/friction_open_prs.py \
  --clusters /tmp/clusters.json --pr-body /tmp/pr-body.md \
  --target-repo laurigates/claude-plugins --dry-run
```

`friction_parse.py` cuts secrets from the evidence with [gitleaks](https://github.com/gitleaks/gitleaks) when it is on `PATH`, plus known key prefixes and any run over 40 characters. Without gitleaks it cuts every run of 32 or more characters except a git SHA, so long test and script names are shortened too. The last line on stderr names the redactor used.

Signatures currently recognized: `plan:entered-plan-mode`, `push:branch-has-open-pr`, `hook:pr-metadata`, `hook:branch-protection`, `hook:conventional-commit`, `hook:merge-method`, `hook:gitleaks`, `hook:pre-commit`, `hook:external-pr-merge-guard`, `hook:secret-protection`, `hook:worktree-location-guard`, `hook:pr-issue-linking`, `hook:terraform-apply`, `hook:terraform-state-lock`, `hook:kube-context` (these six also key on their message text, since the `[command hook N]` wrapper drops the script name, #3532), `error:<tool>:<class>`, `reject:<tool>`, `interrupt:user`.

Stop-hook output arrives as an `isMeta` user record (`Stop hook feedback:`), not a tool result, so it is parsed separately as `kind: stop_hook_feedback` and keyed on the emitting hook: `stop:git-stash-reminder:<auto-checkpoint|mixed|other>`, `stop:task-completeness`, `stop:no-calendar-estimates`, `stop:session-end-nudge`, `stop:subagent-output-check`, or `stop:unclassified`. Any other `<Event> hook feedback|error:` record surfaces as `hook-feedback:<event>` / `hook-error:<event>`. These clusters are reported for prevalence only; the fix for a noisy Stop hook lives in the hook. `friction_parse.py --list-prefixes` lists every hook-output prefix in the window and whether a dedicated branch handles it.

An auto-mode classifier denial is parsed as `kind: classifier_denial` and keyed on its reason through a fixed needle table (`CLASSIFIER_REASON_NEEDLES`): `classifier:undermining-oversight`, `classifier:destructive-or-unwanted`, `classifier:unauthorized-access`, or `classifier:other` when no needle matches (#3365). A fixed table keeps the signatures comparable week to week while the server-side reason taxonomy is undocumented; the `classifier:other` share of classifier events says when a needle is missing.

Hook blocks whose harness wrapper names the plugin cache path carry the `plugin` and `version` that ran. `friction_cluster.py` reports them as `build_share` in `clusters.json` and as a standing `## Build share` table in the PR body: per plugin, the share of build-stamped hook blocks per version, with the current release (the user-scope version in `--installed-plugins`, or `--current-version PLUGIN=VERSION`) marked. A fix looks ineffective when most blocks still run on a build that predates it (#3220).

Before opening a PR, the agent reproduces each actionable failure and runs the
proposed fix's prescribed substitution where it is safe and read-only (hook
blocks are safe by construction — the blocked command never executes). Clusters
that no longer reproduce are downgraded to watch items, and each PR body
carries a `## Verification` table with one verdict per cluster
(`REPRODUCED_FIX_VERIFIED` / `REPRODUCED_FIX_UNVERIFIED` / `NOT_REPRODUCED` /
`NOT_REPRODUCIBLE`).

**Two-speed feedback (fast ↔ slow).** `friction-learner` is the *slow loop*; the
*fast loop* is the `/feedback:session` skill, which files per-session,
human-authored issues under the shared `session-feedback` / `positive-feedback`
labels. At the start of its weekly run the agent reads the open `session-feedback`
issues as **pre-registered signal**, corroborates or escalates them against its
quantitative transcript clusters (a human-noticed pain confirmed by the data is
the highest-confidence deliverable; a reported pain below the count threshold is
escalated as a watch item), and cross-links the issue numbers in the PR body's
`## Fast-loop signal` section. It also reads `positive-feedback` issues, in a
separate query because positive findings carry that label alone, as
**stability markers**: a proposal that changes a skill or hook one of them
praises must name the issue (`Preserves #<n>`) and say why the praised behaviour
survives, or it is downgraded to a watch item.

A `positive-feedback` issue's lifecycle:

| Stage | What happens |
|---|---|
| Filed | `/feedback:session` opens it with the `positive-feedback` label |
| Cited | The next weekly run lists it in its PR's `## Fast-loop signal` section |
| Closed | After opening that PR, the run closes the issue with a comment naming the PR. Closed means processed. No PR (quiet window, dry run) means no close |
| Stability marker | Each run reads positive issues in **any** state created in the last 6 months, so a closed issue still guards the behaviour it praises |

`scripts/check-friction-learner-fast-loop.sh` fails if Step 0 stops fetching
either label, if the positive fetch stops covering closed issues and a date
window, or if Step 6 stops closing cited issues. See
`docs/archive/session-plugin-workflow.md` for the full architecture.

## Usage

```bash
# Analyze full session
/feedback:session

# Dry run - see findings without creating issues
/feedback:session --dry-run

# Only bugs
/feedback:session --bugs-only

# Only for a specific plugin
/feedback:session git-plugin

# Only positive feedback
/feedback:session --positive-only

# File feedback against the plugin source repo (not the cwd repo)
/feedback:session --target-repo laurigates/claude-plugins

# Short form
/feedback:session -R laurigates/claude-plugins
```

## Labels

The plugin creates and uses these GitHub labels:

| Label | Color | Purpose |
|-------|-------|---------|
| `session-feedback` | Purple | Bugs and enhancements from session analysis |
| `positive-feedback` | Green | Skills that worked well (stability markers) |

> **IaC-managed labels**: If your repository manages labels declaratively (Terraform, Pulumi, etc.), the skill detects this and offers to proceed without `session-feedback`/`positive-feedback` labels, or to target a different repo. Add the two labels to your IaC definition to restore full labeling. See the [Known Limitations](#known-limitations) section for details.

## Issue Format

Issues are created with conventional title format:

```
feedback(<plugin-name>): <description>
```

This integrates with the project's conventional commit workflow.

## Workflow

1. Use skills during a session
2. At end of session, run `/feedback:session`
3. Review categorized findings
4. Select which to file as issues
5. Issues are created with appropriate labels and body. Missing `session-feedback` / `positive-feedback` labels are created at this point, so `--dry-run` and a run whose findings all match open issues create none
6. Use `session-plugin:session-distill` to actually update the skills based on filed issues

## Known Limitations

### IaC-managed labels

Some repositories manage GitHub labels declaratively using Terraform, Pulumi, CDK, or similar tools. Creating labels out-of-band with `gh label create` in these repos causes two problems:

1. **Drift**: The IaC tool destroys the manually-created label on the next apply.
2. **Policy**: Many org-level IaC setups explicitly forbid direct label creation.

The skill detects IaC label management by:
- Scanning existing label descriptions for keywords like `terraform`, `pulumi`, `managed by`, `iac`
- Looking for `labels.tf` or `labels.yaml` files in the working tree

When detected, the skill offers three options:
1. **Proceed without `session-feedback` labels** — issues are created with only `bug`/`enhancement` labels
2. **Use a different target repo** — file the issue against a repo where labels can be created freely
3. **Abort**

### Default target repo

By default, issues are filed against the repository in the current working directory. When giving feedback about a plugin skill itself (rather than the application code in the session), use `--target-repo <owner/repo>` to point at the plugin source repo (e.g. `laurigates/claude-plugins`).
