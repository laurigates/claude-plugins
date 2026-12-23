#!/usr/bin/env bash
# Regression test for quick-check.sh (#3829).
# A full --check-only audit loaded one SKILL.md per component even where the
# check only reads config files. Fixture repos prove each probe's PASS, WARN
# and FAIL, that every `cost: probe` row has a probe, that the remaining rows
# are handed to the skills with their cost, and that the script writes nothing.
# Exit 0 on success, non-zero on failure.

set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
quick="${script_dir}/../quick-check.sh"
manifest="${script_dir}/../../components.yaml"

fail() { printf 'FAIL: %b\n' "$1" >&2; exit 1; }
pass() { echo "PASS: $1"; }

[ -f "$quick" ] || fail "quick-check.sh not found at $quick"
sandbox="$(mktemp -d)"
[ -n "$sandbox" ] || fail "mktemp -d returned empty"
trap 'rm -rf "$sandbox"' EXIT
export HOME="${sandbox}/home" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
mkdir -p "$HOME"

repo=""
new_repo() { repo="${sandbox}/$1"; mkdir -p "$repo"; git -C "$repo" init -q; }
put() { mkdir -p "$(dirname "${repo}/$1")"; cat > "${repo}/$1"; }
check() { bash "$quick" --project-dir "$repo" --component "configure-$1"; }
# expect <component> <status> <reason regex>
expect() {
  local out; out="$(check "$1")" || fail "$1: non-zero exit:\n$out"
  grep -qE "^COMPONENT=configure-$1 STATUS=$2 TIER=[A-Z]+ REASON=.*$3" <<<"$out" || fail "$1: expected $2 with '$3':\n$out"
}
# reject <component> <regex>: the reason must not contain it
reject() {
  local out; out="$(check "$1")"
  if grep -E "^COMPONENT=configure-$1 .*$2" <<<"$out"; then fail "$1: '$2' must not be reported"; fi
}

# --- manifest: every row has a valid cost, and each probe row has a probe ----
rows="$(grep -c '^  - name: configure-' "$manifest")"
costs="$(grep -cE '^    cost: (probe|read|run)$' "$manifest")"
[ "$rows" -eq "$costs" ] || fail "components.yaml: ${rows} components but ${costs} valid cost: lines"
new_repo empty
while IFS= read -r name; do
  out="$(bash "$quick" --project-dir "$repo" --component "$name")" || fail "${name} is cost: probe and has no probe:\n$out"
  grep -q "^COMPONENT=${name} STATUS=" <<<"$out" || fail "no row for ${name}:\n$out"
done < <(awk '/^  - name:/ { n = $3 } /^    cost: probe$/ { print n }' "$manifest")
pass "every component has a cost and every probe row has a probe"

# --- pre-commit ---------------------------------------------------------------
new_repo precommit
expect pre-commit FAIL 'no \.pre-commit-config\.yaml'
put .pre-commit-config.yaml <<'EOF'
default_install_hook_types:
  - pre-commit
  - commit-msg
default_stages: [pre-commit]
repos:
  - repo: https://github.com/pre-commit/pre-commit-hooks
    rev: v6.0.0
    hooks:
      - id: trailing-whitespace
      - id: end-of-file-fixer
      - id: check-yaml
      - id: check-json
      - id: check-merge-conflict
      - id: check-added-large-files
  - repo: https://github.com/compilerla/conventional-pre-commit
    rev: v4.2.0
    hooks:
      - id: conventional-pre-commit
EOF
expect pre-commit PASS 'not checked: hook versions'
sed -i.bak 's/^  - commit-msg$//; /^default_stages/d; s/- id: check-json/# - id: check-json/' "${repo}/.pre-commit-config.yaml"
expect pre-commit FAIL 'missing hooks: check-json; default_install_hook_types'
expect pre-commit FAIL 'no default_stages'
pass "pre-commit: missing file, complete config, commented hook, install types, stages"

# --- gitignore: a broader pattern counts, a negated one and a global file don't
new_repo ignore
expect gitignore FAIL 'no \.gitignore'
printf '.claude/\n/worktrees/\n' | put .gitignore
printf '.DS_Store\n' > "${sandbox}/global-ignore"
git -C "$repo" config core.excludesFile "${sandbox}/global-ignore"
expect gitignore WARN 'not ignored: \.DS_Store$'
printf '.claude/*\n!.claude/settings.local.json\n/worktrees/\n.DS_Store\n' | put .gitignore
expect gitignore WARN 'not ignored: \.claude/settings\.local\.json$'
printf '.claude/\n/worktrees/\n.DS_Store\n' | put .gitignore
expect gitignore PASS 'no findings'
pass "gitignore: broader pattern counts, negated and machine-global ones do not"

# --- gitattributes -------------------------------------------------------------
new_repo attrs
echo '#!/bin/sh' | put run.sh
echo '{}' | put web/package-lock.json
git -C "$repo" add -A
expect gitattributes WARN 'not pinned to LF; not linguist-generated: web/package-lock\.json'
printf '*.sh text eol=lf\npackage-lock.json linguist-generated=true\n' | put .gitattributes
expect gitattributes PASS 'no findings'
pass "gitattributes: LF rule and generated lockfiles"

# --- worktreeinclude -------------------------------------------------------------
new_repo wti
printf '.env\nnode_modules/\n' | put .gitignore
echo 'A=1' | put .env
echo 'x' | put node_modules/pkg/.env
expect worktreeinclude WARN 'not carried into new worktrees: \.env$'
echo '.env' | put .worktreeinclude
expect worktreeinclude PASS 'no findings'
rm "${repo}/.worktreeinclude"
echo '{"hooks":{"WorktreeCreate":[]}}' | put .claude/settings.json
expect worktreeinclude PASS 'WorktreeCreate hook'
pass "worktreeinclude: uncovered .env, covered, dependency tree ignored, hook"

# --- linting and formatting ---------------------------------------------------------
new_repo lint
expect linting PASS 'no JavaScript, Python or Rust manifest'
expect formatting PASS 'no JavaScript, Python or Rust manifest'
echo '{"name":"x"}' | put package.json
expect linting FAIL 'without a Biome or ESLint config'
expect formatting FAIL 'no formatter configured'
echo 'export default []' | put eslint.config.js
expect linting WARN 'ESLint, no Biome config; no linter in pre-commit or CI'
rm "${repo}/eslint.config.js"
echo '{}' | put biome.json
printf 'jobs:\n  a:\n    steps:\n      - run: npx biome ci .\n' | put .github/workflows/ci.yml
expect linting PASS 'not checked: rule choice'
printf '[project]\nname = "x"\n' | put pyproject.toml
expect linting FAIL 'Python project without a Ruff config'
printf '[tool.ruff.lint]\nselect = ["E"]\n' >> "${repo}/pyproject.toml"
expect linting PASS 'not checked: rule choice'
pass "linting and formatting: absent, legacy, configured, two languages"

# --- editor -----------------------------------------------------------------------
new_repo editor
expect editor FAIL 'no \.editorconfig; no \.vscode/settings\.json'
printf 'root = true\n[*]\ncharset = utf-8\nend_of_line = lf\ninsert_final_newline = true\n' | put .editorconfig
echo '{ "editor.formatOnSave": true }' | put .vscode/settings.json
echo '{}' | put .vscode/extensions.json
expect editor WARN '\.editorconfig lacks trim_trailing_whitespace;'
echo 'trim_trailing_whitespace = true' >> "${repo}/.editorconfig"
expect editor PASS 'not checked: language sections'
pass "editor: missing files, missing key, complete"

# --- justfile ----------------------------------------------------------------------
new_repo just
expect justfile FAIL 'no justfile'
put justfile <<'EOF'
version := "1"
# list recipes
default:
    @just --list
@test *args:
    pytest {{args}}
lint:
    ruff check .
build: lint
    true
clean:
    rm -rf dist
EOF
expect justfile PASS 'no findings'
sed -i.bak 's/@just --list/@echo hi/; s/ruff check/ruff check --fix/' "${repo}/justfile"
expect justfile FAIL 'default does not run just --list; lint changes files'
put justfile <<'EOF'
default: help
help:
    @just --list --unsorted
test:
    true
EOF
expect justfile FAIL 'REASON=missing recipes: lint; missing recipes: build, clean;|missing recipes: lint'
reject justfile 'does not run just --list'
printf 'import "common.just"\n' >> "${repo}/justfile"
expect justfile WARN 'recipes not in this file, maybe imported: lint'
pass "justfile: standard recipes, delegated default, lint --fix, import"

# --- makefile -------------------------------------------------------------------------
new_repo make
expect makefile FAIL 'no Makefile'
printf '.DEFAULT_GOAL := help\n.PHONY: help test build clean lint\nX := 1\nhelp:\n\t@true\ntest build:\n\t@true\nclean:\n\t@true\nlint:\n\t@true\n' | put Makefile
expect makefile PASS 'no findings'
sed -i.bak '/^\.PHONY/d; s/^lint:/check:/' "${repo}/Makefile"
expect makefile FAIL 'missing targets: lint; no \.PHONY'
pass "makefile: standard targets on shared lines, missing target, .PHONY"

# --- whole run: rows for the skills, counts, tiers, no writes ---------------------------
new_repo whole
printf '[project]\nname = "x"\n' | put pyproject.toml
echo 'FROM scratch' | put Dockerfile
git -C "$repo" add -A
before="$(cd "$repo" && find . -path ./.git -prune -o -print | sort)"
out="$(bash "$quick" --project-dir "$repo")" || fail "findings must exit 0:\n$out"
[ "$before" = "$(cd "$repo" && find . -path ./.git -prune -o -print | sort)" ] || fail "quick-check.sh changed the project"
grep -q '^SKILL=configure-dockerfile TIER=APPLY COST=run$' <<<"$out" || fail "expected a SKILL= row for the Dockerfile check:\n$out"
if grep -E '^(COMPONENT|SKILL)=configure-(skaffold|makefile) ' <<<"$out"; then fail "a SKIP row must not be printed"; fi
for pair in 'RUN_COUNT:^SKILL=.*COST=run$' 'SKILL_COUNT:^SKILL=' 'FAIL_COUNT:^COMPONENT=.* STATUS=FAIL ' 'WARN_COUNT:^COMPONENT=.* STATUS=WARN ' 'PASS_COUNT:^COMPONENT=.* STATUS=PASS '; do
  want="$(grep -cE "${pair#*:}" <<<"$out")"
  grep -qx "${pair%%:*}=${want}" <<<"$out" || fail "${pair%%:*} is not ${want}:\n$out"
done
detector_runs="$(bash "${script_dir}/../detect-relevance.sh" --project-dir "$repo" | sed -n 's/^RUN_COUNT=//p')"
grep -qx "RUN_COUNT=${detector_runs}" <<<"$out" || fail "RUN_COUNT differs from the detector's ${detector_runs}"
grep -qx 'STATUS=WARN' <<<"$out" || fail "findings must roll up to STATUS=WARN:\n$out"
[ "$(tail -n1 <<<"$out")" = '=== END CONFIGURE QUICK CHECK ===' ] || fail "missing footer"
pass "remaining rows go to the skills with their cost; nothing is written"

# --- the check itself cannot run ------------------------------------------------------------
if out="$(bash "$quick" --project-dir "${sandbox}/absent")"; then fail "a missing project dir must exit non-zero"; fi
grep -qx 'STATUS=ERROR' <<<"$out" || fail "expected STATUS=ERROR:\n$out"
if out="$(bash "$quick" --project-dir "$repo" --component configure-nope)"; then fail "an unknown component must exit non-zero"; fi
grep -q 'unknown_component' <<<"$out" || fail "expected unknown_component:\n$out"
pass "a missing directory and an unknown component are ERROR"

echo "ALL TESTS PASSED"
