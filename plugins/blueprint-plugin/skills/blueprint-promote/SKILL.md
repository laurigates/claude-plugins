---
created: 2025-12-22
modified: 2026-12-23
reviewed: 2026-12-23
description: "Move generated artifact to custom layer to preserve manual edits. Use when promoting a generated rule, preserving .claude/rules/ changes, or stopping sync warnings."
args: "[rule-name]"
allowed-tools: Read, Write, Bash(jq *), Bash(test *), Bash(sha256sum *), Bash(shasum *), Bash(cut *), Bash(mv docs/blueprint/manifest.json.tmp docs/blueprint/manifest.json), AskUserQuestion
argument-hint: "Name of the generated rule to promote"
name: blueprint-promote
---

Mark a generated rule as user-maintained, so sync and regeneration leave it alone. The file stays where it is.

## When to Use This Skill

| Use this skill when... | Use blueprint-sync instead when... |
|---|---|
| You want to preserve manual edits to a single generated rule | You want to scan all generated content for drift first |
| You want to stop sync warnings on a modified auto-generated file | You want regenerate/keep options across many files at once |
| You say "promote from proposed to custom" or "acknowledge modifications" | Use blueprint-generate-rules instead to regenerate from PRDs |

## Execution

Execute this promotion workflow:

**Purpose**:
- Add the rule to `custom_overrides.rules` in the manifest
- Record its current hash, which stops the sync and session-start drift warnings
- Leave the rule file untouched

**Usage**: `/blueprint:promote [name]`

**Examples**:
- `/blueprint:promote testing-strategies` - Acknowledge a rule's modifications

### Step 1: Parse argument

- Extract `name` from arguments
- If no name provided, list available generated rules and ask user to choose

### Step 2: Locate the rule

Resolve the rules directory from the manifest — never hardcode
`.claude/rules/` (issues #1043, #1675, #2331):

```bash
RULES_DIR=$(jq -r '.structure.generated_rules_path // ".claude/rules/"' docs/blueprint/manifest.json)
RULES_DIR="${RULES_DIR%/}"
```

`generated.rules` keys are **bare filenames including the `.md` extension**,
so normalise a bare `{name}` argument to `{name}.md` once and resolve it as
`"$RULES_DIR/{key}"` — do **not** append `.md` to a manifest key:

```bash
KEY="{name}"; case "$KEY" in *.md) ;; *) KEY="$KEY.md" ;; esac
test -f "$RULES_DIR/$KEY"
```

If not found:
```
Rule '{name}' not found in generated content.

Available rules:
- {each key of generated.rules}
```

### Step 3: Check if already acknowledged

- Read manifest for `custom_overrides.rules`
- If already in list, report "Already acknowledged"

### Step 4: Confirm acknowledgment

```
question: "Acknowledge modifications to {name}?"
description: |
  This will:
  1. Mark {name} as user-modified in manifest
  2. Prevent overwrite warnings during sync
  3. Keep the rule where it is

options:
  - label: "Yes, acknowledge"
    description: "Mark as user-modified and preserve changes"
  - label: "No, keep as generated"
    description: "Leave as regeneratable (may show warnings)"
```

### Step 5: Update manifest

Add the key to `custom_overrides.rules` and store the current hash:

```bash
RULES_DIR=$(jq -r '.structure.generated_rules_path // ".claude/rules/"' docs/blueprint/manifest.json)
KEY="testing-strategies.md"
HASH=$({ sha256sum "${RULES_DIR%/}/$KEY" 2>/dev/null || shasum -a 256 "${RULES_DIR%/}/$KEY"; } | cut -d' ' -f1)
jq --arg key "$KEY" --arg hash "$HASH" '
  .custom_overrides.rules = ((.custom_overrides.rules // []) + [$key] | unique) |
  .generated.rules[$key].content_hash = $hash |
  .generated.rules[$key].status = "modified" |
  .updated_at = (now | strftime("%Y-%m-%dT%H:%M:%SZ"))
' docs/blueprint/manifest.json > docs/blueprint/manifest.json.tmp && \
mv docs/blueprint/manifest.json.tmp docs/blueprint/manifest.json
```

### Step 6: Report

```
Rule modifications acknowledged!

testing-strategies.md:
- Location: $RULES_DIR/testing-strategies.md
- Status: User-modified (acknowledged)

This rule will now:
- Show as acknowledged in /blueprint:sync until you edit it again
- Be skipped by /blueprint:generate-rules
- Still be tracked in manifest
- Be your responsibility to maintain
```

**Tips**:
- Acknowledge rules you want to customize
- Unacknowledged modified rules will show warnings in /blueprint:sync
- To hand a rule back to generation, remove it from `custom_overrides.rules` and run `/blueprint:generate-rules`
