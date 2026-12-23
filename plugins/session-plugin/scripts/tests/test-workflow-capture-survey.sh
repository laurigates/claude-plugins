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
# --summary shape, --usage counts, STATUS=WARN when the transcript has
# Workflow results but the on-disk layout is not found (#3683), and the pi
# transcript fallback through PI_SESSION_FILE (#4003).
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COLLECTOR="$SCRIPT_DIR/../workflow-capture-survey.sh"
# Keep git hermetic: an inherited GIT_DIR would point every git call elsewhere (#1745).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR
# The pi harness exports PI_SESSION_FILE into bash calls; an inherited one would
# make every SKIP case below resolve the caller's real pi transcript.
unset PI_SESSION_FILE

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
check "A Claude transcript reports its format" "$OUT" "TRANSCRIPT_FORMAT=claude-code"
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
# Neither format resolved: the reason names both lookups (#4003).
check "C unknown session names formats tried" "$OUT" "SKIP_REASON=session not found under projects dir (tried: claude-code projects dir; pi: PI_SESSION_FILE unset)"
OUT=$(run); rc=$?
check "C no session id skip" "$OUT" "SKIP_REASON=no --session-id"
check "C no session id exit 0" "rc=$rc" "rc=0"
OUT=$(WORKFLOW_CAPTURE_PROJECTS_DIR="$SANDBOX/none" bash "$COLLECTOR" --session-id "$SID" --home-dir "$HOME_DIR" --project-dir "$PROJ")
check "C no projects dir skip" "$OUT" "SKIP_REASON=no projects dir (tried: claude-code projects dir; pi: PI_SESSION_FILE unset)"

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

# === TEST H: pi transcript fallback through PI_SESSION_FILE (#4003) ==================
# Under pi there is no Claude projects entry for the session. The pi session file
# holds the SubagentWorkflow calls, so a session without one is a real zero.
PIH="$SANDBOX/pi-home"; PIDIR="$PIH/.pi/agent/sessions/--sandbox-pi--"
EMPTY_PROJECTS="$SANDBOX/pi-empty-projects"
mkdir -p "$PIDIR" "$EMPTY_PROJECTS" || exit 1
PI_FILE="$PIDIR/2026-12-07T10-00-00-000Z_abc.jsonl"
{
  printf '%s\n' '{"type":"session","version":3,"id":"abc","timestamp":"2026-12-07T10:00:00.000Z","cwd":"/sandbox/pi"}'
  printf '%s\n' '{"type":"message","message":{"role":"assistant","content":[{"type":"text","text":"hi"}]}}'
} > "$PI_FILE"
runpi() { WORKFLOW_CAPTURE_PROJECTS_DIR="$EMPTY_PROJECTS" WORKFLOW_CAPTURE_PLUGIN_CACHE="$CACHE" \
            bash "$COLLECTOR" --home-dir "$PIH" --project-dir "$PROJ" "$@"; }
OUT=$(PI_SESSION_FILE="$PI_FILE" runpi --session-id "$SID"); rc=$?
check "H exit 0" "rc=$rc" "rc=0"
check "H pi transcript resolves" "$OUT" "TRANSCRIPT_AVAILABLE=true"
check "H pi format reported" "$OUT" "TRANSCRIPT_FORMAT=pi"
check "H pi transcript path" "$OUT" "TRANSCRIPT=$PI_FILE"
check "H no workflow call is a real zero" "$OUT" "STATUS=OK"
check "H zero runs" "$OUT" "RUN_COUNT=0"
check_absent "H not reported as a missing session" "$OUT" "session not found under projects dir"
check_absent "H not reported as a Claude transcript" "$OUT" "TRANSCRIPT_FORMAT=claude-code"
check_absent "H no skip reason" "$OUT" "SKIP_REASON="
OUT=$(PI_SESSION_FILE="$PI_FILE" runpi --session-id "$SID" --summary)
check "H --summary pi format" "$OUT" "TRANSCRIPT_FORMAT=pi"
check "H --summary OK" "$OUT" "STATUS=OK"
# Under pi the Claude projects dir may not exist at all.
OUT=$(PI_SESSION_FILE="$PI_FILE" WORKFLOW_CAPTURE_PROJECTS_DIR="$SANDBOX/pi-no-such-dir" \
        WORKFLOW_CAPTURE_PLUGIN_CACHE="$CACHE" bash "$COLLECTOR" --home-dir "$PIH" --project-dir "$PROJ" --session-id "$SID")
check "H no projects dir still resolves pi" "$OUT" "TRANSCRIPT_FORMAT=pi"
# Controls: a non-pi file in PI_SESSION_FILE, and a missing one, keep the old skip.
NOT_PI="$PIDIR/not-pi.jsonl"
printf '%s\n' '{"type":"assistant","message":{"content":[]}}' > "$NOT_PI"
OUT=$(PI_SESSION_FILE="$NOT_PI" runpi --session-id "$SID")
check "H non-pi file: unavailable" "$OUT" "TRANSCRIPT_AVAILABLE=false"
check "H non-pi file: skip names formats tried" "$OUT" "SKIP_REASON=session not found under projects dir (tried: claude-code projects dir; pi: PI_SESSION_FILE has no pi session header)"
check_absent "H non-pi file: no pi format" "$OUT" "TRANSCRIPT_FORMAT=pi"
OUT=$(PI_SESSION_FILE="$PIDIR/missing.jsonl" runpi --session-id "$SID")
check "H missing file: skip names formats tried" "$OUT" "SKIP_REASON=session not found under projects dir (tried: claude-code projects dir; pi: PI_SESSION_FILE not a readable file)"
# The Claude lookup stays authoritative over PI_SESSION_FILE.
OUT=$(PI_SESSION_FILE="$PI_FILE" run --session-id "$SID")
check "H Claude lookup stays authoritative" "$OUT" "TRANSCRIPT_FORMAT=claude-code"
check "H Claude lookup keeps OK" "$OUT" "STATUS=OK"

# === TEST I: SubagentWorkflow runs in a pi session file (#4003) ======================
# Record shapes from pi 1.10.0 / pi-subagents 0.26.3; content is synthetic.
PITMP="$SANDBOX/pi-tmp"; PIPROJ="$SANDBOX/pi.proj"
PITASKS="$PITMP/pi-subagents-$(id -u)/$(sed 's#/#-#g; s#^-*##' <<<"$PIPROJ")/pi-sess/tasks"
mkdir -p "$PITASKS" "$PIPROJ/.pi/workflows" "$PIPROJ/.agents/workflows" "$PIH/.pi/agent/workflows" || exit 1
wf() { printf "export const meta = {\n  name: '%s',\n  description: 'd',\n};\nphase('a');\nawait agent('x');\nawait agent('y');\n" "$1"; }
pi_head() { jq -cn --arg c "$PIPROJ" '{type:"session",version:3,id:"pi-sess",timestamp:"2026-12-07T10:00:00.000Z",cwd:$c}'; }
pi_call() { # call id, arguments JSON
  jq -cn --arg id "$1" --argjson a "$2" '{type:"message",message:{role:"assistant",content:[{type:"text",text:"ok"},{type:"toolCall",id:$id,name:"SubagentWorkflow",arguments:$a}]}}'; }
pi_started() { # call id, run id, name
  jq -cn --arg id "$1" --arg r "$2" --arg n "$3" '{type:"message",message:{role:"toolResult",toolCallId:$id,toolName:"SubagentWorkflow",isError:false,content:[{type:"text",text:("Workflow \"" + $n + "\" started in the background.\nTask ID: " + $r + "\n")}],details:{taskId:$r}}}'; }
pi_note() { # run id, status, done, total
  jq -cn --arg r "$1" --arg s "$2" --arg d "$3" --arg t "$4" '{r:$r,s:$s,c:("<task-notification>\n<task-id>" + $r + "</task-id>\n<status>Done</status>\n<summary>Workflow \"w 9/9 agents\" " + $s + " — " + $d + "/" + $t + " agents</summary>\n<result>1/1 agents</result>\n</task-notification>")}'; }
pi_notes() { # pi_note objects on stdin -> one custom_message, grouped as the outbox does
  jq -cs '{type:"custom_message",customType:"subagent-notification",display:true,content:(map(.c)|join("\n\n")),
           details:({id:.[0].r,status:.[0].s} + (if length > 1 then {others:(.[1:]|map({id:.r,status:.s}))} else {} end))}'; }
runpi2() { PI_SESSION_FILE="$1" TMPDIR="$PITMP" WORKFLOW_CAPTURE_PROJECTS_DIR="$EMPTY_PROJECTS" WORKFLOW_CAPTURE_PLUGIN_CACHE="$SANDBOX/none" \
             bash "$COLLECTOR" --home-dir "$PIH" --project-dir "$PIPROJ" --session-id pi-sess "${@:2}"; }
wf saved-proj > "$PIPROJ/.pi/workflows/saved-proj.js"
wf saved-agents > "$PIPROJ/.agents/workflows/saved-agents.js"
wf saved-user > "$PIH/.pi/agent/workflows/saved-user.js"
wf on-disk > "$PITASKS/wf_disk01.workflow.js"
printf '%s\n' '{"index":0,"key":"a","ok":true,"text":"t"}' '{"index":1,"key":"b","ok":false,"error":"e"}' > "$PITASKS/wf_disk01.workflow.jsonl"
PI_RUNS="$PIDIR/2026-12-07T11-00-00-000Z_pi-sess.jsonl"
{
  pi_head
  pi_call c1 "$(wf inline-one | jq -Rs '{script:.}')"; pi_started c1 wf_inline1 inline-one
  pi_call c2 "$(wf on-disk | jq -Rs '{script:.}')"; pi_started c2 wf_disk01 on-disk
  pi_call c3 '{"name":"saved-proj"}'; pi_started c3 wf_named1 saved-proj
  { pi_note wf_inline1 completed 2 3; pi_note wf_named1 error 0 1; } | pi_notes
  pi_call c4 '{"scriptPath":"gone/edited.js","script":"ignored","resumeFromRunId":"wf_inline1"}'; pi_started c4 wf_again1 inline-one
  pi_call c5 '{"script":"no meta"}'
  jq -cn '{type:"message",message:{role:"toolResult",toolCallId:"c5",toolName:"SubagentWorkflow",isError:false,content:[{type:"text",text:"Script has no meta"}]}}'
  printf '%s\n' '{"type":"message","message":{"role":"assistant","content":[{"type":"toolCall","id":"b1","name":"bash","arguments":{"command":"ls"}}]}}' '{"truncated'
} > "$PI_RUNS"
OUT=$(runpi2 "$PI_RUNS"); rc=$?
check "I exit 0" "rc=$rc" "rc=0"
check "I runs counted" "$OUT" "RUN_COUNT=4"
check "I rejected call is not a run" "$OUT" "CALLS_WITHOUT_RUN=1"
check "I status OK" "$OUT" "STATUS=OK"
check "I inline run id" "$OUT" "RUN_1_RUN_ID=wf_inline1"
check "I inline name from the script" "$OUT" "RUN_1_NAME=inline-one"
check "I inline mode" "$OUT" "RUN_1_MODE=inline"
check "I inline script is addressed in the session file" "$OUT" "RUN_1_SCRIPT=$PI_RUNS#c1"
check "I agents spawned from the notification" "$OUT" "RUN_1_AGENTS_SPAWNED=3"
check "I agents returned from the notification" "$OUT" "RUN_1_AGENTS_RETURNED=2"
check "I notification source" "$OUT" "RUN_1_AGENTS_SOURCE=notification"
check "I notification status" "$OUT" "RUN_1_STATUS=completed"
check "I persisted script used when present" "$OUT" "RUN_2_SCRIPT=$PITASKS/wf_disk01.workflow.js"
check "I journal source" "$OUT" "RUN_2_AGENTS_SOURCE=journal"
check "I journal spawned" "$OUT" "RUN_2_AGENTS_SPAWNED=2"
check "I journal returned" "$OUT" "RUN_2_AGENTS_RETURNED=1"
check "I no notification: status unknown" "$OUT" "RUN_2_STATUS=unknown"
check "I name mode matches the project copy" "$OUT" "RUN_3_MATCH=verbatim|project:saved-proj"
check "I second run of a grouped notification" "$OUT" "RUN_3_STATUS=error"
check "I scriptPath wins over script" "$OUT" "RUN_4_MODE=scriptPath"
check "I resume" "$OUT" "RUN_4_RESUME=true"
check "I name from the launch text when the script is gone" "$OUT" "RUN_4_NAME=inline-one"
check "I counts unknown, not zero" "$OUT" "RUN_4_AGENTS_SPAWNED=unknown"
check "I no count source" "$OUT" "RUN_4_AGENTS_SOURCE=none"
check "I rerun and resume signals" "$OUT" "WORKFLOW_1_SIGNALS=reran unfinished_agents resumed"
check "I failed signal" "$OUT" "WORKFLOW_3_SIGNALS=unfinished_agents failed"
check "I pi saved dirs: project" "$OUT" "SAVED_PROJECT_COUNT=2"
check "I pi saved dirs: user" "$OUT" "SAVED_USER_COUNT=1"
check "I agent sites from the inline script" "$OUT" "WORKFLOW_2_AGENT_SITES=2"
OUT=$(runpi2 "$PI_RUNS" --summary)
check "I --summary runs" "$OUT" "RUN_COUNT=4"
check "I --summary candidates" "$OUT" "CAPTURE_CANDIDATE_COUNT=2"
LEFT=$(find "$PITMP" -maxdepth 1 -name 'workflow-capture.*')
check "I temp dir removed" "left=$LEFT" "left="
# Calls that never got a run id: rejected, or a moved result layout. Not a zero.
PI_REJ="$PIDIR/rejected.jsonl"
{ pi_head; pi_call c1 '{"script":"x"}'; } > "$PI_REJ"
OUT=$(runpi2 "$PI_REJ" --summary)
check "I calls without any run id warn" "$OUT" "STATUS=WARN"
case "$(value_of "$OUT" REASON)" in
  layout_unrecognized:*) pass=$((pass + 1)) ;;
  *) fail=$((fail + 1)); echo "FAIL: I calls without a run id name layout_unrecognized" ;;
esac
# A malformed argument value must not hide the runs after it.
PI_BAD="$PIDIR/bad-args.jsonl"
{
  pi_head
  pi_call c1 '{"scriptPath":{"path":"x.js"}}'; pi_started c1 wf_bad1 bad-args
  pi_call c2 "$(wf after-bad | jq -Rs '{script:.}')"; pi_started c2 wf_good1 after-bad
} > "$PI_BAD"
OUT=$(runpi2 "$PI_BAD")
check "I object scriptPath keeps its own run" "$OUT" "WORKFLOW_1_NAME=bad-args"
check "I object scriptPath keeps the later run" "$OUT" "WORKFLOW_2_NAME=after-bad"
check "I no agent counts: unfinished is unknown, not 0" "$OUT" "WORKFLOW_2_UNFINISHED_AGENTS=unknown"
check "I no agent counts: no friction signal from it" "$OUT" "WORKFLOW_2_SIGNALS=none"

echo ""
echo "workflow-capture-survey: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
