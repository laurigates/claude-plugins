---
id: ADR-0018
date: 2026-06-16
created: 2026-06-16
modified: 2026-11-28
status: Accepted
deciders: claude-plugins team
domain: architecture
relates-to:
  - ADR-0016
github-issues:
  - 3580  # STATUS=SKIP replaced by STATUS=OK + SKIPPED=true, see Amendment (2026-11-28)
---

# ADR-0018: Usage-Telemetry Scope for `health-plugin`

> **Accepted (2026-11-02):** in effect. `health-check --scope=usage` and `plugins/health-plugin/skills/health-check/scripts/check-usage.sh` implement this decision.

> **Amended in part (2026-11-28, issue #3580):** the insufficient-history path no
> longer emits `STATUS=SKIP`. It emits `STATUS=OK` with `SKIPPED=true` and
> `SKIP_REASON=insufficient_history: …`, because
> `.claude/rules/structured-script-output.md` allows only `OK`/`WARN`/`ERROR`.
> Passages that say `SKIP` are marked *(amended)*; the corrected contract is in
> the [Amendment](#amendment-2026-11-28--skip-maps-onto-the-canonical-status-set).

## Context

A comparison of [`ncoevoet/claude-markdown-health-check`](https://github.com/ncoevoet/claude-markdown-health-check)
against our `health-plugin` surfaced one capability class that the external
plugin has and we have **none** of: **usage telemetry**. Despite its name, that
plugin is a `.claude/` ecosystem auditor (a 26-phase analogue of our
`/health:check`). Most of its phases overlap what we already do — plugin /
settings / hooks / MCP integrity, skill description quality, the skill-listing
budget — and several things it *lacks* we already cover uniquely (`--scope=stack`
tech-fit, `--scope=runtime` `~/.claude.json` bloat, SessionStart smoke test,
marketplace enrollment, the `skill-argument-handling.md` 9-axis sweep, and the
`evaluate-plugin` cross-model delta).

The genuine gap is its history-mining phases: **dormant skills** (unused in
30+ days), **never-fired skills**, hook failure rates, per-session token trends,
and recurring permission denials. Every check `health-plugin` performs today is
**static** — it reads config and source on disk. None reads what actually
happened across sessions.

Two adjacent ideas from the same comparison are explicitly **out of scope** for
this ADR and recorded here so they are not silently dropped or re-litigated:

- **Auto-memory hygiene** — deliberately **not** adopted. This repo keeps
  auto-memory disabled in favour of a more deliberate session workflow
  (`session-plugin`); an auto-memory audit would imply an integration we have
  chosen not to run.
- **Command↔skill name collisions** — **not applicable**. This repo ships only
  skills (no slash-command files), so the collision class cannot occur.

A third borrow — **live thresholds** (re-fetching skill/memory limits from
Anthropic docs and caching) — is tracked separately; it is a freshness mechanism
for the *existing* static checks, not a telemetry source, and does not belong in
this ADR.

### What the telemetry actually is, and where it lives

Investigation of the local Claude Code data directory (this repo, 2026-06-16)
established the concrete, parseable source:

| Path | Contents | Useful for |
|---|---|---|
| `~/.claude/projects/<slug>/<session-id>.jsonl` | Per-session transcripts, JSONL | Skill / tool invocation counts, recency, denials |
| `~/.claude/sessions/` | Session metadata | Session enumeration, timestamps |
| `~/.claude.json` | Harness runtime state | Already audited by `--scope=runtime` |

Each transcript line is a typed event. A skill invocation appears as an
`assistant` event whose `message.content[]` holds a `tool_use` with
`.name == "Skill"` and `.input.skill` / `.input.command` naming the skill;
every other tool call appears the same way with its own `.name`. A `date`/recency
signal is available from the per-event timestamps and the file mtime. This is
enough to compute, with `jq` over the JSONL set:

- **Never-fired**: enabled skills (plugins enabled in `enabledPlugins` and
  installed for the project per `~/.claude/plugins/installed_plugins.json`,
  enumerated at each install record's `installPath` only) that appear in
  **zero** `tool_use name=="Skill"` events in the window.
- **Dormant**: skills whose most-recent invocation is older than N days.
- **Hot/cold ranking**: invocation counts per skill, per tool.

The same mechanism extends to **plugin agents**: a subagent dispatch is a
`tool_use` with `.name == "Agent"` (or the `"Task"` alias) and
`.input.subagent_type` naming the agent in `plugin:agent` form. Matched against
the installed agent inventory (`<plugin>/agents/<name>.md`), this yields
`AGENTS_NEVER_FIRED` / `AGENTS_DORMANT` alongside the skill rollups. Agents are
the harder blind spot — they are not auto-invoked from a description the way
skills are, but are chosen explicitly by an orchestrator, so a never-fired agent
is a signal that the orchestrator never reaches for it (discoverability, or
genuine redundancy with a skill).

### The constraint the data imposes

The investigation also surfaced the load-bearing design constraint: this data is
**local and long-lived**, not portable. The remote/web sandbox clones a fresh
project directory per session, so `~/.claude/projects/<slug>/` held exactly **one**
transcript and **no history** here. A usage scope is therefore only meaningful in
a long-running **local** install; in a remote session it must degrade cleanly to
`STATUS=SKIP` / "insufficient history" *(amended: now `STATUS=OK` +
`SKIPPED=true`)* rather than reporting every skill as "never fired". This is the same local-leaning, read-only shape the existing
`--scope=runtime` audit already adopts for `~/.claude.json`.

## Decision

**Add a read-only `--scope=usage` to `/health:check`, backed by a single
deterministic script (`check-usage.sh`) that mines `~/.claude/projects/*/*.jsonl`
for skill/tool invocation recency and emits the repo's standard structured
output. It is local-leaning and degrades to `SKIP` *(amended: `STATUS=OK` +
`SKIPPED=true`)* when history is insufficient. It is read-only — there is no `--fix` path (consistent with
`--scope=runtime`).**

The skill-listing-budget *sum* check and reference-graph cycle/orphan detection
(the other two borrows worth doing) are **deferred to follow-up work**, not
folded into this scope — the budget sum belongs with the static
agentic/description checks, and graph analysis is a distinct concern.

### Why a new scope, not a new plugin or a phase monolith

The external plugin packs all 26 phases into one ~440-line command — exactly the
phase-based-narration shape `.claude/rules/skill-execution-structure.md` warns
against, and one that `skill-quality.md` would flag as oversized. Our router +
scoped-skill architecture already has the right seam: `--scope=usage` slots
beside `registry`/`stack`/`agentic`/`runtime`, reuses the existing report
aggregation, and keeps the heavy `jq` in a script per ADR-0016
(deterministic-script-extraction).

### Script contract (`check-usage.sh`)

Follows `.claude/rules/structured-script-output.md` and `shell-scripting.md`:

```
=== USAGE TELEMETRY ===
JQ_AVAILABLE=true
HISTORY_AVAILABLE=true
WINDOW_DAYS=30
TRANSCRIPTS_SCANNED=412
SKILLS_ENABLED=210
SKILLS_FIRED=63
SKILLS_NEVER_FIRED=147
SKILLS_DORMANT=12
AGENTS_ENABLED=20
AGENTS_FIRED=12
AGENTS_NEVER_FIRED=8
AGENTS_DORMANT=0
SCHEMA_DRIFT_SUSPECTED=false
INVENTORY_SOURCE=registry
PLUGINS_ENABLED=48
STATUS=WARN
REASON=never_fired: enabled skills with zero invocations in window (use --verbose to list) (+2 more)
ISSUE_COUNT=3
ISSUES:
  - SEVERITY=WARN TYPE=never_fired COUNT=147 MSG=enabled skills with zero invocations in window (use --verbose to list)
  - SEVERITY=WARN TYPE=dormant COUNT=12 MSG=skills not invoked in 30+ days (use --verbose to list)
  - SEVERITY=WARN TYPE=agent_never_fired COUNT=8 MSG=installed plugin agents never spawned in history (use --verbose to list)
=== END USAGE TELEMETRY ===
```

| Behaviour | Rule |
|---|---|
| Flags | `--home-dir`, `--project-dir`, `--window-days N` (default 30), `--plugins-dir <path>`, `--skills-dir <path>`, `--min-transcripts N`, `--verbose` |
| Inventory | Registry by default (`INVENTORY_SOURCE=registry`): the install record that applies to `--project-dir`, dropped when `enabledPlugins` sets it `false`; `--skills-dir` is the legacy filesystem scan, deduplicated by name |
| Matching | Exact on `<plugin>:<name>`, the bare name, and `<ns>:<name>` / `<ns>:<rest>`; no substring matching |
| Empty / no history | `HISTORY_AVAILABLE=false`, `SKIPPED=true`, `SKIP_REASON=insufficient_history: …`, `STATUS=OK`, `ISSUE_COUNT=0`, exit 0 — never report all-never-fired on a fresh clone *(amended; was `STATUS=SKIP`)* |
| Remote sandbox | Same skip path triggers naturally (fresh clone → 1 transcript) — no `CLAUDE_CODE_REMOTE` branch needed, but documented |
| Parallel-safe | `jq` over the JSONL set returns `[]`/0 and exits 0 on empty (`.claude/rules/parallel-safe-queries.md`) |
| Read-only | No `--fix`; "never-fired" is **advisory** (a skill can be correct and rarely needed) |
| Worktree prune | `find` excludes `*/.claude/worktrees/*` (the #1492 / #1548 prune class) |

### Interpreting "never-fired" honestly

A never-fired skill is **not** automatically dead weight — many skills are
correct-but-rarely-needed (recovery, migration, incident). The report frames the
list as *candidates for review* (description quality, discoverability, or
consolidation per `skill-consolidation.md`), never as an automated delete list.
This mirrors how `--scope=runtime` only *suggests* `jq` cleanups.

## Consequences

### Positive

- **Closes the one real capability gap** versus the external plugin, using our
  existing router seam and structured-output convention rather than a monolith.
- **Feeds existing workflows** — the never-fired / dormant lists are direct input
  to `skill-consolidation.md` reviews and to description-quality audits
  (`audit-skill-descriptions.py`).
- **Read-only and local-leaning** — no new write surface, no portability claim it
  cannot keep.

### Negative

- **Local-only value** — near-useless in remote/web sessions (degrades to a skip, `SKIPPED=true`);
  the headline feature only earns its keep on a long-running local install.
- **Transcript-format coupling** — keys off the JSONL `tool_use name=="Skill"`
  shape, which is an undocumented harness internal that can change between Claude
  Code versions. Needs a format-sentinel and a `reviewed:` cadence.

### Risks

| Risk | Mitigation |
|------|------------|
| Transcript schema drifts; parser silently returns zero | Format sentinel: if `TRANSCRIPTS_SCANNED>0` but **all** tool counts are 0, emit `STATUS=WARN TYPE=schema_drift` instead of "all never-fired" |
| "Never-fired" misread as "delete me" | Report frames it as review candidates; no `--fix` path |
| Auto-invoked (non-`/`) skills not captured if they register differently | Pilot validates capture against a known-invoked skill before trusting counts; documented as a known limitation if partial |
| `jq` over hundreds of transcripts is slow | One batched `stat` plus a parallel `jq -R` stream joined by one `awk` (1,634 transcripts: 117 s before the change, 16–22 s after, measured 2026-11-10 on one machine); worktree clones pruned |
| A recursive scan of the plugin cache counts every cached version and disabled plugins (5,756 enabled skills reported against 456 actually enabled, measured 2026-11-10) | Inventory from `installed_plugins.json` + `enabledPlugins`; regression cases 8–15 in `test-check-usage.sh` |

## Amendment (2026-11-28) — SKIP maps onto the canonical status set

Issue #3580 found that `STATUS=SKIP` broke the structured-output contract this ADR
cites: `.claude/rules/structured-script-output.md` allows `OK`, `WARN` and `ERROR`
only, and a rollup keyed on those three reads `SKIP` as unknown. Lauri chose on
2026-11-21 to map onto the canonical set rather than extend the contract. The
insufficient-history path now emits:

```
HISTORY_AVAILABLE=false
SKIPPED=true
SKIP_REASON=insufficient_history: fewer than 2 session transcripts under … (… skipped)
STATUS=OK
ISSUE_COUNT=0
```

| Key | Meaning |
|---|---|
| `SKIPPED=true` / `SKIPPED=false` | Whether the audit ran. A rollup shows "skipped" when it reads `SKIPPED=true`, not from `STATUS` |
| `SKIP_REASON=` | `<TYPE>: <text>`, at most 160 characters of text. Not `REASON=`, which the contract reserves for `WARN`/`ERROR` and `check-structured-output-contract.sh --validate` rejects on `OK` |

The former `SEVERITY=INFO TYPE=insufficient_history` row under `ISSUES:` is
dropped, so `ISSUE_COUNT=0` equals the rows. In the same change the
`window_exceeds_retention` INFO row is counted in `ISSUE_COUNT` and in the
`REASON=` ` (+N more)` tail, and the script reports `STATUS=ERROR
TYPE=bash_too_old` under bash older than 4.3 instead of stopping at
`declare -A` with no `STATUS=` line.

### Follow-up (explicitly not in this ADR)

1. **Skill-listing-budget sum check** — tally `(name+description)/4 + ~35` tokens
   across enabled skills against `skillListingBudgetFraction × context`; belongs
   with the static agentic/description checks, not usage telemetry.
2. **Reference-graph cycle/orphan detection** across `REFERENCE.md` / cross-links.
3. **Live thresholds** freshness mechanism for the static limits.

## References

- `ncoevoet/claude-markdown-health-check` — the external plugin that prompted the comparison
- `.claude/rules/structured-script-output.md` — `=== SECTION ===` / `STATUS=` / `ISSUE_COUNT=` contract
- `.claude/rules/parallel-safe-queries.md` — empty-result exit-0 requirement
- `.claude/rules/shell-scripting.md` — safe shell patterns, `--home-dir`/`--project-dir` flags
- `.claude/rules/skill-consolidation.md` — the review workflow the never-fired list feeds
- `.claude/rules/regression-testing.md` — the pilot's required guard (schema-drift sentinel)
- `plugins/health-plugin/skills/health-check/SKILL.md` — the router this scope slots into
- `plugins/health-plugin/skills/health-check/scripts/check-runtime.sh` — the read-only, local-leaning sibling this mirrors
- [ADR-0016: Extract Deterministic Skill Procedure into Structured-Output Scripts](0016-deterministic-script-extraction-for-token-efficiency.md)
