---
created: 2026-01-29
modified: 2026-12-23
reviewed: 2026-12-23
description: List ADRs as a markdown table with title, status, date, domain. Use when generating an ADR index, auditing ADR status, or reviewing all architecture decisions.
allowed-tools: Bash(printf *), Bash(find *), Bash(sort *)
model: haiku
name: blueprint-adr-list
effort: low
---

List Architecture Decision Records dynamically from the filesystem.

## When to Use This Skill

| Use this skill when... | Use blueprint-docs-list instead when... |
|---|---|
| You only need ADR-specific output with title, status, date, domain | You want a combined index across ADRs, PRDs, and PRPs |
| You're generating an ADR index for a README | You want quick counts/summaries of all blueprint document types |
| You're auditing ADR status in a markdown table | Use blueprint-adr-validate instead for relationship/conflict checks |

**Use Case**: Generate ADR index tables for README files, audit ADR status, or quickly view all architectural decisions.

**Steps**:

## 1. Generate the ADR table

ADR formats vary: some keep their metadata in YAML frontmatter (`status:`, `created:`), older ones in `## Status` and `## Date` sections. The command reads both, and accepts `NNNN-title.md` and `ADR-NNN-title.md` filenames:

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

If only the two header lines print, or `find` reports no such directory:

```
No ADRs found in docs/adrs/
Run `/blueprint:derive-plans` to generate ADRs from project analysis.
```

## 2. Display the results

Output the generated table. Example:

```
| ADR | Title | Status | Date | Domain |
|-----|-------|--------|------|--------|
| [0001](docs/adrs/0001-use-react.md) | Use React for Frontend | Accepted | 2024-01-15 | frontend-framework |
| [0002](docs/adrs/0002-use-postgres.md) | Use PostgreSQL for Database | Superseded | 2024-01-20 | data-layer |
```

## 3. Summarize

After the table, state the total and the number of ADRs per status, counted from its rows.

**Tip**: To keep an index inside `docs/adrs/README.md`, use `/blueprint:adr-validate`, whose generator rewrites a marked block in that file.
