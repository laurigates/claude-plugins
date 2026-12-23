#!/usr/bin/env bash
# shellcheck disable=SC2329   # file-level: probe_* functions are called by name from the main loop
# Scripted --check-only for the components whose check reads config files that
# are already on disk (`cost: probe` in components.yaml). One call replaces one
# skill invocation per component (#3829). Read-only: never writes, never runs a
# project command.
#
# Usage: bash quick-check.sh [--project-dir <dir>] [--type <type>]
#                            [--component <name>] [--manifest <path>] [--skills-dir <path>]
#
# The roster, tiers and costs come from detect-relevance.sh. Per `cost: probe`
# row that is not SKIP:
#   COMPONENT=<name> STATUS=<PASS|WARN|FAIL> TIER=<tier> REASON=<findings; not checked: ...>
# FAIL and WARN follow the severities in the component's own SKILL.md. "not
# checked" names what the probe leaves to the skill (hook versions, rule
# choice). Every other row that is not SKIP is printed as
#   SKILL=<name> TIER=<tier> COST=<read|run>
# for the caller to run through the component's skill.
#
# Then PASS_COUNT=, WARN_COUNT=, FAIL_COUNT=, SKILL_COUNT=, RUN_COUNT= (the
# `cost: run` rows, which decide the fan-out), and STATUS=OK|WARN|ERROR. A FAIL
# row is a finding about the project, so it rolls up to WARN. ERROR (exit 1)
# means the check itself could not run.

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
skills_dir="${script_dir}/../.."
project_dir="."
only=""
detector_args=()

while [ $# -gt 0 ]; do
  case "$1" in
    --project-dir) project_dir="${2:-}"; shift 2 ;;
    --component) only="${2:-}"; shift 2 ;;
    --skills-dir) skills_dir="${2:-}"; detector_args+=(--skills-dir "${2:-}"); shift 2 ;;
    --type|--manifest) detector_args+=("$1" "${2:-}"); shift 2 ;;
    *) shift ;;
  esac
done

echo "=== CONFIGURE QUICK CHECK ==="

fail_run() { # <type> <message>
  echo "STATUS=ERROR"
  echo "REASON=$1: $2"
  echo "ISSUE_COUNT=1"
  echo "ISSUES:"
  echo "  - SEVERITY=ERROR TYPE=$1 MSG=$2"
  echo "=== END CONFIGURE QUICK CHECK ==="
  exit 1
}

[ -d "$project_dir" ] || fail_run no_project_dir "project dir not found: ${project_dir}"
detected="$(bash "${script_dir}/detect-relevance.sh" --project-dir "$project_dir" ${detector_args[@]+"${detector_args[@]}"})" ||
  fail_run detector_error "detect-relevance.sh reported ERROR; run it for details"
skills_dir="$(cd "$skills_dir" && pwd)" || fail_run no_skills_dir "skills dir not found"
cd "$project_dir" || fail_run no_project_dir "cannot enter ${project_dir}"
project_type="$(sed -n 's/^PROJECT_TYPE=//p' <<<"$detected" | head -n1)"

in_git=false
git rev-parse --is-inside-work-tree >/dev/null 2>&1 && in_git=true

# ---------------------------------------------------------------------------
# Findings of the probe that is running. bad = FAIL, meh = WARN.
# ---------------------------------------------------------------------------
fails=(); warns=(); unchecked=""; note=""
bad() { fails+=("$1"); }
meh() { warns+=("$1"); }
join() { # <separator> <items...>
  local sep="$1" out="" item; shift
  for item in "$@"; do out="${out:+${out}${sep}}${item}"; done
  printf '%s' "$out"
}
first_file() { local f; for f in "$@"; do [ -f "$f" ] && { printf '%s' "$f"; return 0; }; done; return 1; }

probe_configure_pre_commit() {
  local cfg=.pre-commit-config.yaml missing=() id block
  unchecked="hook versions"
  [ -f "$cfg" ] || { bad "no ${cfg}"; return; }
  has_hook() { grep -qE "^[[:space:]]*(-[[:space:]]+)?id:[[:space:]]*[\"']?($1)[\"']?[[:space:]]*(#.*)?$" "$cfg"; }
  for id in trailing-whitespace end-of-file-fixer check-yaml check-json check-merge-conflict check-added-large-files; do
    has_hook "$id" || missing+=("$id")
  done
  [ "${#missing[@]}" -eq 0 ] || bad "missing hooks: $(join ', ' "${missing[@]}")"
  has_hook 'conventional-pre-commit|commitizen|commitlint' || bad "no commit-message hook"
  # The key and its value, up to the next top-level key.
  block="$(awk '/^default_install_hook_types:/{on=1; print; next} on && /^[A-Za-z_]/{exit} on' "$cfg")"
  if ! grep -qE '(^|[^a-z-])pre-commit([^a-z-]|$)' <<<"$block" || ! grep -q 'commit-msg' <<<"$block"; then
    bad "default_install_hook_types does not list pre-commit and commit-msg"
  fi
  grep -qE '^default_stages:' "$cfg" || meh "no default_stages, so file hooks run twice per commit"
  missing=()
  case "$project_type" in
    python)
      has_hook 'ruff|ruff-check' || missing+=("ruff-check")
      has_hook 'ruff-format' || missing+=("ruff-format")
      has_hook 'gitleaks[a-z-]*' || missing+=("gitleaks") ;;
    frontend) has_hook 'biome[a-z-]*' || missing+=("biome") ;;
    infrastructure)
      has_hook 'tflint|terraform_tflint|tofu_tflint' || missing+=("tflint")
      has_hook 'actionlint[a-z-]*' || missing+=("actionlint")
      has_hook 'gitleaks[a-z-]*' || missing+=("gitleaks") ;;
  esac
  [ "${#missing[@]}" -eq 0 ] || meh "missing ${project_type} hooks: $(join ', ' "${missing[@]}")"
}

probe_configure_gitignore() {
  local entry missing=() src
  [ -f .gitignore ] || { bad "no .gitignore"; return; }
  # A probe path per managed entry. Only a match from a .gitignore in the
  # repository counts: the user's global excludes file covers one machine.
  for entry in .claude/worktrees/ /worktrees/ .claude/scheduled_tasks.lock .claude/settings.local.json .DS_Store; do
    if [ "$in_git" = true ]; then
      src="${entry#/}"; [ "${src%/}" = "$src" ] || src="${src}probe"
      src="$(git -c core.excludesFile=/dev/null check-ignore -v --no-index -- "$src" 2>/dev/null)"
      grep -qE '^([^:]*/)?\.gitignore:[0-9]+:[^!]' <<<"$src" || missing+=("$entry")
    else
      grep -qxF -- "$entry" .gitignore || missing+=("$entry")
    fi
  done
  [ "${#missing[@]}" -eq 0 ] || meh "not ignored: $(join ', ' "${missing[@]}")"
}

probe_configure_gitattributes() {
  local shell_file generated=() path missing=()
  unchecked="merge=union candidates"
  [ "$in_git" = true ] || { meh "not a git repository, run the skill"; return; }
  attr() { git -c core.attributesFile=/dev/null check-attr "$1" -- "$2" 2>/dev/null | sed 's/.*: //'; }
  shell_file="$(git ls-files -- '*.sh' | head -n1)"
  if [ -n "$shell_file" ] && [ "$(attr eol "$shell_file")" != lf ]; then
    meh "shell scripts are not pinned to LF"
  fi
  while IFS= read -r path; do [ -n "$path" ] && generated+=("$path"); done < <(
    git ls-files -- ':(glob)**/CHANGELOG.md' .release-please-manifest.json ':(glob)docs/diagrams/*.svg' \
      ':(glob)**/package-lock.json' ':(glob)**/bun.lock' ':(glob)**/bun.lockb' ':(glob)**/pnpm-lock.yaml' \
      ':(glob)**/yarn.lock' ':(glob)**/uv.lock' ':(glob)**/poetry.lock' ':(glob)**/Cargo.lock' ':(glob)**/go.sum'
    git ls-files -- ':(glob)**/generated/**' | head -n1)
  for path in ${generated[@]+"${generated[@]}"}; do
    case "$(attr linguist-generated "$path")" in set|true) ;; *) missing+=("$path") ;; esac
  done
  if [ "${#missing[@]}" -gt 4 ]; then
    meh "not linguist-generated: $(join ', ' "${missing[@]:0:4}") and $((${#missing[@]} - 4)) more"
  elif [ "${#missing[@]}" -gt 0 ]; then
    meh "not linguist-generated: $(join ', ' "${missing[@]}")"
  fi
}

probe_configure_worktreeinclude() {
  local path covered="" wanted=() missing=()
  [ "$in_git" = true ] || { meh "not a git repository, run the skill"; return; }
  if grep -qs '"WorktreeCreate"' .claude/settings.json .claude/settings.local.json; then
    note="a WorktreeCreate hook is set, so .worktreeinclude is not read"; return
  fi
  # --directory collapses a wholly ignored directory (node_modules/) to one
  # entry, so its content is never listed.
  while IFS= read -r path; do
    case "${path##*/}" in
      .env|.env.*|*.local.*|*.local|secrets.*|*.pem|*.key|.npmrc|.tool-versions) wanted+=("$path") ;;
    esac
  done < <(git ls-files --others --ignored --exclude-standard --directory 2>/dev/null)
  [ "${#wanted[@]}" -gt 0 ] || { note="no gitignored environment or local config file to carry"; return; }
  [ -f .worktreeinclude ] &&
    covered="$(git ls-files --others --ignored --exclude-from=.worktreeinclude --directory 2>/dev/null)"
  for path in "${wanted[@]}"; do grep -qxF -- "$path" <<<"$covered" || missing+=("$path"); done
  [ "${#missing[@]}" -eq 0 ] || meh "not carried into new worktrees: $(join ', ' "${missing[@]:0:6}")"
}

probe_configure_linting() {
  local langs=0 cfg
  unchecked="rule choice, linter versions"
  if [ -f package.json ]; then
    langs=1
    if first_file biome.json biome.jsonc >/dev/null; then :
    elif compgen -G 'eslint.config.*' >/dev/null || compgen -G '.eslintrc*' >/dev/null; then meh "ESLint, no Biome config"
    else bad "package.json without a Biome or ESLint config"; fi
  fi
  if [ -f pyproject.toml ] || [ -f requirements.txt ]; then
    langs=1
    if first_file ruff.toml .ruff.toml >/dev/null || grep -qsE '^\[tool\.ruff(\.|\])' pyproject.toml; then
      [ -f .flake8 ] && meh ".flake8 left beside the Ruff config"
    elif [ -f .flake8 ]; then meh "Flake8, no Ruff config"
    else bad "Python project without a Ruff config"; fi
  fi
  if [ -f Cargo.toml ]; then
    langs=1
    grep -qE '^\[(workspace\.)?lints\.clippy(\.[^]]*)?\]' Cargo.toml || meh "no [lints.clippy] in Cargo.toml"
  fi
  [ "$langs" = 1 ] || { note="no JavaScript, Python or Rust manifest at the root"; unchecked=""; return; }
  cfg="$(first_file .pre-commit-config.yaml || true)"
  if ! { [ -n "$cfg" ] && grep -qE 'biome|eslint|ruff|clippy' "$cfg"; } &&
     ! grep -rqsE 'biome|eslint|ruff|clippy|lint' .github/workflows; then
    meh "no linter in pre-commit or CI"
  fi
}

probe_configure_formatting() {
  local out script="${skills_dir}/configure-formatting/scripts/configure-formatting.sh"
  is() { grep -qx "$1=true" <<<"$out"; }
  unchecked="format options"
  [ -f "$script" ] || { meh "configure-formatting.sh not found, run the skill"; return; }
  out="$(bash "$script" --home-dir "${HOME:-/}" --project-dir "$PWD" 2>/dev/null)"
  if ! is PACKAGE_JSON && ! is PYPROJECT && ! is CARGO; then
    note="no JavaScript, Python or Rust manifest at the root"; unchecked=""; return
  fi
  case "$(sed -n 's/^RECOMMENDATION=//p' <<<"$out")" in
    configured) ;;
    migrate) meh "a legacy formatter is configured" ;;
    *) bad "no formatter configured" ; return ;;
  esac
  is PRE_COMMIT_FORMAT || is CI_FORMAT || meh "no format check in pre-commit or CI"
}

probe_configure_editor() {
  local key missing=()
  unchecked="language sections, recommended extensions"
  if [ ! -f .editorconfig ]; then bad "no .editorconfig"
  else
    for key in root charset end_of_line insert_final_newline trim_trailing_whitespace; do
      grep -qiE "^[[:space:]]*${key}[[:space:]]*=" .editorconfig || missing+=("$key")
    done
    [ "${#missing[@]}" -eq 0 ] || meh ".editorconfig lacks $(join ', ' "${missing[@]}")"
  fi
  if [ ! -f .vscode/settings.json ]; then meh "no .vscode/settings.json"
  elif ! grep -qE '"editor\.formatOnSave"[[:space:]]*:[[:space:]]*true' .vscode/settings.json; then meh "format on save is off in .vscode/settings.json"; fi
  [ -f .vscode/extensions.json ] || meh "no .vscode/extensions.json"
}

# just_body <recipe>: its dependency list and body lines.
just_body() {
  awk -v r="$1" '
    on && /^[^ \t#]/ { exit }
    on { print; next }
    $0 ~ "^@?" r "([ \t][^:=]*)?:([^=]|$)" { on = 1; sub(/^[^:]*:/, ""); print }' "$just_file"
}

probe_configure_justfile() {
  local just_file names first missing=() soft=() r body dep say=bad
  unchecked="rendered descriptions, language match, argument passthrough, destructive recipes"
  just_file="$(first_file justfile Justfile .justfile)" || { bad "no justfile"; return; }
  names="$(sed -nE 's/^@?([A-Za-z_][A-Za-z0-9_-]*)([[:space:]][^:=]*)?:([^=].*)?$/\1/p' "$just_file")"
  # A recipe can come from an imported file, so its absence here is not proof.
  if grep -qE "^import\??[[:space:]]" "$just_file"; then say=meh; fi
  for r in default test lint; do grep -qx "$r" <<<"$names" || missing+=("$r"); done
  for r in build clean; do grep -qx "$r" <<<"$names" || soft+=("$r"); done
  if [ "${#missing[@]}" -gt 0 ]; then
    if [ "$say" = bad ]; then bad "missing recipes: $(join ', ' "${missing[@]}")"
    else meh "recipes not in this file, maybe imported: $(join ', ' "${missing[@]}")"; fi
  fi
  [ "${#soft[@]}" -eq 0 ] || meh "missing recipes: $(join ', ' "${soft[@]}")"
  if grep -qx default <<<"$names"; then
    first="$(head -n1 <<<"$names")"
    [ "$first" = default ] || meh "first recipe is ${first}, not default"
    body="$(just_body default)"
    # `default: help` delegates the listing to that recipe.
    for dep in $(head -n1 <<<"$body" | sed 's/#.*//; s/[()&]/ /g'); do
      [[ "$dep" =~ ^[A-Za-z_][A-Za-z0-9_-]*$ ]] && body+=$'\n'"$(just_body "$dep")"
    done
    grep -qE '(just|just_executable\(\)[^-]*)[^#]*(--list|-l([[:space:]]|$))' <<<"$body" || bad "default does not run just --list"
  fi
  if grep -qx lint <<<"$names" && grep -qE -- '--(fix|write)([[:space:]=]|$)' <<<"$(just_body lint)"; then
    meh "lint changes files"
  fi
  if [ "$(grep -c . <<<"$names")" -gt 10 ] && ! grep -qE '^\[.*group[[:space:]]*[(:]' "$just_file"; then
    meh "more than 10 recipes and no groups"
  fi
}

probe_configure_makefile() {
  local names t missing=() say=bad
  unchecked="language match"
  [ -f Makefile ] || { bad "no Makefile"; return; }
  names="$(sed -nE '/^[^#[:space:].][^=]*:([^=]|$)/{s/:.*//;p;}' Makefile | tr -s '[:blank:]' '\n')"
  grep -qE '^-?include[[:space:]]' Makefile && say=meh
  for t in help test build clean lint; do grep -qx "$t" <<<"$names" || missing+=("$t"); done
  if [ "${#missing[@]}" -gt 0 ]; then
    if [ "$say" = bad ]; then bad "missing targets: $(join ', ' "${missing[@]}")"
    else meh "targets not in this file, maybe included: $(join ', ' "${missing[@]}")"; fi
  fi
  grep -qE '^\.DEFAULT_GOAL[[:space:]]*:?=[[:space:]]*help[[:space:]]*$' Makefile || meh ".DEFAULT_GOAL is not help"
  grep -qE '^\.PHONY[[:space:]]*:' Makefile || meh "no .PHONY declaration"
}

# ---------------------------------------------------------------------------
pass_n=0; warn_n=0; fail_n=0; skill_n=0; run_n=0; no_probe=(); seen=0; skill_rows=""
echo "PROJECT_DIR=$PWD"
echo "PROJECT_TYPE=${project_type}"

while IFS= read -r row; do
  [[ "$row" =~ ^RELEVANCE=([a-z0-9-]+)\ TIER=([A-Z]+)\ COST=([a-z]+)\  ]] || continue
  name="${BASH_REMATCH[1]}"; tier="${BASH_REMATCH[2]}"; cost="${BASH_REMATCH[3]}"
  [ -z "$only" ] || [ "$only" = "$name" ] || continue
  seen=$((seen + 1))
  # A component named with --component is checked whatever its tier.
  if [ "$tier" = SKIP ] && [ -z "$only" ]; then continue; fi
  if [ "$cost" != probe ]; then
    skill_rows+="SKILL=${name} TIER=${tier} COST=${cost}"$'\n'
    skill_n=$((skill_n + 1)); [ "$cost" = run ] && run_n=$((run_n + 1))
    continue
  fi
  fn="probe_${name//-/_}"
  if ! declare -F "$fn" >/dev/null; then no_probe+=("$name"); continue; fi
  fails=(); warns=(); unchecked=""; note=""
  "$fn"
  if [ "${#fails[@]}" -gt 0 ]; then verdict=FAIL; fail_n=$((fail_n + 1))
  elif [ "${#warns[@]}" -gt 0 ]; then verdict=WARN; warn_n=$((warn_n + 1))
  else verdict=PASS; pass_n=$((pass_n + 1)); fi
  reason="$(join '; ' ${fails[@]+"${fails[@]}"} ${warns[@]+"${warns[@]}"})"
  reason="${reason:-${note:-no findings}}"
  [ -z "$unchecked" ] || reason+="; not checked: ${unchecked}"
  echo "COMPONENT=${name} STATUS=${verdict} TIER=${tier} REASON=$(tr -s '[:space:]' ' ' <<<"$reason" | sed 's/ $//')"
done <<<"$detected"
printf '%s' "$skill_rows"

[ "$seen" -gt 0 ] || fail_run unknown_component "no roster row${only:+ named ${only}} in detect-relevance.sh output"
[ "${#no_probe[@]}" -eq 0 ] ||
  fail_run probe_missing "cost: probe without a probe_ function here: $(join ', ' "${no_probe[@]}")"

echo "PASS_COUNT=${pass_n}"
echo "WARN_COUNT=${warn_n}"
echo "FAIL_COUNT=${fail_n}"
echo "SKILL_COUNT=${skill_n}"
echo "RUN_COUNT=${run_n}"
if [ $((warn_n + fail_n)) -gt 0 ]; then
  echo "STATUS=WARN"
  echo "REASON=findings: ${fail_n} component(s) FAIL, ${warn_n} WARN"
else
  echo "STATUS=OK"
fi
echo "ISSUE_COUNT=$((warn_n + fail_n))"
echo "=== END CONFIGURE QUICK CHECK ==="
