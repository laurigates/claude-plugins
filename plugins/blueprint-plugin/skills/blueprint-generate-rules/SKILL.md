---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
description: (Re)generate path-scoped rules from PRDs into generated_rules_path, with hash-based conflict checks. Use when creating or refreshing rules from docs/prds/; for full setup use blueprint-development.
allowed-tools: Read, Write, Glob, Bash(bash ${CLAUDE_SKILL_DIR}/../../scripts/register-generated-rules.sh *), Bash(jq *), Bash(mkdir *), Bash(ls *), Bash(sha256sum *), Bash(date *), Bash(mv *), Bash(find *), Bash(sort *), Bash(read *), Bash(cat *), Bash(shasum *), Bash(cut *), AskUserQuestion
name: blueprint-generate-rules
---

Generate project-specific rules from Product Requirements Documents.

## When to Use This Skill

| Use this skill when... | Use alternative when... |
|------------------------|-------------------------|
| Need to generate rules from existing PRDs | Use `/blueprint:rules` to manually create/edit rules |
| Want path-scoped rules for specific file types | Use `/blueprint:claude-md` for general project instructions |
| Automating rule creation from requirements | Writing custom rules without PRD reference |
| Extracting architecture/testing patterns from PRDs | Need to create one-off rules for specific contexts |
| Refreshing rules after a PRD changes | Setting up rules, workflow commands and the manifest mapping in one pass (use `blueprint-development`) |

Rules are generated to the directory configured in `structure.generated_rules_path` (defaults to `.claude/rules/` when the field is absent). Rules with `paths` frontmatter are loaded conditionally when working on matching files.

## Execution

Execute this rule-generation workflow:

**Prerequisites**:
- `docs/prds/` directory exists
- At least one PRD file in `docs/prds/`

### Step 0: Resolve the output path

Read `structure.generated_rules_path` from `docs/blueprint/manifest.json` (default `.claude/rules/`):

```bash
RULES_DIR=$(jq -r '.structure.generated_rules_path // ".claude/rules/"' docs/blueprint/manifest.json)
mkdir -p "$RULES_DIR"
```

Use `$RULES_DIR` for all subsequent reads/writes. This isolates blueprint-managed rules from any hand-written files in the parent `.claude/rules/` directory (issue #1043).

### Step 1: Find and read all PRDs

- Use Glob to find all `.md` files in `docs/prds/`
- Read each PRD file
- If no PRDs found, report error and suggest writing PRDs first

### Step 2: Check for existing generated rules

```bash
ls "$RULES_DIR" 2>/dev/null
```
- Scope conflict checks to files under `$RULES_DIR` only — never to the parent `.claude/rules/`. Hand-written files outside `$RULES_DIR` are invisible to this check.
- A rule listed in `custom_overrides.rules` is user-maintained: leave it alone and say so in the report
- If other rules exist, check manifest for content hashes
- Compare current content hash vs stored hash
- If modified, offer options: overwrite, skip, or backup

### Step 3: Analyze PRDs and extract (aggregated from all PRDs)

**Architecture Patterns**:
- Project structure and organization
- Architectural style (MVC, layered, hexagonal, etc.)
- Design patterns
- Dependency injection approach
- Error handling strategy
- Code organization conventions
- Integration patterns

**Testing Strategies**:
- TDD workflow requirements
- Test types (unit, integration, e2e)
- Mocking patterns
- Coverage requirements
- Test structure and organization
- Test commands

**Implementation Guides**:
- How to implement APIs/endpoints
- How to implement UI components (if applicable)
- Database operation patterns
- External service integration patterns
- Background job patterns (if applicable)

**Quality Standards**:
- Code review checklist
- Performance baselines
- Security requirements (OWASP, validation, auth)
- Code style and formatting
- Documentation requirements
- Dependency management

### Step 4: Generate four aggregated domain rules

Create in `$RULES_DIR` (the configured `structure.generated_rules_path`):

**`architecture-patterns.md`**:
- Aggregated patterns from all PRDs
- Fill in project-specific patterns extracted from PRDs
- Include code examples where possible
- Reference specific files/directories

**`testing-strategies.md`**:
- Aggregated testing requirements from all PRDs
- Fill in TDD requirements from PRDs
- Include coverage requirements
- Include test commands for the project
- Add `paths` frontmatter if tests live in specific directories:
  ```yaml
  ---
  paths:
    - "tests/**/*"
    - "**/*.{test,spec}.*"
  ---
  ```

**`implementation-guides.md`**:
- Aggregated implementation patterns from all PRDs
- Fill in step-by-step patterns for feature types
- Include code examples
- Scope to source paths if applicable:
  ```yaml
  ---
  paths:
    - "src/**/*"
    - "lib/**/*"
  ---
  ```

**`quality-standards.md`**:
- Aggregated quality requirements from all PRDs
- Fill in performance baselines from PRDs
- Fill in security requirements from PRDs
- Create project-specific checklist

**Path-scoping guidance**: Add `paths` frontmatter when a rule only applies to specific file types or directories. This reduces context noise — Claude only loads the rule when working on matching files. Use brace expansion for concise patterns: `*.{ts,tsx}`, `src/{api,routes}/**/*`.

### Step 5: Update manifest with generation tracking

Register the rules through the shared helper rather than hand-writing the
jq — `/blueprint:init` Step 8a calls the same script, so the two producers of
`$RULES_DIR` cannot drift apart on the record shape or on how the hash is
computed (issue #2331):

First hash the PRDs the rules were aggregated from. `/blueprint:sync` Step 2d runs
the same command, so keep the two identical:

```bash
find docs/prds -maxdepth 1 -name '*.md' ! -name README.md | LC_ALL=C sort |
  while IFS= read -r prd; do cat "$prd"; done |
  { sha256sum 2>/dev/null || shasum -a 256; } | cut -d' ' -f1
```

Then pass the printed digest, and only the rules written in this run:

```bash
bash "${CLAUDE_SKILL_DIR}/../../scripts/register-generated-rules.sh" \
  --source "docs/prds/*" \
  --source-hash "<digest>" \
  architecture-patterns.md testing-strategies.md implementation-guides.md quality-standards.md
```

`--source-hash` is the bare hex sha256 over the aggregated PRD content; it is
what `/blueprint:sync` Step 2d compares against to decide
whether a rule has gone stale. The script records the plugin version from its
own `plugin.json`, so the call carries no `--plugin-version`.

**Key form** — keys are filenames **relative** to `$RULES_DIR`, **including
the `.md` extension**, so the registry stays stable when
`generated_rules_path` changes (the path itself lives in
`structure.generated_rules_path`, exactly once). Consumers resolve a rule as
`"$RULES_DIR/$key"` and must **not** append `.md`.

The resulting `generated.rules` **object map**, one record per rule (per
`plugins/blueprint-plugin/schemas/manifest.schema.json`):

```json
{
  "generated": {
    "rules": {
      "architecture-patterns.md": {
        "source": "docs/prds/*",
        "source_hash": "e3b0c44298fc1c149afbf4c8996fb924...",
        "generated_at": "[ISO timestamp]",
        "plugin_version": "[plugin.json version]",
        "content_hash": "a3f5b1c9d2e4867011223344556677889...",
        "status": "current"
      },
      "testing-strategies.md": {}
    }
  }
}
```

**Hash form** — `content_hash` and `source_hash` are **bare lowercase hex**
sha256 digests with no `sha256:` prefix. Both readers (`/blueprint:sync`
Step 2b and `plugins/blueprint-plugin/hooks/blueprint-drift-probe.sh`) compare the
raw output of `sha256sum` / `shasum -a 256` against these fields, so a
prefixed value can never match and every rule would read as perpetually
modified.

### Step 6: Update task registry

Update the task registry entry in `docs/blueprint/manifest.json`, replacing the two
zeros with the number of PRDs read and rules written:

```bash
jq --arg now "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
  --argjson processed 0 \
  --argjson created 0 \
  '.task_registry["generate-rules"].last_completed_at = $now |
   .task_registry["generate-rules"].last_result = "success" |
   .task_registry["generate-rules"].stats.items_processed = $processed |
   .task_registry["generate-rules"].stats.items_created = $created' \
  docs/blueprint/manifest.json > docs/blueprint/manifest.json.tmp && mv docs/blueprint/manifest.json.tmp docs/blueprint/manifest.json
```

### Step 7: Report

```
Rules generated from PRDs!

Created in $RULES_DIR (configured via structure.generated_rules_path):
- architecture-patterns.md
- testing-strategies.md
- implementation-guides.md
- quality-standards.md

PRDs analyzed:
- docs/prds/[List PRD files]

Key patterns extracted:
- Architecture: [Brief summary]
- Testing: [Brief summary]
- Implementation: [Brief summary]
- Quality: [Brief summary]

Rules without `paths` load at the next session start; path-scoped rules load when a matching file is read.
```

### Step 8: Prompt for next action (use AskUserQuestion)

```
question: "Rules generated. What would you like to do next?"
options:
  - label: "Update CLAUDE.md"
    description: "Regenerate project overview document with new rules"
  - label: "Review generated rules"
    description: "I'll examine and refine the rules manually"
  - label: "I'm done for now"
    description: "Exit - rules are already available"
```

**Based on selection:**
- "Update CLAUDE.md" -> Run `/blueprint:claude-md`
- "Review generated rules" -> Show rule file locations and exit
- "I'm done for now" -> Exit

**Important**:
- Rules should be markdown files with clear headings
- Keep rule content specific and focused
- Include code examples to make patterns concrete
- Reference PRD sections for traceability
- Rules should be actionable, not just documentation

**Error Handling**:
- If no PRDs found -> Guide user to derive plans first (`/blueprint:derive-plans`)
- If PRDs incomplete -> Generate rules with TODO markers for missing sections
- If rules already exist and modified -> Offer to backup before overwriting
