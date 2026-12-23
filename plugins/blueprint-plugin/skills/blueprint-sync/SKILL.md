---
created: 2025-12-22
modified: 2026-12-23
reviewed: 2026-12-23
description: "Check for stale generated content and offer regeneration or promotion. Use when syncing blueprint after PRD changes, or reconciling .claude/rules/ drift."
args: "[--dry-run]"
argument-hint: "--dry-run to preview sync status without modifying files"
allowed-tools: Read, Bash(bash ${CLAUDE_SKILL_DIR}/../../scripts/get-automation-config.sh *), Bash(bash ${CLAUDE_SKILL_DIR}/../../scripts/migrate-generated-rules-keys.sh *), Bash(cat *), Bash(jq *), Bash(sha256sum *), Bash(cut *), Bash(test *), Bash(shasum *), Bash(find *), Bash(sort *), Bash(read *), Bash(mv docs/blueprint/manifest.json.tmp docs/blueprint/manifest.json), Glob, AskUserQuestion, Skill
name: blueprint-sync
---

Check the status of generated content and offer options for modified or stale files.

## When to Use This Skill

| Use this skill when... | Use blueprint-promote instead when... |
|---|---|
| You want to detect stale or modified generated rules/skills | You've decided to keep one specific edited rule (single artifact) |
| You're reconciling drift between `.claude/rules/` and the manifest | You want to acknowledge modifications and stop sync warnings |
| You want regenerate/promote/keep options for many files at once | Use blueprint-generate-rules instead to (re)generate from PRDs |
| You preview status with `--dry-run` before changing anything | Use blueprint-sync-ids instead for ID assignment, not content drift |

## Flags

| Flag | Description |
|------|-------------|
| `--dry-run` | Preview sync status report without interactive prompts or file modifications |

## Interaction Mode

Before any closing `AskUserQuestion` menu, resolve the automation config:

```bash
bash "${CLAUDE_SKILL_DIR}/../../scripts/get-automation-config.sh"
```

When `EFFECTIVE_INTERACTION_MODE=quiet` **and** this invocation was
automation-initiated (autopilot, session bookend, drift-nudge follow-up — not
a slash command the user typed), skip closing navigation menus ("what next?" /
"create another?" style): apply the safe default and end with a one-line
receipt instead. Quiet mode never skips confirmation gates that guard writes —
only navigation menus. A direct user invocation always behaves fully
interactively (explicit intent overrides quiet; see ADR-0020).

## Execution

Execute this sync workflow:

**Purpose**:
- Detect when generated rules have been manually modified
- Detect when source PRDs have changed (making generated content stale)
- Offer appropriate actions: regenerate, promote to custom, or keep as-is

### Step 1: Read manifest

```bash
cat docs/blueprint/manifest.json
```
- Extract `generated.rules` section
- If no generated content, report "Nothing to sync"

### Step 1a: Detect pre-contract records (issue #2868)

Manifests written by blueprint 3.0.0 key `generated.rules` without `.md` and
carry no `content_hash`, so Step 2 would report every rule missing. Check first:

```bash
bash "${CLAUDE_SKILL_DIR}/../../scripts/migrate-generated-rules-keys.sh" --dry-run
```

- `STATUS=OK` → continue to Step 2.
- `KEY_MISSING_EXTENSION` or `RECORD_MISSING_HASH` above 0 → WARN in the
  report with each `key_missing_extension` / `record_missing_hash` issue —
  never list those rules as missing. With `--dry-run`, stop at the warning
  and recommend `/blueprint:sync`. Otherwise run the script without
  `--dry-run`: it re-keys to `<key>.md` and backfills `content_hash` from the
  current file with `status: "modified"`, never touching the rule files.
- `key_unresolved` / `key_conflict` issues → list them for the user; the
  script leaves those records untouched.

### Step 2: Check each generated rule

First resolve the rules directory from the manifest — never hardcode
`.claude/rules/`, or sync looks in the wrong place in every repo that chose
an isolated `generated_rules_path` in `/blueprint:init` Step 4a
(issues #1043, #1675, #2331):

```bash
RULES_DIR=$(jq -r '.structure.generated_rules_path // ".claude/rules/"' docs/blueprint/manifest.json)
RULES_DIR="${RULES_DIR%/}"
```

`generated.rules` is an **object map** keyed by filename (see
`plugins/blueprint-plugin/schemas/manifest.schema.json`), so iterate it with
`to_entries[]`:

```bash
jq -r '(.generated.rules // {}) | to_entries[] | [.key, (.value.content_hash // ""), (.value.source_hash // "")] | @tsv' docs/blueprint/manifest.json
```

For each entry, `{key}` is the rule's **bare filename including the `.md`
extension**, relative to `$RULES_DIR`. Resolve it as `"$RULES_DIR/{key}"` —
do **not** append `.md`, which would look for `development.md.md` and report
every registered rule as missing.

a. **Verify file exists**:
   ```bash
   test -f "$RULES_DIR/{key}"
   ```

b. **Hash current content** (bare hex, matching the `content_hash` the
   producers write — no `sha256:` prefix):
   ```bash
   sha256sum "$RULES_DIR/{key}" | cut -d' ' -f1   # no sha256sum (macOS): shasum -a 256
   ```

c. **Compare hashes**:
   - If `content_hash` matches → status: `current`
   - If `content_hash` differs → status: `modified`
   - If the key is in `custom_overrides.rules` → status: `acknowledged`; report it
     and offer it nothing in Steps 5 and 6

d. **Check source freshness** (for rules from PRDs):
   - Hash current PRD content with the command `/blueprint:generate-rules`
     Step 5 used to record it:

     ```bash
     find docs/prds -maxdepth 1 -name '*.md' ! -name README.md | LC_ALL=C sort |
       while IFS= read -r prd; do cat "$prd"; done |
       { sha256sum 2>/dev/null || shasum -a 256; } | cut -d' ' -f1
     ```
   - Compare with `source_hash` in manifest
   - If differs → status: `stale`
   - A record with no `source_hash` (rules written by `/blueprint:init`) is
     never stale — only `modified` applies

### Step 3: Display sync report

```
Generated Content Sync Status

Rules ($RULES_DIR):
✅ architecture-patterns.md: Current
⚠️ testing-strategies.md: Modified locally
🔄 implementation-guides.md: Stale (PRDs changed)
✅ quality-standards.md: Current

Summary:
- Current: 2 files
- Modified: 1 file (user edited)
- Stale: 1 file (source changed)
```

### Step 4: If `--dry-run`, stop

Output the sync report from Step 3 and exit. Skip all remaining steps.

### Step 5: For modified content, offer options

```
question: "{name} has been modified locally. What would you like to do?"
options:
  - label: "Keep modifications"
    description: "Mark as acknowledged, preserve your changes"
  - label: "Discard modifications (regenerate)"
    description: "Overwrite with a fresh generation from its source"
  - label: "View diff"
    description: "See what changed before deciding"
  - label: "Skip this file"
    description: "Leave as-is for now"
```

**Based on selection:**
- "Keep modifications" → Run `/blueprint:promote {name}`, which records the hash and adds the rule to `custom_overrides.rules`
- "Regenerate" → Run the skill that wrote the rule, for this rule only. Its record's `source` names it: `docs/prds/…` → `/blueprint:generate-rules`, `git-history` → `/blueprint:derive-rules`, `blueprint-init` → `/blueprint:init`
- "View diff" → Show the file's git diff since the commit that generated it, then re-ask
- "Skip" → Continue to next file

### Step 6: For stale content, offer options

```
question: "{name} is stale (PRDs have changed). What would you like to do?"
options:
  - label: "Regenerate from PRDs (Recommended)"
    description: "Update with latest patterns from docs/prds/"
  - label: "Keep current version"
    description: "Mark as current without regenerating"
  - label: "View what changed in PRDs"
    description: "See PRD changes before deciding"
  - label: "Skip this file"
    description: "Leave stale for now"
```

**Based on selection:**
- "Regenerate" → Run `/blueprint:generate-rules` for this rule only
- "Keep" → Update `source_hash` to current, mark as current
- "View" → Show PRD diff then re-ask
- "Skip" → Continue to next file

### Step 7: Update manifest after changes

`/blueprint:promote` and `/blueprint:generate-rules` write their own records. Only
"Keep current version" (Step 6) is written here, with the digest from Step 2d:

```bash
jq --arg key "implementation-guides.md" --arg hash "<digest>" '
  .generated.rules[$key].source_hash = $hash |
  .generated.rules[$key].status = "current" |
  .updated_at = (now | strftime("%Y-%m-%dT%H:%M:%SZ"))
' docs/blueprint/manifest.json > docs/blueprint/manifest.json.tmp && \
mv docs/blueprint/manifest.json.tmp docs/blueprint/manifest.json
```

### Step 8: Final report

```
Sync Complete

Actions taken:
- testing-strategies.md: Modifications acknowledged
- implementation-guides.md: Regenerated from PRDs

Current state:
- 4 generated rules (3 current, 1 acknowledged)

Manifest updated.
```

**Tips**:
- Run `/blueprint:sync` periodically to check for drift
- Acknowledge modifications you want to keep
- Regenerating will overwrite local changes
- Stale content still works, but may miss new patterns from PRDs
