# Agents Plugin Flow

```mermaid
flowchart TD
    U[User / Workflow] -->|attribute data<br/>.claude/attributes.json| R[attribute-router<br/>load → filter → prioritize]

    R --> PRI{severity<br/>weights<br/>crit=4 high=3<br/>med=2 low=1}

    PRI -->|security<br/>critical/high| SEC[security-audit<br/>OWASP, CVEs]
    PRI -->|quality<br/>high+| REF[refactor<br/>SOLID, restructure]
    PRI -->|quality<br/>medium| REV[review<br/>code review]
    PRI -->|tests<br/>any| TST[test<br/>scaffold, run]
    PRI -->|performance<br/>any| PRF[performance<br/>profile, bench]
    PRI -->|docs<br/>any| DOC[docs<br/>fill gaps]
    PRI -->|ci<br/>any| CI[manual<br/>report CI gaps]

    SEC & REV & PRF --> SUM[Routing Summary<br/>addressed vs remaining]
    REF & TST & DOC & CI --> SUM

    classDef router fill:#4a9eff,stroke:#1a6ecc,color:#fff
    classDef check fill:#8fbc8f,stroke:#556b55,color:#000
    classDef fix fill:#ffa500,stroke:#b37400,color:#000
    classDef prompt fill:#dda0dd,stroke:#8b5a8b,color:#000

    class R router
    class SEC,REV,PRF check
    class REF,TST,DOC fix
    class PRI,CI prompt
```

## Legend

| Node style | Meaning |
|------------|---------|
| Blue | Router agent (`attribute-router`) |
| Green | Read-only analysis agent (audit, review, profile) |
| Orange | Write-capable agent (mutates code, tests, docs) |
| Purple | Severity / category decision point, or a finding left for the user |

## Category → Agent mapping

| Attribute category | Severity threshold | Agent | Role |
|--------------------|--------------------|-------|------|
| `security` | critical / high | `security-audit` | Analysis |
| `quality` | high+ | `refactor` | Write |
| `quality` | medium | `review` | Analysis |
| `tests` | any | `test` | Write |
| `performance` | any | `performance` | Analysis |
| `docs` | any | `docs` | Write |
| `ci` | any | none | Reported for manual setup |

The other agents (`debug`, `dependency-audit`, `ci`, `research`, `search-replace`,
`lean-reader`) are dispatched directly, not through the router.

Priority = sum of severity weights (critical=4, high=3, medium=2, low=1) across findings routed to each agent; higher totals run first.
