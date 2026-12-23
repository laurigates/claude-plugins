#!/usr/bin/env bash
# shellcheck disable=SC2015   # `cond && ok … || notok …` is this repo's
# assertion idiom: ok/notok both return 0. Must sit before the first command.
#
# The document templates and listing commands in the blueprint skills, run.
#
# prp-create's own PRP template had no `reviewed`/`domain`, a capitalised
# status and other section names than the readiness hook asks for, so
# /blueprint:prp-execute was blocked on every PRP written from it; derive-plans'
# PRD and PRP templates had no frontmatter at all. The ADR listing read only
# `date:`, which the ADR template does not write, and needed `fd`.
#
#   A  each template, with its placeholders filled, passes check-schema.py
#   B  the prp-create template passes hooks/check-prp-readiness.sh
#   C  the listing commands print the right rows under bash, and zsh if present
#
# Auto-discovered by scripts/run-skill-script-tests.sh.
set -u

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

PLUGIN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CHECKER="${PLUGIN_DIR}/scripts/check-schema.py"
SKILLS="${PLUGIN_DIR}/skills"

WORK="$(mktemp -d)" || exit 1
[ -n "$WORK" ] || exit 1
trap 'rm -rf "$WORK"' EXIT

pass=0
fail=0
ok()    { pass=$((pass + 1)); printf 'ok   - %s\n' "$1"; }
notok() { fail=$((fail + 1)); printf 'FAIL - %s\n' "$1"; }

# template <file> <heading>: the first ```markdown / ````markdown block under a heading
template() {
    awk -v h="$2" '
        $0 == h { hit = 1; next }
        hit && !open && /^````?markdown$/ { open = 1; fence = $0; sub(/markdown/, "", fence); next }
        open && $0 == fence { exit }
        open { print }
    ' "$1" | sed -E \
        -e 's/\{NNN\}|NNN/001/g' -e 's/ADR-\{number\}/ADR-0001/g' \
        -e 's/\{YYYY-MM-DD\}|YYYY-MM-DD|\{today\}|\{commit_date\}/2026-01-02/g' \
        -e 's/\{score\}\/10|N\/10/8\/10/g' \
        -e 's/^domain: .*/domain: authentication/'
}

mkdir -p "$WORK/docs/prps" "$WORK/docs/prds" "$WORK/docs/adrs"
template "$SKILLS/blueprint-prp-create/REFERENCE.md" '## PRP Structure' > "$WORK/docs/prps/create.md"
template "$SKILLS/blueprint-derive-plans/REFERENCE.md" '### PRP Template' > "$WORK/docs/prps/derive.md"
template "$SKILLS/blueprint-derive-plans/REFERENCE.md" '### PRD Template' > "$WORK/docs/prds/overview.md"
template "$SKILLS/blueprint-derive-plans/REFERENCE.md" '### ADR Template' > "$WORK/docs/adrs/0001-derived.md"

# ---- A ---------------------------------------------------------------------
if command -v uv >/dev/null 2>&1; then
    for pair in prp:prps/create.md prp:prps/derive.md prd:prds/overview.md adr:adrs/0001-derived.md; do
        out="$(uv run --quiet --script "$CHECKER" --kind "${pair%%:*}" --file "$WORK/docs/${pair#*:}" 2>&1)"
        # Staleness of the fixed dates is not a template defect.
        bad="$(printf '%s\n' "$out" | grep 'SEVERITY=' | grep -v 'reviewed' || true)"
        grep -q '^SCHEMA_APPLICABLE=true' <<<"$out" && [ -z "$bad" ] \
            && ok "A: ${pair#*:} passes the ${pair%%:*} schema" \
            || notok "A: ${pair#*:} fails the ${pair%%:*} schema -- $out"
    done
else
    printf 'SKIP - A: uv unavailable\n'
fi

# ---- B ---------------------------------------------------------------------
# A stub curl keeps the hook's reachability probe of example URLs offline.
mkdir -p "$WORK/bin"
printf '#!/bin/sh\nexit 0\n' > "$WORK/bin/curl"
chmod +x "$WORK/bin/curl"
err="$(cd "$WORK" && printf '{"tool_input":{"skill":"prp-execute","args":"create"}}' \
    | PATH="$WORK/bin:$PATH" bash "$PLUGIN_DIR/hooks/check-prp-readiness.sh" 2>&1)"
rc=$?
[ "$rc" -eq 0 ] && ok "B: a PRP from the prp-create template is executable" \
    || notok "B: readiness hook blocks the prp-create template (rc=$rc): $err"

# ---- C ---------------------------------------------------------------------
cat > "$WORK/docs/adrs/ADR-002-old.md" <<'MD'
# ADR-002: Old style

## Status

Superseded by ADR-0001

## Date

2024-05-05
MD
printf '# Index\n' > "$WORK/docs/adrs/README.md"
printf '# A report\n' > "$WORK/docs/adrs/notes.md"

bash_blocks() { awk '/^```bash$/ { b = 1; next } /^```$/ { b = 0 } b' "$1"; }

for sh in bash zsh; do
    command -v "$sh" >/dev/null 2>&1 || { printf 'SKIP - C: no %s\n' "$sh"; continue; }
    for doc in "$SKILLS/blueprint-adr-list/SKILL.md" "$PLUGIN_DIR/templates/adr-readme.md"; do
        name="${doc#"$PLUGIN_DIR"/}"
        bash_blocks "$doc" > "$WORK/list.sh"
        out="$(cd "$WORK" && "$sh" list.sh 2>&1)"
        grep -qF '| [0001](docs/adrs/0001-derived.md) | {Decision Title} | Accepted | 2026-01-02 | authentication |' <<<"$out" \
            && ok "C: $name lists a frontmatter ADR with its created date ($sh)" \
            || notok "C: $name frontmatter row ($sh) -- $out"
        grep -qF '| [002](docs/adrs/ADR-002-old.md) | Old style | Superseded by ADR-0001 | 2024-05-05 | - |' <<<"$out" \
            && ok "C: $name lists a section-style ADR-NNN file ($sh)" \
            || notok "C: $name section-style row ($sh) -- $out"
        [ "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" -eq 4 ] \
            && ok "C: $name skips files that are not ADRs ($sh)" \
            || notok "C: $name prints other rows ($sh) -- $out"
    done
    # An empty docs/prds must not stop the listing under zsh's nomatch.
    mv "$WORK/docs/prds/overview.md" "$WORK/overview.keep"
    bash_blocks "$SKILLS/blueprint-docs-list/SKILL.md" > "$WORK/list.sh"
    out="$(cd "$WORK" && "$sh" list.sh 2>&1)"
    mv "$WORK/overview.keep" "$WORK/docs/prds/overview.md"
    grep -qxF '### PRDS: 0 documents' <<<"$out" && grep -qxF -- '- draft: 2' <<<"$out" \
        && grep -qF '| [create](docs/prps/create.md) | Feature Name | draft | 8/10 |' <<<"$out" \
        && ok "C: docs-list survives an empty directory and counts statuses ($sh)" \
        || notok "C: docs-list ($sh) -- $out"
done

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
