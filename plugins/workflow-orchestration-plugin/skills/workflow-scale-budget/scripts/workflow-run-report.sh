#!/usr/bin/env bash
# Report one Workflow run: how far a live run is, or what a finished run returned.
#
# Usage:
#   workflow-run-report.sh <wf_run_id | output file> [--out FILE] [--projects-dir DIR]
#
# A run id covers both cases. A file is a finished run's task output
# (tasks/<id>.output), a run summary, or a result.json this script wrote earlier.
# DIR defaults to $WORKFLOW_RUN_TALLY_PROJECTS_DIR, then $HOME/.claude/projects.
# The shape of these files is described in lib/workflow-runs.sh.
#
# Live run (no summary yet): agents started and finished, the newest label and
# phase, minutes since the last transcript write, and one UNFINISHED line per agent
# with its own minutes. It gives no verdict on "stuck": an agent waiting for a
# long-running command writes nothing either, and a run whose session died looks
# the same as a quiet one.
#
# Finished run: the returned value is written to FILE (default: result.json in a
# new directory under $TMPDIR). Per-unit rows print as a table of unit, status,
# last verdict, that verdict's defects by severity, and the number of decisions,
# followed by the decisions. "-" means the row does not say, which is not 0.
# Without rows it prints the value's type and top-level keys.
#
# Output follows .claude/rules/structured-script-output.md: one
# "=== WORKFLOW RUN REPORT ===" block per run. Exit 0 on OK or WARN (the run was
# killed or failed, or its journal is unreadable), 1 on ERROR (no run, no readable
# output), 2 on a usage error. Works with bash 3.2 and with BSD or GNU stat.
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091  # not followed when the hook lints this file alone
. "$script_dir/lib/workflow-runs.sh"

usage() {
  echo "usage: workflow-run-report.sh <wf_run_id | output file> [--out FILE] [--projects-dir DIR]" >&2
  exit 2
}

target=""
out_file=""
projects_dir="$(workflow_projects_dir)"
while [ $# -gt 0 ]; do
  case "$1" in
    --out)          [ -n "${2:-}" ] || usage; out_file="$2"; shift 2 ;;
    --projects-dir) [ -n "${2:-}" ] || usage; projects_dir="$2"; shift 2 ;;
    -*) usage ;;
    *) [ -z "$target" ] || usage; target="$1"; shift ;;
  esac
done
[ -n "$target" ] || usage
if [ ! -f "$target" ] && ! [[ $target =~ ^wf_[A-Za-z0-9_-]+$ ]]; then
  echo "workflow-run-report: neither a run id (wf_...) nor a file: $target" >&2
  exit 2
fi
if ! command -v jq >/dev/null 2>&1; then
  echo "workflow-run-report: jq is required" >&2
  exit 1
fi

exit_code=0
issue_sev=""
issue_type=""
issue_msg=""
set_issue() { # SEVERITY TYPE MSG — a report has at most one finding; the first wins
  if [ -z "$issue_sev" ]; then
    issue_sev="$1"
    issue_type="$2"
    issue_msg="$(printf '%s' "$3" | tr -s '[:space:]' ' ')"
  fi
}

print_footer() {
  local reason
  echo "STATUS=${issue_sev:-OK}"
  if [ -n "$issue_sev" ]; then
    reason="$issue_type: $issue_msg"
    echo "REASON=${reason:0:180}"
    echo "ISSUE_COUNT=1"
    echo "ISSUES:"
    echo "  - SEVERITY=$issue_sev TYPE=$issue_type MSG=$issue_msg"
  else
    echo "ISSUE_COUNT=0"
  fi
  echo "=== END WORKFLOW RUN REPORT ==="
  if [ "$issue_sev" = ERROR ]; then exit_code=1; fi
}

# minutes_since FILE... — whole minutes since the newest of the FILEs was written,
# or unknown when none exists. GNU stat first: its -f means something else.
minutes_since() {
  local f m newest=0
  for f in "$@"; do
    m=$(stat -c %Y "$f" 2>/dev/null || stat -f %m "$f" 2>/dev/null) || continue
    if [ "$m" -gt "$newest" ]; then newest=$m; fi
  done
  if [ "$newest" -eq 0 ]; then
    echo unknown
  else
    m=$(( ($(date +%s) - newest) / 60 ))
    if [ "$m" -lt 0 ]; then m=0; fi
    echo "$m"
  fi
}

# Journal -> one TSV row "started finished newest-label newest-phase", then one
# "agentId label phase" row per agent with no result. A line caught mid-write does
# not parse and is skipped.
# shellcheck disable=SC2016  # $s and $done are jq variables, not shell
JOURNAL_JQ='
  def cell: (. // "-") | tostring | gsub("\\s+"; " ") | if . == "" then "-" else . end;
  [inputs | fromjson? | select(type == "object")] as $j
  | [$j[] | select(.type == "started")] as $s
  | [$j[] | select(.type == "result") | .agentId] as $done
  | if ($j | length) == 0 then empty else
      ([($s | length), ([$s[] | select(.agentId | IN($done[]))] | length),
        ($s | last | .label | cell), ($s | last | .phase | cell)] | @tsv),
      ($s[] | select(.agentId | IN($done[]) | not) | [.agentId, (.label | cell), (.phase | cell)] | @tsv)
    end'

print_journal() { # RUN_DIR LIVE(true|false)
  local run_dir="$1" live="$2" journal head n_started=unknown n_finished=unknown label=- phase=- id
  journal=$(jq -r -R -n "$JOURNAL_JQ" "$run_dir/journal.jsonl" 2>/dev/null)
  if [ -n "$journal" ]; then
    head=${journal%%$'\n'*}
    IFS=$'\t' read -r n_started n_finished label phase <<<"$head"
  else
    set_issue WARN journal_unreadable "journal.jsonl is missing or has no parseable line, so the agent counts are unknown"
  fi
  echo "AGENTS_STARTED=$n_started"
  echo "AGENTS_FINISHED=$n_finished"
  if [ "$live" = true ]; then
    echo "NEWEST_LABEL=$label"
    echo "NEWEST_PHASE=$phase"
    echo "MINUTES_SINCE_WRITE=$(minutes_since "$run_dir"/agent-*.jsonl)"
    echo "NOTE=a quiet agent is not proof of a stuck one: a long-running command inside an agent (a build, a test suite) writes nothing until it returns"
  fi
  if [ "$n_started" != "$n_finished" ]; then
    echo "UNFINISHED:"
    while IFS=$'\t' read -r id label phase; do
      echo "  - LABEL=$label PHASE=$phase MINUTES_SINCE_WRITE=$(minutes_since "$run_dir/agent-$id.jsonl")"
    done <<<"${journal#*$'\n'}"
  fi
}

# Returned value -> the table and the decisions, or its type and keys.
# shellcheck disable=SC2016  # jq variables, not shell
REPORT_JQ='
  def obj: if type == "object" then . else {} end;
  def line: tostring | gsub("\\s+"; " ");
  def cell: line | gsub("\\|"; "\\|");
  def report: (.fix // .report // .impl // .built) | obj;
  def unit_name: (.unit // .id // .key) | if type == "object" then (.id // .unit // .name // "?") else . end;
  def defects:
    (last_verdict | .new_defects // .defects // .findings) // .new_defects // .defects // .findings
    | if type != "array" then "-"
      elif length == 0 then "0"
      else map(if type == "object" then (.severity // "unrated") else "unrated" end | ascii_downcase)
        | group_by(.) | map({s: .[0], n: length})
        | sort_by(.s as $s | ["critical", "high", "major", "medium", "minor", "low", "unrated"] | index($s) // 5)
        | map("\(.s):\(.n)") | join(" ") end;
  def decisions:
    [(report, .) | to_entries[] | select(.key | test("^decisions")) | .value | arrays] | first;
  returned as $v
  | ($v | result_rows) as $rows
  | "RESULT_TYPE=\($v | type)",
    (if ($rows | length) > 0 then
      "ROW_COUNT=\($rows | length)", "ROWS:",
      "| unit | status | verdict | defects | decisions |", "|---|---|---|---|---|",
      ($rows | to_entries[] | .key as $i | .value
        | if . == null then "| (row \($i + 1)) | null | - | - | - |"
          else "| \(unit_name | cell) | \(.status // report.status // "-" | cell) | \(last_verdict.verdict // "-" | cell) | \(defects) | \(decisions | if . == null then "-" else length end) |" end),
      ([$rows[] | select(. != null) | unit_name as $u | (decisions // [])[]
        | (if type == "object"
           then "\(.question // .decision // .text // tojson)\(if .recommendation then " (recommended: \(.recommendation))" else "" end)"
           else . end | line) as $d
        | "  - \($u): \($d)"]
        | select(length > 0) | "DECISIONS:", .[])
    elif ($v | type) == "object" then "RESULT_KEYS=\($v | keys_unsorted | join(","))"
    elif ($v | type) == "array" then "RESULT_LENGTH=\($v | length)"
    elif ($v | type) == "string" then "RESULT_TEXT=\($v | line | .[0:200])"
    else empty end)'

print_result() { # SOURCE — write the returned value, then describe it
  local dest="$out_file" tmp_dir
  if [ -z "$dest" ]; then
    tmp_dir=$(mktemp -d "${TMPDIR:-/tmp}/workflow-result.XXXXXX") || tmp_dir=""
    dest="${tmp_dir:-/nonexistent}/result.json"
  fi
  if ! write_result "$1" "$dest"; then
    set_issue ERROR "$RESULT_ERROR" "$RESULT_ERROR_MSG"
    return
  fi
  echo "RESULT_FILE=$dest"
  if ! jq -r "$WORKFLOW_RESULT_JQ $REPORT_JQ" "$dest"; then
    set_issue WARN rows_unreadable "the result could not be tabulated; read $dest"
  fi
}

report_file() {
  local n_agents n_done
  if [ -n "$out_file" ] && [ "$target" -ef "$out_file" ]; then
    echo "workflow-run-report: --out names the input file" >&2
    exit 2
  fi
  echo "=== WORKFLOW RUN REPORT ==="
  echo "SOURCE=$target"
  n_agents=$(jq -r 'if type == "object" then .agentCount // empty else empty end' "$target" 2>/dev/null)
  if [ -n "$n_agents" ]; then
    n_done=$(jq -r '[.workflowProgress[]? | select(.type == "workflow_agent")] | if length == 0 then "unknown" else map(select(.state == "done")) | length end' "$target")
    echo "AGENTS_STARTED=$n_agents"
    echo "AGENTS_FINISHED=$n_done"
  fi
  print_result "$target"
  print_footer
}

report_run() { # RUN_DIR
  local run_dir="$1" summary state="" err
  issue_sev=""
  summary=$(run_summary_file "$run_dir")
  if [ -f "$summary" ]; then
    state=$(jq -r '.status // "unknown"' "$summary" 2>/dev/null)
  fi
  echo "=== WORKFLOW RUN REPORT ==="
  echo "WORKFLOW_RUN=$(basename "$run_dir")"
  echo "SESSION=$(basename "${run_dir%/subagents/workflows/*}")"
  echo "STATE=${state:-running}"
  case "$state" in
    "" | running) print_journal "$run_dir" true ;;
    *)
      if [ "$state" != completed ]; then
        err=$(jq -r '.error // "" | tostring | split("\n")[0]' "$summary" 2>/dev/null)
        set_issue WARN run_not_completed "the run ended as $state${err:+ ($err)}"
      fi
      print_journal "$run_dir" false
      print_result "$summary" ;;
  esac
  print_footer
}

if [ -f "$target" ]; then
  report_file
else
  find_run_dirs "$projects_dir" "$target"
  if [ "${#RUN_DIRS[@]}" -eq 0 ]; then
    echo "=== WORKFLOW RUN REPORT ==="
    echo "WORKFLOW_RUN=$target"
    set_issue ERROR run_not_found "no transcripts for $target under $projects_dir; transcripts are deleted after cleanupPeriodDays (default 30)"
    print_footer
  fi
  for run in ${RUN_DIRS[@]+"${RUN_DIRS[@]}"}; do report_run "$run"; done
fi
exit "$exit_code"
