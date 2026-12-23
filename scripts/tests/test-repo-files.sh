#!/usr/bin/env bash
# Regression test for scripts/lib/repo_files.py and the whole-tree checks that
# use it (#4162): a gitignored scratch directory must not fail a check, and a
# new untracked file must still be checked.
set -uo pipefail
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_NAMESPACE GIT_PREFIX

scripts="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
pass=0
fail=0
ok()    { pass=$((pass + 1)); printf 'ok   - %s\n' "$1"; }
notok() { fail=$((fail + 1)); printf 'FAIL - %s\n' "$1"; }

work="$(mktemp -d)" || exit 1
[ -n "$work" ] && [ -d "$work" ] || exit 1
trap 'rm -rf "$work"' EXIT

list() { python3 "$scripts/lib/repo_files.py" "$1" | tr '\0' ' '; }

# --- discovery ---------------------------------------------------------------
repo="$work/repo"
mkdir -p "$repo"/{src,tmp,dist,node_modules/x} "$repo/.claude/worktrees/a/src" "$repo/nested"
git -C "$repo" init -q
printf 'tmp/\n' > "$repo/.gitignore"
touch "$repo"/{src/tracked,src/deleted,"src/a b"} "$repo"/{tmp/debris,tmp/forced,dist/out,node_modules/x/i,.claude/worktrees/a/src/copy}
git -C "$repo" add src .gitignore
git -C "$repo" add -f tmp/forced
rm "$repo/src/deleted"
touch "$repo/src/untracked"
git -C "$repo/nested" init -q
touch "$repo/nested/file"
want=".gitignore src/a b src/tracked src/untracked tmp/forced "
[ "$(list "$repo")" = "$want" ] && ok "a repository lists tracked and new files only" || notok "a repository lists: $(list "$repo")"

# GIT_DIR and GIT_INDEX_FILE point at the committing repo under pre-commit. Only
# this repo's own index knows the force-added tmp/forced.
git init -q "$work/other"
got="$(GIT_DIR="$work/other/.git" GIT_INDEX_FILE="$work/other/.git/index" list "$repo")"
[ "$got" = "$want" ] && ok "an inherited GIT_DIR does not redirect the listing" || notok "inherited GIT_DIR lists: $got"

# A directory that is not the top of a work tree is walked.
mkdir -p "$work/plain"/{src,dist,.venv} "$work/plain/.claude/worktrees/a"
touch "$work/plain"/{src/f,dist/o,.venv/v,.claude/worktrees/a/c,.claude/s}
[ "$(list "$work/plain")" = ".claude/s src/f " ] && ok "a plain directory is walked" || notok "a plain directory lists: $(list "$work/plain")"

# So is a subdirectory of a repository: git would list paths from the top.
[ "$(list "$repo/src")" = "a b tracked untracked " ] && ok "a subdirectory is walked, root-relative" || notok "a subdirectory lists: $(list "$repo/src")"

# --- the checks --------------------------------------------------------------
# One tree of offending files, seen by each check in turn as ignored debris
# (must pass) and as new source (must fail).
tree="$work/tree"
mkdir -p "$tree"
git -C "$tree" init -q
printf 'tmp/\n' > "$tree/.gitignore"
# The two linters scan the tree they are installed in.
mkdir -p "$tree/scripts/lib" "$tree/plugins/hooks-plugin/docs" "$tree/plugins/ok-plugin/skills/fine"
cp "$scripts"/lint-{mcp-tool,package}-references.sh "$tree/scripts/"
cp "$scripts/lib/repo_files.py" "$tree/scripts/lib/"
# A clean file for each check that reports an empty scan as an error.
printf '# Flags\n' > "$tree/plugins/hooks-plugin/docs/feature-flags.md"
printf 'echo ok\n' > "$tree/plugins/ok-plugin/skills/fine/x.sh"
printf -- '---\nname: fine\ndescription: x\n---\n' > "$tree/plugins/ok-plugin/skills/fine/SKILL.md"
printf '{"evals": [{"id": "a", "expected_outcome": "abstain", "expectations": [{"check": "absent_regex", "pattern": "x"}]}]}\n' > "$tree/plugins/ok-plugin/skills/fine/evals.json"
debris() { # <dir>
    mkdir -p "$1/scripts/tests"
    printf '#!/bin/bash\necho x\n' > "$1/probe.sh"
    printf '#!/usr/bin/env bash\nset -u\nD=$(mktemp -d)\ncd "$D"\ngit init -q\nexpected="$D/x"\nassert_eq "$D" "$(bash "$S/resolve.sh")"\n' > "$1/scripts/tests/test-bad.sh"
    printf '#!/usr/bin/env bash\nset -u\npwd -P\n' > "$1/scripts/resolve.sh"
    printf 'import importlib.util\ns = importlib.util.spec_from_file_location("a", "b")\nm = importlib.util.module_from_spec(s)\ns.loader.exec_%s(m)\n' module > "$1/bad.py"
    printf 'gh api repos/o/r/settings/billing/actions\n' > "$1/dead.md"
    printf '#!/usr/bin/env bash\necho "${CLAUDE_HOOKS_%s:-}"\n' NOT_IN_CATALOG > "$1/flag.sh"
    printf '{"evals": []}\n' > "$1/evals.json"
    local skills="$1/plugins/demo-plugin/skills"
    mkdir -p "$skills"/{demo-watch,demo-feedback}
    printf -- '---\nname: demo-feedback\ndisable-model-invocation: true\ndescription: x\n---\n\n# /demo:feedback\n' > "$skills/demo-feedback/SKILL.md"
    printf -- '---\nname: demo-watch\nallowed-tools: Read, Bash%s\ndescription: x\n---\n\n## Execution\n\n| Review comment | Address it via **`/demo:feedback`** |\n\nnpm install @openfeature/%s\nmcp__github__resolve_review_%s\n' Output in-memory-provider thread > "$skills/demo-watch/SKILL.md"
}
verdict() { # <check> → 0 when the check passes the tree
    case "$1" in
        check-dead-api-endpoints) bash "$scripts/$1.sh" --project-dir "$tree" --strict ;;
        check-mktemp-canonical|check-module-registration|check-git-sandbox-guards) bash "$scripts/$1.sh" --strict "$tree" ;;
        lint-mcp-tool-references|lint-package-references) bash "$tree/scripts/$1.sh" ;;
        check-feature-flags-catalog) bash "$scripts/$1.sh" --strict --project-dir "$tree" ;;
        check-dead-tool-grants|check-evals-abstention|check-delegation-reachability) bash "$scripts/$1.sh" --project-dir "$tree" ;;
        *) bash "$scripts/$1.sh" "$tree" ;;
    esac > "$work/out" 2>&1
}
for check in lint-shell-scripts check-git-sandbox-guards check-mktemp-canonical check-module-registration check-dead-api-endpoints \
    check-dead-tool-grants check-evals-abstention check-feature-flags-catalog check-delegation-reachability \
    lint-mcp-tool-references lint-package-references; do
    rm -rf "$tree/tmp" "$tree/new"
    debris "$tree/tmp"
    verdict "$check" && ok "$check ignores tmp/" || notok "$check fails on tmp/: $(tail -5 "$work/out")"
    debris "$tree/new"
    verdict "$check" && notok "$check must fail on new source: $(tail -5 "$work/out")" || ok "$check still checks an untracked file"
done

printf '\nPASSED=%d FAILED=%d\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
