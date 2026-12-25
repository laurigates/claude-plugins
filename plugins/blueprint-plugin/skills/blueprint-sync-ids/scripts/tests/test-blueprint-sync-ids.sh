#!/usr/bin/env bash
# shellcheck disable=SC2015  # file-level: `[ -n "$d" ] && [ -d "$d" ] || fail` is the mktemp guard idiom; fail exits
# Regression test for blueprint-sync-ids.sh (issue #1553).
# Plants a fixture doc tree under a mktemp project dir and asserts the
# semantic invariants: an ADR whose frontmatter id (ADR-0007) disagrees
# with its filename-derived expectation (0009-*.md -> ADR-0009) is flagged
# MISMATCH and drives STATUS=ERROR; an ADR whose id matches its filename
# passes silently; a PRD missing an id is NEEDS_ID; and the github_issues
# reverse index is built from the manifest registry.
# Exit 0 on success, non-zero on failure. SKIP (exit 0) if jq absent.

set -uo pipefail
# As a commit hook in a linked worktree this inherits GIT_DIR, and `git init` in a
# fixture would then re-initialise the real repository as bare (#4173).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
audit_script="${script_dir}/../blueprint-sync-ids.sh"

fail() { echo "FAIL: $1" >&2; exit 1; }
pass() { echo "PASS: $1"; }

if ! command -v jq >/dev/null 2>&1; then
  echo "SKIP: jq not installed; cannot run blueprint-sync-ids tests"
  exit 0
fi

[ -f "$audit_script" ] || fail "blueprint-sync-ids.sh not found at $audit_script"

proj="$(mktemp -d)" || fail "mktemp failed"
[ -n "$proj" ] && [ -d "$proj" ] || fail "bad sandbox dir"
home="$(mktemp -d)" || fail "mktemp failed"
[ -n "$home" ] && [ -d "$home" ] || fail "bad sandbox dir"
trap 'rm -rf "$proj" "$home"' EXIT

mkdir -p "${proj}/docs/prds" "${proj}/docs/adrs" "${proj}/docs/prps" \
         "${proj}/docs/blueprint/work-orders"

# ADR with a matching id (0008-*.md -> ADR-0008) — should pass.
cat > "${proj}/docs/adrs/0008-session-storage.md" <<'MD'
---
id: ADR-0008
status: Accepted
---
# ADR-0008: Session Storage
MD

# ADR with a MISMATCHED id (filename says 0009 -> ADR-0009, frontmatter says ADR-0007).
cat > "${proj}/docs/adrs/0009-database-migration.md" <<'MD'
---
id: ADR-0007
status: Accepted
---
# ADR-0009: Database Migration
MD

# PRD missing an id -> NEEDS_ID.
cat > "${proj}/docs/prds/payment-flow.md" <<'MD'
---
status: Active
---
# Payment Flow
MD

# Manifest with a documents registry carrying github_issues for the reverse index.
cat > "${proj}/docs/blueprint/manifest.json" <<'JSON'
{
  "id_registry": {
    "documents": {
      "PRD-001": { "github_issues": [42] },
      "PRP-002": { "github_issues": [42] },
      "WO-003":  { "github_issues": [45] }
    }
  }
}
JSON

out="$(bash "$audit_script" --home-dir "$home" --project-dir "$proj")"

# Invariant 1: the planted MISMATCH is flagged AND drives STATUS=ERROR.
grep -q "^ADR_MISMATCH=1$" <<<"$out" \
  || fail "expected ADR_MISMATCH=1, got:\n$out"
grep -q "TYPE=id_mismatch.*HAS=ADR-0007 EXPECTED=ADR-0009" <<<"$out" \
  || fail "expected an id_mismatch issue (HAS=ADR-0007 EXPECTED=ADR-0009), got:\n$out"
grep -q "^STATUS=ERROR$" <<<"$out" \
  || fail "expected STATUS=ERROR with a mismatch present, got:\n$out"
pass "mismatched ADR id is flagged and drives STATUS=ERROR"

# Invariant 2: the matching ADR id passes (counted, not flagged).
grep -q "^ADR_WITH_ID=1$" <<<"$out" \
  || fail "expected ADR_WITH_ID=1 for the matching ADR, got:\n$out"
# The fixture registry has no ADR-0008 entry, so an `unregistered` row for it
# is expected (issue #2866); it must not appear in any id-shape issue.
id_issues="$(grep -E "TYPE=(id_mismatch|needs_id|duplicate_id)" <<<"$out" || true)"
grep -q "0008-session-storage.md" <<<"$id_issues" \
  && fail "the matching ADR (0008) must not appear in any id issue line:\n$out"
pass "matching ADR id passes without an issue"

# Invariant 3: the id-less PRD is NEEDS_ID.
grep -q "^PRD_NEEDS_ID=1$" <<<"$out" \
  || fail "expected PRD_NEEDS_ID=1 for the id-less PRD, got:\n$out"
pass "PRD missing an id is reported as NEEDS_ID"

# Invariant 4: the reverse github_issues index groups by issue (42, 45 -> 2).
grep -q "^GH_ISSUE_MAPPINGS=2$" <<<"$out" \
  || fail "expected GH_ISSUE_MAPPINGS=2 (issues 42 and 45), got:\n$out"
grep -q "^MANIFEST_PRESENT=true$" <<<"$out" \
  || fail "expected MANIFEST_PRESENT=true, got:\n$out"
pass "reverse github_issues index built from manifest registry"

# Counter-case: a clean tree (no mismatch, no missing ids) exits 0 / STATUS=OK.
proj2="$(mktemp -d)" || fail "mktemp failed"
[ -n "$proj2" ] && [ -d "$proj2" ] || fail "bad sandbox dir"
mkdir -p "${proj2}/docs/adrs"
cat > "${proj2}/docs/adrs/0001-ok.md" <<'MD'
---
id: ADR-0001
---
# ADR-0001: Ok
MD
out2="$(bash "$audit_script" --home-dir "$home" --project-dir "$proj2")"
rc2=$?
grep -q "^STATUS=OK$" <<<"$out2" \
  || fail "expected STATUS=OK for a clean tree, got:\n$out2"
[ "$rc2" -eq 0 ] || fail "expected exit 0 for a clean tree, got $rc2"
rm -rf "$proj2"
pass "clean tree yields STATUS=OK and exit 0"

# ==============================================================================
# Issue #2866 — a thelma-shaped tree reported STATUS=OK with 0 issues.
# ADR-NNN-title.md naming in docs/adr/, a duplicate PRP-010, a swapped registry
# pair, unregistered documents, a registry path missing on disk, stale counters.
# ==============================================================================

# The structured-output validator lives at the repo root; a plugin installed on
# its own does not ship it, so the contract assertion runs only when present.
contract="${script_dir}/../../../../../../scripts/check-structured-output-contract.sh"
validate_contract() { # <label> <output>
  [ -f "$contract" ] || return 0
  printf '%s\n' "$2" | bash "$contract" --validate - >/dev/null 2>&1 \
    || fail "$1: output violates the structured-output contract:\n$2"
  pass "$1: output satisfies the structured-output contract"
}

proj3="$(mktemp -d)"
[ -n "$proj3" ] || fail "mktemp failed"
trap 'rm -rf "$proj" "$home" "$proj3"' EXIT
mkdir -p "${proj3}/docs/adr" "${proj3}/docs/prps" "${proj3}/docs/prds" "${proj3}/docs/blueprint"

write_doc() { # <path> <id-or-empty>
  if [ -n "$2" ]; then
    printf -- '---\nid: %s\nstatus: Accepted\n---\n# Doc\n' "$2" > "${proj3}/$1"
  else
    printf -- '---\nstatus: Accepted\n---\n# Doc\n' > "${proj3}/$1"
  fi
}
write_doc docs/adr/ADR-001-progressive-rendering.md ADR-001
write_doc docs/adr/ADR-002-analysis-workspace.md ""
write_doc docs/adr/ADR-003-tiles.md ADR-003
write_doc docs/adr/decision-without-number.md ADR-004
printf '# ADRs\n' > "${proj3}/docs/adr/README.md"
write_doc docs/prps/gemini-embedding-2-evaluation.md PRP-010
write_doc docs/prps/theme-curation-consolidation.md PRP-010
write_doc docs/prps/openfeature-integration-prp.md PRP-008
write_doc docs/prps/hierarchy-aware-duplicate-detection.md PRP-009
write_doc docs/prds/discovery.md PRD-001

cat > "${proj3}/docs/blueprint/manifest.json" <<'JSON'
{
  "id_registry": {
    "last_prd": 1,
    "last_prp": 9,
    "last_adr": 2,
    "documents": {
      "PRD-001": { "path": "docs/prds/discovery.md" },
      "ADR-001": { "path": "docs/adr/ADR-001-progressive-rendering.md" },
      "PRP-008": { "path": "docs/prps/hierarchy-aware-duplicate-detection.md" },
      "PRP-009": { "path": "docs/prps/openfeature-integration-prp.md" },
      "PRP-011": { "path": "docs/prps/removed-long-ago.md" }
    }
  }
}
JSON

out3="$(bash "$audit_script" --home-dir "$home" --project-dir "$proj3")"
rc3=$?

# ADR-NNN-title.md files are examined, from docs/adr/, with a frontmatter fallback.
grep -q "^ADR_DIR=docs/adr$" <<<"$out3" \
  || fail "expected ADR_DIR=docs/adr (docs/adrs absent), got:\n$out3"
grep -q "^ADR_WITH_ID=3$" <<<"$out3" \
  || fail "expected ADR_WITH_ID=3 (ADR-001, ADR-003, frontmatter-only ADR-004), got:\n$out3"
grep -q "^ADR_NEEDS_ID=1$" <<<"$out3" \
  || fail "expected ADR_NEEDS_ID=1 for the id-less ADR-002, got:\n$out3"
grep -q "TYPE=needs_id .*ADR-002-analysis-workspace.md KIND=ADR EXPECTED=ADR-002" <<<"$out3" \
  || fail "expected needs_id EXPECTED=ADR-002 derived from the ADR-NNN- filename, got:\n$out3"
grep -q "^ADR_FRONTMATTER_ONLY=1$" <<<"$out3" \
  || fail "expected ADR_FRONTMATTER_ONLY=1, got:\n$out3"
pass "ADR-NNN-title.md basenames are examined, with a frontmatter-id fallback"

# Duplicate PRP-010.
grep -q "^DUPLICATE_IDS=1$" <<<"$out3" \
  || fail "expected DUPLICATE_IDS=1, got:\n$out3"
echo "$out3" | grep "TYPE=duplicate_id KIND=PRP ID=PRP-010" | grep "gemini-embedding-2-evaluation.md" \
  | grep -q "theme-curation-consolidation.md" \
  || fail "expected duplicate_id naming both PRP-010 docs, got:\n$out3"
pass "duplicate frontmatter id within a kind is an ERROR naming both docs"

# Swapped registry pair: both docs flagged.
grep -q "^REGISTRY_PRESENT=true$" <<<"$out3" \
  || fail "expected REGISTRY_PRESENT=true, got:\n$out3"
grep -q "^REGISTRY_ID_PATH_MISMATCH=2$" <<<"$out3" \
  || fail "expected REGISTRY_ID_PATH_MISMATCH=2 for the swapped pair, got:\n$out3"
# The engine (#3552) names the path each id is registered under now.
grep -q "SEVERITY=ERROR TYPE=id_path_mismatch DOC=docs/prps/openfeature-integration-prp.md HAS=PRP-008 REGISTRY_PATH=docs/prps/hierarchy-aware-duplicate-detection.md" <<<"$out3" \
  || fail "expected id_path_mismatch for openfeature (HAS=PRP-008, registered at hierarchy), got:\n$out3"
grep -q "SEVERITY=ERROR TYPE=id_path_mismatch DOC=docs/prps/hierarchy-aware-duplicate-detection.md HAS=PRP-009 REGISTRY_PATH=docs/prps/openfeature-integration-prp.md" <<<"$out3" \
  || fail "expected id_path_mismatch for hierarchy (HAS=PRP-009, registered at openfeature), got:\n$out3"
pass "a swapped registry id<->path pair is an ERROR on both docs"

# Unregistered documents: ADR-003, ADR-004 (docs/adr/, outside the engine's
# scan set) and PRP-010 once — the engine registers one of a duplicated pair;
# the duplicate itself is the duplicate_id row.
grep -q "^REGISTRY_UNREGISTERED=3$" <<<"$out3" \
  || fail "expected REGISTRY_UNREGISTERED=3, got:\n$out3"
grep -q "SEVERITY=WARN TYPE=unregistered DOC=docs/adr/ADR-003-tiles.md KIND=ADR ID=ADR-003" <<<"$out3" \
  || fail "expected ADR-003 reported unregistered, got:\n$out3"
echo "$out3" | grep "TYPE=unregistered" | grep -qE "ADR-001-progressive-rendering|discovery.md" \
  && fail "registered documents must not be reported unregistered:\n$out3"
pass "documents on disk but absent from id_registry are WARN unregistered"

# Registry path missing on disk.
grep -q "SEVERITY=ERROR TYPE=registry_path_missing ID=PRP-011 PATH=docs/prps/removed-long-ago.md" <<<"$out3" \
  || fail "expected registry_path_missing for PRP-011, got:\n$out3"
pass "a registry path missing on disk is an ERROR"

# Stale counters: last_adr=2 < ADR-004, last_prp=9 < PRP-010; last_prd=1 is current.
grep -q "^COUNTER_STALE=2$" <<<"$out3" \
  || fail "expected COUNTER_STALE=2, got:\n$out3"
grep -q "TYPE=counter_stale COUNTER=last_adr VALUE=2 MAX_ON_DISK=ADR-4" <<<"$out3" \
  || fail "expected counter_stale for last_adr, got:\n$out3"
grep -q "TYPE=counter_stale COUNTER=last_prp VALUE=9 MAX_ON_DISK=PRP-10" <<<"$out3" \
  || fail "expected counter_stale for last_prp, got:\n$out3"
grep -q "COUNTER=last_prd" <<<"$out3" \
  && fail "last_prd=1 equals the highest PRD on disk and must not be stale:\n$out3"
pass "last_* counters below the highest id on disk are WARN counter_stale"

# Roll-up: ERROR, exit 1, REASON= naming the first ERROR finding.
grep -q "^STATUS=ERROR$" <<<"$out3" || fail "expected STATUS=ERROR, got:\n$out3"
[ "$rc3" -eq 1 ] || fail "expected exit 1 on ERROR, got $rc3"
grep -q "^REASON=duplicate_id: KIND=PRP ID=PRP-010" <<<"$out3" \
  || fail "expected REASON=duplicate_id: ..., got:\n$out3"
pass "thelma-shaped tree rolls up to STATUS=ERROR with a REASON="
validate_contract "thelma-shaped tree" "$out3"

# --- Absent registry: this repo's own manifest shape (no id_registry) ---------
proj4="$(mktemp -d)"
[ -n "$proj4" ] || fail "mktemp failed"
trap 'rm -rf "$proj" "$home" "$proj3" "$proj4"' EXIT
mkdir -p "${proj4}/docs/adrs" "${proj4}/docs/prps" "${proj4}/docs/blueprint"
printf -- '---\nid: ADR-001\n---\n# ADR-001\n' > "${proj4}/docs/adrs/ADR-001-first.md"
printf -- '---\nid: ADR-0002\n---\n# ADR-0002\n' > "${proj4}/docs/adrs/0002-second.md"
printf -- '---\nid: PRP-001\n---\n# PRP\n' > "${proj4}/docs/prps/one.md"
for manifest_body in \
  '{ "format_version": "3.3.0", "task_registry": {} }' \
  '{ "format_version": "3.3.0", "id_registry": null }' \
  '{ "format_version": "3.3.0", "id_registry": { "last_adr": 0, "last_prp": 0 } }' \
  '{ "format_version": "3.3.0", "id_registry": { "last_adr": 0, "documents": null } }'; do
  printf '%s\n' "$manifest_body" > "${proj4}/docs/blueprint/manifest.json"
  out4="$(bash "$audit_script" --home-dir "$home" --project-dir "$proj4" 2>&1)"
  rc4=$?
  [ "$rc4" -eq 0 ] || fail "absent registry must exit 0 (manifest: $manifest_body), got $rc4:\n$out4"
  grep -q "^REGISTRY_PRESENT=false$" <<<"$out4" \
    || fail "expected REGISTRY_PRESENT=false (manifest: $manifest_body), got:\n$out4"
  grep -qE "TYPE=(unregistered|counter_stale|id_path_mismatch|registry_path_missing)" <<<"$out4" \
    && fail "absent registry must emit no registry rows (manifest: $manifest_body):\n$out4"
  grep -q "^STATUS=OK$" <<<"$out4" \
    || fail "expected STATUS=OK with no registry (manifest: $manifest_body), got:\n$out4"
  grep -q "^ADR_WITH_ID=2$" <<<"$out4" \
    || fail "expected both ADR namings counted (manifest: $manifest_body), got:\n$out4"
  grep -qiE "jq: error|null \(null\)" <<<"$out4" \
    && fail "a null registry must not surface a jq error (manifest: $manifest_body):\n$out4"
done
pass "absent or null id_registry/documents: REGISTRY_PRESENT=false, no registry rows, exit 0"
validate_contract "absent registry" "$out4"

# --- An index README's fenced template is not an ADR (#3549) -------------------
# The audit read ids with `head -50 | grep '^id:'`, so a fenced `id: ADR-NNNN`
# format example within an index README's first 50 lines counted as a
# frontmatter-only ADR claim. It now uses the shared frontmatter parser, which
# reads frontmatter only when it opens the file.
proj5="$(mktemp -d)"
[ -n "$proj5" ] || fail "mktemp failed"
trap 'rm -rf "$proj" "$home" "$proj3" "$proj4" "$proj5"' EXIT
mkdir -p "${proj5}/docs/adrs" "${proj5}/docs/blueprint"
printf -- '---\nid: ADR-0001\nstatus: Accepted\n---\n# ADR-0001\n' > "${proj5}/docs/adrs/0001-first.md"
# shellcheck disable=SC2016  # literal markdown fence
printf -- '# ADR index\n\nTemplate:\n\n```markdown\n---\nid: ADR-NNNN\ntitle: "ADR-NNNN: Title"\n---\n```\n' > "${proj5}/docs/adrs/README.md"
printf '{ "format_version": "3.3.0" }\n' > "${proj5}/docs/blueprint/manifest.json"
out5="$(bash "$audit_script" --home-dir "$home" --project-dir "$proj5" 2>&1)"
grep -q "ADR-NNNN" <<<"$out5" && fail "fenced template in README reported as an ADR:\n$out5"
grep -q "^ADR_WITH_ID=1$" <<<"$out5" || fail "expected ADR_WITH_ID=1, got:\n$out5"
grep -q "^ADR_FRONTMATTER_ONLY=0$" <<<"$out5" || fail "expected ADR_FRONTMATTER_ONLY=0, got:\n$out5"
pass "a fenced id template in an index README is not read as an ADR"

# ==============================================================================
# #3552 — the audit reports what the id-registry engine would change.
# ==============================================================================
skill_md="${script_dir}/../../SKILL.md"
adr_numbers="${script_dir}/../../../blueprint-adr-validate/scripts/check-adr-numbers.sh"
proj6="$(mktemp -d)" || fail "mktemp failed"
[ -n "$proj6" ] && [ -d "$proj6" ] || fail "bad sandbox dir"
proj6="$(cd -P -- "$proj6" && pwd -P)" || fail "cannot resolve sandbox dir"
trap 'rm -rf "$proj" "$home" "$proj3" "$proj4" "$proj5" "$proj6"' EXIT
mkdir -p "${proj6}/docs/adrs" "${proj6}/docs/prps" "${proj6}/docs/blueprint/work-orders"
printf -- '---\nid: ADR-0099\nstatus: Accepted\n---\n# Re-ided\n' > "${proj6}/docs/adrs/0099-reid.md"
printf -- '---\nid: PRP-001\nstatus: Ready\n---\n# PRP one\n' > "${proj6}/docs/prps/001-one.md"
# shellcheck disable=SC2016  # literal markdown fence
printf -- '# ADR index\n\n```markdown\n---\nid: ADR-NNNN\n---\n```\n' > "${proj6}/docs/adrs/README.md"
printf 'docs/blueprint/work-orders/\n' > "${proj6}/.gitignore"
git -C "$proj6" init -q
git -C "$proj6" add -- .gitignore docs
git -C "$proj6" -c user.name=t -c user.email=t@example.invalid commit -q -m fixture
cat > "${proj6}/docs/blueprint/manifest.json" <<'JSON'
{
  "id_registry": {
    "last_prd": 0,
    "last_prp": 1,
    "documents": {
      "ADR-NNNN": { "path": "docs/adrs/README.md", "title": "ADR-NNNN: Title", "status": "Proposed" },
      "ADR-0019": { "path": "docs/adrs/0099-reid.md", "title": "Re-ided", "status": "Accepted" },
      "ADR-0099": { "path": "docs/adrs/0099-reid.md", "title": "Re-ided", "status": "Accepted", "relates_to": [], "github_issues": [] },
      "PRP-001": { "path": "docs/prps/001-one.md", "title": "PRP one", "status": "Ready", "relates_to": [], "github_issues": [] },
      "WO-001": { "path": "docs/blueprint/work-orders/001-task.md", "title": "Task", "implements": ["PRP-001"], "github_issues": [4] }
    },
    "github_issues": { "4": ["PRP-001", "WO-001"] }
  }
}
JSON
out6="$(bash "$audit_script" --home-dir "$home" --project-dir "$proj6" 2>&1)"
grep -q "SEVERITY=ERROR TYPE=registry_id_absent ID=ADR-NNNN" <<<"$out6" \
  || fail "expected registry_id_absent for the planted ADR-NNNN, got:\n$out6"
pass "a planted junk ADR-NNNN -> README.md entry is ERROR registry_id_absent"
grep -q "SEVERITY=ERROR TYPE=registry_id_absent ID=ADR-0019 PATH=docs/adrs/0099-reid.md HAS=ADR-0099" <<<"$out6" \
  || fail "expected ADR-0019 registry_id_absent (path carries ADR-0099), got:\n$out6"
grep -q "registry_id_absent ID=ADR-0099" <<<"$out6" && fail "ADR-0099 carries its id and must not be reported:\n$out6"
pass "two ids sharing one path: the one the frontmatter does not carry is registry_id_absent"
grep -q "SEVERITY=INFO TYPE=registry_path_ignored ID=WO-001 PATH=docs/blueprint/work-orders/001-task.md" <<<"$out6" \
  || fail "expected INFO registry_path_ignored for the git-ignored WO, got:\n$out6"
grep -q "TYPE=registry_path_missing ID=WO-001" <<<"$out6" && fail "a git-ignored WO path must not be registry_path_missing:\n$out6"
pass "a git-ignored, absent WO entry is INFO registry_path_ignored"
grep -q "^REGISTRY_ID_ABSENT=2$" <<<"$out6" || fail "expected REGISTRY_ID_ABSENT=2, got:\n$out6"
grep -q "^STATUS=ERROR$" <<<"$out6" || fail "expected STATUS=ERROR, got:\n$out6"
validate_contract "engine drift" "$out6"

# A deleted ADR keeps its entry (it reserves the number): INFO, not ERROR.
printf -- '---\nid: ADR-0012\nstatus: Accepted\n---\n# Twelve\n' > "${proj6}/docs/adrs/0012-twelve.md"
printf -- '---\nid: PRP-009\nstatus: Ready\n---\n# Nine\n' > "${proj6}/docs/prps/009-nine.md"
git -C "$proj6" add -- docs/adrs/0012-twelve.md docs/prps/009-nine.md
git -C "$proj6" -c user.name=t -c user.email=t@example.invalid commit -q -m add
git -C "$proj6" rm -q -- docs/adrs/0012-twelve.md docs/prps/009-nine.md
git -C "$proj6" -c user.name=t -c user.email=t@example.invalid commit -q -m delete
cat > "${proj6}/docs/blueprint/manifest.json" <<'JSON'
{
  "id_registry": {
    "last_prd": 0,
    "last_prp": 9,
    "documents": {
      "ADR-0012": { "path": "docs/adrs/0012-twelve.md", "title": "Twelve", "status": "Accepted" },
      "PRP-001": { "path": "docs/prps/001-one.md", "title": "PRP one", "status": "Ready", "relates_to": [], "github_issues": [] },
      "PRP-009": { "path": "docs/prps/009-nine.md", "title": "Nine", "status": "Ready", "github_issues": [7] }
    },
    "github_issues": { "7": ["PRP-009"] }
  }
}
JSON
out7="$(bash "$audit_script" --home-dir "$home" --project-dir "$proj6" 2>&1)"
grep -q "SEVERITY=INFO TYPE=adr_number_reserved ID=ADR-0012" <<<"$out7" \
  || fail "expected INFO adr_number_reserved for the deleted ADR-0012, got:\n$out7"
grep -q "SEVERITY=ERROR TYPE=registry_path_missing ID=PRP-009" <<<"$out7" \
  || fail "expected ERROR registry_path_missing for the deleted PRP-009, got:\n$out7"
pass "a deleted ADR is INFO adr_number_reserved; a deleted PRP stays ERROR registry_path_missing"

# The documented removal step, extracted from SKILL.md (never retyped here).
removal="$(sed -n '/^# registry-removal:begin$/,/^# registry-removal:end$/p' "$skill_md")"
[ -n "$removal" ] || fail "SKILL.md has no '# registry-removal:begin' ... ':end' block"
run_removal() { # <id> <path>
  (cd "$proj6" && ID="$1" REG_PATH="$2" MANIFEST=docs/blueprint/manifest.json bash -c "$removal") >/dev/null 2>&1
}
run_removal PRP-009 docs/prps/009-nine.md
mf6="${proj6}/docs/blueprint/manifest.json"
[ "$(jq -r '.id_registry.documents | has("PRP-009")' "$mf6")" = "false" ] \
  || fail "the removal step did not remove the deleted PRP-009"
[ "$(jq -r '.id_registry.last_prp' "$mf6")" = "9" ] || fail "the removal step changed last_prp"
[ "$(jq -c '.id_registry.github_issues' "$mf6")" = "{}" ] || fail "the removal step left PRP-009 in github_issues"
pass "the documented removal removes a deleted PRP-009, drops it from github_issues, keeps last_prp"
run_removal ADR-0012 docs/adrs/0012-twelve.md
[ "$(jq -r '.id_registry.documents | has("ADR-0012")' "$mf6")" = "true" ] \
  || fail "the removal step removed an ADR entry"
run_removal PRP-001 docs/prps/never-deleted.md
[ "$(jq -r '.id_registry.documents | has("PRP-001")' "$mf6")" = "true" ] \
  || fail "the removal step removed an entry whose path git never recorded as deleted"
leftover="$(find "${proj6}/docs/blueprint" -name 'manifest.json.*' | wc -l | tr -d ' ')"
[ "$leftover" = "0" ] || fail "the removal step left $leftover temp files"
pass "the removal step never removes an ADR entry or an entry git does not record as deleted"
if [ -f "$adr_numbers" ]; then
  printf -- '---\nid: ADR-0012\nstatus: Proposed\n---\n# New twelve\n' > "${proj6}/docs/adrs/0012-new-claim.md"
  out8="$(bash "$adr_numbers" --project-dir "$proj6" 2>&1)"
  grep -q "adr_registry_mismatch" <<<"$out8" \
    || fail "a new file claiming the reserved ADR-0012 must give adr_registry_mismatch, got:\n$out8"
  pass "the kept ADR-0012 entry still makes check-adr-numbers.sh report adr_registry_mismatch"
fi

# This repo's HEAD tree still audits STATUS=OK (only when run from a checkout).
repo_root="${script_dir}/../../../../../.."
if [ -f "${repo_root}/docs/blueprint/manifest.json" ] && [ -d "${repo_root}/blueprint-plugin" ]; then
  out9="$(bash "$audit_script" --home-dir "$home" --project-dir "$repo_root" 2>&1)"
  grep -q "^STATUS=OK$" <<<"$out9" || fail "this repo's tree no longer audits STATUS=OK:\n$out9"
  pass "this repo's tree audits STATUS=OK"
fi

echo "ALL TESTS PASSED"
