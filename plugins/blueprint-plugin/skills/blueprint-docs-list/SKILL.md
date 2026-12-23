---
created: 2026-02-06
modified: 2026-12-23
reviewed: 2026-12-23
description: List blueprint documents (ADRs, PRDs, PRPs) with frontmatter metadata. Use when listing docs, auditing statuses, or generating an index for project documentation.
args: "<type>"
allowed-tools: Bash(printf *), Bash(echo *), Bash(find *), Bash(basename *), Bash(head *), Bash(grep *), Bash(sed *), Bash(sort *), Bash(uniq *), Bash(wc *), Bash(tr *), Bash(read *), Skill
model: haiku
argument-hint: "adrs | prds | prps | all"
name: blueprint-docs-list
effort: low
---

List blueprint documents programmatically from the filesystem. Extracts metadata from YAML frontmatter and markdown headers.

## When to Use This Skill

| Use this skill when... | Use blueprint-adr-list instead when... |
|---|---|
| You want a combined index of ADRs, PRDs, and PRPs (or summary across all) | You only need an ADR-specific index table |
| You want to audit document statuses across all blueprint types | You need ADR-specific fields like domain or status filtering |
| You want a quick overview using `all` to see counts of every doc type | You're generating an ADR index for a README |

**Use Case**: Audit document status, generate index tables, or get a quick overview of all project documentation.

## Parameters

| Arg | Description |
|-----|-------------|
| `adrs` | List Architecture Decision Records |
| `prds` | List Product Requirements Documents |
| `prps` | List Product Requirement Prompts |
| `all` | Summary of all document types |

## Execution

### If arg is `adrs`

Run `/blueprint:adr-list` — it handles ADR-specific extraction with both header-section and frontmatter support.

### If arg is `prds`

```bash
printf "| PRD | Title | Status | Date |\n|-----|-------|--------|------|\n"
find docs/prds -maxdepth 1 -name '*.md' ! -name README.md | sort | while IFS= read -r f; do
  fname=$(basename "$f")
  doc_title=$(head -50 "$f" | grep -m1 "^title:" | sed 's/^title:[[:space:]]*//' || true)
  doc_status=$(head -50 "$f" | grep -m1 "^status:" | sed 's/^status:[[:space:]]*//' || true)
  doc_date=$(head -50 "$f" | grep -m1 -E "^(created|date):" | sed 's/^[^:]*:[[:space:]]*//' || true)
  # Fallback: extract title from H1
  if [ -z "$doc_title" ]; then
    doc_title=$(head -20 "$f" | grep -m1 "^# " | sed 's/^# //')
  fi
  printf "| [%s](%s) | %s | %s | %s |\n" \
    "${fname%.md}" "$f" "${doc_title:-(untitled)}" "${doc_status:--}" "${doc_date:--}"
done
```

### If arg is `prps`

```bash
printf "| PRP | Title | Status | Confidence |\n|-----|-------|--------|------------|\n"
find docs/prps -maxdepth 1 -name '*.md' ! -name README.md | sort | while IFS= read -r f; do
  fname=$(basename "$f")
  doc_title=$(head -50 "$f" | grep -m1 "^title:" | sed 's/^title:[[:space:]]*//' || true)
  doc_status=$(head -50 "$f" | grep -m1 "^status:" | sed 's/^status:[[:space:]]*//' || true)
  doc_confidence=$(head -50 "$f" | grep -m1 "^confidence:" | sed 's/^confidence:[[:space:]]*//' || true)
  if [ -z "$doc_title" ]; then
    doc_title=$(head -20 "$f" | grep -m1 "^# " | sed 's/^# //')
  fi
  printf "| [%s](%s) | %s | %s | %s |\n" \
    "${fname%.md}" "$f" "${doc_title:-(untitled)}" "${doc_status:--}" "${doc_confidence:--}"
done
```

### If arg is `all`

Show counts and status breakdown for each document type:

```bash
echo "## Blueprint Documents Summary"
echo ""
for doc_type in adrs prds prps; do
  doc_count=$(find "docs/$doc_type" -maxdepth 1 -name '*.md' ! -name README.md 2>/dev/null | wc -l | tr -d ' ')
  doc_label=$(printf '%s' "$doc_type" | tr '[:lower:]' '[:upper:]')
  echo "### ${doc_label}: $doc_count documents"
  # First status line per file: frontmatter, or the bare word under "## Status"
  find "docs/$doc_type" -maxdepth 1 -name '*.md' ! -name README.md \
    -exec grep -m1 -hE '^(status:|(Proposed|Accepted|Deprecated)$|Superseded)' {} \; 2>/dev/null |
    sed 's/^status:[[:space:]]*//' | sort | uniq -c |
    while read -r n doc_status; do echo "- $doc_status: $n"; done
  echo ""
done
```

## Post-Actions

After listing, suggest:
- For empty directories: "Run `/blueprint:derive-plans` to generate documents"
- For stale documents: "Review documents with status 'Draft', 'draft' or 'Proposed'"
