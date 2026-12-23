# Blueprint (constrained dogfooding)

This directory contains [Blueprint Development](https://github.com/laurigates/claude-plugins/tree/main/plugins/blueprint-plugin) state for `claude-plugins` — the **source repo** for `blueprint-plugin` itself. Blueprint is initialised here in a deliberately constrained mode so the maintainer can dogfood the read-leaning workflows without the destructive automations colliding with this repo's hand-written governance content.

## Why constrained?

`claude-plugins` is the upstream of `blueprint-plugin`. That makes naïve use of the derive/generate tasks dangerous:

- **`derive-plans`** (which now subsumes the former `derive-prd` / `derive-adr`) mines git history and `README.md` to invent PRDs/ADRs/PRPs. Here, git history is dominated by plugin-feature commits (`feat(blueprint-plugin): ...`) and 39 `plugins/*-plugin/SKILL.md` files look like requirements documents to a naïve scanner. Synthesised PRDs would treat plugin work as project requirements.
- **`derive-rules` / `generate-rules`** write into `.claude/rules/`, which holds hand-curated rules (the source of truth for plugin conventions, shared with every marketplace user). `derive-rules` can overwrite one by hash comparison, and any generated rule would compete with the hand-written ones for always-loaded context (`.claude/rules/context-engineering.md`).
- **`claude-md`** offers a "regenerate completely" option that would discard 230+ lines of hand-curated convention guidance in `CLAUDE.md` if accepted by mistake.

The constrained posture disables all of the above. It keeps the workflows that genuinely add value across the ADRs, PRDs and PRPs in `docs/`.

## Enabled vs disabled tasks

See `manifest.json#task_registry` (each disabled task carries a `context.disabled_reason`).

| Task | Enabled | Why |
|------|---------|-----|
| `adr-validate` | ✓ | Detects orphans, broken `supersedes` chains, and missing domain tags across the ADRs in `docs/adrs/` |
| `sync-ids` | ✓ | Reconciles document ID frontmatter; **always run with `--dry-run` first**. The deterministic id-registry *sweep* (never assigns IDs) additionally has `auto_run: true` — see Automation below |
| `feature-tracker-sync` | ✓ | Read-leaning sync against `TODO.md` (no tracker enabled yet) |
| `story-audit` | ✓ | Read-only audit: capability map ↔ PRD stories ↔ tests, tier-ranked. Writes one dated artifact under `docs/blueprint/audits/` |
| `story-reconcile` | ✓ | Phase 2 of story-audit. Mutates PRDs only (idempotent inline markers + wholesale `## Known Drift` section); confirms each PRD before writing |
| `derive-plans` | ✗ | Would invent PRDs/ADRs from plugin-feature commits; conflicts with hand-authored `docs/plans/`. Subsumes the former `derive-prd`/`derive-adr`. |
| `derive-rules` | ✗ | Could overwrite the hand-written rules |
| `generate-rules` | ✗ | The rules are hand-curated governance; generated rules would compete with them for always-loaded context. The output-path blocker ([#1043](https://github.com/laurigates/claude-plugins/issues/1043)) is gone, and the task stays off by decision ([#2841](https://github.com/laurigates/claude-plugins/issues/2841)) |
| `claude-md` | ✗ | "Regenerate completely" prompt is too easy to mis-click |
| `curate-docs` | ✗ | Writes generated rules into `.claude/rules/`; same always-loaded-context reason as `generate-rules` |

## Automation (autonomy level 1)

The manifest carries an `automation` block (format 3.4.0, ADR-0020) pinned at
**level 1 — ambient bookkeeping**: the SessionStart probe may execute
*deterministic* due tasks (currently only the `sync-ids` id-registry sweep,
which registers existing document IDs and never assigns new ones) and surfaces
due agent-judgment tasks as drift findings. Levels 2–3 (quiet autopilot,
scheduled pipeline) stay off here — this repo is the plugin's upstream, and the
constrained-dogfooding rationale in "Why constrained?" applies doubly to
autonomous agent execution. `enabled: false` tasks never run at any level, and
`BLUEPRINT_AUTORUN_DISABLE=1` switches the whole rail off locally.

## Directory structure

```
docs/blueprint/
├── README.md            # This file
├── manifest.json        # Constrained task_registry — see top-level CLAUDE.md
├── work-orders/         # Gitignored; per-task scratch
│   ├── completed/
│   └── archived/
└── audits/              # Dated story-audit artifacts (one file per run)
```

Curated AI context lives in `.claude/rules/` (hand-written here); the former `ai_docs/` store was removed after sitting empty across every repo — see `/blueprint:curate-docs`, which now targets rules.

## Related locations

| Location | Content |
|----------|---------|
| `docs/prds/` | Product Requirements Documents (hand-authored) |
| `docs/adrs/` | Architecture Decision Records (hand-authored) |
| `docs/prps/` | Product Requirement Prompts (hand-authored) |
| `docs/plans/` | Hand-authored plans (do not confuse with blueprint PRPs) |
| `.claude/rules/` | Hand-written rules — **never** auto-generated into this directory |

## Commit-scope convention

| Scope | Effect | Use for |
|-------|--------|---------|
| `chore(blueprint): …` | No version bump | Manifest bookkeeping, sync runs, ID assignments |
| `feat(blueprint-plugin): …` | Minor version bump on `blueprint-plugin` | Skill changes inside `plugins/blueprint-plugin/` |
| `fix(blueprint-plugin): …` | Patch version bump | Bug fixes inside `plugins/blueprint-plugin/` |

The `blueprint` scope exists to keep dogfooding commits legible in the changelog — it is **not** what stops them publishing the plugin. release-please routes a commit to every package whose directory it touches, regardless of scope (`.claude/rules/conventional-commits.md`). What actually protects the plugin is the `chore` **type** (no bump) plus keeping these edits under `docs/blueprint/`. A `fix(blueprint): …` touching a file inside `plugins/blueprint-plugin/` **would** publish.

## Re-enabling tasks

Before flipping any disabled task to `enabled: true`:

1. Read the `context.disabled_reason` in `manifest.json`.
2. Confirm the underlying concern has been addressed (e.g. `generate-rules` stays off while `.claude/rules/` is hand-curated governance).
3. Open a PR with the manifest change separately from any other work, so the rationale lives in one commit.

## Learn more

- [Blueprint Plugin Documentation](https://github.com/laurigates/claude-plugins/tree/main/plugins/blueprint-plugin)
- [ADR-0005: Blueprint Development Methodology](../adrs/0005-blueprint-development-methodology.md)
- [ADR-0011: Blueprint State in docs/ Directory](../adrs/0011-blueprint-state-in-docs-directory.md)
