#!/usr/bin/env bash
# Code Dependency Audit
# Detects the package ecosystem, runs the matching audit tool, parses its JSON
# into severity / behind / license-issue counts, and emits a structured rollup.
#
# Deterministic procedure extracted from code-dep-audit/SKILL.md (issue #1556).
# The agent still owns the generative report and the --fix path; this script
# only gathers and counts the audit data.
#
# Usage: bash code-dep-audit.sh --home-dir <path> --project-dir <path> [--verbose]
#
# A tool that is missing, fails, or prints something unparseable is reported as
# TYPE=tool_missing / TYPE=audit_failed with STATUS=WARN and AUDIT_COMPLETE=false.
# STATUS=OK therefore means "the audit ran and found nothing", never "no audit
# ran".
#
# The project is untrusted input, so no tool may run code from it: pip-audit gets
# --no-deps --disable-pip (it would otherwise build requirements), pnpm skips
# .pnpmfile.cjs, yarn ignores yarn-path, and cargo-audit is called directly
# because a project's .cargo/config.toml can alias `cargo audit`. An audit with no
# such mode is reported as TYPE=audit_not_run with the command to run by hand.
#
# Test/offline seam: set CODE_DEP_AUDIT_FIXTURE=<file> to feed canned audit JSON
# (in this script's normalized shape) instead of invoking a real tool.

set -uo pipefail

home_dir=""
project_dir=""
verbose_mode=false

while [ $# -gt 0 ]; do
  case "$1" in
    --home-dir) home_dir="$2"; shift 2 ;;
    --project-dir) project_dir="$2"; shift 2 ;;
    --verbose) verbose_mode=true; shift ;;
    *) shift ;;
  esac
done

: "${home_dir:=$HOME}"
: "${project_dir:=$(pwd)}"

echo "=== CODE DEP AUDIT ==="

audit_issue_count=0
audit_status="OK"
issues_list=""

# jq is required to parse the audit JSON.
if ! command -v jq >/dev/null 2>&1; then
  echo "JQ_AVAILABLE=false"
  echo "STATUS=ERROR"
  echo "ISSUE_COUNT=1"
  echo "ISSUES:"
  echo "  - SEVERITY=ERROR TYPE=missing_tool MSG=jq is required but not installed"
  echo "=== END CODE DEP AUDIT ==="
  exit 1
fi
echo "JQ_AVAILABLE=true"

# --- Ecosystem detection -----------------------------------------------------
# A single ecosystem is detected from the manifest/lockfile present at the
# project root. The detection order is fixed and deterministic.
detected_ecosystem="none"
audit_tool="none"
run_audit=true

if [ -f "${project_dir}/package.json" ] \
  || [ -f "${project_dir}/package-lock.json" ] \
  || [ -f "${project_dir}/yarn.lock" ] \
  || [ -f "${project_dir}/pnpm-lock.yaml" ] \
  || [ -f "${project_dir}/bun.lock" ] \
  || [ -f "${project_dir}/bun.lockb" ]; then
  detected_ecosystem="js"
  # Each lockfile is readable by its own package manager only: npm audit exits
  # with ENOLOCK in a bun, pnpm or yarn project.
  if [ -f "${project_dir}/bun.lock" ] || [ -f "${project_dir}/bun.lockb" ]; then
    audit_tool="bun audit --json"
  elif [ -f "${project_dir}/pnpm-lock.yaml" ]; then
    audit_tool="pnpm audit --json --config.ignorePnpmfile=true"
  elif [ -f "${project_dir}/yarn.lock" ]; then
    audit_tool="yarn audit --json"
  else
    audit_tool="npm audit --json"
  fi
elif [ -f "${project_dir}/pyproject.toml" ] \
  || [ -f "${project_dir}/requirements.txt" ]; then
  detected_ecosystem="python"
  # Without a target, pip-audit audits the active environment, not the project.
  if [ -f "${project_dir}/requirements.txt" ]; then
    audit_tool="pip-audit --format json --no-deps --disable-pip -r requirements.txt"
  else
    # Auditing a project directory builds it, which runs its build backend.
    audit_tool="pip-audit --format json ."
    run_audit=false
  fi
elif [ -f "${project_dir}/Cargo.toml" ] || [ -f "${project_dir}/Cargo.lock" ]; then
  detected_ecosystem="rust"
  audit_tool="cargo-audit audit --json"
elif [ -f "${project_dir}/go.mod" ] || [ -f "${project_dir}/go.sum" ]; then
  detected_ecosystem="go"
  audit_tool="govulncheck -json ./..."
fi

echo "ECOSYSTEM=${detected_ecosystem}"
echo "AUDIT_TOOL=${audit_tool}"

if [ "$detected_ecosystem" = "none" ]; then
  echo "STATUS=OK"
  echo "ISSUE_COUNT=0"
  echo "=== END CODE DEP AUDIT ==="
  exit 0
fi

# --- Gather audit JSON (behind the fixture seam) -----------------------------
# Normalized JSON shape this script consumes:
#   { "severity": {"critical":N,"high":N,"medium":N,"low":N,"unrated":N},
#     "outdated": N | null,
#     "licenses": [ {"package":"x","license":"GPL-3.0"}, ... ] | null }
# null means "not gathered for this ecosystem" and is printed as "unknown".
# "unrated" counts advisories from tools that report no severity (pip-audit,
# cargo audit, govulncheck).

# Reads a tool's native output on stdin, prints the severity object. Fails when
# the output is not a completed audit (npm and pnpm print {"error": ...}).
normalize_severity() {
  case "$1" in
    npm|pnpm)
      jq -e '.metadata.vulnerabilities
        | if type != "object" then null else
          {critical:(.critical // 0), high:(.high // 0), medium:(.moderate // 0),
           low:((.low // 0) + (.info // 0)), unrated:0} end' ;;
    yarn)
      jq -es '[.[] | select(.type == "auditSummary")] | last | .data.vulnerabilities
        | if type != "object" then null else
          {critical:(.critical // 0), high:(.high // 0), medium:(.moderate // 0),
           low:((.low // 0) + (.info // 0)), unrated:0} end' ;;
    bun)
      jq -e 'if type != "object" or has("error") then null else
        [.[] | .[] | .severity] | {
          critical: (map(select(. == "critical")) | length),
          high: (map(select(. == "high")) | length),
          medium: (map(select(. == "moderate")) | length),
          low: (map(select(. == "low" or . == "info")) | length),
          unrated: 0} end' ;;
    pip-audit)
      jq -e 'if has("dependencies") then
        {critical:0, high:0, medium:0, low:0,
         unrated: ([.dependencies[] | .vulns // [] | length] | add // 0)}
        else null end' ;;
    cargo-audit)
      jq -e 'if has("vulnerabilities") then
        {critical:0, high:0, medium:0, low:0, unrated: .vulnerabilities.count}
        else null end' ;;
    govulncheck)
      # A stream of objects that opens with a config object. Count each advisory
      # once, and only when a trace reaches a called function.
      jq -es 'if any(.[]; has("config")) then
        {critical:0, high:0, medium:0, low:0,
         unrated: ([.[] | .finding // empty | select(.trace[0].function) | .osv] | unique | length)}
        else null end' ;;
  esac
}

# Licences of the installed packages, from their own manifests.
# pnpm's node_modules entries are symlinks (-L), and it links the transitive
# packages under .pnpm/node_modules. Prints null when no licence was read.
js_licenses() {
  local roots=("${project_dir}/node_modules")
  [ -d "${roots[0]}/.pnpm/node_modules" ] && roots+=("${roots[0]}/.pnpm/node_modules")
  find -L "${roots[@]}" -mindepth 2 -maxdepth 3 -name package.json \
    \( -path '*/node_modules/[!@.]*/package.json' -o -path '*/node_modules/@*/*/package.json' \) \
    -exec jq -c 'select(.name != null and .license != null)
      | {package: .name, license: (.license | if type == "object" then .type else tostring end)}' {} + \
    2>/dev/null | jq -s 'if length == 0 then null else unique end'
}

audit_json=""
fixture="${CODE_DEP_AUDIT_FIXTURE:-}"

if [ -n "$fixture" ]; then
  if [ ! -f "$fixture" ]; then
    issues_list="${issues_list}  - SEVERITY=ERROR TYPE=fixture_missing FILE=${fixture} MSG=fixture file not found\n"
    audit_issue_count=$((audit_issue_count + 1))
    audit_status="ERROR"
  else
    audit_json="$(cat "$fixture")"
  fi
  echo "AUDIT_SOURCE=fixture"
else
  tool_bin="${audit_tool%% *}"
  if [ "$run_audit" = false ]; then
    echo "AUDIT_COMPLETE=false"
    issues_list="${issues_list}  - SEVERITY=WARN TYPE=audit_not_run TOOL=${tool_bin} MSG=nothing was audited: '${audit_tool}' builds the project and so runs its code; run it yourself if you trust the project\n"
    audit_issue_count=$((audit_issue_count + 1))
    [ "$audit_status" = "OK" ] && audit_status="WARN"
  elif ! command -v "$tool_bin" >/dev/null 2>&1; then
    echo "AUDIT_TOOL_AVAILABLE=false"
    echo "AUDIT_COMPLETE=false"
    issues_list="${issues_list}  - SEVERITY=WARN TYPE=tool_missing TOOL=${tool_bin} MSG=audit tool not installed, nothing was audited; run /configure:security to set it up\n"
    audit_issue_count=$((audit_issue_count + 1))
    [ "$audit_status" = "OK" ] && audit_status="WARN"
  else
    echo "AUDIT_TOOL_AVAILABLE=true"
    # The tools exit non-zero when they find something, so the exit code cannot
    # tell a finding from a failure; the shape of the output can.
    # shellcheck disable=SC2086  # audit_tool is a fixed command line, split on purpose
    native="$(cd "$project_dir" && YARN_IGNORE_PATH=1 $audit_tool 2>/dev/null)"
    if severity_json="$(normalize_severity "$tool_bin" <<<"$native" 2>/dev/null)"; then
      echo "AUDIT_COMPLETE=true"
      if [ "$tool_bin" = pip-audit ]; then
        skipped="$(jq '[.dependencies[] | select(.skip_reason)] | length' <<<"$native")"
        if [ "$skipped" -gt 0 ]; then
          issues_list="${issues_list}  - SEVERITY=WARN TYPE=audit_partial MSG=${skipped} requirements were not audited (a path, URL or unknown package)\n"
          audit_issue_count=$((audit_issue_count + 1))
          [ "$audit_status" = "OK" ] && audit_status="WARN"
        fi
      fi
      outdated_json=null
      licenses_json=null
      if [ "$tool_bin" = npm ]; then
        # npm outdated prints {} or an object keyed by package; exit 1 = some are behind.
        outdated_json="$(cd "$project_dir" && npm outdated --json 2>/dev/null \
          | jq 'if type == "object" and (has("error") | not) then length else null end' 2>/dev/null)"
        [ -n "$outdated_json" ] || outdated_json=null
      fi
      if [ "$detected_ecosystem" = js ] && [ -d "${project_dir}/node_modules" ]; then
        licenses_json="$(js_licenses)"
        [ -n "$licenses_json" ] || licenses_json=null
      fi
      audit_json="{\"severity\":${severity_json},\"outdated\":${outdated_json},\"licenses\":${licenses_json}}"
    else
      echo "AUDIT_COMPLETE=false"
      issues_list="${issues_list}  - SEVERITY=WARN TYPE=audit_failed TOOL=${tool_bin} MSG=no audit result; run '${audit_tool}' in the project to see why (often a missing lockfile, an unpinned requirement or no network)\n"
      audit_issue_count=$((audit_issue_count + 1))
      [ "$audit_status" = "OK" ] && audit_status="WARN"
    fi
  fi
  echo "AUDIT_SOURCE=live"
fi

# --- Parse severity / behind / license counts --------------------------------
crit=0; high=0; med=0; low=0; unrated=0; behind=0

if [ -n "$audit_json" ]; then
  # Validate JSON before parsing; a malformed fixture is an ERROR.
  if ! echo "$audit_json" | jq empty >/dev/null 2>&1; then
    echo "AUDIT_JSON_VALID=false"
    issues_list="${issues_list}  - SEVERITY=ERROR TYPE=invalid_json MSG=audit JSON failed to parse\n"
    audit_issue_count=$((audit_issue_count + 1))
    audit_status="ERROR"
  else
    echo "AUDIT_JSON_VALID=true"
    crit=$(echo "$audit_json" | jq -r '.severity.critical // 0')
    high=$(echo "$audit_json" | jq -r '.severity.high // 0')
    med=$(echo "$audit_json" | jq -r '.severity.medium // 0')
    low=$(echo "$audit_json" | jq -r '.severity.low // 0')
    unrated=$(echo "$audit_json" | jq -r '.severity.unrated // 0')
    behind=$(echo "$audit_json" | jq -r '.outdated // 0')

    # Severity rollup: any critical/high → ERROR; medium/low or outdated → WARN.
    vuln_total=$((crit + high + med + low + unrated))
    if [ "$crit" -gt 0 ] || [ "$high" -gt 0 ]; then
      issues_list="${issues_list}  - SEVERITY=ERROR TYPE=vulnerability MSG=${crit} critical and ${high} high severity vulnerabilities\n"
      audit_issue_count=$((audit_issue_count + crit + high))
      audit_status="ERROR"
    fi
    if [ "$unrated" -gt 0 ]; then
      issues_list="${issues_list}  - SEVERITY=ERROR TYPE=vulnerability MSG=${unrated} vulnerabilities; the tool reports no severity, look each advisory up\n"
      audit_issue_count=$((audit_issue_count + unrated))
      audit_status="ERROR"
    fi
    if [ "$med" -gt 0 ] || [ "$low" -gt 0 ]; then
      issues_list="${issues_list}  - SEVERITY=WARN TYPE=vulnerability MSG=${med} medium and ${low} low severity vulnerabilities\n"
      audit_issue_count=$((audit_issue_count + med + low))
      [ "$audit_status" = "OK" ] && audit_status="WARN"
    fi
    if [ "$behind" -gt 0 ]; then
      issues_list="${issues_list}  - SEVERITY=WARN TYPE=outdated MSG=${behind} packages behind latest\n"
      audit_issue_count=$((audit_issue_count + 1))
      [ "$audit_status" = "OK" ] && audit_status="WARN"
    fi

    # --- License denylist: static problematic-license check (GPL/AGPL) -------
    # Flags copyleft licenses that are problematic in proprietary projects.
    # LGPL is not flagged: "GPL" must not follow an L.
    license_flagged=$(echo "$audit_json" | jq -r '
      [.licenses // [] | .[]
        | select(.license != null)
        | select(.license | ascii_upcase | test("(^|[^L])GPL"))]
      | length')
    if [ "$license_flagged" -gt 0 ]; then
      flagged_pkgs=$(echo "$audit_json" | jq -r '
        [.licenses // [] | .[]
          | select(.license != null)
          | select(.license | ascii_upcase | test("(^|[^L])GPL"))
          | "\(.package)=\(.license)"]
        | join(",")')
      issues_list="${issues_list}  - SEVERITY=WARN TYPE=license MSG=${license_flagged} problematic licenses (${flagged_pkgs})\n"
      audit_issue_count=$((audit_issue_count + license_flagged))
      [ "$audit_status" = "OK" ] && audit_status="WARN"
    fi

    echo "VULN_CRITICAL=${crit}"
    echo "VULN_HIGH=${high}"
    echo "VULN_MEDIUM=${med}"
    echo "VULN_LOW=${low}"
    echo "VULN_UNRATED=${unrated}"
    echo "VULN_TOTAL=${vuln_total}"
    # A key that is present but null was not gathered; do not print it as 0.
    not_gathered() { echo "$audit_json" | jq -e --arg k "$1" 'has($k) and .[$k] == null' >/dev/null; }
    if not_gathered outdated; then behind=unknown; fi
    if not_gathered licenses; then license_flagged=unknown; fi
    echo "OUTDATED_COUNT=${behind}"
    echo "LICENSE_ISSUES=${license_flagged}"
  fi
fi

if [ "$verbose_mode" = true ]; then
  echo "HOME_DIR=${home_dir}"
  echo "PROJECT_DIR=${project_dir}"
fi

echo "STATUS=${audit_status}"
echo "ISSUE_COUNT=${audit_issue_count}"
if [ -n "$issues_list" ]; then
  echo "ISSUES:"
  echo -e "$issues_list" | sed '/^$/d'
fi
echo "=== END CODE DEP AUDIT ==="

[ "$audit_status" = "ERROR" ] && exit 1
exit 0
