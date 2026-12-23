#!/usr/bin/env bash
# blueprint-doc-change.sh — PostToolUse dispatcher for blueprint document edits.
#
# Registered once in hooks.json with `"matcher": "Write|Edit|Bash"`. It reads
# the changed paths from either payload shape (lib/doc-paths.sh), converts each
# to a project-relative path, and hands every path under docs/ to the per-file
# handlers as a Write-shaped payload:
#
#   blueprint-autorun.sh --registry-reconcile
#                              the one id-registry engine (ADR-0027 Q4, #3550),
#                              called ONCE per tool call when any changed path,
#                              existing or deleted, is a PRD/ADR/PRP/TRP/WO
#                              document. Runs at every autonomy level. Any
#                              ACTION=prune rows go back to Claude as
#                              additionalContext (#3951).
#   sync-feature-tracker.sh    tracker last_updated/statistics (autonomy >= 1)
#   validate-frontmatter.sh    schema check of PRD/ADR/PRP documents; ERRORs are
#                              returned to Claude as additionalContext (a nudge:
#                              the edit already happened). The commit-time gate
#                              is the `blueprint-doc-schemas` pre-commit hook.
#
# Why one dispatcher instead of path matchers: a hook `matcher` is tested
# against the tool NAME only, so the former `Write(docs/adrs/**)` matchers were
# invalid regular expressions that never fired; and a Write|Edit hook never sees
# an edit made through Bash. Path filtering therefore has to happen here.
#
# Cost: this runs after every Bash call. Payloads that do not mention docs/ exit
# before jq is spawned.
#
# Best-effort and non-blocking: always exits 0. The SessionStart sweep
# (scripts/blueprint-autorun.sh) reconciles whatever this misses.

set -u

if [ "${BLUEPRINT_SKIP_HOOKS:-0}" = "1" ]; then
    exit 0
fi

INPUT=$(cat)

case "$INPUT" in
    *docs/*) ;;
    *) exit 0 ;;
esac

command -v jq >/dev/null 2>&1 || exit 0

HOOK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091  # lib/doc-paths.sh resolves at runtime from HOOK_DIR
. "${HOOK_DIR}/lib/doc-paths.sh"

ROOT=$(blueprint_project_root) || exit 0
[ -n "$ROOT" ] || exit 0
cd "$ROOT" || exit 0
[ -f docs/blueprint/manifest.json ] || exit 0

schema_errors=""
registry_due=0
while IFS= read -r changed; do
    rel=$(blueprint_relpath "$changed" "$ROOT")
    case "$rel" in
        docs/*) ;;
        *) continue ;;
    esac
    blueprint_is_registry_path "$rel" && registry_due=1
    payload=$(jq -nc --arg f "$rel" '{tool_name: "Write", tool_input: {file_path: $f}}')
    printf '%s' "$payload" | bash "${HOOK_DIR}/sync-feature-tracker.sh" || true

    case "$rel" in
        docs/prds/*.md|docs/adrs/*.md|docs/prps/*.md)
            errors=$(bash "${HOOK_DIR}/validate-frontmatter.sh" "$rel" 2>/dev/null \
                | grep -E 'SEVERITY=ERROR' | sed -E 's/^[[:space:]]*-[[:space:]]*//' || true)
            if [ -n "$errors" ]; then
                schema_errors="${schema_errors}${rel}:
${errors}
"
            fi
            ;;
    esac
done < <(blueprint_changed_paths "$INPUT")

# One whole-tree reconcile covers every changed document, deletions included.
# A prune rewrites the tracked manifest, so its rows go back to Claude instead
# of /dev/null (#3951): a silent prune would ride along in an unrelated commit.
pruned=""
if [ "$registry_due" = 1 ]; then
    pruned=$(bash "${HOOK_DIR}/../scripts/blueprint-autorun.sh" --registry-reconcile --project-dir "$ROOT" 2>/dev/null \
        | grep -E '^[[:space:]]*- ACTION=prune ' | sed -E 's/^[[:space:]]*-[[:space:]]*//' || true)
fi

msg=""
if [ -n "$pruned" ]; then
    msg="Blueprint id registry: this edit's reconcile removed the entries below from docs/blueprint/manifest.json, because each path exists but its frontmatter no longer carries the id (HAS= is the id it carries). If a removal is wrong, restore the id in the document's frontmatter and re-run \`blueprint-autorun.sh --registry-reconcile\`; otherwise commit the manifest change on its own.
$(printf '%s\n' "$pruned" | head -n 20)"
fi
if [ -n "$schema_errors" ]; then
    detail=$(printf '%s' "$schema_errors" | head -n 20)
    [ -n "$msg" ] && msg="${msg}

"
    msg="${msg}Blueprint schema check: a document you just changed violates its schema (plugins/blueprint-plugin/schemas/). The edit was kept; fix these before committing, because the blueprint-doc-schemas pre-commit hook fails on ERROR.
${detail}"
fi
if [ -n "$msg" ]; then
    jq -nc --arg msg "$msg" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $msg}}'
fi

exit 0
