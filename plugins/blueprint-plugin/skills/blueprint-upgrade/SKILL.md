---
created: 2025-12-17
modified: 2026-12-23
reviewed: 2026-12-23
description: Upgrade blueprint structure to the latest format version. Use when migrating between format versions, enabling monorepo workspaces, or batch upgrading repos.
args: "[--non-interactive|-y]"
argument-hint: "[--non-interactive|-y]"
allowed-tools: Read, Write, Edit, Bash(bash ${CLAUDE_SKILL_DIR}/../../scripts/migrate-generated-rules-keys.sh *), Bash(uv run --quiet --script ${CLAUDE_SKILL_DIR}/../../scripts/check-manifest-schema.py *), Bash(jq *), Bash(ls *), Bash(echo *), Glob, AskUserQuestion, Skill
name: blueprint-upgrade
---

Upgrade the blueprint structure to the latest format version.

## When to Use This Skill

| Use this skill when... | Use blueprint-init instead when... |
|---|---|
| The project has a manifest older than the current format version | The project has no `docs/blueprint/manifest.json` at all |
| You want the user-facing upgrade entry point with prompts | Use blueprint-migration instead when implementing version-specific logic |
| You're adding the v3.2 task registry or v3.3 monorepo workspaces | Use blueprint-execute instead when you want auto-detection of next step |
| You're running batch upgrades across repos with `--non-interactive`/`-y` | Use blueprint-status instead to first audit current version |

**Current Format Version**: 3.5.0

This command delegates version-specific migration logic to the `blueprint-migration` skill.

## Parameters

Parse `$ARGUMENTS` for flags before running any step:

- `--non-interactive`, `--yes`, `-y`: Skip every `AskUserQuestion` prompt and apply the defaults in [references/non-interactive-defaults.md](references/non-interactive-defaults.md). Intended for batch runs across many repos.

Set an internal `$NONINTERACTIVE` flag to `true` when any of those tokens appear in `$ARGUMENTS`; otherwise `false`. Reference this flag at every `AskUserQuestion` call site in the Execution steps.

When `$NONINTERACTIVE` is `true`, never discard user-edited content: the v2.x → v3.0 modification-preservation prompt defaults to **"Keep modifications"**, never "Cancel migration". If a migration step would require a prompt that the defaults file does not list, **abort the upgrade** with a clear message rather than guessing. The caller can re-run interactively for those repos.

## Execution

Execute this upgrade workflow. Step numbers are stable: the reference files and the non-interactive defaults cite them.

### Step 1: Check current state

Run the snippet in Step 2. It resolves `$MANIFEST` (if no manifest exists, suggest `/blueprint:init` instead) and reads the current `format_version`, defaulting to "1.0.0" when the field is missing.

### Step 2: Determine upgrade path

```bash
# Resolve manifest path once — use $MANIFEST in all subsequent jq commands.
# Same order as plugins/blueprint-plugin/scripts/get-validation-config.sh.
if [[ -f docs/blueprint/manifest.json ]]; then
  MANIFEST=docs/blueprint/manifest.json        # v3.0+ canonical (what /blueprint:init writes)
elif [[ -f docs/blueprint/.manifest.json ]]; then
  MANIFEST=docs/blueprint/.manifest.json       # v3.0 dot-prefixed variant from early migrations
elif [[ -f .claude/blueprints/.manifest.json ]]; then  # v1.x/v2.x location
  MANIFEST=.claude/blueprints/.manifest.json
else
  echo "ERROR: no blueprint manifest found. Run /blueprint:init first."
  exit 1
fi
current=$(jq -r '.format_version // "1.0.0"' "$MANIFEST")
target="3.5.0"
```

**Important**: Use the resolved path in every `jq` call here and in delegated migration steps — a hard-coded filename fails silently. Shell variables do not carry over between Bash calls, so set `MANIFEST=` again at the start of each call. The v2.x → v3.0 migration moves the manifest: from then on the path is `docs/blueprint/manifest.json`.

**Version compatibility matrix**:

| From Version | To Version | Migration Document |
|--------------|------------|-------------------|
| 1.0.x        | 1.1.x      | `migrations/v1.0-to-v1.1.md` |
| 1.x.x        | 2.0.0      | `migrations/v1.x-to-v2.0.md` |
| 2.x.x        | 3.0.0      | `migrations/v2.x-to-v3.0.md` |
| 3.0.x        | 3.1.0      | `migrations/v3.0-to-v3.1.md` |
| 3.1.x        | 3.2.0      | inline (Step 3a) |
| 3.2.x        | 3.3.0      | `migrations/v3.2-to-v3.3.md` |
| 3.3.x        | 3.4.0      | `migrations/v3.3-to-v3.4.md` |
| 3.4.x        | 3.5.0      | `migrations/v3.4-to-v3.5.md` |
| 3.5.0        | 3.5.0      | Already up to date |

### Step 3: Check for deprecated generated commands

Detect skills/commands left by the deprecated `/blueprint:generate-commands` and offer to remove them (auto-"Yes" when `$NONINTERACTIVE`) per [references/deprecated-commands.md](references/deprecated-commands.md). If none are found, continue to Step 4.

### Step 3a: v3.1 → v3.2 migration — add task registry

If `task_registry` is missing: ask the scheduling question ("Prompt before running" when `$NONINTERACTIVE`), add the registry, and bump `format_version` to 3.2.0 per [references/v3.1-to-v3.2-task-registry.md](references/v3.1-to-v3.2-task-registry.md).

### Step 3b: v3.2 → v3.3 migration — monorepo support

Delegate to `skills/blueprint-migration/migrations/v3.2-to-v3.3.md` (summary: [references/v3.2-to-v3.3-summary.md](references/v3.2-to-v3.3-summary.md)).

### Step 3c: v3.3 → v3.4 migration — automation block (autonomy levels)

Delegate to `skills/blueprint-migration/migrations/v3.3-to-v3.4.md` (summary: [references/v3.3-to-v3.4-summary.md](references/v3.3-to-v3.4-summary.md)). In `$NONINTERACTIVE` mode take the suggested `autonomy_level`, never higher.

### Step 3d: Re-key `generated.rules` lacking `.md`; delete retired keys (any version, #2868, #3610)

The same script also reports keys that older templates and skills wrote and the closed manifest schema rejects (`generated_artifacts`, `import_metadata`, `id_registry.last_adr`, …; the list is `RETIRED_KEYS` in the script) as `TYPE=retired_key`; applying it deletes them. `generated_artifacts` is kept on a v1.x manifest, because the v2.0 migration reads it. Dry-run only; nothing is written before Step 5:

```bash
bash "${CLAUDE_SKILL_DIR}/../../scripts/migrate-generated-rules-keys.sh" --manifest "$MANIFEST" --dry-run
```

List its `ISSUES:` in the Step 4 plan; Step 6 applies it.

### Step 3e: v3.4 → v3.5 migration — one id-registry engine

Delegate to `skills/blueprint-migration/migrations/v3.4-to-v3.5.md`. It reconciles `id_registry` once with `blueprint-autorun.sh --registry-reconcile` (show the `--check` output in the Step 4 plan), re-copies `.github/blueprint/blueprint-autorun.sh` when autonomy level 3 is installed, and bumps `format_version`. Nothing to ask in `$NONINTERACTIVE` mode.

### Step 4: Display upgrade plan

Print the upgrade plan in [references/upgrade-plan.md](references/upgrade-plan.md).

### Step 5: Confirm with user

If `$NONINTERACTIVE` is `true`, skip this confirmation and proceed directly to Step 6.

Otherwise, use AskUserQuestion:

```
question: "Ready to upgrade blueprint from v{current} to v3.5.0?"
options:
  - "Yes, upgrade now" → proceed
  - "Show detailed migration steps" → display migration document
  - "Create backup first" → copy `docs/blueprint/`, `.claude/` and the manifest to a directory outside the repo, report its path, then proceed (never `git stash`: it removes the uncommitted files the upgrade is about to migrate)
  - "Cancel" → exit
```

### Step 6: Load and execute migration document

- Invoke the `blueprint-migration` skill with the Skill tool (its `allowed-tools` cover the commands the migrations run), then read the migration documents from it, one per version step in order
- For v1.x → v2.0: Load `migrations/v1.x-to-v2.0.md` (overview: Step 7)
- For v2.x → v3.0: Load `migrations/v2.x-to-v3.0.md` (overview: Step 8)
- For v3.0 → v3.1: Load `migrations/v3.0-to-v3.1.md`
- For v3.1 → v3.2: Execute Step 3a
- For v3.2 → v3.3: Load `migrations/v3.2-to-v3.3.md` (see Step 3b summary)
- For v3.3 → v3.4: Load `migrations/v3.3-to-v3.4.md` (see Step 3c summary)
- For v3.4 → v3.5: Load `migrations/v3.4-to-v3.5.md` (see Step 3e)
- Once every version migration has run, if Step 3d reported findings or the manifest started at v1.x: re-run its command without `--dry-run`; report `MIGRATED=`, `RETIRED_REMOVED=` and `ISSUES:` in Step 10
- Execute each step with user confirmation for destructive operations
- If the manifest is still `docs/blueprint/.manifest.json`, rename it to `docs/blueprint/manifest.json` once the last migration has run; most blueprint skills read only that name

### Step 7: v1.x → v2.0 migration overview (from migration document)

Sub-steps a–g, including the 7f/7g prompts and their `$NONINTERACTIVE` defaults, are in [references/v1.x-to-v2.0-overview.md](references/v1.x-to-v2.0-overview.md).

### Step 8: v2.x → v3.0 migration overview (from migration document)

Sub-steps a–f are in [references/v2.x-to-v3.0-overview.md](references/v2.x-to-v3.0-overview.md).

### Step 9: Record the plugin version

Set `created_by.blueprint_plugin` to the plugin version (`jq -r .version "${CLAUDE_SKILL_DIR}/../../.claude-plugin/plugin.json"`, never the format version, issue #2950) and `updated_at` to now. Each migration document has already bumped `format_version` and appended its `upgrade_history` entry; change neither here, and leave every other key as it is.

### Step 10: Report

Print the upgrade report using the standard template in [REFERENCE.md](REFERENCE.md), substituting `{previous}` with the prior `format_version` and `{n}` placeholders with the actual counts.

### Step 11: Prompt for next action

If `$NONINTERACTIVE` is `true`, skip this prompt entirely — print the report from Step 10 and return. The batch caller owns follow-up (status checks, commits, etc.).

Otherwise, ask with the prompt in [references/next-action-prompt.md](references/next-action-prompt.md), and act on the selection as that file maps it.

### After any version bump: verify, or roll back

**Post-migration assertion**: after any version bump, run the `format_version` check in [REFERENCE.md](REFERENCE.md#post-migration-assertion), then validate the result:

```bash
uv run --quiet --script "${CLAUDE_SKILL_DIR}/../../scripts/check-manifest-schema.py" --manifest "$MANIFEST"
```

A new `format_version` does not make a manifest valid. On `STATUS=ERROR`, fix each `AT=` pointer: move the value to the key the schema names for it, or delete it when git history or the document's own frontmatter already holds it. Re-run until `STATUS=OK`. With `$NONINTERACTIVE`, list what is left in the Step 10 report. `STATUS=WARN` with `no_validator` means nothing was checked; say so.

**Rollback**: if the upgrade fails, follow [REFERENCE.md](REFERENCE.md#rollback).
