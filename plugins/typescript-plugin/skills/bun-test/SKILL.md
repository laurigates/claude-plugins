---
description: "Bun test runner with compact agent-friendly output. Use when running bun tests, targeting a pattern, collecting --coverage, watching, or emitting JUnit XML for CI."
args: "[pattern] [--coverage] [--bail] [--watch]"
allowed-tools: Bash(bun test *), Read
argument-hint: "[test-pattern] [--coverage] [--bail] [--watch]"
created: 2025-12-20
modified: 2026-12-23
reviewed: 2026-12-23
name: bun-test
---

# /bun:test

Run tests using Bun's built-in test runner with optimized output.

## When to Use This Skill

| Scenario | Use this skill | Alternative |
|----------|---------------|-------------|
| Quickly running tests with compact output | Yes | N/A |
| Running a specific test file or pattern | Yes | N/A |
| Running tests with coverage | Yes | N/A |
| Configuring test runner options in detail | No - use `bun-development` | Full test configuration guidance |
| Debugging failing tests interactively | No - use `typescript-debugging` | Inspector-based debugging |

## Parameters

- `pattern` (optional): Part of a test file path. To match test names use `-t`
- `--coverage`: Enable code coverage reporting
- `--bail`: Stop on first failure
- `--watch`: Watch mode for development

## Execution

**Quick feedback (default for agentic use):**
```bash
bun test --dots --bail=1 $PATTERN
```

**With coverage:**
```bash
bun test --dots --coverage $PATTERN
```

**Filter by test name (not file path):**
```bash
bun test --dots --bail=1 -t "pattern"
```

**Watch mode:**
```bash
bun test --watch $PATTERN
```

**CI mode (JUnit output):**
```bash
bun test --reporter=junit --reporter-outfile=junit.xml $PATTERN
```

## Output Interpretation

- `--dots` prints one `.` for each test that passed or was skipped. There is no
  `F`: a failure prints its error in full, ending in `(fail) <name>`.
- The last lines count `pass`, `skip`, `todo` and `fail`. Exit code 1 means a
  failure, or that no file matched the pattern.
- `--bail` stops before the coverage table is printed, so the coverage command
  leaves it out.

## Post-test

1. Report pass/fail summary
2. If failures: show first failure details
3. If coverage enabled: report coverage percentage
