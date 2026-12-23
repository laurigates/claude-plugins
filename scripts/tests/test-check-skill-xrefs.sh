#!/usr/bin/env bash
# shellcheck disable=SC2016  # file-level: backticked IDs and `§` citations in the planted fixtures are literal markdown
# Regression test for scripts/check-skill-xrefs.py
#
# Two guards, both of which a dead reference passes silently without:
#
#   citations  `<target> § <Heading>` must name a heading that exists. The
#              motivating defects: `wave-based-dispatch` cited
#              `parallel-agent-dispatch` "§Shared-File Exclusion List" and
#              "§Pre-Allocated Blueprint IDs", `exclusive-lock-dispatch` cited
#              "§Wave Splits" — none were headings, only bold-led paragraphs.
#   links      every relative markdown link, `#anchor` included, must resolve.
#              The motivating defect: `hooks-configuration` linked
#              `../../.claude/rules/hooks-reference.md`, one level too shallow.
#   paths      a backticked repo-shaped path in skill markdown must resolve
#              (#2948). The motivating defect: `comfy-metadata` named
#              `scripts/rename_outputs.py`, which nothing ships; inline code is
#              not a link, so the link guard never looked.
#
# SEMANTIC, not syntactic: every case EXECUTES the real script against a
# planted fixture tree and asserts on its verdict and finding TYPE. A checker
# that scans zero files exits 0 exactly like a clean tree, so the empty-tree
# case must fail loudly.
#
# Exit codes: 0 all assertions pass, 1 otherwise.

set -uo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
checker="$repo_root/scripts/check-skill-xrefs.py"
contract="$repo_root/scripts/check-structured-output-contract.sh"

pass=0
fail=0

ok() {
  printf '  PASS: %s\n' "$1"
  pass=$((pass + 1))
}

bad() {
  printf '  FAIL: %s\n' "$1"
  printf '        %s\n' "${2:-}"
  fail=$((fail + 1))
}

# Base fixture: an owner skill with real headings (numbered, parenthesised,
# colon-split, duplicated, and one inside a fence), a rule, and a references/
# split, so ground truth is non-empty and the clean control means something.
fixture="$(mktemp -d)"
[ -n "$fixture" ] || {
  printf 'mktemp -d failed\n' >&2
  exit 1
}
trap 'rm -rf "$fixture"' EXIT

own="$fixture/plugins/demo-plugin/skills/owner-skill"
mkdir -p "$own/references" "$fixture/plugins/demo-plugin/skills/user-skill" \
  "$fixture/.claude/rules" "$fixture/docs"
cat >"$own/SKILL.md" <<'EOF'
---
name: owner-skill
---

# Owner Skill

## 1. Worktree Preflight

## 2. Scope Budget (per-agent prompt rules)

**Pre-allocated IDs.** A bold-led paragraph, not a heading.

## The trap under all four: a check that never ran looks like a pass

## Stale tool copies — a tool "keeps coming back"

## Usage

## Usage

```markdown
## Heading Inside A Fence
```
EOF
printf -- '# Recovery\n\n## Recovering from a bare flip\n\nEntry point: [`../SKILL.md`](../SKILL.md) § Usage.\n' \
  >"$own/references/recovery.md"
printf -- '# Rule\n\n## Authoring rules\n\nBody.\n' >"$fixture/.claude/rules/demo-rule.md"
printf -- '---\nname: user-skill\n---\n\n# User\n\nBody.\n' >"$fixture/plugins/demo-plugin/skills/user-skill/SKILL.md"

user="plugins/demo-plugin/skills/user-skill"

# run_case <label> <expect: flag:<TYPE>|clean> <relative-path> <file-body>
# Plants one file, runs the checker, asserts the verdict, then removes the file
# so cases stay independent.
run_case() {
  local label="$1" expect="$2" rel="$3" body="$4" out status
  mkdir -p "$fixture/$(dirname "$rel")"
  printf '%s\n' "$body" >"$fixture/$rel"
  out="$(python3 "$checker" --project-dir "$fixture" 2>&1)"
  status=$?
  rm -f "$fixture/$rel"
  case "$expect" in
    flag:*)
      if [ "$status" -ne 0 ] && grep -q "TYPE=${expect#flag:} " <<<"$out"; then
        ok "$label"
      else
        bad "$label" "expected exit!=0 with TYPE=${expect#flag:}, got $status: $(grep -E 'TYPE=|REASON=' <<<"$out" | head -3)"
      fi
      ;;
    clean)
      if [ "$status" -eq 0 ]; then
        ok "$label"
      else
        bad "$label" "expected exit 0, got $status: $(grep -E 'TYPE=' <<<"$out" | head -3)"
      fi
      ;;
  esac
}

printf 'test-check-skill-xrefs\n'

# --- control ----------------------------------------------------------------
if out="$(python3 "$checker" --project-dir "$fixture" 2>&1)"; then
  ok "control: fixture with only resolvable references exits 0"
else
  bad "control: clean fixture" "$out"
fi

# --- citations: detection ---------------------------------------------------
run_case "detects a plugin:skill citation of a heading that does not exist" flag:dead-section-citation \
  "$user/REFERENCE.md" 'See `demo-plugin:owner-skill` § Shared-File Exclusion List.'

run_case "detects a bare skill-name citation of a missing heading" flag:dead-section-citation \
  "$user/REFERENCE.md" 'See `owner-skill` §Wave Splits for this.'

run_case "detects a citation after a link to a file lacking the heading" flag:dead-section-citation \
  "$user/references/x.md" 'Entry point: [`../SKILL.md`](../SKILL.md) § Nonexistent Step.'

run_case "detects an untargeted citation missing from its own file and skill" flag:dead-section-citation \
  "$user/REFERENCE.md" 'As in § Missing Section above.'

run_case "detects a .claude/rules citation of a missing heading" flag:dead-section-citation \
  "$user/REFERENCE.md" 'Per `.claude/rules/demo-rule.md` § Split long skills across files.'

run_case "a bold-led paragraph is not a citable heading" flag:dead-section-citation \
  "$user/REFERENCE.md" 'See `owner-skill` § Pre-allocated IDs.'

run_case "a heading inside a fenced code block is not a citable heading" flag:dead-section-citation \
  "$user/REFERENCE.md" 'See `owner-skill` § Heading Inside A Fence.'

run_case "a numeric citation must match a numbered heading" flag:dead-section-citation \
  "$user/REFERENCE.md" 'See `owner-skill` §9 for the details.'

# --- citations: resolution --------------------------------------------------
run_case "a heading cited whole with prose after it resolves (prefix)" clean \
  "$user/REFERENCE.md" 'See `demo-plugin:owner-skill` § Usage for how to run it.'

run_case "an abbreviated citation resolves (citation is a heading prefix)" clean \
  "$user/REFERENCE.md" 'See `owner-skill` § Stale tool copies.'

run_case "numbering and parentheticals are stripped from headings" clean \
  "$user/REFERENCE.md" 'See `owner-skill` § Scope Budget ("Pre-allocated IDs").'

run_case "the text after a heading colon is citable" clean \
  "$user/REFERENCE.md" 'See `owner-skill` § *"a check that never ran looks like a pass"*.'

run_case "a numeric citation resolves to its numbered heading" clean \
  "$user/REFERENCE.md" 'See `owner-skill` §1 before dispatch.'

run_case "a references/ file under a plugin:skill target resolves inside it" clean \
  "$user/REFERENCE.md" 'See `demo-plugin:owner-skill` `references/recovery.md` § Recovering from a bare flip.'

run_case "chained citations inherit the previous target" clean \
  "$user/REFERENCE.md" 'See `owner-skill` § Worktree Preflight / § Scope Budget.'

run_case "a table of bare § rows resolves against the section's named owner" clean \
  "$user/REFERENCE.md" '## Shared

Defined in `owner-skill`:

| What | Where |
|---|---|
| Budget | § Scope Budget |'

# --- citations: exemptions --------------------------------------------------
run_case "a citation inside fenced code is exempt" clean \
  "$user/REFERENCE.md" '```text
See `owner-skill` § Nonexistent.
```'

run_case "a § inside link text is the link guard's business" clean \
  "$user/REFERENCE.md" 'See [docs.md § Nonexistent](https://example.com/docs).'

run_case "a §N example in inline code is not a citation" clean \
  "$user/REFERENCE.md" 'Number sections `§1`…`§N` in the brief.'

run_case "an out-of-repo rule target is external, not dead" clean \
  "$user/REFERENCE.md" 'See `~/.claude/rules/elsewhere.md` § Anything.'

# --- links: detection -------------------------------------------------------
run_case "detects a relative link to a missing file" flag:dead-relative-link \
  "$user/references/links.md" 'See [gone](gone.md).'

# The forward half of the #2700 references/ check moved here (#2952): a split
# skill's link to a references/ file that no longer exists, from either entry
# point, is this checker's finding and no one else's.
run_case "detects a SKILL.md link to a missing references/ file" flag:dead-relative-link \
  "plugins/demo-plugin/skills/split-skill/SKILL.md" 'See [recipes](references/x.md#step-3) for the moved step.'

run_case "detects a REFERENCE.md index link to a missing references/ file" flag:dead-relative-link \
  "$user/REFERENCE.md" '| Path | File |
|---|---|
| recovery | [references/x.md](references/x.md) |'

run_case "detects a rules link one level too shallow from a skill dir" flag:dead-relative-link \
  "$user/REFERENCE.md" 'See [rule](../../.claude/rules/demo-rule.md).'

run_case "detects a link anchor no heading slugs to" flag:dead-link-anchor \
  "$user/REFERENCE.md" 'See [x](../owner-skill/SKILL.md#no-such-heading).'

run_case "an anchor to a heading inside a fence is dead" flag:dead-link-anchor \
  "$user/REFERENCE.md" 'See [x](../owner-skill/SKILL.md#heading-inside-a-fence).'

run_case "an em-dash heading slugs to a DOUBLE hyphen" flag:dead-link-anchor \
  "$user/REFERENCE.md" 'See [x](../owner-skill/SKILL.md#stale-tool-copies-a-tool-keeps-coming-back).'

run_case "detects a dead same-file anchor" flag:dead-link-anchor \
  "$user/REFERENCE.md" '# Ref

See [below](#nowhere).'

# --- links: resolution ------------------------------------------------------
run_case "a correct depth link with a valid anchor resolves" clean \
  "$user/REFERENCE.md" 'See [rule](../../../../.claude/rules/demo-rule.md#authoring-rules).'

run_case "GitHub slug rules: em-dash double hyphen and duplicate -1 suffix" clean \
  "$user/REFERENCE.md" 'See [a](../owner-skill/SKILL.md#stale-tool-copies--a-tool-keeps-coming-back) and [b](../owner-skill/SKILL.md#usage-1).'

run_case "a link to a directory resolves" clean \
  "$user/REFERENCE.md" 'See [owner](../owner-skill/).'

# --- links: exemptions ------------------------------------------------------
run_case "a link inside fenced code is exempt" clean \
  "$user/REFERENCE.md" '````markdown
[Contributing](CONTRIBUTING.md)
```bash
echo nested
```
````'

run_case "a link inside inline code is exempt" clean \
  "$user/REFERENCE.md" 'Write `[text](missing.md)` in your README.'

run_case "external URLs and templated placeholders are exempt" clean \
  "$user/REFERENCE.md" 'See [x](https://example.com/a.md) and [y]({{url}}).'

# --- links: case and plugin READMEs ------------------------------------------
# macos-plugin and networking-plugin READMEs linked `skills/<name>/skill.md`.
# macOS resolves that to SKILL.md, so `exists()` passed it locally; GitHub 404s.
# On a case-sensitive CI runner the same cases fail as missing files.
run_case "a link whose case differs from the file on disk is dead" flag:dead-relative-link \
  "$user/REFERENCE.md" 'See [owner](../owner-skill/skill.md).'

run_case "a plugin README link with the wrong filename case is dead" flag:dead-relative-link \
  "plugins/demo-plugin/README.md" '| [owner-skill](skills/owner-skill/skill.md) | demo |'

run_case "a plugin README link to a missing file is dead" flag:dead-relative-link \
  "plugins/demo-plugin/README.md" 'See [ADR](docs/adrs/0015-missing.md).'

run_case "a plugin README link with the exact case resolves" clean \
  "plugins/demo-plugin/README.md" '| [owner-skill](skills/owner-skill/SKILL.md) | demo |'

run_case "plugin README § prose is not checked as a heading citation" clean \
  "plugins/demo-plugin/README.md" 'Exempt via a literal path (W34 §Signal C).'

# --- links: docs/ and the root README (#3791) -------------------------------
# docs/adrs/0010 linked two absolute `/Users/<maintainer>/...` paths that 404
# for every other reader; nothing scanned docs/ or the root README.
run_case "a docs/ link to a missing file is dead" flag:dead-relative-link \
  "docs/x.md" 'See [rule](../.claude/rules/missing-rule.md).'

run_case "a nested docs/ link anchor no heading slugs to is dead" flag:dead-link-anchor \
  "docs/adrs/x.md" 'See [rule](../../.claude/rules/demo-rule.md#no-such-heading).'

run_case "a root README link to a missing file is dead" flag:dead-relative-link \
  "README.md" 'See [docs](docs/missing.md).'

run_case "a docs/ link that resolves is clean" clean \
  "docs/x.md" 'See [rule](../.claude/rules/demo-rule.md#authoring-rules).'

run_case "docs/ § prose is not checked as a heading citation" clean \
  "docs/x.md" 'Measured in the 2026-10 audit (report §5 F2, § No Such Heading).'

run_case "a docs/ CHANGELOG.md is generated and not scanned" clean \
  "docs/sub/CHANGELOG.md" 'See [gone](missing.md).'

# On a case-sensitive runner a wrong-case link already fails as a missing file,
# so the cases above never reach case_mismatch there. Call it directly: it only
# reads directory listings, so it behaves the same on every filesystem.
case_out="$(python3 - "$checker" "$fixture" <<'PY'
import importlib.util, sys
from pathlib import Path
spec = importlib.util.spec_from_file_location("xrefs", sys.argv[1])
mod = importlib.util.module_from_spec(spec)
# @dataclass resolves sys.modules[cls.__module__]; register before exec.
sys.modules[spec.name] = mod
spec.loader.exec_module(mod)
root = Path(sys.argv[2]).resolve()
for rel in ("plugins/demo-plugin/skills/owner-skill/skill.md",
            "plugins/Demo-plugin/skills/owner-skill/SKILL.md",
            "plugins/demo-plugin/skills/owner-skill/SKILL.md"):
    print(f"{rel} -> {mod.case_mismatch(root, root / rel)}")
PY
)"
if grep -qxF "plugins/demo-plugin/skills/owner-skill/skill.md -> plugins/demo-plugin/skills/owner-skill/SKILL.md" <<<"$case_out" \
  && grep -qxF "plugins/Demo-plugin/skills/owner-skill/SKILL.md -> plugins/demo-plugin" <<<"$case_out" \
  && grep -qxF "plugins/demo-plugin/skills/owner-skill/SKILL.md -> None" <<<"$case_out"; then
  ok "case_mismatch names the on-disk spelling of a wrong-case leaf or directory, None when exact"
else
  bad "case_mismatch direct calls" "$case_out"
fi

files_scanned() {
  python3 "$checker" --project-dir "$fixture" --only links 2>&1 | grep -m1 '^FILES_SCANNED=' | cut -d= -f2
}
before_count="$(files_scanned)"
printf '%s\n' '# demo' >"$fixture/plugins/demo-plugin/README.md"
after_count="$(files_scanned)"
rm -f "$fixture/plugins/demo-plugin/README.md"
if [ -n "$before_count" ] && [ "$after_count" = "$((before_count + 1))" ]; then
  ok "RELATIVE LINKS FILES_SCANNED counts plugin READMEs ($before_count -> $after_count)"
else
  bad "FILES_SCANNED counts plugin READMEs" "before=$before_count after=$after_count"
fi

# --- backticked paths: detection (#2948) ------------------------------------
# The control: comfy-metadata named `scripts/rename_outputs.py`, which no
# skill, plugin or repo directory ships. Inline code is not a link, so the
# link guard never saw it.
run_case "control: the comfy-metadata dead script mention is flagged" flag:dead-backtick-path \
  "$user/REFERENCE.md" '- `comfy-workflow-layout` — once you have extracted a workflow, run it through `scripts/rename_outputs.py` to tidy it.'

run_case "detects a dead skill-relative references/ path" flag:dead-backtick-path \
  "$user/REFERENCE.md" 'The recipes live in `references/gone.md`.'

run_case "detects a dead plugin-rooted path" flag:dead-backtick-path \
  "$user/REFERENCE.md" 'Read `plugins/demo-plugin/skills/no-such-skill/SKILL.md` first.'

run_case "detects a dead ../ hop to a sibling skill file" flag:dead-backtick-path \
  "$user/REFERENCE.md" 'See `../owner-skill/references/gone.md`.'

run_case "a :line suffix does not hide a dead path" flag:dead-backtick-path \
  "$user/REFERENCE.md" 'The bug is at `scripts/gone.sh:12`.'

run_case "detects a dead .claude/rules path in a repo-local skill" flag:dead-backtick-path \
  ".claude/skills/local-skill/SKILL.md" '---
name: local-skill
---

Per `.claude/rules/comfy-registry-publishing.md`, publish with care.'

# --- backticked paths: resolution -------------------------------------------
run_case "a live plugin-rooted path resolves" clean \
  "$user/REFERENCE.md" 'Read `plugins/demo-plugin/skills/owner-skill/references/recovery.md`.'

run_case "a references/ path resolves inside a skill named earlier in the section" clean \
  "$user/REFERENCE.md" 'See `owner-skill` and its `references/recovery.md`.'

run_case "a live ../ hop resolves" clean \
  "$user/REFERENCE.md" 'See `../owner-skill/SKILL.md`.'

run_case "the plugin/skill ID form resolves to the skill" clean \
  "$user/REFERENCE.md" 'Run the matrix for `demo-plugin/owner-skill` only.'

# --- backticked paths: exemptions -------------------------------------------
run_case "placeholders, globs, home/absolute paths and URLs are not checked" clean \
  "$user/REFERENCE.md" 'Use `<plugin>/skills/<name>/SKILL.md`, `references/{topic}.md`, `skills/*/SKILL.md`, `~/.claude/rules/x.md`, `/etc/scripts/x.sh` and `https://example.com/scripts/x.py`.'

run_case "consumer-project paths and bare filenames are not checked" clean \
  "$user/REFERENCE.md" 'Edit `src/index.ts`, `docs/adr/0001.md`, `.github/workflows/ci.yml`, `package.json` and `REFERENCE.md`.'

run_case "a family name with no file part is not checked" clean \
  "$user/REFERENCE.md" 'Agents live in `agents/` and hooks in `hooks/`.'

run_case "a .claude/rules path in a PLUGIN skill is not checked" clean \
  "$user/REFERENCE.md" 'Your project may carry `.claude/rules/house-style.md`.'

run_case "a path the reader is told to create is not checked" clean \
  "$user/REFERENCE.md" 'Create the script at `scripts/setup-hook.sh` and make it executable.'

run_case "a backticked path inside fenced code is exempt" clean \
  "$user/REFERENCE.md" '```bash
bash `scripts/gone.sh`
bash scripts/gone.sh
```'

run_case "a code span used as link text is the link guard's business" clean \
  "$user/REFERENCE.md" 'See [`references/gone.md`](https://example.com/gone).'

# --- backticked paths: baseline ratchet -------------------------------------
mkdir -p "$fixture/scripts"
printf '# comment\n%s\treferences/gone.md\n' "$user/REFERENCE.md" \
  >"$fixture/scripts/skill-xrefs-paths-baseline.txt"
run_case "a baselined dead path is accepted" clean \
  "$user/REFERENCE.md" 'The recipes live in `references/gone.md`.'
run_case "a baseline entry that no longer fires is stale" flag:stale-path-baseline \
  "$user/REFERENCE.md" 'Nothing dead here.'
rm -f "$fixture/scripts/skill-xrefs-paths-baseline.txt"

# --- unreadable input is a finding ------------------------------------------
printf 'bad \xff byte\n' >"$fixture/$user/REFERENCE.md"
out="$(python3 "$checker" --project-dir "$fixture" 2>&1)"
status=$?
rm -f "$fixture/$user/REFERENCE.md"
if [ "$status" -ne 0 ] && grep -q 'TYPE=unreadable-file' <<<"$out"; then
  ok "a non-UTF-8 scan file is reported, not silently skipped"
else
  bad "unreadable file" "expected TYPE=unreadable-file, got $status: $out"
fi

# --- non-vacuity ------------------------------------------------------------
empty="$(mktemp -d)"
[ -n "$empty" ] || exit 1
out="$(python3 "$checker" --project-dir "$empty" 2>&1)"
status=$?
rm -rf "$empty"
if [ "$status" -ne 0 ] && grep -q 'discovery walk is broken' <<<"$out"; then
  ok "empty tree fails loudly instead of passing vacuously"
else
  bad "empty tree" "expected exit!=0 naming a broken walk, got $status: $out"
fi

# --- cwd independence -------------------------------------------------------
printf 'See `owner-skill` § Nonexistent.\n' >"$fixture/$user/REFERENCE.md"
out="$(cd / && python3 "$checker" --project-dir "$fixture" 2>&1)"
status=$?
rm -f "$fixture/$user/REFERENCE.md"
if [ "$status" -ne 0 ]; then
  ok "scans correctly when invoked from an unrelated cwd"
else
  bad "cwd independence" "found nothing when run from /: $out"
fi

# --- structured-output contract, failing and passing blocks -----------------
printf 'See `owner-skill` § Nonexistent and [x](gone.md) and `references/gone.md`.\n' >"$fixture/$user/REFERENCE.md"
for only in citations links paths; do
  block="$(python3 "$checker" --project-dir "$fixture" --only "$only" 2>/dev/null)"
  if printf '%s\n' "$block" | bash "$contract" --validate >/dev/null 2>&1; then
    ok "failing --only $only block satisfies the STATUS/REASON/ISSUE_COUNT contract"
  else
    bad "contract (failing $only)" "$(printf '%s\n' "$block" | bash "$contract" --validate 2>&1 | tail -3)"
  fi
done
rm -f "$fixture/$user/REFERENCE.md"
for only in citations links paths; do
  block="$(python3 "$checker" --project-dir "$fixture" --only "$only" 2>/dev/null)"
  if printf '%s\n' "$block" | bash "$contract" --validate >/dev/null 2>&1; then
    ok "passing --only $only block satisfies the contract"
  else
    bad "contract (passing $only)" "$(printf '%s\n' "$block" | bash "$contract" --validate 2>&1 | tail -3)"
  fi
done

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ] || exit 1
exit 0
