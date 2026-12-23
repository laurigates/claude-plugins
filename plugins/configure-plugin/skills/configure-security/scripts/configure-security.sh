#!/usr/bin/env bash
# Detect security-scanning posture for a project.
# Scans --project-dir for language/tool signals and the three security layers
# (dependency automation / SAST / secret detection) plus a SECURITY.md policy,
# emitting a structured presence matrix. Generative steps (writing workflows /
# SECURITY.md) stay with the model.
# Usage: bash configure-security.sh --home-dir <path> --project-dir <path>

set -uo pipefail

home_dir=""
project_dir=""

while [ $# -gt 0 ]; do
  case "$1" in
    --home-dir) home_dir="$2"; shift 2 ;;
    --project-dir) project_dir="$2"; shift 2 ;;
    *) shift ;;
  esac
done

: "${home_dir:=$HOME}"
: "${project_dir:=$(pwd)}"

echo "=== CONFIGURE SECURITY ==="

sec_issue_count=0
sec_status="OK"
sec_issues_list=""

add_issue() {
  # severity type message
  sec_issues_list="${sec_issues_list}  - SEVERITY=$1 TYPE=$2 MSG=$3\n"
  sec_issue_count=$((sec_issue_count + 1))
  if [ "$1" = "ERROR" ]; then
    sec_status="ERROR"
  elif [ "$1" = "WARN" ] && [ "$sec_status" = "OK" ]; then
    sec_status="WARN"
  fi
}

exists_file() { [ -f "$1" ] && echo "true" || echo "false"; }

# -----------------------------------------------------------------------------
# Language / package-manager detection (package-file globs)
# -----------------------------------------------------------------------------
lang_js=$(exists_file "${project_dir}/package.json")
lang_python=$(exists_file "${project_dir}/pyproject.toml")
lang_rust=$(exists_file "${project_dir}/Cargo.toml")
lang_go=$(exists_file "${project_dir}/go.mod")

echo "LANG_JS=${lang_js}"
echo "LANG_PYTHON=${lang_python}"
echo "LANG_RUST=${lang_rust}"
echo "LANG_GO=${lang_go}"

detected_langs=0
for v in "$lang_js" "$lang_python" "$lang_rust" "$lang_go"; do
  [ "$v" = "true" ] && detected_langs=$((detected_langs + 1))
done
echo "DETECTED_LANGUAGES=${detected_langs}"

# -----------------------------------------------------------------------------
# Layer 1: dependency automation — Renovate OR Dependabot
#
# The two are alternatives, not complements: both open dependency-update PRs and
# both rewrite lockfiles, so installing a second bot on a repo that already runs
# one makes them race each other (issue #2495). Detect the incumbent and treat
# the layer as satisfied when EITHER is configured.
# -----------------------------------------------------------------------------
dependabot=false
if [ -f "${project_dir}/.github/dependabot.yml" ] || [ -f "${project_dir}/.github/dependabot.yaml" ]; then
  dependabot=true
fi
echo "DEPENDABOT=${dependabot}"

# Renovate reads the first config file it finds from this set, plus a top-level
# "renovate" key in package.json.
renovate=false
for renovate_cfg in \
  "${project_dir}/renovate.json" \
  "${project_dir}/renovate.json5" \
  "${project_dir}/.renovaterc" \
  "${project_dir}/.renovaterc.json" \
  "${project_dir}/.renovaterc.json5" \
  "${project_dir}/.github/renovate.json" \
  "${project_dir}/.github/renovate.json5" \
  "${project_dir}/.gitlab/renovate.json"; do
  if [ -f "$renovate_cfg" ]; then
    renovate=true
    break
  fi
done

# package.json "renovate" key. This must be the TOP-LEVEL key, not any mention
# of the word: a naive `grep renovate package.json` also matches a devDependency
# on the renovate CLI, or a script name. jq answers this exactly; without jq,
# fall back to an anchored key match (which can still be fooled by a nested
# "renovate": key, so jq is strongly preferred).
if [ "$renovate" = "false" ] && [ "$lang_js" = "true" ]; then
  if command -v jq >/dev/null 2>&1; then
    if jq -e 'type == "object" and has("renovate")' "${project_dir}/package.json" >/dev/null 2>&1; then
      renovate=true
    fi
  elif grep -Eq '^[[:space:]]*"renovate"[[:space:]]*:' "${project_dir}/package.json" 2>/dev/null; then
    renovate=true
  fi
fi
echo "RENOVATE=${renovate}"

# Layer verdict: either tool satisfies dependency automation.
dep_automation=false
if [ "$dependabot" = "true" ] || [ "$renovate" = "true" ]; then
  dep_automation=true
fi
echo "DEPENDENCY_AUTOMATION=${dep_automation}"

# -----------------------------------------------------------------------------
# Layer 2: SAST — CodeQL (workflow file under .github/workflows)
# -----------------------------------------------------------------------------
codeql=false
workflows_dir="${project_dir}/.github/workflows"
if [ -d "$workflows_dir" ]; then
  for wf in "$workflows_dir"/codeql*.yml "$workflows_dir"/codeql*.yaml; do
    [ -f "$wf" ] && { codeql=true; break; }
  done
  # Also catch a CodeQL action referenced inside any workflow file.
  if [ "$codeql" = false ]; then
    for wf in "$workflows_dir"/*.yml "$workflows_dir"/*.yaml; do
      [ -f "$wf" ] || continue
      if grep -q "github/codeql-action" "$wf" 2>/dev/null; then
        codeql=true
        break
      fi
    done
  fi
fi
echo "CODEQL=${codeql}"

# -----------------------------------------------------------------------------
# CodeQL availability (issue #2498)
#
# A missing CodeQL workflow is only a GAP where CodeQL can actually run. On a
# private repository without GitHub code security, every `github/codeql-action/*`
# step fails with HTTP 403, so recommending the workflow produces something whose
# only fix is deleting it again. Probe availability before choosing the severity
# of a missing SAST layer.
#
# The probe is deliberately narrow:
#   * it runs ONLY when no CodeQL workflow was found — the sole case where the
#     answer changes the report — so a configured repo pays no network call;
#   * it is skipped entirely with no git remote, a non-GitHub remote, no `gh`, or
#     CONFIGURE_SECURITY_NO_GHAS_PROBE set. Every skip reports `unknown`, never a
#     fabricated verdict;
#   * `unknown` falls back to today's WARN, so an offline, unauthenticated, or
#     rate-limited run is never WORSE than it was before the probe existed.
#
# CODEQL_AVAILABLE=yes|no|unknown and CODEQL_AVAILABILITY_REASON=<token> are both
# emitted unconditionally: a key that appears in only one branch is
# indistinguishable from a key nobody emitted.
# -----------------------------------------------------------------------------
codeql_available="unknown"
codeql_reason="not-probed"

gh_probe_timeout="${CONFIGURE_SECURITY_GH_TIMEOUT:-8}"
case "$gh_probe_timeout" in
  ''|*[!0-9]*) gh_probe_timeout=8 ;;
esac

probe_codeql_availability() {
  # Sets codeql_available / codeql_reason. Always returns 0 and never writes to
  # stderr — a failed probe degrades to "unknown"; it does not fail the check.
  if [ -n "${CONFIGURE_SECURITY_NO_GHAS_PROBE:-}" ]; then
    codeql_reason="opt-out"
    return 0
  fi

  # Local, offline preconditions first, so a repo that cannot be probed costs no
  # subprocess at all.
  local remote_url
  remote_url=$(git -C "$project_dir" config --get remote.origin.url 2>/dev/null || true)
  if [ -z "$remote_url" ]; then
    codeql_reason="no-remote"
    return 0
  fi
  case "$remote_url" in
    *github*) : ;;
    *) codeql_reason="not-github"; return 0 ;;
  esac

  if ! command -v gh >/dev/null 2>&1; then
    codeql_reason="gh-missing"
    return 0
  fi

  local out_file err_file
  out_file=$(mktemp) || { codeql_reason="mktemp-failed"; return 0; }
  err_file=$(mktemp) || { rm -f "$out_file"; codeql_reason="mktemp-failed"; return 0; }

  # `gh api` expands {owner}/{repo} from the repository of the current directory,
  # and --jq runs gh's embedded jq, so no local jq is required. GitHub renamed
  # security_and_analysis.advanced_security to .code_security; read either.
  # `.private` is projected with tostring rather than `//` — jq's `//` treats
  # `false` as null-ish, so `.private // ""` would erase exactly the public-repo
  # case this probe exists to detect.
  local gh_pid wd_pid rc
  ( cd "$project_dir" && gh api 'repos/{owner}/{repo}' --jq \
      '[(.private | tostring), (.security_and_analysis.code_security.status // .security_and_analysis.advanced_security.status // "")] | join(" ")' \
  ) >"$out_file" 2>"$err_file" &
  gh_pid=$!
  # A watchdog rather than timeout(1): timeout is GNU coreutils and absent from a
  # stock macOS (.claude/rules/shell-scripting.md).
  ( sleep "$gh_probe_timeout"; kill -TERM "$gh_pid" ) >/dev/null 2>&1 &
  wd_pid=$!
  wait "$gh_pid"
  rc=$?
  kill -TERM "$wd_pid" >/dev/null 2>&1
  wait "$wd_pid" >/dev/null 2>&1

  if [ "$rc" -eq 0 ]; then
    local is_private ghas_status
    is_private=$(awk 'NR==1{print $1}' "$out_file")
    ghas_status=$(awk 'NR==1{print $2}' "$out_file")
    rm -f "$out_file" "$err_file"
    if [ "$is_private" = "false" ]; then
      # Code scanning is free on public repositories, so a missing workflow there
      # is a genuine gap regardless of the plan tier.
      codeql_available="yes"
      codeql_reason="public-repo"
      return 0
    fi
    case "$ghas_status" in
      enabled)  codeql_available="yes"; codeql_reason="code-security-enabled" ;;
      disabled) codeql_available="no";  codeql_reason="code-security-disabled" ;;
      "")       codeql_reason="status-field-absent" ;;
      *)        codeql_reason="status-unrecognised" ;;
    esac
    return 0
  fi

  # Classify the failure so the report says WHY it could not answer. Matching uses
  # a here-string, never `printf | grep -q`: under pipefail a grep that matches and
  # closes the pipe early makes the pipeline report SIGPIPE (issue #1744/#2462).
  local api_err
  api_err=$(tr -d '\r' < "$err_file")
  rm -f "$out_file" "$err_file"
  if [ "$rc" -eq 143 ] || [ "$rc" -eq 137 ]; then
    codeql_reason="timeout"
  elif grep -qiE 'gh auth login|authentication|bad credentials|HTTP 401' <<<"$api_err"; then
    codeql_reason="gh-unauthenticated"
  elif grep -qiE 'HTTP 404|not found' <<<"$api_err"; then
    codeql_reason="repo-not-found"
  else
    codeql_reason="api-error"
  fi
  return 0
}

if [ "$codeql" = "false" ]; then
  probe_codeql_availability
fi
echo "CODEQL_AVAILABLE=${codeql_available}"
echo "CODEQL_AVAILABILITY_REASON=${codeql_reason}"

# -----------------------------------------------------------------------------
# Layer 3: secret detection — gitleaks config + pre-commit hook reference
# -----------------------------------------------------------------------------
gitleaks_config=$(exists_file "${project_dir}/.gitleaks.toml")
echo "GITLEAKS_CONFIG=${gitleaks_config}"

# Which rules the config loads. A present .gitleaks.toml is not a configured
# layer: gitleaks loads rules ONLY from [[rules]] tables and from [extend]
# (`useDefault = true`, or `path = <another config>`), so a file holding just an
# [allowlist] / [[allowlists]] loads ZERO rules. gitleaks auto-discovers
# .gitleaks.toml in the scanned directory, so the pre-commit hook and
# gitleaks-action then report "no leaks found" on every run. Four portfolio repos
# shipped that shape (PR #3197). This mirrors gitleaks' own config
# translation: keys in any case and bare or quoted (["extend"],
# 'extend'."useDefault"), as viper reads them; useDefault decoded weakly, as
# viper does (true, a string strconv.ParseBool reads as true, or a non-zero
# decimal number). It does not follow an [extend] path.
#   default     -> [extend] useDefault = true (the built-in ruleset)
#   extend-path -> [extend] path = "<file>" (rules come from that file)
#   custom      -> own [[rules]] only
#   none        -> the file loads no rules at all
#   absent      -> no .gitleaks.toml
gitleaks_rule_source() {
  awk '
    # A key or table name, bare or in either quote style.
    function k(key_name) { return "[\"\047]?" key_name "[\"\047]?" }
    # Whether the text after "useDefault =" (original case) is a value gitleaks
    # 8.30.1 decodes as true. Hex/octal/binary, inf, nan and triple-quoted
    # strings are not recognised (references/detection-output.md).
    function truthy(val,   mant) {
      sub(/[,}#].*$/, "", val); sub(/^[[:space:]]+/, "", val); sub(/[[:space:]]+$/, "", val)
      if (val == "true" || val ~ /^("(true|True|TRUE|t|T|1)"|\047(true|True|TRUE|t|T|1)\047)$/) return 1
      val = tolower(val)
      if (val !~ /^[-+]?[0-9][0-9_]*(\.[0-9][0-9_]*)?(e[-+]?[0-9][0-9_]*)?$/) return 0
      mant = val; sub(/e.*$/, "", mant)
      return (mant ~ /[1-9]/)
    }
    BEGIN { ws = "[[:space:]]*"; section = ""; in_ml = 0; dflt = 0; xpath = 0; custom = 0 }
    {
      line = tolower($0)
      # Skip the body of a multi-line string, so a regex that happens to contain
      # "[extend]" or "usedefault = true" is never read as config.
      quotes = gsub(/\047\047\047|"""/, "&", line)
      if (in_ml) { if (quotes % 2 == 1) in_ml = 0; next }
      if (quotes % 2 == 1) in_ml = 1
      if (line ~ /^[[:space:]]*(#|$)/) next
      # A header ends its line (bar a comment), so an array element such as
      # ["extend"], inside a multi-line value cannot pass for one.
      if (line ~ ("^" ws "\\[\\[" ws k("rules") ws "\\]\\]" ws "(#|$)")) { custom = 1; section = "rules"; next }
      if (line ~ ("^" ws "\\[" ws k("extend") ws "\\]" ws "(#|$)")) { section = "extend"; next }
      if (line ~ /^[[:space:]]*\[/) { section = "other"; next }
      # Keys count inside [extend], or at the root as a dotted extend.<key>.
      if (section != "extend" && section != "") next
      prefix = (section == "") ? k("extend") ws "\\." ws : ""
      # tolower keeps the length, so RSTART/RLENGTH index $0 as well.
      if (match(line, "^" ws prefix k("usedefault") ws "=") && truthy(substr($0, RSTART + RLENGTH))) dflt = 1
      if (line ~ ("^" ws prefix k("path") ws "=" ws "(\"[^\"]+\"|\047[^\047]+\047)")) xpath = 1
      # Root-level inline table: extend = { useDefault = true } / { path = "..." }
      if (section == "" && line ~ ("^" ws k("extend") ws "=" ws "\\{")) {
        if (match(line, k("usedefault") ws "=") && truthy(substr($0, RSTART + RLENGTH))) dflt = 1
        if (line ~ (k("path") ws "=" ws "(\"[^\"]+\"|\047[^\047]+\047)")) xpath = 1
      }
    }
    END {
      if (dflt) print "default"
      else if (xpath) print "extend-path"
      else if (custom) print "custom"
      else print "none"
    }
  ' "$1"
}

gitleaks_rules="absent"
if [ "$gitleaks_config" = "true" ]; then
  gitleaks_rules=$(gitleaks_rule_source "${project_dir}/.gitleaks.toml")
  [ -n "$gitleaks_rules" ] || gitleaks_rules="none"
fi
echo "GITLEAKS_RULES=${gitleaks_rules}"

precommit_config=$(exists_file "${project_dir}/.pre-commit-config.yaml")
echo "PRE_COMMIT_CONFIG=${precommit_config}"

precommit_gitleaks=false
if [ "$precommit_config" = "true" ]; then
  if grep -q "gitleaks" "${project_dir}/.pre-commit-config.yaml" 2>/dev/null; then
    precommit_gitleaks=true
  fi
fi
echo "PRE_COMMIT_GITLEAKS=${precommit_gitleaks}"

# -----------------------------------------------------------------------------
# Security policy
# -----------------------------------------------------------------------------
# GitHub reads a repo's own policy from SECURITY.md, .github/SECURITY.md or
# docs/SECURITY.md, and falls back to the owner's public `.github` repository
# (an owner-level default community health file). The local files are checked
# first; only when none exists does one `gh repo view` ask GitHub whether a
# policy applies, so a repo with its own file pays no network call (#3989).
#
# SECURITY_POLICY_SOURCE=repo|owner-default|none|unknown. `none` covers a
# GitHub answer of no policy and a repo with no GitHub remote (no owner default
# can apply). `unknown` (no gh, opt-out, API failure) keeps the WARN and says the
# owner default was not checked: the probe can only remove a false positive,
# never hide a real gap.
# CONFIGURE_SECURITY_NO_GHAS_PROBE or CONFIGURE_SECURITY_NO_POLICY_PROBE skips it.
security_policy="false"
security_policy_source="none"
for policy_path in SECURITY.md .github/SECURITY.md docs/SECURITY.md; do
  if [ -f "${project_dir}/${policy_path}" ]; then
    security_policy="true"
    security_policy_source="repo"
    break
  fi
done

probe_owner_security_policy() {
  # Sets security_policy / security_policy_source. Always returns 0, never
  # writes to stderr.
  if [ -n "${CONFIGURE_SECURITY_NO_GHAS_PROBE:-}" ] || [ -n "${CONFIGURE_SECURITY_NO_POLICY_PROBE:-}" ]; then
    security_policy_source="unknown"; return 0
  fi
  local remote_url
  remote_url=$(git -C "$project_dir" config --get remote.origin.url 2>/dev/null || true)
  case "$remote_url" in
    *github*) : ;;
    *) return 0 ;;
  esac
  command -v gh >/dev/null 2>&1 || { security_policy_source="unknown"; return 0; }

  local out_file gh_pid wd_pid rc policy_url
  out_file=$(mktemp) || { security_policy_source="unknown"; return 0; }
  ( cd "$project_dir" && gh repo view --json securityPolicyUrl --jq '.securityPolicyUrl // ""' ) \
    >"$out_file" 2>/dev/null &
  gh_pid=$!
  ( sleep "$gh_probe_timeout"; kill -TERM "$gh_pid" ) >/dev/null 2>&1 &
  wd_pid=$!
  wait "$gh_pid"
  rc=$?
  kill -TERM "$wd_pid" >/dev/null 2>&1
  wait "$wd_pid" >/dev/null 2>&1
  policy_url=$(awk 'NR==1{print $1}' "$out_file")
  rm -f "$out_file"
  if [ "$rc" -ne 0 ]; then
    security_policy_source="unknown"
  elif [ -n "$policy_url" ] && [ "$policy_url" != "null" ]; then
    security_policy="true"
    security_policy_source="owner-default"
  fi
  return 0
}

[ "$security_policy" = "false" ] && probe_owner_security_policy
echo "SECURITY_POLICY=${security_policy}"
echo "SECURITY_POLICY_SOURCE=${security_policy_source}"

# -----------------------------------------------------------------------------
# Workflow action-name grep: which security workflow actions are referenced
# -----------------------------------------------------------------------------
trufflehog=false
dep_review=false
if [ -d "$workflows_dir" ]; then
  for wf in "$workflows_dir"/*.yml "$workflows_dir"/*.yaml; do
    [ -f "$wf" ] || continue
    grep -q "trufflehog" "$wf" 2>/dev/null && trufflehog=true
    grep -q "dependency-review-action" "$wf" 2>/dev/null && dep_review=true
  done
fi
echo "TRUFFLEHOG=${trufflehog}"
echo "DEPENDENCY_REVIEW=${dep_review}"

# -----------------------------------------------------------------------------
# Presence-matrix rollup
# -----------------------------------------------------------------------------
present_layers=0
[ "$dep_automation" = "true" ] && present_layers=$((present_layers + 1))
[ "$codeql" = "true" ] && present_layers=$((present_layers + 1))
# A config that loads no rules scans nothing, so it does not count as the layer.
# With no .gitleaks.toml, a gitleaks pre-commit hook runs gitleaks' built-in
# rules — the same set `[extend] useDefault = true` loads — so it is active
# secret detection (#3989). An inert config (`none`) still does not count: the
# hook auto-discovers it and scans with zero rules.
case "$gitleaks_rules" in
  default|extend-path|custom) present_layers=$((present_layers + 1)) ;;
  absent) [ "$precommit_gitleaks" = "true" ] && present_layers=$((present_layers + 1)) ;;
esac
echo "SECURITY_LAYERS_PRESENT=${present_layers}"

# Advisory issues — informational, drive STATUS to WARN.
[ "$dep_automation" = "false" ] && add_issue "WARN" "missing_dependency_automation" "no dependency automation (Renovate or Dependabot)"
# SAST: severity is gated on whether CodeQL can run here at all (issue #2498).
# `no` downgrades to INFO and states the cause; `yes` and `unknown` keep the WARN
# so the pre-probe behaviour is the floor, not the ceiling.
if [ "$codeql" = "false" ]; then
  if [ "$codeql_available" = "no" ]; then
    # The API reports whether code security is enabled HERE, not whether the org
    # is licensed for it, so the message names the repo's state and both
    # remediations rather than asserting a plan tier it cannot see.
    add_issue "INFO" "sast_unavailable" \
      "GitHub code security is not enabled for this repository (${codeql_reason}), so a CodeQL workflow would fail with HTTP 403 on every run — enable code scanning in the repository's security settings where the plan allows it, otherwise use a SARIF-free scanner (standalone Trivy, dependency alerts)"
  else
    add_issue "WARN" "missing_sast" \
      "no CodeQL workflow or codeql-action reference (CodeQL availability: ${codeql_available}, ${codeql_reason})"
  fi
fi
[ "$gitleaks_config" = "false" ] && [ "$precommit_gitleaks" = "false" ] \
  && add_issue "WARN" "missing_secret_detection" "no gitleaks pre-commit hook and no .gitleaks.toml secret-scanning config"
[ "$gitleaks_rules" = "none" ] && add_issue "WARN" "inert_secret_detection" \
  ".gitleaks.toml loads zero rules (no [extend] useDefault = true and no [[rules]]), so every gitleaks scan that reads it reports no leaks — add [extend] useDefault = true above the [allowlist]"
if [ "$security_policy" = "false" ]; then
  if [ "$security_policy_source" = "unknown" ]; then
    add_issue "WARN" "missing_security_policy" "no SECURITY.md policy in the repo (an owner-level default in <owner>/.github was not checked)"
  else
    add_issue "WARN" "missing_security_policy" "no SECURITY.md policy"
  fi
fi

echo "STATUS=${sec_status}"
echo "ISSUE_COUNT=${sec_issue_count}"
if [ -n "$sec_issues_list" ]; then
  echo "ISSUES:"
  echo -e "$sec_issues_list" | sed '/^$/d'
fi
echo "=== END CONFIGURE SECURITY ==="

[ "$sec_status" = "ERROR" ] && exit 1
exit 0
