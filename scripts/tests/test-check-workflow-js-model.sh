#!/usr/bin/env bash
# test-check-workflow-js-model.sh — SEMANTIC regression tests for
# scripts/check-workflow-js-model.sh (issue #2210).
#
# It EXECUTES the guard against planted fixture trees rather than grepping the
# guard's source (.claude/rules/regression-testing.md: a syntactic gate cements
# a broken command — the #1417 → #1819 lesson). The corpus of bundled
# `*/skills/*/workflows/*.workflow.js` files is CURRENTLY EMPTY, so every
# positive case has to be planted.
#
# Cases:
#   A. empty corpus                       → STATUS=OK, exit 0 (plain AND --strict)
#   B. compliant harness                  → STATUS=OK, exit 0
#   C. missing effort                     → ERROR, --strict exit 1, plain exit 0
#   D. tier models (sonnet, fable) + effort → OK; an off-tier model → ERROR
#      disallowed_model (#3116)
#   E. unknown argument                   → exit 2, usage on stderr, no scan
#   F. .claude/worktrees/ copy pruned     → not double-counted, path never leaks
#   G. orphan .js (no framing section)    → ERROR unreachable_workflow
#   H. absent model                       → WARN only; exit 0 even with --strict
#   I. invalid effort tier                → ERROR invalid_effort
#   J. worktree dispatch w/o the clauses  → ERROR missing_worktree_clause
#   K. GUARD INTEGRITY — the parser must not fire on `agent(...)` text that
#      lives inside a comment or a template-literal prompt, AND the compliant
#      fixture must report AGENT_CALLS>0 (otherwise every "no issues" verdict in
#      this file is vacuous and the test has silently degraded to a no-op).
#   L. The sanctioned cold-read haiku exemption (issue #2216) — and, weighted
#      much harder, that the carve-out stays NARROW: it needs the declaring
#      label AND the literal 'haiku', it never spreads to a sibling call in the
#      same file, and it is counted rather than silent. L4/L5/L7-L9 pin the
#      Haiku 5.5 stage: haiku passes only with an explicit valid effort, is
#      itemised as haiku_stage, and the carve-out never extends to sonnet
#      (a sonnet stage passes on its own tier, never as an exemption).
#   M. The framing literal `not a script to run verbatim` (issue #2164) — the
#      passing case, the failing case, that the assertion is SECTION-scoped
#      (a mention elsewhere in the file does not satisfy it), and that an
#      already-unreachable orphan is not double-reported.
#   N. The declared agent budget — an integer equal to the scale estimator's
#      count when every agent() site is counted, a per-item formula whose
#      integer terms equal the counted part when some are not; a missing
#      declaration and an unparseable harness both fail closed, and so do no
#      node on PATH (the lenient fallback) and a crashing parser (N9-N10),
#      while a cold first parse that times out is retried (N11) and a cold
#      start slower than the estimator's 4s default on two calls in a row
#      still counts under the checker's longer parse timeout (N12). A skill
#      with several templates may declare one '**Agent budget (<file>):**'
#      line per file, falling back to the bare line (N13-N16, #3265).
#   S. The meta literal: a file with no `export const meta`, or one without a
#      description, is ERROR missing_meta; a meta.name that differs from the
#      filename stem is ERROR meta_name_mismatch; a value on the line after its
#      key is still read. Saved workflows (.claude/workflows/*.js) are scanned
#      for meta and agent() tiers but never for SKILL.md framing. Fixtures from
#      the earlier cases get a meta literal appended by ensure_meta.

set -uo pipefail
# The checker's estimator timeout is its own default (30s) unless a case pins it.
unset CLAUDE_HOOKS_WORKFLOW_PARSE_TIMEOUT

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
CHECK="${REPO_ROOT}/scripts/check-workflow-js-model.sh"

pass=0
fail=0
check() { # check <description> <expected> <actual>
    if [ "$2" = "$3" ]; then
        pass=$((pass + 1))
    else
        fail=$((fail + 1))
        printf 'FAIL: %s\n  expected: %s\n  actual:   %s\n' "$1" "$2" "$3" >&2
    fi
}

# Without python3 no file is listed, and an empty scan must not read as clean.
no_python="$(mktemp -d)" || exit 1
for tool in bash awk sed grep tr cut head cat dirname git; do
    ln -s "$(command -v "$tool")" "$no_python/$tool"
done
out="$(PATH="$no_python" bash "$CHECK" --strict 2>/dev/null)"
check "no python3: --strict fails" 1 "$?"
check "no python3: the finding names it" 1 "$(grep -c 'TYPE=no_python' <<<"$out")"
rm -rf "$no_python"

[ -f "$CHECK" ] || { echo "missing script: $CHECK" >&2; exit 1; }

WORK="$(mktemp -d)"
[ -n "$WORK" ] || { echo "mktemp failed" >&2; exit 1; }
trap 'rm -rf "$WORK"' EXIT

# ---------------------------------------------------------------------------
# Fixture builders
# ---------------------------------------------------------------------------

# mk_root <name> — an empty fixture repo root; echoes its path.
mk_root() {
    local d="$WORK/$1"
    mkdir -p "$d"
    echo "$d"
}

# mk_skill <root> <plugin> <skill> — creates the skill dir + a SKILL.md whose
# framing section is complete (harness heading, filename, the TEMPLATE framing
# literal, both worktree clauses).
# Callers mutate the SKILL.md afterwards to build the negative cases.
mk_skill() {
    local root="$1" plugin="$2" skill="$3"
    local dir="$root/plugins/$plugin/skills/$skill"
    mkdir -p "$dir/workflows"
    cat > "$dir/SKILL.md" <<'MD'
---
name: fixture-skill
description: Fixture. Use when testing the bundled-workflow guard.
---

## Workflow harness (template)

`workflows/audit.workflow.js` ships beside this skill. **It is a TEMPLATE to adapt,
not a script to run verbatim.** Read it, then rewrite it for the work in front of you.

**Agent budget:** 1 x calls of the harness function — mk_js wraps its agent() in
a function, which the scale estimator never counts, so cases A–M need a formula.

> Never `Workflow({resumeFromRunId})` to retry a few failed worktree agents (#1868).

> Push, PR creation, and GitHub mutations happen only in the single sequential
> finalise stage, never inside a fanned-out agent.
MD
    echo "$dir"
}

# mk_js <skill-dir> <basename> <model-literal-or-empty> <effort-literal-or-empty>
mk_js() {
    local dir="$1" base="$2" model="$3" effort="$4" opts=""
    [ -n "$model" ] && opts="${opts}model:'${model}', "
    [ -n "$effort" ] && opts="${opts}effort:'${effort}', "
    {
        echo "export default async function ({ agent, parallel }) {"
        echo "  const r = await agent(\`Audit the thing.\`,"
        echo "    { label:'audit', schema: S, ${opts}phase:'discover' });"
        echo "  return r;"
        echo "}"
    } > "$dir/workflows/$base"
}

# ensure_meta <root> — the fixtures above predate the missing_meta check (case
# S), so a fixture with no meta literal gets one APPENDED (line numbers of the
# agent() calls the other cases assert on stay put), named after its filename
# stem. Case S sets NO_AUTO_META=1 to plant the defects itself.
ensure_meta() {
    local f stem
    [ "${NO_AUTO_META:-}" = 1 ] && return 0
    while IFS= read -r f; do
        grep -q 'export const meta' "$f" && continue
        stem="$(basename "$f" .js)"; stem="${stem%.workflow}"
        printf "\nexport const meta = { name: '%s', description: 'Fixture.' }\n" "$stem" >> "$f"
    done < <(find "$1" -type f -name '*.js' \( -path '*/workflows/*' \) 2>/dev/null)
}

run() { # run <root> [extra args…] → exit code, output discarded
    ensure_meta "$1"
    bash "$CHECK" --project-dir "$1" "${@:2}" >/dev/null 2>&1
    echo $?
}

out() { # out <root> [extra args…] → stdout+stderr
    ensure_meta "$1"
    bash "$CHECK" --project-dir "$1" "${@:2}" 2>&1
}

field() { # field <output> <KEY> → value
    printf '%s\n' "$1" | grep -m1 "^$2=" | cut -d= -f2-
}

# ---------------------------------------------------------------------------
# A. Empty corpus — the repo's current state. A guard that errors here is broken.
# ---------------------------------------------------------------------------
root=$(mk_root A)
o=$(out "$root")
check "A: empty corpus STATUS=OK"          "OK" "$(field "$o" STATUS)"
check "A: empty corpus FILES_SCANNED=0"    "0"  "$(field "$o" FILES_SCANNED)"
check "A: empty corpus exit 0"             "0"  "$(run "$root")"
check "A: empty corpus --strict exit 0"    "0"  "$(run "$root" --strict)"

# ---------------------------------------------------------------------------
# B. Compliant harness.
# ---------------------------------------------------------------------------
root=$(mk_root B)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js opus low
o=$(out "$root")
check "B: compliant STATUS=OK"        "OK" "$(field "$o" STATUS)"
check "B: compliant FILES_SCANNED=1"  "1"  "$(field "$o" FILES_SCANNED)"
check "B: compliant exit 0 --strict"  "0"  "$(run "$root" --strict)"
# GUARD INTEGRITY (K, part 1): if the parser found no agent() call, every
# "no issues" assertion above proves nothing.
check "K: compliant fixture AGENT_CALLS=1" "1" "$(field "$o" AGENT_CALLS)"
# The counter is emitted even at zero — a carve-out that only appears when it
# fires is one you cannot notice has gone missing (#2216).
check "B: EXEMPTED_CALLS=0 always emitted" "0" "$(field "$o" EXEMPTED_CALLS)"
check "B: no EXEMPTIONS block when zero"   "0" "$(printf '%s\n' "$o" | grep -c '^EXEMPTIONS:')"

# ---------------------------------------------------------------------------
# C. Missing effort → ERROR; --strict exits 1, plain run still exits 0.
# ---------------------------------------------------------------------------
root=$(mk_root C)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js opus ""
o=$(out "$root")
check "C: missing effort STATUS=ERROR"    "ERROR" "$(field "$o" STATUS)"
check "C: missing effort ERROR_COUNT=1"   "1"     "$(field "$o" ERROR_COUNT)"
check "C: missing effort typed"           "1"     "$(printf '%s\n' "$o" | grep -c 'TYPE=missing_effort')"
check "C: missing effort --strict exit 1" "1"     "$(run "$root" --strict)"
check "C: missing effort plain exit 0"    "0"     "$(run "$root")"

# ---------------------------------------------------------------------------
# D. Tier models pass with an explicit effort; an off-tier model ERRORs.
# ---------------------------------------------------------------------------
for m in sonnet fable; do
    root=$(mk_root "D-$m")
    d=$(mk_skill "$root" demo-plugin demo-skill)
    mk_js "$d" audit.workflow.js "$m" low
    o=$(out "$root")
    check "D: $m+effort STATUS=OK"        "OK" "$(field "$o" STATUS)"
    check "D: $m+effort parsed"           "1"  "$(field "$o" AGENT_CALLS)"
    check "D: $m+effort not an exemption" "0"  "$(field "$o" EXEMPTED_CALLS)"
    check "D: $m+effort --strict exit 0"  "0"  "$(run "$root" --strict)"
done
root=$(mk_root D-off)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js inherit low
o=$(out "$root")
check "D: off-tier STATUS=ERROR"          "ERROR" "$(field "$o" STATUS)"
check "D: off-tier typed disallowed_model" "1"    "$(printf '%s\n' "$o" | grep -c 'TYPE=disallowed_model')"
check "D: off-tier names the model"       "1"     "$(printf '%s\n' "$o" | grep -c 'MODEL=inherit')"
check "D: off-tier --strict exit 1"       "1"     "$(run "$root" --strict)"
root=$(mk_root D-noeff)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js sonnet ""
o=$(out "$root")
check "D: effortless sonnet ERRORs"       "1"     "$(printf '%s\n' "$o" | grep -c 'TYPE=missing_effort')"
check "D: effortless sonnet --strict exit 1" "1"  "$(run "$root" --strict)"

# ---------------------------------------------------------------------------
# E. Unknown argument → exit 2 with usage, and nothing scanned (#2057).
# ---------------------------------------------------------------------------
root=$(mk_root E)
e_out=$(bash "$CHECK" --project-dir "$root" --only-verdictz=x 2>&1); e_rc=$?
check "E: unknown arg exit 2"            "2" "$e_rc"
check "E: unknown arg named on stderr"   "1" "$(printf '%s\n' "$e_out" | grep -c -- '--only-verdictz=x')"
check "E: unknown arg prints usage"      "1" "$(printf '%s\n' "$e_out" | grep -c '^Usage: check-workflow-js-model.sh')"
check "E: unknown arg scans nothing"     "0" "$(printf '%s\n' "$e_out" | grep -c '^FILES_SCANNED=')"

# ---------------------------------------------------------------------------
# F. .claude/worktrees/ copies are pruned, never double-counted (#1492/#1548).
# ---------------------------------------------------------------------------
root=$(mk_root F)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js opus low
before=$(field "$(out "$root")" FILES_SCANNED)
wt="$root/.claude/worktrees/agent-deadbeef"
mkdir -p "$wt/plugins"
cp -R "$root/plugins/demo-plugin" "$wt/plugins/demo-plugin"
o=$(out "$root")
check "F: worktree clone not counted"  "$before" "$(field "$o" FILES_SCANNED)"
check "F: worktree path never leaks"   "0"       "$(printf '%s\n' "$o" | grep -c '\.claude/worktrees/')"
check "F: worktree clone still STATUS=OK" "OK"   "$(field "$o" STATUS)"

# ---------------------------------------------------------------------------
# G. Orphan .js — the sibling SKILL.md lacks the framing section.
# ---------------------------------------------------------------------------
root=$(mk_root G)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js opus low
printf -- '---\nname: x\ndescription: y. Use when z.\n---\n\nNo harness section here.\n' > "$d/SKILL.md"
o=$(out "$root")
check "G: orphan STATUS=ERROR"              "ERROR" "$(field "$o" STATUS)"
check "G: orphan typed unreachable_workflow" "2"    "$(printf '%s\n' "$o" | grep -c 'TYPE=unreachable_workflow')"
check "G: orphan --strict exit 1"           "1"     "$(run "$root" --strict)"

# ---------------------------------------------------------------------------
# H. Absent model → WARN only (issue #2210: inheriting the session model is
#    acceptable), so STATUS=WARN but the run still exits 0 even under --strict.
# ---------------------------------------------------------------------------
root=$(mk_root H)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js "" low
o=$(out "$root")
check "H: absent model STATUS=WARN"       "WARN" "$(field "$o" STATUS)"
check "H: absent model ERROR_COUNT=0"     "0"    "$(field "$o" ERROR_COUNT)"
check "H: absent model WARN_COUNT=1"      "1"    "$(field "$o" WARN_COUNT)"
check "H: absent model --strict exit 0"   "0"    "$(run "$root" --strict)"

# ---------------------------------------------------------------------------
# I. Invalid effort tier.
# ---------------------------------------------------------------------------
root=$(mk_root I)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js opus turbo
o=$(out "$root")
check "I: invalid effort typed"      "1" "$(printf '%s\n' "$o" | grep -c 'TYPE=invalid_effort')"
check "I: invalid effort names it"   "1" "$(printf '%s\n' "$o" | grep -c 'EFFORT=turbo')"
check "I: invalid effort exit 1"     "1" "$(run "$root" --strict)"

# ---------------------------------------------------------------------------
# J. Worktree-dispatching template whose SKILL.md framing drops the clauses.
# ---------------------------------------------------------------------------
root=$(mk_root J)
d=$(mk_skill "$root" demo-plugin demo-skill)
cat > "$d/workflows/audit.workflow.js" <<'JS'
export default async function ({ agent }) {
  return await agent(`Implement it.`,
    { label:'impl', model:'opus', effort:'low', isolation:'worktree' });
}
JS
# Guard integrity: with the clauses present it must be clean.
check "J: worktree clauses present → OK" "OK" "$(field "$(out "$root")" STATUS)"
# Now strip both clauses, keeping the rest of the framing intact so the only
# variable is the clauses. The backticks are literal markdown in the fixture,
# not a command substitution — single quotes are deliberate.
# shellcheck disable=SC2016
printf -- '---\nname: x\ndescription: y. Use when z.\n---\n\n## Workflow harness (template)\n\n`workflows/audit.workflow.js` ships beside this skill. It is a TEMPLATE to adapt,\nnot a script to run verbatim.\n' > "$d/SKILL.md"
o=$(out "$root")
check "J: missing worktree clauses typed" "2" "$(printf '%s\n' "$o" | grep -c 'TYPE=missing_worktree_clause')"
check "J: missing worktree clauses exit 1" "1" "$(run "$root" --strict)"
check "J: framing literal kept → no framing finding" "0" "$(printf '%s\n' "$o" | grep -c 'TYPE=missing_template_framing')"

# ---------------------------------------------------------------------------
# K (part 2). GUARD INTEGRITY — agent() text inside a comment or a template
# literal is not a call site. A parser that matched raw text would report
# AGENT_CALLS=3 and flag two phantom off-tier models here.
# ---------------------------------------------------------------------------
root=$(mk_root K)
d=$(mk_skill "$root" demo-plugin demo-skill)
cat > "$d/workflows/audit.workflow.js" <<'JS'
export default async function ({ agent }) {
  // Never write agent(prompt, {model:'inherit'}) — pick a tier.
  /* Also not a call: agent(p, {model:'haiku'}) */
  const brief = `Do not literally run agent(x, {model:'inherit'}) yourself.`;
  return await agent(brief, { label:'audit', model:'opus', effort:'medium' });
}
JS
o=$(out "$root")
check "K: only the real call is parsed"   "1"  "$(field "$o" AGENT_CALLS)"
check "K: comment/template text is clean" "OK" "$(field "$o" STATUS)"
check "K: no phantom disallowed_model"    "0"  "$(printf '%s\n' "$o" | grep -c 'TYPE=disallowed_model')"

# ---------------------------------------------------------------------------
# L. The sanctioned cold-read haiku exemption (issue #2216).
#
# L1 uses the VERBATIM shape from docs/plans/dynamic-workflow-migration.md
# lines 81/86 — a template-literal label with an interpolation and no `effort`
# key — so this is a real repro, not a convenient simplification of one.
# ---------------------------------------------------------------------------
root=$(mk_root L1)
d=$(mk_skill "$root" demo-plugin demo-skill)
cat > "$d/workflows/audit.workflow.js" <<'JS'
export default async function ({ agent }) {
  let cold = await agent(COLDREAD_PROMPT(c.draft.body),
    {label:`coldread:${c.id}`, phase:'ColdRead', model:'haiku', schema:COLD_SCHEMA})
  if (cold?.verdict === 'needs-revision') {
    cold = await agent(COLDREAD_PROMPT(c.draft.body),
      {label:`recoldread:${c.id}`, phase:'ColdRead', model:'haiku', schema:COLD_SCHEMA})
  }
  return cold
}
JS
o=$(out "$root")
check "L1: cold reader raises no disallowed_model" "0" "$(printf '%s\n' "$o" | grep -c 'TYPE=disallowed_model')"
check "L1: cold reader raises no missing_effort" "0" "$(printf '%s\n' "$o" | grep -c 'TYPE=missing_effort')"
check "L1: cold reader STATUS=OK"                "OK" "$(field "$o" STATUS)"
check "L1: cold reader ERROR_COUNT=0"            "0"  "$(field "$o" ERROR_COUNT)"
check "L1: --strict exit 0"                      "0"  "$(run "$root" --strict)"
# Both calls (coldread + recoldread) parsed and both exempted — a fixture that
# parsed zero calls would satisfy every "no issues" assertion above vacuously.
check "L1: both calls parsed"                    "2"  "$(field "$o" AGENT_CALLS)"
check "L1: both calls exempted"                  "2"  "$(field "$o" EXEMPTED_CALLS)"
# The carve-out is itemised, not silent.
check "L1: EXEMPTIONS block present"             "1"  "$(printf '%s\n' "$o" | grep -c '^EXEMPTIONS:')"
check "L1: exemption names the label"            "1"  "$(printf '%s\n' "$o" | grep -c 'LABEL=coldread:')"
check "L1: exemption typed coldread_haiku"       "2"  "$(printf '%s\n' "$o" | grep -c 'TYPE=coldread_haiku')"

# L2. GUARD INTEGRITY, the load-bearing case: an effortless `sonnet` planner
# sitting BESIDE the cold reader in the SAME file must still ERROR. A
# file-granular allowlist (option 2 in #2216) would have exempted it from
# missing_effort along with the reader.
root=$(mk_root L2)
d=$(mk_skill "$root" demo-plugin demo-skill)
cat > "$d/workflows/audit.workflow.js" <<'JS'
export default async function ({ agent }) {
  const plan = await agent(PLAN_PROMPT, {label:'plan', model:'sonnet'})
  const cold = await agent(COLDREAD_PROMPT(plan),
    {label:`coldread:${plan.id}`, phase:'ColdRead', model:'haiku'})
  return [plan, cold]
}
JS
o=$(out "$root")
check "L2: sibling sonnet still ERRORs"    "1" "$(printf '%s\n' "$o" | grep -c 'TYPE=missing_effort')"
check "L2: no phantom model error"         "0" "$(printf '%s\n' "$o" | grep -c 'TYPE=disallowed_model')"
check "L2: STATUS=ERROR"                   "ERROR" "$(field "$o" STATUS)"
check "L2: --strict exit 1"                "1" "$(run "$root" --strict)"
check "L2: exemption stays call-scoped"    "1" "$(field "$o" EXEMPTED_CALLS)"

# L3. A `sonnet` call that LABELS ITSELF cold-read is an ordinary sonnet stage:
# the exemption needs the declaring label AND the literal 'haiku', so a mislabel
# cannot buy the effort exemption — without an effort it still ERRORs.
root=$(mk_root L3)
d=$(mk_skill "$root" demo-plugin demo-skill)
printf 'export default async function ({ agent }) {\n  return await agent(P, {label:%s, model:%s});\n}\n' \
    "'coldread:x'" "'sonnet'" > "$d/workflows/audit.workflow.js"
o=$(out "$root")
check "L3: mislabelled sonnet still ERRORs" "1" "$(printf '%s\n' "$o" | grep -c 'TYPE=missing_effort')"
check "L3: mislabelled sonnet not exempted" "0" "$(field "$o" EXEMPTED_CALLS)"
check "L3: --strict exit 1"                 "1" "$(run "$root" --strict)"

# L4. A haiku call WITHOUT a cold-read label AND without an effort is still an
# ERROR: outside the instrument role, the explicit effort is what declares a
# Haiku 5.5 stage. It is reported as the missing effort, not as a model error.
root=$(mk_root L4)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js haiku ""
o=$(out "$root")
check "L4: effortless haiku ERRORs"        "1" "$(printf '%s\n' "$o" | grep -c 'TYPE=missing_effort')"
check "L4: no double-reported model error" "0" "$(printf '%s\n' "$o" | grep -c 'TYPE=disallowed_model')"
check "L4: effortless haiku not exempted"  "0" "$(field "$o" EXEMPTED_CALLS)"
check "L4: --strict exit 1"                "1" "$(run "$root" --strict)"

# L5. The label must DECLARE the role, not merely contain the word: a label that
# only mentions cold-read late ("not-a-coldread") does not earn the cold-read
# exemption. With an effort it is a haiku stage instead, and typed as one.
root=$(mk_root L5)
d=$(mk_skill "$root" demo-plugin demo-skill)
printf 'export default async function ({ agent }) {\n  return await agent(P, {label:%s, model:%s, effort:%s});\n}\n' \
    '"not-a-coldread"' "'haiku'" "'low'" > "$d/workflows/audit.workflow.js"
o=$(out "$root")
check "L5: non-leading match not coldread" "0" "$(printf '%s\n' "$o" | grep -c 'TYPE=coldread_haiku')"
check "L5: typed as a haiku stage"         "1" "$(printf '%s\n' "$o" | grep -c 'TYPE=haiku_stage')"

# L7. A Haiku 5.5 stage: literal haiku + explicit valid effort passes, and is
# counted and itemised rather than silent.
root=$(mk_root L7)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js haiku low
o=$(out "$root")
check "L7: haiku stage STATUS=OK"          "OK" "$(field "$o" STATUS)"
check "L7: haiku stage --strict exit 0"    "0"  "$(run "$root" --strict)"
check "L7: haiku stage parsed"             "1"  "$(field "$o" AGENT_CALLS)"
check "L7: haiku stage counted"            "1"  "$(field "$o" EXEMPTED_CALLS)"
check "L7: haiku stage itemised"           "1"  "$(printf '%s\n' "$o" | grep -c 'TYPE=haiku_stage.*EFFORT=low')"

# L8. The haiku-stage carve-out tiers the effort: an invalid one is not a
# declaration, so the call is neither exempt nor silently accepted.
root=$(mk_root L8)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js haiku turbo
o=$(out "$root")
check "L8: invalid effort ERRORs"          "1" "$(printf '%s\n' "$o" | grep -c 'TYPE=invalid_effort')"
check "L8: invalid effort not exempted"    "0" "$(field "$o" EXEMPTED_CALLS)"
check "L8: --strict exit 1"                "1" "$(run "$root" --strict)"

# L9. The carve-out is haiku-only: sonnet with an explicit effort passes on its
# own tier and is never counted as an exemption.
root=$(mk_root L9)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js sonnet low
o=$(out "$root")
check "L9: sonnet+effort passes"           "OK" "$(field "$o" STATUS)"
check "L9: sonnet+effort not exempted"     "0" "$(field "$o" EXEMPTED_CALLS)"

# L6. An exempted call with a PRESENT but invalid effort is still tiered — the
# carve-out covers the model check and an ABSENT effort, nothing more.
root=$(mk_root L6)
d=$(mk_skill "$root" demo-plugin demo-skill)
printf 'export default async function ({ agent }) {\n  return await agent(P, {label:%s, model:%s, effort:%s});\n}\n' \
    "'coldread:x'" "'haiku'" "'turbo'" > "$d/workflows/audit.workflow.js"
o=$(out "$root")
check "L6: exempted call still tiers effort" "1" "$(printf '%s\n' "$o" | grep -c 'TYPE=invalid_effort')"
check "L6: exempted call has no model error" "0" "$(printf '%s\n' "$o" | grep -c 'TYPE=disallowed_model')"
check "L6: still exempted"                   "1" "$(field "$o" EXEMPTED_CALLS)"

# ---------------------------------------------------------------------------
# M. The framing literal `not a script to run verbatim` (issue #2164).
#
# `.claude/rules/workflow-vs-skill.md` § "The framing snippet (copy verbatim)"
# makes that sentence what turns a `## Workflow harness (template)` heading into
# a TEMPLATE framing. A section that merely names the file reads as "here is the
# script for this skill" — the exact thing the rule exists to prevent.
# ---------------------------------------------------------------------------

# M1. PASSING — the framing snippet carries the literal (mk_skill's fixture is
# the rule's copy-verbatim shape). Guard integrity: the file must actually have
# been scanned, or "no finding" is vacuous.
root=$(mk_root M1)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js opus low
o=$(out "$root")
check "M1: framing literal present → no finding" "0"  "$(printf '%s\n' "$o" | grep -c 'TYPE=missing_template_framing')"
check "M1: framing literal present STATUS=OK"    "OK" "$(field "$o" STATUS)"
check "M1: framing literal present exit 0"       "0"  "$(run "$root" --strict)"
check "M1: fixture really was scanned"           "1"  "$(field "$o" FILES_SCANNED)"

# M2. FAILING — a reachable harness (section present, file named) whose framing
# omits the literal. This is the case nothing asserted before #2164.
root=$(mk_root M2)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js opus low
# shellcheck disable=SC2016  # literal markdown backticks, not a substitution
printf -- '---\nname: x\ndescription: y. Use when z.\n---\n\n## Workflow harness (template)\n\n`workflows/audit.workflow.js` ships beside this skill. Run it to audit the thing.\n\n> Never `Workflow({resumeFromRunId})` to retry failed worktree agents (#1868).\n\n> Push, PR creation, and GitHub mutations happen only in the single sequential\n> finalise stage, never inside a fanned-out agent.\n' > "$d/SKILL.md"
o=$(out "$root")
check "M2: missing framing literal typed"     "1"     "$(printf '%s\n' "$o" | grep -c 'TYPE=missing_template_framing')"
check "M2: missing framing literal STATUS"    "ERROR" "$(field "$o" STATUS)"
check "M2: missing framing literal exit 1"    "1"     "$(run "$root" --strict)"
check "M2: missing framing literal plain 0"   "0"     "$(run "$root")"
# The message must be actionable: it names the exact literal to add.
check "M2: message names the literal"         "1"     "$(printf '%s\n' "$o" | grep "^  - SEVERITY=" | grep -c "not a script to run verbatim")"
# It is a finding about the FRAMING, not about reachability — the harness is
# reachable here, so the orphan finding must not also fire.
check "M2: reachable → no unreachable finding" "0"    "$(printf '%s\n' "$o" | grep -c 'TYPE=unreachable_workflow')"

# M3. SECTION-SCOPED — the literal appearing somewhere else in the SKILL.md
# does not satisfy the assertion. Without this the check degrades to a
# whole-file grep that any passing mention of the rule would defeat.
root=$(mk_root M3)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js opus low
# shellcheck disable=SC2016  # literal markdown backticks, not a substitution
printf -- '---\nname: x\ndescription: y. Use when z.\n---\n\n## Workflow harness (template)\n\n`workflows/audit.workflow.js` ships beside this skill. Run it to audit the thing.\n\n> Never `Workflow({resumeFromRunId})` to retry failed worktree agents (#1868).\n\n> Push, PR creation, and GitHub mutations happen only in the single sequential\n> finalise stage, never inside a fanned-out agent.\n\n## Notes\n\nSee workflow-vs-skill.md: a harness is not a script to run verbatim.\n' > "$d/SKILL.md"
o=$(out "$root")
check "M3: literal outside the section still ERRORs" "1" "$(printf '%s\n' "$o" | grep -c 'TYPE=missing_template_framing')"
check "M3: literal outside the section exit 1"       "1" "$(run "$root" --strict)"

# M4. NO DOUBLE-REPORT — an orphan .js already raises unreachable_workflow; the
# framing assertion must stay silent so the actionable finding is not buried.
# (Case G's fixture, re-checked for the new type.)
root=$(mk_root M4)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js opus low
printf -- '---\nname: x\ndescription: y. Use when z.\n---\n\nNo harness section here.\n' > "$d/SKILL.md"
o=$(out "$root")
check "M4: orphan raises unreachable_workflow" "2" "$(printf '%s\n' "$o" | grep -c 'TYPE=unreachable_workflow')"
check "M4: orphan not double-reported"         "0" "$(printf '%s\n' "$o" | grep -c 'TYPE=missing_template_framing')"
check "M4: orphan budget not double-reported"  "0" "$(printf '%s\n' "$o" | grep -c 'TYPE=missing_agent_budget')"

# ---------------------------------------------------------------------------
# N. The declared agent budget. The check runs the runtime scale estimator
#    (plugins/hooks-plugin/hooks/workflow-scale-estimate.py) on each harness: a file
#    whose every agent() site is counted declares that integer; a file with an
#    unbounded site declares a per-item formula whose integer terms equal the
#    counted part.
# ---------------------------------------------------------------------------

# mk_top_js <skill-dir> <runtime-fanout: yes|no> — two top-level agent() calls
# (counted: 2), plus, with "yes", one fan-out over a runtime list (unbounded).
mk_top_js() {
    {
        echo "const a = await agent(\`One.\`, { label:'one', model:'opus', effort:'low' })"
        echo "const b = await agent(\`Two.\`, { label:'two', model:'opus', effort:'low' })"
        [ "$2" = yes ] && echo "await parallel(args.units.map((u) => () => agent(\`U.\`, { label:'u', model:'opus', effort:'low' })))"
        echo "return [a, b]"
    } > "$1/workflows/audit.workflow.js"
}

# set_budget <skill-md> <declaration> — rewrite the fixture's declared budget
# (the bare line or any per-file lines collapse into one bare line).
set_budget() {
    awk -v d="$2" '/^\*\*Agent budget( \([^)]*\))?:\*\*/ { if (done++) next; print "**Agent budget:** " d " — fixture."; skip = 1; next }
                   skip && /^[^ ]/ && !/^$/ && !/^>/ { next }
                   { skip = 0; print }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

budget_errors() { printf '%s\n' "$1" | grep -c 'TYPE=agent_budget_mismatch'; }

# N1. Every site counted, integer equal to the count — checked and itemised.
root=$(mk_root N1)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_top_js "$d" no
set_budget "$d/SKILL.md" 2
o=$(out "$root")
check "N1: exact budget STATUS=OK"          "OK" "$(field "$o" STATUS)"
check "N1: AGENT_BUDGETS_CHECKED=1"         "1"  "$(field "$o" AGENT_BUDGETS_CHECKED)"
check "N1: row itemised"                    "1"  "$(printf '%s\n' "$o" | grep -c 'ESTIMATE=2 UNBOUNDED=0 BUDGET=2$')"

# N2. GUARD INTEGRITY for N1 — the same harness with a wrong integer fails.
set_budget "$d/SKILL.md" 3
o=$(out "$root")
check "N2: wrong integer typed"             "1"  "$(budget_errors "$o")"
check "N2: wrong integer --strict exit 1"   "1"  "$(run "$root" --strict)"

# N3. Every site counted, but declared as a formula — must be the integer.
set_budget "$d/SKILL.md" "2 + items"
check "N3: formula for a counted file"      "1"  "$(budget_errors "$(out "$root")")"

# N4. An unbounded site with the right formula (counted part 2) passes.
root=$(mk_root N4)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_top_js "$d" yes
set_budget "$d/SKILL.md" "2 + units"
o=$(out "$root")
check "N4: formula STATUS=OK"               "OK" "$(field "$o" STATUS)"
check "N4: formula row itemised"            "1"  "$(printf '%s\n' "$o" | grep -c 'ESTIMATE=2 UNBOUNDED=1 BUDGET=2 + units$')"

# N5. The same unbounded harness declared as a bare integer fails: no single
#     number is true for it.
set_budget "$d/SKILL.md" 10
check "N5: bare integer for unbounded"      "1"  "$(budget_errors "$(out "$root")")"

# N6. A formula whose fixed terms disagree with the counted part fails.
set_budget "$d/SKILL.md" "3 + units"
check "N6: wrong fixed part"                "1"  "$(budget_errors "$(out "$root")")"
set_budget "$d/SKILL.md" "1 + 1 + 2 x units"
check "N6: fixed terms are summed"          "0"  "$(budget_errors "$(out "$root")")"

# N7. No declaration at all.
root=$(mk_root N7)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_top_js "$d" no
grep -v 'Agent budget\|^a function, which the scale' "$d/SKILL.md" > "$d/SKILL.md.tmp" && mv "$d/SKILL.md.tmp" "$d/SKILL.md"
o=$(out "$root")
check "N7: missing budget typed"            "1"  "$(printf '%s\n' "$o" | grep -c 'TYPE=missing_agent_budget')"
check "N7: missing budget --strict exit 1"  "1"  "$(run "$root" --strict)"

# N8. A harness the estimator cannot parse fails closed, not open.
root=$(mk_root N8)
d=$(mk_skill "$root" demo-plugin demo-skill)
# shellcheck disable=SC2016  # JS template-literal backticks, not a substitution
printf 'const a = await agent(`One.`, { label:%s, model:%s, effort:%s }\n' "'one'" "'opus'" "'low'" > "$d/workflows/audit.workflow.js"
check "N8: parse error is estimator_error"  "1"  "$(printf '%s\n' "$(out "$root")" | grep -c 'TYPE=estimator_error')"

# N9-N11 (PR #2831 review): the estimator's own failure modes. Each runs the N1
# harness (every site counted, budget 2), which the lenient fallback would
# also count as 2 — so a check that trusted the fallback would pass it.
root=$(mk_root N9)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_top_js "$d" no
set_budget "$d/SKILL.md" 2
ensure_meta "$root"   # these cases call the guard directly, not through out()
STUB="$WORK/stub-bin"
mkdir -p "$STUB/nonode" "$STUB/crash" "$STUB/cold"

# N9. No node on PATH: the estimator falls back (PARSER=fallback), and the
#     check fails closed on that instead of comparing against its count.
IFS=: read -ra path_dirs <<<"$PATH"
for pd in "${path_dirs[@]}"; do
    [ -d "$pd" ] || continue
    for f in "$pd"/*; do
        if [ ! -x "$f" ] || [ -d "$f" ]; then continue; fi
        case "${f##*/}" in node | nodejs) continue ;; esac
        [ -e "$STUB/nonode/${f##*/}" ] || ln -s "$f" "$STUB/nonode/${f##*/}"
    done
done
# The resolved interpreter, as the guard suite does: a venv/toolcache python
# reached through a symlink chain must still find its own prefix.
ln -sf "$(python3 -c 'import os, sys; print(os.path.realpath(sys.executable))')" "$STUB/nonode/python3"
o=$(PATH="$STUB/nonode" bash "$CHECK" --project-dir "$root" 2>&1)
check "N9: fixture PATH hides node"         "" "$(PATH="$STUB/nonode" command -v node)"
check "N9: no node is estimator_error"      "1" "$(printf '%s\n' "$o" | grep -c 'TYPE=estimator_error.*no parser (node not on PATH)')"
check "N9: no node is not STATUS=OK"        "ERROR" "$(field "$o" STATUS)"

# N10. node present but the parser crashes: estimator_error, not the fallback.
printf '#!/usr/bin/env bash\nexit 3\n' > "$STUB/crash/node"
chmod +x "$STUB/crash/node"
o=$(PATH="$STUB/crash:$PATH" bash "$CHECK" --project-dir "$root" 2>&1)
check "N10: crashed parser is estimator_error" "1" "$(printf '%s\n' "$o" | grep -c 'TYPE=estimator_error.*VERDICT=ANALYSIS_ERROR')"

# N11. A cold first parse that times out is retried by the estimator, so the
#      budget is still checked (#2831 CI flake). `exec sleep` so the timeout
#      kills the sleeper itself rather than leaving it holding the pipe. The
#      stub's hang prints nothing, so it is pinned to the hook's 4s limit
#      (the checker's own 30s would wait it out and read a crash).
printf '#!/usr/bin/env bash\nif [ ! -e "%s" ]; then : > "%s"; exec sleep 5; fi\nexec "%s" "$@"\n' \
    "$STUB/cold/first" "$STUB/cold/first" "$(command -v node)" > "$STUB/cold/node"
chmod +x "$STUB/cold/node"
o=$(CLAUDE_HOOKS_WORKFLOW_PARSE_TIMEOUT=4 PATH="$STUB/cold:$PATH" bash "$CHECK" --project-dir "$root" 2>&1)
check "N11: cold first parse retried, STATUS=OK" "OK" "$(field "$o" STATUS)"
check "N11: the stub's first call did hang"      "yes" "$([ -e "$STUB/cold/first" ] && echo yes)"

# N12. A cold start slower than the estimator's 4s default on the first TWO
#      calls (#3005, #2975): the retry alone ran out, so the check reported
#      estimator_error. The checker has no interactive latency budget and
#      passes CLAUDE_HOOKS_WORKFLOW_PARSE_TIMEOUT, so one slow parse still counts.
#      The preload blocks node itself for 5s and then lets the real parser
#      run, so a timeout kills the process holding the pipe.
mkdir -p "$STUB/slow"
printf 'Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 5000);\n' > "$STUB/slow/block.cjs"
REAL_NODE="$(command -v node)"
cat >"$STUB/slow/node" <<EOF
#!/usr/bin/env bash
if [ ! -e "$STUB/slow/call0" ]; then : >"$STUB/slow/call0"; exec "$REAL_NODE" --require "$STUB/slow/block.cjs" "\$@"; fi
if [ ! -e "$STUB/slow/call1" ]; then : >"$STUB/slow/call1"; exec "$REAL_NODE" --require "$STUB/slow/block.cjs" "\$@"; fi
exec "$REAL_NODE" "\$@"
EOF
chmod +x "$STUB/slow/node"
o=$(PATH="$STUB/slow:$PATH" bash "$CHECK" --project-dir "$root" 2>&1)
check "N12: two slow cold parses, STATUS=OK"     "OK" "$(field "$o" STATUS)"
check "N12: no estimator_error"                  "0" "$(grep -c 'TYPE=estimator_error' <<<"$o")"
check "N12: the stub's first call was slow"      "yes" "$([ -e "$STUB/slow/call0" ] && echo yes)"

# N13-N15 (#3265). Per-file budget lines: two templates in one skill whose
# estimates differ (audit 2, solo 1) each declare
# '**Agent budget (<file>.workflow.js):**', and a file with no per-file line
# falls back to the bare '**Agent budget:**' line.
# set_file_budgets <skill-md> <line>... — replace the budget paragraph with lines.
set_file_budgets() {
    local md="$1" marker="__BUDGET_LINES__"
    shift
    set_budget "$md" "$marker"
    awk -v m="**Agent budget:** $marker — fixture." -v lines="$(printf '%s\n' "$@")" \
        '$0 == m { printf "%s\n", lines; next } { print }' "$md" > "$md.tmp" && mv "$md.tmp" "$md"
}
root=$(mk_root N13)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_top_js "$d" no
# shellcheck disable=SC2016  # JS template-literal backticks, not a substitution
printf 'const a = await agent(`One.`, { label:%s, model:%s, effort:%s })\nreturn a\n' "'one'" "'opus'" "'low'" > "$d/workflows/solo.workflow.js"

# N13. Each file declares its own estimate on its own line: both checked, OK.
set_file_budgets "$d/SKILL.md" '**Agent budget (audit.workflow.js):** 2' '**Agent budget (solo.workflow.js):** 1 — fixed.'
o=$(out "$root")
check "N13: per-file lines STATUS=OK"       "OK" "$(field "$o" STATUS)"
check "N13: both files checked"             "2"  "$(field "$o" AGENT_BUDGETS_CHECKED)"
check "N13: solo row reads its own line"    "1"  "$(grep -c 'solo.workflow.js ESTIMATE=1 UNBOUNDED=0 BUDGET=1$' <<<"$o")"

# N14. GUARD INTEGRITY for N13 — a per-file line that disagrees with its file
#      fails, naming that file and only that file.
set_file_budgets "$d/SKILL.md" '**Agent budget (audit.workflow.js):** 2' '**Agent budget (solo.workflow.js):** 3'
o=$(out "$root")
check "N14: wrong per-file line typed"      "1"  "$(budget_errors "$o")"
check "N14: mismatch names solo"            "1"  "$(grep -c 'TYPE=agent_budget_mismatch FILE=.*solo.workflow.js' <<<"$o")"

# N15. Only the bare line: it still applies to every file, so the file whose
#      estimate differs fails. (The line names solo so the file stays reachable.)
set_file_budgets "$d/SKILL.md" '**Agent budget:** 2 — for audit.workflow.js and solo.workflow.js.'
o=$(out "$root")
check "N15: bare line checks every file"    "2"  "$(field "$o" AGENT_BUDGETS_CHECKED)"
check "N15: bare line mismatch names solo"  "1"  "$(grep -c 'TYPE=agent_budget_mismatch FILE=.*solo.workflow.js' <<<"$o")"

# N16. A per-file line for one file, the bare line as the fallback for the other.
set_file_budgets "$d/SKILL.md" '**Agent budget (solo.workflow.js):** 1' '**Agent budget:** 2'
o=$(out "$root")
check "N16: per-file + fallback STATUS=OK"  "OK" "$(field "$o" STATUS)"

# ---------------------------------------------------------------------------
# R. REASON= on the ERROR / WARN path, absent on OK, contract-valid (#2760).
# ---------------------------------------------------------------------------
CONTRACT="${REPO_ROOT}/scripts/check-structured-output-contract.sh"
root=$(mk_root R-err)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js opus ""
o_err=$(out "$root")
check "R: ERROR fixture STATUS=ERROR"        "ERROR" "$(field "$o_err" STATUS)"
check "R: ERROR REASON= names the first ERROR finding" "1" \
    "$(grep -c '^REASON=missing_effort: agent() needs an explicit opts.effort' <<<"$o_err")"
check "R: exactly one REASON= line"          "1" "$(grep -c '^REASON=' <<<"$o_err")"
root=$(mk_root R-warn)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js "" low
o_warn=$(out "$root")
check "R: WARN fixture STATUS=WARN"           "WARN"  "$(field "$o_warn" STATUS)"
check "R: WARN fixture REASON= names the WARN finding" "1" \
    "$(grep -c '^REASON=missing_model: ' <<<"$o_warn")"
# Mixed: one agent() with no model (WARN missing_model, reported first) and no
# effort (ERROR missing_effort). STATUS=ERROR, so REASON= must skip the WARN row.
root=$(mk_root R-mixed)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js "" ""
o_mixed=$(out "$root")
check "R: mixed fixture STATUS=ERROR"        "ERROR" "$(field "$o_mixed" STATUS)"
check "R: mixed fixture lists the WARN row before the ERROR row" "WARN" \
    "$(grep -m1 '^  - SEVERITY=' <<<"$o_mixed" | sed 's/^  - SEVERITY=\([A-Z]*\).*/\1/')"
check "R: mixed REASON= names the ERROR finding, not the earlier WARN row" "1" \
    "$(grep -c '^REASON=missing_effort: .* (+1 more)$' <<<"$o_mixed")"
root=$(mk_root R-ok)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js opus low
o_ok=$(out "$root")
check "R: passing fixture STATUS=OK"         "OK" "$(field "$o_ok" STATUS)"
check "R: passing fixture emits no REASON="  "0" "$(grep -c '^REASON=' <<<"$o_ok")"
for label in err warn mixed ok; do
    case "$label" in err) body="$o_err" ;; warn) body="$o_warn" ;; mixed) body="$o_mixed" ;; *) body="$o_ok" ;; esac
    rc=0
    printf '%s\n' "$body" | bash "$CONTRACT" --validate - >/dev/null 2>&1 || rc=$?
    check "R: $label output satisfies the structured-output contract" "0" "$rc"
done

# ---------------------------------------------------------------------------
# S. The meta literal and saved workflows. Claude Code loads a saved or plugin
#    workflow only when `export const meta` has a non-empty name AND description,
#    and names it by meta.name. test-analyze, blueprint-story-audit and
#    configure-all-check shipped without one or without a description, and
#    git-triage's harness was named issue-triage.workflow.js with meta.name
#    issue-triage-sweep. Each defect is planted; the fixed shape passes.
# ---------------------------------------------------------------------------
export NO_AUTO_META=1
root=$(mk_root S-nometa)
d=$(mk_skill "$root" demo-plugin demo-skill)
mk_js "$d" audit.workflow.js opus low
o=$(out "$root")
check "S1: no meta literal → ERROR missing_meta" "1" "$(grep -c 'TYPE=missing_meta FILE=plugins/demo-plugin/skills/demo-skill/workflows/audit.workflow.js' <<<"$o")"
check "S1: no meta → --strict exit 1" "1" "$(run "$root" --strict)"

printf "\nexport const meta = {\n  name: 'audit',\n  phases: [{ title: 'A' }],\n}\n" >> "$d/workflows/audit.workflow.js"
o=$(out "$root")
check "S2: meta without description → ERROR missing_meta" "1" "$(grep -c 'TYPE=missing_meta' <<<"$o")"

mk_js "$d" audit.workflow.js opus low
printf "\nexport const meta = {\n  name: 'audit-sweep',\n  description:\n    'Multi-line value on the next line',\n}\n" >> "$d/workflows/audit.workflow.js"
o=$(out "$root")
check "S3: description on the next line is read (no missing_meta)" "0" "$(grep -c 'TYPE=missing_meta' <<<"$o")"
check "S3: meta.name differs from the stem → ERROR meta_name_mismatch" "1" "$(grep -c 'TYPE=meta_name_mismatch FILE=plugins/demo-plugin/skills/demo-skill/workflows/audit.workflow.js META_NAME=audit-sweep' <<<"$o")"

mk_js "$d" audit.workflow.js opus low
printf "\nexport const meta = { name: \"audit\", description: \"Don't panic\" }\n" >> "$d/workflows/audit.workflow.js"
o=$(out "$root")
check "S4: single-line double-quoted meta matching the stem passes" "OK" "$(field "$o" STATUS)"

# A saved workflow: scanned for meta and agent() tiers, never for framing.
root=$(mk_root S-saved)
mkdir -p "$root/.claude/workflows"
printf "export const meta = { name: 'saved-flow', description: 'Saved.' }\nconst r = await agent(\`x\`, { label:'x', model:'opus', effort:'low' })\nreturn r\n" > "$root/.claude/workflows/saved-flow.workflow.js"
o=$(out "$root")
check "S5: saved workflow counted" "1" "$(field "$o" SAVED_SCANNED)"
check "S5: saved workflow needs no sibling SKILL.md framing" "OK" "$(field "$o" STATUS)"
printf "const r = await agent(\`x\`, { label:'x', model:'opus' })\nreturn r\n" > "$root/.claude/workflows/bare.js"
o=$(out "$root")
check "S6: saved workflow without meta → ERROR missing_meta" "1" "$(grep -c 'TYPE=missing_meta FILE=.claude/workflows/bare.js' <<<"$o")"
check "S6: saved workflow agent() still needs effort" "1" "$(grep -c 'TYPE=missing_effort FILE=.claude/workflows/bare.js' <<<"$o")"
check_absent_framing=$(grep -c 'TYPE=unreachable_workflow\|TYPE=missing_sibling_skill' <<<"$o")
check "S6: no framing findings for a saved workflow" "0" "$check_absent_framing"
unset NO_AUTO_META

printf '\n%s: %d passed, %d failed\n' "$(basename "$0")" "$pass" "$fail"
[ "$fail" -eq 0 ]
