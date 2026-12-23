---
created: 2025-12-16
modified: 2026-12-13
reviewed: 2026-04-25
allowed-tools: Read, Glob, Grep
args: "<topic> [--context <path>]"
argument-hint: "<topic> [--context <path>]"
description: "Test-strategy advice from the repo: pyramid balance, which layer a behaviour belongs in, doubles, frameworks, flaky tests. Use when asking how to test X, about coverage gaps, or the test pyramid."
name: test-consult
---

## When to Use This Skill

| Use this skill when... | Use test-tier-selection instead when... |
|---|---|
| Asking strategic "how should we test X?" questions | Mechanically picking which tiers to *run* after a change |
| Designing the test approach for a new feature | Running the actual tests (use test-run, test-quick, test-full) |
| Diagnosing flaky-test root causes | Setting up a fresh project's test infrastructure (use test-setup) |
| Reviewing pyramid balance or coverage gaps | Triaging concrete failing-test output (use test-analyze) |

## Topics

| Topic | What it covers |
|-------|----------------|
| `coverage` | Analyze gaps, recommend the highest-value tests to write, at the lowest layer that can catch the fault |
| `strategy` / `pyramid` | Tier distribution against the [Principles to Apply](#principles-to-apply) table; ice-cream-cone and hourglass shapes. For a measured census and push-down list, `testing-plugin:test-pyramid-audit` |
| `framework` | Testing tools for the stack |
| `flaky` | Root causes and remediation |
| `new-feature` | Test design for new functionality, layer by layer |
| (free text) | Any testing question |

`--context <path>` narrows the analysis to one directory.

## Principles to Apply

From Fowler/Vocke, *The Practical Test Pyramid*. Judge every recommendation against these.

| Principle | What it means in a recommendation |
|---|---|
| Many fast, few slow | Most tests at unit level; integration fewer; E2E a handful of critical user journeys |
| Push tests down | If a fault can be caught one layer lower, test it there. An E2E test that duplicates a unit test is cost with no signal |
| A failing high-level test without a failing low-level one means a missing unit test | Recommend writing it, then consider deleting the high-level duplicate |
| Test observable behaviour through the public interface | A private method that "needs" a test is a class that wants to be split |
| Sociable by default, solitary at slow or non-deterministic boundaries | Real collaborators where cheap; doubles for network, clock, filesystem, other teams' services |
| Narrow integration tests | One boundary per test (DB, one HTTP service via stub server), not the whole system |
| Contracts at service seams | A stub of another service is only honest when a contract test pins it to the provider |
| Pipeline order | Fast tiers in the first stage, slow ones later; a contract gate before deploy |

## Execution

1. **Gather context**: test directories and framework config (Glob), test counts per tier (directory names, markers such as `@pytest.mark.integration`, `*.e2e.*`, `playwright.config.*`), coverage reports if present, CI workflow stages.
2. **Answer the topic** against the principles table. Cite files and counts, not generalities.
3. **Recommend** at most five action items, each naming the layer, the file or behaviour, and why that layer.
4. **Offer** to file the items as one rollup issue; do not create it unasked.

## Examples

```bash
/test:consult coverage
/test:consult new-feature --context src/auth/
/test:consult "Should we add property-based testing?"
/test:consult flaky
/test:consult pyramid
```

## Related

- `testing-plugin:test-tier-selection` — which tiers to run after a change
- `testing-plugin:test-quality-analysis` — smells, overmocking, doubles taxonomy
- `testing-plugin:test-strategy-review` — adversarial check that a green suite tests what it claims
