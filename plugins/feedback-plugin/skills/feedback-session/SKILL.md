---
name: feedback-session
description: Analyze session for skill feedback and create GitHub issues. Use when a skill gave wrong guidance, a command failed, you found a better pattern, or a skill worked well.
args: "[--dry-run] [--confirmed] [--bugs-only] [--enhancements-only] [--positive-only] [--target-repo <owner/repo>] [plugin-name]"
allowed-tools: Bash(gh issue *), Bash(gh label *), Bash(gh repo view *), Bash(gh repo list *), Bash(mktemp *), Bash(git remote *), Bash(git for-each-ref *), Bash(git merge-base *), Bash(grep -qx *), Bash(bash ${CLAUDE_SKILL_DIR}/../../scripts/check-issue-draft.sh *), Read, Write, Grep, Glob, AskUserQuestion, TodoWrite
model: opus
argument-hint: "--dry-run | --confirmed | --target-repo owner/repo | plugin-name"
created: 2026-02-18
modified: 2027-01-02
compatibility: claude-code
reviewed: 2026-12-23
---

# /feedback:session

Analyze the current session for skill feedback and create GitHub issues to track bugs, enhancements, and positive patterns.

## When to Use This Skill

| Use this skill when... | Use alternative when... |
|------------------------|------------------------|
| A skill gave wrong or outdated guidance | Want to update skills directly -> `session-plugin:session-distill` |
| A command failed due to skill advice | Need static skill quality analysis -> `/health:check --scope=agentic` |
| Discovered a better flag or pattern | Want to capture general learnings -> `session-plugin:session-distill` |
| A skill worked particularly well | Want to track command usage stats -> this plugin's opt-in usage log and `scripts/skill_usage_report.py` (see its README) |
| Feedback is about the plugin itself | Use `--target-repo laurigates/claude-plugins` to file against the plugin source |

## Context

Detection runs at execution time (Steps 1a, 3); why, and known limitations: [references/design-notes.md](references/design-notes.md).

## Parameters

Parse these from `$ARGUMENTS`:

| Parameter | Description |
|-----------|-------------|
| `--dry-run` | Show findings without creating issues |
| `--confirmed` | The caller pre-approved filing the seed findings (set by `session-plugin:session-end`). Skip Step 4 and file what survives Step 3 dedup. If Step 1 would need `AskUserQuestion` to pick the target repo, file nothing and return each finding as a `DEFERRED: <finding>` line. If Step 1b finds IaC-managed labels, set `$SKIP_SESSION_LABELS=true` without asking and say so in Step 6. A draft the Step 5 leak scan flags is held, not filed |
| `--bugs-only` | Only report bugs (wrong/outdated guidance) |
| `--enhancements-only` | Only report enhancement opportunities |
| `--positive-only` | Only report positive feedback |
| `--target-repo <owner/repo>` | File issues against this repo instead of the cwd repo |
| `-R <owner/repo>` | Alias for `--target-repo` |
| `[plugin-name]` | Scope analysis to a specific plugin |
| `<freeform prose>` | Any non-flag, non-plugin-name text is treated as one or more **explicit seed findings** to file (see below) |

After parsing, set `$TARGET_REPO` to the value of `--target-repo`/`-R` if provided. Append `-R $TARGET_REPO` to all `gh` commands below when `$TARGET_REPO` is set.

Whatever prose remains after removing the flags and a leading `[plugin-name]` is
`$SEED_FINDINGS`, the input of Step 2a. Flags and prose coexist. No prose means
the transcript scan (Step 2b).

## Execution

Execute this session feedback workflow:

### Step 1: Resolve target repo and check label policy

**1a. Determine target repo**

Steps A–D implement the decision table in [references/target-repo-resolution.md](references/target-repo-resolution.md); read it before editing this step.

**Step A: Check for explicit `--target-repo` / `-R`.**

If it was passed, `$TARGET_REPO` is set: skip the rest of this sub-step.

**Step B: Run the dominant-source scan (always).**

Walk the conversation transcript and tool-call history collecting every reference of the form `<plugin>:<skill>` (skill invocations, agent IDs, plugin names in skill bodies). Look up the owning `<owner>/<repo>` of each per [references/target-repo-resolution.md](references/target-repo-resolution.md#looking-up-the-repo-that-owns-a-plugin); skip a reference that resolves to none. Tally references per `<owner>/<repo>`.

Compute the share per entry. If the top entry accounts for **more than ~70%** of total references **and** there are at least 3 references in total, treat it as dominant: record `$SUGGESTED_REPO` and `$N`.

**Step C: Attempt cwd remote detection.**

Run `gh repo view --json nameWithOwner -q '.nameWithOwner'`. If it succeeds, record the result as `$CWD_REPO`.

Then check that `origin` holds this checkout's history. Local refs only, no network:

```bash
git for-each-ref --format='%(objectname)' refs/remotes/origin
git merge-base HEAD <every SHA the first command printed>
```

If the first command prints SHAs and `git merge-base` exits non-zero, no origin ref shares history with HEAD: set `$CWD_REPO_UNRELATED=true` and ask before filing, per [references/target-repo-resolution.md](references/target-repo-resolution.md#when-origin-shares-no-history-with-the-checkout). That prompt resolves the target, so skip Step D. No SHAs (origin never fetched) or a zero exit means nothing to flag.

**Step D: Branch on the combination.**

- **No `$CWD_REPO`** — prompt per [references/target-repo-resolution.md](references/target-repo-resolution.md#step-d-branches-when-the-cwd-has-no-git-remote), then continue to Step 1b.

- **`$CWD_REPO` present, no dominant source OR dominant source == `$CWD_REPO`** — use `$CWD_REPO` silently as the implicit target (`gh` defaults to cwd; no `-R` needed). Continue to Step 1b.

- **`$CWD_REPO` present AND dominant source differs from `$CWD_REPO`** — use AskUserQuestion to ask:

  > **Mismatch detected.** The session's tool calls were dominated by **`$SUGGESTED_REPO`** ($N references), but the current directory's git remote points to **`$CWD_REPO`**. Which repo should receive the feedback?

  Options: `$SUGGESTED_REPO`, `$CWD_REPO`, another `owner/repo`, or abort; what each sets is in [references/target-repo-resolution.md](references/target-repo-resolution.md#mismatch-options). Then continue to Step 1b.

**1b. Check whether labels are IaC-managed**

Follow step 1b of [references/labels.md](references/labels.md): detect IaC-managed labels (may set `$SKIP_SESSION_LABELS=true`). This step only reads; labels are created in Step 5a, once at least one finding is approved.

### Step 2: Collect findings (seed prose first, then conversation history)

**2a. Seed findings from freeform prose.** If `$SEED_FINDINGS` is non-empty, each distinct statement in it is an
**explicit finding** the user asked to file. Split it into one finding per concern (the user may pass
several, e.g. "two things. firstly… also…"). Infer each category
from the wording, and ask via AskUserQuestion when it is ambiguous. When
`$SEED_FINDINGS` is present, the scan in 2b is optional context: do not let
inference override what the user stated.

**2b. Scan the conversation history.** When `$SEED_FINDINGS` is empty (a bare
invocation), this scan is the primary source of findings.

Review the entire conversation. Categories (**bug**, **enhancement**, **positive**) and their signals: [references/finding-signals.md](references/finding-signals.md).

For each finding, record:
- **Category**: bug, enhancement, or positive
- **Plugin**: which plugin the skill belongs to
- **Skill**: which specific skill
- **Description**: what happened
- **Evidence**: the specific interaction or error that demonstrates it

Keep only the categories and the plugin that `$ARGUMENTS` asks for.

### Step 3: Deduplicate against open issues

For each finding, search for existing issues in `$TARGET_REPO`:

```
gh issue list --state open --limit 200 --label <label> --search "<skill-name> <key-phrase>" --json number,title --jq '.[] | "\(.number)\t\(.title)"'
```

`<label>` is `session-feedback` for bugs and enhancements and `positive-feedback` for positive findings, which carry that label alone.

Skip findings that match an open issue, and note them for the summary.

If `$SKIP_SESSION_LABELS=true`, search without labels: `gh issue list --state open --limit 200 --search "feedback <plugin> in:title" --json number,title --jq '.[] | "\(.number)\t\(.title)"'`

### Step 4: Present findings for review

Use AskUserQuestion to present the findings grouped by category, in the one-line format of [references/issue-format.md](references/issue-format.md#step-4-finding-format).

Let the user select which to file (multiSelect). A question holds 2 to 4 options and a call up to 4 questions: split a longer list per category or per four findings, and offer "File it" / "Skip it" for a single finding.

If `--dry-run`, present findings and stop here.

**`--confirmed` skips this step**: the caller pre-approved filing, and dedup
only removes findings.

**Auto mode does not skip this step.** A filed issue notifies subscribers and cannot be taken back, so confirm the selection before Step 5 in every mode. Only `--confirmed` skips the prompt.

**In plan mode**: do not file issues; follow [references/plan-mode.md](references/plan-mode.md).

### Step 5: Create approved issues

**5a. Create missing labels.** Only when at least one finding is approved and `$SKIP_SESSION_LABELS` is not `true`: follow step 5a of [references/labels.md](references/labels.md).

**5b.** For each approved finding, create a GitHub issue in `$TARGET_REPO`:

**Title format**: `feedback(<plugin-name>): <description>`

Labels and body template: [references/issue-format.md](references/issue-format.md).

Create each issue from a body file. Shell quoting mangles
backticks in an inline `--body`, so the body goes through `--body-file`:

1. Once per run, create a directory for the bodies with `mktemp -d` and record it as `$BODY_DIR`.
2. Write each finding's body with the Write tool to `$BODY_DIR/<n>.md`.
3. Read the file back before filing. If it is empty, or its whole content is a single `@path` reference (for example `@/tmp/.../body.md`), do not file it: `gh` does not expand `@file`, so the issue would carry the path as its only text (#3434). Write the real body and check again.
4. Scan it for private detail:
   - Set the audience and write `$BODY_DIR/terms` (once per run) per [references/leak-scan.md](references/leak-scan.md#before-the-first-scan). The scan has no rule for people, codenames, hosts or private repository names, so they must be in the terms file.
   - Write the title to `$BODY_DIR/<n>.title`, then scan the title and the body. Repeat with each repository the session worked in as `--project-dir`:

   ```sh
   bash "${CLAUDE_SKILL_DIR}/../../scripts/check-issue-draft.sh" --draft "$BODY_DIR/<n>.md" --audience <public|project> --target-repo <owner/repo> --project-dir <checkout> --deny-file "$BODY_DIR/terms"
   ```

   File on `STATUS=OK` from every scan. On anything else, or if a scan does not run, follow [references/leak-scan.md](references/leak-scan.md): with `--confirmed`, hold the draft and print a `DEFERRED:` line; without it, ask.
5. File it:

```
gh issue create --title "feedback(<plugin>): <desc>" --label "<labels>" --body-file "$BODY_DIR/<n>.md"
```

Append `-R $TARGET_REPO` when set. `<labels>` always includes the finding's type label (`bug`, `enhancement` or `positive-feedback`). Omit `--label` only when no label applies: a positive finding under `$SKIP_SESSION_LABELS` in a repo without `positive-feedback`.

### Step 6: Report summary

Print the summary table in [references/issue-format.md](references/issue-format.md#step-6-summary-table).

List created issue numbers with links. If `$SKIP_SESSION_LABELS=true`, remind the user to add `session-feedback` and `positive-feedback` to their IaC label definition.

## Agentic Optimizations

Compact `gh` commands and flag reference: [references/command-reference.md](references/command-reference.md).

