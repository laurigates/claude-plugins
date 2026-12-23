# Architecture Decision Records

This directory contains Architecture Decision Records (ADRs) documenting significant technical and architectural choices for the claude-plugins repository.

## Purpose

ADRs capture important architectural decisions along with their context, rationale, and consequences. They help current and future maintainers understand why the repository is structured the way it is.

## Background

This repository was created by migrating Claude Code plugin configurations from [laurigates/dotfiles](https://github.com/laurigates/dotfiles) to a standalone, shareable repository. Many architectural decisions were inherited or evolved from that migration, while others were made specifically for the plugin ecosystem.

## ADR Index

| ID | Title | Status | Date |
|----|-------|--------|------|
| [0001](0001-plugin-based-architecture.md) | Plugin-Based Architecture | Accepted | 2024-12 |
| [0002](0002-domain-driven-plugin-organization.md) | Domain-Driven Plugin Organization | Accepted | 2024-12 |
| [0003](0003-auto-discovery-component-pattern.md) | Auto-Discovery Component Pattern | Accepted | 2024-12 |
| [0004](0004-marketplace-registry-model.md) | Marketplace Registry Model | Accepted | 2024-12 |
| [0005](0005-blueprint-development-methodology.md) | Blueprint Development Methodology | Accepted | 2024-12 |
| [0006](0006-project-standards-enforcement.md) | Project Standards Enforcement | Accepted | 2024-12 |
| [0007](0007-namespace-based-command-organization.md) | Namespace-Based Command Organization | Superseded by ADR-0026 | 2024-12 |
| [0008](0008-semantic-versioning-with-manifest.md) | Semantic Versioning with Manifest | Accepted | 2024-12 |
| [0009](0009-task-focused-agent-consolidation.md) | Task-Focused Agent Consolidation | Accepted | 2024-12 |
| [0010](0010-proactive-document-detection.md) | Proactive Document Detection | Accepted | 2026-01 |
| [0011](0011-blueprint-state-in-docs-directory.md) | Blueprint State in docs/ Directory | Accepted | 2026-01 |
| [0012](0012-blog-plugin-for-project-documentation.md) | Blog Plugin for Project Documentation | Accepted | 2026-01 |
| [0013](0013-project-and-blueprint-plugin-separation.md) | Project and Blueprint Plugin Separation | Accepted | 2026-01 |
| [0014](0014-reusable-workflows-in-repository.md) | Reusable GitHub Workflows in Plugin Repository | Superseded (moved to laurigates/.github, #908) | 2026-01 |
| [0015](0015-agent-teams-adoption.md) | Adopt Agent Teams and Deprecate Manual Orchestration | Accepted | 2026-02 |
| [0016](0016-deterministic-script-extraction-for-token-efficiency.md) | Extract Deterministic Skill Procedure into Structured-Output Scripts | Accepted | 2026-06 |
| [0017](0017-hook-based-behavioral-cues-for-plugin-utilization.md) | Hook-Based Behavioral Cues for Multi-Plugin Utilization | Accepted | 2026-06 |
| [0018](0018-health-usage-scope-from-session-telemetry.md) | Usage-Telemetry Scope for health-plugin | Accepted | 2026-06 |
| [0019](0019-skill-dry-via-library-templating-rejected.md) | Reject Shared-Library / @-Imports / Build-Time Templating for Skill DRY | Accepted | 2026-06 |
| [0020](0020-blueprint-autonomy-levels.md) | Blueprint Autonomy Levels — Ambient Operations via a Manifest-Gated Level Model | Accepted | 2026-07 |
| [0021](0021-open-knowledge-format-mapping-not-adopted.md) | Do Not Adopt the Open Knowledge Format (OKF) for Skills; Record Substrate Convergence | Accepted | 2026-07 |
| [0022](0022-adapter-over-export-for-foreign-harnesses.md) | Adapter over Export — Runtime Skill Discovery for Foreign Harnesses | Accepted | 2026-07 |
| [0023](0023-adr-required-sections-narrowed.md) | ADR Required Sections Narrowed to Context, Decision, Consequences | Accepted | 2026-09 |
| [0024](0024-blueprint-work-order-model-invocable.md) | Make `/blueprint:work-order` and `/blueprint:prp-execute` Model-Invocable (partially supersedes 0020) | Accepted | 2026-10 |
| [0025](0025-visibility-gated-public-leak-nudge.md) | Gate Public-Repo Leaks at the Write, Keyed on the Destination's Visibility | Accepted | 2026-10 |
| [0026](0026-commands-migrated-to-skills.md) | Commands Migrated to Skills (supersedes 0007, partially 0003) | Accepted | 2026-02 |
| [0027](0027-id-registry-single-engine.md) | One Engine for the Blueprint ID Registry; Deterministic Tasks Keep No Run State | Accepted | 2026-11 |

## Categories

### Core Architecture
- ADR-0001: Plugin-Based Architecture
- ADR-0002: Domain-Driven Plugin Organization
- ADR-0003: Auto-Discovery Component Pattern (commands/ parts superseded by ADR-0026)
- ADR-0004: Marketplace Registry Model

### Development Methodology
- ADR-0005: Blueprint Development Methodology
- ADR-0006: Project Standards Enforcement

### Organization & Versioning
- ADR-0007: Namespace-Based Command Organization (Superseded by ADR-0026)
- ADR-0008: Semantic Versioning with Manifest
- ADR-0009: Task-Focused Agent Consolidation
- ADR-0013: Project and Blueprint Plugin Separation
- ADR-0026: Commands Migrated to Skills

### Documentation & Automation
- ADR-0010: Proactive Document Detection
- ADR-0011: Blueprint State in docs/ Directory
- ADR-0012: Blog Plugin for Project Documentation
- ADR-0020: Blueprint Autonomy Levels (partially superseded by ADR-0024)
- ADR-0024: Make `/blueprint:work-order` and `/blueprint:prp-execute` Model-Invocable
- ADR-0027: One Engine for the Blueprint ID Registry; Deterministic Tasks Keep No Run State

### CI/CD & Infrastructure
- ADR-0014: Reusable GitHub Workflows in Plugin Repository (Superseded)

### Architecture Evolution
- ADR-0015: Adopt Agent Teams and Deprecate Manual Orchestration
- ADR-0021: Do Not Adopt the Open Knowledge Format (OKF) for Skills
- ADR-0022: Adapter over Export — Runtime Skill Discovery for Foreign Harnesses
- ADR-0023: ADR Required Sections Narrowed to Context, Decision, Consequences

### Performance & Optimization
- ADR-0016: Extract Deterministic Skill Procedure into Structured-Output Scripts
- ADR-0017: Hook-Based Behavioral Cues for Multi-Plugin Utilization
- ADR-0018: Usage-Telemetry Scope for health-plugin
- ADR-0019: Reject Shared-Library / @-Imports / Build-Time Templating for Skill DRY
- ADR-0025: Gate Public-Repo Leaks at the Write, Keyed on the Destination's Visibility

## ADR Format

Each ADR starts with YAML frontmatter and carries three required sections. The
single source of truth is `plugins/blueprint-plugin/schemas/adr.schema.json`, which the
blueprint `validate-frontmatter.sh` hook checks on every write;
[ADR-0023](0023-adr-required-sections-narrowed.md) set the required sections.

```markdown
---
id: ADR-NNNN
title: "ADR-NNNN: Title"
status: Proposed        # Draft | Proposed | Accepted | Rejected | Withdrawn | Superseded | Deprecated
created: YYYY-MM-DD
modified: YYYY-MM-DD
deciders: claude-plugins team
domain: architecture    # kebab-case category used for conflict detection
supersedes: ADR-NNNN    # optional; the target carries the reciprocal superseded-by
relates-to:
  - ADR-NNNN
github-issues:
  - NNNN
---

# ADR-NNNN: Title

## Context
The issue motivating this decision and any relevant context.

## Decision
The change being proposed or made.

## Consequences
What becomes easier or harder as a result of this decision.
```

`## Options Considered` and `## Related ADRs` are recommended where the
deliberation or the links exist, but not required. A superseded ADR sets
`status: Superseded` and `superseded-by: ADR-NNNN`, and gets a one-line banner
under its title naming the replacement.

## Related ADRs

The [laurigates/dotfiles](https://github.com/laurigates/dotfiles) repository contains additional ADRs that provide context for many decisions inherited by this repository:

- ADR-0003: Skill Activation via Trigger Keywords
- ADR-0004: Subagent-First Delegation Strategy
- ADR-0005: Namespace-Based Command Organization
- ADR-0006: Documentation-First Development
- ADR-0007: Layered Knowledge Distribution

## Adding New ADRs

1. Create a new file with the next sequential number: `NNNN-kebab-case-title.md`
2. Follow the template in [ADR Format](#adr-format)
3. Update the index table in this README
4. Consider cross-references to related decisions
