# blueprint-derive-plans REFERENCE

Reference material for git analysis patterns, document templates, and detailed implementation guidance.

## Git Analysis Patterns

### Git Quality Scoring

Determine quality score based on conventional commit percentage:

| Conventional % | Score | Quality |
|---|---|---|
| 80%+ | 9-10 | Excellent |
| 50-79% | 6-8 | Good |
| 20-49% | 4-5 | Fair |
| <20% | 1-3 | Poor (graceful degradation) |

### Commit Scope Extraction

```bash
# Extract feature boundaries from conventional commit scopes
git log --format="%s" {scope} | sed -nE 's/^[a-z]+\(([^)]+)\)!?:.*/\1/p' | \
  sort | uniq -c | sort -rn | head -20
```

For each scope with 3+ commits, record:
- Feature name (scope value)
- Commit count
- Date range (first to last commit)
- Commit types distribution (feat/fix/refactor)

### Architecture Decision Detection

```bash
# Technology migrations
git log --oneline --format="%s" {scope} | \
  grep -iE "(migrate|switch|replace|upgrade|adopt|move from|move to)" | head -20

# Major dependency changes
git log --oneline --format="%s" {scope} | \
  grep -iE "(add|install|introduce|integrate|remove|drop) .*(library|framework|package|dependency|database|orm)" | head -20

# Breaking changes
git log --oneline --format="%s" {scope} | grep -E "^[a-z]+(\([^)]+\))?!:" | head -20
git log --format="%B" {scope} | grep -iB5 "BREAKING CHANGE:" | head -30
```

For each identified decision, record:
- What changed (from commit message)
- When (commit date)
- Commit SHA (for reference)
- Confidence: High if explicit, Medium if inferred

### Issue References

```bash
# Find issue references
git log --oneline --format="%s %b" {scope} | \
  grep -oE "(Fixes|Closes|Resolves|Refs|Related to) #[0-9]+" | \
  sort | uniq -c | sort -rn | head -30
```

Map issues to features where possible.

### Release Boundary Detection

```bash
# Find release tags and commits between them
git tag -l | grep -E "^v?[0-9]+\.[0-9]+" | head -20

# Get commits between two releases
git log --oneline {tag1}..{tag2} | head -10
```

## Document Templates

### PRD Template

The frontmatter passes `schemas/prd.schema.json`, whose status enum is `Draft`,
`Proposed`, `Active`, `Completed`, `Deprecated`. `Active` suits a PRD for
features that already ship.

```markdown
---
id: PRD-{NNN}
title: "{Project Name}"
status: Active
created: {YYYY-MM-DD}
modified: {YYYY-MM-DD}
relates-to: []
github-issues: []
---

# {Project Name} - Product Requirements Document

Retroactive: generated from history.

**Version**: {latest_tag or "1.0"}
**Import Confidence**: {overall_score}/10

## Executive Summary

### Problem Statement
{Extracted from README or user input}
<!-- confidence: {score}/10 - {source} -->

### Proposed Solution
{Project description from README/analysis}
<!-- confidence: {score}/10 - {source} -->

### Business Impact
{Inferred or from user input}
<!-- confidence: {score}/10 - {source} -->

## Stakeholders & Personas

{From user input or marked as "Needs clarification"}

### Stakeholder Matrix

Depth scales with the stakeholder answer from Step 6 (solo → simplified;
larger org / OSS → full matrix):

| Role | Name / Team | Responsibility | Contact |
|------|-------------|----------------|---------|
| {Owner} | {name/team} | {what they decide} | {channel} |
| {Maintainer} | {name/team} | {what they own} | {channel} |
| {Consumer} | {name/team} | {how they use it} | {channel} |

### User Personas

#### Primary: {Persona from user input}
- **Description**: {description}
- **Needs**: {needs}
- **Goals**: {goals}

## Functional Requirements

### Core Features

| ID | Feature | Description | Priority | Source |
|----|---------|-------------|----------|--------|
| FR-001 | {feature} | {from commits/code} | {P0/P1/P2} | git: {scope}, {commit_count} commits |
| FR-002 | {feature} | {description} | {priority} | git: {scope} |

### Feature Details

#### FR-001: {Feature Name}
- **Commits**: {first_sha}..{last_sha} ({date_range})
- **Related issues**: {issue_refs}
- **Key files**: {main_files}

## Non-Functional Requirements

### Performance
{Inferred from dependencies or marked as "Needs input"}

### Security
{Inferred from auth-related code or marked as "Needs input"}

### Compatibility
{From package.json engines, tsconfig target, etc.}

## Technical Considerations

### Architecture
{From Explore agent analysis}

### Tech Stack
{From dependency analysis}
- Language: {language}
- Framework: {framework}
- Testing: {test_framework}
- Database: {database if detected}

### Dependencies
{Key dependencies from manifest}

## Success Metrics

| Metric | Baseline | Target | Measurement |
|--------|----------|--------|-------------|
| {metric} | {current} | {target} | {how} |

<!-- Most metrics need user input for established projects -->

## Scope

### In Scope
{Inferred from implemented features}

### Out of Scope
{Marked as "Needs user input"}

## Timeline & Phases

### Current Phase: {Inferred from git activity}

### History
| Phase | Focus | Dates | Status |
|-------|-------|-------|--------|
| Initial Development | Core features | {first_commit} - {tag_v1} | Complete |
| {Phase 2} | {inferred} | {dates} | {status} |

---

## Import Metadata

**Generated by**: /blueprint:derive-plans
**Analysis date**: {date}
**Commits analyzed**: {count}
**Date range**: {first_commit_date} to {last_commit_date}
**Git quality score**: {score}/10

### Confidence Summary
| Section | Confidence | Notes |
|---------|------------|-------|
| Executive Summary | {score}/10 | {notes} |
| Features | {score}/10 | {notes} |
| Technical | {score}/10 | {notes} |
| Non-Functional | {score}/10 | {notes} |

### Sections Needing Review
- {list sections with low confidence}
```

### ADR Template

Start every generated ADR from blueprint-plugin's five-section template,
[templates/adr-template.md](../../templates/adr-template.md): Context, Decision,
Consequences, Options Considered, Related ADRs. Its frontmatter passes
`schemas/adr.schema.json`, which requires the first three sections and leaves
the last two optional (ADR-0023). The template is what gives a new ADR the
optional pair; no validator checks for them. A retroactive ADR fills it like
this (`status: Accepted`, because the schema's status enum has no
"Retroactive" value):

```markdown
---
id: ADR-{number}
status: Accepted
created: {commit_date}
modified: {today}
domain: {domain}
---

# ADR-{number}: {Decision Title}

Retroactive: identified from git history. **Confidence**: {score}/10

## Context

{Inferred from pre-change state or user input}
<!-- This decision was identified from git history. Original context may need clarification. -->

## Decision

"{Current choice}" because {user-provided rationale or "rationale needs documentation"}.

## Consequences

### Positive

- {inferred benefit from implementation}

### Negative

- {known tradeoff or limitation, if any}

## Options Considered

1. **{Current choice}** - The implemented solution
2. **{Alternative 1}** - Common alternative for this type of decision (inferred)
3. **{Alternative 2}** - Another common alternative (inferred)

## Related ADRs

- {ADRs in the same domain, or "None"}

## Evidence

- **Commit**: {sha} - "{commit_message}"
- **Date**: {date}
- **Files changed**: {key files}

---

*Retroactively generated from git history via /blueprint:derive-plans*
*Original commit: {sha} on {date}*
```

### ADR Index

`docs/adrs/README.md` starts from blueprint-plugin's `templates/adr-readme.md`
(lifecycle, listing command, "Proposed ADRs" backlog). `/blueprint:adr-validate`
then adds the index table in a marked block and keeps it current.

### PRP Template

The frontmatter passes `schemas/prp.schema.json`, and the six `## ` headings are
the ones `/blueprint:prp-execute` requires. `confidence` is a whole number; a
suggested PRP usually scores under 7, which keeps it from being executed before
`/blueprint:prp-create` fills it in.

```markdown
---
id: PRP-{NNN}
status: draft
created: {YYYY-MM-DD}
modified: {YYYY-MM-DD}
reviewed: {YYYY-MM-DD}
confidence: {score}/10
domain: {domain}
implements:
  - PRD-{NNN}
relates-to: []
github-issues: []
---

# PRP: {Feature/Task Name}

**Source**: {TODO|Issue|Analysis}

## Context Framing

### Goal

{Extracted from TODO comment, issue title, or analysis}

### Why

{Inferred from context or marked as "Needs clarification"}

### Source Reference

**Origin**: {source_type}
- Location: `{file}:{line}` or Issue #{number}
- Text: "{original_text}"

## AI Documentation

### Codebase Intelligence

{From Explore agent - related code, patterns to follow}

### Known Gotchas

| Gotcha | Impact | Mitigation |
|--------|--------|------------|
| {identified concern} | {impact} | {suggested approach} |

## Implementation Blueprint

{Basic outline based on similar features in codebase}

## Test Strategy

{Template based on project testing patterns}

- Unit tests: {what to test}
- Integration tests: {if applicable}

## Validation Gates

{Lint, type-check and test commands detected in the project}

## Success Criteria

- [ ] {Testable condition, or "Needs clarification"}

---

*Suggested future work identified via /blueprint:derive-plans*
*Requires prioritization and detailed planning before execution*
```

## Manifest Update Format

```json
{
  "updated_at": "{ISO timestamp}",
  "structure": {
    "has_prds": true,
    "has_adrs": true,
    "has_prps": true
  }
}
```

Set only these keys and leave `format_version` as it is. The import's commit
counts go to the task registry ([Task Registry Update](#task-registry-update)) and each document's metadata to its own
frontmatter, from which `id_registry` is reconciled. The manifest schema is
closed: an extra top-level key such as `import_metadata` or
`generated_artifacts` makes the manifest invalid.

## Task Registry Update

Step 9 updates the task registry entry in `docs/blueprint/manifest.json`. Replace the two `0`s with the commits analyzed and the documents generated:

```bash
jq --arg now "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  --arg sha "$(git rev-parse HEAD 2>/dev/null)" \
  --argjson analyzed 0 \
  --argjson created 0 \
  '.task_registry["derive-plans"].last_completed_at = $now |
   .task_registry["derive-plans"].last_result = "success" |
   .task_registry["derive-plans"].context.commits_analyzed_up_to = $sha |
   .task_registry["derive-plans"].context.commits_analyzed_count = $analyzed |
   .task_registry["derive-plans"].stats.items_processed = $analyzed |
   .task_registry["derive-plans"].stats.items_created = $created' \
  docs/blueprint/manifest.json > docs/blueprint/manifest.json.tmp && mv docs/blueprint/manifest.json.tmp docs/blueprint/manifest.json
```

## Summary Report Format

The Step 9 summary report shows:
   - Commits analyzed with date range
   - Git quality score
   - Documents generated (PRD, ADR count, PRP count)
   - Sections needing review (confidence < 7)
   - Recommended next steps

```
Blueprint Import Complete!

**Analysis Summary**
- Commits analyzed: {N} ({date_range})
- Conventional commits: {percentage}%
- Git quality score: {score}/10

**Documents Generated**

PRD: docs/prds/project-overview.md (confidence: {score}/10)
   - Features documented: {N}
   - User clarifications incorporated: {N}

ADRs: {N} decisions documented
   - 0001-{title}.md (confidence: {score}/10)
   - 0002-{title}.md (confidence: {score}/10)
   ...

PRPs: {N} future work items suggested
   - docs/prps/{name}.md (from TODOs)
   - docs/prps/{name}.md (from issues)
   ...

**Needs Review**
{List sections/documents with confidence < 7}

**Next Steps**
1. Review documents marked "needs clarification"
2. Run `/blueprint:generate-rules` to create implementation patterns
```

## Next Action Prompt

Step 9 next-action options:
   - Review and refine documents
   - Generate project rules from PRD
   - Exit (documents saved)

After completion, prompt the user with:

```
question: "Import complete (average confidence: {score}/10). What would you like to do?"
options:
  - label: "Review and refine documents (Recommended)"
    description: "Go through items marked 'needs clarification'"
  - label: "Generate project rules"
    description: "Run /blueprint:generate-rules from the new PRD"
  - label: "I'm done for now"
    description: "Exit - documents are saved and ready for review"
```

**Based on selection**:
- "Review and refine" - Show list of documents needing attention with file paths
- "Generate project rules" - Run `/blueprint:generate-rules`
- "I'm done" - Exit with quick reference

## Error Handling

| Condition | Action |
|-----------|--------|
| Not a git repository | Error with message, suggest running from project root |
| No commits | Error: "Repository has no commit history" |
| No README and no docs | Warn, ask user for project description |
| Blueprint already has PRDs | Ask: Merge, Replace, or Cancel |
| gh CLI not available | Skip issue-based analysis, warn user |
| Very large repo (>5000 commits) | Suggest --quick or --since flag |
| No conventional commits | Graceful degradation: lower confidence, use file-based analysis |

## Implementation Tips

- **Git history quality matters**: Projects with conventional commits produce better results
- **User input improves accuracy**: Answer clarifying questions to increase confidence scores
- **Review low-confidence sections**: Focus review effort on sections marked < 7/10
- **Iterative refinement**: Run import once, then refine documents manually
- **Combine with existing docs**: If some documentation exists, import will incorporate it

## Clarifying Questions

Step 6 uses `AskUserQuestion`. Templates (confirm the inferred option or pick
an explicit one):

**Problem statement**
```
question: "What is the primary problem this project solves?"
options:
  - "[Inferred from docs]: {description}"  → confirm inference
  - "Let me describe it"                    → free-text input
```

**Target users**
```
question: "Who are the target users?"
options:
  - "Developers"                  → technical-documentation focus
  - "End users"                   → user-experience focus
  - "Both developers and end users" → balanced framing
  - "Other"                       → custom description
```

**Project phase**
```
question: "What is the current project phase?"
options:
  - "Early development / MVP"   → focus on core features
  - "Active development"        → feature expansion
  - "Maintenance mode"          → stability and bug fixes
  - "Planning major changes"    → architectural considerations
```

**Stakeholder scale** (drives the depth of the stakeholder matrix)
```
question: "Who are the key stakeholders for this project?"
options:
  - "Solo project (just me)"    → simplified RACI
  - "Small team (2-5 people)"   → team collaboration
  - "Larger organization"       → formal stakeholder matrix
  - "Open source community"     → contributor-focused
```

## GitHub Issue Tracking

Step 8.5 optionally opens a tracking issue per generated PRD (and, if the user
wants, per PRP).

```
question: "Create a GitHub issue to track this PRD?"
options:
  - label: "Yes, create issue (Recommended)"
    description: "Creates issue titled '[PRD-NNN] {Project Name}'"
  - label: "No, skip for now"
    description: "Can link later by editing github-issues in frontmatter"
```

If yes (add `--label` only for a label that `gh label list --json name` shows:
`gh issue create` fails on one that does not exist):

```bash
gh issue create \
  --title "[{PRD-NNN}] {Project Name}" \
  --body "## Product Requirements Document

**Document**: \`docs/prds/{filename}.md\`
**ID**: {PRD-NNN}

### Summary
{Executive summary from PRD}

### Key Features
{List of FR-* features}

*Auto-generated from PRD. See linked document for full requirements.*"
```

Then capture the issue number and update:

1. PRD frontmatter: add the number to `github-issues`.
2. Manifest: run `blueprint-autorun.sh --registry-reconcile` (SKILL.md Step 8.5),
   which fills `documents[PRD-NNN].github_issues` and the `github_issues` map from it.

Skip silently when `gh` has no configured remote.
