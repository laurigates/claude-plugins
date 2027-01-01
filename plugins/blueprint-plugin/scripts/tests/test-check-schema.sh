#!/usr/bin/env bash
# shellcheck disable=SC2015   # file-level: `cond && ok … || notok …` is the
# deliberate assertion idiom across this repo's test scripts (ok/notok both
# exit 0, so the || branch only runs on a real failure). Must sit before the
# first command — see .claude/rules/shell-scripting.md.
#
# Regression tests for check-schema.py and hooks/validate-frontmatter.sh, the
# file-mode caller the PostToolUse dispatcher and the pre-commit hook share —
# the schema/hook reconciliation.
#
# Auto-discovered by scripts/run-skill-script-tests.sh via
# plugins/*-plugin/scripts/tests/test-*.sh.
#
# THE THREE DEFECTS THIS PINS (each one shipped, each one silent):
#
#   1. The schema spelled the back-reference `superseded_by`; the hook read
#      `superseded-by`. The "Superseded needs a replacement" check therefore
#      NEVER FIRED — docs/adrs/0014 sits Superseded with no back-link to this
#      day. A test asserting only "the hook exits 2 on a bad ADR" would have
#      passed throughout, so the assertion here is that the specific WARN is
#      RAISED on the hyphen spelling and that the underscore spelling is
#      called out rather than silently ignored.
#
#   2. All three former PreToolUse hooks read `.tool_input.content`, which Edit
#      does not carry (it sends old_string/new_string). Every Edit to a
#      PRD/ADR/PRP therefore skipped validation ENTIRELY while exiting 0 —
#      indistinguishable from a clean document. Pinned by feeding a real Edit
#      payload to check-schema.py --hook and requiring exit 2. (The hooks now
#      validate the file on disk after the edit; --hook mode stays supported.)
#
#   3. Not one ADR in this repo had frontmatter at line 1 (every block sat
#      below the H1), so no standard YAML parser could read them. Pinned by
#      requiring the body-position form to be REJECTED.
#
# SEMANTIC, NOT SYNTACTIC (.claude/rules/regression-testing.md): the schema is
# now the only description of these documents, so the assertions execute the
# validator and read its verdicts. A grep for a field name in the schema would
# pass against a schema nothing consumes — which is precisely the state before
# this change, when adr.schema.json was referenced by nothing at all.
set -u

# Neutralize inherited git context (issue #1745).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
CHECKER="${PLUGIN_DIR}/scripts/check-schema.py"
SCHEMA_DIR="${PLUGIN_DIR}/schemas"
HOOK_DIR="${PLUGIN_DIR}/hooks"

pass=0
fail=0
ok()    { pass=$((pass + 1)); printf 'ok   - %s\n' "$1"; }
notok() { fail=$((fail + 1)); printf 'FAIL - %s\n' "$1"; }

if ! command -v uv >/dev/null 2>&1; then
    printf 'SKIP - uv unavailable; check-schema.py needs it (or installed jsonschema + PyYAML)\n'
    exit 0
fi

WORK="$(mktemp -d)" || { echo "FATAL: mktemp failed" >&2; exit 1; }
[ -n "$WORK" ] && [ -d "$WORK" ] || { echo "FATAL: bad mktemp dir" >&2; exit 1; }
trap 'rm -rf "$WORK"' EXIT

run() { # <kind> <file> [extra args]
    uv run --quiet --script "$CHECKER" --kind "$1" --file "$2" "${@:3}" 2>&1
}

has_issue() { # <output> <substring> -- literal, never a regex
    printf '%s\n' "$1" | grep -qF -- "$2"
}

severity_of() { # <output> <substring> -> the SEVERITY= token on the matching row
    printf '%s\n' "$1" | grep -F -- "$2" | sed -n 's/.*SEVERITY=\([A-Z]*\).*/\1/p' | head -1
}

# --- fixtures -------------------------------------------------------------
good_adr() { # <path> [status line]
    cat > "$1" <<EOF
---
id: ADR-0099
created: 2026-01-01
modified: 2026-02-02
status: ${2:-Accepted}
deciders: team
domain: architecture
---

# ADR-0099: Title

## Context
c
## Decision
d
## Consequences
q
## Options Considered
o
## Related ADRs
r
EOF
}

# ==========================================================================
# Guard integrity — a conforming document must PASS. Without this every
# "rejected" assertion below could hold against a validator that rejects
# everything, and the suite would be worthless.
# ==========================================================================
good_adr "$WORK/good.md"
out="$(run adr "$WORK/good.md")"
has_issue "$out" "STATUS=OK" \
    && ok "guard integrity: a conforming ADR validates clean" \
    || notok "guard integrity: a conforming ADR validates clean -- got: $out"

has_issue "$out" "SCHEMA_APPLICABLE=true" \
    && ok "guard integrity: the schema was actually applied (not skipped)" \
    || notok "guard integrity: the schema was actually applied -- got: $out"

# ==========================================================================
# DEFECT 1 — the supersession check that never fired
# ==========================================================================
good_adr "$WORK/sup.md" "Superseded"
out="$(run adr "$WORK/sup.md")"
has_issue "$out" "superseded-by" \
    && ok "defect 1: Superseded without a back-reference is reported" \
    || notok "defect 1: Superseded without a back-reference is reported -- got: $out"

[ "$(severity_of "$out" "superseded-by")" = "WARN" ] \
    && ok "defect 1: the missing back-reference WARNs, never blocks" \
    || notok "defect 1: expected SEVERITY=WARN on the back-reference finding"

# The hyphen spelling is the one that satisfies it. If a future edit flipped
# the schema back to the underscore, this document would still be reported.
sed -e 's/^deciders: team/superseded-by: ADR-0100/' "$WORK/sup.md" > "$WORK/sup-ok.md"
out="$(run adr "$WORK/sup-ok.md")"
has_issue "$out" "superseded-by" \
    && notok "defect 1: hyphen superseded-by should satisfy the requirement" \
    || ok "defect 1: hyphen superseded-by satisfies the requirement"

# The underscore spelling must NOT satisfy it, and must say so — silently
# ignoring it is exactly how the original bug stayed invisible.
sed -e 's/^deciders: team/superseded_by: ADR-0100/' "$WORK/sup.md" > "$WORK/sup-us.md"
out="$(run adr "$WORK/sup-us.md")"
has_issue "$out" "superseded_by" \
    && ok "defect 1: the underscore spelling is called out, not ignored" \
    || notok "defect 1: the underscore spelling is called out -- got: $out"

has_issue "$out" "superseded-by" \
    && ok "defect 1: the underscore spelling does not satisfy the requirement" \
    || notok "defect 1: underscore wrongly satisfied the back-reference requirement"

# ==========================================================================
# DEFECT 2 — Edit was never validated
# ==========================================================================
good_adr "$WORK/edit.md"
payload="$(jq -n --arg f "$WORK/edit.md" \
    '{tool_name:"Edit",tool_input:{file_path:$f,old_string:"status: Accepted",new_string:"status: Bogus"}}')"
edit_rc=0
printf '%s' "$payload" | uv run --quiet --script "$CHECKER" --kind adr --hook >/dev/null 2>&1 || edit_rc=$?
[ "$edit_rc" -eq 2 ] \
    && ok "defect 2: an Edit introducing a violation is blocked (exit 2)" \
    || notok "defect 2: an Edit introducing a violation must exit 2 -- got $edit_rc"

# ...and an Edit that keeps the document valid must not block.
payload="$(jq -n --arg f "$WORK/edit.md" \
    '{tool_name:"Edit",tool_input:{file_path:$f,old_string:"status: Accepted",new_string:"status: Proposed"}}')"
edit_rc=0
printf '%s' "$payload" | uv run --quiet --script "$CHECKER" --kind adr --hook >/dev/null 2>&1 || edit_rc=$?
[ "$edit_rc" -eq 0 ] \
    && ok "defect 2: a benign Edit still passes" \
    || notok "defect 2: a benign Edit must exit 0 -- got $edit_rc"

# An Edit whose old_string is absent cannot be reconstructed -> fail open.
payload="$(jq -n --arg f "$WORK/edit.md" \
    '{tool_name:"Edit",tool_input:{file_path:$f,old_string:"nowhere-in-this-file",new_string:"x"}}')"
edit_rc=0
printf '%s' "$payload" | uv run --quiet --script "$CHECKER" --kind adr --hook >/dev/null 2>&1 || edit_rc=$?
[ "$edit_rc" -eq 0 ] \
    && ok "defect 2: an unreconstructable Edit fails open" \
    || notok "defect 2: an unreconstructable Edit must fail open -- got $edit_rc"

# ==========================================================================
# DEFECT 3 — frontmatter below the H1 is not frontmatter
# ==========================================================================
{
    printf '# ADR-0099: Title\n\n'
    cat "$WORK/good.md"
} > "$WORK/below.md"
out="$(run adr "$WORK/below.md")"
has_issue "$out" "frontmatter_missing" \
    && ok "defect 3: a metadata block below the H1 is rejected" \
    || notok "defect 3: a block below the H1 must be rejected -- got: $out"

# ==========================================================================
# #3992: a document that never had frontmatter warns; losing it is an ERROR
# ==========================================================================
legacy="$WORK/legacy"
mkdir -p "$legacy"
printf '# ADR-0001: Old\n\n**ID:** ADR-0001\n\n---\n\n## Context\n' > "$legacy/old.md"
cp "$WORK/good.md" "$legacy/had.md"
cp "$WORK/below.md" "$legacy/below.md"
git -C "$legacy" init -q
git -C "$legacy" add -A
git -C "$legacy" -c user.name=t -c user.email=t@example.com commit -qm init
printf '\nOne more line.\n' >> "$legacy/old.md"
printf '# ADR-0099: Title\n' > "$legacy/had.md"
printf '# ADR-0002: New\n' > "$legacy/new.md"
for case in "old WARN" "had ERROR" "below ERROR" "new ERROR"; do
    doc="${case% *}"
    want="${case#* }"
    got="$(severity_of "$(run adr "$legacy/$doc.md")" "frontmatter_missing")"
    [ "$got" = "$want" ] \
        && ok "#3992: frontmatter_missing on $doc.md is $want" \
        || notok "#3992: frontmatter_missing on $doc.md must be $want -- got: '$got'"
done
# In CI the change is already in HEAD, so the commit gate must not ask HEAD.
git -C "$legacy" -c user.name=t -c user.email=t@example.com commit -qam "drop the block"
for case in "WARN" "ERROR --strict"; do
    read -r want flag <<<"$case"
    got="$(severity_of "$(run adr "$legacy/had.md" ${flag:+"$flag"})" "frontmatter_missing")"
    [ "$got" = "$want" ] \
        && ok "#3992: a committed removal is $want ${flag:-at edit time}" \
        || notok "#3992: a committed removal must be $want ${flag:-at edit time} -- got: '$got'"
done
mkdir -p "$legacy/docs/adrs"
cp "$legacy/old.md" "$legacy/docs/adrs/0001-old.md"
git -C "$legacy" add docs
git -C "$legacy" -c user.name=t -c user.email=t@example.com commit -qm docs
# A subdirectory, because that is where GIT_DIR misleads `git -C`.
git -C "$legacy" worktree add -q "$WORK/legacy-wt" >/dev/null 2>&1
got="$(GIT_DIR="$legacy/.git/worktrees/legacy-wt" run adr "$WORK/legacy-wt/docs/adrs/0001-old.md")"
[ "$(severity_of "$got" "frontmatter_missing")" = "WARN" ] \
    && ok "#3992: the lookup works with the GIT_DIR git exports in a linked worktree" \
    || notok "#3992: GIT_DIR of a linked worktree must not hide the committed version -- got: $got"
if command -v uv >/dev/null 2>&1; then
    gate="${HOOK_DIR}/validate-frontmatter.sh"
    (cd "$legacy" && bash "$gate" docs/adrs/0001-old.md) >/dev/null 2>&1 \
        && ok "#3992: the edit-time hook passes a document that never had frontmatter" \
        || notok "#3992: the edit-time hook must pass a document that never had frontmatter"
    (cd "$legacy" && bash "$gate" --strict docs/adrs/0001-old.md) >/dev/null 2>&1 \
        && notok "#3992: the commit gate must fail on a committed document without frontmatter" \
        || ok "#3992: the commit gate fails on a committed document without frontmatter"
fi

# ==========================================================================
# Severity lives in the schema, not the hook
# ==========================================================================
# A `sed` that matches nothing still exits 0, so a renamed or absent heading
# would silently produce a fixture identical to the input and the assertion
# below would pass against a validator that checks nothing. `drop_section`
# deletes a `## ` heading and its body up to the next `## ` (no `+1d` guess
# about body length) and FAILS LOUDLY if the heading was not there.
drop_section() { # <infile> <outfile> <heading...>
    local in="$1" out="$2"; shift 2
    cp "$in" "$out"
    for h in "$@"; do
        grep -qxF "## $h" "$out" || { notok "fixture: '$in' has no '## $h' to drop"; return 1; }
        awk -v h="## $h" '
            $0 == h { drop = 1; next }
            /^## / { drop = 0 }
            !drop
        ' "$out" > "$out.tmp" && mv "$out.tmp" "$out"
    done
}

section_count() { grep -cE '^## ' "$1"; }

# good.md is the five-section shape every fixture below is derived from. If it
# ever stops being that, the derived fixtures mean something else.
[ "$(section_count "$WORK/good.md")" = "5" ] \
    && ok "fixture integrity: good.md carries all five sections" \
    || notok "fixture integrity: good.md must have 5 sections -- got $(section_count "$WORK/good.md")"

# Consequences (not Related ADRs) — ADR-0023 narrowed the required set to
# Context/Decision/Consequences, so a dropped `## Related ADRs` is now clean.
drop_section "$WORK/good.md" "$WORK/nosection.md" "Consequences"
[ "$(section_count "$WORK/nosection.md")" = "4" ] \
    && ok "fixture integrity: nosection.md dropped exactly one section" \
    || notok "fixture integrity: nosection.md must have 4 sections -- got $(section_count "$WORK/nosection.md")"
out="$(run adr "$WORK/nosection.md")"
[ "$(severity_of "$out" "/sections")" = "WARN" ] \
    && ok "severity: a missing required section WARNs (hook-block-vs-nudge)" \
    || notok "severity: a missing section must WARN -- got: $out"

# ADR-0023: the optional pair must NOT warn. Asserting both polarities keeps
# this from passing against a schema that requires nothing at all.
drop_section "$WORK/good.md" "$WORK/threesections.md" "Options Considered" "Related ADRs"
[ "$(section_count "$WORK/threesections.md")" = "3" ] \
    && ok "fixture integrity: threesections.md is exactly the required floor" \
    || notok "fixture integrity: threesections.md must have 3 sections -- got $(section_count "$WORK/threesections.md")"
out="$(run adr "$WORK/threesections.md")"
has_issue "$out" "STATUS=OK" \
    && ok "ADR-0023: Context/Decision/Consequences alone validates clean" \
    || notok "ADR-0023: the three-section floor must validate clean -- got: $out"

sed 's/^status: Accepted/status: Bogus/' "$WORK/good.md" > "$WORK/badstatus.md"
out="$(run adr "$WORK/badstatus.md")"
[ "$(severity_of "$out" "/frontmatter/status")" = "ERROR" ] \
    && ok "severity: an out-of-enum status is an ERROR" \
    || notok "severity: an out-of-enum status must ERROR -- got: $out"

# ==========================================================================
# The hooks declare no field list — the whole point of the reconciliation.
# A regrown enum / id regex / required-field list here is the regression.
# ==========================================================================
for hook in "${HOOK_DIR}/validate-frontmatter.sh" "${HOOK_DIR}/blueprint-doc-change.sh"; do
    if grep -Eq 'check_required_field|Valid values:|\^(ADR|PRD|PRP)-\[0-9\]' "$hook"; then
        notok "no field lists: $(basename "$hook") regrew a field list"
    else
        ok "no field lists: $(basename "$hook") declares none"
    fi
done

grep -q 'check-schema.py' "${HOOK_DIR}/validate-frontmatter.sh" \
    && ok "no field lists: the shared hook delegates to the validator" \
    || notok "no field lists: the shared hook must call check-schema.py"

# ==========================================================================
# validate-frontmatter.sh file mode — the PostToolUse dispatcher and the
# blueprint-doc-schemas pre-commit hook both call it with paths.
# ==========================================================================
VALIDATE="${HOOK_DIR}/validate-frontmatter.sh"
mkdir -p "$WORK/proj/docs/adrs"
cp "$WORK/good.md" "$WORK/proj/docs/adrs/0001-good.md"
sed 's/^status: Accepted/status: Bogus/' "$WORK/good.md" > "$WORK/proj/docs/adrs/0002-bad.md"
printf '# ADR index\n\n| ADR | Title |\n' > "$WORK/proj/docs/adrs/README.md"

out="$(cd "$WORK/proj" && bash "$VALIDATE" --strict docs/adrs/0001-good.md docs/adrs/README.md 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && [ -z "$out" ] \
    && ok "file mode: a valid ADR and the README index pass silently" \
    || notok "file mode: a valid ADR and README must pass silently -- rc=$rc out=$out"

out="$(cd "$WORK/proj" && bash "$VALIDATE" --strict docs/adrs/0001-good.md docs/adrs/0002-bad.md 2>&1)"; rc=$?
[ "$rc" -eq 1 ] && has_issue "$out" "DOCUMENT=docs/adrs/0002-bad.md" && has_issue "$out" "SEVERITY=ERROR" \
    && ok "file mode: an invalid ADR fails with exit 1 and names the document" \
    || notok "file mode: an invalid ADR must exit 1 naming it -- rc=$rc out=$out"

out="$(cd "$WORK/proj" && bash "$VALIDATE" docs/prds/missing.md src/app.ts 2>&1)"; rc=$?
[ "$rc" -eq 0 ] && [ -z "$out" ] \
    && ok "file mode: non-blueprint and missing paths are skipped" \
    || notok "file mode: non-blueprint and missing paths must be skipped -- rc=$rc out=$out"

if PATH=/usr/bin:/bin command -v uv >/dev/null 2>&1; then
    printf 'SKIP - uv is on /usr/bin:/bin, cannot simulate its absence\n'
else
    out="$(cd "$WORK/proj" && PATH=/usr/bin:/bin bash "$VALIDATE" --strict docs/adrs/0001-good.md 2>&1)"; rc=$?
    [ "$rc" -eq 1 ] && has_issue "$out" "needs uv" \
        && ok "file mode: --strict without uv fails closed instead of passing on a degraded validator" \
        || notok "file mode: --strict without uv must fail closed -- rc=$rc out=$out"
fi

# The published pre-commit hook must call that same entry point in --strict
# mode, and select documents (not their README index) — a typo here passes
# every consumer commit silently.
REPO_ROOT="$(cd "${PLUGIN_DIR}/../.." && pwd)"
manifest_check="$(uv run --quiet --with pyyaml python3 - "$REPO_ROOT/.pre-commit-hooks.yaml" <<'PY' 2>&1
import os, re, sys, yaml
hooks = {h["id"]: h for h in yaml.safe_load(open(sys.argv[1]))}
h = hooks.get("blueprint-doc-schemas")
if not h:
    sys.exit("missing hook id blueprint-doc-schemas")
script, *args = h["entry"].split()
root = os.path.dirname(sys.argv[1])
if not os.access(os.path.join(root, script), os.X_OK):
    sys.exit(f"entry {script} is not an executable file")
if args != ["--strict"]:
    sys.exit(f"entry must pass exactly --strict, got {args}")
def selected(path):
    return re.search(h["files"], path) and not re.search(h.get("exclude", "^$"), path)
for path, want in [("docs/adrs/0001-x.md", True), ("docs/prds/x.md", True),
                   ("docs/prps/x.md", True), ("docs/adrs/README.md", False),
                   ("docs/blueprint/manifest.json", False), ("src/docs/adrs/x.md", False)]:
    if bool(selected(path)) != want:
        sys.exit(f"files/exclude select {path}: {not want}, want {want}")
print("MANIFEST_OK")
PY
)"
has_issue "$manifest_check" "MANIFEST_OK" \
    && ok "pre-commit: blueprint-doc-schemas calls validate-frontmatter.sh --strict on docs, not READMEs" \
    || notok "pre-commit: .pre-commit-hooks.yaml blueprint-doc-schemas is miswired -- $manifest_check"

# ==========================================================================
# Schemas agree with each other on the shared cross-reference patterns.
# They are separate files by design, so nothing but a check keeps them equal.
# ==========================================================================
relates_patterns="$(for s in adr prd prp; do
    jq -r '.properties.frontmatter.properties["relates-to"].items.pattern' "${SCHEMA_DIR}/${s}.schema.json"
done | sort -u | wc -l | tr -d ' ')"
[ "$relates_patterns" = "1" ] \
    && ok "schema parity: relates-to uses one pattern across all three" \
    || notok "schema parity: relates-to patterns diverged across schemas"

# ADR ids: three or more digits, everywhere an ADR is referenced (#3000). The
# id/supersedes/superseded-by/extends fields once required four while
# relates-to accepted three, and the ADR scripts accept ADR-NNN-title.md, so a
# repo the scripts called valid failed the schema on every ADR.
adr_ref_patterns="$(jq -r '.properties.frontmatter.properties
    | [.id, .supersedes, .["superseded-by"], .extends] | map(.pattern) | unique | join(" ")' \
    "${SCHEMA_DIR}/adr.schema.json")"
relates_adr_digits="$(jq -r '.properties.frontmatter.properties["relates-to"].items.pattern' \
    "${SCHEMA_DIR}/adr.schema.json" | sed -E 's/.*-(\[0-9\][^$]*)\$$/\1/')"
[ "$adr_ref_patterns" = "^ADR-${relates_adr_digits}\$" ] \
    && ok "schema parity: id/supersedes/superseded-by/extends accept the ADR form relates-to accepts" \
    || notok "schema parity: ADR reference patterns ($adr_ref_patterns) differ from relates-to ($relates_adr_digits)"

awk '{print} /^status: Accepted$/ {print "supersedes: ADR-031"}' "$WORK/good.md" \
    | sed 's/^id: ADR-0099$/id: ADR-001/' > "$WORK/three-digit.md"
out="$(run adr "$WORK/three-digit.md")"
! has_issue "$out" "AT=/frontmatter/id " && ! has_issue "$out" "AT=/frontmatter/supersedes " \
    && has_issue "$out" "STATUS=OK" \
    && ok "ADR ids: ADR-001 with supersedes ADR-031 validates clean" \
    || notok "ADR ids: a three-digit id and supersedes must validate -- got: $out"

sed 's/^id: ADR-0099$/id: ADR-01/' "$WORK/good.md" > "$WORK/two-digit.md"
out="$(run adr "$WORK/two-digit.md")"
[ "$(severity_of "$out" "/frontmatter/id")" = "ERROR" ] \
    && ok "ADR ids: a two-digit id is still an ERROR" \
    || notok "ADR ids: ADR-01 must still ERROR -- got: $out"

for s in adr prd prp; do
    jq -e '.properties.sections and .properties.frontmatter' "${SCHEMA_DIR}/${s}.schema.json" >/dev/null 2>&1 \
        && ok "schema parity: ${s} projects both frontmatter and sections" \
        || notok "schema parity: ${s} must declare frontmatter and sections"
done

# ==========================================================================
# The five-section ADR template (#2702) — the ceiling ADR-0023 left unbuilt.
# The schema requires three sections; the template carries all five, so new
# ADRs get Options Considered / Related ADRs by construction, with no gate.
# ==========================================================================
TEMPLATE="${PLUGIN_DIR}/templates/adr-template.md"
DERIVE_DIR="${PLUGIN_DIR}/skills/blueprint-derive-plans"
if [ -f "$TEMPLATE" ]; then
    out="$(run adr "$TEMPLATE")"
    has_issue "$out" "STATUS=OK" && has_issue "$out" "ISSUE_COUNT=0" \
        && ok "adr template: validates clean against adr.schema.json" \
        || notok "adr template: must validate with STATUS=OK ISSUE_COUNT=0 -- got: $out"
    for h in Context Decision Consequences "Options Considered" "Related ADRs"; do
        grep -qxF -- "## $h" "$TEMPLATE" \
            && ok "adr template: carries '## $h'" \
            || notok "adr template: must carry a '## $h' heading"
    done
else
    notok "adr template: templates/adr-template.md must exist"
fi
for f in "$DERIVE_DIR/SKILL.md" "$DERIVE_DIR/REFERENCE.md" "${PLUGIN_DIR}/templates/adr-readme.md"; do
    rel="${f#"${PLUGIN_DIR}"/}"
    grep -qF "templates/adr-template.md" "$f" \
        && ok "adr template: $rel points at templates/adr-template.md" \
        || notok "adr template: $rel must point at templates/adr-template.md"
    grep -qF "adr.github.io/madr" "$f" \
        && notok "adr template: $rel still links the MADR template (headings do not match the schema)" \
        || ok "adr template: $rel no longer links MADR"
done
grep -qE '^## (Decision Drivers|Considered Options)$' "$DERIVE_DIR/REFERENCE.md" \
    && notok "adr template: derive-plans REFERENCE.md still emits MADR headings" \
    || ok "adr template: derive-plans REFERENCE.md emits no MADR headings"

# ==========================================================================
# Feature tracker: flat lists, flat keyed records and nested groups all
# validate. The schema used to accept an array only of categories, so every
# flat list, the form nearly every real tracker uses, failed as one error that
# quoted the whole collection.
# ==========================================================================
tracker() { # <features json> -- validate a tracker holding that collection
    jq -n --argjson f "$1" '{version: "1.1.0", last_updated: "2026-01-01",
        project: "p", source_document: "PRD.md", phases: [], features: $f}' >"$WORK/tracker.json"
    uv run --quiet --script "$CHECKER" --schema "${SCHEMA_DIR}/feature-tracker.schema.json" \
        --json-file "$WORK/tracker.json" 2>&1
}
accepts() { # <label> <features json>
    out="$(tracker "$2")"
    has_issue "$out" "STATUS=OK" && ok "tracker: accepts $1" || notok "tracker: must accept $1 -- got: $out"
}
rejects() { # <label> <features json> <expected message>
    out="$(tracker "$2")"
    has_issue "$out" "STATUS=ERROR" && has_issue "$out" "$3" \
        && ok "tracker: rejects $1" || notok "tracker: must reject $1 with '$3' -- got: $out"
}
accepts "a flat list"               '[{"id":"FR-001","title":"A","status":"complete","priority":"P0"}]'
accepts "a flat list keyed by code" '[{"code":"FR1.1","name":"A","status":"partial"}]'
accepts "an NFR id"                 '[{"id":"NFR-1","description":"A","status":"blocked"}]'
accepts "flat keyed records"        '{"FR-001":{"title":"A","status":"not_started"}}'
accepts "nested groups"             '{"FR1":{"name":"G","features":{"FR1.1":{"name":"A","status":"complete","phase":"phase-1"}}}}'
accepts "a prefixed group"          '{"FR-GL":{"name":"G","features":{"FR-GL-001":{"name":"A","status":"complete","phase":"phase-1"}}}}'
accepts "a group inside a group"    '{"FR1":{"name":"G","features":{"FR1.1":{"name":"S","features":{"FR1.1.1":{"name":"A","status":"complete","phase":"phase-1"}}}}}}'
rejects "a listed feature without an id" '[{"title":"A","status":"complete"}]' 'AT=/features/0 DETAIL=a listed feature needs an `id`'
rejects "a feature without a name"       '[{"id":"FR-001","status":"complete"}]' 'AT=/features/0 DETAIL=a feature needs a `name`'
rejects "a listed feature without a status" '[{"id":"FR-001","title":"A"}]' "AT=/features/0 DETAIL='status' is a required property"
rejects "an unknown status in a list"    '[{"id":"FR-001","title":"A","status":"implemented"}]' "AT=/features/0/status"
rejects "an unknown status in a record"  '{"FR-001":{"title":"A","status":"completed"}}' "AT=/features/FR-001/status"
rejects "an unknown status on a group"   '{"FR1":{"name":"G","status":"implemented","features":{}}}' "AT=/features/FR1/status"
accepts "a group with its own status"    '{"FR1":{"name":"G","status":"partial","features":{}}}'
rejects "an unknown status in a group"   '{"FR1":{"name":"G","features":{"FR1.1":{"name":"A","status":"done","phase":"phase-1"}}}}' "AT=/features/FR1/features/FR1.1/status"
rejects "a key that is not an FR code"   '{"login":{"title":"A","status":"complete"}}' "'login' does not match"
rejects "a string collection"            '"FR-001"' "AT=/features"

# ==========================================================================
# Degradation contract — a diagnostic must stay quiet rather than wrong.
# ==========================================================================
out="$(uv run --quiet --script "$CHECKER" --schema "${SCHEMA_DIR}/feature-tracker.schema.json" --json-file "$WORK/absent.json" 2>&1)"
has_issue "$out" "STATUS=OK" \
    && ok "degradation: a missing JSON document is OK, not an error" \
    || notok "degradation: a missing JSON document must be OK -- got: $out"

# No validator means nothing was checked, so the verdict is never OK (#4141).
# A stub module that raises ImportError stands in for a missing package, one at
# a time: the script must not report OK when only one of the two is there.
for missing in jsonschema yaml; do
    mkdir -p "$WORK/no-$missing"
    printf 'raise ImportError("stub")\n' > "$WORK/no-$missing/$missing.py"
    nv_rc=0
    out="$(PYTHONPATH="$WORK/no-$missing" uv run --quiet --script "$CHECKER" --kind adr --file "$WORK/good.md" 2>&1)" || nv_rc=$?
    has_issue "$out" "STATUS=WARN" && has_issue "$out" "TYPE=no_validator" \
        && has_issue "$out" "SCHEMA_APPLICABLE=false" && has_issue "$out" "HINT=uv run --script" && [ "$nv_rc" -eq 0 ] \
        && ok "degradation: without $missing the verdict is WARN no_validator, exit 0" \
        || notok "degradation: without $missing must be WARN no_validator -- rc=$nv_rc got: $out"
    mkdir -p "$WORK/docs/adrs" && cp "$WORK/good.md" "$WORK/docs/adrs/0099-good.md"
    nudge="$(PYTHONPATH="$WORK/no-$missing" bash "${HOOK_DIR}/validate-frontmatter.sh" "$WORK/docs/adrs/0099-good.md" 2>&1)" && nv_rc=0 || nv_rc=$?
    [ -z "$nudge" ] && [ "$nv_rc" -eq 0 ] \
        && ok "degradation: the edit hook stays quiet without $missing" \
        || notok "degradation: the edit hook must stay quiet without $missing -- rc=$nv_rc got: $nudge"
    if PYTHONPATH="$WORK/no-$missing" bash "${HOOK_DIR}/validate-frontmatter.sh" --strict "$WORK/docs/adrs/0099-good.md" >/dev/null 2>&1; then
        notok "degradation: --strict must fail when $missing is missing"
    else
        ok "degradation: --strict fails when $missing is missing"
    fi
done

# Each missing section is named, not six identical lines (#4141).
printf -- '---\nid: PRP-001\nstatus: Draft\ncreated: 2026-01-01\nmodified: 2026-01-01\nreviewed: 2026-01-01\nconfidence: 7\ndomain: x\n---\n# P\n\n## Test Strategy\n' > "$WORK/prp-sections.md"
out="$(run prp "$WORK/prp-sections.md")"
missing_named=true
for h in "Context Framing" "AI Documentation" "Implementation Blueprint" "Validation Gates" "Success Criteria"; do
    has_issue "$out" "'$h' is a required property" || missing_named=false
done
$missing_named && ! has_issue "$out" "'Test Strategy' is a required property" \
    && ok "messages: each missing PRP section is named" \
    || notok "messages: every missing PRP section must be named -- got: $out"

clean_rc=0
uv run --quiet --script "$CHECKER" --kind adr --file "$WORK/good.md" >/dev/null 2>&1 || clean_rc=$?
[ "$clean_rc" -eq 0 ] && ok "degradation: clean run exits 0 (parallel-safe)" \
                      || notok "degradation: clean run must exit 0 -- got $clean_rc"

printf '\nPASSED=%d FAILED=%d\n' "$pass" "$fail"
[ "$fail" -eq 0 ] || exit 1
