# shellcheck shell=bash
# shellcheck disable=SC2034  # the RESULT_* and WORKFLOW_* names are read by the scripts that source this file
# Sourced, not run: find a Workflow run on disk and read what it returned.
# Used by workflow-run-tally.sh and workflow-run-report.sh here, and by
# workflow-implement-verify/scripts/land-held.sh.
#
# On disk, under <projects>/<slug>/<session>/:
#   subagents/workflows/<wf_run>/  agent-<id>.jsonl transcripts and journal.jsonl
#   workflows/<wf_run>.json        the run summary, written when the run ends;
#                                  .status, and the returned value in .result
# The task output file a finished run leaves (tasks/<id>.output) wraps the same
# value in .result, as an object, an array or a JSON string. It is empty while
# the run is going.
#
# Works with bash 3.2. Needs jq.

# workflow_projects_dir — where the transcripts live.
workflow_projects_dir() {
  printf '%s' "${WORKFLOW_RUN_TALLY_PROJECTS_DIR:-${HOME:-}/.claude/projects}"
}

# find_run_dirs PROJECTS_DIR ID — set RUN_DIRS to the run directories of a run id
# (wf_*) or of every run in a session id. Empty when there are none.
find_run_dirs() {
  local d
  RUN_DIRS=()
  case "$2" in
    wf_*) set -- "$1"/*/*/subagents/workflows/"$2" ;;
    *)    set -- "$1"/*/"$2"/subagents/workflows/wf_* ;;
  esac
  for d in "$@"; do
    if [ -d "$d" ]; then RUN_DIRS+=("$d"); fi
  done
}

# run_summary_file RUN_DIR — the path of the run's summary (it may not exist).
run_summary_file() {
  printf '%s/workflows/%s.json' "${1%/subagents/workflows/*}" "$(basename "$1")"
}

# jq definitions for the returned value.
#   returned      the value itself, from a wrapper with .result or already bare
#   result_rows   its per-unit rows: .rows, .units, the value itself, or the first
#                 other array whose entries name a unit and a status or verdict
#   last_verdict  a row's newest verdict as an object ({} when it has none)
WORKFLOW_RESULT_JQ='
  def unwrapped:
    if type == "string" then ((fromjson? | select(type == "object" or type == "array")) // .) else . end;
  def returned:
    if type == "object" and has("result") and (has("agentCount") or has("runId") or has("workflowProgress"))
    then .result | unwrapped else unwrapped end;
  def is_row:
    type == "object" and ((.unit // .id // .key) != null)
    and (has("status") or has("verdict") or has("verdicts") or has("verify"));
  def result_rows:
    [ if type == "array" then .
      elif type == "object" then
        .rows, .units,
        (to_entries[] | select(.key | IN("rows", "units", "prs", "finalisePlan") | not) | .value)
      else empty end
      | select(type == "array" and any(.[]; is_row) and all(.[]; . == null or is_row)) ]
    | first // [];
  def last_verdict:
    ((.verdicts | if type == "array" then map(select(. != null)) | last else null end)
      // .verify // .checked // .review // .verdict)
    | if type == "string" then {verdict: .} elif type == "object" then . else {} end;
'

# write_result SOURCE OUT — write the value a run returned to OUT as JSON. On
# failure set RESULT_ERROR and RESULT_ERROR_MSG and return 1.
write_result() {
  RESULT_ERROR=""
  RESULT_ERROR_MSG=""
  if [ ! -s "$1" ]; then
    RESULT_ERROR=output_empty
    RESULT_ERROR_MSG="the output file is empty, as it is until the run ends; pass the run id (wf_...) to see its progress"
    return 1
  fi
  if ! jq -e -n '[inputs] | length == 1' "$1" >/dev/null 2>&1; then
    RESULT_ERROR=output_unreadable
    RESULT_ERROR_MSG="not one JSON value, so not a workflow's output: $1"
    return 1
  fi
  if ! (umask 077 && jq "$WORKFLOW_RESULT_JQ returned" "$1" > "$2"); then
    RESULT_ERROR=result_not_written
    RESULT_ERROR_MSG="could not write $2"
    return 1
  fi
}
