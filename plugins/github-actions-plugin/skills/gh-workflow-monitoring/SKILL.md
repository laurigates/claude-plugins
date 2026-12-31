---
name: gh-workflow-monitoring
description: "`gh run watch` — block until a GitHub Actions run finishes, no polling loop. Use when waiting for CI after a push or following a triggered workflow to completion."
user-invocable: false
allowed-tools: Bash(gh run *), Bash(gh workflow *), Bash(gh pr *), Read
created: 2025-01-16
modified: 2026-12-29
reviewed: 2026-12-29
---

# GitHub Workflow Monitoring

## When to Use This Skill

| Use this skill when... | Use the alternative when... |
|---|---|
| Watching a workflow run until it completes via blocking `gh run watch` | Use `git-plugin:gh-cli-agentic` for one-shot JSON queries of run/PR check state |
| Waiting for CI after a push, or triggering a workflow and following progress | Use `git-plugin:git-fix-pr` to diagnose AND auto-correct failing checks on a PR |
| Chaining on a run's outcome with `gh run watch --exit-status` | Use `github-actions-plugin:github-actions-inspection` to read a finished run's logs and stack traces |
| Finding the latest in-progress run for a workflow | Use `git-plugin:gh-cli-agentic` to list completed runs by status filter |

Watch and monitor GitHub Actions workflow runs using `gh run watch` - a blocking command that follows runs until completion without needing timeouts or polling.

## Core Commands

### Watch a Run Until Completion

```bash
# Watch a run. The ID is required: without one gh asks interactively, and in an
# agent's shell it exits 1 with "run ID required when not running interactively"
gh run watch $RUN_ID

# Compact mode - show only relevant/failed steps (recommended for agents)
gh run watch $RUN_ID --compact

# Exit with non-zero if run fails (useful for chaining)
gh run watch $RUN_ID --exit-status

# Combined: compact output, fail on error
gh run watch $RUN_ID --compact --exit-status
```

**Key Flags**:

| Flag | Description |
|------|-------------|
| `--compact` | Show only relevant/failed steps (less output) |
| `--exit-status` | Exit non-zero if run fails |
| `-i, --interval` | Refresh interval in seconds (default: 3) |

### Find Runs to Monitor

```bash
# List in-progress runs
gh run list --status in_progress --json databaseId,name,status,createdAt

# List runs for specific workflow
gh run list -w "CI" --json databaseId,name,status,conclusion -L 5

# List runs for current branch
gh run list --branch $(git branch --show-current) --json databaseId,name,status

# List runs triggered by specific event
gh run list --event push --json databaseId,name,status -L 10

# List failed runs
gh run list --status failure --json databaseId,name,conclusion,createdAt -L 5
```

**Status Values**: `queued`, `in_progress`, `completed`, `waiting`, `pending`, `requested`

**Conclusion Values** (when completed): `success`, `failure`, `cancelled`, `skipped`, `neutral`, `timed_out`

### View Run Details

```bash
# Get run status with jobs
gh run view $RUN_ID --json status,conclusion,jobs,name,createdAt

# View with step details
gh run view $RUN_ID --verbose

# Get failed logs only (most useful for debugging)
gh run view $RUN_ID --log-failed

# Get full logs
gh run view $RUN_ID --log

# View specific job
gh run view --job $JOB_ID

# Open in browser
gh run view $RUN_ID --web
```

### Extract One Step's Bare Output from `--log`

`gh run view --log` is **tab-delimited**: every line is
`<job>\t<step>\t<timestamp> <log line>`. To scrape one step's stdout back to
its bare form — dropping the job and step columns and the per-line
timestamp — filter to the step name (field-2 substring) and strip the
timestamp, which is the first space-delimited token of field 3:

```bash
# All lines from the step whose name contains "clean warm run", de-columned
gh run view $RUN_ID --log \
  | awk -F'\t' '/clean warm run/ { sub(/^[^ ]* /, "", $3); print $3 }'
```

This is the durable way to read a **succeeded** step's output for structured
markers — `RESULT …`, a `PASS`/`FAIL` line, a JSON blob a job printed — when
`--log-failed` doesn't apply (nothing failed; you just want the output). The
whole job's log is one stream, so narrow to the step first, then grep the
markers:

```bash
gh run view $RUN_ID --log \
  | awk -F'\t' '/bench \(clean warm/ { sub(/^[^ ]* /, "", $3); print $3 }' \
  | grep -E 'RESULT|SANITY'
```

Notes: match the step name as it appears in the workflow's `name:` (the awk
`/pattern/` is a plain regex over the whole tab-joined line — anchor with a
distinctive substring to avoid matching the same text inside a log line);
`[^ ]*` matches the timestamp because it never contains a space, so a
mangled first token can't over-strip the line.

## Workflow Patterns

### Trigger and Watch

`gh workflow run` prints the URL of the run it created (gh 2.87 and later), so
take the ID from there instead of guessing at the latest run:

```bash
URL=$(gh workflow run ci.yml -f environment=staging)
RUN_ID=${URL##*/}
gh run watch "$RUN_ID" --compact --exit-status
```

If the URL is empty (an older gh, or a GitHub Enterprise Server that does not
return it), find the run with the loop in
[§ Waiting for a Run to Appear](#waiting-for-a-run-to-appear--stop-on-api-errors).

### Wait for PR Checks

A PR usually has several workflows, so wait for its checks rather than for one
run:

```bash
gh pr checks "$PR" --watch --fail-fast
```

It exits 0 when all checks pass and 1 when one fails. Right after a push, first
wait for the checks to register: see
[§ Early Return After a Push or a Rerun](#early-return-after-a-push-or-a-rerun).

### Monitor Multiple Runs

```bash
# Every active run on this branch; then watch each ID in turn
gh run list --branch "$(git branch --show-current)" --status in_progress --json databaseId,name
```

## Agentic Patterns

### Find and Watch the Run for a Commit

```bash
# By commit, so another branch's newer run cannot be picked up
gh run list --commit "$(git rev-parse HEAD)" --json databaseId,workflowName,status
gh run watch "$RUN_ID" --compact --exit-status
```

### Diagnose Failures

```bash
# 1. Find failed run
gh run list --status failure -L 1 --json databaseId,name,conclusion

# 2. Get failed logs
gh run view $RUN_ID --log-failed
```

### Waiting for a Run to Appear — Stop on API Errors

Right after a push or `gh workflow run`, the run may not be listed yet, so the
id lookup sometimes needs a retry loop. Check the command's exit status
separately from an empty result, bound the iterations, and stop on the first
API error (`SHA` is the full SHA of the commit the run is for):

```bash
for i in $(seq 1 20); do
  id=$(gh run list --workflow "$WF" --commit "$SHA" -L 1 --json databaseId --jq '.[0].databaseId // empty') || { echo "gh run list failed; stopping" >&2; exit 1; }
  [ -n "$id" ] && break
  sleep 15
done
[ -n "$id" ] || { echo "no run listed after 20 tries" >&2; exit 1; }
gh run watch "$id" --compact --exit-status
```

`until id=$(gh run list ...) && [ -n "$id" ]; do sleep 15; done` treats a
failed call the same as "not listed yet". On `HTTP 403: API rate limit
exceeded` it keeps polling, and each failed call still counts against the
quota. Once the id is known, `gh run watch` does the waiting. `gh api
rate_limit --jq .resources.core` shows what is left.

> Evidence (2026-11-10): an `until` loop of that shape polled through
> `HTTP 403: API rate limit exceeded` for about 25 minutes and used up the
> account's 5,000/hour core REST limit.

### Early Return After a Push or a Rerun

Two watches return at once with a result about the wrong run. Both read as a
confident "done" over nothing (`agent-patterns-plugin:tool-result-traps`), so
wait for the new state to register before watching.

**After a push**, `gh pr checks <n> --watch` exits 1 with *"no checks reported
on the '<branch>' branch"* until the new head's checks register. Wait until
the PR's head is the pushed SHA and at least one check is listed:

```bash
sha=$(git rev-parse HEAD)            # the commit just pushed
deadline=$(( $(date +%s) + 300 ))
until [ "$(gh pr view "$PR" --json headRefOid --jq .headRefOid)" = "$sha" ] \
  && [ "$(gh pr checks "$PR" --json name --jq length 2>/dev/null || echo 0)" -gt 0 ]; do
  [ "$(date +%s)" -lt "$deadline" ] || { echo "checks for $sha not registered after 5 min" >&2; exit 1; }
  sleep 10
done
gh pr checks "$PR" --watch
```

**With `--required`**, other checks can be listed while no required one is,
so the any-check count passes and `gh pr checks <n> --required --watch`
returns at once. In gh 2.89.0's source (`pkg/cmd/pr/checks/checks.go`),
`--required` with no required check registered exits 1 with *"no required
checks reported on the '<branch>' branch"*. The observed early return's
message and exit code were not captured, so that is the likely cause, not a
confirmed one. Count required checks instead. The same error makes the
`--json` call exit 1, which the fallback reads as 0. Stop if the PR merges or
closes meanwhile:

```bash
sha=$(git rev-parse HEAD)
deadline=$(( $(date +%s) + 300 ))
until [ "$(gh pr view "$PR" --json headRefOid --jq .headRefOid)" = "$sha" ] \
  && [ "$(gh pr checks "$PR" --required --json name --jq length 2>/dev/null || echo 0)" -gt 0 ]; do
  case "$(gh pr view "$PR" --json state --jq .state)" in
    MERGED|CLOSED) echo "PR $PR is no longer open; nothing to watch" >&2; exit 0 ;;
  esac
  [ "$(date +%s)" -lt "$deadline" ] || { echo "no required check registered after 5 min" >&2; exit 1; }
  sleep 10
done
gh pr checks "$PR" --required --watch --fail-fast
```

The alternative signal is `mergeStateStatus`: poll
`gh pr view "$PR" --json state,mergeStateStatus` until it leaves `BLOCKED`.
That worked on the PR behind #4265, but a missing review or another
branch-protection rule also holds it at `BLOCKED`, and a merged PR reports
`UNKNOWN`, so keep the same deadline and the `MERGED`/`CLOSED` escape.

**After `gh run rerun <id>`**, `gh run watch <id>` returns the previous
attempt's conclusion while the run still shows `completed`. Record
`run_attempt` before the rerun and wait until it increments or the status
leaves `completed`:

```bash
before=$(gh api "repos/{owner}/{repo}/actions/runs/$RUN_ID" --jq .run_attempt)
gh run rerun "$RUN_ID"
deadline=$(( $(date +%s) + 300 ))
until state=$(gh api "repos/{owner}/{repo}/actions/runs/$RUN_ID" --jq '"\(.run_attempt) \(.status)"') \
  && { [ "${state% *}" -gt "$before" ] || [ "${state#* }" != completed ]; }; do
  [ "$(date +%s)" -lt "$deadline" ] || { echo "rerun of $RUN_ID not queued after 5 min" >&2; exit 1; }
  sleep 10
done
gh run watch "$RUN_ID" --compact --exit-status
```

A failed `gh api` call ends that `until` condition as false and the loop
retries until the deadline. Jobs for one attempt:
`gh api "repos/{owner}/{repo}/actions/runs/$RUN_ID/attempts/<n>/jobs"`.

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Watch until done | `gh run watch $ID --compact --exit-status` |
| Find in-progress | `gh run list --status in_progress --json databaseId,name` |
| Run ID for a commit | `gh run list -w ci.yml --commit "$SHA" -L 1 --json databaseId --jq '.[0].databaseId'` |
| Failed logs | `gh run view $ID --log-failed` |
| Scrape a succeeded step's stdout | `gh run view $ID --log \| awk -F'\t' '/STEP/{sub(/^[^ ]* /,"",$3);print $3}'` |
| Trigger + watch | `URL=$(gh workflow run ci.yml) && gh run watch "${URL##*/}" --compact --exit-status` |
| PR run status | `gh pr checks $PR --json name,state,bucket` |

## Why `gh run watch` Over Polling

| Approach | Problem |
|----------|---------|
| `sleep` + poll | Wastes time, may miss completion, timeout complexity |
| Webhook | Requires infrastructure, not CLI-friendly |
| `gh run watch` | Blocks until complete, shows progress, returns exit code |

Two limits: the command blocks for as long as the run does, so start it as a
background command when the run outlasts the shell tool's timeout; and it does
not support fine-grained personal access tokens, which cannot read checks.

## Error Handling

```bash
# Branch on the outcome
if gh run watch $RUN_ID --compact --exit-status; then echo "Success"; else echo "Failed"; fi

# Check if run exists before watching
gh run view $RUN_ID --json status 2>/dev/null && gh run watch $RUN_ID --compact
```

## Context Expressions

Use in command frontmatter:

```markdown
- In-progress runs: !`gh run list --status in_progress --json databaseId,name --jq '.[0]'`
- Latest run: !`gh run list -L 1 --json databaseId,name,status,conclusion`
```

## See Also

- **git-plugin:gh-cli-agentic** - General GitHub CLI patterns
- **git-plugin:git-branch-pr-workflow** - PR and branch workflows
