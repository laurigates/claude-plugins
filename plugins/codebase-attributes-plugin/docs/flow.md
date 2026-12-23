# Codebase Attributes Plugin Flow

```mermaid
flowchart TD
    SRC[Source code<br/>README, tests, CI,<br/>lockfiles, SCA config]
    SRC -->|run presence checks| COL["/attributes:collect<br/>(collector)"]

    COL -->|emit structured JSON| STORE[(Attribute data store<br/>id • category • severity<br/>description • source • actions)]

    STORE --> ROUTE["/attributes:route<br/>(router)"]
    ROUTE --> SEV{action target,<br/>by severity weight}

    SEV -->|security| SEC[security-audit agent]
    SEV -->|test_runner| TST[test agent]
    SEV -->|docs| DOC[docs agent]
    SEV -->|configure<br/>category=quality| QUAL["/configure:* skill<br/>(recommended)"]
    SEV -->|configure<br/>category=ci| CI[ci agent]

    STORE --> DASH["/attributes:dashboard<br/>(visualizer)<br/>render severity counts,<br/>top findings, remediation hints"]

    SEC & TST & DOC & QUAL & CI -->|remediation actions| OUT[Fixes / PRs / issues]
    DASH --> TERM[Terminal-style<br/>health overview]

    classDef router fill:#4a9eff,stroke:#1a6ecc,color:#fff
    classDef check fill:#8fbc8f,stroke:#556b55,color:#000
    classDef fix fill:#ffa500,stroke:#b37400,color:#000
    classDef store fill:#e8e8e8,stroke:#666,color:#000
    classDef prompt fill:#dda0dd,stroke:#8b5a8b,color:#000

    class COL,DASH check
    class ROUTE router
    class STORE store
    class SEC,TST,DOC,QUAL,CI fix
    class SEV prompt
```

## Legend

| Node style | Meaning |
|------------|---------|
| Blue | Router skill (`/attributes:route`) |
| Green | Read-only collector / visualizer skill |
| Orange | Downstream agent or skill that may mutate code |
| Grey | Shared attribute data store (JSON) |
| Purple | Routing decision (action target, ordered by severity) |

## Stage → Skill mapping

| Stage | Skill / Agent | Input | Output |
|-------|---------------|-------|--------|
| Collect | `/attributes:collect` | Source tree (README, tests, CI, lockfiles, linter config) | Attribute JSON: a list of `{id, category, severity, description, source, actions}` plus `scores` |
| Store | (in-memory / file artefact) | Collector output | Normalised attribute list consumed by router + dashboard |
| Route | `/attributes:route` | Attribute JSON | Agent delegations grouped by action `target`, highest severity weight first |
| Act | `security-audit`, `test`, `docs`, `ci` agents from `agents-plugin` | Routed attributes + remediation `actions` | Fixes, PRs, issues |
| Visualize | `/attributes:dashboard` | Attribute JSON | Terminal health dashboard grouped by category and severity |

## Data contract

Attributes flowing between stages carry:

- **File** — optional `file` path, when a finding concerns one file
- **Category** — `docs` · `tests` · `security` · `quality` · `ci`
- **Severity** — `critical` · `high` · `medium` · `low` · `info` (drives routing priority and dashboard colouring)
- **Actions** — array of `{type, target, args, auto_fixable}` entries, where `type` is `agent`, `skill` or `command`; the router uses `target` as its dispatch key

Integration: the [`git-repo-agent`](https://github.com/laurigates/git-repo-agent) Python tool emits the same JSON schema, so it can substitute for `/attributes:collect` without changing downstream stages.
