---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: test-tier-selection
description: "Decide which test tier a change needs — unit, integration, or E2E — from its scope; runs nothing itself. Use when deciding how much of the suite to run after a change."
user-invocable: false
allowed-tools: Read, Glob, Grep
---

# Test Tier Selection

Automatic guidance for selecting appropriate test tiers based on change context and scope.

## When to Use This Skill

| Use this skill when... | Use test-consult instead when... |
|---|---|
| Mechanically deciding which tier to run for a given change | Reviewing overall test pyramid balance or strategy |
| Mapping change type (refactor, API, UI) to required tiers | Designing a new feature's test approach |
| Justifying why an E2E run is or isn't needed | Diagnosing flaky tests in an existing suite |
| Picking between test-quick, test-run, and test-full | Setting up a project's test infrastructure (use test-setup) |

## Test Tier Definitions

Tiers are defined by **scope**; the durations are budgets, not the definition.

| Tier | Scope | Budget | When to Run |
|------|-------|--------|-------------|
| **Unit** | One unit through its public interface; doubles only at slow or non-deterministic boundaries | < 30s total | After every code change |
| **Integration** | One boundary per test: DB, filesystem, one HTTP service (real or stub server), one contract | < 5min | When the change touches that boundary |
| **E2E** | A few critical user journeys through the deployed stack | < 30min | When a journey's wiring changed, and in CI before deploy |

## Decision Matrix

Push tests down: a tier is required only when a lower tier cannot see the fault.
E2E covers the critical journeys, not every feature (Fowler/Vocke, *The Practical Test Pyramid*).

### Change Type → Test Tier

| Change Type | Unit | Integration | E2E |
|-------------|------|-------------|-----|
| Single function fix | Required | Skip | Skip |
| New feature, logic only | Required | Skip | Skip |
| New feature crossing a boundary (DB, HTTP, queue, file format) | Required | Required (that boundary) | Skip |
| Refactoring, no behaviour change | Required | Run if boundary code moved | Skip |
| API change (request/response shape) | Required | Required + contract tests | Only if a critical journey uses it |
| UI change, component behaviour | Required (component test) | Skip | Only if a critical journey's flow changed |
| Database schema or query | Required | Required | Skip unless a migration runs at deploy |
| Auth / session / routing wiring | Required | Required | Required |
| Config or dependency bump | Required | Required | Optional |

## Escalation Signals

**Escalate to Integration when:**
- The change crosses a boundary a unit test replaces with a double
- Queries, serialization, or a file/wire format changed
- A contract with another service or repo changed

**Escalate to E2E when:**
- Wiring between deployed components changed (routing, auth, config)
- A critical user journey's steps changed
- Never only "because it is a PR": CI runs E2E; locally it is opt-in

**A high-level failure with no lower-level failure** means a unit or integration test is missing. Write it before fixing.

## Commands by Tier

```bash
# Tier 1: Unit (fast feedback)
/test:quick

# Tier 2: Integration (when the change touches a boundary)
/test:run tests/integration

# Tier 3: E2E (CI, or when a critical journey changed)
/test:full
```

## Escalation Beyond Running Tests

| Situation | Use |
|---|---|
| New module, coverage drop > 5%, > 3 flaky tests, framework or layering question | `/test:consult` |
| Several failures to execute and summarise | `testing-plugin:test-runner` agent |
| Integration failure with unclear cause, timing or concurrency flake | `agents-plugin:debug` agent |

## Quick Reference

### After Small Change
```
1. Run /test:quick
2. If pass: Continue working
3. If fail: Fix immediately
```

### After Feature Completion
```
1. Run /test:full --coverage
2. Check coverage targets met
3. If gaps: /test:consult coverage
```

### Before Commit/PR
```
1. Run the tiers the matrix requires
2. Leave the full E2E run to CI unless a critical journey changed
3. Review coverage report
```

### For New Features
```
1. /test:consult new-feature
2. Write tests (TDD)
3. Run /test:quick during development
4. Run /test:full before PR
```

## Activation Triggers

This skill auto-activates when:
- User mentions "test", "run tests", "testing"
- After code modification by Claude
- During TDD workflow
- When `/test:*` commands invoked
- When discussing test strategy
