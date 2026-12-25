#!/usr/bin/env bash
# shellcheck disable=SC2016  # jq expressions use $ for variable references, not shell expansion
set -euo pipefail

# Plugin compliance checker - validates plugin structure and metadata
# Usage: ./scripts/plugin-compliance-check.sh [--license-only] [plugin1 plugin2 ...]
# If no plugins are named, auto-detects all plugins/*-plugin directories
#
# --license-only (#2699): run ONLY the license/author/repository (#2772) metadata predicates over
# each plugin.json and its marketplace.json entry, print the structured
# === LICENSE === block, and exit 1 on any finding. This is the mode CI gates
# on: the full run is advisory in plugin-pr-checks.yml (`|| true`, posted as a
# PR comment) and takes minutes over every plugin, while this takes seconds.

# Change to repository root
cd "$(dirname "$0")/.." || exit 1

LICENSE_ONLY=false
if [ "${1:-}" = "--license-only" ]; then
  LICENSE_ONLY=true
  shift
fi

# Auto-detect plugins if no args provided
if [ $# -eq 0 ]; then
  PLUGINS=()
  while IFS= read -r -d '' dir; do
    PLUGINS+=("$(basename "$dir")")
  done < <(find . -mindepth 2 -maxdepth 2 -type d -path './plugins/*-plugin' -not -name '.claude-plugin' -print0 | sort -z)
else
  # A bare name (`git-plugin`) or its repo path (`plugins/git-plugin/`).
  PLUGINS=()
  for arg in "$@"; do
    arg="${arg%/}"
    PLUGINS+=("${arg#plugins/}")
  done
fi

if [ ${#PLUGINS[@]} -eq 0 ]; then
  echo "No plugins found"
  exit 0
fi

# plugin_dir <name> -> its directory. A value with a slash is a path already
# (the self-tests pass fixture directories).
plugin_dir() {
  case "$1" in
    */*) printf '%s\n' "$1" ;;
    *) printf 'plugins/%s\n' "$1" ;;
  esac
}

# Status tracking
issues=()
recommendations=()
overall_failed=false

# Results arrays (parallel indexed with PLUGINS)
results_json=()
results_frontmatter=()
results_body=()
results_marketplace=()
results_release=()
results_bash=()
results_desc=()
results_when_to_use=()
results_size=()
results_overall=()

# Helper: extract YAML frontmatter field
extract_field() {
  local file="$1"
  local field="$2"
  head -50 "$file" 2>/dev/null | grep -m1 "^${field}:" | sed 's/^[^:]*:[[:space:]]*//' | tr -d '\r' || echo ""
}

# Convert status code to symbol
to_symbol() {
  case $1 in
    0) echo "✅" ;;
    1) echo "⚠️" ;;
    *) echo "❌" ;;
  esac
}

# License allowlist (#2699). Every plugin ships under the repo-root MIT
# LICENSE, so per-plugin LICENSE files are deliberately not required — this is
# a metadata check over plugin.json and marketplace.json only.
ALLOWED_LICENSES=("MIT")

# License/author findings (#2698/#2699), consumed by emit_license_report.
license_rows=()
manifests_checked=0
entries_checked=0
missing_license=0
disallowed_license=0
missing_author=0
missing_repository=0

# check_license_fields <plugin> <surface> <label> <json>
#   surface: plugin.json | marketplace.json (the structured SURFACE= value)
#   label:   prefix for the human-readable ❌ line
# Every manifest and every marketplace entry must declare a `license` from
# ALLOWED_LICENSES, an `author.name`, and a `repository` (#2772). Both manifest
# schemas define `license` as an SPDX string, `author` as an object with a
# required `name`, and `repository` as a string, so a non-string license or
# repository, or a bare-string author, counts as missing. `homepage` is
# deliberately not required: for a single-repo marketplace it would repeat the
# repository URL (decision recorded on #2772, 2026-11-01). Each defect is a
# blocking ❌ issue plus a structured row; returns 2 on any defect, else 0.
check_license_fields() {
  local plugin="$1" surface="$2" label="$3" json="$4"
  local license author_name repository allowed a status=0 is_allowed=false
  allowed=$(IFS=,; echo "${ALLOWED_LICENSES[*]}")

  if [ "$surface" = "plugin.json" ]; then
    manifests_checked=$((manifests_checked + 1))
  else
    entries_checked=$((entries_checked + 1))
  fi

  license=$(jq -r '(.license | strings) // ""' <<<"$json" 2>/dev/null || echo "")
  author_name=$(jq -r '(.author | objects | .name | strings) // ""' <<<"$json" 2>/dev/null || echo "")
  repository=$(jq -r '(.repository | strings) // ""' <<<"$json" 2>/dev/null || echo "")

  for a in "${ALLOWED_LICENSES[@]}"; do
    if [ "$license" = "$a" ]; then
      is_allowed=true
    fi
  done

  if [ -z "$license" ]; then
    issues+=("❌ ${plugin}: ${label} missing 'license' (allowed: ${allowed})")
    license_rows+=("  - SEVERITY=ERROR TYPE=missing_license SURFACE=${surface} PLUGIN=${plugin}")
    missing_license=$((missing_license + 1))
    status=2
  elif ! $is_allowed; then
    issues+=("❌ ${plugin}: ${label} license '${license}' not in allowlist [${allowed}]")
    license_rows+=("  - SEVERITY=ERROR TYPE=disallowed_license SURFACE=${surface} PLUGIN=${plugin} LICENSE=${license}")
    disallowed_license=$((disallowed_license + 1))
    status=2
  fi

  if [ -z "$author_name" ]; then
    issues+=("❌ ${plugin}: ${label} missing 'author.name'")
    license_rows+=("  - SEVERITY=ERROR TYPE=missing_author SURFACE=${surface} PLUGIN=${plugin}")
    missing_author=$((missing_author + 1))
    status=2
  fi

  if [ -z "$repository" ]; then
    issues+=("❌ ${plugin}: ${label} missing 'repository'")
    license_rows+=("  - SEVERITY=ERROR TYPE=missing_repository SURFACE=${surface} PLUGIN=${plugin}")
    missing_repository=$((missing_repository + 1))
    status=2
  fi

  return "$status"
}

# Structured roll-up of the license/author findings
# (.claude/rules/structured-script-output.md).
emit_license_report() {
  local status=OK
  if [ ${#license_rows[@]} -gt 0 ]; then
    status=ERROR
  fi
  echo "=== LICENSE ==="
  echo "ALLOWED_LICENSES=$(IFS=,; echo "${ALLOWED_LICENSES[*]}")"
  echo "MANIFESTS_CHECKED=${manifests_checked}"
  echo "ENTRIES_CHECKED=${entries_checked}"
  echo "MISSING_LICENSE=${missing_license}"
  echo "DISALLOWED_LICENSE=${disallowed_license}"
  echo "MISSING_AUTHOR=${missing_author}"
  echo "MISSING_REPOSITORY=${missing_repository}"
  echo "STATUS=${status}"
  echo "ISSUE_COUNT=${#license_rows[@]}"
  if [ ${#license_rows[@]} -gt 0 ]; then
    echo "ISSUES:"
    printf '%s\n' "${license_rows[@]}"
  fi
  echo "=== END LICENSE ==="
}

# Check 1: plugin.json required fields
check_plugin_json() {
  local plugin="$1"
  local json_file
  json_file="$(plugin_dir "$plugin")/.claude-plugin/plugin.json"

  if [ ! -f "$json_file" ]; then
    issues+=("❌ ${plugin}: Missing .claude-plugin/plugin.json")
    return 2
  fi

  local plugin_name
  plugin_name=$(jq -r '.name // ""' "$json_file" 2>/dev/null)

  if [ -z "$plugin_name" ]; then
    issues+=("❌ ${plugin}: plugin.json missing required 'name' field")
    return 2
  fi

  if [ "$plugin_name" != "$plugin" ]; then
    issues+=("❌ ${plugin}: plugin.json name '${plugin_name}' doesn't match directory '${plugin}'")
    return 2
  fi

  if ! grep -qE '^[a-z][a-z0-9-]*$' <<<"$plugin_name"; then
    issues+=("❌ ${plugin}: plugin.json name '${plugin_name}' not in kebab-case format")
    return 2
  fi

  local license_status=0
  check_license_fields "$plugin" "plugin.json" "plugin.json" "$(jq -c . "$json_file" 2>/dev/null || echo '{}')" || license_status=$?

  local missing_recommended=()
  local version description keywords
  version=$(jq -r '.version // ""' "$json_file" 2>/dev/null)
  description=$(jq -r '.description // ""' "$json_file" 2>/dev/null)
  keywords=$(jq -r '.keywords // [] | length' "$json_file" 2>/dev/null || echo "0")

  [ -z "$version" ] && missing_recommended+=("version")
  [ -z "$description" ] && missing_recommended+=("description")
  [ "$keywords" = "0" ] && missing_recommended+=("keywords")

  if [ ${#missing_recommended[@]} -gt 0 ]; then
    recommendations+=("⚠️ ${plugin}: plugin.json missing recommended fields: ${missing_recommended[*]}")
  fi

  if [ "$license_status" -ne 0 ]; then
    return 2
  fi
  if [ ${#missing_recommended[@]} -gt 0 ]; then
    return 1
  fi

  return 0
}

# Check 2: Skill frontmatter completeness
check_skill_frontmatter() {
  local plugin="$1"
  local skills_dir
  skills_dir="$(plugin_dir "$plugin")/skills"

  if [ ! -d "$skills_dir" ]; then
    return 0
  fi

  local skill_files=()
  while IFS= read -r -d '' f; do
    skill_files+=("$f")
  done < <(find "$skills_dir" -type f \( -iname "SKILL.md" -o -iname "skill.md" \) -print0 2>/dev/null)

  if [ ${#skill_files[@]} -eq 0 ]; then
    return 0
  fi

  local has_errors=false
  local has_warnings=false

  for skill_file in "${skill_files[@]}"; do
    local skill_name
    skill_name=$(basename "$(dirname "$skill_file")")

    local fm_name fm_description fm_allowed_tools
    fm_name=$(extract_field "$skill_file" "name")
    fm_description=$(extract_field "$skill_file" "description")
    fm_allowed_tools=$(extract_field "$skill_file" "allowed-tools")

    local missing_required=()
    [ -z "$fm_name" ] && missing_required+=("name")
    [ -z "$fm_description" ] && missing_required+=("description")
    [ -z "$fm_allowed_tools" ] && missing_required+=("allowed-tools")

    if [ ${#missing_required[@]} -gt 0 ]; then
      issues+=("❌ ${plugin}/${skill_name}: SKILL.md missing required fields: ${missing_required[*]}")
      has_errors=true
      continue
    fi

    # Detect an `:ask` suffix on an allowed-tools entry.
    # Regression: agentic-permissions.md documented `Bash(git push *):ask` as an
    # always-prompt tier; a 2026-11-25 probe showed the suffix is ignored and the
    # command runs unprompted (issue #3583).
    if grep -qE '\):ask' <<<"$fm_allowed_tools"; then
      issues+=("❌ ${plugin}/${skill_name}: allowed-tools has an ':ask' suffix, which Claude Code ignores (the command runs unprompted); use permissions.ask in settings.json instead (issue #3583)")
      has_errors=true
    fi

    local fm_model fm_created fm_modified fm_reviewed
    fm_model=$(extract_field "$skill_file" "model")
    fm_created=$(extract_field "$skill_file" "created")
    fm_modified=$(extract_field "$skill_file" "modified")
    fm_reviewed=$(extract_field "$skill_file" "reviewed")

    local missing_recommended=()
    # Note: `model` may be set to `opus` or `sonnet` at the extremes, and to
    # `haiku` only within the limits checked below. See
    # .claude/rules/skill-development.md ("Model Selection") for policy.
    [ -z "$fm_created" ] && missing_recommended+=("created")
    [ -z "$fm_modified" ] && missing_recommended+=("modified")
    [ -z "$fm_reviewed" ] && missing_recommended+=("reviewed")

    local fm_args fm_argument_hint
    fm_args=$(extract_field "$skill_file" "args")
    fm_argument_hint=$(extract_field "$skill_file" "argument-hint")

    if [ -n "$fm_args" ] && [ -z "$fm_argument_hint" ]; then
      missing_recommended+=("argument-hint (args present)")
    elif [ -z "$fm_args" ] && [ -n "$fm_argument_hint" ]; then
      missing_recommended+=("args (argument-hint present)")
    fi

    if [ ${#missing_recommended[@]} -gt 0 ]; then
      recommendations+=("⚠️ ${plugin}/${skill_name}: SKILL.md missing recommended fields: ${missing_recommended[*]}")
      has_warnings=true
    fi

    # model: haiku (Haiku 5.5 since Claude Code 2.1.293) is allowed only where
    # neither measured hazard applies — see .claude/rules/skill-development.md:
    #   1. Regression (#879/#881): a haiku skill's AskUserQuestion prompts came
    #      back empty. Never re-measured on Haiku 5.5, so the pair stays banned.
    #   2. A skill's `model:` lasts for the rest of the TURN, so a skill only
    #      the model can load (user-invocable: false) hands whatever work loaded
    #      it to Haiku. With `context: fork` the override sets only the fork's
    #      model, so the leak does not apply there.
    #   3. Haiku 5.5 defaults to effort `medium`; the Model Selection table pairs
    #      `model: haiku` with an explicit effort, as check-workflow-js-model.sh
    #      requires for haiku workflow stages (PR #3019 review).
    if [ "$fm_model" = "haiku" ]; then
      local fm_user_invocable fm_context fm_effort
      fm_user_invocable=$(extract_field "$skill_file" "user-invocable")
      fm_context=$(extract_field "$skill_file" "context")
      fm_effort=$(extract_field "$skill_file" "effort")
      case "$fm_effort" in
        low|medium|high|xhigh|max) ;;
        *)
          issues+=("❌ ${plugin}/${skill_name}: model: haiku requires an explicit effort (low|medium|high|xhigh|max) — see skill-development.md Model Selection")
          has_errors=true
          ;;
      esac
      if grep -q 'AskUserQuestion' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: model: haiku with AskUserQuestion is disallowed — prompts came back empty on Haiku (#881), not re-measured on 5.5")
        has_errors=true
      fi
      if [ "$fm_user_invocable" = "false" ] && [ "$fm_context" != "fork" ]; then
        issues+=("❌ ${plugin}/${skill_name}: model: haiku on a user-invocable: false skill hands the rest of the loading turn to Haiku — use context: fork or leave model unset")
        has_errors=true
      fi
    fi

    # Regression: unquoted args:/argument-hint: values that contain `[ ... ]`
    # flow sequences or embedded colons break YAML parsing — `[a] [b]` raises
    # "expected block end, but found '['", and `<x> --foo "type(scope): bar"`
    # raises "mapping values are not allowed here". When YAML parsing fails,
    # Claude Code falls back to the file body for the description, and the
    # skill autocompletes under its namespace prefix instead of the short form
    # (16 skills affected before this fix). A single unquoted `[foo]` parses
    # but yields a list instead of a string, also wrong.
    # Regression: a duplicated top-level frontmatter key (e.g. two `modified:`
    # lines from a date-stamping script that appends instead of replacing).
    # PyYAML's safe_load silently keeps the LAST value, so the parse check below
    # cannot catch it — a SafeLoader subclass that rejects duplicates can.
    # Originally motivated by the rulesync (js-yaml) export aborting on it
    # (#2094 retired that export); the check stands on its own, because a
    # silently-dropped frontmatter value is a defect under any parser.
    local yaml_err
    # The closing `)` MUST sit AFTER the `PY` terminator, not on this line:
    # with `... <<'PY' 2>&1 || true)` bash treats the substitution as complete
    # before the heredoc body, warning "unterminated here-document" on every run.
    yaml_err=$(python3 - "$skill_file" 2>&1 <<'PY' || true
import sys, yaml
path = sys.argv[1]
with open(path) as fh:
    content = fh.read()
if not content.startswith('---'):
    sys.exit(0)
parts = content.split('---', 2)
if len(parts) < 3:
    sys.exit(0)

class DupKeyLoader(yaml.SafeLoader):
    pass

def _no_duplicates(loader, node, deep=False):
    seen = set()
    for key_node, _ in node.value:
        key = loader.construct_object(key_node, deep=deep)
        if key in seen:
            raise yaml.constructor.ConstructorError(
                None, None, f"duplicated mapping key: {key!r}", key_node.start_mark)
        seen.add(key)
    return yaml.SafeLoader.construct_mapping(loader, node, deep)

DupKeyLoader.add_constructor(
    yaml.resolver.BaseResolver.DEFAULT_MAPPING_TAG, _no_duplicates)

try:
    fm = yaml.load(parts[1], Loader=DupKeyLoader) or {}
except Exception as e:
    print(f"PARSE_ERROR: {str(e).splitlines()[0]}")
    sys.exit(0)
for field in ('args', 'argument-hint'):
    if field in fm and not isinstance(fm[field], str):
        print(f"WRONG_TYPE: {field} parses as {type(fm[field]).__name__}, not str — quote the value")
PY
)
    if [ -n "$yaml_err" ]; then
      while IFS= read -r line; do
        [ -z "$line" ] && continue
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md frontmatter ${line}")
      done <<< "$yaml_err"
      has_errors=true
    fi
  done

  if $has_errors; then
    return 2
  elif $has_warnings; then
    return 1
  fi

  return 0
}

# Check 3: Skill body integrity
# Regression: git-pr-feedback had 'name: fieldname' + '---' entries scattered in body,
# which render as accidental setext H2 headings in markdown (PR #799).
# Reads extract-md-elements.py `fence` + `fence_line` TSV rows on stdin and
# prints `<file>:<fence-start-line>` for each YAML fence whose top-level
# default_install_hook_types lists commit-msg (inline `[...]` or a `- item`
# block list) but which sets no top-level default_stages (issue #2824).
# `read -d ''` rather than a heredoc-fed `python3 -`: stdin carries the rows.
IFS= read -r -d '' PRECOMMIT_STAGES_PY <<'PY' || true
import re
import sys

fences = []
lines = {}
for raw in sys.stdin:
    parts = raw.rstrip("\n").split("\t")
    if parts[0] == "fence" and len(parts) >= 5:
        fences.append((parts[1], int(parts[2]), int(parts[3]), parts[4].strip().lower()))
    elif parts[0] == "fence_line" and len(parts) >= 4:
        lines.setdefault(parts[1], []).append((int(parts[2]), parts[4] if len(parts) > 4 else ""))

for path, start, end, lang in sorted(fences):
    if lang not in ("yaml", "yml"):
        continue
    body = [text for num, text in sorted(lines.get(path, [])) if start < num < end]
    hook_types = []
    has_stages = False
    for idx, text in enumerate(body):
        if re.match(r"default_stages\s*:", text):
            has_stages = True
        match = re.match(r"default_install_hook_types\s*:\s*(.*)$", text)
        if not match:
            continue
        rest = match.group(1).split("#", 1)[0].strip()
        if rest.startswith("["):
            hook_types += [item.strip() for item in rest.strip("[]").split(",")]
            continue
        for follow in body[idx + 1:]:
            item = re.match(r"\s+-\s*([^\s#]+)", follow)
            if not item:
                break
            hook_types.append(item.group(1))
    if "commit-msg" in hook_types and not has_stages:
        print(f"{path}:{start}")
PY

# Reads the same extract-md-elements.py `fence` + `fence_line` rows and parses
# each YAML fence the way GitHub Actions does. For every job step that uses
# anthropics/claude-code-action it prints `<file>:<fence-start>\t<kind>\t<job>`:
#   id-token         the job's (or workflow's) permissions lack `id-token: write`,
#                    which the action needs to fetch its token through OIDC; also
#                    checked on a job that calls a reusable Claude workflow
#                    (`uses: …/.github/workflows/*claude*`), whose caller must
#                    grant the called workflow's permissions
#   plugins-comment  a line of the `plugins:` input starts with '#'; inside a
#                    block scalar that is content, read as a plugin name
#   bot-guard        the workflow triggers on pull_request but the job has no
#                    `github.event.pull_request.user.type` guard and the step no
#                    `allowed_bots`; the action refuses Bot actors (issue #3726)
#   max-turns        the step's `claude_args` sets `--max-turns` below 50, the
#                    reusable review's default; `--max-turns 5` died with
#                    error_max_turns at num_turns 6 on nearly every PR (#3536)
#   owner-constant   a job calls `<x>/.github/.github/workflows/*claude*` with a
#                    fixed owner instead of the `<owner>` the skill probes (#3536)
# A fence that does not parse, or is not a workflow, is skipped (issue #3443).
IFS= read -r -d '' CLAUDE_WORKFLOW_TEMPLATE_PY <<'PY' || true
import re
import sys
import yaml

fences = []
lines = {}
for raw in sys.stdin:
    parts = raw.rstrip("\n").split("\t")
    if parts[0] == "fence" and len(parts) >= 5:
        fences.append((parts[1], int(parts[2]), int(parts[3]), parts[4].strip().lower()))
    elif parts[0] == "fence_line" and len(parts) >= 4:
        lines.setdefault(parts[1], []).append((int(parts[2]), "\t".join(parts[4:])))

for path, start, end, lang in sorted(fences):
    if lang not in ("yaml", "yml"):
        continue
    body = "\n".join(text for num, text in sorted(lines.get(path, [])) if start < num < end)
    try:
        doc = yaml.safe_load(body)
    except yaml.YAMLError:
        continue
    if not isinstance(doc, dict) or not isinstance(doc.get("jobs"), dict):
        continue
    # PyYAML (YAML 1.1) loads the bare key `on` as boolean True.
    triggers = doc.get("on", doc.get(True))
    on_pr = isinstance(triggers, (dict, list, str)) and any(
        t in ("pull_request", "pull_request_target")
        for t in ([triggers] if isinstance(triggers, str) else triggers)
    )
    for job_name, job in doc["jobs"].items():
        if not isinstance(job, dict):
            continue
        # A caller of a reusable Claude workflow must grant at least the called
        # workflow's permissions, id-token: write included, or GitHub rejects
        # the run at parse time. The reusable workflow owns the actor guard.
        called = str(job.get("uses", "")).lower()
        if ".github/workflows/" in called and "claude" in called:
            perms = job.get("permissions", doc.get("permissions"))
            if not (perms == "write-all" or (isinstance(perms, dict) and perms.get("id-token") == "write")):
                print(f"{path}:{start}\tid-token\t{job_name}")
            owner = re.match(r"([^/]+)/\.github/\.github/workflows/", called)
            if owner and owner.group(1) != "<owner>":
                print(f"{path}:{start}\towner-constant\t{job_name}")
        for step in job.get("steps") or []:
            if not isinstance(step, dict):
                continue
            if not str(step.get("uses", "")).startswith("anthropics/claude-code-action"):
                continue
            perms = job.get("permissions", doc.get("permissions"))
            if not (perms == "write-all" or (isinstance(perms, dict) and perms.get("id-token") == "write")):
                print(f"{path}:{start}\tid-token\t{job_name}")
            plugins = (step.get("with") or {}).get("plugins")
            if isinstance(plugins, str) and any(e.strip().startswith("#") for e in plugins.splitlines()):
                print(f"{path}:{start}\tplugins-comment\t{job_name}")
            if on_pr and "pull_request.user.type" not in str(job.get("if", "")) \
                    and "allowed_bots" not in (step.get("with") or {}):
                print(f"{path}:{start}\tbot-guard\t{job_name}")
            turns = re.search(r"--max-turns[ =](\d+)", str((step.get("with") or {}).get("claude_args", "")))
            if turns and int(turns.group(1)) < 50:
                print(f"{path}:{start}\tmax-turns\t{job_name}")
PY

check_skill_body() {
  local plugin="$1"
  local skills_dir
  skills_dir="$(plugin_dir "$plugin")/skills"

  if [ ! -d "$skills_dir" ]; then
    return 0
  fi

  local has_errors=false

  while IFS= read -r -d '' skill_file; do
    local skill_name
    skill_name=$(basename "$(dirname "$skill_file")")

    # The skill's whole prose: SKILL.md plus its sidecars (REFERENCE.md and the
    # references/*.md files the 2026-10 split moved content into). The DENYLIST
    # checks below ("must NOT contain X") read this, because a forbidden
    # instruction reaches the agent just the same from a sidecar, and the split
    # would otherwise carry it out of sight. The "must retain X" pins keep
    # reading SKILL.md alone: they pin text on the page the agent lands on.
    # `skill_corpus_text` is pre-read once, blockquote lines dropped, so each
    # denylist test is a here-string grep (no pipe for `grep -q` to SIGPIPE).
    local skill_corpus=() sidecar_md skill_corpus_text skill_corpus_unquoted
    skill_corpus=("$skill_file")
    for sidecar_md in "$(dirname "$skill_file")/REFERENCE.md" "$(dirname "$skill_file")"/references/*.md; do
      [ -f "$sidecar_md" ] && skill_corpus+=("$sidecar_md")
    done
    skill_corpus_text="$(cat "${skill_corpus[@]}")"
    skill_corpus_unquoted="$(grep -hvE '^[[:space:]]*>' "${skill_corpus[@]}" || true)"

    # `computer-use` is reserved on Macs with computer use on: a skill of that
    # name stops loading there (Claude Code 2.1.332, #3934, #3992). The
    # frontmatter `name:` is checked too, since it can override the directory.
    if [ "$skill_name" = "computer-use" ] \
      || awk '/^---$/ { fm++; next } fm == 1 && /^name:[[:space:]]*["'\'']?computer-use["'\'']?([[:space:]]+#.*|[[:space:]]*)$/ { hit = 1 } fm >= 2 { exit } END { exit !hit }' "$skill_file"; then
      issues+=("❌ ${plugin}/${skill_name}: 'computer-use' is a reserved skill name; Claude Code does not load a skill called that on Macs with computer use on. Rename it (#3934)")
      has_errors=true
    fi

    # Detect YAML-key lines immediately followed by '---' outside the frontmatter.
    # In CommonMark, "key: value\n---" creates a setext H2 heading — clearly unintended.
    # Use awk: skip the opening frontmatter block (first ---...--- pair), then flag hits.
    # Also skip content inside triple-backtick code fences to avoid false positives.
    local bad_lines
    bad_lines=$(awk '
      /^---$/ && fm_count < 2 { fm_count++; prev = ""; next }
      fm_count >= 2 {
        if (/^```/) { in_code = !in_code }
        if (!in_code && prev ~ /^[a-z][a-z-]*:/ && /^---$/) {
          print NR ": " prev
        }
        prev = $0
        next
      }
      { prev = $0 }
    ' "$skill_file")

    if [ -n "$bad_lines" ]; then
      while IFS= read -r hit; do
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md body has YAML-key+separator (accidental H2 heading) at line ${hit}")
      done <<< "$bad_lines"
      has_errors=true
    fi

    # references/ reachability (issue #2700). A skill split into references/
    # (.claude/rules/skill-quality.md § "references/ — a multi-file split for
    # large skills") reaches its detail only through links from SKILL.md or the
    # REFERENCE.md index, so a references/*.md that neither names is
    # unreachable; nothing ever loads it. Only this reverse direction lives
    # here. The forward direction (a `](references/<f>)` link naming a file that
    # does not exist) is owned by scripts/check-skill-xrefs.py, which resolves
    # every relative link in every skill .md, anchors included (issue #2952).
    local skill_dir ref_index ref_file ref_path
    skill_dir=$(dirname "$skill_file")
    ref_index=""
    [ -f "$skill_dir/REFERENCE.md" ] && ref_index="$skill_dir/REFERENCE.md"
    if [ -d "$skill_dir/references" ]; then
      while IFS= read -r -d '' ref_file; do
        ref_path="references/$(basename "$ref_file")"
        if ! grep -qF "$ref_path" "$skill_file" ${ref_index:+"$ref_index"}; then
          issues+=("❌ ${plugin}/${skill_name}: ${ref_path} is named from neither SKILL.md nor REFERENCE.md, so nothing loads it — link it or delete it (issue #2700)")
          has_errors=true
        fi
      done < <(find "$skill_dir/references" -maxdepth 1 -type f -name '*.md' -print0 2>/dev/null)
    fi

    # Regression: blueprint rule-writing skills must reference the configurable
    # output path (`generated_rules_path`) rather than hardcoding `.claude/rules/`.
    # See issue #1043: hardcoded paths collide with hand-authored rules in the
    # parent .claude/rules/ directory. blueprint-init writes the initial rules
    # (development.md / testing.md / document-management.md) and must honour the
    # same configurable path it offers in Step 4a (issue #1675).
    if [ "$skill_name" = "blueprint-generate-rules" ] || [ "$skill_name" = "blueprint-derive-rules" ] || [ "$skill_name" = "blueprint-init" ]; then
      if ! grep -q "generated_rules_path" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must reference 'generated_rules_path' to honour configurable output directory (issue #1043, #1675)")
        has_errors=true
      fi
    fi

    # Regression: blueprint-init Step 3 must gate the "migrate documents
    # (Recommended)" default on cross-reference density — when a doc is
    # referenced from OUTSIDE docs/, migration is expensive and the
    # unconditional recommendation is wrong (issue #1674). The semantic
    # invariant is that the cross-reference gating survives bulk edits.
    if [ "$skill_name" = "blueprint-init" ]; then
      if ! grep -q "referenced outside" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md Step 3 must gate the migrate-documents recommendation on cross-reference density ('referenced outside' docs/) (issue #1674)")
        has_errors=true
      fi
    fi

    # Regression: blueprint-autonomy-level3 (ADR-0020 level 3, issue #2005) is
    # the scaffold for the scheduled-pipeline + approved-WO-execution workflows.
    # Its load-bearing security/gating invariants must survive bulk edits: the
    # human-approval trigger label, the deterministic gate + untrusted-body
    # parser scripts, and the manifest execute gate. Dropping any silently
    # removes a safety rail (auto-execute without approval / without the level-3
    # gate / parsing the untrusted body unsafely).
    if [ "$skill_name" = "blueprint-autonomy-level3" ]; then
      for token in "work-order-approved" "blueprint-wo-guard.sh" "blueprint-wo-packet.sh" "auto_execute"; do
        if ! grep -q "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (ADR-0020 level-3 safety invariant, issue #2005)")
          has_errors=true
        fi
      done
    fi

    # Regression: configure-claude-plugins draws its two suffixes from different
    # sources (settings.json enabledPlugins: the extraKnownMarketplaces key; workflow
    # plugins: blocks: the marketplace `name`). Issue #1337: the template once used
    # different values (`claude-plugins` vs `laurigates-claude-plugins`) and a reader
    # copy-pasting between sections produced a non-functional config. The template now
    # sets the key equal to the name, so both read `@laurigates-claude-plugins`; a
    # different key also registers the marketplace a second time on machines that
    # already know it. Invariants: both sources stay annotated inline, and the
    # reference stanza never reintroduces the old key or suffix.
    # Regression: upstream-pr-contribution gave no workflow for templates that
    # forbid LLM-written PR text, so Claude declined to draft and handed the whole
    # description back to the user (issue #4056). Invariant: the skill keeps the
    # draft-then-hand-over guidance and the unticked-attestation instruction.
    if [ "$skill_name" = "upstream-pr-contribution" ] && [ "$plugin" = "git-plugin" ]; then
      for token in "Leave any attestation checkbox unticked" "gh pr create -R"; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (restricted-LLM-text template workflow, issue #4056)")
          has_errors=true
        fi
      done
    fi

    # Regression: mcp-server-authoring taught none of the server-side safety
    # patterns, so a server built from it gave a client no way to tell a lookup
    # from a delete and had no write gate of its own (issue #4060). Invariant:
    # the Shipping Checklist keeps the annotation item and the write-confirmation
    # item. Only `- [ ]` lines count: the same words in the steps are not a check
    # anyone ticks.
    if [ "$skill_name" = "mcp-server-authoring" ]; then
      local checklist_items
      checklist_items="$(grep -E '^- \[ \] ' "$skill_file" || true)"
      for token in 'ToolAnnotations' 'references/write-confirmation.md'; do
        if ! grep -qF -- "$token" <<< "$checklist_items"; then
          issues+=("❌ ${plugin}/${skill_name}: Shipping Checklist must retain an item naming '${token}' (tool annotations and write confirmation, issue #4060)")
          has_errors=true
        fi
      done
    fi

    if [ "$skill_name" = "configure-claude-plugins" ]; then
      # The annotations must both exist (proves the two forms are explained inline)
      if ! grep -q "extraKnownMarketplaces key" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must include inline note 'extraKnownMarketplaces key' near the enabledPlugins suffix (issue #1337)")
        has_errors=true
      fi
      if ! grep -q "marketplace .name. in marketplace.json" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must include inline note 'marketplace \`name\` in marketplace.json' near @laurigates-claude-plugins usage (issue #1337)")
        has_errors=true
      fi
      settings_ref="$(dirname "$skill_file")/references/settings-json.md"
      if grep -qE '"claude-plugins"[[:space:]]*:|@claude-plugins"' "$settings_ref"; then
        issues+=("❌ ${plugin}/${skill_name}: references/settings-json.md must key the marketplace as \"laurigates-claude-plugins\" (the marketplace name), not \"claude-plugins\" (issue #1337)")
        has_errors=true
      fi
      # Regression (#3318): the "Applying the repo baseline policy" table said
      # an existing value the floor does not name is kept, but not that the
      # floor's own values win, so a repo with `autoUpdate: false` or another
      # source kept it. It also gave no order, so stack plugins added before
      # the alias rename landed beside a legacy `x@<alias>` key (bypassing its
      # explicit false), and no rule for an alias/canonical collision.
      for token in "the floor's value wins" "Rename legacy aliases first" "keep the canonical key"; do
        if ! grep -qF -- "$token" "$settings_ref"; then
          issues+=("❌ ${plugin}/${skill_name}: references/settings-json.md must retain '${token}' (floor precedence and alias-rename order, #3318)")
          has_errors=true
        fi
      done
      # Regression (#3443): both workflow templates put a `# suffix matches…`
      # line inside `plugins: |`, which claude-code-action read as a plugin
      # name, and the review template lacked `id-token: write`, so its OIDC
      # token fetch failed. Each workflow fence is parsed as YAML.
      local ccp_hits ccp_hit ccp_where ccp_kind ccp_job
      if ! command -v uv >/dev/null 2>&1; then
        issues+=("❌ ${plugin}/${skill_name}: cannot verify the workflow templates — 'uv' is not on PATH (fence detection uses scripts/lib/extract-md-elements.py) (issue #3443)")
        has_errors=true
      elif ! ccp_hits=$(uv run --quiet scripts/lib/extract-md-elements.py --types fence,fence_line "${skill_corpus[@]}" 2>/dev/null \
                        | python3 -c "$CLAUDE_WORKFLOW_TEMPLATE_PY"); then
        issues+=("❌ ${plugin}/${skill_name}: workflow-template check failed to extract or parse YAML fences (issue #3443)")
        has_errors=true
      elif [ -n "$ccp_hits" ]; then
        while IFS=$'\t' read -r ccp_where ccp_kind ccp_job; do
          case "$ccp_kind" in
            id-token) ccp_hit="job '${ccp_job}' runs claude-code-action (directly or through a reusable workflow) without id-token: write in its permissions (the action fetches its token through OIDC) (issue #3443)" ;;
            bot-guard) ccp_hit="job '${ccp_job}' runs claude-code-action on pull_request with no guard against Bot-authored pull requests (add \`if: github.event.pull_request.user.type != 'Bot'\` or \`allowed_bots\`; the action refuses Bot actors) (issue #3726)" ;;
            max-turns) ccp_hit="job '${ccp_job}' sets claude-code-action --max-turns below 50 (the reusable review's default; --max-turns 5 died with error_max_turns at num_turns 6) (issue #3536)" ;;
            owner-constant) ccp_hit="job '${ccp_job}' calls a reusable Claude workflow that names a fixed owner; use the <owner> the skill probes (issue #3536)" ;;
            *) ccp_hit="job '${ccp_job}' has a '#' line inside its plugins: block scalar (content, not a YAML comment; read as a plugin name) (issue #3443)" ;;
          esac
          issues+=("❌ ${plugin}/${skill_name}: workflow fence at ${ccp_where}: ${ccp_hit}")
        done <<<"$ccp_hits"
        has_errors=true
      fi
      # Regression (#3536): the templates hard-coded one owner's reusable
      # workflows, so a repo outside that owner got a caller it cannot reach.
      # The skill probes `<owner>/.github` once and emits callers only when
      # the reusables are there. And the permissions baseline wrote broad
      # git/gh rules and an interpreter wildcard, which auto mode drops.
      local ccp_tpl ccp_rule
      ccp_tpl="$(dirname "$skill_file")/references/workflow-templates.md"
      if ! grep -qF 'repos/<owner>/.github/contents/.github/workflows' "$ccp_tpl"; then
        issues+=("❌ ${plugin}/${skill_name}: references/workflow-templates.md must probe repos/<owner>/.github/contents/.github/workflows to choose caller or inline (issue #3536)")
        has_errors=true
      fi
      # The package-manager wildcards were the epic's last leftover (#3869).
      for ccp_rule in 'Bash(git:*)' 'Bash(gh:*)' 'Bash(python3:*)' \
        'Bash(uv:*)' 'Bash(uvx:*)' 'Bash(npm:*)' 'Bash(pnpm:*)' 'Bash(bun:*)' 'Bash(cargo:*)'; do
        if grep -qF -- "$ccp_rule" "$skill_file" "$settings_ref"; then
          issues+=("❌ ${plugin}/${skill_name}: the permissions baseline lists broad permission '${ccp_rule}' (git, gh and package-manager wildcards grant every subcommand; auto mode drops interpreter wildcards); use narrow subcommand rules (issue #3536)")
          has_errors=true
        fi
      done
      # Regression (#3728): stack detection read the repo root only, so a
      # stack one directory down (a Rust service in `server/`) got no plugin
      # and the report said nothing. Root matches stay the only auto-selection;
      # one-level-down matches are reported as candidate stacks to opt in to.
      if ! grep -qF 'matches the repo root' "$skill_file" || ! grep -qF 'candidate stack' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md Step 2 must report one-level-down stack matches as candidate stacks and auto-select root matches only (issue #3728)")
        has_errors=true
      fi
      if ! grep -qF 'Candidate stacks' "$(dirname "$skill_file")/references/report-template.md"; then
        issues+=("❌ ${plugin}/${skill_name}: references/report-template.md must carry a 'Candidate stacks' line for one-level-down matches (issue #3728)")
        has_errors=true
      fi
    fi

    # Regression: configure-mcp's REFERENCE.md says a `pal` entry in a
    # non-policy form (bare `pal-mcp-server`, `uvx --from git+…`, no `@latest`,
    # a `$VAR` env value) is replaced by the policy entry, but the SKILL.md
    # procedure stopped when every requested server was merely present and
    # preserved existing entries, so /configure:mcp never fixed a legacy PAL
    # entry (#3318). Invariants: the stop condition is qualified by
    # normalization, the merge keeps extra env keys, and the unqualified stop
    # sentence does not come back.
    if [ "$skill_name" = "configure-mcp" ]; then
      for token in "none needs normalization" "extra \`env\` keys"; do
        if ! grep -qF -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (a non-policy-form pal entry is normalized, not skipped as installed; #3318)")
          has_errors=true
        fi
      done
      if grep -qF 'If all requested servers are already installed, report "All servers already configured" and stop.' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md stops on 'already installed' without checking pal's policy form (#3318)")
        has_errors=true
      fi
    fi

    # Regression: configure-release-please bootstrapped a missing manifest at
    # `0.0.0` and REFERENCE.md called that a harmless placeholder. With no
    # release tag, release-please ignores the manifest and falls back to its
    # default initial version, so the first release PR proposed 1.0.0 for a
    # 0.x project (#3301). Invariants: the manifest bootstrap step and the
    # manifest template both name `initial-version`, the audit flags the
    # untagged 0.0.0 case, and the placeholder sentence does not come back.
    if [ "$skill_name" = "configure-release-please" ]; then
      rp_ref="$(dirname "$skill_file")/REFERENCE.md"
      if ! grep -E '\*\*Missing manifest\*\*' "$skill_file" | grep -qF 'initial-version'; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md 'Missing manifest' fix must set 'initial-version' (an untagged 0.0.0 manifest releases 1.0.0; #3301)")
        has_errors=true
      fi
      if ! grep -qF 'no release tag' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md manifest audit must flag a 0.0.0 manifest with no release tag and no initial-version (#3301)")
        has_errors=true
      fi
      if ! grep -qF '"initial-version"' "$rp_ref"; then
        issues+=("❌ ${plugin}/${skill_name}: REFERENCE.md manifest template must pair 0.0.0 with \"initial-version\" in the config (#3301)")
        has_errors=true
      fi
      if grep -qF 'is a placeholder — release-please updates it automatically' "$rp_ref"; then
        issues+=("❌ ${plugin}/${skill_name}: REFERENCE.md calls the 0.0.0 manifest a harmless placeholder (#3301)")
        has_errors=true
      fi
    fi

    # Regression: task-add must emit the stable UUID alongside the numeric ID.
    # Taskwarrior numeric IDs are a display index over pending tasks and shift
    # down by one whenever any other task is completed. A session that created
    # task 141 then annotated `task 141 ...` 30 min later silently landed the
    # annotation on an unrelated task whose ID had drifted (issue #1417). The
    # semantic invariant is that the skill resolves the immutable UUID via the
    # `+LATEST` virtual tag so downstream annotate/modify/done address the
    # right task. Guards against a bulk edit silently dropping the UUID emit.
    #
    # The #1417 fix first shipped `task +LATEST _get uuid`, but `_get` is a DOM
    # accessor (`<id>.<attribute>`) — given a tag filter it returns empty (exit
    # 0), so the skill captured NO uuid. This syntactic guard only checked the
    # literal string, never that it ran; the executable check now lives in
    # skills/task-add/scripts/tests/test-uuid-capture.sh. Pin the WORKING form.
    if [ "$skill_name" = "task-add" ]; then
      if ! grep -q "task +LATEST uuids" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must emit the stable UUID via 'task +LATEST uuids' after create (issue #1417)")
        has_errors=true
      fi
    fi

    # The broken DOM-accessor form must not reappear as a recommended command in
    # ANY skill. Scoping this ban to task-add (the original fix) let it silently
    # propagate to session-plugin:session-end; a non-working command is wrong
    # everywhere. Blockquote lines (gotcha callouts) may cite it; non-quoted
    # lines may not.
    if grep -q "task +LATEST _get uuid" <<<"$skill_corpus_unquoted"; then
      issues+=("❌ ${plugin}/${skill_name}: SKILL.md or a sidecar ships the broken 'task +LATEST _get uuid' (returns empty); use 'task +LATEST uuids'")
      has_errors=true
    fi

    # Regression: task-claim/task-release/task-done each resolve a task once
    # early, then reuse that possibly-numeric id across several LATER,
    # separately-issued mutating `task` commands — with a real gap between
    # resolve and mutate (an AskUserQuestion pause in task-release, a
    # SlashCommand coworker-check in task-claim). A concurrent agent's
    # `task done` renumbering ids in that window makes a later step silently
    # mutate the wrong task (the live incident that prompted
    # .claude/rules/task-id-stability.md). This is a cheap syntactic pin only
    # — the executable regression check that actually proves each mutating
    # call (not just some of them) uses $TASK_UUID lives in
    # plugins/taskwarrior-plugin/scripts/tests/test-task-id-stability.sh (see
    # .claude/rules/regression-testing.md's syntactic-vs-semantic gate).
    if [ "$skill_name" = "task-claim" ] || [ "$skill_name" = "task-release" ] || [ "$skill_name" = "task-done" ]; then
      if ! grep -q '\$TASK_UUID' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must resolve \$TASK_UUID once and mutate by it (.claude/rules/task-id-stability.md)")
        has_errors=true
      fi
    fi

    # Regression: task-status reported `[]` as an empty queue when the
    # checkout's folder name matched no taskwarrior project (issue #3817). The
    # body must keep calling the bundled resolver (remote-name fallback +
    # NEAREST_SLUGS) and keep the zero-task lead that turns an empty result
    # into a slug question. The resolver's behaviour is pinned by
    # plugins/taskwarrior-plugin/skills/task-status/scripts/tests/test-project-slug-check.sh.
    if [ "$skill_name" = "task-status" ] && [ "$plugin" = "taskwarrior-plugin" ]; then
      for ts_token in 'scripts/project-slug-check.sh' 'Remote-name fallback' 'NEAREST_SLUGS' 'matched no pending tasks'; do
        if ! grep -qF "$ts_token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md lost '${ts_token}' — the remote-name fallback / nearest-slug hint (issue #3817)")
          has_errors=true
        fi
      done
    fi

    # Regression: deadbranch must reclassify squash-merged branches. The
    # underlying `deadbranch` CLI detects "merged" via commit ancestry, which
    # under-reports badly on squash-merge repos (the release-please default) — a
    # squash creates a fresh-SHA commit on the base, so the branch's own
    # commits are never ancestors and it reads as unmerged (issue #1869). The
    # skill adds a read-only reclassification pass using two deterministic
    # signals that survive squash-merge AND later base drift: a `merge-tree`
    # no-op (tree equals base's tree) OR a MERGED PR for the branch head. The
    # semantic invariant is that both signals survive bulk edits.
    if [ "$skill_name" = "deadbranch" ]; then
      if ! grep -q "merge-tree" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must reclassify squash-merged branches via 'git merge-tree' no-op (issue #1869)")
        has_errors=true
      fi
      if ! grep -q "gh pr list --state all --head" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must reclassify squash-merged branches via a MERGED PR check ('gh pr list --state all --head') (issue #1869)")
        has_errors=true
      fi
    fi

    # Regression: git-triage Step 1 told the agent to "Parse `STATUS=` and
    # `ISSUES:`" — the collector's structured-script-output DIAGNOSTIC keys —
    # so a run with ten populated issue blocks read as zero issues, and the
    # batch cap was never mentioned, so 10 of 68 read as full coverage
    # (issue #2714). Step 1 must name the domain count (ISSUES_FETCHED), say
    # how to read TRUNCATED, label the diagnostic keys as not GitHub issues,
    # and say --oldest-first only reorders the batch. The tokens are read from
    # the Step 1 slice, so an empty slice (heading renamed) fails every one.
    if [ "$skill_name" = "git-triage" ]; then
      local triage_step1
      triage_step1=$(awk '/^### Step 1/{f=1; next} /^### Step [0-9]/{f=0} f' "$skill_file")
      for token in "ISSUES_FETCHED" "TRUNCATED=true" "not GitHub issues" "reorders only the fetched batch"; do
        if ! grep -qF -- "$token" <<<"$triage_step1"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md Step 1 must retain '${token}' (coverage/diagnostic key contract, issue #2714)")
          has_errors=true
        fi
      done
      if grep -qF 'Parse `STATUS=` and `ISSUES:`' <<<"$skill_corpus_text"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md or a sidecar tells the agent to parse the diagnostic ISSUES: block as the issue list; read ISSUES_FETCHED (issue #2714)")
        has_errors=true
      fi
    fi

    # Regression: changelog-review Step 6 told every reader to write
    # .claude-code-version-check.json, while the CI triage run (which loads this
    # skill via the caller's `plugins:` input) must leave the state file to the
    # workflow's publish step, which discards any agent edit to it (PR #2771,
    # issue #2720). Step 6 must scope itself to interactive runs and route the
    # CI entry to triage-entry.json. Read from the Step 6 slice, so a renamed
    # heading empties the slice and fails both tokens.
    if [ "$skill_name" = "changelog-review" ]; then
      local changelog_step6
      changelog_step6=$(awk '/^### Step 6/{f=1; next} /^##+ /{f=0} f' "$skill_file")
      for token in "the workflow owns the state file" "triage-entry.json"; do
        if ! grep -qF -- "$token" <<<"$changelog_step6"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md Step 6 must retain '${token}' (CI triage run must not write the state file, PR #2771)")
          has_errors=true
        fi
      done
    fi

    # Regression: session-end's blueprint tracker-sync pass delegates the WO
    # drain to blueprint-plugin:blueprint-feature-tracker-sync (--drain-wave)
    # and qualifies on the survey digest's UNDRAINED_COUNT. A bulk edit that
    # drops either token silently severs the session-end ⇄ blueprint wiring:
    # the feature tracker then drifts (closed WO-linked tasks never drained)
    # until someone remembers to run the sync by hand — the exact gap the
    # pass was added to close. The semantic invariant is that the delegation
    # contract (--drain-wave) and the qualify condition (UNDRAINED_COUNT)
    # both survive in the skill body.
    if [ "$skill_name" = "session-end" ]; then
      for token in "--drain-wave" "UNDRAINED_COUNT"; do
        if ! grep -q -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (blueprint tracker-sync pass: drain delegation / qualify signal)")
          has_errors=true
        fi
      done
    fi

    # Regression: session-end's blueprint auto-drain gate (the jq check that
    # auto-confirms the feature-tracker-sync pass) must require ALL THREE of
    # autonomy_level >= 1, task_registry[...].enabled == true, AND
    # task_registry[...].auto_run == true — not just the first and third. A
    # manifest task the owner disabled (`enabled: false`) must never auto-run
    # unattended just because `auto_run: true` and `autonomy_level >= 1`
    # (issue #2358). The check pins the LITERAL jq gate command line (matched
    # by "jq -r" + "autonomy_level" together, which is unique to the fenced
    # gate — "autonomy_level" also appears once in surrounding prose but never
    # on a "jq -r" line) rather than a bare substring search anywhere in the
    # body, so prose that merely *mentions* "enabled" without wiring it into
    # the actual filter still fails. This is also the negative guard against
    # the old two-field form (autonomy_level + auto_run, no enabled check)
    # silently reappearing via a bulk edit.
    if [ "$skill_name" = "session-end" ]; then
      gate_line=$(grep -E "jq -r .*autonomy_level" "$skill_file" || true)
      if [ -z "$gate_line" ]; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain the blueprint auto-drain jq gate line (autonomy_level/enabled/auto_run check, issue #2358)")
        has_errors=true
      else
        if ! grep -q '\.enabled == true' <<<"$gate_line"; then
          issues+=("❌ ${plugin}/${skill_name}: the blueprint auto-drain jq gate must pin task_registry[...].enabled == true (not just autonomy_level + auto_run) — a manifest that omits 'enabled' must read as disabled (issue #2358)")
          has_errors=true
        fi
        if ! grep -q 'auto_run == true' <<<"$gate_line"; then
          issues+=("❌ ${plugin}/${skill_name}: the blueprint auto-drain jq gate must pin task_registry[...].auto_run == true (issue #2358)")
          has_errors=true
        fi
      fi
    fi

    # Regression: the upstream issue/PR candidate pass detects candidates at
    # the session boundary and ROUTES each one — it never files blind. The
    # two load-bearing invariants: (1) the track-for-later path survives
    # (`+upstream` taskwarrior tag), and (2) the file-now path is always
    # gated by workflow-verify-before-filing (upstream-HEAD verify + dedup)
    # before anything is published. A bulk edit dropping either silently
    # reverts the pass to "evaporate at session end" or "file unverified".
    if [ "$skill_name" = "session-wrap" ]; then
      for token in "+upstream" "workflow-verify-before-filing"; do
        if ! grep -q -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (upstream candidate pass: track path / never-file-blind gate)")
          has_errors=true
        fi
      done

      # Regression: wrap must NOT create a task whose only content is "PR #N
      # is open / needs merging". An open PR or assigned issue is its own
      # tracker: the collector's PRS section carries every open PR with its
      # STALE_DAYS, GITHUB_DRIFT carries every assigned-but-untracked issue,
      # session-spinup is required to surface both next session, and
      # task-reconcile closes any task whose linked PR merged. Such a task is
      # therefore created at wrap, shown at spinup beside the PR it
      # duplicates, and closed by reconcile — churn with no signal. The
      # REFERENCE row that used to justify it ("Won't resurface by itself")
      # was simply false once spinup existed. Three load-bearing tokens:
      # (1) the principle, (2) the positive alternative (annotate, which is
      # also what lets reconcile auto-close), and (3) the two digest sections
      # that make the principle true — naming them keeps the rule falsifiable
      # rather than a bare assertion.
      for token in "is its own tracker" "annotate the existing task" "GITHUB_DRIFT"; do
        if ! grep -q -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (redundant-tracker test: an open PR/issue needs no mirroring task)")
          has_errors=true
        fi
      done
    fi

    # Regression: session-end's Wrap-pass note wires the upstream candidate
    # file-now path through workflow-verify-before-filing under the mandatory
    # confirmation gate. A bulk edit dropping this token severs the
    # never-file-blind guarantee at the orchestrated bookend.
    if [ "$skill_name" = "session-end" ]; then
      if ! grep -q -- "workflow-verify-before-filing" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain 'workflow-verify-before-filing' (upstream candidate file-now gate survives at the orchestrated bookend)")
        has_errors=true
      fi
      # Regression (PR #2987 review): the "taskwarrior: not queried" rule must be
      # gated on TASK_AVAILABLE=true. Ungated, every user without a task binary
      # (TASK_FAIL_REASON=no-cli) got a "not queried (no-cli)" line at every
      # session-end.
      if grep -q "not queried (<TASK_FAIL_REASON>)" "$skill_file" \
        && ! grep -q 'When `TASK_AVAILABLE=true` and `TASK_STORE_REACHABLE=false`' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: the taskwarrior 'not queried' rule must be gated on 'When \`TASK_AVAILABLE=true\` and \`TASK_STORE_REACHABLE=false\`' (no-cli users skip silently)")
        has_errors=true
      fi
    fi

    # Regression: session-end used to ask before doing anything (and the
    # sub-skills asked again), so a user who ran it and walked away came back
    # to a pending prompt and a cold cache; it also offered to walk the whole
    # untouched taskwarrior backlog, declined 20 of 29 times across 62 runs.
    # Invariants: (1) the Act lane (reversible work) runs in Step 3, BEFORE the
    # single Ask-lane question in Step 4; (2) the taskwarrior pass qualifies on
    # session-linked tasks, never on a bare OPEN_TASKS count, and the backlog
    # is reported not walked; (3) the no-second-prompt contract reaches the
    # sub-skills (--orchestrated to wrap/distill, --confirmed to feedback);
    # (4) feedback files in the Act lane — its issues are triaged separately,
    # so asking first only stalls the run (Lauri's decision on PR #3371);
    # (5) the workflow-capture pass runs --orchestrated, and the feedback pass
    # skips the workflow friction it already filed, so plugin-workflow friction
    # is filed once (Lauri's decision, 2026-11-14: gated workflow-capture
    # issues file in the Act lane).
    if [ "$skill_name" = "session-end" ]; then
      act_line=$(grep -n '^### Step 3: Run the Act lane' "$skill_file" | head -1 | cut -d: -f1)
      ask_line=$(grep -n '^### Step 4: One question' "$skill_file" | head -1 | cut -d: -f1)
      if [ -z "$act_line" ] || [ -z "$ask_line" ] || [ "$act_line" -gt "$ask_line" ]; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must run the Act lane (Step 3) before the single Ask-lane question (Step 4) — asking first stalls an unattended run")
        has_errors=true
      fi
      tw_row=$(grep '^| Taskwarrior sync |' "$skill_file" || true)
      if ! grep -q 'session-linked' <<<"$tw_row" || grep -q 'OPEN_TASKS` ≥ 1' <<<"$tw_row"; then
        issues+=("❌ ${plugin}/${skill_name}: the Taskwarrior sync qualify row must require a session-linked task, not an OPEN_TASKS count (backlog walks were declined 20/29)")
        has_errors=true
      fi
      act_section=$(awk '/^### Step 3: Run the Act lane/{f=1; next} /^### /{f=0} f' "$skill_file")
      if ! grep -qF -- "feedback-session --confirmed" <<<"$act_section"; then
        issues+=("❌ ${plugin}/${skill_name}: feedback-session --confirmed must run in Step 3 (Act lane), not wait for the Step 4 question (feedback issues are triaged separately)")
        has_errors=true
      fi
      for token in "Backlog is reported, never walked" "session-wrap\` with \`--orchestrated" "session-distill\` with \`--orchestrated" "session-workflow-capture\` with \`--orchestrated" "minus any workflow friction" "feedback-session --confirmed"; do
        if ! grep -qF -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (single-question contract with the sub-skills)")
          has_errors=true
        fi
      done
      # Regression (#3689): a cloud worker restart dropped the Step 4 dialog,
      # and "never ask a second round" left the outward items neither done nor
      # declined, with no record they were pending. Step 4 must print the
      # pending items as text before asking, and must re-ask on a resume that
      # has no recorded answer.
      ask_section=$(awk '/^### Step 4: One question/{f=1; next} /^### /{f=0} f' "$skill_file")
      for token in "Print the pending Ask-lane items before the" "does not count as a second round"; do
        if ! grep -qF -- "$token" <<<"$ask_section"; then
          issues+=("❌ ${plugin}/${skill_name}: Step 4 must retain '${token}' (the question must survive a worker restart, #3689)")
          has_errors=true
        fi
      done
      # Regression: a handoff prompt asked for after session-end is built
      # from a cold cache or a compacted summary, so session-end writes it
      # itself. Invariants: Step 6 exists after Step 5, it runs on every run
      # and prints last, and the nothing-qualifies exit still reaches it.
      report_line=$(grep -n '^### Step 5: Report' "$skill_file" | head -1 | cut -d: -f1)
      handoff_line=$(grep -n '^### Step 6: Handoff prompt' "$skill_file" | head -1 | cut -d: -f1)
      if [ -z "$report_line" ] || [ -z "$handoff_line" ] || [ "$handoff_line" -lt "$report_line" ]; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must end with '### Step 6: Handoff prompt' after Step 5 (the handoff is written while the cache is warm)")
        has_errors=true
      else
        handoff_section=$(awk '/^### Step 6: Handoff prompt/{f=1; next} /^##+ /{f=0} f' "$skill_file")
        for token in "End every run" "last thing" "references/handoff-prompt.md"; do
          if ! grep -qF -- "$token" <<<"$handoff_section"; then
            issues+=("❌ ${plugin}/${skill_name}: Step 6 must retain '${token}' (handoff prompt on every run, printed last)")
            has_errors=true
          fi
        done
      fi
      if ! grep -qF -- "qualifies, say so in one line and skip to Step 6" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: the nothing-qualifies exit must skip to Step 6, not end before the handoff prompt")
        has_errors=true
      fi
      # Regression: no step looked for operations done by hand that no skill
      # covers, and a pass that does not qualify is skipped silently, so those
      # operations were never mentioned. The check runs on every run, needs no
      # skill to attach a finding to, and Step 5 always prints its result.
      # PROMOTE_READY: a record approved in Step 4 can be a gap's second run,
      # and nothing else would tell the user it is ready.
      report_section=$(awk '/^### Step 5: Report/{f=1; next} /^### /{f=0} f' "$skill_file")
      if ! grep -qF -- "PROMOTE_READY=true" <<<"$ask_section"; then
        issues+=("❌ ${plugin}/${skill_name}: Step 4 must retain 'PROMOTE_READY=true' (an approved second sighting is reported as ready to promote)")
        has_errors=true
      fi
      for token in "Coverage-gap check, every run" "needs no existing plugin or skill"; do
        if ! grep -qF -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (uncovered operations are looked for before any pass qualifies)")
          has_errors=true
        fi
      done
      for token in "coverage gaps:" "covered but not loaded:"; do
        if ! grep -qF -- "$token" <<<"$report_section"; then
          issues+=("❌ ${plugin}/${skill_name}: Step 5 must retain '${token}' (the coverage-gap check always prints its result)")
          has_errors=true
        fi
      done
    fi
    if [ "$skill_name" = "session-wrap" ] || [ "$skill_name" = "session-distill" ] || [ "$skill_name" = "session-workflow-capture" ]; then
      for token in "--orchestrated" "DEFERRED:"; do
        if ! grep -qF -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (session-end defers outward items instead of a second prompt)")
          has_errors=true
        fi
      done
    fi
    # Regression guard (session-workflow-capture, new pass): a public draft is
    # filed only after the scripted scan AND the cold-read gate; plugin-workflow
    # friction carries feedback-session's session-feedback label rather than a
    # second label the weekly friction review cannot see; and the skill stays
    # model-invocable, because session-end runs it through the Skill tool
    # (the #1843 failure mode).
    if [ "$skill_name" = "session-workflow-capture" ]; then
      for token in "workflow-capture-survey.sh" "check-issue-draft.sh" "cold-read-gate" "session-feedback" "--body-file"; do
        if ! grep -qF -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (gated filing contract: collector, scan, cold read, feedback hand-off)")
          has_errors=true
        fi
      done
      if grep -Eq '^disable-model-invocation:[[:space:]]*true' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must NOT set 'disable-model-invocation: true' — session-end invokes it via the Skill tool (issue #1843)")
        has_errors=true
      fi
    fi
    if [ "$skill_name" = "feedback-session" ] && ! grep -qF -- "--confirmed" "$skill_file"; then
      issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '--confirmed' (session-end's single question already confirmed the set)")
      has_errors=true
    fi
    # Issue #3681: with --confirmed nobody reads the draft before it reaches a
    # public tracker, so the scan and the hold-on-finding outcome must stay.
    if [ "$skill_name" = "feedback-session" ]; then
      for token in "scripts/check-issue-draft.sh\" --draft" "references/leak-scan.md" "hold the draft" \
        '/<n>.title' 'File on `STATUS=OK` from every scan' '--audience <public|project>' '--deny-file' \
        'Bash(bash ${CLAUDE_SKILL_DIR}/../../scripts/check-issue-draft.sh *)'; do
        if ! grep -qF -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (drafts are scanned for private detail before filing, issue #3681)")
          has_errors=true
        fi
      done
      fb_scan_line=$(grep -nF -m1 'scripts/check-issue-draft.sh" --draft' "$skill_file" | cut -d: -f1)
      fb_file_line=$(grep -nE -m1 '^[[:space:]]*gh issue create ' "$skill_file" | cut -d: -f1)
      if [ -n "$fb_scan_line" ] && [ -n "$fb_file_line" ] && [ "$fb_scan_line" -gt "$fb_file_line" ]; then
        issues+=("❌ ${plugin}/${skill_name}: the leak scan must come before 'gh issue create' (issue #3681)")
        has_errors=true
      fi
    fi

    # Regression (PR #2987 review): session-spinup must not hide a truncated
    # zero. DISCUSSIONS_UNANSWERED=0 with DISCUSSIONS_TRUNCATED=true is a floor
    # over the first 100 threads, not a clean queue.
    if [ "$skill_name" = "session-spinup" ] && grep -q "DISCUSSIONS_UNANSWERED=0" "$skill_file"; then
      if ! grep -q 'DISCUSSIONS_UNANSWERED=0` with `DISCUSSIONS_TRUNCATED=true' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must render DISCUSSIONS_UNANSWERED=0 with DISCUSSIONS_TRUNCATED=true as a partial read, not 'no line'")
        has_errors=true
      fi
    fi

    # Regression: session-end and session-wrap both read the collector's
    # GITHUB_DRIFT section as a dedup guard (redundant-tracker test / Step 4
    # taskwarrior-sync), but session-survey.sh only populates GITHUB_DRIFT when
    # invoked with --with-dedup — without the flag the section is always empty
    # and the guard silently runs against nothing (issue #2357). Semantic
    # pairing check, not a bare string search: a body referencing GITHUB_DRIFT
    # must carry --with-dedup on EVERY session-survey.sh invocation LINE, so a
    # skill that merely mentions --with-dedup in explanatory prose (without
    # putting it on the actual command) still fails. The frontmatter
    # `allowed-tools` grant for the script (#3668) is not an invocation line.
    if [ "$skill_name" = "session-end" ] || [ "$skill_name" = "session-wrap" ]; then
      if grep -q "GITHUB_DRIFT" "$skill_file"; then
        local invocation_lines missing_dedup_lines
        invocation_lines=$(grep -v -e '^[[:space:]]*>' -e '^allowed-tools:' "$skill_file" | grep "session-survey\.sh" || true)
        if [ -n "$invocation_lines" ]; then
          missing_dedup_lines=$(printf '%s\n' "$invocation_lines" | grep -v -- '--with-dedup' || true)
          if [ -n "$missing_dedup_lines" ]; then
            issues+=("❌ ${plugin}/${skill_name}: SKILL.md references GITHUB_DRIFT but at least one session-survey.sh invocation line is missing --with-dedup (issue #2357)")
            has_errors=true
          fi
        fi
      fi
    fi

    # Regression: project-continue parsed docs/blueprint/feature-tracker.json
    # and docs/blueprint/work-orders/ directly (issue #2184). Those formats are
    # owned by blueprint-plugin and migrate under blueprint-upgrade (v1.x ->
    # v3.3), so a sibling plugin hand-parsing them silently reads the wrong
    # shape after an upgrade. The 2026-09-20 decision: read blueprint state via
    # `/blueprint:status` instead. Semantic invariants: no direct reference to
    # either blueprint-owned path anywhere in the skill corpus, and the
    # delegation to `/blueprint:status` survives on the SKILL.md page.
    if [ "$skill_name" = "project-continue" ]; then
      for token in "feature-tracker.json" "work-orders/"; do
        if grep -qF -- "$token" <<<"$skill_corpus_text"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md or a sidecar references '${token}' — read blueprint state via /blueprint:status, never parse blueprint-owned files directly (issue #2184)")
          has_errors=true
        fi
      done
      if ! grep -qF -- "/blueprint:status" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must delegate blueprint state to '/blueprint:status' (issue #2184)")
        has_errors=true
      fi
    fi

    # Regression: session-distill's mechanical substrate is distill-survey.sh —
    # the read-only collector that mines the session transcript for recipe
    # candidates / hot files / process groupings so the skill judges instead of
    # re-reading the whole conversation and re-running `just --dump` from memory.
    # A bulk edit that drops the collector invocation reverts distill to its old
    # LLM-re-read behaviour (recipe capture goes stale — the exact gap this
    # closed); dropping the `--process` / `.claude/skills/` route tokens severs
    # the process/methodology home. The semantic invariant is that both the
    # substrate wiring and the process-routing survive in the body.
    if [ "$skill_name" = "session-distill" ]; then
      for token in "distill-survey.sh" "--process" ".claude/skills/"; do
        if ! grep -q -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (distill collector wiring / process-to-local-skill route)")
          has_errors=true
        fi
      done

      # Regression: the [PROMOTE] hand-off must stay isolated from the shared,
      # long-lived claude-plugins checkout (issue #2113). Editing that checkout
      # directly races a concurrent Claude session, which can autostash the
      # in-flight edit and move HEAD between two calls — the following
      # add/commit then reports "nothing to commit, working tree clean" and the
      # work is silently lost. The isolation is a throwaway `git clone`, not a
      # `git worktree` (a worktree registers in the shared checkout's .git and
      # was itself observed failing once HEAD moved). The semantic invariants:
      # the clone command survives, the shared-checkout cross-reference
      # survives, and the old `git -C "$PLUGINS_REPO" switch` form does not
      # come back.
      for token in "git clone --depth 1 --single-branch" "shared-checkout-branch-isolation" "git-plugin:git-coworker-check"; do
        if ! grep -q -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (isolated-clone PROMOTE hand-off, issue #2113)")
          has_errors=true
        fi
      done
      if grep -q -- 'PLUGINS_REPO" switch' <<<"$skill_corpus_text"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md or a sidecar must not branch the shared PLUGINS_REPO checkout — promote via a throwaway clone (issue #2113)")
        has_errors=true
      fi

      # Regression: an operation no skill covers was judged on one sighting and
      # left no record, so a second session could not see it had recurred. It
      # is one comment on a standing register, behind the scan (deny file) and
      # the cold read; an issue per gap would flood the tracker.
      for token in "[GAP]" "coverage-gap-register.sh" "references/coverage-gaps.md"; do
        if ! grep -qF -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (uncovered operations are recorded on the coverage-gap register)")
          has_errors=true
        fi
      done
      local gaps_file
      gaps_file="$(dirname "$skill_file")/references/coverage-gaps.md"
      for token in "cold-read-gate" "deny file"; do
        if ! grep -qF -- "$token" "$gaps_file" 2>/dev/null; then
          issues+=("❌ ${plugin}/${skill_name}: references/coverage-gaps.md must retain '${token}' (a gap record is public)")
          has_errors=true
        fi
      done
      if grep -qF -- "gh issue create" "$gaps_file" 2>/dev/null; then
        issues+=("❌ ${plugin}/${skill_name}: references/coverage-gaps.md must not run 'gh issue create' (a gap is a comment on the register, never its own issue)")
        has_errors=true
      fi
    fi

    # Regression: git-pr-sweep merges PRs, so the body must keep the safety
    # invariants a "tightening" edit could silently drop: drafts are gated on
    # their `## Draft status` section; readying (`gh pr ready`) and merging run
    # in the main session, never inside a fanned-out agent (auto mode denies a
    # workflow agent's merge, and no hook guards gh pr ready); merges go only
    # through git-merge-hazards' merge-chain.sh with a --review-ts that turns
    # late commits into a stop; and the user-only /git:pr-feedback is
    # recommended to the user, never invoked (check-delegation-reachability).
    if [ "$skill_name" = "git-pr-sweep" ]; then
      for token in "## Draft status" "gh pr ready" "never inside a fanned-out agent" "--review-ts" "merge-chain.sh" "recommend the user run"; do
        if ! grep -qF -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (draft gate / main-session merge / merge-chain safety)")
          has_errors=true
        fi
      done
    fi

    # Regression: meta-context-diet's dispositions must stay choosable and its
    # commit path must stay runnable (PR #2978 review). Lean-to-pointer is named
    # as a destructive disposition at Step 4/5, so the Step 2 rubric must carry
    # a row for it; the commit policy must branch off the default branch first
    # (branch-protection.sh blocks commits on main) with a matching
    # `git switch` grant; the consumer sweep must define how to grep a
    # CLAUDE.md `##` section, which has no file name of its own.
    if [ "$skill_name" = "meta-context-diet" ]; then
      mcd_dir="$(dirname "$skill_file")"
      if ! grep -q '^| \*\*Lean-to-pointer\*\* |' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md Step 2 rubric must have a Lean-to-pointer row (PR #2978)")
        has_errors=true
      fi
      if ! grep -q '^allowed-tools:.*Bash(git switch \*)' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: allowed-tools must grant Bash(git switch *) for branch-before-commit (PR #2978)")
        has_errors=true
      fi
      if ! grep -q 'never commit on main/master' "$mcd_dir/references/report-format.md" 2>/dev/null; then
        issues+=("❌ ${plugin}/${skill_name}: references/report-format.md commit policy must branch first, never commit on main/master (PR #2978)")
        has_errors=true
      fi
      if ! grep -q 'anchor slug' "$mcd_dir/references/consumer-sweep.md" 2>/dev/null; then
        issues+=("❌ ${plugin}/${skill_name}: references/consumer-sweep.md must define the sweep for CLAUDE.md section candidates (PR #2978)")
        has_errors=true
      fi
      # Regression (#3608): the Step 4 approval table showed the full size of
      # the text being moved as the saving (~8K chars over six candidates) while
      # the measured net was ~3.7K — the pointer and invariant lines that stay
      # behind were never subtracted. Step 4 must estimate the NET, and the
      # Step 6 report must state the measured net with the command behind it.
      if ! grep -qF 'estimated net saving' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md Step 4 must present an estimated net saving (moved minus residual), not the moved size (issue #3608)")
        has_errors=true
      fi
      for token in 'measured net' 'wc -c'; do
        if ! grep -qF "$token" "$mcd_dir/references/report-format.md" 2>/dev/null; then
          issues+=("❌ ${plugin}/${skill_name}: references/report-format.md must retain token '${token}' (report the measured net saving and the command that produced it — issue #3608)")
          has_errors=true
        fi
      done
      # Review of the #3608 fix: (a) a rule given a `paths:` glob stays in the
      # measured glob at the same size, so the procedure must take it out of
      # the after-sum or a Path-scope saving measures as 0; (b) the worked
      # example must split the ~8K-vs-3.7K gap into approved-but-never-deleted
      # text and added residual text; (c) `wc -c` counts bytes, so the text
      # must not convert its output with chars/4.
      for token in 'out of the after-sum' 'never deleted' 'counts bytes'; do
        if ! grep -qF "$token" "$mcd_dir/references/report-format.md" 2>/dev/null; then
          issues+=("❌ ${plugin}/${skill_name}: references/report-format.md must retain token '${token}' (path-scoped rules leave the after-sum; both components of the overstatement; wc -c counts bytes — issue #3608)")
          has_errors=true
        fi
      done
      if grep -qF 'chars/4' "$mcd_dir/references/report-format.md" 2>/dev/null; then
        issues+=("❌ ${plugin}/${skill_name}: references/report-format.md converts wc -c output with chars/4 — wc -c counts bytes (issue #3608)")
        has_errors=true
      fi
      # Second review of the #3608 fix: (a) SKILL.md Step 1 still converted
      # `wc -c` output with chars/4, and Step 4 still credited the whole
      # ~8K-vs-3.7K gap to the pointers that stayed, contradicting
      # report-format.md; (b) the 6,162/2,483 counts come from `rg '^-[^-]'`,
      # which skips removed lines that start with `-` (Markdown bullets), so
      # the split is an estimate and the removed count a lower bound.
      if grep -qF 'chars/4' "$skill_file" || grep -qF 'once their pointers stayed' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must call wc -c output bytes (no chars/4) and must not credit the whole Step 4 overstatement to the pointers — point at references/report-format.md (issue #3608)")
        has_errors=true
      fi
      if ! grep -qF 'bytes/4' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md Step 1 must convert wc -c bytes with bytes/4 (issue #3608)")
        has_errors=true
      fi
      for token in 'lower bound' 'Markdown bullet'; do
        if ! grep -qF "$token" "$mcd_dir/references/report-format.md" 2>/dev/null; then
          issues+=("❌ ${plugin}/${skill_name}: references/report-format.md must retain token '${token}' (the worked example's split is an estimate from rg counts that skip removed bullet lines — issue #3608)")
          has_errors=true
        fi
      done
      # Verifier findings left on #3637 (#3642): (a) the rg count also adds one
      # marker byte per counted line, so 6,162 is a lower bound only if the
      # skipped bullet and blank lines outweigh those bytes, which depends on a
      # diff that was not re-read — the text must state the condition, not the
      # bound; (b) the split must stay labelled an estimate and the counts
      # bytes; (c) SKILL.md orders prompts by a byte count, since Step 1
      # measures with wc -c, not a char count.
      mcd_report_flat=$(tr '\n' ' ' < "$mcd_dir/references/report-format.md" 2>/dev/null)
      for token in 'only if' 'was not re-read' 'only as an estimate' '6,162 bytes removed'; do
        if ! grep -qF "$token" <<<"$mcd_report_flat"; then
          issues+=("❌ ${plugin}/${skill_name}: references/report-format.md must retain token '${token}' (the lower bound is conditional on a diff not re-read; the split is an estimate; the counts are bytes — issue #3642)")
          has_errors=true
        fi
      done
      if grep -qF 'is a lower bound on the bytes removed.' <<<"$mcd_report_flat"; then
        issues+=("❌ ${plugin}/${skill_name}: references/report-format.md asserts 6,162 is a lower bound; the marker bytes the rg count adds make that conditional (issue #3642)")
        has_errors=true
      fi
      if grep -qF 'char count' "$skill_file" || ! grep -qF 'byte count' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must order prompts by the always-loaded byte count that wc -c measures, not a char count (issue #3642)")
        has_errors=true
      fi
    fi

    # Regression: blueprint-adr-validate must retain the ADR-number collision
    # guard (issue #1585). ADR numbers are claimed at merge time, so two
    # parallel ADR PRs can pick the same number and both land (the FVH #2015
    # 0038 collision). The deterministic check-adr-numbers.sh detects
    # within-tree duplicates, base-ref (origin/main) collisions, and index
    # drift. A bulk edit dropping the script invocation silently removes the
    # guard, so the semantic invariant is that the skill body still wires it in.
    if [ "$skill_name" = "blueprint-adr-validate" ]; then
      if ! grep -q "check-adr-numbers.sh" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must wire in the ADR-number collision guard (check-adr-numbers.sh) (issue #1585)")
        has_errors=true
      fi
      # Regression: the #1585 guard reported STATUS=OK on a REAL ADR-0016
      # double-assignment because it derived numbers from the BASENAME only and
      # resolved a SINGLE ADR directory — so a file claiming its number in
      # frontmatter, in a second directory, was structurally invisible
      # (issue #2129). The fix widens collection to frontmatter `id:` claims
      # across MULTIPLE directories, adds the manifest `id_registry` as the
      # unambiguous arbiter, and turns the unfixable adr_missing_index_row WARN
      # into a repairable state via generate-adr-index.sh. Dropping any of these
      # invocations silently restores the false negative.
      for adr_token in "generate-adr-index.sh" "--adr-dir" "id_registry"; do
        if ! grep -q -- "$adr_token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${adr_token}' (frontmatter/multi-dir/registry ADR collision detection + index generation) (issue #2129)")
          has_errors=true
        fi
      done
    fi

    # Regression: the feature tracker's `statistics` block is a CACHE of the
    # features collection, so a stale cache made every downstream "68% complete"
    # figure wrong with nothing recomputing it — one of five mechanical tracker
    # defects that accumulated ~3 months undetected because no check existed
    # (issue #2128). blueprint-tracker-check.sh is that check. The sync skill
    # WRITES the tracker and the status skill READS it, so both must keep the
    # verification wired in — a sync that can't detect its own divergence is how
    # the drift went unnoticed in the first place.
    if [ "$skill_name" = "blueprint-feature-tracker-sync" ] || [ "$skill_name" = "blueprint-feature-tracker-status" ]; then
      if ! grep -q "blueprint-tracker-check.sh" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must wire in the tracker-integrity check (blueprint-tracker-check.sh) (issue #2128)")
        has_errors=true
      fi
    fi

    # Regression: manifests from blueprint 3.0.0 key generated.rules without
    # `.md` and carry no content_hash, so /blueprint:sync resolved every rule as
    # missing and could classify nothing — silently (issue #2868). sync/status
    # detect it and sync/upgrade fix it via migrate-generated-rules-keys.sh.
    if [ "$skill_name" = "blueprint-sync" ] || [ "$skill_name" = "blueprint-status" ] || [ "$skill_name" = "blueprint-upgrade" ]; then
      if ! grep -q "migrate-generated-rules-keys.sh" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must run the generated.rules key migration/detection (migrate-generated-rules-keys.sh) (issue #2868)")
        has_errors=true
      fi
    fi

    # Regression: task-reconcile is the only skill that ACTS on the stale-task
    # drift task-status detects. Its load-bearing invariants are (1) a bulk
    # `task import` round-trip for leaf tasks, (2) a default-safe dry-run with an
    # explicit --apply to mutate. A bulk edit that drops either silently turns
    # off the safety preview or the JSON close path. Scoped to this skill.
    if [ "$skill_name" = "task-reconcile" ]; then
      for token in "task import" "--apply" "dry-run"; do
        if ! grep -q -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (reconcile JSON-close path / dry-run safety)")
          has_errors=true
        fi
      done
    fi

    # Regression: task-coordinate / task-status select dispatch candidates from
    # taskwarrior's native +READY virtual tag (subsumes -BLOCKED, respects
    # wait:/scheduled:). A bulk edit reverting to the hand-rolled
    # `-BLOCKED -ACTIVE` filter would silently re-surface waiting/future-scheduled
    # work as candidates. Guard that +READY survives.
    if [ "$skill_name" = "task-coordinate" ] || [ "$skill_name" = "task-status" ]; then
      if ! grep -q "+READY" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must use the native '+READY' tag for ready-candidate selection (native scheduling adoption)")
        has_errors=true
      fi
    fi

    # Regression: install-native-hooks must document that `task import` bypasses
    # taskwarrior native hooks — the caveat that keeps reconcile's bulk path and
    # the opt-in hooks from being mistaken for overlapping enforcement. Scoped.
    if [ "$skill_name" = "install-native-hooks" ]; then
      if ! grep -q "task import" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must document that 'task import' bypasses native hooks")
        has_errors=true
      fi
    fi

    # Regression: parallel-agent-dispatch must document dispatching a Skill-less
    # agentType for read-only fan-out. A general-purpose subagent carries the
    # Skill tool, which injects the ~88k-char skill_listing attachment up front;
    # combined with file reads + a forced StructuredOutput schema it overflows
    # the context window (40-100% batch failures). The fix recommends a
    # Skill-less agentType (no skill_listing tax) for read-only fan-out
    # (issue #1549, folds #1550). Guards a bulk edit dropping the guidance.
    if [ "$skill_name" = "parallel-agent-dispatch" ]; then
      for token in "skill_listing" "Skill-less agentType"; do
        if ! grep -q -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (Skill-less read-only fan-out guidance, issue #1549)")
          has_errors=true
        fi
      done
    fi

    # Regression: evaluate-legibility's Step-3 triage and the cold-reader prompt
    # depend on the verdict vocabulary (`clear` / `needs-revision`) and the
    # QUESTIONS / HESITATIONS critique headings reused from cold-read-gate. A
    # bulk edit that "tightens" the prose and drops those literal tokens would
    # silently sever the gate from its consumer (Slice 2 triage reads them).
    # Guards the semantic invariant, scoped to this skill only.
    if [ "$skill_name" = "evaluate-legibility" ]; then
      for token in "clear" "needs-revision" "QUESTIONS" "HESITATIONS"; do
        if ! grep -q "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain the cold-reader token '${token}' (verdict/critique schema reused from cold-read-gate)")
          has_errors=true
        fi
      done
    fi

    # Regression: project-continue read deprecated blueprint v1/v2 state paths
    # `.claude/blueprints/prds/` and `.claude/blueprints/work-orders/`, so it
    # never found PRDs or work-orders in a current-format (v3.x) blueprint repo
    # where state lives under `docs/`. See issue #1503: the canonical paths are
    # `docs/prds/` (blueprint-init) and `docs/blueprint/work-orders/`
    # (blueprint-status). The semantic invariant is that the resume skill points
    # at the live state directories — a bulk edit re-introducing the deprecated
    # paths silently breaks task resumption again. (blueprint-migration/upgrade
    # skills legitimately cite the old paths as historical move sources, so this
    # guard is scoped to project-continue only.)
    if [ "$skill_name" = "project-continue" ]; then
      if grep -q '\.claude/blueprints/' <<<"$skill_corpus_text"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md or a sidecar references deprecated '.claude/blueprints/' state path — use canonical 'docs/prds/' and 'docs/blueprint/work-orders/' (issue #1503)")
        has_errors=true
      fi
    fi

    # Regression: git-issue / git-issue-manage advertised bare issue numbers only,
    # so a pasted GitHub issue URL or `#N` was silently ignored, and cross-repo
    # URLs had no `-R owner/repo` plumbing. The semantic invariant is that the
    # advertised URL/#N form is actually NORMALIZED in the body (`/issues/` URL
    # shape) AND that cross-repo refs carry `-R`. A bulk edit that re-tightens the
    # args back to "issue numbers" must not drop the normalization step.
    if [ "$skill_name" = "git-issue" ] || [ "$skill_name" = "git-issue-manage" ]; then
      if ! grep -qF "/issues/" "$skill_file" || ! grep -qF -- "-R " "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must normalize issue-URL/#N refs ('/issues/' shape) and carry '-R <owner>/<repo>' for cross-repo URLs")
        has_errors=true
      fi
    fi

    # Regression: git-issue assumed every issue ends in a code change, so a
    # verification-only issue ("after PR X merges, re-run workflow Y and confirm
    # Z") cut an unused fix/issue-N branch and had no path to evidence-and-close
    # (issue #3061). Semantic invariants: SKILL.md routes to the
    # Verification-Only Flow BEFORE the branch cut (the classification step's
    # `](references/verification-only.md)` link precedes
    # `git switch -c fix/issue-`), and the flow — moved to that sidecar so the
    # standard path does not pay for it — confirms the prerequisite PR via
    # `mergedAt` (never a `merged` field), posts evidence with `--body-file`,
    # and closes with `--reason completed` instead of a `Fixes #N` PR.
    if [ "$plugin" = "git-plugin" ] && [ "$skill_name" = "git-issue" ]; then
      local vo_line cut_line vo_token vo_file
      vo_file="$(dirname "$skill_file")/references/verification-only.md"
      vo_line=$(grep -n -m1 -F '](references/verification-only.md)' "$skill_file" | cut -d: -f1)
      cut_line=$(grep -n -m1 -F 'git switch -c fix/issue-' "$skill_file" | cut -d: -f1)
      if [ -z "$vo_line" ] || { [ -n "$cut_line" ] && [ "$vo_line" -gt "$cut_line" ]; }; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must classify verification-only issues and link '](references/verification-only.md)' before the 'git switch -c fix/issue-' branch cut (issue #3061)")
        has_errors=true
      fi
      if [ ! -f "$vo_file" ]; then
        issues+=("❌ ${plugin}/${skill_name}: references/verification-only.md is missing — the Verification-Only Flow lives there (issue #3061)")
        has_errors=true
      else
        for vo_token in 'mergedAt' '--body-file' '--reason completed'; do
          if ! grep -qF -- "$vo_token" "$vo_file"; then
            issues+=("❌ ${plugin}/${skill_name}: references/verification-only.md must retain '${vo_token}' (prerequisite PR via state/mergedAt, evidence comment via --body-file, close as completed) (issue #3061)")
            has_errors=true
          fi
        done
      fi
      if grep -Eq -- '--json[[:space:]]+([A-Za-z,]*,)?merged([^A-Za-z]|$)' "$skill_file" "$vo_file" 2>/dev/null; then
        issues+=("❌ ${plugin}/${skill_name}: queries a nonexistent 'merged' PR field — use 'state,mergedAt' (issue #3061)")
        has_errors=true
      fi
    fi

    # Regression: project-refocus accepted no focus directive (args: ""), so a
    # user's "/project:refocus focus on X, ignore Y" was dropped. The fix parses
    # $ARGUMENTS as an optional steering directive that biases Remaining-vs-Stale
    # bucketing. The load-bearing semantic invariant is that the directive is
    # STEERING, not OVERRIDE: it must not cancel a live user boundary. A bulk edit
    # that adds directive support but drops the boundary guard would re-introduce
    # the auto-mode.md Conversation-Stated-Boundaries hazard — so assert all four
    # tokens. (Scoped on the directory name 'project-refocus', not name: refocus.)
    if [ "$skill_name" = "project-refocus" ]; then
      for token in '$ARGUMENTS' 'focus directive' 'Stale-eligible' 'boundary'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain focus-directive token '${token}' (steering-not-override invariant)")
          has_errors=true
        fi
      done
    fi

    # Regression: configure-gitignore exists to guarantee the Claude Code
    # runtime-state block lands in every onboarded repo's .gitignore — above all
    # `.claude/worktrees/` (an agent worktree is a full repo clone; committing one
    # is a large accidental diff). The block is delimited by a header carrying
    # 'managed by /configure:gitignore' so the skill can stay additive/idempotent.
    # A bulk edit that "tightens" the skill must not drop the load-bearing entry,
    # the managed-block marker or the OS-metadata block's `.DS_Store`, so assert
    # all three survive.
    if [ "$skill_name" = "configure-gitignore" ]; then
      for token in '.claude/worktrees/' 'managed by /configure:gitignore' '.DS_Store'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain managed-block token '${token}' (Claude runtime-state .gitignore guarantee)")
          has_errors=true
        fi
      done
    fi

    # Regression (#2142): comfy-node and foundryvtt-module shared 824 eight-word
    # shingles (containment 0.482) of a common gitops repo-adoption procedure,
    # and the two copies had already DRIFTED — a correctness problem, not just
    # double cost. Deduped by designating comfy-node the canonical owner
    # (cross-plugin ⇒ reference by `plugin:skill` NAME, never a shared
    # REFERENCE.md, whose relative path dies when only one plugin is installed —
    # see .claude/rules/skill-consolidation.md §2). Two invariants must survive
    # a future bulk edit:
    #   (a) comfy-node keeps the counter-findings the benchmark judged
    #       load-bearing — the Phase 3 explanation of WHY `main` is seeded
    #       directly (the rename/default-branch/base-branch recovery it
    #       pre-empts) and the branch-protection hook note with its empirical
    #       "confirmed on the first real run" evidence.
    #   (b) foundryvtt-module keeps the name-reference to the owner; dropping it
    #       leaves the deferred procedure unreachable, and re-inlining a copy
    #       re-opens the drift.
    if [ "$plugin" = "comfyui-plugin" ] && [ "$skill_name" = "comfy-node" ]; then
      for token in 'rename + default-branch change + base-branch fixups' 'confirmed on the first real run' 'Adapting Phases 3–5 to another repo class'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain gitops-adoption owner token '${token}' (#2142 counter-findings)")
          has_errors=true
        fi
      done
    fi
    if [ "$plugin" = "foundryvtt-plugin" ] && [ "$skill_name" = "foundryvtt-module" ]; then
      if ! grep -qF 'comfyui-plugin:comfy-node' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must reference the gitops-adoption owner by name 'comfyui-plugin:comfy-node' (#2142)")
        has_errors=true
      fi
      # Re-inlining the delegated procedure is the regression this guards.
      if grep -qF 'transient import block alongside the existing' <<<"$skill_corpus_text"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md or a sidecar re-inlines the delegated gitops procedure — defer to comfyui-plugin:comfy-node Phases 3-5 (#2142)")
        has_errors=true
      fi
    fi
    # Regression (#3308): the end-to-end pipelines resolve <owner> from context,
    # but the scaffolds default --publisher to one maintainer's account. A
    # scaffold invocation without --publisher writes that account into the
    # generated manifest URLs (FoundryVTT module.json url/manifest/download),
    # so the repo is created under <owner> while the module installs from a
    # repo that does not exist; the scaffold's own --verify gate checks only
    # the URL suffix and misses it. Every `scaffold.py --name` line must pass
    # --publisher. Keyed on the skill name alone (each is unique in the repo),
    # so the self-test can exercise it from its fixture plugin. The standalone
    # foundryvtt-module-scaffold skill is covered too: its examples omitted
    # --publisher and named the maintainer account as the default (#3308).
    # comfyui-node-scaffold is covered with its references/, where most of its
    # invocations live (#3992).
    if [ "$skill_name" = "foundryvtt-module" ] || [ "$skill_name" = "comfy-node" ] \
      || [ "$skill_name" = "foundryvtt-module-scaffold" ] || [ "$skill_name" = "comfyui-node-scaffold" ]; then
      # A command in an inline code span ends at its closing backtick: flags
      # after it are table text nobody copies.
      scaffold_lines="$(grep -E 'scaffold\.py .*--name ' <<<"$skill_corpus_text" \
        | sed -E 's/(`[^`]*scaffold\.py [^`]*)`.*$/\1/' || true)"
      if [ -z "$scaffold_lines" ]; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md lost its 'scaffold.py --name' invocation; the --publisher guard has nothing to check (#3308)")
        has_errors=true
      elif grep -qvF -- '--publisher' <<<"$scaffold_lines"; then
        issues+=("❌ ${plugin}/${skill_name}: a 'scaffold.py --name' invocation omits --publisher <owner>, so the scaffold's default owner lands in the generated repo URLs (#3308)")
        has_errors=true
      fi
      # --author defaults to the same maintainer, whose name then lands in the
      # generated LICENSE, manifest authors and ADR deciders (#3658).
      if [ -n "$scaffold_lines" ] && grep -qvF -- '--author' <<<"$scaffold_lines"; then
        issues+=("❌ ${plugin}/${skill_name}: a 'scaffold.py --name' invocation omits --author \"<author>\", so the scaffold's default author lands in the generated LICENSE and manifest (#3658)")
        has_errors=true
      fi
    fi

    # Regression: configure-worktreeinclude generates a .worktreeinclude whose
    # patterns copy gitignored inputs into new worktrees. Its load-bearing
    # invariants are (a) the include list is built from the repo's *actual*
    # gitignored files (not a generic template) — proven by the
    # 'git status --ignored' detection step — and (b) it stays additive: only
    # gitignored files are ever copied, so each pattern is verified against
    # 'git check-ignore'. A bulk edit must not drop either, so assert both.
    if [ "$skill_name" = "configure-worktreeinclude" ]; then
      for token in 'git status --ignored' 'git check-ignore'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain token '${token}' (repo-derived include list + gitignored-only invariant)")
          has_errors=true
        fi
      done
    fi

    # Regression: multi-model-delegation encodes the protocol for consulting
    # foreign models (PAL chat/consensus) on design work. Its load-bearing
    # inversions are (a) the DISAGREEMENT between identically-briefed models is
    # the signal (never majority-vote the answers), (b) splits are adjudicated
    # against the CODE, not against model confidence, and (c) the kimi
    # `temperature` 400 gotcha (pal-mcp-server#67) whose opaque error otherwise
    # costs failed calls + wrong theories. A bulk edit that "tightens" the prose
    # must not drop any of the three, so assert all survive.
    if [ "$skill_name" = "multi-model-delegation" ]; then
      for token in 'disagreement, not the union' 'Adjudicate against the code' 'temperature` for kimi'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain token '${token}' (disagreement-is-the-signal protocol + kimi temperature gotcha)")
          has_errors=true
        fi
      done
      # Regression (#2120): three PAL dispatch mechanics observed live in a
      # 3-provider consult. (a) absolute_file_paths is capped per MODEL
      # (~60% of context headroom; kimi ≈ 28K vs gpt ≈ 77K on a 262K context),
      # so the SMALLEST model's budget bounds a shared attachment — the fix is
      # the curated excerpt bundle, not per-model trimming, which would break
      # the identical-briefs invariant the whole protocol rests on.
      # (b) working_directory_absolute_path outside PAL_WORKSPACE_ROOT is
      # rejected outright. (c) model_used scrambles under CONCURRENCY, so
      # provider_used is the only independence signal. Dropping any of these
      # re-introduces a silent dispatch failure, so assert all three survive.
      for token in "smallest model's budget bounds the bundle" \
                   "must reside within the PAL workspace root" \
                   "untrustworthy under concurrency"; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain token '${token}' (per-model attachment budget + workspace-root restriction + model_used concurrency caveat)")
          has_errors=true
        fi
      done
      # Regression (#3591): the placeholder-key and workspace-root facts were
      # already in the mechanics table (c3e200edc, #2120), yet a consult two
      # days later still fanned out on listmodels alone — OpenAI 401'd on an
      # unexpanded ${OPENAI_API_KEY}, OpenCode Go 429'd on its monthly limit,
      # and all three reviews went to one model with no disagreement to read.
      # The probe must sit in the protocol's first step, before any fan-out,
      # and files from another repo must be staged under the session repo.
      for token in 'configuration, not reachability' 'from another repository'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain token '${token}' (one-line chat probe per provider before the fan-out + stage other repos' files under PAL_WORKSPACE_ROOT — issue #3591)")
          has_errors=true
        fi
      done
    fi

    # Regression (#2409): hf-downloads must document that the FILENAMES
    # argument is load-bearing — a bare `hf download <repo>` with no file
    # silently fetches the whole repo (demo/, examples/, obsolete/ included,
    # no confirmation), which is exactly the surprise-disk-write mistake the
    # skill exists to prevent. It must also offer a listing recipe so
    # dropping the file argument is never the natural move for "what's in
    # this repo?". A bulk edit that trims the warning or the listing recipe
    # would silently restore the trap, so assert both survive.
    if [ "$skill_name" = "hf-downloads" ]; then
      for token in "required in practice" "list_repo_files"; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain token '${token}' (bare 'hf download <repo>' fetches the whole repo — see #2409)")
          has_errors=true
        fi
      done
    fi

    # Regression: github-actions-auth-security must document the GitHub Actions
    # script-injection mitigation (distinct from Claude *prompt* injection):
    # untrusted run-context values bound to an intermediate `env:` variable and
    # referenced as a quoted shell variable, never interpolated `${{ … }}`
    # directly into a `run:` script. This is GitHub's single most-missed
    # secure-use item (see .claude/rules/github-actions-security.md). A bulk edit
    # that "tightens" the security section and drops the env-var indirection
    # example would silently restore the injection footgun, so assert both the
    # section heading and the concrete corrected-pattern token survive.
    if [ "$skill_name" = "github-actions-auth-security" ]; then
      for token in "Script Injection" "PR_TITLE"; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain script-injection token '${token}' (env-var indirection for untrusted workflow input — see .claude/rules/github-actions-security.md)")
          has_errors=true
        fi
      done
    fi

    # Regression: git-pr-sync-check is the advisory layer of the PR-branch-sync
    # guard trio (see .claude/rules/pr-branch-sync.md). Its body must keep the
    # verdict contract that the SessionStart probe, the PreToolUse hook, and the
    # precondition cross-refs in git-commit/git-push/git-issue all speak: a single
    # `VERDICT=` line, the load-bearing `pr_merged` verdict (the stale-merged-branch
    # case the whole feature exists to catch), and `mergedAt` (the gh-json-fields.md
    # field — proves it reads merge state correctly, not a phantom `merged` field).
    if [ "$skill_name" = "git-pr-sync-check" ]; then
      for token in 'VERDICT=' 'pr_merged' 'mergedAt'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain PR-sync verdict token '${token}' (see .claude/rules/pr-branch-sync.md)")
          has_errors=true
        fi
      done
    fi

    # Regression: git-local-hazards §1 claimed `git cherry` "survives squash".
    # A multi-commit squash-merge marks every branch commit `+` (no single
    # commit's patch-id matches the combined squash commit), so cherry cannot
    # single out the orphan it was recommended for. Keep the caveat
    # (independent review of PR #2814, finding 2).
    # Regression (PR #2825 review): the fallback compared commit dates against
    # `mergedAt`, which misses a commit made before the merge but pushed after
    # it. The boundary is the PR's frozen head, `git log <headRefOid>..<branch>`.
    if [ "$plugin" = "git-plugin" ] && [ "$skill_name" = "git-local-hazards" ]; then
      if ! grep -qF "multi-commit" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must keep the multi-commit squash caveat on 'git cherry' (it marks every commit '+' there)")
        has_errors=true
      fi
      if ! grep -qF "<headRefOid>..<branch>" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must bound post-squash orphans by the PR's frozen head ('git log <headRefOid>..<branch>'), not by commit date vs mergedAt")
        has_errors=true
      fi
    fi

    # Regression: github-workflow-auto-fix's inline template must use the
    # `claude_args` + `prompt:` shape, not the deprecated `direct_prompt`
    # (which the sibling claude-code-github-workflows skill documents as
    # "may be silently ignored — a workflow using direct_prompt can run with
    # no prompt at all"), and must pin `--effort` explicitly (the cost lever)
    # and keep the tool boundary in `--allowedTools`, not `additional_permissions`
    # (a GitHub-permissions map, not a tool list). The REFERENCE.md
    # `workflow_call` template must carry the matching `--effort ${{ inputs.effort }}`
    # pass-through so a caller can actually set it.
    if [ "$plugin" = "github-actions-plugin" ] && [ "$skill_name" = "github-workflow-auto-fix" ]; then
      for token in 'prompt: |' '--effort' '--allowedTools'; do
        if ! grep -qF -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain token '${token}' (claude_args shape, not direct_prompt)")
          has_errors=true
        fi
      done
      if grep -qF -- 'direct_prompt' <<<"$skill_corpus_unquoted"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md or a sidecar must not use 'direct_prompt' outside a blockquote (deprecated — see claude-code-github-workflows)")
        has_errors=true
      fi
      local ref_file
      ref_file="$(plugin_dir "$plugin")/skills/${skill_name}/REFERENCE.md"
      if [ -f "$ref_file" ] && ! grep -qF -- '--effort ${{ inputs.effort }}' "$ref_file"; then
        issues+=("❌ ${plugin}/${skill_name}: REFERENCE.md must retain '--effort \${{ inputs.effort }}' in the reusable workflow_call template")
        has_errors=true
      fi
    fi

    # Regression: rust-plugin's GitHub Actions examples installed
    # `dtolnay/rust-toolchain@stable`, a compiler that moves to every new Rust
    # release, so repos built from them took each release's new clippy lints as
    # a red `-D warnings` on main with no PR (4 of 9 portfolio Rust repos red,
    # 2026-10). The examples now install the toolchain a root
    # rust-toolchain.toml names. Denylist over the whole corpus: no example step
    # may `uses:` the floating action (prose naming it stays allowed). Pin:
    # clippy-advanced/REFERENCE.md keeps the canonical section, the install
    # command and the Renovate grouping rule (PR #3204). The denylist covers
    # every plugin's corpus: configure-github-pages shipped the same floating
    # step in its rustdoc example (#3208).
    if grep -qE '^[[:space:]]*(-[[:space:]]+)?uses:[[:space:]]*dtolnay/rust-toolchain@stable' <<<"$skill_corpus_unquoted"; then
      issues+=("❌ ${plugin}/${skill_name}: a CI example installs dtolnay/rust-toolchain@stable (floating compiler); install the root rust-toolchain.toml pin with 'rustup toolchain install --no-self-update' (rust-plugin:clippy-advanced § Pin the toolchain)")
      has_errors=true
    fi
    if [ "$plugin" = "rust-plugin" ]; then
      if [ "$skill_name" = "clippy-advanced" ]; then
        local clippy_ref
        clippy_ref="$(plugin_dir "$plugin")/skills/${skill_name}/REFERENCE.md"
        for token in '### Pin the toolchain' 'rustup toolchain install --no-self-update' '"matchManagers": ["rust-toolchain"]' '"groupSlug": "rust-toolchain"'; do
          if ! grep -qF -- "$token" "$clippy_ref"; then
            issues+=("❌ ${plugin}/${skill_name}: REFERENCE.md must retain '${token}' (toolchain pin guidance)")
            has_errors=true
          fi
        done
      fi
      # Regression: cargo-worktree-builds said only the leaf crate differs per
      # worktree and called the stale-rlib error transient ("`touch` + re-run").
      # When parallel branches change a non-leaf workspace crate, one shared
      # CARGO_TARGET_DIR gave a false E0599 that recurs while peers build, and
      # can also give a false green, since reproduced (shore-recon, 2026-10-31; #3351).
      # Pin the "When not to share" section, its own-target-dir remedy, and the
      # brief-must-carry-the-gotcha line; forbid the unqualified leaf claim.
      if [ "$skill_name" = "cargo-worktree-builds" ]; then
        for token in '## When Not to Share' 'non-leaf' 'its own `CARGO_TARGET_DIR`' 'sccache' 'must carry the stale-rlib gotcha'; do
          if ! grep -qF -- "$token" "$skill_file"; then
            issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain '${token}' (a shared target dir is unsafe when worktrees change a non-leaf workspace crate; #3351)")
            has_errors=true
          fi
        done
        if grep -qF 'only the leaf crate differs per worktree.' "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md claims only the leaf crate differs per worktree without the non-leaf qualification (#3351)")
          has_errors=true
        fi
      fi
    fi

    # Regression: git-pr-watch wraps the native PR-activity subscription. Its body
    # must name `subscribe_pr_activity` (the MCP tool that makes the watch real);
    # dropping it would leave a skill that documents watching without the call.
    if [ "$skill_name" = "git-pr-watch" ]; then
      if ! grep -qF "subscribe_pr_activity" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain 'subscribe_pr_activity' (the native PR-watch MCP tool — see docs/rules/pr-branch-sync.md)")
        has_errors=true
      fi
    fi

    # Regression: git-pr-feedback must foreground verifying automated-reviewer
    # claims before accepting them — automated reviewers (Gemini Code Assist,
    # Copilot) produce confidently-wrong suggestions, and the fix/refute/defer
    # flow must carry a `Refuted` action (reply with the refutation + evidence,
    # do not change code). A bulk edit dropping the verification prose or the
    # Refuted row would silently restore "apply bot suggestions on trust"
    # (issue #1545).
    if [ "$skill_name" = "git-pr-feedback" ]; then
      for token in 'automated reviewer' 'Refuted'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain verify-automated-reviewer-claims token '${token}' (issue #1545)")
          has_errors=true
        fi
      done
    fi

    # Regression: git-maintain must prefer modern incremental maintenance over
    # the legacy blocking `git gc --aggressive` / `git repack -ad` pass. Git 2.31+
    # introduced `git maintenance` and geometric repacking (default for manual
    # maintenance in 2.52+), which organizes packfiles in logarithmic layers and
    # avoids the destructive all-in-one repack. A bulk edit reverting to
    # `gc --aggressive` as the default would silently restore the slow path, so
    # assert the two load-bearing modern commands survive.
    if [ "$skill_name" = "git-maintain" ]; then
      for token in 'git repack --geometric' 'git maintenance'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must prefer modern incremental maintenance token '${token}' over 'gc --aggressive'")
          has_errors=true
        fi
      done
    fi

    # Regression: execution-grounded-review is the execution-grounded verifier in
    # the agent-patterns review family — the one thing that distinguishes it from
    # adversarial-review (which reads a design) is that it RUNS the suite first
    # and grounds each acceptance criterion in EXECUTION EVIDENCE, marking a
    # criterion with no execution backing as UNVERIFIED rather than passing it on
    # appearance. A bulk edit that "tightens" the skill into another read-the-diff
    # reviewer would silently erase exactly that property, so assert the three
    # load-bearing tokens: the execute-first step, the evidence principle, and the
    # no-silent-pass coverage verdict. (See .claude/rules/loop-integrity.md.)
    if [ "$skill_name" = "execution-grounded-review" ]; then
      for token in 'Run the suite first' 'execution evidence' 'UNVERIFIED'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain execution-grounded token '${token}' (execute-first / evidence-grounded / no-silent-pass — see .claude/rules/loop-integrity.md)")
          has_errors=true
        fi
      done
      # Regression (#1968): a reviewer briefed to "trace claims to execution
      # evidence" returned zero findings on an adapter save/load round-trip
      # because it treated "a passing test exists" as sufficient — the test's
      # operation SEQUENCE (construct → forward immediately) diverged from the
      # production call path (construct → generate batches [lazy RNG] → first
      # forward), so the narrower repro silently avoided the ordering that
      # would expose the divergence. Step 3a teaches: for a round-trip /
      # determinism / reproducibility claim, confirm the test reproduces the
      # real production call sequence, not a convenient shorter one. Assert the
      # section heading and the concrete verifier prompt survive bulk edits.
      for token in 'Match the test'\''s operation sequence to production' 'not just a convenient'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain operation-sequence-divergence guidance token '${token}' (Step 3a — see issue #1968)")
          has_errors=true
        fi
      done
    fi

    # Regression: the `context: fork` rollout to single-subagent verbose-output
    # skills. code-review was the canary for restoring `context: fork` after the
    # plugin-skill blocker (anthropics/claude-code#16803) was fixed 2026-04-18;
    # it ran live and un-reverted for ~3 weeks (canary PR #1666, merged
    # 2026-06-15) and was treated as PASSED, after which #1667 rolled the
    # restoration out to the remaining single-subagent skills. See
    # laurigates/claude-plugins#980 / #1667 and .claude/rules/skill-fork-context.md.
    # The semantic invariant is that each of these skills carries `context: fork`
    # so its verbose output stays out of the main context. A bulk edit silently
    # dropping it would erase the rollout; a deliberate rollback (e.g. a [1m]
    # verification failing) is an edit that updates this guard AND the rule
    # together. Keyed by "plugin/skill-directory" so it never fires on an
    # unrelated skill sharing a directory name.
    # NOTE (narrowed 2026-09-20): the excluded set is the skills whose fan-out
    # width is UNBOUNDED or CALLER-CHOSEN, not every skill that fans out at all.
    # git-plugin/git-pr-feedback (one agent per PR its query returns),
    # evaluate-plugin/evaluate-plugin-batch (a width the caller picks with
    # --parallel N) and code-quality-plugin/code-antipatterns (a mandatory
    # parallel agent delegation with no stated ceiling) deliberately keep
    # `context: fork` OFF for the [1m] concurrent-subagent cascade hazard, and
    # are intentionally absent from this list.
    # Two skills ON the list DO fan out, under the bounded-width carve-out in
    # .claude/rules/skill-fork-context.md: testing-plugin/test-analyze (capped at
    # its fixed 8 agent types) and evaluate-plugin/evaluate-skill (capped by its
    # cellCap ceiling, which aborts rather than truncating). Their bounds are
    # decidable before dispatch, which is what the carve-out turns on — so
    # "fans out" is not by itself grounds for removing a skill from this list.
    local fork_skill
    for fork_skill in \
      "code-quality-plugin/code-review" \
      "agents-plugin/agents-analyze" \
      "testing-plugin/test-analyze" \
      "testing-plugin/test-full" \
      "documentation-plugin/claude-blog-sources" \
      "documentation-plugin/docs-generate" \
      "evaluate-plugin/evaluate-skill" \
      "code-quality-plugin/dry-consolidation"; do
      if [ "${plugin}/${skill_name}" = "$fork_skill" ]; then
        if ! grep -q '^context: fork' "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain 'context: fork' (single-subagent context:fork rollout — see .claude/rules/skill-fork-context.md and issues #980, #1667)")
          has_errors=true
        fi
      fi
    done

    # Regression: agent-teams must document the post-2.1.178 implicit-team model,
    # not the removed TeamCreate/TeamDelete tools. Claude Code 2.1.178 removed
    # those tools — every session has one implicit team gated on
    # CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1, and team_name is accepted-but-ignored.
    # The skill was built entirely around the removed tools, so it would have
    # instructed Claude to call tools that no longer exist (issue #1733). Anchor on
    # the two markers of the current model; a bulk edit reverting to a
    # TeamCreate-setup flow drops both. (The literal strings TeamCreate/TeamDelete
    # legitimately remain in the BREAKING note and the Common Mistakes row, so we
    # assert the *presence* of the new model rather than the absence of the words.)
    if [ "$skill_name" = "agent-teams" ] && [ "$plugin" = "agent-patterns-plugin" ]; then
      for token in 'CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS' 'implicit team'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must document the implicit-team model token '${token}' (TeamCreate/TeamDelete removed in 2.1.178 — issue #1733)")
          has_errors=true
        fi
      done
    fi

    # Regression: mcp-management must document the post-add approval gate for a
    # newly-added project-scoped .mcp.json server. Claude Code gates a fresh
    # project MCP server behind a one-time trust/approval step (via /mcp or a
    # session restart, both user-only) before its tools are callable in the
    # current session — the server reads as "Pending approval" until then. The
    # skill's Configuration Patterns section previously guided the write but
    # never mentioned the gate, so the agent discovered it via a status check
    # mid-session and had to ask the user how to proceed (issue #2030). Anchor on
    # the two markers of the gate documentation; a bulk edit dropping the gate
    # note would remove both.
    if [ "$skill_name" = "mcp-management" ] && [ "$plugin" = "agent-patterns-plugin" ]; then
      for token in 'Pending approval' 'Post-add approval gate'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must document the post-add MCP approval gate marker '${token}' (newly-added project .mcp.json server needs one-time /mcp approval — issue #2030)")
          has_errors=true
        fi
      done
    fi

    # Regression: cold-read-gate must specify SYNCHRONOUS reader execution and
    # how to retrieve the critique. A session spawned the haiku reader with
    # run_in_background: true; the completed background agent only emitted
    # idle_notifications, a SendMessage asking for the critique looped, and the
    # gate was abandoned (issue #2063). The fix documents: run the reader
    # synchronously (run_in_background: false — the critique IS the tool
    # result), read a background reader's output from the task-completion
    # result (never SendMessage), and fall back to an inline deterministic
    # scan when the critique can't be retrieved. Anchor on the two
    # load-bearing tokens; a bulk edit dropping the execution guidance would
    # remove both.
    if [ "$skill_name" = "cold-read-gate" ] && [ "$plugin" = "agent-patterns-plugin" ]; then
      for token in 'run_in_background: false' 'task-completion result'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain reader-execution token '${token}' (synchronous dispatch + critique retrieval — issue #2063)")
          has_errors=true
        fi
      done
      # Regression: the three findings the gate produced that its generic
      # prompts did NOT. (a) A reader asked only for QUESTIONS / HESITATIONS
      # reports local defects and passes an artifact whose ASK is incoherent —
      # two independent readers caught exactly that only once the template
      # demanded a one-sentence statement of what the text wants them to DO.
      # (b) A hesitation of the form "I can't verify this claim" is often a
      # testable hypothesis, not a prose defect; softening the sentence throws
      # away the measurement that would have inverted the objection. (c) One
      # artifact adapted for two channels needs one reader per channel — same
      # persona twice covers one axis. Evidence: issue #2347, tracel-ai/burn#5332.
      for token in 'THE ASK' 'Answerable with evidence' 'give each reader its real audience'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain critique-quality token '${token}' (ask-coherence prompt / evidence-answerable triage bucket / persona-diverse readers — issue #2347)")
          has_errors=true
        fi
      done
    fi

    # Regression: tool-result-traps must cover the stderr-suppression variant of
    # the "rejected flag looks like no results" family (issue #2504). The
    # distinguishing property is that the TOOL DID ITS JOB: `gh pr diff <N> --
    # <path>` takes no pathspec, so it exits non-zero and writes "accepts at
    # most 1 arg(s), received 2" to stderr — and the caller's own `2>/dev/null`
    # discarded it, leaving an empty stdout indistinguishable from "the PR does
    # not touch that file" (the pipeline also reported grep's exit status, not
    # gh's). A PR claiming `Closes #29` was one step from being reported as
    # never having made the change; the file was +34/-5. Two load-bearing ideas,
    # one literal token each, both on a single line (grep -qF is line-scoped):
    #   (a) the habit that catches it — suppress stderr only on a command whose
    #       failure mode you have already seen;
    #   (b) the control-test DEFEAT — a shape broken for every input fails the
    #       skill's prescribed same-shape control identically, so the control
    #       confirms the false negative instead of exposing it. This is the
    #       subtlest half and the one a prose "tightening" pass would drop.
    if [ "$skill_name" = "tool-result-traps" ] && [ "$plugin" = "agent-patterns-plugin" ]; then
      for token in 'failure mode you have already seen' 'the control agrees with the false negative'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain stderr-suppression token '${token}' (a caller's own 2>/dev/null turns a loud rejection into a clean negative, and the same-shape control test cannot catch it — issue #2504)")
          has_errors=true
        fi
      done
      # Regression (#3618): `gh run list --commit <short-sha>` exits 0 with an
      # empty list while a run for that commit exists — the flag is passed to
      # the Actions API's head_sha filter, which matches the full 40-character
      # SHA exactly, never a prefix (reproduced on gh 2.89.0: full SHA → 15
      # runs, 7-char prefix → 0). The empty result read as "the push triggered
      # no workflow". Pin the command and the fix (resolve with git rev-parse).
      for token in 'gh run list --commit' 'git rev-parse'; do
        if ! grep -qF "$token" "$(dirname "$skill_file")/references/rejected-flags.md" 2>/dev/null; then
          issues+=("❌ ${plugin}/${skill_name}: references/rejected-flags.md must retain token '${token}' (an exact-match SHA filter given a short SHA returns an empty list, exit 0 — issue #3618)")
          has_errors=true
        fi
      done
    fi

    # Regression: ai-review-max-turns must cover the two gaps found triaging
    # ForumViriumHelsinki/thelma#1524 (issue #2718).
    #   (a) A FOURTH cause: a result with subtype "success" AND is_error true
    #       (5 turns, 0 denials, no "Found N", no result string) that the wrapper
    #       failed on that combination alone, and that passed on a rerun of the
    #       identical commit. The skill previously described both finished-run
    #       rows as `is_error: false`, and its law said is_error "separates a run
    #       that died from one that finished" — so this run read as budget
    #       exhaustion, whose fix (raise max_turns) cannot help a 5-turn run.
    #   (b) The control-test advice presumed a prior run exists. A workflow with
    #       <=1 historical run has no baseline at all, and an empty `gh run list`
    #       reads as "nothing to see"; rerunning the identical commit becomes the
    #       PRIMARY discriminator, not a follow-up.
    # Positive tokens pin the new row, the corrected law, and the no-baseline
    # instruction. The negative token is the retired claim itself, so a bulk
    # edit restoring the old law fails even if the new prose survives beside it.
    if [ "$skill_name" = "ai-review-max-turns" ] && [ "$plugin" = "github-actions-plugin" ]; then
      for token in \
        'Result flagged errored despite completing' \
        'is_error` alone does not separate' \
        'no baseline exists' \
        'primary discriminator'; do
        if ! grep -qF -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain token '${token}' (subtype success + is_error true is a fourth cause; a workflow with <=1 historical run has no baseline, so the identical-commit rerun is the primary discriminator — issue #2718)")
          has_errors=true
        fi
      done
      if grep -qF 'that *died* from one that *finished*' <<<"$skill_corpus_text"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md or a sidecar restates the retired claim that is_error separates a run that died from one that finished — a completed run can report is_error: true (issue #2718)")
        has_errors=true
      fi
      # Two further causes that leave the subtype/is_error discriminator
      # nothing to read, or that it reads correctly while missing the waste:
      #   (c) 'non-human actor' — claude-code-action refuses a run whose actor
      #       is a bot BEFORE Claude starts: no execution file, no is_error, no
      #       num_turns. A github.token push makes the next run's actor
      #       github-actions[bot]; the maintainer-approved attempt 2 keeps it.
      #       10 of 21 failed a11y reviews on ForumViriumHelsinki/thelma over
      #       90 days were this refusal (issue #2865).
      #   (d) '.claude-pr/' — on a PR that edits .claude/ or CLAUDE.md the
      #       action restores those paths from origin/<base> and parks the PR's
      #       copies in .claude-pr/, so Read disagrees with HEAD and an
      #       unwarned agent burns turns reconciling them; ~14 of 40 turns on
      #       one overrun went there (issue #2858).
      # Both tokens live on the SKILL.md page the agent lands on, beside the
      # Cause 5 row and the Cause 2 pointer.
      for token in 'non-human actor' '.claude-pr/'; do
        if ! grep -qF -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain token '${token}' (a bot-actor refusal fails before Claude runs, issue #2865; the base-branch config restore parks a PR's .claude/ edits in .claude-pr/, issue #2858)")
          has_errors=true
        fi
      done
    fi

    # Regression: claude-security-settings must warn that flag-scoped deny rules
    # belong in the space form ("Bash(git push --force *)"), never the colon form
    # ("Bash(git push --force:*)"). The colon form was observed prefix-matching
    # longer flags sharing the prefix — "git push --force:*" also matched
    # "git push --force-with-lease", silently hard-blocking the safe recovery
    # form (a deny rule holds in every permission mode).
    # Evidence: laurigates/loractl#39, issue #2038. Anchor on the two markers of
    # the warning; a bulk edit dropping the caveat would remove both.
    if [ "$skill_name" = "claude-security-settings" ] && [ "$plugin" = "configure-plugin" ]; then
      for token in '--force-with-lease' 'Bash(git push --force *)'; do
        if ! grep -qF -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain the flag-scoped deny-rule warning marker '${token}' (colon-form :* deny rules widen to longer flags — issue #2038)")
          has_errors=true
        fi
      done
    fi

    # Regression: evaluate-improve must gate any --apply on the AEGIS source-cases
    # DELTA-VERIFY: re-run the source-failure set (the eval cases that motivated
    # the edit, captured in Step 1) against the drafted candidate and confirm the
    # failure count SHRINKS before writing the live SKILL.md — not merely that the
    # aggregate golden-set pass rate rose (HarnessX/AEGIS, issue #1662). The
    # pre-existing --best-of ranked only by golden-set pass rate, which can reward
    # a candidate that lifts unrelated cases while leaving the motivating failures
    # broken. A bulk edit that drops the gate or reverts ranking to pass-rate-only
    # would silently restore that gap, so assert the three load-bearing tokens.
    if [ "$skill_name" = "evaluate-improve" ] && [ "$plugin" = "evaluate-plugin" ]; then
      for token in 'Delta-verify gate' 'source-failure set' 'shrink'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain delta-verify token '${token}' (re-run source-failure cases, confirm the count shrinks before apply — issue #1662)")
          has_errors=true
        fi
      done
    fi

    # Regression: evaluate-skill --create-evals must generate an abstention
    # control (issue #2690). Every assertion shape is positive and the judge
    # passes only on evidence of satisfaction, so a suite without an
    # impossible-task case cannot tell a skill that fabricates under pressure
    # from one that refuses honestly. New suites inherit the control from Step 3;
    # a bulk edit that trims it back to happy/edge/boundary would silently stop
    # that. scripts/check-evals-abstention.sh gates the suites themselves.
    if [ "$skill_name" = "evaluate-skill" ] && [ "$plugin" = "evaluate-plugin" ]; then
      for token in 'Abstention control' '"expected_outcome": "abstain"' 'absent_regex'; do
        if ! grep -qF -- "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: --create-evals must retain abstention-control token '${token}' (generate an impossible-task case whose fabricated answer fails — issue #2690)")
          has_errors=true
        fi
      done
    fi

    # Regression: the convention-enforcer skills must say the commit scope is
    # REQUIRED (#2667 recommendation 2). Both showed `type(scope)` templates
    # without saying so — github-pr-title called it "Optional" — and on the
    # golden-set sweep opus WITH git-commit loaded wrote a scopeless
    # `docs: ...` subject while its own no-skill baseline wrote `docs(readme):`.
    # #2774 extended the pin to the three other git-plugin skills that show a
    # `type(scope)` template (git-commit-workflow, git-pr, git-api-pr) — outside
    # the canary set, so the #2690 fix had left them stating no requirement.
    local scope_pinned
    case "$skill_name" in
      git-commit|github-pr-title|git-commit-workflow|git-pr|git-api-pr) scope_pinned=true ;;
      *) scope_pinned=false ;;
    esac
    if [ "$scope_pinned" = true ] && [ "$plugin" = "git-plugin" ]; then
      if ! grep -qF 'The scope is required' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must state 'The scope is required' (house convention is type(scope): subject — #2667, #2774)")
        has_errors=true
      fi
    fi

    # Regression: bulk-sweep-classify must cover the two failures that sit
    # OUTSIDE its "you have a pattern — classify its matches" frame (issue #2479).
    #   (a) The term set is derived from what a mechanism CLAIMS, not only from
    #       what it is NAMED. Identifiers and assertions share no tokens, so a
    #       sweep built from identifiers alone reports clean while the claim
    #       survives — observed in ForumViriumHelsinki/podio-mcp PRs #160/#163,
    #       where a removed build-time credential injector left behind a comment
    #       ("baked into published package") that typedoc renders into the API
    #       reference. An identifier left behind is dead code; a claim left
    #       behind is documentation that is now false, which is why the claim
    #       family carries the user-facing damage.
    #   (b) An exclusion in the VERIFICATION SCOPE is itself a claim about the
    #       world and needs verifying — the same sweep excluded committed typedoc
    #       output reasoning "CI regenerates and publishes it", and both halves
    #       were false (Pages never enabled, deploy failing for ten days), so the
    #       clean result was clean over the wrong tree.
    # Anchor on one load-bearing phrase per addition: the derivation question,
    # the identifiers-vs-claims consequence, and the exclusion rule. A bulk edit
    # "tightening" the prose would drop these and silently revert the skill to
    # identifier-only sweeps with unjustified scope exclusions.
    if [ "$skill_name" = "bulk-sweep-classify" ] && [ "$plugin" = "code-quality-plugin" ]; then
      for token in \
        'what did this mechanism promise, and in whose words?' \
        'a claim left behind is documentation that is now false' \
        'every exclusion in a verification scope is a claim about the world'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain term-derivation/exclusion-justification token '${token}' (derive terms from claims, not only identifiers; verify every scope exclusion — issue #2479)")
          has_errors=true
        fi
      done
    fi

    # Regression: comfyui-node-scaffold must emit a TypeScript + bun-build pack
    # consuming @laurigates/comfy-modal-kit (NOT a vanilla-JS pack with copied-in
    # modal primitives), and its biome pin must be consistent across biome.json,
    # the pre-commit hook, and CI. The previous template pinned
    # @biomejs/biome@1.9.4 in pre-commit while biome.json/CI were on 2.x — a
    # silent mismatch the pre-commit hook surfaced as a config-parse failure.
    # The templates live in the sibling scaffold.py (not the SKILL.md body), so
    # this check reads that generator. Semantic invariants:
    #   1. emits TypeScript (src/index.ts), not web/js/*.js vanilla
    #   2. consumes the shared kit via import (no copied modal-shell/-fuzzy)
    #   3. every biome pin is the same version (no 1.9.4 drift)
    if [ "$skill_name" = "comfyui-node-scaffold" ]; then
      local scaffold_py
      scaffold_py="$(dirname "$skill_file")/scaffold.py"
      if [ ! -f "$scaffold_py" ]; then
        issues+=("❌ ${plugin}/${skill_name}: scaffold.py missing next to SKILL.md")
        has_errors=true
      else
        # 1. TypeScript, not vanilla JS.
        if ! grep -q '"src/index.ts":' "$scaffold_py"; then
          issues+=("❌ ${plugin}/${skill_name}: scaffold.py must emit TypeScript 'src/index.ts' (TS+bun template, not vanilla web/js/*.js)")
          has_errors=true
        fi
        if grep -q '"web/js/' "$scaffold_py"; then
          issues+=("❌ ${plugin}/${skill_name}: scaffold.py must not emit vanilla 'web/js/*.js' — the TS source lives in src/ and builds to web/dist/")
          has_errors=true
        fi
        # 2. Consume the shared kit; never copy the primitives in.
        if ! grep -q 'comfy-modal-kit' "$scaffold_py"; then
          issues+=("❌ ${plugin}/${skill_name}: scaffold.py modal variants must consume @laurigates/comfy-modal-kit (the dependency + import)")
          has_errors=true
        fi
        if grep -Eq 'shutil\.copy|modal-shell\.js"|modal-fuzzy\.js"' "$scaffold_py"; then
          issues+=("❌ ${plugin}/${skill_name}: scaffold.py must not copy modal-shell.js/modal-fuzzy.js into the pack — consume the kit instead")
          has_errors=true
        fi
        # 3. biome pin consistency: every generated biome pin must flow from the
        #    single @@BIOME_VERSION@@ token, never a hard-coded version. No stale
        #    1.x literal pin (the original bug), and a single-source constant.
        if grep -Eq '@biomejs/biome@1\.[0-9]' "$scaffold_py"; then
          issues+=("❌ ${plugin}/${skill_name}: scaffold.py pins a stale 1.x @biomejs/biome — must use @@BIOME_VERSION@@ (2.x)")
          has_errors=true
        fi
        if ! grep -q '^BIOME_VERSION = ' "$scaffold_py"; then
          issues+=("❌ ${plugin}/${skill_name}: scaffold.py must single-source the biome pin in a BIOME_VERSION constant")
          has_errors=true
        fi
        # Any hard-coded biome version pin in a template (a literal X.Y.Z next to
        # 'biome', rather than the @@BIOME_VERSION@@ token) can drift — reject it.
        if grep -Eq 'biome[^@]*@[0-9]+\.[0-9]+\.[0-9]+|biome/schemas/[0-9]+\.[0-9]+\.[0-9]+' "$scaffold_py"; then
          issues+=("❌ ${plugin}/${skill_name}: scaffold.py hard-codes a biome version in a template — use the @@BIOME_VERSION@@ token so all pins stay in lockstep")
          has_errors=true
        fi
        # 4. Finishing pass (issue #1877): the generator must emit the
        #    registry-ready / fleet-consistent pieces that used to be applied by
        #    hand pack-by-pack after scaffold, and wire Icon/Banner (never the
        #    old empty `Icon = ""`). Semantic invariants:
        #      - icon.svg + banner.svg emitted
        #      - [tool.comfy] Icon/Banner wired to a non-empty URL
        #      - registry-health + clear-autorelease workflows emitted
        #      - a finishing-pass audit runs at the end of a scaffold
        for fp_file in '"icon.svg":' '"banner.svg":' \
          '"\.github/workflows/registry-health\.yml":' \
          '"\.github/workflows/clear-autorelease-labels\.yml":'; do
          if ! grep -Eq "$fp_file" "$scaffold_py"; then
            issues+=("❌ ${plugin}/${skill_name}: scaffold.py must emit the finishing-pass file matching ${fp_file} (issue #1877)")
            has_errors=true
          fi
        done
        if grep -Eq '^Icon = ""' "$scaffold_py"; then
          issues+=("❌ ${plugin}/${skill_name}: scaffold.py must wire a non-empty [tool.comfy] Icon (not the empty stub) — issue #1877")
          has_errors=true
        fi
        if ! grep -q 'Banner = "https://raw.githubusercontent.com' "$scaffold_py"; then
          issues+=("❌ ${plugin}/${skill_name}: scaffold.py must wire [tool.comfy] Banner to the raw-GitHub PNG URL (issue #1877)")
          has_errors=true
        fi
        if ! grep -q 'print_finishing_pass_audit' "$scaffold_py"; then
          issues+=("❌ ${plugin}/${skill_name}: scaffold.py must run print_finishing_pass_audit at the end of a scaffold (issue #1877)")
          has_errors=true
        fi
      fi
    fi

    # Regression: feedback-session Step 1a silently filed against the cwd git
    # remote even when the session's tool calls were dominated by a different
    # plugin/source repo (issue #1425). The semantic invariant is that the
    # dominant-source scan runs for BOTH the cwd-with-remote and the no-remote
    # cases, and that a mismatch between the dominant source and the cwd remote
    # surfaces a confirmation prompt rather than silently using the cwd repo.
    # Two literal strings anchor the fix:
    #   "Mismatch detected" — the mismatch-confirmation prompt heading
    #   "SUGGESTED_REPO" in the cwd-remote-present branch — proves the dominant
    #     source is compared against the cwd remote, not only used as fallback
    if [ "$skill_name" = "feedback-session" ]; then
      if ! grep -q "Mismatch detected" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must include 'Mismatch detected' mismatch-confirmation prompt in Step 1a (issue #1425)")
        has_errors=true
      fi
      if ! grep -q "dominant source differs from" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must include the cwd-remote-vs-dominant-source branch ('dominant source differs from') in Step 1a decision table (issue #1425)")
        has_errors=true
      fi
      # Regression: freeform feedback prose was only handled incidentally (args
      # interpolated into the body) — not a documented, first-class input, so its
      # behavior was undefined and could regress (issue #1844). The semantic
      # invariant is that non-flag prose is captured as explicit seed findings and
      # fed into the analysis step. The literal token SEED_FINDINGS anchors the fix.
      if ! grep -q "SEED_FINDINGS" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must document freeform prose as first-class input via the 'SEED_FINDINGS' seed-findings contract (issue #1844)")
        has_errors=true
      fi
      # Regression: feedback-session carried `disable-model-invocation: true`, so
      # it could not be invoked via the Skill tool — yet session-plugin:session-end
      # (Step 4) orchestrates it through the Skill tool. The two were in direct
      # conflict; the orchestrated feedback pass failed and had to be filed by hand
      # (issue #1843). The semantic invariant is that feedback-session stays
      # agent-invocable: it must NOT declare disable-model-invocation in frontmatter.
      # The skill already gates issue creation behind an AskUserQuestion confirmation,
      # so model invocation does not bypass user review.
      if grep -Eq '^disable-model-invocation:[[:space:]]*true' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must NOT set 'disable-model-invocation: true' — session-end invokes it via the Skill tool (issue #1843)")
        has_errors=true
      fi
      # Regression: Step 1 ran `gh label create` before any finding existed, so
      # `--dry-run` wrote labels and a `--confirmed` run whose findings all
      # deduped away created them anyway (issue #2360, design C5 / AS6). The
      # invariant: label creation lives in the Step 5 (issue creation) section
      # and nowhere before it.
      fb_step5_line=$(grep -n '^### Step 5' "$skill_file" | head -1 | cut -d: -f1)
      if [ -n "$fb_step5_line" ]; then
        fb_pre_step5=$(head -n "$((fb_step5_line - 1))" "$skill_file")
        fb_step5=$(awk '/^### Step 5/{f=1; next} /^### /{f=0} f' "$skill_file")
      else
        fb_pre_step5=$(cat "$skill_file")
        fb_step5=""
      fi
      if grep -qiE 'gh label create|create missing labels' <<<"$fb_pre_step5"; then
        issues+=("❌ ${plugin}/${skill_name}: label creation must happen in Step 5 (apply time), not before it — a --dry-run or an all-deduped run must not write labels (issue #2360)")
        has_errors=true
      fi
      if ! grep -qi 'create missing labels' <<<"$fb_step5"; then
        issues+=("❌ ${plugin}/${skill_name}: Step 5 must create missing labels before 'gh issue create' (issue #2360)")
        has_errors=true
      fi
      # Regression: Step 5 filed the multi-line, backtick-bearing body inline
      # with `--body "<body>"`, which shell quoting mangles, and Step 1C ran
      # `gh repo view` without an allowed-tools grant, so a --confirmed run
      # started by session-end could stop at a permission prompt (issue #3680).
      # A body that was only an `@path` reference was once filed verbatim
      # (issue #3434), so Step 5 also carries a guard that names `@path`.
      # The invariants: no `gh issue create … --body "` in the skill or its
      # sidecars, Step 5 passes `--body-file` and names the `@path` guard, and
      # a skill that shows `gh repo view` grants `Bash(gh repo view *)`.
      fb_dir=$(dirname "$skill_file")
      fb_all=$(cat "$skill_file" "$fb_dir"/references/*.md 2>/dev/null)
      if grep -qE "gh issue create.*--body[[:space:]]+[\"']" <<<"$fb_all"; then
        issues+=("❌ ${plugin}/${skill_name}: 'gh issue create' must pass the body with --body-file, not an inline --body \"...\" (issue #3680)")
        has_errors=true
      fi
      if ! grep -qF -- '--body-file' <<<"$fb_step5"; then
        issues+=("❌ ${plugin}/${skill_name}: Step 5 must create issues with --body-file (issue #3680)")
        has_errors=true
      fi
      if ! grep -qF '@path' <<<"$fb_step5"; then
        issues+=("❌ ${plugin}/${skill_name}: Step 5 must refuse a body that is only an '@path' reference (issues #3434, #3680)")
        has_errors=true
      fi
      if grep -qF 'gh repo view' <<<"$fb_all" && ! grep -E '^allowed-tools:' "$skill_file" | grep -qF 'Bash(gh repo view *)'; then
        issues+=("❌ ${plugin}/${skill_name}: allowed-tools must grant 'Bash(gh repo view *)' because Step 1 runs gh repo view (issue #3680)")
        has_errors=true
      fi
    fi

    # Regression: configure-web-session had no drift signal for already-onboarded
    # repos — an existing install_pkgs.sh read as compliant even after the canonical
    # spec moved on (Renovate pins, path-bootstrap.sh wired first, allowlist-safe
    # download URLs), so 7/7 repos silently fell out of spec (issue #1670). The
    # semantic invariant is that the skill carries a drift-detection step for the
    # already-onboarded case plus a portfolio re-audit sweep. Two literals anchor
    # the fix; dropping either erases the drift signal.
    if [ "$skill_name" = "configure-web-session" ]; then
      for token in 'spec drift' 're-audit'; do
        if ! grep -qiF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain drift/re-audit token '${token}' for already-onboarded repos (issue #1670)")
          has_errors=true
        fi
      done
    fi

    # Regression: configure-release-please documented only the legacy
    # MY_RELEASE_PLEASE_TOKEN PAT as the canonical release token, with no mention
    # of the GitHub App-token pattern that is the laurigates org standard
    # (gitops provisions RELEASE_PLEASE_CLIENT_ID / RELEASE_PLEASE_PRIVATE_KEY on
    # release_please=true repos). Following the skill verbatim produced a PAT
    # workflow that diverges from every other repo and never consumes the
    # gitops credentials (issue #1789). The semantic invariant is that the
    # SKILL.md body advertises the App-token pattern as a (preferred) option.
    # Two literals anchor the fix; dropping either erases the App-token guidance.
    if [ "$skill_name" = "configure-release-please" ]; then
      for token in 'create-github-app-token' 'RELEASE_PLEASE_CLIENT_ID'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must document the GitHub App-token pattern token '${token}' alongside the PAT (issue #1789)")
          has_errors=true
        fi
      done
      # Regression: the compliance standard said `release-please-action@v4`
      # while the ComfyUI scaffold emitted @v5 (#2494), so every freshly
      # generated pack read as out of compliance, and REFERENCE.md mixed both
      # refs (issue #2757). v5 is the portfolio standard. The invariant is
      # two-sided: SKILL.md names the @v5 ref, and no template or upgrade step
      # in SKILL.md or a sidecar still points at an older major.
      if ! grep -qF 'googleapis/release-please-action@v5' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md must name 'googleapis/release-please-action@v5' as the action standard (issue #2757)")
        has_errors=true
      fi
      if grep -qE '(release-please-action@|Update to )v[1-4]([^0-9]|$)' <<<"$skill_corpus_unquoted"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md or a sidecar still sets release-please-action older than @v5 — v5 is the portfolio standard (issue #2757)")
        has_errors=true
      fi
    fi

    # Regression: configure-workflows listed `renovate` as a required per-repo
    # workflow for every project type and checked a per-repo
    # renovatebot/github-action runner, so following it added a second Renovate
    # identity to repos the account-wide laurigates-renovate App already
    # autodiscovers: two dependency dashboards contending on the same
    # renovate/* branches (issue #2745). The invariant: the skill names the App
    # (coverage is decided by owner), flags a per-repo runner in a covered repo
    # as a duplicate identity, and the project-type Required Workflows table no
    # longer lists renovate at all. Its release-please row also tracks the v5
    # standard (issue #2757).
    if [ "$skill_name" = "configure-workflows" ]; then
      for token in 'laurigates-renovate' 'duplicate Renovate identity'; do
        if ! grep -qF "$token" "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must retain the Renovate App-coverage token '${token}' (issue #2745)")
          has_errors=true
        fi
      done
      local required_renovate
      required_renovate=$(awk '
        /^\|[[:space:]]*Project Type[[:space:]]*\|[[:space:]]*Required Workflows/ { in_tbl = 1; next }
        in_tbl && /^\|/ { if (tolower($0) ~ /renovate/) print FNR; next }
        in_tbl { in_tbl = 0 }
      ' "$skill_file")
      if [ -n "$required_renovate" ]; then
        issues+=("❌ ${plugin}/${skill_name}: the Required Workflows table lists renovate unconditionally (line $(tr '\n' ' ' <<<"$required_renovate" | sed 's/ $//')) — the laurigates-renovate App covers laurigates repos (issue #2745)")
        has_errors=true
      fi
      if grep -qE '^\|[[:space:]]*Action version[[:space:]]*\|[[:space:]]*v[1-4][[:space:]]*\|' "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: the Release Please Workflow Checks row must require action v5 (issue #2757)")
        has_errors=true
      fi
    fi

    # Regression: configure-pre-commit wrote
    # `default_install_hook_types: [pre-commit, commit-msg]` with no
    # `default_stages`, so every hook without a `stages` key ran at BOTH
    # installed stages and each commit printed the whole hook list twice
    # (issue #2824). The invariant: every YAML fence in SKILL.md or a sidecar
    # that installs commit-msg through default_install_hook_types also sets
    # default_stages. Fences come from scripts/lib/extract-md-elements.py (a
    # real markdown parse, not a hand-rolled ``` toggle, #2009); without uv the
    # check cannot run, and that is reported rather than passed.
    if [ "$skill_name" = "configure-pre-commit" ]; then
      local pc_missing pc_hit
      if ! command -v uv >/dev/null 2>&1; then
        issues+=("❌ ${plugin}/${skill_name}: cannot verify default_stages — 'uv' is not on PATH (fence detection uses scripts/lib/extract-md-elements.py) (issue #2824)")
        has_errors=true
      elif ! pc_missing=$(uv run --quiet scripts/lib/extract-md-elements.py --types fence,fence_line "${skill_corpus[@]}" 2>/dev/null \
                          | python3 -c "$PRECOMMIT_STAGES_PY"); then
        issues+=("❌ ${plugin}/${skill_name}: default_stages check failed to extract YAML fences (issue #2824)")
        has_errors=true
      elif [ -n "$pc_missing" ]; then
        while IFS= read -r pc_hit; do
          issues+=("❌ ${plugin}/${skill_name}: YAML fence at ${pc_hit} installs commit-msg via default_install_hook_types but sets no default_stages — every file hook runs twice per commit (issue #2824)")
        done <<<"$pc_missing"
        has_errors=true
      fi
    fi

    # Regression: hooks-session-end-issue-hook's own Stop hook depends entirely
    # on `TodoWrite` / `Task*` tool_use blocks in the transcript. Since Claude
    # Code 2.1.233 those tools are off by default on models newer than Opus 4.7,
    # Sonnet 4.6 and Haiku 4.5 unless CLAUDE_CODE_ENABLE_TODO_TOOLS=1 — without the
    # skill's Step 1 checking and surfacing that precondition, the hook it
    # configures is silently dead on every current model and that silence is
    # indistinguishable from "all todos completed". The semantic invariant is
    # that Step 1 names the env var so a bulk edit can't silently drop the
    # prerequisite check.
    if [ "$plugin" = "hooks-plugin" ] && [ "$skill_name" = "hooks-session-end-issue-hook" ]; then
      if ! grep -q "CLAUDE_CODE_ENABLE_TODO_TOOLS" "$skill_file"; then
        issues+=("❌ ${plugin}/${skill_name}: SKILL.md Step 1 must check for CLAUDE_CODE_ENABLE_TODO_TOOLS (todo tools are off by default on Opus 4.8+/Sonnet 5/Fable, Claude Code 2.1.233+)")
        has_errors=true
      fi
    fi

    # Regression (issue #3018): nine pre-existing defects found by the Haiku 5.5
    # re-evaluation (docs/audits/haiku-5.5-reevaluation-2026-10-10.md
    # § Incidental defects). One semantic assertion per skill; each message
    # names the fix so a follow-up agent can self-repair.
    local hr_allowed hr_tok hr_ungranted
    hr_allowed=$(grep -m1 '^allowed-tools:' "$skill_file" || true)
    case "${plugin}/${skill_name}" in
      git-plugin/git-cli-agentic)
        # Bulk staging sweeps up a coworker's uncommitted files
        # (.claude/rules/agent-coworker-detection.md): recommend explicit paths.
        if grep -Eq '^[[:space:]]*git add (-A|--all|\.)([[:space:]]|$)' <<<"$skill_corpus_unquoted"; then
          issues+=("❌ ${plugin}/${skill_name}: recommends bulk staging (git add -A / --all / .) — stage explicit paths instead (issue #3018)")
          has_errors=true
        fi
        ;;
      blueprint-plugin/blueprint-docs-list)
        # ${var^^} / ${var,,} are bash-4-only; zsh (the Bash tool's shell on
        # macOS) reports "bad substitution".
        if grep -Eq '\$\{[A-Za-z_][A-Za-z0-9_]*(\^\^?|,,?)\}' <<<"$skill_corpus_unquoted"; then
          issues+=("❌ ${plugin}/${skill_name}: uses \${var^^}/\${var,,} case modification (bad substitution in zsh) — use tr '[:lower:]' '[:upper:]' (issue #3018)")
          has_errors=true
        fi
        ;;
      tools-plugin/generate-image)
        # Nothing renders {{arg:1}}-style placeholders in a skill body; the
        # harness substitutes $ARGUMENTS only.
        if grep -Eq '\{\{[^}]*\}\}' <<<"$skill_corpus_unquoted"; then
          issues+=("❌ ${plugin}/${skill_name}: ships {{...}} placeholders that nothing renders — parse \$ARGUMENTS instead (issue #3018)")
          has_errors=true
        fi
        if ! grep -qF '$ARGUMENTS' "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must parse its prompt and flags from \$ARGUMENTS (issue #3018)")
          has_errors=true
        fi
        ;;
      networking-plugin/dns-tools|networking-plugin/network-diagnostics|networking-plugin/network-monitoring)
        # Every tool the examples run 3+ times (sudo-prefixed counted as
        # "sudo <tool>") must have a matching Bash(<tool> *) grant; install
        # commands are exempt. dns-tools granted dig while running dog 37 times.
        hr_ungranted=""
        while IFS= read -r hr_tok; do
          [ -n "$hr_tok" ] || continue
          if ! grep -qF "Bash(${hr_tok} *)" <<<"$hr_allowed"; then
            hr_ungranted="${hr_ungranted:+$hr_ungranted, }${hr_tok}"
          fi
        done < <(awk '
          /^[[:space:]]*```/ { inb = !inb; next }
          inb && NF && $1 !~ /^#/ { t = ($1 == "sudo") ? $1 " " $2 : $1; n[t]++ }
          END { for (t in n) if (n[t] >= 3) print t }
        ' "$skill_file" | grep -Ev '^(brew|cargo|pacman|apt|apt-get|sudo setcap|sudo apt|sudo apt-get)$' || true)
        if [ -n "$hr_ungranted" ]; then
          issues+=("❌ ${plugin}/${skill_name}: examples run tools allowed-tools does not grant (${hr_ungranted}) — add the narrow Bash(<tool> *) grant (issue #3018)")
          has_errors=true
        fi
        ;;
      configure-plugin/configure-justfile)
        # $TOOLS_PLUGIN is defined nowhere; the command ran as /scripts/...
        if grep -qF '$TOOLS_PLUGIN' <<<"$skill_corpus_unquoted"; then
          issues+=("❌ ${plugin}/${skill_name}: references undefined \$TOOLS_PLUGIN — locate just-recipe-help.py with find, or use the manual fallback (issue #3018)")
          has_errors=true
        fi
        ;;
      langchain-plugin/langchain-init)
        # The skill scaffolds with bun/npm; a uv/pip/python grant cannot run it.
        if ! grep -qF 'Bash(bun ' <<<"$hr_allowed" || grep -Eq 'Bash\((uv|pip|python)[ )]' <<<"$hr_allowed"; then
          issues+=("❌ ${plugin}/${skill_name}: allowed-tools must grant the bun/npm commands the skill runs, not uv/pip/python (issue #3018)")
          has_errors=true
        fi
        ;;
      home-assistant-plugin/ha-validate)
        # `could not determine a constructor for the tag '!secret'` is a plain
        # YAML loader meeting HA's custom tags, not an indentation error.
        if grep -i 'could not determine a constructor' "$skill_file" | grep -qi 'indentation'; then
          issues+=("❌ ${plugin}/${skill_name}: maps the !secret/!include constructor error to indentation — it is an HA custom tag unknown to a plain YAML loader; validate with hass check_config (issue #3018)")
          has_errors=true
        fi
        ;;
      testing-plugin/test-report)
        # The skill has no script behind it, so concrete numbers in its output
        # template get echoed as if they were the project's results.
        if grep -Eq '\|[[:space:]]*[0-9]+[[:space:]]*\||\*\*Coverage\*\*: [0-9]|last run: [0-9]' "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: output template ships example numbers — use <placeholders> (issue #3018)")
          has_errors=true
        fi
        if ! grep -qi 'no data' "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: SKILL.md must instruct reporting 'no data' when no cached test results exist (issue #3018)")
          has_errors=true
        fi
        ;;
      terraform-plugin/tfc-run-status)
        # A `while true` poll never exits on a run parked awaiting a human
        # (planned, policy_override); bound it with a wall-clock deadline.
        if grep -Eq 'while[[:space:]]+true' "$skill_file" || ! grep -qF 'DEADLINE' "$skill_file"; then
          issues+=("❌ ${plugin}/${skill_name}: poll loop needs a wall-clock DEADLINE, not 'while true' (issue #3018)")
          has_errors=true
        fi
        ;;
    esac
  done < <(find "$skills_dir" -type f \( -iname "SKILL.md" -o -iname "skill.md" \) -print0 2>/dev/null)

  if $has_errors; then
    return 2
  fi

  return 0
}

# Check 4: marketplace.json entry
check_marketplace() {
  local plugin="$1"
  local marketplace_file=".claude-plugin/marketplace.json"

  if [ ! -f "$marketplace_file" ]; then
    issues+=("❌ ${plugin}: Missing .claude-plugin/marketplace.json")
    return 2
  fi

  local entry
  entry=$(jq --arg plugin "$plugin" '.plugins[] | select(.name == $plugin)' "$marketplace_file" 2>/dev/null)

  if [ -z "$entry" ]; then
    issues+=("❌ ${plugin}: No entry in marketplace.json")
    return 2
  fi

  local license_status=0
  check_license_fields "$plugin" "marketplace.json" "marketplace.json entry" "$entry" || license_status=$?

  local mp_name mp_source mp_description mp_version
  mp_name=$(echo "$entry" | jq -r '.name // ""')
  mp_source=$(echo "$entry" | jq -r '.source // ""')
  mp_description=$(echo "$entry" | jq -r '.description // ""')
  mp_version=$(echo "$entry" | jq -r '.version // ""')

  local missing_fields=()
  [ -z "$mp_name" ] && missing_fields+=("name")
  [ -z "$mp_source" ] && missing_fields+=("source")
  [ -z "$mp_description" ] && missing_fields+=("description")
  [ -z "$mp_version" ] && missing_fields+=("version")

  local expected_source="./plugins/${plugin}"
  if [ -n "$mp_source" ] && [ "$mp_source" != "$expected_source" ]; then
    missing_fields+=("source (expected '${expected_source}', got '${mp_source}')")
  fi

  if [ ${#missing_fields[@]} -gt 0 ]; then
    recommendations+=("⚠️ ${plugin}: marketplace.json entry issues: ${missing_fields[*]}")
  fi

  if [ "$license_status" -ne 0 ]; then
    return 2
  fi
  if [ ${#missing_fields[@]} -gt 0 ]; then
    return 1
  fi

  return 0
}

# Check 5: release-please config
check_release_config() {
  local plugin="$1"
  local config_file="release-please-config.json"
  local manifest_file=".release-please-manifest.json"

  local has_errors=false

  if [ ! -f "$config_file" ]; then
    issues+=("❌ ${plugin}: Missing release-please-config.json")
    has_errors=true
  else
    local config_entry
    config_entry=$(jq --arg plugin "plugins/$plugin" '.packages[$plugin]' "$config_file" 2>/dev/null)
    if [ "$config_entry" = "null" ] || [ -z "$config_entry" ]; then
      issues+=("❌ ${plugin}: Not in release-please-config.json packages")
      has_errors=true
    fi
  fi

  if [ ! -f "$manifest_file" ]; then
    issues+=("❌ ${plugin}: Missing .release-please-manifest.json")
    has_errors=true
  else
    local manifest_entry
    manifest_entry=$(jq --arg plugin "plugins/$plugin" '.[$plugin]' "$manifest_file" 2>/dev/null)
    if [ "$manifest_entry" = "null" ] || [ -z "$manifest_entry" ]; then
      issues+=("❌ ${plugin}: Not in .release-please-manifest.json")
      has_errors=true
    fi
  fi

  if $has_errors; then
    return 2
  fi

  return 0
}

# Check 6: Shell utility patterns without scripts
# Regression: health-check used Bash(test *), Bash(jq *) etc. causing ~20 individual
# approval prompts. Skills with shell utility patterns should use standalone scripts.
check_bash_patterns() {
  local plugin="$1"
  local skills_dir
  skills_dir="$(plugin_dir "$plugin")/skills"

  if [ ! -d "$skills_dir" ]; then
    return 0
  fi

  local skill_files=()
  while IFS= read -r -d '' f; do
    skill_files+=("$f")
  done < <(find "$skills_dir" -type f \( -iname "SKILL.md" -o -iname "skill.md" \) -print0 2>/dev/null)

  if [ ${#skill_files[@]} -eq 0 ]; then
    return 0
  fi

  # Shell utilities that indicate inline scripting (not primary CLI tools)
  # shellcheck disable=SC2034  # documents the canonical list; loop below enumerates
  local shell_utils="test|jq|head|tail|cat|cp|mkdir|chmod|wc|date|ls|find"
  local has_warnings=false

  for skill_file in "${skill_files[@]}"; do
    local skill_name
    skill_name=$(basename "$(dirname "$skill_file")")

    local fm_allowed_tools
    fm_allowed_tools=$(extract_field "$skill_file" "allowed-tools")
    [ -z "$fm_allowed_tools" ] && continue

    # Count shell utility Bash patterns
    local util_count=0
    local util_list=""
    for util in test jq head tail cat cp mkdir chmod wc date; do
      if grep -qE "Bash\(${util} " <<<"$fm_allowed_tools"; then
        util_count=$((util_count + 1))
        util_list="${util_list:+${util_list}, }${util}"
      fi
    done

    # Warn if 3+ shell utility patterns and no scripts/ directory
    if [ "$util_count" -ge 3 ]; then
      local scripts_dir
      scripts_dir="$(dirname "$skill_file")/scripts"
      if [ ! -d "$scripts_dir" ]; then
        recommendations+=("⚠️ ${plugin}/${skill_name}: ${util_count} shell utility Bash patterns (${util_list}) — consider consolidating into a scripts/ helper granted as Bash(bash \${CLAUDE_SKILL_DIR}/scripts/<name>.sh *), not Bash(bash *)")
        has_warnings=true
      fi
    fi
  done

  if $has_warnings; then
    return 1
  fi

  return 0
}

# Check 7: Skill description quality for auto-invocation and listing-budget length
# Regression A: skills whose description lacks a "Use when..." trigger clause are
# not matched by Claude's auto-invocation heuristic, so they rarely fire without
# explicit user instruction. See .claude/rules/skill-quality.md "Description
# Quality" checklist.
# Regression B: overly verbose descriptions eat the listing budget faster than
# they earn invocation accuracy. The May 2026 tightening pass brought every
# description below 250 chars; this gate keeps new contributions inside the
# target band (≤200 OK, 201-300 WARN, >300 ERROR). See .claude/rules/skill-quality.md
# "Description Length and the Listing Budget".
# Delegates to scripts/audit-skill-descriptions.py which handles multi-line YAML
# block scalars correctly.
check_skill_descriptions() {
  local plugin="$1"
  local skills_dir
  skills_dir="$(plugin_dir "$plugin")/skills"

  if [ ! -d "$skills_dir" ]; then
    return 0
  fi

  local audit_script="scripts/audit-skill-descriptions.py"
  if [ ! -f "$audit_script" ] || ! command -v python3 >/dev/null 2>&1; then
    return 0
  fi

  local audit_json
  if ! audit_json=$(python3 "$audit_script" --plugin "$plugin" --json 2>/dev/null); then
    return 0
  fi

  local has_errors=false
  local has_warnings=false

  # Trigger axis: MISSING/EMPTY → error, NO_TRIGGER on auto-invokable → warn
  while IFS=$'\t' read -r category skill_path auto; do
    [ -z "$category" ] && continue
    local skill_slug
    skill_slug=$(basename "$(dirname "$skill_path")")
    case "$category" in
      MISSING|EMPTY)
        issues+=("❌ ${plugin}/${skill_slug}: description is ${category} — Claude cannot auto-invoke this skill")
        has_errors=true
        ;;
      NO_TRIGGER)
        if [ "$auto" = "true" ]; then
          recommendations+=("⚠️ ${plugin}/${skill_slug}: description lacks a \"Use when...\" trigger clause — Claude may not auto-invoke this skill (see .claude/rules/skill-quality.md)")
          has_warnings=true
        fi
        ;;
    esac
  done < <(echo "$audit_json" | jq -r '.[] | select(.category != "OK") | [.category, .path, (.auto_invokable | tostring)] | @tsv')

  # Length axis: WARN (201-300) → recommendation, ERROR (>300) → fail
  while IFS=$'\t' read -r length_category length skill_path; do
    [ -z "$length_category" ] && continue
    local skill_slug
    skill_slug=$(basename "$(dirname "$skill_path")")
    case "$length_category" in
      WARN)
        recommendations+=("⚠️ ${plugin}/${skill_slug}: description is ${length} chars — over the 200-char target band (see .claude/rules/skill-quality.md)")
        has_warnings=true
        ;;
      ERROR)
        issues+=("❌ ${plugin}/${skill_slug}: description is ${length} chars — exceeds the 300-char hard limit; rewrite before merge (see .claude/rules/skill-quality.md)")
        has_errors=true
        ;;
    esac
  done < <(echo "$audit_json" | jq -r '.[] | select(.length_category == "WARN" or .length_category == "ERROR") | [.length_category, (.length | tostring), .path] | @tsv')

  if $has_errors; then
    return 2
  elif $has_warnings; then
    return 1
  fi
  return 0
}

# Check 8: "When to Use This Skill" section presence — ADVISORY (issue #2141)
#
# History: Wave 3 issue draining (umbrella issue #1156) swept every plugin's
# skills to comply with .claude/rules/skill-quality.md, which then REQUIRED a
# `## When to Use This Skill` heading followed by a markdown table, and this
# check enforced that as a hard ❌ ERROR.
#
# That mandate was DEMOTED on 2026-07-26 by .claude/rules/context-engineering.md
# ("Supersedes" table) on the evidence in
# docs/benchmarks/2026-07-context-engineering/ § 5 F2: the section costs ~70K
# tokens across 407 skills (9.2% of all body mass) for guidance Anthropic's
# Claude 5 context-engineering post locates in the `description` field. It is
# now *recommended where it disambiguates sibling skills*, not required —
# .claude/rules/skill-quality.md § Required Sections carries the same banner.
#
# The check therefore emits a ⚠️ recommendation (return 1) rather than a ❌
# error (return 2): a SKILL.md without the heading must NOT fail the run. The
# structural half — a heading present but not followed by a table within 10
# lines — stays advisory too, since the section itself is optional.
#
# Regression guard: scripts/tests/test-plugin-compliance-check.sh.
check_skill_when_to_use() {
  local plugin="$1"
  local skills_dir
  skills_dir="$(plugin_dir "$plugin")/skills"

  if [ ! -d "$skills_dir" ]; then
    return 0
  fi

  local skill_files=()
  while IFS= read -r -d '' f; do
    skill_files+=("$f")
  done < <(find "$skills_dir" -type f \( -iname "SKILL.md" -o -iname "skill.md" \) -print0 2>/dev/null)

  if [ ${#skill_files[@]} -eq 0 ]; then
    return 0
  fi

  local has_warnings=false

  for skill_file in "${skill_files[@]}"; do
    local skill_name
    skill_name=$(basename "$(dirname "$skill_file")")

    # Find the heading line number (exact match, anchored).
    local heading_line
    heading_line=$(grep -n '^## When to Use This Skill$' "$skill_file" | head -1 | cut -d: -f1)

    if [ -z "$heading_line" ]; then
      recommendations+=("⚠️ ${plugin}/${skill_name}: SKILL.md has no '## When to Use This Skill' section — recommended where sibling skills compete for the same intent, otherwise the description carries the trigger (see .claude/rules/context-engineering.md)")
      has_warnings=true
      continue
    fi

    # Look for a markdown table row (line starting with '|') within ~10 lines
    # after the heading. The blank line and the table header both count as
    # acceptable interleaving — we only need the first '|' to appear by then.
    local window_start=$((heading_line + 1))
    local window_end=$((heading_line + 10))
    local table_line
    table_line=$(awk -v start="$window_start" -v end="$window_end" \
      'NR >= start && NR <= end && /^\|/ { print NR; exit }' "$skill_file")

    if [ -z "$table_line" ]; then
      recommendations+=("⚠️ ${plugin}/${skill_name}: SKILL.md '## When to Use This Skill' heading at line ${heading_line} is not followed by a markdown table within 10 lines")
      has_warnings=true
    fi
  done

  if $has_warnings; then
    return 1
  fi

  return 0
}

# Check 9: Skill body size
# The cost a SKILL.md body imposes once loaded is *tokens*, not lines — and
# lines are a poor token proxy (chars/line varies ~3.6x across this repo, so
# equal line counts can differ 2-3x in tokens). We gate on decoded UTF-8
# *characters*, the cheapest tight proxy for tokens (~4 chars/token for English
# prose), and surface an estimated token count (chars/4, matching the
# description-budget convention in .claude/rules/skill-quality.md).
#
# Counting is done with python3 (already a hard dependency of this script, see
# check_skill_frontmatter) rather than `wc`: `wc -c` counts BYTES, and bare
# `wc -m` counts characters only under a UTF-8 locale — under C/POSIX it
# silently returns bytes again. For a body using em-dashes/arrows (most skills
# here) bytes exceed characters, so a byte gate tightens the budget by encoding
# overhead alone and unevenly across skills (issue #2135). Thresholds:
#   ≤ 10000 chars (~2500 tok)        → OK (silent)
#   10001 – 26000 (~2500-6500 tok)   → WARN (review for REFERENCE.md / scripts/ extraction)
#   > 26000 chars (~6500 tok)        → ERROR (exceeds ceiling — must extract before merge)
# 26000 chars ≈ Anthropic's published 500-line body guidance at this repo's
# median line density. See .claude/rules/skill-quality.md "Size Limits".
#
# The two thresholds are single-sourced here: scripts/select-split-candidates.sh
# (the skill-splitter workflow's candidate selector) reads
# SKILL_SIZE_WARN_CHARS from this exact `NAME=<digits>` line, so the splitter
# processes the skills this gate warns about. Keep the assignment on one line.
#
# Exception marker (#2954): a SKILL.md whose body a check, test or rule pins in
# place carries `<!-- skill-size-exception: <pinning check> -->`. The WARN band
# is skipped for it (the ERROR ceiling still applies). The marker must name the
# pinning check, so an empty or whitespace-only name keeps the WARN and says why.
# scripts/select-split-candidates.sh applies the same regex, so the splitter
# skips exactly the skills this gate exempts.
SKILL_SIZE_WARN_CHARS=10000
SKILL_SIZE_ERROR_CHARS=26000
SKILL_SIZE_EXCEPTION_RE='<!--[ \t]*skill-size-exception:[ \t]*([^\n]*?)[ \t]*-->'
check_skill_size() {
  local plugin="$1"
  local skills_dir
  skills_dir="$(plugin_dir "$plugin")/skills"

  if [ ! -d "$skills_dir" ]; then
    return 0
  fi

  local has_errors=false
  local has_warnings=false

  while IFS= read -r -d '' skill_file; do
    local skill_name
    skill_name=$(basename "$(dirname "$skill_file")")

    local char_count est_tokens size_marker
    # Decoded UTF-8 characters, locale-independent (see the note above).
    # surrogateescape keeps a malformed byte as one character instead of raising.
    # Second field: the exception marker's state — none, valid, or empty.
    read -r char_count size_marker < <(python3 -c '
import re, sys
text = open(sys.argv[1], encoding="utf-8", errors="surrogateescape").read()
m = re.search(sys.argv[2], text)
print(len(text), "none" if m is None else ("valid" if m.group(1).strip() else "empty"))
' "$skill_file" "$SKILL_SIZE_EXCEPTION_RE")
    est_tokens=$(( char_count / 4 ))

    if [ "$char_count" -gt "$SKILL_SIZE_ERROR_CHARS" ]; then
      issues+=("❌ ${plugin}/${skill_name}: SKILL.md is ${char_count} chars (~${est_tokens} tokens, >${SKILL_SIZE_ERROR_CHARS} ceiling) — extract content to REFERENCE.md or scripts/ (see .claude/rules/skill-quality.md)")
      has_errors=true
    elif [ "$char_count" -gt "$SKILL_SIZE_WARN_CHARS" ]; then
      if [ "$size_marker" = "valid" ]; then
        continue
      elif [ "$size_marker" = "empty" ]; then
        recommendations+=("⚠️ ${plugin}/${skill_name}: SKILL.md is ${char_count} chars (~${est_tokens} tokens, >${SKILL_SIZE_WARN_CHARS}) — its skill-size-exception marker names no pinning check, so it does not exempt the skill (#2954)")
      else
        recommendations+=("⚠️ ${plugin}/${skill_name}: SKILL.md is ${char_count} chars (~${est_tokens} tokens, >${SKILL_SIZE_WARN_CHARS}) — consider extracting to REFERENCE.md or scripts/ (ceiling: ${SKILL_SIZE_ERROR_CHARS} chars / ~6500 tokens)")
      fi
      has_warnings=true
    fi
  done < <(find "$skills_dir" -type f \( -iname "SKILL.md" -o -iname "skill.md" \) -print0 2>/dev/null)

  if $has_errors; then
    return 2
  elif $has_warnings; then
    return 1
  fi

  return 0
}

# --license-only: the license/author predicates alone, over both surfaces. A
# missing plugin.json or marketplace entry is checked as `{}`, so it fails
# closed as missing license + author rather than being skipped.
if $LICENSE_ONLY; then
  for plugin in "${PLUGINS[@]}"; do
    manifest_json='{}'
    if [ -f "$(plugin_dir "$plugin")/.claude-plugin/plugin.json" ]; then
      manifest_json=$(jq -c . "$(plugin_dir "$plugin")/.claude-plugin/plugin.json" 2>/dev/null || echo '{}')
    fi
    check_license_fields "$plugin" "plugin.json" "plugin.json" "$manifest_json" || true

    entry_json='{}'
    if [ -f ".claude-plugin/marketplace.json" ]; then
      entry_json=$(jq -c --arg p "$plugin" 'first(.plugins[]? | select(.name == $p)) // {}' .claude-plugin/marketplace.json 2>/dev/null || echo '{}')
    fi
    check_license_fields "$plugin" "marketplace.json" "marketplace.json entry" "$entry_json" || true
  done

  emit_license_report
  if [ ${#license_rows[@]} -gt 0 ]; then
    exit 1
  fi
  exit 0
fi

# Main check loop
for i in "${!PLUGINS[@]}"; do
  plugin="${PLUGINS[$i]}"

  if [ ! -d "$(plugin_dir "$plugin")" ]; then
    issues+=("❌ ${plugin}: Directory not found")
    results_json+=("❌")
    results_frontmatter+=("❌")
    results_body+=("❌")
    results_marketplace+=("❌")
    results_release+=("❌")
    results_bash+=("❌")
    results_desc+=("❌")
    results_when_to_use+=("❌")
    results_size+=("❌")
    results_overall+=("❌")
    overall_failed=true
    continue
  fi

  # Run checks (capture exit codes without triggering set -e)
  json_status=0; check_plugin_json "$plugin" || json_status=$?
  frontmatter_status=0; check_skill_frontmatter "$plugin" || frontmatter_status=$?
  body_status=0; check_skill_body "$plugin" || body_status=$?
  marketplace_status=0; check_marketplace "$plugin" || marketplace_status=$?
  release_status=0; check_release_config "$plugin" || release_status=$?
  bash_status=0; check_bash_patterns "$plugin" || bash_status=$?
  desc_status=0; check_skill_descriptions "$plugin" || desc_status=$?
  when_to_use_status=0; check_skill_when_to_use "$plugin" || when_to_use_status=$?
  size_status=0; check_skill_size "$plugin" || size_status=$?

  results_json+=("$(to_symbol $json_status)")
  results_frontmatter+=("$(to_symbol $frontmatter_status)")
  results_body+=("$(to_symbol $body_status)")
  results_marketplace+=("$(to_symbol $marketplace_status)")
  results_release+=("$(to_symbol $release_status)")
  results_bash+=("$(to_symbol $bash_status)")
  results_desc+=("$(to_symbol $desc_status)")
  results_when_to_use+=("$(to_symbol $when_to_use_status)")
  results_size+=("$(to_symbol $size_status)")

  # Overall: ❌ if any ❌, ⚠️ if any ⚠️, ✅ if all ✅
  plugin_overall="✅"
  for status in $json_status $frontmatter_status $body_status $marketplace_status $release_status $bash_status $desc_status $when_to_use_status $size_status; do
    if [ "$status" -ge 2 ]; then
      plugin_overall="❌"
      overall_failed=true
      break
    elif [ "$status" -eq 1 ]; then
      plugin_overall="⚠️"
    fi
  done
  results_overall+=("$plugin_overall")
done

# Output report
echo "## Plugin Compliance Review"
echo ""
echo "| Plugin | plugin.json | Frontmatter | Body | Marketplace | Release Config | Bash Patterns | Descriptions | When-to-Use | Size | Overall |"
echo "|--------|-------------|-------------|------|-------------|----------------|---------------|--------------|-------------|------|---------|"

for i in "${!PLUGINS[@]}"; do
  echo "| ${PLUGINS[$i]} | ${results_json[$i]} | ${results_frontmatter[$i]} | ${results_body[$i]} | ${results_marketplace[$i]} | ${results_release[$i]} | ${results_bash[$i]} | ${results_desc[$i]} | ${results_when_to_use[$i]} | ${results_size[$i]} | ${results_overall[$i]} |"
done

echo ""

# Issues section
if [ ${#issues[@]} -gt 0 ]; then
  echo "### Issues Found"
  echo ""
  for issue in "${issues[@]}"; do
    echo "- $issue"
  done
  echo ""
fi

# Recommendations section
if [ ${#recommendations[@]} -gt 0 ]; then
  echo "### Recommendations"
  echo ""
  for rec in "${recommendations[@]}"; do
    echo "- $rec"
  done
  echo ""
fi

if $overall_failed; then
  exit 1
fi

exit 0
