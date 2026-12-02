#!/usr/bin/env bash
# State what a scheduled audit job did with its report, and fail when it did
# none of the things it is allowed to do.
#
# Background (#3773). The 2026-11-01 run of scheduled-audits.yml (run
# 41324183182) went green in all five jobs and filed no report. The duplicate
# guard, then in label+prefix mode, matched the still-open October reports
# (#2873, #2874, #2875) and every later step skipped. The guard's job summary
# named the matched issue, but a green run with no report read as a healthy
# audit. Supersede mode (#3346) has since stopped last month's report from
# blocking this month's; this script is the backstop that makes any other
# silent no-report run fail.
#
# It runs as an audit job's last step and classifies the outcome:
#
#   skipped_open_report  the guard found a report open (--exists true) and it is
#                        this period's, titled exactly --title. Nothing to file.
#                        An open report from an earlier period does not count:
#                        that is what the pre-supersede guard matched on
#                        2026-11-01, and it falls through to nothing_filed.
#   filed                an open issue under --label is titled exactly --title.
#                        The guard said it was not open at the start, so this
#                        run filed it.
#   clean_sweep          no open issue under --label starts with --title-prefix:
#                        the audit found nothing, and supersede mode closed the
#                        earlier reports. Refused under --require-report, for a
#                        job (a Claude audit) that always writes a report.
#   nothing_filed        ERROR. This period's report is missing and an earlier
#                        one is still open, or a report was required. That is
#                        the 2026-11-01 shape.
#
# Every outcome is written to $GITHUB_STEP_SUMMARY when it is set;
# nothing_filed also prints an ::error:: annotation.
#
# Usage:
#   bash scripts/assert-audit-outcome.sh --repo OWNER/REPO --label LABEL \
#     --title-prefix TEXT --title TEXT --exists true|false [--require-report]
#
#   --exists  the script-to-issue guard's `exists` output for this run.
#
# Output follows .claude/rules/structured-script-output.md
# (=== AUDIT OUTCOME === / OUTCOME= / STATUS= / ISSUE_COUNT=).
#
# Exit codes:
#   0 - skipped_open_report, filed or clean_sweep
#   1 - nothing_filed
#   2 - usage error, or the issue list could not be read

set -uo pipefail

usage() {
  echo "Usage: assert-audit-outcome.sh --repo OWNER/REPO --label LABEL --title-prefix TEXT --title TEXT --exists true|false [--require-report]" >&2
}

repo=""
label=""
title_prefix=""
title=""
exists=""
require_report=false

while [ $# -gt 0 ]; do
  case "$1" in
    --repo|--label|--title-prefix|--title|--exists)
      if [ $# -lt 2 ]; then
        echo "assert-audit-outcome.sh: $1 requires a value" >&2
        usage
        exit 2
      fi
      case "$1" in
        --repo) repo="$2" ;;
        --label) label="$2" ;;
        --title-prefix) title_prefix="$2" ;;
        --title) title="$2" ;;
        --exists) exists="$2" ;;
      esac
      shift 2 ;;
    --require-report) require_report=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *)
      echo "assert-audit-outcome.sh: unknown argument: $1" >&2
      usage
      exit 2 ;;
  esac
done

if ! [[ "$repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then
  echo "assert-audit-outcome.sh: --repo must be OWNER/REPO" >&2; usage; exit 2
fi
if ! [[ "$label" =~ ^[A-Za-z0-9_.:-]+$ ]]; then
  echo "assert-audit-outcome.sh: --label must match [A-Za-z0-9_.:-]+" >&2; usage; exit 2
fi
if [ -z "$title_prefix" ] || [ -z "$title" ]; then
  echo "assert-audit-outcome.sh: --title-prefix and --title are required" >&2; usage; exit 2
fi
if [ "$exists" != "true" ] && [ "$exists" != "false" ]; then
  echo "assert-audit-outcome.sh: --exists must be true or false" >&2; usage; exit 2
fi
for tool in gh jq; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "assert-audit-outcome.sh: $tool not found on PATH" >&2
    exit 2
  fi
done

summary() {
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    printf '%s\n' "$1" >> "$GITHUB_STEP_SUMMARY"
  fi
}

emit() { # emit <outcome> <status> <report> <open-previous> [finding-row]
  echo "=== AUDIT OUTCOME ==="
  echo "REPO=$repo"
  echo "LABEL=$label"
  echo "TITLE=$title"
  echo "GUARD_EXISTS=$exists"
  echo "REQUIRE_REPORT=$require_report"
  echo "REPORT=${3:-none}"
  echo "OPEN_PREVIOUS=${4:-none}"
  echo "OUTCOME=$1"
  echo "STATUS=$2"
  if [ -n "${5:-}" ]; then
    local row="$5"
    local rtype="${row#*TYPE=}"; rtype="${rtype%% *}"
    local rmsg="${row#* MSG=}"
    echo "REASON=$(printf '%s: %s' "$rtype" "$rmsg" | tr -s '[:space:]' ' ' | cut -c1-200)"
    echo "ISSUE_COUNT=1"
    echo "ISSUES:"
    echo "  - $row"
  else
    echo "ISSUE_COUNT=0"
  fi
  echo "=== END AUDIT OUTCOME ==="
}

errf="$(mktemp)"
trap 'rm -f "$errf"' EXIT

endpoint="repos/$repo/issues?labels=$label&state=open&per_page=100"
if ! items=$(gh api --paginate "$endpoint" \
    --jq '.[] | select(.pull_request == null) | {number, title: (.title // "")} | @json' 2>"$errf"); then
  emit unknown ERROR "" "" \
    "SEVERITY=ERROR TYPE=api_unreadable MSG=gh api $endpoint failed: $(tr -s '[:space:]' ' ' < "$errf" | cut -c1-120)"
  echo "::error title=Audit outcome unknown::Could not list the open '$label' issues, so this run cannot show it filed a report."
  exit 2
fi

report="$(jq -rs --arg t "$title" '[.[] | select(.title == $t) | .number] | map(tostring) | join(",")' <<<"$items")"
previous="$(jq -rs --arg p "$title_prefix" --arg t "$title" \
  '[.[] | select((.title | startswith($p)) and .title != $t) | .number] | map(tostring) | join(",")' <<<"$items")"

if [ -n "$report" ] && [ "$exists" = "true" ]; then
  summary "**$title**: skipped. This period's report #${report//,/, #} was already open, so nothing new was filed."
  emit skipped_open_report OK "$report" "$previous"
  exit 0
fi

if [ -n "$report" ]; then
  summary "**$title**: filed as #${report//,/, #}."
  emit filed OK "$report" "$previous"
  exit 0
fi

if [ -z "$previous" ] && [ "$require_report" = "false" ]; then
  summary "**$title**: clean sweep. The audit found nothing to report and no earlier report is open."
  emit clean_sweep OK "" ""
  exit 0
fi

if [ -n "$previous" ]; then
  why="no '$title' issue is open and the earlier report #${previous//,/, #} is still open"
else
  why="no '$title' issue is open and this job always files a report"
fi
summary "**$title**: this run filed nothing: $why. Read the audit step's output."
emit nothing_filed ERROR "" "$previous" "SEVERITY=ERROR TYPE=nothing_filed MSG=$why"
echo "::error title=Audit filed no report::$why. Read the audit step's output for why it stopped."
exit 1
