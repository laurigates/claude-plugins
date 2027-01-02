# Testing Plugin

Test execution, TDD workflow, testing strategies, and quality analysis for Claude Code.

## Overview

This plugin provides comprehensive testing support including test runners, TDD workflows, testing strategies, and quality analysis. It supports tiered test execution (unit, integration, e2e) and multiple testing frameworks.

## Skills

| Skill | Description |
|-------|-------------|
| `test-run` | Run the project's tests — whole suite or a name pattern, framework auto-detected |
| `test-quick` | Unit tier only — skips slow, integration, and E2E tests for sub-30s feedback |
| `test-focus` | One test file, fail-fast — headed/debug and serial single-worker modes |
| `test-full` | Every tier in pyramid order — unit, integration, E2E; coverage optional |
| `test-setup` | Configure testing infrastructure with CI/CD integration |
| `test-consult` | Test-strategy advice: pyramid balance, layer choice, doubles, flaky tests |
| `test-report` | Cached results from the last run — pass/fail, coverage, history, flaky tests — no re-run |
| `test-analyze` | Analyze test results for patterns and improvements |
| `test-tier-selection` | Decide which tier a change needs (unit / integration / E2E); runs nothing itself |
| `test-quality-analysis` | Analyze and improve test quality |
| `test-pyramid-audit` | Measure tier shape (pyramid, cone, hourglass), find behaviour tested at two tiers, name what to push down or delete |
| `test-strategy-review` | Audit whether a green suite actually tests what you aim for (adversarial + tests-hidden cold read, verified) |
| `contract-fixture-mirror` | Keep a payload fixture byte-identical across repos with a CI drift check (broker-free consumer-driven contract) |
| `service-test-doubles` | Stub-server tests for outbound HTTP (MSW, respx, pytest-httpserver, httptest, wiremock) and how to keep the stubs honest |
| `test-tripwire` | A test that fails when an unenforced code assumption breaks — replaces an issue that defers a fix until a list, limit or version changes |
| `benchmark-controls` | Benchmark control hazards — a fixture step that mutates the control, two timing harnesses that disagree, lock scaling exaggerated by a desktop-hypervisor VM, hyperfine 2.0's renamed export fields |
| `measurement-controls` | Trust a measurement before it gates work — A/B arms that differ only in the variable, an oracle gated on a known-good case, pooled correlations and x/N rates, locating an event by scanning, per-axis metric authority, per-layer stems, per-stream guarantees |
| `game-emergence` | Find what a game's rules do together that nobody planned: habits of play alone and in pairs on the same seeds, agents with a motive, a verdict for each finding, and a count of how much room is left |
| `property-based-testing` | Property-based testing with fast-check (TS/JS) and Hypothesis (Python) |
| `mutation-testing` | Mutation testing over a codebase with Stryker and mutmut; triaging survivors |
| `test-teeth-check` | Prove a new test can fail: run it without the fix, or on a mutated line, and restore the source |
| `vitest-testing` | Vitest testing framework patterns; jsdom's limits and the DOM assertions that silently pass against the bug |
| `playwright-testing` | Playwright E2E testing framework patterns |
| `playwright-cli` | Playwright CLI browser automation for AI agents |
| `odiff-image-diffing` | Fast pixel-by-pixel image comparison for visual regression |

## Agents

| Agent | Description |
|-------|-------------|
| `test-runner` | Test execution, failure analysis, concise reporting (Opus; `test-quick` runs it on Haiku) |

## Tiered Test Execution

| Tier | When to Run | Command | Duration |
|------|-------------|---------|----------|
| Unit | After every change | `/test:quick` | < 30s |
| Integration | When a change touches a boundary | `/test:run tests/integration` | < 5min |
| E2E | Before commit/PR | `/test:full` | < 30min |

## TDD Workflow

The plugin enforces RED → GREEN → REFACTOR:

1. **RED**: Write a failing test that defines desired behavior
2. **GREEN**: Implement minimal code to make the test pass
3. **REFACTOR**: Improve code quality while keeping tests green

## Usage Examples

### Run Quick Tests

```bash
/test:quick
```

Runs only fast unit tests, skipping slow integration and E2E tests.

### Focus on Single File

```bash
/test:focus login.spec.ts
/test:focus tests/e2e/auth.spec.ts --serial
```

Runs a single test file with fail-fast mode. Stops immediately on first failure for rapid iteration. Use `--serial` for tests requiring sequential execution (WebGL, database state).

### Full Test Suite

```bash
/test:full --coverage
```

Runs complete test suite with coverage reporting.

### Consult on Test Strategy

```bash
/test:consult new-feature
```

Gets a layer-by-layer test design for a new feature.

### Setup Testing Infrastructure

```bash
/test:setup --coverage --ci github
```

Configures testing framework with coverage thresholds and GitHub Actions CI.

## Companion Plugins

Works well with:
- **python-plugin** - For pytest-advanced skill
- **typescript-plugin** - For additional TypeScript testing patterns
- **code-quality-plugin** - For test code review

## Installation

```bash
/plugin install testing-plugin@laurigates-claude-plugins
```

## License

MIT
