#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016  # `test && ok || bad` is deliberate here; literal $ in single quotes is deliberate
# Regression test for the blueprint format migrations (v1.0 through v3.5).
#
# Auto-discovered by scripts/run-skill-script-tests.sh via
# plugins/*-plugin/scripts/tests/test-*.sh.
#
# The migration documents are prose with fenced bash. This test EXTRACTS those
# blocks (never retypes them), runs the whole chain on a v1.0 project, and
# requires the result to pass the real manifest and feature-tracker schemas.
# What it catches, each of which shipped at some point: a step that reads
# format_version after setting it (upgrade history said 3.0.0 -> 3.0.0), rule
# keys without `.md`, a `sha256:` hash prefix /blueprint:sync never matches,
# `tasks: []` and `current_phase: null` that the tracker schema rejects,
# a zsh loop variable named `path` that empties PATH, and
# quoting that turned "$MANIFEST" into a literal so no child blueprint was found.
# Runs in bash, and in zsh too when it is installed (the Bash tool uses the
# user's shell).
set -u

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
PLUGIN="$(cd "$SCRIPT_DIR/../.." && pwd -P)"
MIG="$PLUGIN/skills/blueprint-migration/migrations"
UPGRADE="$PLUGIN/skills/blueprint-upgrade"

command -v jq >/dev/null 2>&1 || { echo "SKIP: jq not available"; exit 0; }

pass=0
fail=0
ok()    { pass=$((pass + 1)); printf 'ok   - %s\n' "$1"; }
notok() { fail=$((fail + 1)); printf 'FAIL - %s\n' "$1"; }
eq()    { if [ "$2" = "$3" ]; then ok "$1"; else notok "$1 (expected '$2', got '$3')"; fi; }

work="$(mktemp -d)" || { echo "FATAL: mktemp failed" >&2; exit 1; }
[ -n "$work" ] && [ -d "$work" ] || { echo "FATAL: bad temp dir" >&2; exit 1; }
work="$(cd "$work" && pwd -P)"
trap 'rm -rf "$work"' EXIT

# blocks <file> <start-heading-ERE> <end-heading-ERE> [skip-ERE]
# Prints the ```bash blocks between two headings, dedented. A block is skipped
# when the last non-blank prose line before it matches skip-ERE.
blocks() {
    awk -v start="$2" -v stop="$3" -v skip="${4:-^$}" '
        !inb && $0 ~ stop && on { exit }
        !inb && $0 ~ start { on = 1 }
        !on { next }
        !inb && /^ *```bash/ { inb = 1; drop = (prev ~ skip); pad = match($0, /`/) - 1; next }
        inb && /^ *```/ { inb = 0; next }
        inb { if (!drop) print substr($0, pad + 1); next }
        NF { prev = $0 }
    ' "$1"
}

run_blocks() { # <shell> <project> <manifest> ; script on stdin
    sed "s|<plugin-root>|$PLUGIN|g" > "$work/step"
    (cd "$2" && HOME="$work" MANIFEST="$3" "$1" "$work/step") > "$work/out" 2>&1
}

STEPS='^## Migration Steps'
END='^## Post-Migration'

shells="bash"
command -v zsh >/dev/null 2>&1 && shells="bash zsh"

for sh in $shells; do
    p="$work/$sh"
    old=.claude/blueprints
    mkdir -p "$p/$old/prds" "$p/$old/adrs" "$p/$old/work-orders" "$p/$old/ai_docs" "$p/.claude/commands"
    git -C "$p" init -q
    echo '# PRD' > "$p/$old/prds/one.md"
    echo '# ADR' > "$p/$old/adrs/0001-one.md"
    echo '# WO' > "$p/$old/work-orders/001-one.md"
    echo '# lib' > "$p/$old/ai_docs/lib.md"
    echo x > "$p/.claude/commands/project-continue.md"
    cat > "$p/$old/.manifest.json" <<'J'
{"created_at": "2025-11-01T00:00:00Z", "project": {"name": "demo", "type": "team"},
 "generated_artifacts": {"skills": ["architecture-patterns", "testing"], "commands": ["project-continue", "deploy"]}}
J
    cat > "$p/$old/feature-tracker.json" <<'J'
{"version": "1.0.0", "last_updated": "2025-11-01", "project": "demo", "source_document": "docs/prds/one.md",
 "phases": [{"id": "phase-1", "name": "One", "status": "in_progress"}], "features": []}
J

    blocks "$MIG/v1.0-to-v1.1.md" "$STEPS" "$END" | run_blocks "$sh" "$p" "$old/.manifest.json"
    eq "$sh: v1.1 format_version" 1.1.0 "$(jq -r .format_version "$p/$old/.manifest.json")"

    blocks "$MIG/v1.x-to-v2.0.md" "$STEPS" "$END" | run_blocks "$sh" "$p" "$old/.manifest.json"
    eq "$sh: v2.0 format_version" 2.0.0 "$(jq -r .format_version "$p/$old/.manifest.json")"
    eq "$sh: v2.0 records both skills" 2 "$(jq '.generated.skills | length' "$p/$old/.manifest.json")"

    # The skill files the v2.x layout holds; one hash stored with a prefix.
    for s in architecture-patterns testing; do
        mkdir -p "$p/$old/generated/skills/$s"
        echo "# $s" > "$p/$old/generated/skills/$s/skill.md"
    done
    h="$( (sha256sum "$p/$old/generated/skills/testing/skill.md" 2>/dev/null || shasum -a 256 "$p/$old/generated/skills/testing/skill.md") | cut -d' ' -f1)"
    jq --arg h "sha256:$h" '.generated.skills.testing.content_hash = $h | .custom_overrides.skills = ["testing"]' "$p/$old/.manifest.json" > "$work/m" && mv "$work/m" "$p/$old/.manifest.json"

    blocks "$MIG/v2.x-to-v3.0.md" "$STEPS" "$END" | run_blocks "$sh" "$p" "$old/.manifest.json"
    m="$p/docs/blueprint/manifest.json"
    eq "$sh: v3.0 writes the canonical manifest" 3.0.0 "$(jq -r .format_version "$m" 2>/dev/null)"
    eq "$sh: v3.0 history keeps the old version" "2.0.0>3.0.0" "$(jq -r '.upgrade_history[-1] | .from + ">" + .to' "$m")"
    eq "$sh: v3.0 rule keys carry .md" "architecture-patterns.md,testing.md" "$(jq -r '.generated.rules | keys | join(",")' "$m")"
    eq "$sh: v3.0 override names match the rule keys" '["testing.md"]' "$(jq -c '.custom_overrides.rules' "$m")"
    eq "$sh: v3.0 stores a bare hash" "$h" "$(jq -r '.generated.rules["testing.md"].content_hash' "$m")"
    eq "$sh: v3.0 reports only the unhashed skill as modified" "MODIFIED: architecture-patterns" "$(grep '^MODIFIED' "$work/out")"
    [ -f "$p/.claude/rules/testing.md" ] && ok "$sh: v3.0 copies the rule file" || notok "$sh: rule file missing"
    [ -f "$p/docs/blueprint/ai_docs/lib.md" ] && ok "$sh: v3.0 keeps ai_docs" || notok "$sh: ai_docs lost"
    [ ! -d "$p/$old" ] && ok "$sh: v3.0 removes the old directory" || notok "$sh: $old still there"

    # Rollback from here returns to a working v2.0 layout and leaves the user's
    # own rules alone.
    cp -R "$p" "$p-back"
    echo '# mine' > "$p-back/.claude/rules/mine.md"
    blocks "$MIG/v2.x-to-v3.0.md" '^## Rollback' '^NEVER' | run_blocks "$sh" "$p-back" docs/blueprint/manifest.json
    eq "$sh: rollback restores v2.0 override names" '["testing"]' "$(jq -c '.custom_overrides.skills' "$p-back/$old/.manifest.json")"
    eq "$sh: rollback restores v2.0 keys" "2.0.0 architecture-patterns,testing" "$(jq -r '.format_version + " " + (.generated.skills | keys | join(","))' "$p-back/$old/.manifest.json")"
    eq "$sh: rollback loses no file" "yes" "$( [ -f "$p-back/$old/feature-tracker.json" ] && [ -f "$p-back/$old/work-orders/001-one.md" ] && [ -f "$p-back/$old/ai_docs/lib.md" ] && [ -f "$p-back/$old/generated/skills/testing/skill.md" ] && [ -f "$p-back/.claude/rules/mine.md" ] && echo yes)"

    blocks "$MIG/v3.0-to-v3.1.md" "$STEPS" "$END" | run_blocks "$sh" "$p" docs/blueprint/manifest.json
    eq "$sh: v3.1 keeps the user's generated command" deploy "$(jq -r '.generated.commands | keys | join(",")' "$m")"
    eq "$sh: v3.1 sets current_phase" phase-1 "$(jq -r .current_phase "$p/docs/blueprint/feature-tracker.json")"

    blocks "$UPGRADE/references/v3.1-to-v3.2-task-registry.md" '\*\*Add `task_registry`' '^NEVER' | run_blocks "$sh" "$p" docs/blueprint/manifest.json
    eq "$sh: v3.2 registers eight tasks" 8 "$(jq '.task_registry | length' "$m")"

    # Standalone: the role blocks are skipped, as Step 1 of the document says.
    blocks "$MIG/v3.2-to-v3.3.md" "$STEPS" "$END" '^\*\*(Child|Root) manifest' | run_blocks "$sh" "$p" docs/blueprint/manifest.json
    blocks "$MIG/v3.3-to-v3.4.md" "$STEPS" "$END" | run_blocks "$sh" "$p" docs/blueprint/manifest.json
    blocks "$MIG/v3.4-to-v3.5.md" "$STEPS" "$END" | run_blocks "$sh" "$p" docs/blueprint/manifest.json
    eq "$sh: chain ends at v3.5.0" 3.5.0 "$(jq -r .format_version "$m")"
    eq "$sh: history lists every hop" "1.0.0>1.1.0 1.1.0>2.0.0 2.0.0>3.0.0 3.0.0>3.1.0 3.1.0>3.2.0 3.2.0>3.3.0 3.3.0>3.4.0 3.4.0>3.5.0" \
        "$(jq -r '[.upgrade_history[] | .from + ">" + .to] | join(" ")' "$m")"

    out="$(bash "$PLUGIN/scripts/migrate-generated-rules-keys.sh" --project-dir "$p")"
    grep -qx 'STATUS=OK' <<<"$out" && ok "$sh: re-key script finishes clean" || notok "$sh: re-key script: $out"
    if command -v uv >/dev/null 2>&1; then
        out="$(uv run --quiet --script "$PLUGIN/scripts/check-manifest-schema.py" --project-dir "$p" 2>&1)"
        grep -qx 'STATUS=OK' <<<"$out" && ok "$sh: migrated manifest matches the schema" || notok "$sh: manifest schema: $out"
        out="$(uv run --quiet --script "$PLUGIN/scripts/check-schema.py" --schema "$PLUGIN/schemas/feature-tracker.schema.json" --json-file "$p/docs/blueprint/feature-tracker.json" 2>&1)"
        grep -qx 'STATUS=OK' <<<"$out" && ok "$sh: migrated tracker matches the schema" || notok "$sh: tracker schema: $out"
    fi

    # Role detection in v3.2 -> v3.3: a root sees its child, a child its root.
    r="$work/$sh-mono"
    mkdir -p "$r/docs/blueprint" "$r/apps/a/docs/blueprint" "$r/node_modules/x/docs/blueprint"
    for d in . apps/a node_modules/x; do echo '{"format_version": "3.2.0"}' > "$r/$d/docs/blueprint/manifest.json"; done
    { blocks "$MIG/v3.2-to-v3.3.md" '^### Step 1' '^### Step 2'; echo 'echo "A=$ancestor_root D=$descendant_count"'; } > "$work/role"
    run_blocks "$sh" "$r" docs/blueprint/manifest.json < "$work/role"
    eq "$sh: root counts one child" "A= D=1" "$(cat "$work/out")"
    run_blocks "$sh" "$r/apps/a" docs/blueprint/manifest.json < "$work/role"
    eq "$sh: child finds its root" "A=$r D=0" "$(cat "$work/out")"
done

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
