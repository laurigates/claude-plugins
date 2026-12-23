---
name: evaluate-report
description: View evaluation results and benchmark reports for a skill or plugin. Use when reviewing past eval results, comparing benchmark runs, or tracking quality trends.
args: <plugin/skill-name | plugin-name> [--latest] [--history] [--compare]
allowed-tools: Read, Glob, Grep, Bash(jq *), Bash(find *), Bash(bash ${CLAUDE_PLUGIN_ROOT}/scripts/eval_report.sh *), TodoWrite
argument-hint: "git-plugin/git-commit [--latest] | git-plugin [--history]"
created: 2026-03-04
modified: 2026-12-23
compatibility: claude-code
reviewed: 2026-12-23
model: haiku
effort: low
---

# /evaluate:report

View evaluation results and benchmark reports for a skill or plugin.

## When to Use This Skill

| Use this skill when... | Use alternative when... |
|------------------------|------------------------|
| Want to see results from a past evaluation | Need to run new evaluations -> `/evaluate:skill` |
| Comparing benchmark runs over time | Want improvement suggestions -> `/evaluate:improve` |
| Reviewing quality trends for a plugin | Need structural compliance -> `plugin-compliance-check.sh` |

## Parameters

Parse these from `$ARGUMENTS`:

| Parameter | Default | Description |
|-----------|---------|-------------|
| `<target>` | required | `plugin/skill-name` for skill or `plugin-name` for plugin |
| `--latest` | true | Show most recent benchmark only |
| `--history` | false | Show all benchmark iterations |
| `--compare` | false | Compare current vs previous benchmark |

## Execution

### Step 1: Resolve target

Determine if `$ARGUMENTS` refers to a skill or plugin:
- Contains `/`: treat as `plugin-name/skill-name`, look for `plugins/<plugin>/skills/<skill>/eval-results/benchmark.json`
- No `/`: treat as `plugin-name`, look for `plugins/<plugin>/eval-results/plugin-benchmark.json`

If the target file does not exist, report that no evaluation results are available and suggest running `/evaluate:skill` or `/evaluate:plugin-batch`.

### Step 2: Load results

**Skill-level report** (`--latest` or default):
Render `benchmark.json` with the bundled script:

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/eval_report.sh <path-to-benchmark.json>
```

It prints the summary table (with Baseline and Delta columns when the benchmark
has a baseline) and one row per eval and config. Add a Description and Failures
column from `evals.json` and the failed `expectations` in each run's `grading`:

```
## Evaluation Report: <plugin/skill-name>

**Last run**: <timestamp>
**Runs per eval**: N

| Metric | With Skill | Baseline | Delta |
|--------|-----------|----------|-------|
| Pass Rate | 85% | 42% | +43% |
| Duration | 14s | 12s | +2s |

### Per-Eval Results

| Eval ID | Description | Pass Rate | Failures |
|---------|-------------|-----------|----------|
| eval-001 | Basic usage | 100% | — |
| eval-002 | Edge case | 67% | assertion X |
```

**Skill-level history** (`--history`):
Read `history.json` and display improvement iterations:

```
## Evaluation History: <plugin/skill-name>

| Version | Date | Pass Rate | Changes |
|---------|------|-----------|---------|
| v3 (current) | 2026-03-04 | 85% | Improved step 3 instructions |
| v2 | 2026-03-01 | 72% | Added error handling |
| v1 | 2026-02-28 | 55% | Initial evaluation |
```

**Skill-level comparison** (`--compare`):
`benchmark.json` holds the latest run only: each run overwrites it, and
`eval-results/` is gitignored, so no earlier copy exists. The previous figure is
the newest `history.json` iteration recorded before that run. Iterations carry a
pass rate and no duration or per-eval results; write `n/a` for those rather than
inventing them. With no `history.json`, say there is nothing to compare against.

```
## Comparison: <plugin/skill-name>

| Metric | Previous (v2) | Current | Delta |
|--------|---------------|---------|-------|
| Pass Rate | 72% | 85% | +13% |
| Duration | n/a | 14s | n/a |
```

**Plugin-level report**:
Run the same `eval_report.sh` on `plugin-benchmark.json`:

```
## Plugin Report: <plugin-name>

| Skill | Evals | Pass Rate | Status |
|-------|-------|-----------|--------|
| skill-a | 4 | 100% | PASS |
| skill-b | 3 | 67% | PARTIAL |

**Overall**: 82% pass rate
**Skills evaluated**: N / M total
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Find skill benchmark | `jq .summary plugins/<plugin>/skills/<skill>/eval-results/benchmark.json` |
| Find plugin benchmark | `jq .summary plugins/<plugin>/eval-results/plugin-benchmark.json` |
| Check for history | `jq '.iterations \| length' plugins/<plugin>/skills/<skill>/eval-results/history.json` |
| List available results | `find plugins/<plugin> -name benchmark.json -o -name plugin-benchmark.json` |

## Quick Reference

| Flag | Description |
|------|-------------|
| `--latest` | Most recent benchmark (default) |
| `--history` | Show all iterations |
| `--compare` | Compare current vs previous |
