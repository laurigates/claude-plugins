---
created: 2026-12-13
modified: 2026-12-23
reviewed: 2026-12-23
name: test-pyramid-audit
description: "Test pyramid audit: tier shape (pyramid, ice-cream cone, hourglass), behaviour tested twice, what to push down. Use when auditing pyramid balance or an E2E-heavy suite."
args: "[path] [--list-e2e]"
argument-hint: "[path] [--list-e2e]"
allowed-tools: Bash(python3 ${CLAUDE_SKILL_DIR}/scripts/tier_census.py *), Read, Glob, Grep
---

# /test:pyramid-audit

Measures where a suite's tests sit and finds the ones in the wrong place.
Source: Fowler/Vocke, *The Practical Test Pyramid* — many fast tests low, few
slow ones high, and no behaviour tested twice at different heights.

## When to Use This Skill

| Use this skill when... | Use instead when... |
|---|---|
| Asking "is our suite a pyramid or a cone?" with numbers | A strategy question with no measurement needed: `/test:consult` |
| CI is slow and E2E-heavy; deciding what to push down or delete | Picking which tiers to run after one change: `testing-plugin:test-tier-selection` |
| A high-level test fails and you suspect a missing lower test | Asking whether green tests would catch a regression: `testing-plugin:test-strategy-review` |

## Parameters

- `[path]`: the tree to audit; defaults to the working directory.
- `--list-e2e`: also list the E2E files the census found (always passed in Step 1).

## Execution

Execute this audit:

### Step 1: Census

Run the census on the path from `$ARGUMENTS` (the working directory if none):

```bash
python3 ${CLAUDE_SKILL_DIR}/scripts/tier_census.py . --list-e2e
```

It prints `UNIT_*`, `INTEGRATION_*`, `CONTRACT_*`, `E2E_*` file and case counts,
`SHAPE=pyramid|cone|hourglass|flat|none` and `STATUS=OK|WARN`. Classification
is by convention (path segment, filename, imports; for Rust, `tests/` against
inline `#[test]`); the docstring lists the rules. `--json` gives one object.

### Step 2: Calibrate

Read two files per non-empty tier. If the repo's convention differs (an
`it/` dir that is not integration, unit tests under `e2e/`), say so and
correct the counts by hand. Report the corrected shape, not the raw one.

### Step 3: Duplication pass

For each E2E file, and for integration files when there are fewer than 30,
name the behaviour each test asserts. Grep the lower tiers for the same
behaviour (function, endpoint, error message, fixture). Classify:

| Class | Meaning | Recommendation |
|---|---|---|
| **Duplicated** | A lower test already asserts it | Delete the high copy unless it is the only test of the wiring |
| **High-only** | No lower test asserts it | Write the unit or narrow integration test, then reconsider the high one |
| **Wiring** | It asserts that deployed parts connect (routing, auth, config) | Keep: this is what E2E is for |
| **Journey** | A critical user journey end to end | Keep, and keep the count small |

A high-level test that fails while every lower test passes is always
**High-only**: the missing lower test is the finding.

### Step 4: Pipeline placement

Read the CI workflows. Note whether unit tests run in an earlier job or stage
than integration and E2E, and whether contract tests gate deploy. One line
each; leave fixes to `/test:setup`.

### Step 5: Report

```
## Test pyramid: <SHAPE> (<STATUS>)
| Tier | Files | Cases | Share |
Corrections to the census: <none | what and why>
### Push down (High-only)       — test, behaviour, target tier
### Delete (Duplicated)         — test, the lower test that covers it
### Keep (Wiring / Journey)     — count only
### Pipeline                    — stage order, contract gate yes/no
```

Cap each list at ten entries with a `(+N more)` line. Offer one rollup issue
for the push-down and delete lists; do not file it unasked.

## Principles the Recommendations Rest On

- Push tests down: test a fault at the lowest tier that can see it.
- E2E for critical journeys and wiring only; it is slow, flaky and expensive to keep.
- Narrow integration tests: one boundary each, stubbed services pinned by contract tests.
- Duplicated coverage across tiers is cost without signal.

## Related

- `/test:consult` — strategy questions, principles table
- `testing-plugin:test-tier-selection` — which tiers a given change needs
- `testing-plugin:test-quality-analysis` — smells within a tier, doubles taxonomy
- `testing-plugin:mutation-testing` — whether the unit tier actually catches faults
