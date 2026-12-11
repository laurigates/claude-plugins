#!/usr/bin/env bash
# Regression tests for workflow-capture-survey.sh — the read-only collector
# behind session-plugin:session-workflow-capture.
#
# Covers: run listing from persisted scripts, mode join from the transcript
# (inline / scriptPath / name / resume), journal agent counts, origin
# classification (authored / adapted / verbatim, incl. a meta-less template
# matched by bytes), meta.name parsing (single-line meta, double quotes with an
# apostrophe), signals, owning-repo lookup from a plugin manifest, the calling
# repo from git, the plugins-repo settings override, SKIP on a missing session,
# --summary shape, --usage counts, and STATUS=WARN when the transcript has
# Workflow results but the on-disk layout is not found (#3683), and the pi
# transcript fallback through PI_SESSION_FILE (#4003).
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COLLECTOR="$SCRIPT_DIR/../workflow-capture-survey.sh"
# Keep git hermetic: an inherited GIT_DIR would point every git call elsewhere (#1745).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR
# The pi harness exports PI_SESSION_FILE into bash calls; a run under pi must
# not leak the real session into the Claude Code cases.
unset PI_SESSION_FILE
FIXTURES="$SCRIPT_DIR/fixtures"

pass=0
fail=0
check() {
  local label="$1" haystack="$2" needle="$3"
  if grep -qxF -e "$needle" <<<"$haystack"; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    echo "FAIL: $label"
    echo "  expected line: $needle"
  fi
}
check_absent() {
  local label="$1" haystack="$2" needle="$3"
  if grep -qF -e "$needle" <<<"$haystack"; then
    fail=$((fail + 1))
    echo "FAIL: $label (unexpected: $needle)"
  else
    pass=$((pass + 1))
  fi
}
value_of() { grep -m1 "^$2=" <<<"$1" | cut -d= -f2-; }

SANDBOX="$(mktemp -d)" || { echo "mktemp failed"; exit 1; }
[ -n "$SANDBOX" ] || { echo "empty sandbox path"; exit 1; }
trap 'rm -rf "$SANDBOX"' EXIT

HOME_DIR="$SANDBOX/home"
PROJECTS="$HOME_DIR/.claude/projects"
CACHE="$HOME_DIR/.claude/plugins/cache"
PROJ="$SANDBOX/proj"
SID="22222222-2222-2222-2222-222222222222"
SLUG_DIR="$PROJECTS/-sandbox-proj"
SESS="$SLUG_DIR/$SID"
mkdir -p "$SESS/workflows/scripts" "$PROJ/.claude/workflows" "$HOME_DIR/.claude/workflows"

# Calling repo: a git repo whose origin names me/proj.
git -C "$PROJ" init -q
git -C "$PROJ" remote add origin git@github.com:me/proj.git

# --- known workflows ---------------------------------------------------------
cat > "$PROJ/.claude/workflows/saved.workflow.js" <<'EOF'
export const meta = {
  name: 'saved-flow',
  description: 'A project-saved workflow',
}
const r = await agent('do it', {})
return r
EOF
cat > "$HOME_DIR/.claude/workflows/user.js" <<'EOF'
export const meta = { name: 'user-flow', description: 'User scope' }
return await agent('x', {})
EOF
TPL_ROOT="$CACHE/mkt/plug/1.0.0"
mkdir -p "$TPL_ROOT/.claude-plugin" "$TPL_ROOT/skills/s/workflows"
printf '{"name":"plug","repository":"https://github.com/acme/plugs"}\n' > "$TPL_ROOT/.claude-plugin/plugin.json"
cat > "$TPL_ROOT/skills/s/workflows/tpl.workflow.js" <<'EOF'
export const meta = {
  name: 'tpl',
  description: 'Bundled template',
  phases: [{ title: 'Fan', detail: 'one agent per item' }],
}
phase('Fan')
const out = await parallel(args.items.slice(0, 8).map(i => () => agent(`work ${i}`, {})))
return out
EOF
# A bundled template with no meta block at all (test-analyze's shape).
cat > "$TPL_ROOT/skills/s/workflows/nometa.workflow.js" <<'EOF'
// no meta here
return await agent('only', {})
EOF

# --- session runs --------------------------------------------------------------
# Run 1+2: an authored workflow run twice; run 2 leaves an agent unfinished.
cat > "$SESS/workflows/scripts/fresh-flow-wf_aaaa1111-001.js" <<'EOF'
export const meta = {
  name: 'fresh-flow',
  description: 'Authored in session',
  phases: [{ title: 'A' }, { title: 'B' }],
}
phase('A')
const a = await agent('one', {})
phase('B')
const b = await agent('two', {})
const c = await agent('three', {})
return [a, b, c]
EOF
cp "$SESS/workflows/scripts/fresh-flow-wf_aaaa1111-001.js" "$SESS/workflows/scripts/fresh-flow-wf_aaaa2222-002.js"
printf '\n// tweak\n' >> "$SESS/workflows/scripts/fresh-flow-wf_aaaa2222-002.js"
touch -t 202601010000.01 "$SESS/workflows/scripts/fresh-flow-wf_aaaa1111-001.js"
touch -t 202601010000.02 "$SESS/workflows/scripts/fresh-flow-wf_aaaa2222-002.js"
# Run 3: the bundled template, adapted (same meta.name, different bytes).
sed 's/slice(0, 8)/slice(0, 4)/' "$TPL_ROOT/skills/s/workflows/tpl.workflow.js" > "$SESS/workflows/scripts/tpl-wf_bbbb3333-003.js"
touch -t 202601010000.03 "$SESS/workflows/scripts/tpl-wf_bbbb3333-003.js"
# Run 4: the project-saved workflow run by name (persisted bytes identical).
cp "$PROJ/.claude/workflows/saved.workflow.js" "$SESS/workflows/scripts/saved-flow-wf_cccc4444-004.js"
touch -t 202601010000.04 "$SESS/workflows/scripts/saved-flow-wf_cccc4444-004.js"
# Run 5: the meta-less template pasted inline unchanged.
cp "$TPL_ROOT/skills/s/workflows/nometa.workflow.js" "$SESS/workflows/scripts/workflow-wf_dddd5555-005.js"
touch -t 202601010000.05 "$SESS/workflows/scripts/workflow-wf_dddd5555-005.js"
# Run 6: single-line meta, double quotes with an apostrophe.
cat > "$SESS/workflows/scripts/dq-flow-wf_eeee6666-006.js" <<'EOF'
export const meta = { name: "dq-flow", description: "Don't panic" }
return await agent('x', {})
EOF
touch -t 202601010000.06 "$SESS/workflows/scripts/dq-flow-wf_eeee6666-006.js"

journal() { # runId started returned
  local d="$SESS/subagents/workflows/$1" i
  mkdir -p "$d"
  { echo '{"type":"launched"}'
    for i in $(seq 1 "$2"); do printf '{"type":"started","key":"k%s","agentId":"a%s"}\n' "$i" "$i"; done
    for i in $(seq 1 "$3"); do printf '{"type":"result","key":"k%s","agentId":"a%s"}\n' "$i" "$i"; done
  } > "$d/journal.jsonl"
}
journal wf_aaaa1111-001 3 3
journal wf_aaaa2222-002 3 2
journal wf_bbbb3333-003 4 4

# Main transcript: tool_use + result per run (run 6 has no transcript record).
tu() { # id input-json
  printf '{"type":"assistant","message":{"content":[{"type":"tool_use","id":"%s","name":"Workflow","input":%s}]}}\n' "$1" "$2"
}
tr_() { # id runId workflowName
  printf '{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"%s","content":"ok"}]},"toolUseResult":{"status":"async_launched","runId":"%s","workflowName":"%s"}}\n' "$1" "$2" "$3"
}
{
  tu t1 '{"script":"export const meta = {}","args":{}}'; tr_ t1 wf_aaaa1111-001 fresh-flow
  tu t2 '{"scriptPath":"/x/fresh-flow-wf_aaaa1111-001.js","resumeFromRunId":"wf_aaaa1111-001"}'; tr_ t2 wf_aaaa2222-002 fresh-flow
  tu t3 '{"script":"..."}'; tr_ t3 wf_bbbb3333-003 tpl
  tu t4 '{"name":"saved-flow"}'; tr_ t4 wf_cccc4444-004 saved-flow
  tu t5 '{"script":"..."}'; tr_ t5 wf_dddd5555-005 workflow
  printf '{"type":"assistant","message":{"content":[{"type":"text","text":"no tool"}]}}\n'
} > "$SLUG_DIR/$SID.jsonl"

run() { WORKFLOW_CAPTURE_PROJECTS_DIR="$PROJECTS" WORKFLOW_CAPTURE_PLUGIN_CACHE="$CACHE" \
          bash "$COLLECTOR" --home-dir "$HOME_DIR" --project-dir "$PROJ" "$@"; }

# === TEST A: full session listing ==================================================
OUT=$(run --session-id "$SID"); rc=$?
check "A exit 0" "rc=$rc" "rc=0"
check "A transcript found" "$OUT" "TRANSCRIPT_AVAILABLE=true"
check "A transcript format claude-code" "$OUT" "TRANSCRIPT_FORMAT=claude-code"
check "A calling repo from git remote" "$OUT" "CALLING_REPO=me/proj"
check "A run count" "$OUT" "RUN_COUNT=6"
check "A run 1 mode inline" "$OUT" "RUN_1_MODE=inline"
check "A run 2 mode scriptPath" "$OUT" "RUN_2_MODE=scriptPath"
check "A run 2 resume" "$OUT" "RUN_2_RESUME=true"
check "A run 2 spawned" "$OUT" "RUN_2_AGENTS_SPAWNED=3"
check "A run 2 returned" "$OUT" "RUN_2_AGENTS_RETURNED=2"
check "A run 4 mode name" "$OUT" "RUN_4_MODE=name"
check "A run 4 verbatim saved" "$OUT" "RUN_4_MATCH=verbatim|project:saved-flow"
check "A run 6 no transcript record" "$OUT" "RUN_6_MODE=unknown"
check "A workflow count" "$OUT" "WORKFLOW_COUNT=5"
check "A fresh-flow name" "$OUT" "WORKFLOW_1_NAME=fresh-flow"
check "A fresh-flow runs" "$OUT" "WORKFLOW_1_RUNS=2"
check "A fresh-flow authored" "$OUT" "WORKFLOW_1_ORIGIN=authored"
check "A fresh-flow signals" "$OUT" "WORKFLOW_1_SIGNALS=reran unfinished_agents resumed"
check "A fresh-flow agent sites" "$OUT" "WORKFLOW_1_AGENT_SITES=3"
check "A fresh-flow phase calls" "$OUT" "WORKFLOW_1_PHASE_CALLS=2"
check "A tpl adapted" "$OUT" "WORKFLOW_2_ORIGIN=adapted"
check "A tpl match" "$OUT" "WORKFLOW_2_MATCH=bundled:tpl"
check "A tpl owning repo from plugin.json" "$OUT" "WORKFLOW_2_MATCH_REPO=acme/plugs"
check "A tpl signal" "$OUT" "WORKFLOW_2_SIGNALS=adapted_known"
check "A saved verbatim" "$OUT" "WORKFLOW_3_ORIGIN=verbatim"
check "A saved owning repo is calling repo" "$OUT" "WORKFLOW_3_MATCH_REPO=me/proj"
check "A meta-less template matched by bytes" "$OUT" "WORKFLOW_4_MATCH=bundled:nometa"
check "A meta-less template verbatim" "$OUT" "WORKFLOW_4_ORIGIN=verbatim"
check "A single-line double-quoted meta" "$OUT" "WORKFLOW_5_NAME=dq-flow"
check "A capture candidates (fresh-flow, tpl, dq-flow)" "$OUT" "CAPTURE_CANDIDATE_COUNT=3"
check "A friction signals (fresh-flow, tpl)" "$OUT" "FRICTION_SIGNAL_COUNT=2"
check "A known user scope" "$OUT" "SAVED_USER_COUNT=1"
check "A known project scope" "$OUT" "SAVED_PROJECT_COUNT=1"
check "A known bundled" "$OUT" "BUNDLED_TEMPLATE_COUNT=2"
check "A plugins repo from own manifest" "$OUT" "PLUGINS_REPO_SOURCE=manifest"
check "A status" "$OUT" "STATUS=OK"

# === TEST B: settings override for the plugins repo ===================================
printf -- '---\nworkflow_capture_repo: "me/my-plugins"\n---\nbody\n' > "$PROJ/.claude/session-plugin.local.md"
OUT=$(run --session-id "$SID" --summary)
check "B settings repo" "$OUT" "PLUGINS_REPO=me/my-plugins"
check "B settings source" "$OUT" "PLUGINS_REPO_SOURCE=settings-project"
check_absent "B --summary omits runs" "$OUT" "=== SESSION RUNS ==="
check_absent "B --summary omits known list" "$OUT" "KNOWN_1="
check "B --summary keeps counts" "$OUT" "CAPTURE_CANDIDATE_COUNT=3"
rm -f "$PROJ/.claude/session-plugin.local.md"
printf -- '---\njournal: none\nworkflow_capture_repo: me/user-plugins\n---\n' > "$HOME_DIR/.claude/session-plugin.local.md"
OUT=$(run --session-id "$SID" --summary)
check "B user settings source" "$OUT" "PLUGINS_REPO_SOURCE=settings-user"
check "B user settings repo" "$OUT" "PLUGINS_REPO=me/user-plugins"
rm -f "$HOME_DIR/.claude/session-plugin.local.md"

# === TEST C: SKIP paths ===============================================================
OUT=$(run --session-id 99999999-9999-9999-9999-999999999999); rc=$?
check "C unknown session exit 0" "rc=$rc" "rc=0"
check "C unknown session skip" "$OUT" "STATUS=SKIP"
check "C unknown session unavailable" "$OUT" "TRANSCRIPT_AVAILABLE=false"
check "C unknown session zero candidates" "$OUT" "CAPTURE_CANDIDATE_COUNT=0"
OUT=$(run); rc=$?
check "C no session id skip" "$OUT" "SKIP_REASON=no --session-id"
check "C no session id exit 0" "rc=$rc" "rc=0"
OUT=$(WORKFLOW_CAPTURE_PROJECTS_DIR="$SANDBOX/none" bash "$COLLECTOR" --session-id "$SID" --home-dir "$HOME_DIR" --project-dir "$PROJ")
check "C no projects dir skip" "$OUT" "SKIP_REASON=no projects dir"

# === TEST D: --usage =================================================================
# The current project's slug is derived from --project-dir.
USAGE_SLUG="$PROJECTS/$(printf '%s' "$PROJ" | sed 's/[^A-Za-z0-9]/-/g')"
mkdir -p "$USAGE_SLUG"
cp "$SLUG_DIR/$SID.jsonl" "$USAGE_SLUG/$SID.jsonl"
OUT=$(run --usage); rc=$?
check "D exit 0" "rc=$rc" "rc=0"
check "D sessions scanned" "$OUT" "SESSIONS_SCANNED=1"
check "D calls" "$OUT" "WORKFLOW_CALLS=5"
check "D inline" "$OUT" "CALLS_INLINE=3"
check "D scriptPath" "$OUT" "CALLS_SCRIPT_PATH=1"
check "D by name" "$OUT" "CALLS_BY_NAME=1"
check "D resume" "$OUT" "CALLS_RESUME=1"
check "D named" "$OUT" "NAMED_1=saved-flow|1"
check "D run name top" "$OUT" "RUN_NAME_1=fresh-flow|2"
check "D runs matching a known name (tpl, saved-flow)" "$OUT" "RUNS_MATCHING_KNOWN_NAME=2"
check "D current scope" "$OUT" "PROJECT_SCOPE=current"
# --all-projects also reads the -sandbox-proj slug.
OUT=$(run --usage --all-projects)
check "D all projects" "$OUT" "SESSIONS_SCANNED=2"
check "D all projects calls" "$OUT" "WORKFLOW_CALLS=10"
OUT=$(run --usage --all-projects --window-sessions 1)
check "D window caps sessions" "$OUT" "SESSIONS_SCANNED=1"
OUT=$(WORKFLOW_CAPTURE_PROJECTS_DIR="$SANDBOX/none" bash "$COLLECTOR" --usage --home-dir "$HOME_DIR" --project-dir "$PROJ")
check "D usage skip without projects dir" "$OUT" "STATUS=SKIP"

# === TEST E: review hardening ========================================================
P2="$SANDBOX/p2"; H2="$SANDBOX/h2"; PR2="$H2/.claude/projects"; C2="$H2/.claude/plugins/cache"
SID2="33333333-3333-3333-3333-333333333333"
mkdir -p "$P2" "$H2/.claude/workflows" "$PR2/-slug-a" "$PR2/-slug-b/$SID2/workflows/scripts" "$C2"
git -C "$P2" init -q
run2() { WORKFLOW_CAPTURE_PROJECTS_DIR="$PR2" WORKFLOW_CAPTURE_PLUGIN_CACHE="$C2" \
           bash "$COLLECTOR" --home-dir "$H2" --project-dir "$P2" "$@"; }

# Calling repo: GitHub only; other hosts and GitLab subgroups are unknown.
git -C "$P2" remote add origin ssh://git@git.corp.example:2222/team/svc.git
OUT=$(run2 --session-id "$SID2" --summary)
check "E non-GitHub origin is unknown" "$OUT" "CALLING_REPO=unknown"
check "E non-GitHub host reported" "$OUT" "CALLING_REPO_HOST=git.corp.example"
git -C "$P2" remote set-url origin https://gitlab.com/group/sub/repo.git
OUT=$(run2 --session-id "$SID2" --summary)
check "E GitLab subgroup is unknown" "$OUT" "CALLING_REPO=unknown"
OUT=$(GH_HOST=gitlab.com run2 --session-id "$SID2" --summary)
check "E GH_HOST names an enterprise host" "$OUT" "CALLING_REPO=group/sub"
git -C "$P2" remote remove origin
git -C "$P2" remote add upstream https://github.com/acme/app.git
OUT=$(run2 --session-id "$SID2" --summary)
check "E first remote stands in for origin" "$OUT" "CALLING_REPO=acme/app"

# Split session: the transcript in one slug, the session dir in another.
SC="$PR2/-slug-b/$SID2/workflows/scripts"
printf '{"type":"assistant","message":{"content":[{"type":"tool_use","id":"u1","name":"Workflow","input":{"name":"saved2"}}]}}\n' > "$PR2/-slug-a/$SID2.jsonl"
printf 'NOT JSON {{{\n' >> "$PR2/-slug-a/$SID2.jsonl"
printf '{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"u1","content":"ok"}]},"toolUseResult":{"runId":"wf_ffff0001-001","workflowName":"saved2"}}\n' >> "$PR2/-slug-a/$SID2.jsonl"
# By name, but the persisted bytes differ from the saved file: still verbatim.
printf "export const meta = { name: 'saved2', description: 'x' }\nreturn await agent('a', {})\n" > "$H2/.claude/workflows/saved2.js"
printf "export const meta = { name: 'saved2', description: 'x' }\n// harness-added line\nreturn await agent('a', {})\n" > "$SC/saved2-wf_ffff0001-001.js"
touch -t 202601010000.01 "$SC/saved2-wf_ffff0001-001.js"
OUT=$(run2 --session-id "$SID2")
check "E split session keeps the transcript" "$OUT" "RUN_1_MODE=name"
check "E malformed line does not drop the join" "$OUT" "RUN_1_RUN_ID=wf_ffff0001-001"
check "E by-name run with other bytes is verbatim" "$OUT" "WORKFLOW_1_ORIGIN=verbatim"

# A user-scope copy of a bundled template: the bundled original wins the match.
TR="$C2/mkt/plug/2.0.0"; mkdir -p "$TR/.claude-plugin" "$TR/skills/s/workflows"
printf '{"name":"plug","repository":{"url":"git+https://github.com/acme/plugs.git"}}\n' > "$TR/.claude-plugin/plugin.json"
printf "export const meta = { name: 'tpl2', description: 'x' }\nreturn await agent('t', {})\n" > "$TR/skills/s/workflows/tpl2.workflow.js"
cp "$TR/skills/s/workflows/tpl2.workflow.js" "$H2/.claude/workflows/tpl2.js"
cp "$TR/skills/s/workflows/tpl2.workflow.js" "$SC/tpl2-wf_ffff0002-002.js"
touch -t 202601010000.02 "$SC/tpl2-wf_ffff0002-002.js"
# Two unrelated scripts without meta: two workflows, no false rerun.
printf "return await agent('one', {})\n" > "$SC/workflow-wf_ffff0003-003.js"
printf "return await agent('two', {})\n" > "$SC/workflow-wf_ffff0004-004.js"
touch -t 202601010000.03 "$SC/workflow-wf_ffff0003-003.js"
touch -t 202601010000.04 "$SC/workflow-wf_ffff0004-004.js"
# A name with a backslash still groups with itself.
printf "export const meta = { name: 'scan\\\\tpaths', description: 'x' }\nreturn await agent('s', {})\n" > "$SC/scan-wf_ffff0005-005.js"
touch -t 202601010000.05 "$SC/scan-wf_ffff0005-005.js"
OUT=$(run2 --session-id "$SID2")
check "E bundled beats a user copy" "$OUT" "WORKFLOW_2_MATCH=bundled:tpl2"
check "E plugin repo from an object repository url" "$OUT" "WORKFLOW_2_MATCH_REPO=acme/plugs"
check "E unnamed scripts stay apart" "$OUT" "WORKFLOW_COUNT=5"
check_absent "E no false rerun for unnamed scripts" "$OUT" "SIGNALS=reran"
check "E backslash name groups with itself" "$OUT" "WORKFLOW_5_AGENT_SITES=1"

# --usage skips the corrupt line and counts the rest; ISSUE_COUNT is present.
OUT=$(run2 --usage --all-projects)
check "E usage counts past a corrupt line" "$OUT" "CALLS_BY_NAME=1"
check "E usage emits ISSUE_COUNT" "$OUT" "ISSUE_COUNT=0"

# === TEST F: only the installed plugin version counts ================================
# The cache keeps old versions; scanning it whole counted one template per version.
P3="$SANDBOX/p3"; H3="$SANDBOX/h3"; C3="$H3/.claude/plugins/cache"; SID3="44444444-4444-4444-4444-444444444444"
mkdir -p "$P3" "$H3/.claude/projects/-x/$SID3/workflows/scripts"
for v in 1.9.0 1.10.0; do
  mkdir -p "$C3/mkt/plug/$v/skills/s/workflows"
  printf "export const meta = { name: 'tpl3', description: '%s' }\nreturn await agent('t', {})\n" "$v" > "$C3/mkt/plug/$v/skills/s/workflows/tpl3.workflow.js"
done
printf "export const meta = { name: 'old-only', description: 'x' }\nreturn 1\n" > "$C3/mkt/plug/1.9.0/skills/s/workflows/old-only.workflow.js"
# The project is a source checkout of the same template: one name, one count.
mkdir -p "$P3/plug/skills/s/workflows"
cp "$C3/mkt/plug/1.10.0/skills/s/workflows/tpl3.workflow.js" "$P3/plug/skills/s/workflows/tpl3.workflow.js"
run3() { WORKFLOW_CAPTURE_PROJECTS_DIR="$H3/.claude/projects" WORKFLOW_CAPTURE_PLUGIN_CACHE="$C3" \
           bash "$COLLECTOR" --home-dir "$H3" --project-dir "$P3" "$@"; }
OUT=$(run3 --session-id "$SID3")
check "F newest version (1.10.0 sorts after 1.9.0)" "$OUT" "BUNDLED_TEMPLATE_COUNT=1"
check_absent "F old version's template not listed" "$OUT" "old-only"
check_absent "F no row from the old version" "$OUT" "/1.9.0/"
# A registry pin wins over the newest cached version.
mkdir -p "$H3/.claude/plugins"
printf '{"version":2,"plugins":{"plug@mkt":[{"scope":"user","installPath":"%s"},{"scope":"project","projectPath":"%s","installPath":"%s"}]}}\n' \
  "$C3/mkt/plug/1.10.0" "$P3" "$C3/mkt/plug/1.9.0" > "$H3/.claude/plugins/installed_plugins.json"
OUT=$(run3 --session-id "$SID3")
check "F project-scope registry entry wins" "$OUT" "BUNDLED_TEMPLATE_COUNT=2"
check "F registry version's template listed" "$OUT" "KNOWN_1=bundled|old-only||$C3/mkt/plug/1.9.0/skills/s/workflows/old-only.workflow.js"
# Another project: the user-scope entry applies.
P4="$SANDBOX/p4"; mkdir -p "$P4"
OUT=$(WORKFLOW_CAPTURE_PROJECTS_DIR="$H3/.claude/projects" WORKFLOW_CAPTURE_PLUGIN_CACHE="$C3" \
        bash "$COLLECTOR" --home-dir "$H3" --project-dir "$P4" --session-id "$SID3")
check "F user-scope entry for another project" "$OUT" "BUNDLED_TEMPLATE_COUNT=1"
check_absent "F user scope skips the project pin" "$OUT" "old-only"

# === TEST G: Workflow results with no recognised on-disk layout warn (#3683) =========
# A release that moves the persisted scripts and journals must not read as a
# session that ran no Workflow (RUN_COUNT=0 with STATUS=OK).
P5="$SANDBOX/p5"; H5="$SANDBOX/h5"; PR5="$H5/.claude/projects"; SL5="$PR5/-p5"
mkdir -p "$P5" "$SL5"
run5() { WORKFLOW_CAPTURE_PROJECTS_DIR="$PR5" WORKFLOW_CAPTURE_PLUGIN_CACHE="$H5/cache" \
           bash "$COLLECTOR" --home-dir "$H5" --project-dir "$P5" "$@"; }
SID5="55555555-5555-5555-5555-555555555555"
{ tu g1 '{"script":"..."}'; tr_ g1 wf_9999aaaa-001 moved-flow; } > "$SL5/$SID5.jsonl"
# The session dir exists, but the script sits where 2.1.325 never put it.
mkdir -p "$SL5/$SID5/workflows/runs"
printf "return 1\n" > "$SL5/$SID5/workflows/runs/moved-flow-wf_9999aaaa-001.js"
OUT=$(run5 --session-id "$SID5"); rc=$?
check "G exit 0 on WARN" "rc=$rc" "rc=0"
check "G no runs found" "$OUT" "RUN_COUNT=0"
check "G result count" "$OUT" "WORKFLOW_RESULT_COUNT=1"
check "G warns" "$OUT" "STATUS=WARN"
check "G issue count" "$OUT" "ISSUE_COUNT=1"
REASON=$(value_of "$OUT" REASON)
case "$REASON" in
  layout_unrecognized:*) pass=$((pass + 1)) ;;
  *) fail=$((fail + 1)); echo "FAIL: G reason names the cause (got: ${REASON:-none})" ;;
esac
if [ "${#REASON}" -le 200 ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL: G reason over 200 chars"; fi
OUT=$(run5 --session-id "$SID5" --summary)
check "G --summary warns too" "$OUT" "STATUS=WARN"
# The transcript alone, with no session dir at all, is the same failure.
SID6="66666666-6666-6666-6666-666666666666"
{ tu g2 '{"name":"x"}'; tr_ g2 wf_9999bbbb-002 x; } > "$SL5/$SID6.jsonl"
OUT=$(run5 --session-id "$SID6" --summary)
check "G transcript only warns" "$OUT" "STATUS=WARN"
# Controls: a session with no Workflow result stays OK at zero, and the layout
# that matches (TEST A's session) stays OK without a reason.
SID7="77777777-7777-7777-7777-777777777777"
printf '{"type":"assistant","message":{"content":[{"type":"text","text":"no tool"}]}}\n' > "$SL5/$SID7.jsonl"
mkdir -p "$SL5/$SID7"
OUT=$(run5 --session-id "$SID7")
check "G no results stays OK" "$OUT" "STATUS=OK"
check "G no results count" "$OUT" "WORKFLOW_RESULT_COUNT=0"
check_absent "G no reason on OK" "$OUT" "REASON="
# A journal for a result runId with no run script is half a layout: a release
# that moved only the scripts dir would otherwise read as RUN_COUNT=0 OK.
SID8="88888888-8888-8888-8888-888888888888"
{ tu g3 '{"name":"j"}'; tr_ g3 wf_9999cccc-003 j; } > "$SL5/$SID8.jsonl"
mkdir -p "$SL5/$SID8/subagents/workflows/wf_9999cccc-003"
printf '{"type":"launched"}\n' > "$SL5/$SID8/subagents/workflows/wf_9999cccc-003/journal.jsonl"
OUT=$(run5 --session-id "$SID8")
check "G journal only: no runs found" "$OUT" "RUN_COUNT=0"
check "G journal only: result count" "$OUT" "WORKFLOW_RESULT_COUNT=1"
check "G journal only warns" "$OUT" "STATUS=WARN"
check "G journal only issue count" "$OUT" "ISSUE_COUNT=1"
REASON=$(value_of "$OUT" REASON)
case "$REASON" in
  layout_unrecognized:*journal*) pass=$((pass + 1)) ;;
  *) fail=$((fail + 1)); echo "FAIL: G journal only reason names the found journal (got: ${REASON:-none})" ;;
esac
if [ "${#REASON}" -le 200 ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL: G journal only reason over 200 chars"; fi
# A run script under workflows/scripts/ is a recognised layout even when no
# result runId has a journal: the run_count guard keeps this session OK.
SID9="99999999-9999-9999-9999-999999999999"
{ tu g4 '{"name":"s"}'; tr_ g4 wf_9999dddd-004 s; } > "$SL5/$SID9.jsonl"
mkdir -p "$SL5/$SID9/workflows/scripts"
printf "return 1\n" > "$SL5/$SID9/workflows/scripts/scripted-flow-wf_9999dddd-004.js"
OUT=$(run5 --session-id "$SID9")
check "G scripts only: run found" "$OUT" "RUN_COUNT=1"
check "G scripts only stays OK" "$OUT" "STATUS=OK"
check_absent "G scripts only has no reason" "$OUT" "REASON="
OUT=$(run --session-id "$SID")
check "G recognised layout stays OK" "$OUT" "STATUS=OK"
check "G recognised layout result count" "$OUT" "WORKFLOW_RESULT_COUNT=5"
check_absent "G recognised layout has no reason" "$OUT" "REASON="

# === TEST H: pi transcript fallback through PI_SESSION_FILE (#4003) =================
# The Claude Code lookup stays first; a pi session header in PI_SESSION_FILE is
# the fallback. No pi Workflow artefact layout is known yet, so a resolved pi
# transcript reports layout_unrecognized instead of "session not found".
PI_FIX="$FIXTURES/workflow-capture-pi-session.jsonl"
NOT_PI_FIX="$FIXTURES/workflow-capture-not-pi.jsonl"
SID_PI="0198c0de-0000-7000-8000-000000004003"
OUT=$(PI_SESSION_FILE="$PI_FIX" run --session-id "$SID_PI"); rc=$?
check "H pi exit 0" "rc=$rc" "rc=0"
check "H pi transcript available" "$OUT" "TRANSCRIPT_AVAILABLE=true"
check "H pi transcript format" "$OUT" "TRANSCRIPT_FORMAT=pi"
check "H pi transcript path" "$OUT" "TRANSCRIPT=$PI_FIX"
check "H pi status warn" "$OUT" "STATUS=WARN"
check "H pi issue count" "$OUT" "ISSUE_COUNT=1"
check "H pi zero runs" "$OUT" "RUN_COUNT=0"
check_absent "H pi is not reported as session not found" "$OUT" "session not found"
SKIPR=$(value_of "$OUT" SKIP_REASON)
case "$SKIPR" in
  layout_unrecognized:*) pass=$((pass + 1)) ;;
  *) fail=$((fail + 1)); echo "FAIL: H pi SKIP_REASON is layout_unrecognized (got: ${SKIPR:-none})" ;;
esac
REASON=$(value_of "$OUT" REASON)
case "$REASON" in
  layout_unrecognized:*pi*) pass=$((pass + 1)) ;;
  *) fail=$((fail + 1)); echo "FAIL: H pi REASON is layout_unrecognized naming pi (got: ${REASON:-none})" ;;
esac
if [ "${#REASON}" -le 200 ]; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL: H pi reason over 200 chars"; fi
# --summary keeps the same verdict, which is what session-end reads.
OUT=$(PI_SESSION_FILE="$PI_FIX" run --session-id "$SID_PI" --summary)
check "H pi summary format" "$OUT" "TRANSCRIPT_FORMAT=pi"
check "H pi summary status" "$OUT" "STATUS=WARN"
# Under pi there is usually no ~/.claude/projects at all: the fallback still engages.
OUT=$(PI_SESSION_FILE="$PI_FIX" WORKFLOW_CAPTURE_PROJECTS_DIR="$SANDBOX/none" \
        bash "$COLLECTOR" --session-id "$SID_PI" --home-dir "$HOME_DIR" --project-dir "$PROJ")
check "H pi without projects dir" "$OUT" "TRANSCRIPT_FORMAT=pi"
# The Claude Code transcript wins over PI_SESSION_FILE when both resolve.
OUT=$(PI_SESSION_FILE="$PI_FIX" run --session-id "$SID")
check "H claude lookup stays first" "$OUT" "TRANSCRIPT_FORMAT=claude-code"
check "H claude lookup run count" "$OUT" "RUN_COUNT=6"
# A non-pi file in PI_SESSION_FILE is not accepted; the reason names both attempts.
OUT=$(PI_SESSION_FILE="$NOT_PI_FIX" run --session-id "$SID_PI"); rc=$?
check "H non-pi exit 0" "rc=$rc" "rc=0"
check "H non-pi unavailable" "$OUT" "TRANSCRIPT_AVAILABLE=false"
check "H non-pi skip" "$OUT" "STATUS=SKIP"
check_absent "H non-pi has no pi format" "$OUT" "TRANSCRIPT_FORMAT=pi"
SKIPR=$(value_of "$OUT" SKIP_REASON)
case "$SKIPR" in
  "session not found under projects dir"*PI_SESSION_FILE*) pass=$((pass + 1)) ;;
  *) fail=$((fail + 1)); echo "FAIL: H non-pi reason names both attempts (got: ${SKIPR:-none})" ;;
esac
# A PI_SESSION_FILE naming a missing file is not accepted either.
OUT=$(PI_SESSION_FILE="$SANDBOX/missing.jsonl" run --session-id "$SID_PI")
check "H missing pi file unavailable" "$OUT" "TRANSCRIPT_AVAILABLE=false"
SKIPR=$(value_of "$OUT" SKIP_REASON)
case "$SKIPR" in
  "session not found under projects dir"*PI_SESSION_FILE*) pass=$((pass + 1)) ;;
  *) fail=$((fail + 1)); echo "FAIL: H missing pi file reason names both attempts (got: ${SKIPR:-none})" ;;
esac
# Control: with PI_SESSION_FILE unset, the Claude-only reason is unchanged.
OUT=$(run --session-id "$SID_PI")
check "H unset pi file keeps the Claude reason" "$OUT" "SKIP_REASON=session not found under projects dir"

echo ""
echo "workflow-capture-survey: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
