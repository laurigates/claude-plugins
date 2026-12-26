#!/usr/bin/env bash
# Regression tests for distill-survey.sh — the read-only distill collector.
# Covers: churn exclusion, cross-session recurrence, commit-bracketing,
# just-coverage exclusion, exact HOT_FILES, .claude/worktrees prune, SKIP on
# empty/missing, --summary shape, the RULE_HINTS_FROM_TOOLING denial signal,
# (TEST N, #2683) argument stability + compound-line exclusion, and (TEST Q)
# the HAND_ROLLED signal.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COLLECTOR="$SCRIPT_DIR/../distill-survey.sh"
# The pi harness exports PI_SESSION_FILE and the OpenCode adapter exports
# OPENCODE_SESSION_ID into bash calls; keep the suite hermetic.
unset PI_SESSION_FILE OPENCODE_SESSION_ID

pass=0
fail=0
check() {
  local label="$1" haystack="$2" needle="$3"
  if grep -qF -e "$needle" <<<"$haystack"; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    echo "FAIL: $label"
    echo "  expected to find: $needle"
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

SANDBOX="$(mktemp -d)" || { echo "mktemp failed"; exit 1; }
[ -n "$SANDBOX" ] || { echo "empty sandbox path"; exit 1; }
trap 'rm -rf "$SANDBOX"' EXIT

SID="11111111-1111-1111-1111-111111111111"
PROJECTS="$SANDBOX/projects"
SLUG="$PROJECTS/-proj-slug"
mkdir -p "$SLUG"

# Project dir with a justfile so the just-coverage branch runs.
PROJ="$SANDBOX/proj"
mkdir -p "$PROJ"
printf 'deploy:\n\thelm upgrade myrel ./chart\n' > "$PROJ/justfile"

# just stub (test seam) — emits a dump whose recipe name AND body command are
# used to exclude session commands as already-covered. JUST_ARGV_LOG records
# argv. An unknown call FAILS, loudly (#2569): answering it with a clean exit
# would let a new call in the collector pass unexercised.
STUB="$SANDBOX/stub"
mkdir -p "$STUB"
cat > "$STUB/just" <<'JUSTSTUB'
#!/usr/bin/env bash
if [ -n "${JUST_ARGV_LOG:-}" ]; then printf '%s\n' "$*" >> "$JUST_ARGV_LOG"; fi
case "$*" in
  *"--dump"*) echo '{"recipes":{"deploy":{"body":[["helm upgrade myrel ./chart"]]}}}' ;;
  *) echo "just stub: unexpected argv: $*" >&2; exit 1 ;;
esac
JUSTSTUB
chmod +x "$STUB/just"

# --- Current session transcript ---------------------------------------------
bash_line() { printf '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Bash","input":{"command":%s}}]}}\n' "$(jq -Rn --arg c "$1" '$c')"; }
{
  bash_line 'git status'                       # churn, before commit
  bash_line 'terraform apply -auto-approve'    # recurs across sessions → candidate
  bash_line 'kubectl apply -f deploy/'         # bracketed but <path> never repeats → dropped (#2683)
  bash_line 'docker compose up -d'             # bracketed + fully literal → candidate
  bash_line 'helm upgrade myrel ./chart'       # covered by recipe body → excluded
  bash_line 'git commit -m "ship it"'          # commit delimiter
  bash_line 'just deploy'                       # covered by recipe name → excluded
  # HOT file: three edits of the same file
  printf '{"toolUseResult":{"filePath":"/repo/config.yaml","type":"update"}}\n'
  printf '{"toolUseResult":{"filePath":"/repo/config.yaml","type":"update"}}\n'
  printf '{"toolUseResult":{"filePath":"/repo/config.yaml","type":"update"}}\n'
  # a one-off file write (below the ≥3 threshold)
  printf '{"toolUseResult":{"filePath":"/repo/main.tf","type":"create"}}\n'
  # repeated permission denials
  printf '{"toolDenialKind":"user-rejected"}\n'
  printf '{"toolDenialKind":"user-rejected"}\n'
} > "$SLUG/$SID.jsonl"

# --- A SEPARATE older session in the same project dir -----------------------
bash_line 'terraform apply -auto-approve' > "$SLUG/22222222-2222-2222-2222-222222222222.jsonl"

run() {
  DISTILL_SURVEY_PROJECTS_DIR="$PROJECTS" DISTILL_SURVEY_JUST_BIN="$STUB/just" \
    bash "$COLLECTOR" --session-id "$SID" --project-dir "$PROJ" "$@"
}

# --- TEST A: meta + availability --------------------------------------------
export JUST_ARGV_LOG="$SANDBOX/just-argv.log"
: > "$JUST_ARGV_LOG"
out=$(run)
# The one call the collector makes reached a real arm of the stub, and nothing
# else was asked: with the fallthrough failing, a new call would also be red.
if [ "$(cat "$JUST_ARGV_LOG")" = "--dump --dump-format json" ]; then
  pass=$((pass + 1))
else
  fail=$((fail + 1)); echo "FAIL: A: exactly one just call, the recipe dump (got: $(tr '\n' '|' < "$JUST_ARGV_LOG"))"
fi
unset JUST_ARGV_LOG
if "$STUB/just" --list >/dev/null 2>&1; then
  fail=$((fail + 1)); echo "FAIL: A: the just stub fails an unknown call instead of answering it"
else
  pass=$((pass + 1))
fi
check "A: transcript available" "$out" "TRANSCRIPT_AVAILABLE=true"
check "A: both sessions scanned" "$out" "SESSIONS_SCANNED=2"
check "A: just dump consumed" "$out" "JUST_AVAILABLE=true"
check "A: meta STATUS OK" "$out" "$(printf '=== SESSION_META ===')"

# --- TEST B: recipe candidates ----------------------------------------------
cand=$(printf '%s' "$out" | sed -n '/=== RECIPE_CANDIDATES ===/,/=== END RECIPE_CANDIDATES ===/p')
check "B: cross-session recurring command surfaces" "$cand" "terraform apply -auto-approve"
check "B: recurrence count is 2" "$cand" "_SESSIONS=2"
check "B: commit-bracketed command surfaces" "$cand" "docker compose up -d"
check "B: bracketed flag set" "$cand" "_BRACKETED=yes"
check "B: literal shapes are labelled stable" "$cand" "_STABLE_ARGS=literal"
check_absent "B: bracketed shape with a never-repeated <path> excluded (#2683)" "$cand" "kubectl apply -f <path>"
check "B: novel tokens emitted" "$cand" "NOVEL_TOKENS=terraform,apply"
check "B: concrete _FIRST example preserved" "$cand" "_FIRST=terraform apply -auto-approve"
check_absent "B: churn (git status) excluded" "$cand" "git status"
check_absent "B: just-recipe-name command excluded" "$cand" "just deploy"
check_absent "B: just-recipe-body command excluded" "$cand" "helm upgrade myrel"

# --- TEST C: hot files (exact filePath, ≥3) ---------------------------------
hot=$(printf '%s' "$out" | sed -n '/=== HOT_FILES ===/,/=== END HOT_FILES ===/p')
check "C: hot file surfaced from exact filePath" "$hot" "HOT_1_FILE=/repo/config.yaml"
check "C: hot file total is 3" "$hot" "HOT_1_TOTAL=3"
check "C: edit op breakdown" "$hot" "HOT_1_EDITS=3"
check_absent "C: below-threshold file not surfaced" "$hot" "main.tf"

# --- TEST D: commit intervals (no n-gram, just grouping) --------------------
ci=$(printf '%s' "$out" | sed -n '/=== COMMIT_INTERVALS ===/,/=== END COMMIT_INTERVALS ===/p')
check "D: first interval ended by commit" "$ci" "INTERVAL_1_ENDED_BY=commit"
check "D: commit interval carries the bracketed cmds" "$ci" "kubectl apply -f <path>"
check_absent "D: churn excluded from interval grouping" "$ci" "git status"

# --- TEST E: command digest --------------------------------------------------
dg=$(printf '%s' "$out" | sed -n '/=== COMMAND_DIGEST ===/,/=== END COMMAND_DIGEST ===/p')
check "E: digest lists normalized commands" "$dg" "helm upgrade myrel <path>"

# --- TEST F: rule hints from repeated denials -------------------------------
rh=$(printf '%s' "$out" | sed -n '/=== RULE_HINTS_FROM_TOOLING ===/,/=== END RULE_HINTS_FROM_TOOLING ===/p')
check "F: repeated denial raises the mechanical rule signal" "$rh" "RULES_SIGNAL=denials"
check "F: per-kind denial count" "$rh" "DENIAL_user-rejected=2"

# --- TEST G: --summary shape -------------------------------------------------
sm=$(run --summary)
check "G: summary header" "$sm" "=== DISTILL SURVEY SUMMARY ==="
check "G: recipe candidate count" "$sm" "RECIPE_CANDIDATE_COUNT=2"
check "G: hot file count" "$sm" "HOT_FILE_COUNT=1"
check "G: process signal present" "$sm" "PROCESS_SIGNAL="
check "G: available flag" "$sm" "TRANSCRIPT_AVAILABLE=true"
check_absent "G: summary omits full candidate detail" "$sm" "CANDIDATE_1="

# --- TEST H: SKIP on empty projects dir -------------------------------------
EMPTY="$SANDBOX/empty-projects"
mkdir -p "$EMPTY"
out=$(DISTILL_SURVEY_PROJECTS_DIR="$EMPTY" bash "$COLLECTOR" --session-id "$SID" --project-dir "$PROJ")
rc=$?
check "H: exits 0 on empty projects dir" "$rc" "0"
check "H: transcript unavailable" "$out" "TRANSCRIPT_AVAILABLE=false"
check "H: STATUS SKIP" "$out" "STATUS=SKIP"
check "H: zeroed recipe section" "$out" "$(printf '=== RECIPE_CANDIDATES ===\nCOUNT=0')"

# --- TEST I: SKIP when no --session-id --------------------------------------
out=$(DISTILL_SURVEY_PROJECTS_DIR="$PROJECTS" bash "$COLLECTOR" --project-dir "$PROJ")
check "I: no session id → unavailable" "$out" "TRANSCRIPT_AVAILABLE=false"

# --- TEST J: .claude/worktrees copies are pruned (#1492/#1548) ---------------
# A transcript for our session id living ONLY under a .claude/worktrees path
# must be pruned by the finder → the session is not found → SKIP.
WT_PROJECTS="$SANDBOX/wt-projects"
mkdir -p "$WT_PROJECTS/-x/.claude/worktrees/w"
cp "$SLUG/$SID.jsonl" "$WT_PROJECTS/-x/.claude/worktrees/w/$SID.jsonl"
out=$(DISTILL_SURVEY_PROJECTS_DIR="$WT_PROJECTS" bash "$COLLECTOR" --session-id "$SID" --project-dir "$PROJ")
check "J: worktree-only transcript pruned → unavailable" "$out" "TRANSCRIPT_AVAILABLE=false"
check_absent "J: no .claude/worktrees path leaks into output" "$out" ".claude/worktrees"

# --- TEST K: format key on the Claude Code path ------------------------------
out=$(run)
check "K: Claude transcript reports its format" "$out" "TRANSCRIPT_FORMAT=claude-code"
check "K: summary reports the format" "$(run --summary)" "TRANSCRIPT_FORMAT=claude-code"

# --- pi fixture: the same logical session as the Claude fixture above ---------
# Shapes verified against real pi 0.84.1 session files (read-only) and
# dist/core/session-manager.js: line-1 {"type":"session",...,"parentSession"?},
# then {"type":"message","message":{role,...}} entries; assistant content items
# {"type":"toolCall","id","name","arguments"}; results
# {"role":"toolResult","toolCallId","toolName","isError"}. Content is synthetic.
PI_ID="01a0aaaa-0000-7000-8000-000000000001"
PI_DIR="$SANDBOX/pi-sessions/--repo--"
mkdir -p "$PI_DIR"
pi_header_line() {  # $1 = id, $2 = optional parentSession path
  if [ -n "${2:-}" ]; then
    jq -cn --arg id "$1" --arg p "$2" '{type:"session",version:3,id:$id,timestamp:"2026-01-02T00:00:00.000Z",cwd:"/repo",parentSession:$p}'
  else
    jq -cn --arg id "$1" '{type:"session",version:3,id:$id,timestamp:"2026-01-02T00:00:00.000Z",cwd:"/repo"}'
  fi
}
pi_call() {  # $1 = call id, $2 = tool name, $3 = arguments JSON
  jq -cn --arg id "$1" --arg n "$2" --argjson a "$3" \
    '{type:"message",id:("m-"+$id),parentId:null,timestamp:"2026-01-02T00:00:01.000Z",message:{role:"assistant",content:[{type:"toolCall",id:$id,name:$n,arguments:$a}]}}'
}
pi_result() {  # $1 = call id, $2 = tool name, $3 = isError (true|false)
  jq -cn --arg id "$1" --arg n "$2" --argjson e "$3" \
    '{type:"message",id:("r-"+$id),parentId:("m-"+$id),timestamp:"2026-01-02T00:00:02.000Z",message:{role:"toolResult",toolCallId:$id,toolName:$n,content:[{type:"text",text:"ok"}],isError:$e}}'
}
pi_bash() { pi_call "$1" bash "$(jq -cn --arg c "$2" '{command:$c}')"; pi_result "$1" bash false; }
pi_edit() { pi_call "$1" edit "$(jq -cn --arg p "$2" '{path:$p,edits:[{oldText:"a",newText:"b"}]}')"; pi_result "$1" edit "$3"; }
{
  pi_header_line "$PI_ID"
  pi_bash c1 'git status'
  pi_bash c2 'terraform apply -auto-approve'
  pi_bash c3 'kubectl apply -f deploy/'
  pi_bash c3b 'docker compose up -d'
  pi_bash c4 'helm upgrade myrel ./chart'
  pi_bash c5 'git commit -m "ship it"'
  pi_bash c6 'just deploy'
  pi_edit e1 /repo/config.yaml false
  pi_edit e2 /repo/config.yaml false
  pi_edit e3 /repo/config.yaml false
  pi_edit e4 /repo/config.yaml true   # pi records failed edits too — must not count
  pi_call w1 write "$(jq -cn '{path:"/repo/main.tf",content:"x"}')"; pi_result w1 write false
} > "$PI_DIR/2026-01-02T00-00-00-000Z_${PI_ID}.jsonl"
# A SEPARATE older top-level pi session in the same directory.
{ pi_header_line "01a0aaaa-0000-7000-8000-000000000002"; pi_bash c1 'terraform apply -auto-approve'; } \
  > "$PI_DIR/2026-01-01T00-00-00-000Z_01a0aaaa-0000-7000-8000-000000000002.jsonl"
# A subagent/fork sibling (parentSession set) — must stay out of the window.
{ pi_header_line "01a0aaaa-0000-7000-8000-000000000003" "$PI_DIR/2026-01-02T00-00-00-000Z_${PI_ID}.jsonl"
  pi_bash c1 'kubectl apply -f deploy/'; } \
  > "$PI_DIR/2026-01-02T00-00-01-000Z_01a0aaaa-0000-7000-8000-000000000003.jsonl"
PI_FILE="$PI_DIR/2026-01-02T00-00-00-000Z_${PI_ID}.jsonl"
NO_CLAUDE="$SANDBOX/no-claude-projects"
mkdir -p "$NO_CLAUDE"

run_pi() {
  DISTILL_SURVEY_PROJECTS_DIR="$NO_CLAUDE" DISTILL_SURVEY_JUST_BIN="$STUB/just" PI_SESSION_FILE="$PI_FILE" \
    bash "$COLLECTOR" --project-dir "$PROJ" "$@"
}

# --- TEST L: pi transcript — groups B, C, F, G parity -------------------------
out=$(run_pi)
check "L: pi transcript available" "$out" "TRANSCRIPT_AVAILABLE=true"
check "L: pi format reported" "$out" "TRANSCRIPT_FORMAT=pi"
check "L: session id taken from the pi header" "$out" "SESSION_ID=${PI_ID}"
check "L: parentSession sibling excluded from the window" "$out" "SESSIONS_SCANNED=2"
cand=$(printf '%s' "$out" | sed -n '/=== RECIPE_CANDIDATES ===/,/=== END RECIPE_CANDIDATES ===/p')
check "L/B: candidate count matches Claude fixture" "$cand" "COUNT=2"
check "L/B: cross-session recurring command surfaces" "$cand" "CANDIDATE_1=terraform apply -auto-approve"
check "L/B: recurrence count is 2" "$cand" "CANDIDATE_1_SESSIONS=2"
check "L/B: commit-bracketed command surfaces" "$cand" "CANDIDATE_2=docker compose up -d"
check_absent "L/B: bracketed shape with a never-repeated <path> excluded (#2683)" "$cand" "kubectl apply -f <path>"
check "L/B: bracketed-only command not counted in the child session" "$cand" "CANDIDATE_2_SESSIONS=1"
check "L/B: bracketed flag set" "$cand" "CANDIDATE_2_BRACKETED=yes"
check "L/B: novel tokens emitted" "$cand" "NOVEL_TOKENS=terraform,apply"
check "L/B: concrete _FIRST example preserved" "$cand" "_FIRST=terraform apply -auto-approve"
check_absent "L/B: churn (git status) excluded" "$cand" "git status"
check_absent "L/B: just-recipe-name command excluded" "$cand" "just deploy"
check_absent "L/B: just-recipe-body command excluded" "$cand" "helm upgrade myrel"
hot=$(printf '%s' "$out" | sed -n '/=== HOT_FILES ===/,/=== END HOT_FILES ===/p')
check "L/C: hot file surfaced from arguments.path" "$hot" "HOT_1_FILE=/repo/config.yaml"
check "L/C: failed edit excluded, total is 3" "$hot" "HOT_1_TOTAL=3"
check "L/C: edit op breakdown" "$hot" "HOT_1_EDITS=3"
check_absent "L/C: below-threshold file not surfaced" "$hot" "main.tf"
rh=$(printf '%s' "$out" | sed -n '/=== RULE_HINTS_FROM_TOOLING ===/,/=== END RULE_HINTS_FROM_TOOLING ===/p')
check "L/F: no denial signal from pi" "$rh" "RULES_SIGNAL=none_mechanical"
check "L/F: pi marks rule hints as unrecorded" "$rh" "RULE_HINTS_RECORDED=false"
check_absent "L/F: no per-kind denial lines" "$rh" "DENIAL_user"
sm=$(run_pi --summary)
check "L/G: recipe candidate count" "$sm" "RECIPE_CANDIDATE_COUNT=2"
check "L/G: hot file count" "$sm" "HOT_FILE_COUNT=1"
check "L/G: available flag" "$sm" "TRANSCRIPT_AVAILABLE=true"
check "L/G: format in summary" "$sm" "TRANSCRIPT_FORMAT=pi"

# --- TEST M: pi guards ---------------------------------------------------------
# M1: a pi-shaped file under the Claude projects dir is not read as Claude.
PI_IN_CLAUDE="$SANDBOX/pi-in-claude/-slug"
mkdir -p "$PI_IN_CLAUDE"
cp "$PI_FILE" "$PI_IN_CLAUDE/$SID.jsonl"
out=$(DISTILL_SURVEY_PROJECTS_DIR="$SANDBOX/pi-in-claude" bash "$COLLECTOR" --session-id "$SID" --project-dir "$PROJ")
check "M1: pi file under Claude projects dir → unavailable" "$out" "TRANSCRIPT_AVAILABLE=false"
check_absent "M1: never reported as a Claude transcript" "$out" "TRANSCRIPT_FORMAT=claude-code"
# M1 guard integrity: the same Claude lookup with PI_SESSION_FILE set falls back to pi.
out=$(DISTILL_SURVEY_PROJECTS_DIR="$SANDBOX/pi-in-claude" PI_SESSION_FILE="$PI_FILE" \
  bash "$COLLECTOR" --session-id "$SID" --project-dir "$PROJ")
check "M1: rejected Claude match still falls back to PI_SESSION_FILE" "$out" "TRANSCRIPT_FORMAT=pi"
# M2: PI_SESSION_FILE pointing at a non-pi (Claude-shaped) file SKIPs.
out=$(DISTILL_SURVEY_PROJECTS_DIR="$NO_CLAUDE" PI_SESSION_FILE="$SLUG/$SID.jsonl" \
  bash "$COLLECTOR" --project-dir "$PROJ")
check "M2: non-pi PI_SESSION_FILE → unavailable" "$out" "TRANSCRIPT_AVAILABLE=false"
check "M2: STATUS SKIP" "$out" "STATUS=SKIP"
# M3: PI_SESSION_FILE naming a missing file SKIPs and exits 0.
out=$(DISTILL_SURVEY_PROJECTS_DIR="$NO_CLAUDE" PI_SESSION_FILE="$SANDBOX/nope.jsonl" \
  bash "$COLLECTOR" --project-dir "$PROJ")
rc=$?
check "M3: missing PI_SESSION_FILE exits 0" "$rc" "0"
check "M3: missing PI_SESSION_FILE → unavailable" "$out" "TRANSCRIPT_AVAILABLE=false"
# M4: the Claude transcript wins when both are present.
out=$(PI_SESSION_FILE="$PI_FILE" run)
check "M4: Claude lookup stays authoritative over PI_SESSION_FILE" "$out" "TRANSCRIPT_FORMAT=claude-code"
check "M4: Claude denial signal still present" "$out" "DENIAL_user-rejected=2"

# --- TEST N: argument stability + compound-line exclusion (#2683) -------------
# A shape whose whole reusable payload sits in placeholders that never repeat is
# a one-off wearing a recurrence count — it must not be a candidate. Every
# negative below is PAIRED with a positive so the filter cannot silently
# over-filter into "drop anything with a placeholder".
N_PROJECTS="$SANDBOX/n-projects"
N_SLUG="$N_PROJECTS/-n-slug"
N_PROJ="$SANDBOX/n-proj"
mkdir -p "$N_SLUG" "$N_PROJ"
cp "$PROJ/justfile" "$N_PROJ/justfile"
N_SID="33333333-3333-3333-3333-333333333333"
{
  bash_line "gh api repos/a/b/rulesets/1 --jq '.rules'"   # <path>/<str> never repeat
  bash_line "sed -n '1,50p' docs/stable.md"               # <path> DOES repeat below
  bash_line "git show abc123:docs/x.md | sed -n '1,20p'"  # pipeline, args never repeat
  bash_line 'until [ "pending" = "" ]; do sleep 20; done; echo done; gh pr checks 42 --watch'
  bash_line 'npm run build:prod'                          # fully literal, bracketed
  bash_line 'gh pr create --title="docs: first one"'      # placeholder EMBEDDED in a flag
  bash_line 'ruff check --output-format=concise'          # same --flag= idiom, but literal
  bash_line "rsync -a 'a,b' src/alpha/ dst/beta/ node_modules/"   # 4 stable args, one with a comma
  bash_line 'git commit -m "wip"'                         # commit delimiter
} > "$N_SLUG/$N_SID.jsonl"
{
  bash_line "gh api repos/c/d/pulls/2 --jq '.title'"
  bash_line "sed -n '5,9p' docs/stable.md"                # same path, different range
  bash_line "git show def456:docs/y.md | sed -n '1,30p'"
  bash_line 'gh pr create --title="docs: second one"'
  bash_line "rsync -a 'a,b' src/alpha/ dst/beta/ node_modules/"
} > "$N_SLUG/44444444-4444-4444-4444-444444444444.jsonl"
{
  bash_line "gh api repos/e/f/issues/9 --jq '.body'"
  bash_line 'gh pr create --title="docs: third one"'
} > "$N_SLUG/55555555-5555-5555-5555-555555555555.jsonl"

run_n() {
  DISTILL_SURVEY_PROJECTS_DIR="$N_PROJECTS" DISTILL_SURVEY_JUST_BIN="$STUB/just" \
    bash "$COLLECTOR" --session-id "$N_SID" --project-dir "$N_PROJ" "$@"
}
nout=$(run_n)
ncand=$(printf '%s' "$nout" | sed -n '/=== RECIPE_CANDIDATES ===/,/=== END RECIPE_CANDIDATES ===/p')
check "N: all three sessions are in the window" "$nout" "SESSIONS_SCANNED=3"
# Negatives — the exact shapes the issue named.
check_absent "N: placeholder-only shape over unrelated sessions dropped" "$ncand" "gh api <path> --jq <str>"
check_absent "N: pipeline whose args never repeat dropped" "$ncand" "git show <path> | sed -n <str>"
check_absent "N: compound wait-loop dropped" "$ncand" "until ["
check_absent "N: nothing of the compound line survives" "$ncand" "gh pr checks"
# A placeholder EMBEDDED in a flag (`--title="..."`) is still a placeholder: three
# unrelated PR titles over three sessions must not collapse into one candidate,
# and must never be mislabelled `_STABLE_ARGS=literal`.
check_absent "N: embedded --flag=<str> over unrelated sessions dropped" "$ncand" "--title=<str>"
check_absent "N: embedded-placeholder shape never reaches a candidate" "$ncand" "gh pr create"
# Positives — the counter-assertions that pin the filter against over-reach.
check "N: placeholder shape WITH a repeated concrete arg survives" "$ncand" "sed -n <str> <path>"
check "N: the repeated concrete arg is reported" "$ncand" "_STABLE_ARGS=docs/stable.md"
check "N: fully literal bracketed command survives" "$ncand" "npm run build:prod"
check "N: literal shape labelled as stable-by-construction" "$ncand" "_STABLE_ARGS=literal"
check "N: a LITERAL --flag=value shape is not collateral damage" "$ncand" "ruff check --output-format=concise"
# _STABLE_ARGS is sorted (deterministic KEY=VALUE output) and capped at three
# ENTRIES — a concrete value containing a comma must not truncate the list.
check "N: stable args are sorted and capped by entry, not by comma count" "$ncand" \
  "_STABLE_ARGS='a,b',dst/beta/,node_modules/"
check "N: only the four stable shapes remain" "$ncand" "COUNT=4"
check "N: summary count agrees with the digest" "$(run_n --summary)" "RECIPE_CANDIDATE_COUNT=4"

# --- OpenCode fixture (#2725): the same logical session as the Claude fixture --
# OpenCode keeps sessions in its own database; `opencode export <id>` prints
# {"info": Session, "messages": [{"info": Message, "parts": [Part]}]} and
# `opencode session list --format json [-n N]` lists the project's ROOT
# sessions as [{id,title,updated,created,projectId,directory}]. Shapes taken
# from packages/opencode/src/cli/cmd/{export,session}.ts at v1.18.3 and v1.19.5
# and the ToolPart / ToolState types of @opencode-ai/sdk 1.19.5; no real
# session was available, so the content is synthetic. Tool parts carry
# {type:"tool", tool, callID, state:{status, input}}; edit/write take filePath.
OC_FIX="$SANDBOX/oc-fixtures"
mkdir -p "$OC_FIX"
OC_ID="ses_0a1b2c3d4ffeABCDEFGHIJKLMN"
OC_OLD="ses_0a1b2c3d3ffeOLDERSESSIONAA"
OC_CHILD="ses_0a1b2c3d5ffeCHILDSESSIONAA"
oc_tool() {  # $1 = call id, $2 = tool, $3 = status, $4 = input JSON
  jq -cn --arg id "$1" --arg t "$2" --arg s "$3" --argjson i "$4" \
    '{id:("prt_"+$id),sessionID:"x",messageID:"m",type:"tool",callID:$id,tool:$t,
      state:(if $s == "error"
             then {status:$s,input:$i,error:"failed",time:{start:1,end:2}}
             else {status:$s,input:$i,output:"ok",title:"",metadata:{},time:{start:1,end:2}} end)}'
}
oc_bash() { oc_tool "$1" bash completed "$(jq -cn --arg c "$2" '{command:$c,description:"run"}')"; }
oc_edit() { oc_tool "$1" edit "$3" "$(jq -cn --arg p "$2" '{filePath:$p,oldString:"a",newString:"b"}')"; }
oc_session() {  # $1 = id, $2 = parentID or "", then part JSON lines on stdin
  jq -s --arg id "$1" --arg parent "$2" '{
    info: ({id:$id,projectID:"prj_1",directory:"/repo",title:"t",version:"1.19.5",
            time:{created:1,updated:2}} + (if $parent == "" then {} else {parentID:$parent} end)),
    messages: [
      {info:{id:"msg_u",sessionID:$id,role:"user",time:{created:1},agent:"build",
             model:{providerID:"p",modelID:"m"}},
       parts:[{id:"prt_u",sessionID:$id,messageID:"msg_u",type:"text",text:"go"}]},
      {info:{id:"msg_a",sessionID:$id,role:"assistant",time:{created:2},parentID:"msg_u"},
       parts: .}
    ]}'
}
{
  oc_bash c1 'git status'
  oc_bash c2 'terraform apply -auto-approve'
  oc_bash c3 'kubectl apply -f deploy/'
  oc_bash c3b 'docker compose up -d'
  oc_bash c4 'helm upgrade myrel ./chart'
  oc_bash c5 'git commit -m "ship it"'
  oc_bash c6 'just deploy'
  oc_edit e1 /repo/config.yaml completed
  oc_edit e2 /repo/config.yaml completed
  oc_edit e3 /repo/config.yaml completed
  oc_edit e4 /repo/config.yaml error      # a failed edit — must not count
  oc_tool w1 write completed "$(jq -cn '{filePath:"/repo/main.tf",content:"x"}')"
} | oc_session "$OC_ID" "" > "$OC_FIX/$OC_ID.json"
oc_bash c1 'terraform apply -auto-approve' | oc_session "$OC_OLD" "" > "$OC_FIX/$OC_OLD.json"
# A subagent session: the CLI lists roots only, but a listing that still
# carries one must not widen the window.
oc_bash c1 'kubectl apply -f deploy/' | oc_session "$OC_CHILD" "$OC_ID" > "$OC_FIX/$OC_CHILD.json"
jq -n --arg a "$OC_ID" --arg b "$OC_OLD" --arg c "$OC_CHILD" \
  '[{id:$a,title:"t",updated:3000,created:1,projectId:"prj_1",directory:"/repo"},
    {id:$c,title:"t",updated:2500,created:1,projectId:"prj_1",directory:"/repo"},
    {id:$b,title:"t",updated:1000,created:1,projectId:"prj_1",directory:"/repo"}]' \
  > "$OC_FIX/list.json"

# opencode stub (test seam). Unknown argv FAILS loudly, like the just stub.
# OC_ARGV_LOG records "<cwd>|<argv>" per call; OC_LIST_FAIL makes the listing fail.
cat > "$STUB/opencode" <<'OCSTUB'
#!/usr/bin/env bash
if [ -n "${OC_ARGV_LOG:-}" ]; then printf '%s|%s\n' "$PWD" "$*" >> "$OC_ARGV_LOG"; fi
# OC_VERSION picks the major: version 2 renamed `export` to `session export`.
oc_version="${OC_VERSION:-1.19.5}"
if [ "$1 ${2:-}" = "session export" ] && [ "${oc_version%%.*}" -ge 2 ]; then
  shift
elif [ "$1" = export ] && [ "${oc_version%%.*}" -ge 2 ]; then
  echo "opencode stub: unexpected argv: $*" >&2; exit 1
fi
case "$1" in
  --version) [ "${oc_version%%.*}" -ge 2 ] && printf 'opencode v'; echo "$oc_version" ;;
  export)
    echo "Exporting session: $2" >&2
    f="$OC_FIXTURES/$2.json"
    [ -f "$f" ] || { echo "Session not found: $2" >&2; exit 1; }
    cat "$f" ;;
  session)
    [ "$2" = list ] || { echo "opencode stub: unexpected argv: $*" >&2; exit 1; }
    [ -z "${OC_LIST_FAIL:-}" ] || exit 1
    cat "$OC_FIXTURES/list.json" ;;
  *) echo "opencode stub: unexpected argv: $*" >&2; exit 1 ;;
esac
OCSTUB
chmod +x "$STUB/opencode"

run_oc() {
  DISTILL_SURVEY_PROJECTS_DIR="$NO_CLAUDE" DISTILL_SURVEY_JUST_BIN="$STUB/just" \
    DISTILL_SURVEY_OPENCODE_BIN="$STUB/opencode" OC_FIXTURES="$OC_FIX" OPENCODE_SESSION_ID="${OC_SID:-$OC_ID}" \
    bash "$COLLECTOR" --project-dir "$PROJ" "$@"
}

# --- TEST O: OpenCode transcript — groups B, C, F, G parity (#2725) -----------
export OC_ARGV_LOG="$SANDBOX/oc-argv.log"
: > "$OC_ARGV_LOG"
out=$(run_oc)
check "O: opencode transcript available" "$out" "TRANSCRIPT_AVAILABLE=true"
check "O: opencode format reported" "$out" "TRANSCRIPT_FORMAT=opencode"
check "O: session id falls back to the OpenCode id" "$out" "SESSION_ID=${OC_ID}"
check "O: subagent session excluded from the window" "$out" "SESSIONS_SCANNED=2"
cand=$(printf '%s' "$out" | sed -n '/=== RECIPE_CANDIDATES ===/,/=== END RECIPE_CANDIDATES ===/p')
check "O/B: candidate count matches Claude fixture" "$cand" "COUNT=2"
check "O/B: cross-session recurring command surfaces" "$cand" "CANDIDATE_1=terraform apply -auto-approve"
check "O/B: recurrence count is 2" "$cand" "CANDIDATE_1_SESSIONS=2"
check "O/B: commit-bracketed command surfaces" "$cand" "CANDIDATE_2=docker compose up -d"
check "O/B: bracketed-only command not counted in the child session" "$cand" "CANDIDATE_2_SESSIONS=1"
check_absent "O/B: churn (git status) excluded" "$cand" "git status"
check_absent "O/B: just-recipe-body command excluded" "$cand" "helm upgrade myrel"
hot=$(printf '%s' "$out" | sed -n '/=== HOT_FILES ===/,/=== END HOT_FILES ===/p')
check "O/C: hot file surfaced from state.input.filePath" "$hot" "HOT_1_FILE=/repo/config.yaml"
check "O/C: failed edit excluded, total is 3" "$hot" "HOT_1_TOTAL=3"
check_absent "O/C: below-threshold file not surfaced" "$hot" "main.tf"
rh=$(printf '%s' "$out" | sed -n '/=== RULE_HINTS_FROM_TOOLING ===/,/=== END RULE_HINTS_FROM_TOOLING ===/p')
check "O/F: no denial signal from OpenCode" "$rh" "RULES_SIGNAL=none_mechanical"
check "O/F: OpenCode marks rule hints as unrecorded" "$rh" "RULE_HINTS_RECORDED=false"
oc_log=$(cat "$OC_ARGV_LOG")
check "O: listing asks for JSON, bounded by the session window" "$oc_log" "$PROJ|session list --format json -n 10"
check "O: the export runs in the project dir" "$oc_log" "$PROJ|export $OC_ID"
sm=$(run_oc --summary)
check "O/G: recipe candidate count" "$sm" "RECIPE_CANDIDATE_COUNT=2"
check "O/G: hot file count" "$sm" "HOT_FILE_COUNT=1"
check "O/G: format in summary" "$sm" "TRANSCRIPT_FORMAT=opencode"
# A --session-id (the derived CLAUDE_SESSION_ID) is reported as given.
check "O: --session-id is kept" "$(run_oc --session-id "$SID" --summary)" "SESSION_ID=${SID}"

# --- TEST P: OpenCode guards ----------------------------------------------------
# P1: no opencode binary → SKIP, exit 0.
out=$(DISTILL_SURVEY_PROJECTS_DIR="$NO_CLAUDE" DISTILL_SURVEY_OPENCODE_BIN="$SANDBOX/no-such-opencode" \
  OPENCODE_SESSION_ID="$OC_ID" bash "$COLLECTOR" --project-dir "$PROJ")
rc=$?
check "P1: missing opencode binary exits 0" "$rc" "0"
check "P1: missing opencode binary → unavailable" "$out" "TRANSCRIPT_AVAILABLE=false"
# P2: an id the export does not know → SKIP.
out=$(OC_SID="ses_unknown" run_oc 2>&1)
check "P2: unknown session → unavailable" "$out" "TRANSCRIPT_AVAILABLE=false"
check_absent "P2: stub stderr does not leak into the digest" "$out" "Exporting session"
# P3: an export whose info.id is another session is not trusted.
cp "$OC_FIX/$OC_OLD.json" "$OC_FIX/ses_mismatch.json"
out=$(OC_SID="ses_mismatch" run_oc)
check "P3: export for a different id → unavailable" "$out" "TRANSCRIPT_AVAILABLE=false"
# P4: a failed listing keeps the current session as the whole window.
out=$(OC_LIST_FAIL=1 run_oc)
check "P4: failed listing still reads the current session" "$out" "TRANSCRIPT_FORMAT=opencode"
check "P4: window is the current session alone" "$out" "SESSIONS_SCANNED=1"
# P5: without OPENCODE_SESSION_ID nothing is exported.
: > "$OC_ARGV_LOG"
out=$(DISTILL_SURVEY_PROJECTS_DIR="$NO_CLAUDE" DISTILL_SURVEY_OPENCODE_BIN="$STUB/opencode" \
  OC_FIXTURES="$OC_FIX" bash "$COLLECTOR" --project-dir "$PROJ")
check "P5: no OPENCODE_SESSION_ID → unavailable" "$out" "TRANSCRIPT_AVAILABLE=false"
check_absent "P5: opencode never invoked" "$(cat "$OC_ARGV_LOG")" "|"
# P6: the Claude transcript stays authoritative over OPENCODE_SESSION_ID.
out=$(DISTILL_SURVEY_OPENCODE_BIN="$STUB/opencode" OC_FIXTURES="$OC_FIX" OPENCODE_SESSION_ID="$OC_ID" run)
check "P6: Claude lookup stays authoritative" "$out" "TRANSCRIPT_FORMAT=claude-code"
# P7: PI_SESSION_FILE wins over OPENCODE_SESSION_ID when both are set.
out=$(PI_SESSION_FILE="$PI_FILE" run_oc)
check "P7: pi fallback is tried before OpenCode" "$out" "TRANSCRIPT_FORMAT=pi"

# --- TEST P8: OpenCode 2 (#4173) -------------------------------------------------
# `opencode session export` prints flat messages tagged by .type, with the parts
# in .content and the tool under .name; the shell tool is `shell` and the file
# tools take .path, here relative to the session directory. Shape taken from a
# live 2.6.7 export.
OC2_FIX="$SANDBOX/oc2-fixtures"
mkdir -p "$OC2_FIX"
cp "$OC_FIX/list.json" "$OC2_FIX/"
for f in "$OC_FIX"/ses_0a*.json; do
  jq '{
    info: (.info | del(.directory) + {location: {directory: "/repo"}}),
    messages: [{id: "msg_u", type: "user", text: "go", files: []},
      {id: "msg_a", type: "assistant", agent: "build", content: (.messages[1].parts | map(
        {type, id: .callID, name: (if .tool == "bash" then "shell" else .tool end),
         state: {status: .state.status, content: [], input: (.state.input
           | if .filePath then del(.filePath) + {path: (.filePath | ltrimstr("/repo/"))} else . end)}}))},
      {id: "msg_i", type: "idle", outcome: "succeeded"}]}' "$f" > "$OC2_FIX/$(basename "$f")"
done
: > "$OC_ARGV_LOG"
out=$(OC_VERSION=2.6.7 OC_FIX="$OC2_FIX" run_oc)
check "P8: exported through 'session export'" "$(cat "$OC_ARGV_LOG")" "$PROJ|session export $OC_ID"
check "P8: subagent session excluded from the window" "$out" "SESSIONS_SCANNED=2"
check "P8: shell calls are candidates" "$out" "CANDIDATE_1=terraform apply -auto-approve"
check "P8: a relative path is resolved against the session directory" "$out" "HOT_1_FILE=/repo/config.yaml"
check "P8: failed edit excluded" "$out" "HOT_1_TOTAL=3"
unset OC_ARGV_LOG

# --- TEST Q: hand-rolled operations (HAND_ROLLED) ------------------------------
# The shapes RECIPE_CANDIDATES drops on purpose (scripts written to a scratch
# directory, wait loops) are the ones a session writes when no skill covers the
# operation. Each positive is paired with a negative.
Q_PROJECTS="$SANDBOX/q-projects"
mkdir -p "$Q_PROJECTS/-q-slug" "$Q_PROJECTS/-q-neg"
Q_SID="66666666-6666-6666-6666-666666666666"
Q_NEG_SID="77777777-7777-7777-7777-777777777777"
created() { jq -cn --arg p "$1" '{toolUseResult:{type:"create",filePath:$p}}'; }
Q_HEREDOC=$'cat > /tmp/x/land.sh <<\'EOF\'\nuntil gh run list; do sleep 5; done\necho HEREDOC_BODY_SENTINEL\nEOF'
Q_LOOP='until gh run list --json status | grep -q completed; do sleep 15; done'
{
  created /private/tmp/claude-1/s/scratchpad/probe.py
  created /private/tmp/claude-1/s/scratchpad/probe.py   # same file again: one script
  bash_line "$Q_HEREDOC"                                # its body's loop is not a second hit
  bash_line "$Q_LOOP"
} > "$Q_PROJECTS/-q-slug/$Q_SID.jsonl"
{
  created /repo/src/app.py                              # in the repo, not a scratch dir
  created /repo/mytmp/tool.sh                           # a directory only ending in "tmp"
  created /tmp/x/notes.md                               # not a script
  jq -cn '{toolUseResult:{type:"update",filePath:"/tmp/x/old.sh"}}'
  bash_line 'until test -f ready; do :; done'           # a loop that does not wait
  bash_line 'sleep 5'                                   # a wait without a loop
  # A script written into the repo: neither a scratch script nor, for the loop in
  # its body, a wait loop.
  bash_line 'cat > src/gen.sh <<EOF
until test -f ready; do sleep 5; done
EOF'
} > "$Q_PROJECTS/-q-neg/$Q_NEG_SID.jsonl"
run_q() {
  local sid="$1"; shift
  DISTILL_SURVEY_PROJECTS_DIR="$Q_PROJECTS" DISTILL_SURVEY_JUST_BIN="$STUB/just" \
    bash "$COLLECTOR" --session-id "$sid" --project-dir "$PROJ" "$@"
}
hand_rolled() { sed -n '/=== HAND_ROLLED ===/,/=== END HAND_ROLLED ===/p' <<<"$1"; }
sm=$(run_q "$Q_SID" --summary)
check "Q: summary counts two scripts and one wait loop" "$sm" "HAND_ROLLED_COUNT=3"
check "Q: the shapes stay out of the recipe candidates" "$sm" "RECIPE_CANDIDATE_COUNT=0"
out=$(run_q "$Q_SID")
hr=$(hand_rolled "$out")
check "Q: section count" "$hr" "COUNT=3"
check "Q: created script named by basename" "$hr" "SCRIPT_1=probe.py"
check "Q: heredoc script named by basename" "$hr" "SCRIPT_2=land.sh"
check "Q: wait loops counted" "$hr" "WAIT_LOOP_COUNT=1"
check_absent "Q: no directory is printed" "$hr" "/tmp"
check_absent "Q: no heredoc body in the section" "$hr" "HEREDOC_BODY_SENTINEL"
check "Q: none of the negatives count" "$(run_q "$Q_NEG_SID" --summary)" "HAND_ROLLED_COUNT=0"
# `for … sleep`, `cat <<EOF > file` and `tee file <<EOF` are the same shapes.
{
  bash_line 'for i in 1 2 3; do gh run view 1 && break; sleep 20; done'
  bash_line $'cat <<\'EOF\' > "/tmp/y/a.sh"\necho a\nEOF'
  bash_line $'tee /tmp/y/b.py <<EOF\nprint(1)\nEOF'
} > "$Q_PROJECTS/-q-slug/88888888-8888-8888-8888-888888888888.jsonl"
hr=$(hand_rolled "$(run_q 88888888-8888-8888-8888-888888888888)")
check "Q: for loop with sleep counted" "$hr" "WAIT_LOOP_COUNT=1"
check "Q: cat with the redirect last" "$hr" "SCRIPT_1=a.sh"
check "Q: tee with a heredoc" "$hr" "SCRIPT_2=b.py"
# Each scratch directory name counts on its own, and so does each script type.
{
  created /var/folders/x/T/tmp.a/a.mjs
  created /x/scratchpad/b.jq
  created /x/tmp/c.zsh
  bash_line 'while ! curl -sf localhost; do sleep 2; done'
} > "$Q_PROJECTS/-q-slug/aaaaaaaa-0000-0000-0000-000000000001.jsonl"
hr=$(hand_rolled "$(run_q aaaaaaaa-0000-0000-0000-000000000001)")
check "Q: T directory" "$hr" "SCRIPT_1=a.mjs"
check "Q: scratchpad directory" "$hr" "SCRIPT_2=b.jq"
check "Q: tmp directory" "$hr" "SCRIPT_3=c.zsh"
check "Q: while loop with sleep counted" "$hr" "WAIT_LOOP_COUNT=1"
# The listing is capped, and says so.
for i in $(seq 1 25); do created "/tmp/many/s$i.sh"; done > "$Q_PROJECTS/-q-slug/99999999-9999-9999-9999-999999999999.jsonl"
hr=$(hand_rolled "$(run_q 99999999-9999-9999-9999-999999999999)")
check "Q: the count is not capped" "$hr" "COUNT=25"
check "Q: the listing is capped with a TRUNCATED line" "$hr" "TRUNCATED=25 scripts, showing 20"
check_absent "Q: nothing listed past the cap" "$hr" "SCRIPT_21="
# SKIP path.
skip_out=$(DISTILL_SURVEY_PROJECTS_DIR="$EMPTY" bash "$COLLECTOR" --session-id "$SID" --project-dir "$PROJ" --summary)
check "Q: SKIP summary carries a zero" "$skip_out" "HAND_ROLLED_COUNT=0"
skip_out=$(DISTILL_SURVEY_PROJECTS_DIR="$EMPTY" bash "$COLLECTOR" --session-id "$SID" --project-dir "$PROJ")
check "Q: SKIP digest carries the section" "$(hand_rolled "$skip_out")" "COUNT=0"
# pi and OpenCode reach the same extraction through their translations.
Q_PI="$SANDBOX/pi-q/2026-01-02T00-00-00-000Z_q.jsonl"
mkdir -p "${Q_PI%/*}"
{
  pi_header_line "01a0aaaa-0000-7000-8000-00000000000q"
  pi_call w1 write "$(jq -cn '{path:"/tmp/x/probe.py",content:"x"}')"; pi_result w1 write false
  pi_bash c1 "$Q_HEREDOC"
  pi_bash c2 "$Q_LOOP"
} > "$Q_PI"
sm=$(DISTILL_SURVEY_PROJECTS_DIR="$NO_CLAUDE" DISTILL_SURVEY_JUST_BIN="$STUB/just" PI_SESSION_FILE="$Q_PI" \
  bash "$COLLECTOR" --project-dir "$PROJ" --summary)
check "Q: pi parity" "$sm" "HAND_ROLLED_COUNT=3"
{
  oc_tool w1 write completed "$(jq -cn '{filePath:"/tmp/x/probe.py",content:"x"}')"
  oc_bash c1 "$Q_HEREDOC"
  oc_bash c2 "$Q_LOOP"
} | oc_session ses_handrolled "" > "$OC_FIX/ses_handrolled.json"
check "Q: OpenCode parity" "$(OC_SID=ses_handrolled run_oc --summary)" "HAND_ROLLED_COUNT=3"

# --- TEST R: heredoc bodies, line length and worktree name (#4160) -----------
Q_PROJ="$SANDBOX/heredoc"
mkdir -p "$Q_PROJ/-slug"
long_flags=$(printf -- '--flag%d ' {1..80})
{
  bash_line $'cat > notes.md <<\'EOF\' && make notes\nbody_one words\nEOF\necho after_one'
  bash_line $'python3 - <<PY\nbody_two()\nPY'
  bash_line $'sh <<-"END"\n\tbody_three\n\tEND\necho after_three'
  bash_line $'paste <<A <<B\nbody_four\nA\nbody_five\nB\necho after_five'
  bash_line $'grep x <<<word\necho after_herestring'
  bash_line $'echo $((1 <<shift))\necho after_shift'
  bash_line "tool $long_flags"
  bash_line "other $long_flags"
  bash_line "third $long_flags"
  bash_line "fourth $long_flags"
  bash_line "fifth $long_flags"
  bash_line "sixth $long_flags"
  bash_line $'git commit -F - <<\'EOF\'\nfix: body_six\nEOF'
} > "$Q_PROJ/-slug/$SID.jsonl"
main="$SANDBOX/main-checkout"
git_q() { env -u GIT_DIR -u GIT_WORK_TREE -u GIT_INDEX_FILE git -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false -c core.hooksPath=/dev/null "$@"; }
git_q init -q "$main"
git_q -C "$main" commit -q --allow-empty -m init
git_q -C "$main" worktree add -q "$main/.claude/worktrees/side-task" -b side-task 2>/dev/null
out=$(env -u GIT_DIR -u GIT_WORK_TREE DISTILL_SURVEY_PROJECTS_DIR="$Q_PROJ" DISTILL_SURVEY_JUST_BIN="$STUB/just" \
  bash "$COLLECTOR" --session-id "$SID" --project-dir "$main/.claude/worktrees/side-task")
check_absent "R1: no heredoc body reaches the digest" "$out" "body_"
for kept in "make notes" after_one after_three after_five after_herestring after_shift; do
  check "R2: the commands around a heredoc stay ($kept)" "$out" "$kept"
done
check "R3: a heredoc commit still ends its interval" "$out" "INTERVAL_1_ENDED_BY=commit"
check "R4: a worktree is named after its main checkout" "$out" "PROJECT=main-checkout"
longest=$(awk '{ if (length($0) > m) m = length($0) } END { print m + 0 }' <<<"$out")
if [ "$longest" -le 1300 ]; then pass=$((pass + 1)); else
  fail=$((fail + 1)); echo "FAIL: R5: longest line is $longest characters"; fi
check "R6: a cut command says how long it was" "$out" "chars)"
check "R7: a cut interval says so" "$out" "(+more)"
# Two sessions repeat a heredoc opener and a command with one long argument.
R_PROJ="$SANDBOX/openers"
mkdir -p "$R_PROJ/-slug"
long_path="/srv/$(printf 'dir%d/' {1..150})x"
for n in 1 2; do
  {
    bash_line $'python3 - <<PY\nwork()\nPY'
    bash_line "publish --to $long_path"
  } > "$R_PROJ/-slug/$n-$SID.jsonl"
done
cand=$(env -u GIT_DIR -u GIT_WORK_TREE DISTILL_SURVEY_PROJECTS_DIR="$R_PROJ" DISTILL_SURVEY_JUST_BIN="$STUB/just" \
  bash "$COLLECTOR" --session-id "1-$SID" --project-dir "$main" | sed -n '/=== RECIPE_CANDIDATES/,/=== END RECIPE/p')
check "R8: a command with a repeated argument is a candidate" "$cand" "publish --to"
check_absent "R8: a heredoc opener is not" "$cand" "<<PY"
check "R9: a long repeated argument is cut" "$(grep _STABLE_ARGS <<<"$cand")" "chars)"

echo "---"
echo "PASS=$pass FAIL=$fail"
[ "$fail" -eq 0 ]
