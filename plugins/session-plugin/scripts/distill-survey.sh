#!/usr/bin/env bash
# Distill Survey — read-only collector for session-distill (the distill-side
# analogue of session-survey.sh). Mines the local session-transcript JSONL for
# RECIPE CANDIDATES, HOT FILES, and COMMAND / COMMIT groupings so the LLM judges
# instead of re-reading the whole conversation and re-running `just --dump` from
# memory.
#
# READ-ONLY by contract: extraction only. All writes and all *judgment*
# (naming a sequence, deciding a rule) stay in the invoking skill — the script
# emits a digest + groupings; it never infers a process or a rule.
#
# Emits structured KEY=VALUE sections (see .claude/rules/structured-script-output.md)
# and is exit-0 on empty (.claude/rules/parallel-safe-queries.md).
#
# Usage:
#   bash distill-survey.sh --session-id <id> [--project-dir <path>]
#       [--home-dir <path>] [--window-sessions N] [--window-days N]
#       [--min-sessions N] [--summary]
#
# Signals (why these, not raw within-session frequency):
#   - cross-session recurrence: a novel command recurring across SEPARATE
#     sessions is a durable workflow, not TDD/debug thrash
#   - commit-bracketing: commands in the interval terminated by `git commit`
#     are a completed unit of work
#   - novelty vs `just --dump`: don't propose a recipe that already exists
#   - argument stability (#2683): a shape whose reusable payload lives only
#     in placeholders counts only when at least one placeholder resolves to
#     the SAME concrete value in >=2 separate window sessions; a shape with
#     no placeholders at all is stable by construction
#   - compound/control-flow lines (`;`, `&&`, `||`, loop keywords) are
#     workflows, not recipes — they belong to --process if anywhere
#   - hand-rolled operations: a script created under a scratch directory, or a
#     loop that waits with `sleep`, marks an operation no skill or recipe did.
#     Names and counts only; whether it is a coverage gap is the skill's call
#
# Graceful degradation (mirrors health-plugin's check-usage.sh): projects dir
# missing / this session's transcript not found / fewer than --min-sessions
# transcripts → TRANSCRIPT_AVAILABLE=false + STATUS=SKIP + zeroed sections, so
# session-distill falls back to its LLM-re-read behaviour.
set -u

project_dir=""
home_dir=""
session_id=""
window_sessions=10
window_days=""
min_sessions=1
summary_mode=false

while [ $# -gt 0 ]; do
  case "$1" in
    --project-dir) project_dir="$2"; shift 2 ;;
    --home-dir) home_dir="$2"; shift 2 ;;
    --session-id) session_id="$2"; shift 2 ;;
    --window-sessions) window_sessions="$2"; shift 2 ;;
    --window-days) window_days="$2"; shift 2 ;;
    --min-sessions) min_sessions="$2"; shift 2 ;;
    --summary) summary_mode=true; shift ;;
    --verbose) shift ;;
    *) shift ;;
  esac
done

: "${project_dir:=$(pwd)}"
: "${home_dir:=$HOME}"

# Test seams — override the transcripts dir and the `just` binary so tests can
# stub them (mirrors session-survey.sh's SESSION_SURVEY_*_BIN convention).
projects_dir="${DISTILL_SURVEY_PROJECTS_DIR:-${home_dir}/.claude/projects}"
just_bin="${DISTILL_SURVEY_JUST_BIN:-just}"

# Output caps (never silent — a TRUNCATED= line is emitted when a cap bites).
MAX_CANDIDATES=40
MAX_DIGEST=50
MAX_INTERVALS=25
MAX_INTERVAL_CMDS=20
MAX_HOTFILES=30
MAX_SCRIPTS=20
MAX_CMD_CHARS=200
MAX_INTERVAL_CHARS=1000

have() { command -v "$1" >/dev/null 2>&1; }

file_mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0; }

# pi transcript support (second format). pi writes
# ~/.pi/agent/sessions/--<cwd-slug>--/<ts>_<id>.jsonl whose line 1 is a
# {"type":"session",…} header. The pi harness exports PI_SESSION_FILE into bash
# calls; the Claude Code lookup below stays authoritative and pi is only a
# fallback when it finds nothing.
transcript_format="claude-code"
pi_header() {   # $1 = file; true when line 1 is a pi session header
  have jq || return 1
  head -n 1 -- "$1" 2>/dev/null | jq -e 'type == "object" and .type == "session"' >/dev/null 2>&1
}
pi_is_child() { # $1 = file; true when the header names a parentSession (subagent / fork / /new)
  head -n 1 -- "$1" 2>/dev/null | jq -e '.parentSession != null' >/dev/null 2>&1
}

# ---------------------------------------------------------------------------
# Project name (mechanical): git repo-root basename, else project_dir basename.
# A linked worktree is named after its main checkout (#4160); the function is
# session-survey.sh's, so both surveys of a session name the same project.
# ---------------------------------------------------------------------------
main_checkout_of() {  # $1 = dir inside the repo, $2 = its --show-toplevel
  local git_dir common_dir
  git_dir=$(git -C "$1" rev-parse --git-dir 2>/dev/null) || { printf '%s' "$2"; return; }
  common_dir=$(git -C "$1" rev-parse --git-common-dir 2>/dev/null) || { printf '%s' "$2"; return; }
  git_dir=$(cd "$1" 2>/dev/null && cd "$git_dir" 2>/dev/null && pwd -P) || { printf '%s' "$2"; return; }
  common_dir=$(cd "$1" 2>/dev/null && cd "$common_dir" 2>/dev/null && pwd -P) || { printf '%s' "$2"; return; }
  if [ "$git_dir" != "$common_dir" ] && [ "$(basename "$common_dir")" = ".git" ]; then
    dirname "$common_dir"
  else
    printf '%s' "$2"
  fi
}

project=""
if have git && git -C "$project_dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  root=$(git -C "$project_dir" rev-parse --show-toplevel 2>/dev/null || echo "")
  [ -n "$root" ] && project=$(basename "$(main_checkout_of "$project_dir" "$root")")
fi
[ -n "$project" ] || project=$(basename "$project_dir")

# ---------------------------------------------------------------------------
# Locate this session's transcript, then its project dir (all sessions of this
# project share one slug dir). Prune .claude/worktrees clones (#1492/#1548).
# ---------------------------------------------------------------------------
session_file=""
if [ -n "$session_id" ] && [ -d "$projects_dir" ] && have jq; then
  while IFS= read -r cand; do
    [ -n "$cand" ] || continue
    session_file="$cand"; break
  done < <(find "$projects_dir" -path '*/.claude/worktrees/*' -prune -o \
             -type f -name "${session_id}.jsonl" -print 2>/dev/null)
fi
# A pi-format file sitting under the Claude projects dir is not a Claude transcript.
if [ -n "$session_file" ] && pi_header "$session_file"; then session_file=""; fi

session_dir=""
[ -n "$session_file" ] && session_dir=$(dirname "$session_file")

# Window transcripts (same project dir), newest first by mtime.
declare -a WINDOW_FILES=()
sessions_scanned=0
if [ -n "$session_dir" ]; then
  declare -a all_tx=()
  while IFS= read -r f; do
    [ -n "$f" ] && all_tx+=("$f")
  done < <(find "$session_dir" -maxdepth 1 -type f -name '*.jsonl' -print 2>/dev/null)
  sessions_scanned=${#all_tx[@]}
  # decorate-sort-undecorate by mtime desc
  declare -a sorted=()
  while IFS= read -r f; do
    [ -n "$f" ] && sorted+=("$f")
  done < <(
    for f in "${all_tx[@]}"; do printf '%s\t%s\n' "$(file_mtime "$f")" "$f"; done | sort -rn | cut -f2-
  )
  if [ -n "$window_days" ]; then
    cutoff=$(( $(date +%s) - window_days * 86400 ))
    for f in "${sorted[@]}"; do
      [ "$(file_mtime "$f")" -ge "$cutoff" ] 2>/dev/null && WINDOW_FILES+=("$f")
    done
  else
    n=0
    for f in "${sorted[@]}"; do
      WINDOW_FILES+=("$f"); n=$((n + 1))
      [ "$n" -ge "$window_sessions" ] && break
    done
  fi
  # Always include the current session even if the window filter excluded it.
  found=false
  for f in "${WINDOW_FILES[@]:-}"; do [ "$f" = "$session_file" ] && found=true; done
  [ "$found" = false ] && WINDOW_FILES+=("$session_file")
fi

# ---------------------------------------------------------------------------
# pi fallback: engages only when the Claude lookup found nothing (session_dir is
# still empty, so the Claude window block above was skipped). Window = sibling
# *.jsonl in the pi session's directory, excluding files whose header carries
# parentSession — subagent, fork and /new sessions share that directory and are
# not separate sessions. Each file is translated into the Claude-shaped lines the
# extraction below already reads, so no Claude jq program changes:
#   bash toolCall                      -> assistant tool_use Bash .input.command
#   edit/write toolCall whose toolResult has isError:false
#                                      -> toolUseResult {filePath, type}
# pi records failed edits too, hence the join on toolCallId. pi has no
# permission-denial record, so nothing maps to toolDenialKind.
# ---------------------------------------------------------------------------
# shellcheck disable=SC2016  # a jq program: $entries/$ok are jq variables, not shell
PI_TRANSLATE_JQ='
  [inputs | fromjson? | select(type == "object")] as $entries
  | ([$entries[]
      | select(.type == "message" and .message.role == "toolResult" and .message.isError == false)
      | .message.toolCallId | select(type == "string") | {(.): true}] | add // {}) as $ok
  | $entries[]
  | select(.type == "message" and .message.role == "assistant")
  | .message.content[]?
  | select(type == "object" and .type == "toolCall")
  | if .name == "bash" then
      {type: "assistant", message: {content: [{type: "tool_use", name: "Bash",
        input: {command: (.arguments.command | if type == "string" then . else "" end)}}]}}
    elif (.name == "edit" or .name == "write")
         and ($ok[(.id // "") | tostring] == true)
         and ((.arguments.path | type) == "string") then
      {toolUseResult: {filePath: .arguments.path,
        type: (if .name == "edit" then "update" else "create" end)}}
    else empty end
'
pi_tmp=""
if [ -z "$session_file" ] && [ -n "${PI_SESSION_FILE:-}" ] && [ -f "$PI_SESSION_FILE" ] \
   && [ -r "$PI_SESSION_FILE" ] && pi_header "$PI_SESSION_FILE"; then
  transcript_format="pi"
  pi_session="$PI_SESSION_FILE"
  [ -n "$session_id" ] || session_id=$(head -n 1 -- "$pi_session" | jq -r '.id // ""' 2>/dev/null)
  pi_dir=$(dirname "$pi_session")
  declare -a pi_all=()
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    pi_header "$f" || continue
    pi_is_child "$f" && continue
    pi_all+=("$f")
  done < <(find "$pi_dir" -maxdepth 1 -type f -name '*.jsonl' -print 2>/dev/null)
  sessions_scanned=${#pi_all[@]}
  declare -a pi_sorted=()
  while IFS= read -r f; do
    [ -n "$f" ] && pi_sorted+=("$f")
  done < <(
    for f in "${pi_all[@]:-}"; do [ -n "$f" ] && printf '%s\t%s\n' "$(file_mtime "$f")" "$f"; done | sort -rn | cut -f2-
  )
  declare -a pi_window=()
  if [ -n "$window_days" ]; then
    cutoff=$(( $(date +%s) - window_days * 86400 ))
    for f in "${pi_sorted[@]:-}"; do
      [ -n "$f" ] && [ "$(file_mtime "$f")" -ge "$cutoff" ] 2>/dev/null && pi_window+=("$f")
    done
  else
    n=0
    for f in "${pi_sorted[@]:-}"; do
      [ -n "$f" ] || continue
      pi_window+=("$f"); n=$((n + 1))
      [ "$n" -ge "$window_sessions" ] && break
    done
  fi
  found=false
  for f in "${pi_window[@]:-}"; do [ "$f" = "$pi_session" ] && found=true; done
  [ "$found" = false ] && pi_window+=("$pi_session")

  pi_tmp=$(mktemp -d 2>/dev/null || echo "")
  if [ -n "$pi_tmp" ] && [ -d "$pi_tmp" ]; then
    trap 'rm -rf "$pi_tmp"' EXIT
    WINDOW_FILES=()
    i=0
    for f in "${pi_window[@]}"; do
      i=$((i + 1))
      out="$pi_tmp/$i.jsonl"
      jq -c -R -n "$PI_TRANSLATE_JQ" "$f" > "$out" 2>/dev/null || : > "$out"
      WINDOW_FILES+=("$out")
      [ "$f" = "$pi_session" ] && session_file="$out"
    done
  fi
fi

# ---------------------------------------------------------------------------
# OpenCode fallback (#2725): engages only when neither the Claude lookup nor pi
# found a transcript and OPENCODE_SESSION_ID holds the raw ses_… id (set by the
# adapter's shell.env hook under OpenCode 1, by OpenCode itself from 2.0).
# OpenCode keeps sessions in its own database, so transcripts come from its CLI:
#   opencode export <id>                         {"info": Session, "messages": [{"info", "parts"}]}
#   opencode session export <id>                 OpenCode 2: {"info", "messages": [{type, content}]}
#   opencode session list --format json [-n N]   the project's ROOT sessions
# Both run in the project dir, because the CLI scopes the listing to the
# project of its cwd. Each CLI call starts an OpenCode instance, so a full
# window costs one start per session. Translation into the Claude-shaped lines
# the extraction below reads:
#   tool part, tool "bash"                       -> assistant tool_use Bash .input.command
#   tool part, tool "edit"/"write", status "completed"
#                                                -> toolUseResult {filePath, type}
# A failed edit is a tool part with status "error", hence the status check. An
# OpenCode 2 names the shell tool "shell", and its file tools take .path, which
# may be relative to the session's directory. An
# export whose info.parentID is set is a subagent session and stays out of the
# window, like a pi parentSession sibling. Nothing maps to toolDenialKind.
# ---------------------------------------------------------------------------
oc_bin="${DISTILL_SURVEY_OPENCODE_BIN:-opencode}"
# shellcheck disable=SC2016  # $ is jq's
OC_TRANSLATE_JQ='
  (.info.location.directory // .info.directory // "") as $dir
  | .messages[]? | select(type == "object")
  | (.parts // .content // []) | if type == "array" then .[] else empty end
  | select(type == "object" and .type == "tool")
  | (.tool // .name) as $tool
  | (.state.input.filePath // .state.input.path) as $file
  | if $tool == "bash" or $tool == "shell" then
      {type: "assistant", message: {content: [{type: "tool_use", name: "Bash",
        input: {command: (.state.input.command | if type == "string" then . else "" end)}}]}}
    elif ($tool == "edit" or $tool == "write")
         and .state.status == "completed"
         and (($file | type) == "string") then
      {toolUseResult: {
        filePath: (if $dir == "" or ($file | startswith("/")) then $file else $dir + "/" + $file end),
        type: (if $tool == "edit" then "update" else "create" end)}}
    else empty end
'
declare -a oc_export_cmd=(export)
oc_export() {  # $1 = session id, $2 = out file; true when a valid export of that id was written
  (cd "$project_dir" 2>/dev/null && "$oc_bin" "${oc_export_cmd[@]}" "$1" 2>/dev/null) > "$2" || return 1
  jq -e --arg id "$1" '.info.id == $id and (.messages | type == "array")' "$2" >/dev/null 2>&1
}
oc_tmp=""
if [ -z "$session_file" ] && [ "$transcript_format" = claude-code ] \
   && [ -n "${OPENCODE_SESSION_ID:-}" ] && have jq && have "$oc_bin"; then
  # Version 1 prints "1.19.6", version 2 "opencode v2.6.7".
  oc_version=$("$oc_bin" --version 2>/dev/null | sed -n 's/^[^0-9]*\([0-9][0-9]*\)\..*/\1/p' | head -1)
  [ "${oc_version:-1}" -ge 2 ] && oc_export_cmd=(session export)
  oc_tmp=$(mktemp -d 2>/dev/null || echo "")
  [ -n "$oc_tmp" ] && [ -d "$oc_tmp" ] && trap 'rm -rf "$oc_tmp"' EXIT
  if [ -n "$oc_tmp" ] && [ -d "$oc_tmp" ] && oc_export "$OPENCODE_SESSION_ID" "$oc_tmp/current.json"; then
    transcript_format="opencode"
    [ -n "$session_id" ] || session_id="$OPENCODE_SESSION_ID"
    declare -a oc_args=(session list --format json)
    [ -n "$window_days" ] || oc_args+=(-n "$window_sessions")
    cutoff_ms=0
    [ -n "$window_days" ] && cutoff_ms=$(( ($(date +%s) - window_days * 86400) * 1000 ))
    # Other root sessions, newest first, inside the window.
    declare -a oc_ids=()
    while IFS= read -r sid; do
      [ -n "$sid" ] && [ "$sid" != "$OPENCODE_SESSION_ID" ] && oc_ids+=("$sid")
    done < <(
      (cd "$project_dir" 2>/dev/null && "$oc_bin" "${oc_args[@]}" 2>/dev/null) \
        | jq -r --argjson cut "$cutoff_ms" '
            if type == "array" then . else [] end
            | map(select(type == "object" and (.id | type) == "string"))
            | sort_by(-(.updated // 0)) | .[]
            | select((.updated // 0) >= $cut) | .id' 2>/dev/null
    )
    WINDOW_FILES=()
    out="$oc_tmp/current.jsonl"
    jq -c "$OC_TRANSLATE_JQ" "$oc_tmp/current.json" > "$out" 2>/dev/null || : > "$out"
    WINDOW_FILES+=("$out")
    session_file="$out"
    sessions_scanned=1
    i=0
    for sid in "${oc_ids[@]:-}"; do
      [ -n "$sid" ] || continue
      i=$((i + 1))
      raw="$oc_tmp/$i.json"
      oc_export "$sid" "$raw" || continue
      jq -e '.info.parentID == null' "$raw" >/dev/null 2>&1 || continue
      out="$oc_tmp/$i.jsonl"
      jq -c "$OC_TRANSLATE_JQ" "$raw" > "$out" 2>/dev/null || : > "$out"
      WINDOW_FILES+=("$out")
      sessions_scanned=$((sessions_scanned + 1))
    done
  fi
fi

# ---------------------------------------------------------------------------
# Availability gate.
# ---------------------------------------------------------------------------
available=true
skip_reason=""
if ! have jq; then available=false; skip_reason="jq not installed"; fi
if [ -z "$session_id" ]; then available=false; skip_reason="no --session-id given"; fi
if [ ! -d "$projects_dir" ]; then available=false; skip_reason="projects dir absent (${projects_dir})"; fi
if [ -z "$session_file" ]; then available=false; skip_reason="this session's transcript not found under ${projects_dir}"; fi
if [ "$available" = true ] && [ "$sessions_scanned" -lt "$min_sessions" ]; then
  available=false; skip_reason="fewer than ${min_sessions} transcripts in the project dir"
fi
# pi / OpenCode: the Claude-specific gates above (projects dir, --session-id) do not apply.
if [ "$transcript_format" = opencode ]; then
  available=true; skip_reason=""
  [ "$sessions_scanned" -lt "$min_sessions" ] && { available=false; skip_reason="fewer than ${min_sessions} OpenCode sessions in the project"; }
fi
if [ "$transcript_format" = pi ]; then
  available=true; skip_reason=""
  if [ -z "$session_file" ]; then
    available=false; skip_reason="could not stage the pi transcript (mktemp failed)"
  elif [ "$sessions_scanned" -lt "$min_sessions" ]; then
    available=false; skip_reason="fewer than ${min_sessions} transcripts in the pi session dir"
  fi
fi

window_desc="sessions=${window_sessions}"
[ -n "$window_days" ] && window_desc="days=${window_days}"

emit_skip() {
  if [ "$summary_mode" = true ]; then
    echo "=== DISTILL SURVEY SUMMARY ==="
    echo "PROJECT=${project}"
    echo "SESSION_ID=${session_id}"
    echo "TRANSCRIPT_AVAILABLE=false"
    echo "RECIPE_CANDIDATE_COUNT=0"
    echo "HOT_FILE_COUNT=0"
    echo "PROCESS_SIGNAL=0"
    echo "HAND_ROLLED_COUNT=0"
    echo "STATUS=SKIP"
    echo "ISSUE_COUNT=0"
    echo "=== END DISTILL SURVEY SUMMARY ==="
    return
  fi
  echo "=== SESSION_META ==="
  echo "PROJECT=${project}"
  echo "SESSION_ID=${session_id}"
  echo "TRANSCRIPT_AVAILABLE=false"
  echo "SESSIONS_SCANNED=${sessions_scanned}"
  echo "WINDOW=${window_desc}"
  echo "SKIP_REASON=${skip_reason}"
  echo "STATUS=SKIP"
  echo "ISSUE_COUNT=0"
  echo "=== END SESSION_META ==="
  for sec in RECIPE_CANDIDATES HOT_FILES HAND_ROLLED COMMIT_INTERVALS COMMAND_DIGEST; do
    echo "=== ${sec} ==="
    echo "COUNT=0"
    echo "STATUS=SKIP"
    echo "=== END ${sec} ==="
  done
  echo "=== RULE_HINTS_FROM_TOOLING ==="
  echo "RULES_SIGNAL=none_mechanical"
  echo "STATUS=SKIP"
  echo "=== END RULE_HINTS_FROM_TOOLING ==="
}

if [ "$available" = false ]; then
  emit_skip
  exit 0
fi

# ---------------------------------------------------------------------------
# Extraction + normalization.
#
# extract_norm_raw <file> emits, one per line,
# "<normalized>\t<raw>\t<concrete-args>" for every Bash command in the
# transcript, in order. Normalization is deliberately lossy (quoted strings →
# <str>, path-tokens → <path>, bare numbers → <n>); the raw example is
# preserved so the LLM can refine.
#
# The third field (#2683) is the list of CONCRETE values that the placeholders
# collapsed, in token order, joined by ARG_SEP. It is what the argument-
# stability gate below weighs: a shape is only a recipe candidate when one of
# those values actually repeats across sessions. Quoted strings are swapped for
# a space-free sentinel BEFORE the token split so a `"ship it"` argument stays
# one token and the normalized/concrete token streams stay aligned.
#
# Heredoc bodies are dropped first (#4160): they are file contents, not commands.
# The opener line and whatever follows the terminator stay. `<<` with no matching
# terminator line (arithmetic shift, a quoted "<<EOF") is left alone.
# ---------------------------------------------------------------------------
ARG_SEP=$'\003'
extract_norm_raw() {
  jq -r '
    def strip_heredocs:
      (gsub("\r"; "") | split("\n")) as $lines
      | reduce range($lines | length) as $i ({out: [], next: 0};
          if $i < .next then . else
            .out += [$lines[$i]] | .next = $i + 1
            | reduce ($lines[$i] | gsub("<<<"; "")
                | match("<<(-?)[ \t]*[\u0027\"\\\\]?([A-Za-z_][A-Za-z0-9_.-]*)"; "g").captures
                | map(.string)) as [$dash, $tag] (.;
                .next as $from
                | [range($from; $lines | length) | select(
                    ($lines[.] | if $dash == "-" then sub("^\t+"; "") else . end) == $tag)][0] as $end
                | if $end == null then . else .next = $end + 1 end)
          end)
      | .out | join("\n");
    select(.type=="assistant")
    | .message.content[]?
    | select(.type=="tool_use" and .name=="Bash")
    | (.input.command // "")
    | select(. != "")
    | strip_heredocs
    | gsub("[\r\n]+"; " ")
  ' "$1" 2>/dev/null | awk '
    BEGIN {
      sq = sprintf("%c", 39)      # single quote, portably (no \x27)
      S1 = sprintf("%c", 1)       # quoted-string sentinel open
      S2 = sprintf("%c", 2)       # quoted-string sentinel close
      AS = sprintf("%c", 3)       # concrete-arg join separator (ARG_SEP)
    }
    {
      gsub(/\t/, " ")            # keep the 3 output fields tab-separable
      raw = $0
      work = $0
      # Swap each quoted string for a space-free sentinel, recording the
      # original. Same leftmost-match order as the gsub pair this replaces, so
      # the normalized output is unchanged — but a quoted string with spaces
      # now stays a SINGLE token, which is what keeps norm/raw aligned.
      nq = 0
      while (match(work, /"[^"]*"/)) {
        nq++; qv[nq] = substr(work, RSTART, RLENGTH)
        work = substr(work, 1, RSTART - 1) S1 nq S2 substr(work, RSTART + RLENGTH)
      }
      while (match(work, sq "[^" sq "]*" sq)) {
        nq++; qv[nq] = substr(work, RSTART, RLENGTH)
        work = substr(work, 1, RSTART - 1) S1 nq S2 substr(work, RSTART + RLENGTH)
      }
      n = split(work, t, /[ \t]+/)
      out = ""; args = ""
      for (i = 1; i <= n; i++) {
        tok = t[i]
        if (tok == "") continue
        shown = tok; concrete = tok
        while (match(shown, S1 "[0-9]+" S2))
          shown = substr(shown, 1, RSTART - 1) "<str>" substr(shown, RSTART + RLENGTH)
        while (match(concrete, S1 "[0-9]+" S2)) {
          k = substr(concrete, RSTART + 1, RLENGTH - 2) + 0
          concrete = substr(concrete, 1, RSTART - 1) qv[k] substr(concrete, RSTART + RLENGTH)
        }
        if (shown ~ /\//) shown = "<path>"
        else if (shown ~ /^[0-9]+(\.[0-9]+)?$/) shown = "<n>"
        if (shown == "<path>" || shown == "<n>" || shown == "<str>")
          args = args (args == "" ? "" : AS) concrete
        out = (out == "" ? shown : out " " shown)
      }
      if (out == "") next
      print out "\t" raw "\t" args
    }'
}

# Shorten a command for printing. Grouping and counting use the full form.
clip() {
  if [ "${#1}" -gt "$MAX_CMD_CHARS" ]; then printf '%s… (%d chars)' "${1:0:MAX_CMD_CHARS}" "${#1}"
  else printf '%s' "$1"; fi
}

is_commit() { case "$1" in *"git commit"*) return 0 ;; *) return 1 ;; esac; }

# Churn denylist (fixed by design): base command OR its first subcommand token.
CHURN_DENYLIST=" status diff log test build ls cd pwd cat "
is_churn() {
  local n="$1" first second rest
  first=${n%% *}
  rest=${n#* }
  if [ "$rest" = "$n" ]; then second=""; else second=${rest%% *}; fi
  case "$CHURN_DENYLIST" in *" $first "*|*" $second "*) return 0 ;; esac
  return 1
}

novel_tokens() {
  local -a toks; read -ra toks <<< "$1"
  local out="" tok
  for tok in "${toks[@]}"; do
    case "$tok" in "<str>"|"<path>"|"<n>") continue ;; esac
    out="${out:+$out,}$tok"
  done
  printf '%s' "$out"
}

# Compound / control-flow lines are workflows, not recipes (#2683): a recipe for
# `until ...; do sleep 20; done; gh pr checks <n>` is a recipe for the wait, not
# for a command. Judged on the NORMALIZED form, so a `;`/`&&` living inside a
# quoted argument has already collapsed to <str> and cannot false-positive.
# A single `|` pipe is deliberately NOT compound — a pipeline is one command;
# the ones the issue names (`git show <path> | sed -n <str>`) are dropped by the
# argument-stability gate instead.
is_compound() {
  case " $1 " in
    *";"*|*"&&"*|*"||"*|*" until "*|*" while "*|*" for "*|*" do "*|*" done "*) return 0 ;;
  esac
  return 1
}

# True when the normalized form contains ANY placeholder — standalone (`<path>`)
# or embedded in a flag (`--title=<str>`, the ordinary `--flag="value"` idiom).
# Either way part of the payload was collapsed and could differ between
# invocations, so the shape must prove argument stability before it qualifies.
# Only STANDALONE placeholders contribute concrete values to `args`, so an
# embedded-only shape can never be stable and is always dropped — the
# conservative outcome #2683 asks for (`gh pr create --title=<str>` standing in
# for three unrelated PR titles is not recipe material).
has_placeholder() {
  case "$1" in *"<str>"*|*"<path>"*|*"<n>"*) return 0 ;; esac
  return 1
}

# ---------------------------------------------------------------------------
# Window pass — per-session distinct normalized-command sets → cross-session
# recurrence counts, plus a first-raw example per normalized command.
# ---------------------------------------------------------------------------
declare -A win_sessions=()   # norm -> distinct-file count
declare -A win_first=()      # norm -> first raw example seen anywhere in window
declare -A win_argfiles=()   # "norm<ARG_SEP>concrete-arg" -> distinct-file count
for f in "${WINDOW_FILES[@]}"; do
  declare -A seen_here=()
  declare -A seen_arg_here=()
  while IFS=$'\t' read -r norm raw args; do
    [ -n "$norm" ] || continue
    [ -n "${win_first[$norm]+x}" ] || win_first["$norm"]="$raw"
    if [ -z "${seen_here[$norm]+x}" ]; then
      seen_here["$norm"]=1
      win_sessions["$norm"]=$(( ${win_sessions[$norm]:-0} + 1 ))
    fi
    if [ -n "${args:-}" ]; then
      declare -a arg_toks=()
      IFS="$ARG_SEP" read -ra arg_toks <<< "$args"
      for a in "${arg_toks[@]:-}"; do
        [ -n "$a" ] || continue
        argkey="${norm}${ARG_SEP}${a}"
        if [ -z "${seen_arg_here[$argkey]+x}" ]; then
          seen_arg_here["$argkey"]=1
          win_argfiles["$argkey"]=$(( ${win_argfiles[$argkey]:-0} + 1 ))
        fi
      done
    fi
  done < <(extract_norm_raw "$f")
  unset seen_here seen_arg_here
done

# Argument stability (#2683). A normalized shape is stable when either it has no
# placeholder at all (nothing varies — `terraform apply -auto-approve`), or at
# least one placeholder resolved to the SAME concrete value in >=2 separate
# window sessions. Unstable shapes — `gh api <path> --jq <str>` standing in for
# three unrelated API reads — are one-offs wearing a recurrence count.
declare -A arg_stable=()
declare -A stable_args=()
declare -A stable_n=()
if [ "${#win_argfiles[@]}" -gt 0 ]; then
  # Keys are iterated in sorted order, not bash hash order, so the emitted
  # `_STABLE_ARGS` list is deterministic (structured-script-output.md). The
  # three-example cap counts entries rather than commas, so a concrete value
  # that itself contains a comma (`1,50p`) cannot truncate the list early.
  while IFS= read -r argkey; do
    [ -n "$argkey" ] || continue
    [ "${win_argfiles[$argkey]}" -ge 2 ] || continue
    sn="${argkey%%"$ARG_SEP"*}"
    sa="${argkey#*"$ARG_SEP"}"
    arg_stable["$sn"]=yes
    [ "${stable_n[$sn]:-0}" -lt 3 ] || continue
    stable_n["$sn"]=$(( ${stable_n[$sn]:-0} + 1 ))
    stable_args["$sn"]="${stable_args[$sn]:+${stable_args[$sn]},}$sa"
  done < <(printf '%s\n' "${!win_argfiles[@]}" | LC_ALL=C sort)
fi

# ---------------------------------------------------------------------------
# This-session pass — ordered arrays for digest / commit intervals / bracket.
# ---------------------------------------------------------------------------
declare -a RAW=() NORM=()
while IFS=$'\t' read -r norm raw _args; do
  [ -n "$norm" ] || continue
  NORM+=("$norm"); RAW+=("$raw")
done < <(extract_norm_raw "$session_file")

total_cmds=${#NORM[@]}

# Ordered-unique + this-session counts.
declare -A sess_count=()
declare -a sess_order=()
for norm in "${NORM[@]:-}"; do
  [ -n "$norm" ] || continue
  if [ -z "${sess_count[$norm]+x}" ]; then sess_order+=("$norm"); fi
  sess_count["$norm"]=$(( ${sess_count[$norm]:-0} + 1 ))
done
unique_cmds=${#sess_order[@]}

# Commit intervals + commit-bracketed set (any command in an interval that is
# terminated by a git commit — a completed unit of work).
last_commit_idx=-1
for ((i = 0; i < total_cmds; i++)); do
  is_commit "${RAW[$i]}" && last_commit_idx=$i
done
declare -A bracketed=()
if [ "$last_commit_idx" -ge 0 ]; then
  for ((i = 0; i <= last_commit_idx; i++)); do
    is_commit "${RAW[$i]}" && continue   # the delimiter itself isn't a candidate
    bracketed["${NORM[$i]}"]=1
  done
fi

# ---------------------------------------------------------------------------
# `just --dump` coverage set (novelty vs existing recipes).
# ---------------------------------------------------------------------------
declare -A covered=()
just_available=false
just_recipe_count=0
has_justfile=false
for jf in justfile Justfile "$project_dir/justfile" "$project_dir/Justfile"; do
  [ -f "$jf" ] && has_justfile=true && break
done
if [ "$has_justfile" = true ] && have "$just_bin"; then
  just_dump=$( (cd "$project_dir" && "$just_bin" --dump --dump-format json) 2>/dev/null || echo "")
  if [ -n "$just_dump" ]; then
    just_available=true
    # recipe names → "just <name>" covered
    while IFS= read -r rname; do
      [ -n "$rname" ] || continue
      just_recipe_count=$((just_recipe_count + 1))
      covered["just $rname"]=1
    done < <(printf '%s' "$just_dump" | jq -r '.recipes | keys[]?' 2>/dev/null)
    # recipe body lines → normalized covered commands
    while IFS=$'\t' read -r norm _raw; do
      [ -n "$norm" ] || continue
      covered["$norm"]=1
    done < <(
      printf '%s' "$just_dump" \
        | jq -r '.recipes[]?.body[]? | map(if type=="string" then . else (.text // "") end) | join("")' 2>/dev/null \
        | awk '
            BEGIN { sq = sprintf("%c", 39) }
            {
              raw = $0; work = $0
              gsub(/"[^"]*"/, "<str>", work)
              gsub(sq "[^" sq "]*" sq, "<str>", work)
              n = split(work, t, /[ \t]+/); out = ""
              for (i = 1; i <= n; i++) { tok = t[i]; if (tok == "") continue
                if (tok ~ /\//) tok = "<path>"; else if (tok ~ /^[0-9]+(\.[0-9]+)?$/) tok = "<n>"
                out = (out == "" ? tok : out " " tok) }
              if (out != "") print out "\t" raw
            }'
    )
  fi
fi

# ---------------------------------------------------------------------------
# Build RECIPE_CANDIDATES.
# ---------------------------------------------------------------------------
declare -a cand_lines=()   # sortkey<TAB>norm<TAB>sessions<TAB>bracket<TAB>stable_args
for norm in "${sess_order[@]:-}"; do
  [ -n "$norm" ] || continue
  is_churn "$norm" && continue
  is_compound "$norm" && continue
  # A heredoc opener whose body was dropped: the shape repeats, the work does not.
  case "${norm//<<</}" in *"<<"*) continue ;; esac
  [ -n "${covered[$norm]+x}" ] && continue
  if has_placeholder "$norm"; then
    [ "${arg_stable[$norm]:-no}" = yes ] || continue
    sargs="${stable_args[$norm]:-}"
  else
    sargs="literal"
  fi
  sess_n=${win_sessions[$norm]:-1}
  brk=no; [ -n "${bracketed[$norm]+x}" ] && brk=yes
  if [ "$sess_n" -ge 2 ] || [ "$brk" = yes ]; then
    printf -v key '%03d%03d' "$sess_n" "${sess_count[$norm]:-0}"
    cand_lines+=("${key}"$'\t'"${norm}"$'\t'"${sess_n}"$'\t'"${brk}"$'\t'"${sargs}")
  fi
done

# ---------------------------------------------------------------------------
# HOT_FILES — files Edit/Write'd ≥3× this session (exact filePath).
# op: create→write, update→edit.
# ---------------------------------------------------------------------------
declare -A hot_total=() hot_edit=() hot_write=()
declare -a hot_order=()
while IFS=$'\t' read -r fpath op; do
  [ -n "$fpath" ] || continue
  case "$op" in update) k="edit" ;; create) k="write" ;; *) k="write" ;; esac
  if [ -z "${hot_total[$fpath]+x}" ]; then hot_order+=("$fpath"); fi
  hot_total["$fpath"]=$(( ${hot_total[$fpath]:-0} + 1 ))
  if [ "$k" = edit ]; then hot_edit["$fpath"]=$(( ${hot_edit[$fpath]:-0} + 1 ))
  else hot_write["$fpath"]=$(( ${hot_write[$fpath]:-0} + 1 )); fi
done < <(
  jq -r '
    select(.toolUseResult != null)
    | .toolUseResult
    | select(type == "object")
    | select(.filePath != null)
    | [.filePath, (.type // "write")] | @tsv
  ' "$session_file" 2>/dev/null
)

# ---------------------------------------------------------------------------
# RULE_HINTS_FROM_TOOLING — repeated permission/auth denials only.
# ---------------------------------------------------------------------------
declare -A denial_count=()
declare -a denial_order=()
while IFS= read -r kind; do
  [ -n "$kind" ] || continue
  if [ -z "${denial_count[$kind]+x}" ]; then denial_order+=("$kind"); fi
  denial_count["$kind"]=$(( ${denial_count[$kind]:-0} + 1 ))
done < <(jq -r 'select(.toolDenialKind != null) | .toolDenialKind' "$session_file" 2>/dev/null)

max_denial=0
for kind in "${denial_order[@]:-}"; do
  [ -n "$kind" ] || continue
  [ "${denial_count[$kind]}" -gt "$max_denial" ] && max_denial=${denial_count[$kind]}
done

# ---------------------------------------------------------------------------
# HAND_ROLLED — "S<TAB><path>" per script created under a scratch directory
# (Write tool, or a cat/tee heredoc in a Bash command), "L" per Bash command
# whose loop waits with `sleep`. A command that writes a script anywhere is not
# also read as a loop: the loop is usually in the heredoc body.
# ---------------------------------------------------------------------------
# shellcheck disable=SC2016  # a jq program: $written is a jq variable, not shell
HAND_ROLLED_JQ='
  def script: test("\\.(sh|bash|zsh|py|mjs|cjs|js|ts|jq|awk)$");
  def scratch_script: script and test("(^|/)(scratchpad|tmp|T)/");
  if (.toolUseResult | type) == "object" then
    .toolUseResult | select(.type == "create") | .filePath
    | select(type == "string" and scratch_script) | "S\t" + .
  elif .type == "assistant" then
    .message.content[]? | select(type == "object" and .type == "tool_use" and .name == "Bash")
    | .input.command | select(type == "string")
    | [ split("\n")[] | select(test("\\b(cat|tee)\\b.*<<"))
        | scan("(?:>{1,2}|\\btee(?:\\s+-a)?\\s)\\s*[\"\u0027]?([^\\s\"\u0027<>;|&]+)") | .[0]
        | select(script) ] as $written
    | if ($written | length) > 0 then $written[] | select(scratch_script) | "S\t" + .
      elif test("\\b(until|while|for)\\b[\\s\\S]*\\bdo\\b[\\s\\S]*\\bsleep\\s") then "L"
      else empty end
  else empty end
'
declare -A script_seen=()
declare -a script_names=()
wait_loops=0
while IFS=$'\t' read -r kind fpath; do
  case "$kind" in
    L) wait_loops=$((wait_loops + 1)) ;;
    S) [ -n "${script_seen[$fpath]+x}" ] && continue
       script_seen["$fpath"]=1
       script_names+=("${fpath##*/}") ;;
  esac
done < <(jq -r "$HAND_ROLLED_JQ" "$session_file" 2>/dev/null)
hand_rolled_count=$(( ${#script_names[@]} + wait_loops ))

# process signal = commit-terminated intervals with ≥3 distinct non-churn cmds
process_signal=0

# ---------------------------------------------------------------------------
# Summary mode.
# ---------------------------------------------------------------------------
if [ "$summary_mode" = true ]; then
  # count qualifying intervals (mirrors the COMMIT_INTERVALS emit below)
  cur=0; declare -A cur_seen=()
  for ((i = 0; i < total_cmds; i++)); do
    if is_commit "${RAW[$i]}"; then
      [ "$cur" -ge 3 ] && process_signal=$((process_signal + 1))
      cur=0; unset cur_seen; declare -A cur_seen=()
    else
      n="${NORM[$i]}"
      if ! is_churn "$n" && [ -z "${cur_seen[$n]+x}" ]; then cur_seen["$n"]=1; cur=$((cur + 1)); fi
    fi
  done
  hot_count=0
  for f in "${hot_order[@]:-}"; do [ -n "$f" ] && [ "${hot_total[$f]}" -ge 3 ] && hot_count=$((hot_count + 1)); done
  echo "=== DISTILL SURVEY SUMMARY ==="
  echo "PROJECT=${project}"
  echo "SESSION_ID=${session_id}"
  echo "TRANSCRIPT_AVAILABLE=true"
  echo "TRANSCRIPT_FORMAT=${transcript_format}"
  echo "RECIPE_CANDIDATE_COUNT=${#cand_lines[@]}"
  echo "HOT_FILE_COUNT=${hot_count}"
  echo "PROCESS_SIGNAL=${process_signal}"
  echo "HAND_ROLLED_COUNT=${hand_rolled_count}"
  echo "STATUS=OK"
  echo "ISSUE_COUNT=0"
  echo "=== END DISTILL SURVEY SUMMARY ==="
  exit 0
fi

# ---------------------------------------------------------------------------
# Full digest.
# ---------------------------------------------------------------------------
echo "=== SESSION_META ==="
echo "PROJECT=${project}"
echo "SESSION_ID=${session_id}"
echo "TRANSCRIPT_AVAILABLE=true"
echo "TRANSCRIPT_FORMAT=${transcript_format}"
echo "SESSIONS_SCANNED=${sessions_scanned}"
echo "WINDOW=${window_desc}"
echo "JUST_AVAILABLE=${just_available}"
echo "JUST_RECIPE_COUNT=${just_recipe_count}"
echo "TOTAL_BASH_CMDS=${total_cmds}"
echo "UNIQUE_BASH_CMDS=${unique_cmds}"
echo "STATUS=OK"
echo "ISSUE_COUNT=0"
echo "=== END SESSION_META ==="

echo "=== RECIPE_CANDIDATES ==="
echo "COUNT=${#cand_lines[@]}"
idx=0
if [ "${#cand_lines[@]}" -gt 0 ]; then
  while IFS=$'\t' read -r _key norm sess_n brk sargs; do
    idx=$((idx + 1))
    [ "$idx" -gt "$MAX_CANDIDATES" ] && { echo "TRUNCATED=${#cand_lines[@]} candidates, showing ${MAX_CANDIDATES}"; break; }
    echo "CANDIDATE_${idx}=$(clip "$norm")"
    echo "CANDIDATE_${idx}_SESSIONS=${sess_n}"
    echo "CANDIDATE_${idx}_BRACKETED=${brk}"
    echo "CANDIDATE_${idx}_NOVEL_TOKENS=$(novel_tokens "$norm")"
    echo "CANDIDATE_${idx}_STABLE_ARGS=$(clip "$sargs")"
    echo "CANDIDATE_${idx}_FIRST=$(clip "${win_first[$norm]:-}")"
  done < <(printf '%s\n' "${cand_lines[@]}" | sort -rn)
fi
echo "STATUS=OK"
echo "=== END RECIPE_CANDIDATES ==="

echo "=== HOT_FILES ==="
hot_count=0
declare -a hot_emit=()
for f in "${hot_order[@]:-}"; do
  [ -n "$f" ] || continue
  [ "${hot_total[$f]}" -ge 3 ] || continue
  hot_emit+=("${hot_total[$f]}"$'\t'"$f")
done
echo "COUNT=${#hot_emit[@]}"
idx=0
if [ "${#hot_emit[@]}" -gt 0 ]; then
  while IFS=$'\t' read -r tot f; do
    idx=$((idx + 1))
    [ "$idx" -gt "$MAX_HOTFILES" ] && { echo "TRUNCATED=${#hot_emit[@]} hot files, showing ${MAX_HOTFILES}"; break; }
    echo "HOT_${idx}_FILE=${f}"
    echo "HOT_${idx}_TOTAL=${tot}"
    echo "HOT_${idx}_EDITS=${hot_edit[$f]:-0}"
    echo "HOT_${idx}_WRITES=${hot_write[$f]:-0}"
  done < <(printf '%s\n' "${hot_emit[@]}" | sort -rn)
fi
echo "STATUS=OK"
echo "=== END HOT_FILES ==="

echo "=== HAND_ROLLED ==="
echo "COUNT=${hand_rolled_count}"
idx=0
for script_name in "${script_names[@]:-}"; do
  [ -n "$script_name" ] || continue
  idx=$((idx + 1))
  [ "$idx" -gt "$MAX_SCRIPTS" ] && { echo "TRUNCATED=${#script_names[@]} scripts, showing ${MAX_SCRIPTS}"; break; }
  echo "SCRIPT_${idx}=${script_name}"
done
echo "WAIT_LOOP_COUNT=${wait_loops}"
echo "STATUS=OK"
echo "=== END HAND_ROLLED ==="

echo "=== COMMIT_INTERVALS ==="
interval=0
declare -a cur_cmds=()
declare -A cur_seen=()
emit_interval() {  # $1 = ended_by
  interval=$((interval + 1))
  local joined="" c count=0 truncated=""
  for c in "${cur_cmds[@]:-}"; do
    [ -n "$c" ] || continue
    count=$((count + 1))
    [ "$count" -gt "$MAX_INTERVAL_CMDS" ] && { truncated=" (+more)"; break; }
    joined="${joined:+$joined | }$(clip "$c")"
    [ "${#joined}" -gt "$MAX_INTERVAL_CHARS" ] && [ "$count" -lt "${#cur_cmds[@]}" ] && { truncated=" (+more)"; break; }
  done
  echo "INTERVAL_${interval}_ENDED_BY=$1"
  echo "INTERVAL_${interval}_CMD_COUNT=${#cur_cmds[@]}"
  echo "INTERVAL_${interval}_CMDS=${joined}${truncated}"
  [ "$1" = commit ] && [ "${#cur_cmds[@]}" -ge 3 ] && process_signal=$((process_signal + 1))
}
for ((i = 0; i < total_cmds; i++)); do
  [ "$interval" -ge "$MAX_INTERVALS" ] && { echo "TRUNCATED=more than ${MAX_INTERVALS} commit intervals"; break; }
  n="${NORM[$i]}"
  if is_commit "${RAW[$i]}"; then
    emit_interval commit
    cur_cmds=(); unset cur_seen; declare -A cur_seen=()
  else
    if is_churn "$n"; then continue; fi
    if [ -z "${cur_seen[$n]+x}" ]; then cur_seen["$n"]=1; cur_cmds+=("$n"); fi
  fi
done
# trailing (open) interval, if it has content and we didn't truncate
if [ "$interval" -lt "$MAX_INTERVALS" ] && [ "${#cur_cmds[@]}" -gt 0 ]; then
  emit_interval none
fi
echo "INTERVAL_COUNT=${interval}"
echo "PROCESS_SIGNAL=${process_signal}"
echo "STATUS=OK"
echo "=== END COMMIT_INTERVALS ==="

echo "=== COMMAND_DIGEST ==="
echo "COUNT=${unique_cmds}"
idx=0
for norm in "${sess_order[@]:-}"; do
  [ -n "$norm" ] || continue
  idx=$((idx + 1))
  if [ "$idx" -gt "$MAX_DIGEST" ]; then echo "TRUNCATED=${unique_cmds} unique commands, showing ${MAX_DIGEST}"; break; fi
  echo "CMD_${idx}=$(clip "$norm")"
  echo "CMD_${idx}_COUNT=${sess_count[$norm]}"
done
echo "STATUS=OK"
echo "=== END COMMAND_DIGEST ==="

echo "=== RULE_HINTS_FROM_TOOLING ==="
total_denials=0
for kind in "${denial_order[@]:-}"; do [ -n "$kind" ] && total_denials=$((total_denials + denial_count[$kind])); done
if [ "$max_denial" -ge 2 ]; then
  echo "RULES_SIGNAL=denials"
else
  echo "RULES_SIGNAL=none_mechanical"
fi
# pi and OpenCode record no permission denials in a form the collector reads, so
# a zero here means "not recorded", not "none".
case "$transcript_format" in pi|opencode) echo "RULE_HINTS_RECORDED=false" ;; esac
echo "DENIAL_TOTAL=${total_denials}"
for kind in "${denial_order[@]:-}"; do
  [ -n "$kind" ] || continue
  echo "DENIAL_${kind}=${denial_count[$kind]}"
done
echo "STATUS=OK"
echo "=== END RULE_HINTS_FROM_TOOLING ==="
