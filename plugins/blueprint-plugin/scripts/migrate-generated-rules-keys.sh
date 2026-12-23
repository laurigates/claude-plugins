#!/usr/bin/env bash
# migrate-generated-rules-keys.sh — detect and fix pre-contract `generated.rules`
# records (issue #2868).
#
# WHY THIS EXISTS
#
# The `generated.rules` contract (see register-generated-rules.sh) keys each
# record by the rule's bare filename INCLUDING `.md` and stores a bare-hex
# `content_hash`. Manifests written by blueprint 3.0.0 (format 3.2.0) predate
# it: keys are `architecture-patterns`, not `architecture-patterns.md`, and no
# record carries a hash. /blueprint:sync resolves "$RULES_DIR/$key", finds no
# file, and reports every rule missing — sync is silently blind. No format
# migration touches `generated.rules`, so upgrading to 3.4.0 does not fix it.
#
# WHAT IT DOES (idempotent; a second run is a no-op)
#
#   key_missing_extension  key lacks `.md` and "$RULES_DIR/<key>.md" exists
#                          -> re-key to `<key>.md`, keeping every other field
#   record_missing_hash    record has no `content_hash` and its file exists
#                          -> backfill the bare sha256 of the CURRENT file and
#                             set `status: "modified"` (the schema enum's word
#                             for user-edited). The file has been edited since
#                             generation and nothing recorded the original hash,
#                             so its content is taken as the user's, never
#                             overwritten.
#   key_unresolved         key lacks `.md` and no `<key>.md` exists -> left
#                          untouched, reported (WARN) for a human
#   key_conflict           both `<key>` and `<key>.md` are registered -> left
#                          untouched, reported (WARN) for a human
#   retired_key            the manifest carries a key an older skill or template
#                          wrote and the closed manifest schema rejects (see
#                          RETIRED_KEYS below; issue #3610) -> deleted. No
#                          current skill reads them. Runs whether or not
#                          generated.rules exists. Two values are kept safe:
#                          generated_artifacts stays while format_version is
#                          1.x (the v2.0 migration reads it), and a
#                          last_derived_at date moves to
#                          task_registry["derive-rules"].last_completed_at
#                          when that is empty. A key outside the list is never deleted: it
#                          may be a typo of a real one, which
#                          check-manifest-schema.py reports.
#
#   override_missing_extension
#                          a `custom_overrides.rules` name lacks `.md` and names
#                          a registered or existing rule -> add `.md`. Sync and
#                          generate-rules look the full key up in that list, so
#                          a bare name no longer protects a hand-edited rule.
#
# An existing `content_hash` is never overwritten; rule files are never touched.
#
# ── OUTPUT ────────────────────────────────────────────────────────────────────
#
# Structured KEY=VALUE per .claude/rules/structured-script-output.md:
#
#   MANIFEST, RULES_DIR, MODE=dry-run|apply, ENTRIES,
#   KEY_MISSING_EXTENSION, RECORD_MISSING_HASH, RETIRED_KEYS,
#   RETIRED_REMOVED (keys deleted; always 0 under --dry-run),
#   OVERRIDE_MISSING_EXTENSION, OVERRIDES_FIXED (always 0 under --dry-run),
#   UNRESOLVED, CONFLICTS,
#   MIGRATED (records rewritten; always 0 under --dry-run),
#   STATUS=OK|WARN|ERROR, REASON (non-OK only), ISSUE_COUNT, ISSUES:
#
# In dry-run every finding (retired keys included) is an issue. In apply mode only what is left behind
# (key_unresolved, key_conflict) is. Exit 0 on OK/WARN, 1 on ERROR, 2 on an
# unknown argument (a swallowed flag on a WRITING script — say `--dryrun` —
# would silently write; issue #2057).
#
# Usage:
#   migrate-generated-rules-keys.sh [--project-dir DIR] [--manifest PATH] [--dry-run]

set -u

SECTION="GENERATED RULES KEY MIGRATION"

usage() {
    cat >&2 <<'USAGE'
Usage: migrate-generated-rules-keys.sh [--project-dir DIR] [--manifest PATH] [--dry-run]

Re-keys pre-contract generated.rules entries (no .md extension) and backfills
missing content_hash values, and deletes retired manifest keys.
--dry-run reports without writing.
USAGE
}

project_dir="."
manifest=""
dry_run=false

bad_arg() { # <argument as given>
    printf 'migrate-generated-rules-keys.sh: unknown argument: %s\n' "$1" >&2
    usage
    exit 2
}

# A flag whose value is empty or missing is an unknown argument, never a silent
# default: `--project-dir=` root-anchors the rules dir, and a trailing
# `--manifest` used to `shift 2` past the end (which fails without shifting and
# loops forever) or fall back to the project manifest — a swallowed argument
# retargeting which file is written (#2057).
while [ $# -gt 0 ]; do
    case "$1" in
        --project-dir|--manifest)
            if [ $# -lt 2 ] || [ -z "$2" ]; then bad_arg "$1 (missing value)"; fi
            if [ "$1" = "--manifest" ]; then manifest="$2"; else project_dir="$2"; fi
            shift 2
            ;;
        --project-dir=*|--manifest=*)
            [ -n "${1#*=}" ] || bad_arg "$1 (empty value)"
            case "$1" in
                --manifest=*) manifest="${1#*=}" ;;
                *)            project_dir="${1#*=}" ;;
            esac
            shift
            ;;
        --dry-run)       dry_run=true; shift ;;
        -h|--help)       usage; exit 0 ;;
        *)               bad_arg "$1" ;;
    esac
done

mode="apply"
$dry_run && mode="dry-run"

[ -n "$manifest" ] || manifest="${project_dir%/}/docs/blueprint/manifest.json"

emit_fatal() { # <type> <message>
    printf '=== %s ===\n' "$SECTION"
    printf 'MANIFEST=%s\n' "$manifest"
    printf 'MODE=%s\n' "$mode"
    printf 'MIGRATED=0\n'
    printf 'STATUS=ERROR\n'
    printf 'REASON=%s: %s\n' "$1" "$2"
    printf 'ISSUE_COUNT=1\n'
    printf 'ISSUES:\n'
    printf '  - SEVERITY=ERROR TYPE=%s MSG=%s\n' "$1" "$2"
    printf '=== END %s ===\n' "$SECTION"
    exit 1
}

# No manifest means nothing to migrate — sync/status call this on any repo.
if [ ! -f "$manifest" ]; then
    printf '=== %s ===\n' "$SECTION"
    printf 'SOURCE=none\n'
    printf 'MODE=%s\n' "$mode"
    printf 'MIGRATED=0\n'
    printf 'STATUS=OK\n'
    printf 'ISSUE_COUNT=0\n'
    printf '=== END %s ===\n' "$SECTION"
    exit 0
fi

command -v jq >/dev/null 2>&1 || emit_fatal jq_missing "jq is required to read the manifest"
jq -e . "$manifest" >/dev/null 2>&1 || emit_fatal json_parse "manifest is not valid JSON: $manifest"

# Portable bare-hex sha256 (GNU `sha256sum`, BSD `shasum -a 256`) — the same
# form register-generated-rules.sh writes and blueprint-sync compares.
sha256_of() { # <file>
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" 2>/dev/null | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" 2>/dev/null | awk '{print $1}'
    else
        printf ''
    fi
}

# ── Retired keys (issue #3610) ───────────────────────────────────────────────
# Dot paths that older templates and skills wrote and the closed manifest schema
# does not accept. No current skill reads them, so the fix is to delete them. This runs
# before the generated.rules logic so it applies on every path, including a
# manifest with no generated.rules at all.
#   structure.has_ai_docs   v3.0.0 upgrade template, v1.0->v1.1 migration
#   generated_artifacts     derive-plans, blueprint-rules; also a real v1.x key,
#                           which v1.x-to-v2.0 Step 6 reads: kept on 1.x
#   import_metadata         derive-plans (now task_registry["derive-plans"])
#   derived_rules           derive-rules (now task_registry["derive-rules"])
#   generated.rules.<stat>  the same derive-rules block, written under
#                           generated.rules, where every key must be a rule file
#   id_registry.last_adr    ADR numbers come from the files on disk
RETIRED_KEYS=(
    structure.has_ai_docs
    structure.has_templates
    generated_artifacts
    import_metadata
    derived_rules
    generated.rules.last_derived_at
    generated.rules.commits_analyzed
    generated.rules.conventional_commits_percentage
    generated.rules.rules_generated
    generated.rules.rules_by_category
    generated.rules.source_commits
    id_registry.last_adr
)
retired_json="$(printf '%s\n' ${RETIRED_KEYS[@]+"${RETIRED_KEYS[@]}"} | jq -R . | jq -sc .)"
n_retired=0
retired_findings=()
while IFS= read -r rk; do
    [ -n "$rk" ] || continue
    n_retired=$((n_retired + 1))
    retired_findings+=("SEVERITY=WARN TYPE=retired_key KEY=$rk MSG=not in the manifest schema (retired, #3610); delete it")
done < <(jq -r --argjson keys "$retired_json" '
    . as $m | $keys[] | . as $k | split(".") as $p
    | select($k != "generated_artifacts"
        or (($m.format_version // "1") | tostring | test("^1(\\.|$)") | not))
    | select(($m | try getpath($p[:-1]) catch null) as $parent
        | ($parent | type) == "object" and ($parent | has($p[-1])))
    | $k' "$manifest")
retired_removed=0
if ! $dry_run && [ "$n_retired" -gt 0 ]; then
    tmp="${manifest}.tmp.$$"
    at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    # Only the paths found above: delpaths errors on a parent that is not an
    # object, which the select has already ruled out.
    found_json="$(printf '%s\n' ${retired_findings[@]+"${retired_findings[@]}"} | sed -E 's/.* KEY=([^ ]+) .*/\1/' | jq -R . | jq -sc .)"
    if jq --argjson keys "$found_json" --arg at "$at" '
        ([.derived_rules, (.generated | objects | .rules)]
            | map(objects | .last_derived_at | strings | select(test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T")))
            | first) as $derived_at
        | if $derived_at != null
              and (.task_registry | type) == "object"
              and (.task_registry["derive-rules"] | type) == "object"
              and .task_registry["derive-rules"].last_completed_at == null
          then .task_registry["derive-rules"].last_completed_at = $derived_at else . end
        | delpaths([$keys[] | split(".")])
        | .updated_at = $at
        ' "$manifest" >"$tmp" 2>/dev/null && [ -s "$tmp" ]; then
        mv "$tmp" "$manifest"
        retired_removed=$n_retired
    else
        rm -f "$tmp"
        emit_fatal manifest_write_failed "jq update failed for $manifest"
    fi
fi

rules_dir="$(jq -r '.structure.generated_rules_path // ".claude/rules/"' "$manifest" 2>/dev/null)"
[ -n "$rules_dir" ] && [ "$rules_dir" != "null" ] || rules_dir=".claude/rules/"
rules_dir="${rules_dir%/}"
rules_abs="${project_dir%/}/${rules_dir}"

# ── Override names without .md ───────────────────────────────────────────────
n_override=0
override_findings=()
override_names=()
while IFS= read -r name; do
    [ -n "$name" ] || continue
    if [ -f "${rules_abs}/${name}.md" ] || jq -e --arg k "$name" \
        '.generated.rules | objects | has($k) or has($k + ".md")' "$manifest" >/dev/null 2>&1; then
        n_override=$((n_override + 1))
        override_names+=("$name")
        override_findings+=("SEVERITY=WARN TYPE=override_missing_extension KEY=$name MSG=custom_overrides.rules names no .md, so the rule is not protected; rename to ${name}.md")
    fi
done < <(jq -r '.custom_overrides | objects | .rules | arrays | .[] | strings | select(endswith(".md") | not)' "$manifest")
overrides_fixed=0
if ! $dry_run && [ "$n_override" -gt 0 ]; then
    tmp="${manifest}.tmp.$$"
    at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    names_json="$(printf '%s\n' ${override_names[@]+"${override_names[@]}"} | jq -R . | jq -sc .)"
    if jq --argjson names "$names_json" --arg at "$at" '
        .custom_overrides.rules |= (map(. as $n | if ($names | index([$n])) then $n + ".md" else $n end)
            | reduce .[] as $n ([]; if index([$n]) then . else . + [$n] end))
        | .updated_at = $at
        ' "$manifest" >"$tmp" 2>/dev/null && [ -s "$tmp" ]; then
        mv "$tmp" "$manifest"
        overrides_fixed=$n_override
    else
        rm -f "$tmp"
        emit_fatal manifest_write_failed "jq update failed for $manifest"
    fi
fi

rules_type="$(jq -r '.generated.rules | type' "$manifest")"
if [ "$rules_type" != "object" ]; then
    # null (absent) is the common, clean case; any other shape is not ours to fix.
    printf '=== %s ===\n' "$SECTION"
    printf 'MANIFEST=%s\n' "$manifest"
    printf 'RULES_DIR=%s\n' "$rules_dir"
    printf 'MODE=%s\n' "$mode"
    printf 'ENTRIES=0\n'
    printf 'RETIRED_KEYS=%d\n' "$($dry_run && echo "$n_retired" || echo 0)"
    printf 'RETIRED_REMOVED=%d\n' "$retired_removed"
    printf 'OVERRIDE_MISSING_EXTENSION=%d\n' "$($dry_run && echo "$n_override" || echo 0)"
    printf 'OVERRIDES_FIXED=%d\n' "$overrides_fixed"
    printf 'MIGRATED=0\n'
    early=()
    $dry_run && early=(${retired_findings[@]+"${retired_findings[@]}"} ${override_findings[@]+"${override_findings[@]}"})
    if [ "$rules_type" != "null" ]; then
        early+=("SEVERITY=WARN TYPE=generated_rules_not_object MSG=generated.rules is a $rules_type, expected an object map")
    fi
    early_count=0
    for issue in ${early[@]+"${early[@]}"}; do early_count=$((early_count + 1)); done
    if [ "$early_count" -eq 0 ]; then
        printf 'STATUS=OK\n'
        printf 'ISSUE_COUNT=0\n'
    else
        first="${early[0]}"
        first_type="${first#*TYPE=}"; first_type="${first_type%% *}"
        reason="${first_type}: ${first#*MSG=}"
        reason="${reason:0:180}"
        [ "$early_count" -gt 1 ] && reason="${reason} (+$((early_count - 1)) more)"
        printf 'STATUS=WARN\n'
        printf 'REASON=%s\n' "$reason"
        printf 'ISSUE_COUNT=%d\n' "$early_count"
        printf 'ISSUES:\n'
        for issue in ${early[@]+"${early[@]}"}; do
            printf '  - %s\n' "$issue"
        done
    fi
    printf '=== END %s ===\n' "$SECTION"
    exit 0
fi

entries=0
n_ext=0
n_hash=0
n_unresolved=0
n_conflict=0
plan='{}'          # { "<old key>": {"to": "<new key>", "hash": "<hex or empty>"} }
findings=(${retired_findings[@]+"${retired_findings[@]}"} ${override_findings[@]+"${override_findings[@]}"})  # dry-run issues (every finding)
residual=()        # apply-mode issues (what is left behind)

while IFS=$'\t' read -r key has_hash; do
    [ -n "$key" ] || continue
    entries=$((entries + 1))

    case "$key" in
        *.md) target="$key" ;;
        *)    target="${key}.md" ;;
    esac

    if [ "$target" != "$key" ]; then
        if [ ! -f "${rules_abs}/${target}" ]; then
            n_unresolved=$((n_unresolved + 1))
            msg="SEVERITY=WARN TYPE=key_unresolved KEY=$key MSG=no file at ${rules_dir}/${target}; left untouched"
            findings+=("$msg"); residual+=("$msg")
            continue
        fi
        if jq -e --arg k "$target" '.generated.rules | has($k)' "$manifest" >/dev/null 2>&1; then
            n_conflict=$((n_conflict + 1))
            msg="SEVERITY=WARN TYPE=key_conflict KEY=$key MSG=$target is already registered; left untouched"
            findings+=("$msg"); residual+=("$msg")
            continue
        fi
        n_ext=$((n_ext + 1))
        findings+=("SEVERITY=WARN TYPE=key_missing_extension KEY=$key MSG=resolves to ${rules_dir}/${target}; re-key to $target")
    fi

    hash=""
    if [ "$has_hash" != "true" ] && [ -f "${rules_abs}/${target}" ]; then
        n_hash=$((n_hash + 1))
        findings+=("SEVERITY=WARN TYPE=record_missing_hash KEY=$key MSG=no content_hash; backfill from ${rules_dir}/${target} as modified")
        hash="$(sha256_of "${rules_abs}/${target}")"
        [ -n "$hash" ] || emit_fatal hash_unavailable "no sha256sum or shasum on PATH"
    fi

    if [ "$target" != "$key" ] || [ -n "$hash" ]; then
        plan="$(jq -c --arg k "$key" --arg to "$target" --arg h "$hash" \
            '. + {($k): {to: $to, hash: $h}}' <<<"$plan")"
    fi
done < <(jq -r --argjson retired "$retired_json" '.generated.rules | to_entries[]
    | select(("generated.rules." + .key) as $k | $retired | index($k) | not)
    | [.key, ((.value | type) == "object" and ((.value.content_hash // "") | tostring) != "" | tostring)]
    | @tsv' "$manifest")

migrated="$(jq 'length' <<<"$plan")"

if ! $dry_run && [ "$migrated" -gt 0 ]; then
    tmp="${manifest}.tmp.$$"
    at="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    if jq --argjson plan "$plan" --arg at "$at" '
        .generated.rules |= with_entries(
            ($plan[.key]) as $p
            | if $p == null then .
              else .key = $p.to
                   | .value = ((.value // {})
                       + (if $p.hash == "" then {} else {content_hash: $p.hash, status: "modified"} end))
              end)
        | .updated_at = $at
        ' "$manifest" >"$tmp" 2>/dev/null && [ -s "$tmp" ]; then
        mv "$tmp" "$manifest"
    else
        rm -f "$tmp"
        emit_fatal manifest_write_failed "jq update failed for $manifest"
    fi
fi
$dry_run && migrated=0

# `${arr[@]+"${arr[@]}"}`, never a bare "${arr[@]}": with `set -u`, bash < 4.4
# (macOS /bin/bash 3.2) treats an empty array as unbound and aborts — on exactly
# the clean / no-op paths sync and status run on every repo (PR #3052 review).
# The issue count comes from the scalar counters, not `${#issues[@]}`, so the
# empty case never touches an empty array at all.
if $dry_run; then
    issues=(${findings[@]+"${findings[@]}"})
    issue_count=$((n_retired + n_override + n_ext + n_hash + n_unresolved + n_conflict))
else
    issues=(${residual[@]+"${residual[@]}"})
    issue_count=$((n_unresolved + n_conflict))
fi

printf '=== %s ===\n' "$SECTION"
printf 'MANIFEST=%s\n' "$manifest"
printf 'RULES_DIR=%s\n' "$rules_dir"
printf 'MODE=%s\n' "$mode"
printf 'ENTRIES=%d\n' "$entries"
if $dry_run; then
    printf 'KEY_MISSING_EXTENSION=%d\n' "$n_ext"
    printf 'RECORD_MISSING_HASH=%d\n' "$n_hash"
else
    # After an apply, the fixable findings are fixed.
    printf 'KEY_MISSING_EXTENSION=0\n'
    printf 'RECORD_MISSING_HASH=0\n'
fi
if $dry_run; then
    printf 'RETIRED_KEYS=%d\n' "$n_retired"
else
    printf 'RETIRED_KEYS=0\n'
fi
printf 'RETIRED_REMOVED=%d\n' "$retired_removed"
printf 'OVERRIDE_MISSING_EXTENSION=%d\n' "$($dry_run && echo "$n_override" || echo 0)"
printf 'OVERRIDES_FIXED=%d\n' "$overrides_fixed"
printf 'UNRESOLVED=%d\n' "$n_unresolved"
printf 'CONFLICTS=%d\n' "$n_conflict"
printf 'MIGRATED=%d\n' "$migrated"
if [ "$issue_count" -eq 0 ]; then
    printf 'STATUS=OK\n'
    printf 'ISSUE_COUNT=0\n'
else
    first="${issues[0]}"
    first_type="${first#*TYPE=}"; first_type="${first_type%% *}"
    first_msg="${first#*MSG=}"
    reason="${first_type}: ${first_msg}"
    reason="${reason:0:180}"
    [ "$issue_count" -gt 1 ] && reason="${reason} (+$((issue_count - 1)) more)"
    printf 'STATUS=WARN\n'
    printf 'REASON=%s\n' "$reason"
    printf 'ISSUE_COUNT=%d\n' "$issue_count"
    printf 'ISSUES:\n'
    for issue in ${issues[@]+"${issues[@]}"}; do
        printf '  - %s\n' "$issue"
    done
fi
printf '=== END %s ===\n' "$SECTION"
exit 0
