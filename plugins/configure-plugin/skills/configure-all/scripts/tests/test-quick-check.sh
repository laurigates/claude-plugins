#!/usr/bin/env bash
# Regression test for quick-check.sh (#3829).
# A full --check-only audit loaded one SKILL.md per component even where the
# check only reads config files. Fixture repos prove each probe's PASS, WARN
# and FAIL, that every `cost: probe` row has a probe, that the remaining rows
# are handed to the skills with their cost, and that the script writes nothing.
# Exit 0 on success, non-zero on failure.

set -uo pipefail
# As a commit hook in a linked worktree this inherits GIT_DIR, and `git init` in a
# fixture would then re-initialise the real repository as bare (#4173).
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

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
# expect <component> <status> <reason regex>; a leading ^ anchors it to the start
expect() {
  local out re=".*$3"; [ "$3" = "${3#^}" ] || re="${3#^}"
  out="$(check "$1")" || fail "$1: non-zero exit:\n$out"
  grep -qE "^COMPONENT=configure-$1 STATUS=$2 TIER=[A-Z]+ REASON=${re}" <<<"$out" || fail "$1: expected $2 with '$3':\n$out"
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
sed -i.bak '/conventional-pre-commit$/d' "${repo}/.pre-commit-config.yaml"
expect pre-commit FAIL 'no commit-message hook'
put .pre-commit-config.yaml <<'EOF'
default_install_hook_types:
  - pre-commit
  # - commit-msg
default_stages: [pre-commit]
repos:
  - repo: https://github.com/pre-commit/pre-commit-hooks
    rev: v6.0.0
    hooks: [{id: trailing-whitespace}, {id: end-of-file-fixer}, {id: check-yaml}, {id: check-json}, {id: check-merge-conflict}, {id: check-added-large-files}]
  - repo: https://github.com/compilerla/conventional-pre-commit
    rev: v4.2.0
    hooks: [{id: conventional-pre-commit}]
EOF
expect pre-commit FAIL '^default_install_hook_types'
sed -i.bak 's/  # - commit-msg/  - commit-msg/' "${repo}/.pre-commit-config.yaml"
expect pre-commit PASS 'no findings'
# Project-type hooks: required ones FAIL, gitleaks is only recommended.
typed() { bash "$quick" --project-dir "$repo" --component configure-pre-commit --type "$1" | sed -n 's/^COMPONENT=configure-pre-commit //p'; }
mkdir -p "${repo}/helm"
for row in 'python|FAIL|missing python hooks: ruff-check, ruff-format; recommended hooks missing: gitleaks' \
  'typescript|FAIL|missing typescript hooks: biome;' 'frontend|FAIL|missing frontend hooks: biome, helmlint' \
  'infrastructure|FAIL|missing infrastructure hooks: tflint, actionlint, helmlint, helm-docs'; do
  IFS='|' read -r t st want <<<"$row"
  grep -qE "^STATUS=${st} .*${want}" <<<"$(typed "$t")" || fail "pre-commit --type $t: expected ${st} '${want}':\n$(typed "$t")"
done
printf '  - repo: x\n    hooks:\n      - id: ruff-check\n      - id: ruff-format\n' >> "${repo}/.pre-commit-config.yaml"
grep -q '^STATUS=WARN .*recommended hooks missing: gitleaks' <<<"$(typed python)" || fail "gitleaks alone must be WARN:\n$(typed python)"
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
expect gitattributes WARN 'not pinned to LF: 1; not linguist-generated: web/package-lock\.json'
printf '*.sh text eol=lf\npackage-lock.json linguist-generated=true\n' | put .gitattributes
expect gitattributes PASS 'no findings'
echo '#!/bin/sh' | put vendor/b.sh; echo x | put vendor/.gitattributes
printf '*.sh -text\n' | put vendor/.gitattributes
printf 'vendor/b.sh !eol\n' >> "${repo}/.gitattributes"
for i in a b c d; do echo x | put "$i/generated/x.txt"; echo y | put "$i/generated/y.txt"; done
echo x | put e/yarn.lock
git -C "$repo" add -A
expect gitattributes WARN 'not pinned to LF: 1; not linguist-generated: ([a-e]/(generated/|yarn\.lock),? ){4}and 1 more'
pass "gitattributes: LF rule and generated lockfiles"

# --- worktreeinclude -------------------------------------------------------------
new_repo wti
printf '.env\nnode_modules/\n' | put .gitignore
echo 'A=1' | put .env
echo 'x' | put node_modules/pkg/.env
expect worktreeinclude WARN 'not carried into new worktrees: \.env$'
printf '.env*\nnode_modules/\n' | put .gitignore
for i in 1 2 3 4 5 6; do echo x | put ".env.$i"; done
echo x | put .env.ä
expect worktreeinclude WARN 'and 2 more$'
echo '.env*' | put .worktreeinclude
expect worktreeinclude PASS 'no findings'
echo '.env' | put .worktreeinclude; rm "${repo}"/.env.*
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
expect formatting WARN 'no formatter configured for JavaScript'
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
expect formatting WARN 'no formatter configured for Python'
printf '[tool.ruff.format]\n' >> "${repo}/pyproject.toml"
expect formatting PASS 'no findings'
echo 'x' | put .flake8
expect linting WARN '\.flake8 left beside the Ruff config'
rm "${repo}/.flake8"
echo '{"name":"x","eslintConfig":{}}' | put package.json
expect linting WARN 'ESLint config beside the Biome config'
echo '{"name":"x"}' | put package.json
printf '{\n  "linter": {\n    "enabled": false\n  }\n}\n' | put biome.json
expect linting WARN 'Biome linter is disabled in biome\.json'
echo '{}' | put biome.json
printf 'jobs:\n  a:\n    steps:\n      - uses: wagoid/commitlint-github-action@v6\n      - run: actionlint\n' | put .github/workflows/ci.yml
expect linting WARN 'no linter in pre-commit or CI'
expect formatting WARN '^no format check in pre-commit or CI'
printf 'jobs:\n  a:\n    steps:\n      - run: just lint\n' | put .github/workflows/ci.yml
expect linting PASS 'no findings'
new_repo prettier
echo '{"name":"x"}' | put package.json; echo '{}' | put .prettierrc
expect formatting WARN 'legacy formatter: Prettier'
new_repo rust
printf '[package]\nname = "x"\n' | put Cargo.toml
expect linting WARN 'no \[lints\.clippy\] in Cargo\.toml'
expect formatting WARN 'no formatter configured for Rust'
printf 'jobs:\n  a:\n    steps:\n      - run: cargo fmt --check\n' | put .github/workflows/ci.yml
expect formatting PASS 'no findings'
new_repo nested
echo '{"name":"x"}' | put app/package.json
expect linting WARN 'no manifest at the root, but app/package\.json'
expect formatting WARN 'no manifest at the root, but app/package\.json'
pass "linting and formatting: absent, legacy, configured, two languages"

# --- editor -----------------------------------------------------------------------
new_repo editor
expect editor FAIL 'no \.editorconfig; no \.vscode/settings\.json'
printf 'root = true\n[*]\ncharset = utf-8\nend_of_line = lf\ninsert_final_newline = true\n' | put .editorconfig
echo '{ "editor.formatOnSave": true }' | put .vscode/settings.json
echo '{}' | put .vscode/extensions.json
printf '{\n  // "editor.formatOnSave": true\n}\n' | put .vscode/settings.json
expect editor WARN 'format on save is off'
echo '{ "editor.formatOnSave": true }' | put .vscode/settings.json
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
@test filter="" *args:
    pytest {{args}}
lint:
    ruff check .
    ruff format --check .
build: lint
    true
clean:
    rm -rf dist
EOF
expect justfile PASS 'no findings'
sed -i.bak 's/@just --list/@echo hi/; s/ruff check/ruff check --fix/' "${repo}/justfile"
expect justfile FAIL 'default does not run just --list; lint changes files'
# lint: the format check must be there and must not write.
for row in 'ruff check .|lint skips the format check' 'ruff check . \&\& ruff format .|lint changes files' 'cargo clippy \&\& cargo fmt|lint changes files'; do
  put justfile <<EOF
default:
    @just help
# a comment ends the recipe above: --fix
help:
    @just --list
test:
    true
alias build := test
clean:
    true
lint:
    $(sed 's/\\&/\&/g' <<<"${row%%|*}")
EOF
  expect justfile WARN "^${row#*|};"
done
{ echo 'build:'; echo '    true'; cat "${repo}/justfile"; for i in 1 2 3 4 5 6; do printf 'r%s:\n    true\n' "$i"; done; } | sed '/^alias/d' > "${sandbox}/j"; put justfile < "${sandbox}/j"
expect justfile WARN 'first recipe is build, not default; .*more than 10 recipes and no groups'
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
printf '.DEFAULT_GOAL := help # list\n.PHONY: help test \\\n  build\nhelp test build clean lint:\n\t@true\n' | put Makefile
expect makefile WARN '^not in \.PHONY: clean, lint;'
printf '.PHONY: test build clean lint\ntest build clean lint:\n\t@true\n' | put Makefile
expect makefile WARN '^no help target; \.DEFAULT_GOAL is not help'
printf 'include common.mk\n' >> "${repo}/Makefile"; sed -i.bak 's/^test build/build/' "${repo}/Makefile"
expect makefile WARN 'targets not in this file, .*: test'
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
out="$(bash "$quick" --project-dir "$repo" --component)" || fail "an option without its value must not fail:\n$out"
pass "a missing directory and an unknown component are ERROR"

echo "ALL TESTS PASSED"
