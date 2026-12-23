# /configure:all Reference

## Relevance Tiers

`scripts/detect-relevance.sh` is the authority: it reads the roster from
`components.yaml`, probes the repo once, and prints a tier per component. This
section explains the tiers; read the script for the exact rule per component.

| Tier | Meaning | What `/configure:all` does |
|------|---------|----------------------------|
| `APPLY` | The repo has the thing the component configures (a Dockerfile, tests, workflows, a release-please config) or the component is baseline hygiene | Checks it; fixes it under `--fix` |
| `REVIEW` | Plausibly useful, no strong signal (load tests for an HTTP API, dead-code scan, two lockfiles) | Checks it; fixes only after a confirmation |
| `SKIP` | The subject is absent (no Dockerfile, no Kubernetes, no Sentry SDK) or the component's `types` excludes the project type | Lists it with its reason; never runs it |

### Project type

Precedence: `--type` override, then `project_type:` in `.project-standards.yaml`,
then file indicators in this order:

| Type | Indicator |
|------|-----------|
| `infrastructure` | `*.tf`, `helm/` or `argocd/` |
| `rust` | `Cargo.toml` |
| `python` | `pyproject.toml` or `requirements.txt` |
| `frontend` | `package.json` depending on vue, react, svelte, angular, next or nuxt |
| `typescript` | any other `package.json` |
| `unknown` | none of the above |

`types` in `components.yaml` names the project types a component runs for
(`configure-memory-profiling` is `python`, `configure-ux-testing` is `frontend`);
any other type makes the row `SKIP`. The dead-code (Knip), coverage, linting and
formatting (Biome) rows are `all`, so they already run for `typescript`.

A tracked `project_type` (bare or quoted) or a `--type` value is checked against
the enum `frontend`, `typescript`, `infrastructure`, `python`, `rust`
(`known_types` in the script):

| Value | Result |
|-------|--------|
| In the enum | Used as is |
| `node` | Read as `typescript`: the detector called this type `node` before #3830, and `.project-standards.yaml` files written since may carry it |
| Anything else (`cobol`, `ts`) | `STATUS=WARN` with an `unknown_project_type` issue; only the `TYPES=all` rows apply and every other row is `SKIP`. The run continues |

### Standards version

`STANDARDS_VERSION=` is the version `components.yaml` declares. When
`.project-standards.yaml` tracks a `standards_version` (bare or quoted), the
detector also prints it as `STANDARDS_VERSION_TRACKED=`. If the two differ, it
reports `STATUS=WARN` with a `STANDARDS_VERSION_MISMATCH` issue
(`MSG=tracked=<x> skill=<y>`); the ranking is unchanged and the run continues.
Report the mismatch; Step 6 rewrites the tracked value to `STANDARDS_VERSION=`.
A missing tracked value, or one equal to the declared version, adds no issue.

### Signals

The detector prints each probe as `SIGNAL_<NAME>=true|false`. Probes prune
`node_modules`, `.git`, `target`, `.venv` and `.claude/worktrees`.

| Signal | Probe |
|--------|-------|
| `DOCKERFILE` | `Dockerfile`, `Dockerfile.*` or `*.Dockerfile` within 3 levels |
| `TESTS` | `tests/`, `test/`, `__tests__/`, `*.test.*`, `*.spec.*` or `test_*.py` |
| `INTEGRATION` | an `integration/` or `e2e/` directory |
| `HTTP_API` | express, fastify, koa, hono or `@nestjs/core` in any `package.json`; fastapi, flask or django in Python manifests |
| `WORKFLOWS` | `.github/workflows/` |
| `RELPLEASE` | `release-please-config.json` or `.release-please-manifest.json` |
| `LOCKFILES` | count of npm, bun, pnpm, yarn and uv lockfiles within 2 levels |
| `MCP_JSON` / `MCP_ENABLED` | `.mcp.json` / `enabledMcpjsonServers` in `.claude/settings.json` |
| `SENTRY`, `FLAGS` | a Sentry, OpenFeature, flagd or LaunchDarkly dependency in any `package.json` or Python manifest |
| `K8S`, `SKAFFOLD`, `ARGOCD` | `k8s/` or `kubernetes/`, `skaffold.yaml`, `argocd/` |

A component without a rule in the script falls to `REVIEW` ("unknown component,
no rule"). When `components.yaml` gains a component, add its rule to `tier_for`
in the script and a case to `scripts/tests/test-detect-relevance.sh`.

## Check cost and scripted checks

`cost:` in `components.yaml` says what a `--check-only` run of a component
takes. The detector prints it as `COST=`.

| Cost | Meaning | Who checks it |
|------|---------|---------------|
| `probe` | Files on disk decide the result | `scripts/quick-check.sh`, all of them in one call |
| `read` | The skill judges files that are already on disk | The skill, in Step 2's batches |
| `run` | The skill also does web lookups, or runs tests, scans or builds | The skill, in Step 2, or in the Step 3 fan-out at 8 or more |

`quick-check.sh` runs the detector and prints one row per `probe` component
that is not `SKIP`, then the rows left for the skills:

```
COMPONENT=configure-gitignore STATUS=WARN TIER=APPLY REASON=not ignored: .DS_Store
SKILL=configure-tests TIER=APPLY COST=run
```

`FAIL` and `WARN` follow the severity tables in the component's own SKILL.md.
`REASON=` ends with "not checked: ..." when the probe leaves something to the
skill, such as whether hook versions are current. `--component <name>` checks
one component whatever its tier. Findings give `STATUS=WARN` and exit 0;
`STATUS=ERROR` and exit 1 mean the check could not run.

When a component gains `cost: probe`, add a `probe_configure_<name>` function to
the script and a case to `scripts/tests/test-quick-check.sh`. When a severity
changes in a component's SKILL.md, change its probe in the same commit.

## Report Template

```
╔══════════════════════════════════════════════════════════════╗
║           Infrastructure Standards Compliance            ║
╠══════════════════════════════════════════════════════════════╣
║  Repository:    <repo-name>                                    ║
║  Project Type:  <type> (<override|standards_file|detected>)    ║
║  Standards:     <STANDARDS_VERSION>                            ║
║  Last Check:    <timestamp>                                    ║
╚══════════════════════════════════════════════════════════════╝

APPLY (<n> checked)
┌─────────────────┬──────────┬─────────────────────────────────┐
│ Component       │ Status   │ Notes                           │
├─────────────────┼──────────┼─────────────────────────────────┤
│ Pre-commit      │ ⚠️ WARN  │ 2 outdated hooks                │
│ Dockerfile      │ ❌ FAIL  │ Base image end-of-life          │
│ Tests           │ ✅ PASS  │ Jest configured                 │
└─────────────────┴──────────┴─────────────────────────────────┘

REVIEW (<n> checked)
  <component>   <status>   <note>

SKIP (<n> not run)
  <component>   <reason from RELEVANCE= REASON=>

Overall Status: X FAIL, Y WARN, Z PASS

Issues to Fix:
  1. [FAIL] Component: Description
  2. [WARN] Component: Description

Run with --fix to apply automatic fixes.
```

## Standards Tracking Template

`standards_version` is `STANDARDS_VERSION=` from the detector, which reads it
from the top of `components.yaml`. Do not write another value: a tracked value
that differs makes the next run warn with `STANDARDS_VERSION_MISMATCH`
([Standards version](#standards-version)).

```yaml
# Standards Tracking
# Generated by /configure:all
standards_version: "<STANDARDS_VERSION>"
project_type: "<detected>"
last_configured: "<date>"

components:
  # one entry per component that was checked or fixed, e.g.
  pre-commit: "<STANDARDS_VERSION>"
  tests: "<STANDARDS_VERSION>"

# Date each component was last checked or fixed (YYYY-MM-DD). A check-only
# run updates it too: it records that the component was verified, not changed.
checked:
  pre-commit: "<date>"
  tests: "<date>"
  claude-plugins: "<date>"

# Documented deviations from standard
deviations: []
```

### Drift probe

`configure-plugin`'s SessionStart hook (`hooks/configure-drift-probe.sh`) reads
this file in every repo that has one and nudges, through the drift aggregator,
when:

| Finding | Condition | Points to |
|---------|-----------|-----------|
| `last_configured_stale` | `last_configured` older than the threshold | `/configure:status` |
| `components_stale` | a `checked:` date older than the threshold | `/configure:all --check-only` |
| `standards_undated` | neither `last_configured` nor `checked:` | `/configure:all --check-only` |
| `project_type_drift` | `project_type` does not match the detected stack (`node`, `typescript` and `frontend` all match a `package.json`) | `/configure:status` |
| `project_plugins_unconfigured` | `.claude/settings.json` missing or without `enabledPlugins` | `/configure:claude-plugins` |
| `project_plugins_missing` | a [policy](../../policy/repo-baseline.json) stack matches the repo root and one of its plugins has no key in `enabledPlugins`; an explicit `false` is an opt-out and is not reported | `/configure:claude-plugins` |

The threshold is 90 days; `CONFIGURE_DRIFT_STALE_DAYS` overrides it. The probe
only reports; it never edits a file. Without `.project-standards.yaml` it does
nothing, so a repo opts in by running `/configure:all` once.

## Fix Commands

When `--fix` is requested, re-run each component that reported WARN or FAIL
with `--fix` — e.g. a failing `COMPONENT=configure-tests` becomes
`/configure:tests --fix`. The component roster comes from the detector output
(`components.yaml`), never from a hardcoded list. Order, branching and merging:
[references/fix-phase.md](references/fix-phase.md).
