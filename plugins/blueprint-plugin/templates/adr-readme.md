# Architecture Decision Records

This directory contains Architecture Decision Records (ADRs) documenting significant technical decisions for this project.

## What Are ADRs?

An ADR captures the context, options considered, and rationale behind a significant architectural or technical decision. They serve as a decision log that helps current and future team members understand _why_ the system is built the way it is.

## ADR Lifecycle

| Status | Meaning |
|--------|---------|
| **Proposed** | Decision under discussion, not yet finalized |
| **Accepted** | Decision made and in effect |
| **Deprecated** | Decision no longer relevant (technology removed, approach abandoned) |
| **Superseded** | Replaced by a newer ADR (links to successor) |

## Listing ADRs

Generate a table of all ADRs programmatically:

```bash
printf "| ADR | Title | Status | Date | Domain |\n|-----|-------|--------|------|--------|\n"
find docs/adrs -maxdepth 1 -name '*.md' ! -name README.md -exec awk '
  # YAML frontmatter: status, domain, and created (older ADRs: date)
  NR == 1 && /^---/ { fm = 1; next }
  fm && /^---/      { fm = 0; next }
  fm && /^status:/  { sub(/^status:[ \t]*/, "");  status = $(0) }
  fm && /^domain:/  { sub(/^domain:[ \t]*/, "");  domain = $(0) }
  fm && /^created:/ { sub(/^created:[ \t]*/, ""); created = $(0) }
  fm && /^date:/    { sub(/^date:[ \t]*/, "");    dated = $(0) }
  fm { next }

  # Title from the first H1, without its "ADR-NNNN:" prefix
  /^# / && title == "" { sub(/^# +/, ""); sub(/^ADR-[0-9]+[: ]+/, ""); title = $(0); next }

  # Fallback: the first non-empty line under "## Status" and "## Date"
  /^## /       { want = ($(0) ~ /^## Status/) ? "s" : ($(0) ~ /^## Date/) ? "d" : ""; next }
  want && NF   { if (want == "s" && status == "") status = $(0)
                 if (want == "d" && dated == "") dated = $(0)
                 want = "" }

  END {
    file = FILENAME; sub(/.*\//, "", file)
    num = file; sub(/^[Aa][Dd][Rr][-_]?/, "", num)
    if (num !~ /^[0-9]+[-_]/) exit    # not an ADR
    sub(/[-_].*/, "", num)
    if (created == "") created = dated
    printf "| [%s](%s) | %s | %s | %s | %s |\n", num, FILENAME, \
      (title == "" ? "(untitled)" : title), (status == "" ? "-" : status), \
      (created == "" ? "-" : created), (domain == "" ? "-" : domain)
  }
' {} \; | sort
```

Or use `/blueprint:adr-list` for formatted output with summary statistics.

## When to Write an ADR

Write an ADR when making decisions that:
- Are **hard to reverse** (database choice, framework, API style)
- Affect **multiple components** (state management, authentication approach)
- Involve **meaningful trade-offs** between alternatives
- Will be **questioned later** ("why did we choose X?")

Skip ADRs for obvious or trivial choices with no real alternatives.

## Proposed ADRs

Decisions identified but not yet documented as full ADRs:

<!-- Add proposed decisions here as bullet points:
- [ ] Decision topic — brief context (identified YYYY-MM-DD)
-->

_No proposed ADRs at this time._

## Creating ADRs

Use `/blueprint:derive-plans` to generate ADRs from project analysis, or create one manually from blueprint-plugin's five-section template, `templates/adr-template.md` (Context, Decision, Consequences, Options Considered, Related ADRs).

ADR files follow the naming convention: `NNNN-short-title.md` (e.g., `0001-use-react.md`).

---
*Generated via /blueprint:derive-plans*
