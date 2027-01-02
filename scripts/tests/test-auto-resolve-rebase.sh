#!/usr/bin/env bash
# Fixture test for how .github/workflows/auto-resolve-conflicts.yml syncs a
# conflicting PR branch with its base: it rebases, so the branch gets no merge
# commit (#3234), and force-pushes with a lease on the head it started from.
#
# EXTRACTS the shipped `run:` bodies of the sync and push steps with PyYAML and
# runs them in scratch clones against a stub `gh`; the agent step is replaced by
# a scripted one. Editing the workflow is what this tests.
#
# Usage: bash scripts/tests/test-auto-resolve-rebase.sh [workflow-file]
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$script_dir/../.." && pwd)"
WORKFLOW="${1:-$repo_root/.github/workflows/auto-resolve-conflicts.yml}"

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid

work="$(mktemp -d)" && [ -d "$work" ] || { echo "FATAL: mktemp -d failed" >&2; exit 1; }
trap 'rm -rf "$work"' EXIT
pass_count=0
fail_count=0
# is <label> <expected> <got>
is() {
  if [ "$2" = "$3" ]; then pass_count=$((pass_count + 1)); echo "PASS: $1"
  else fail_count=$((fail_count + 1)); echo "FAIL: $1 (expected '$2', got '$3')"; fi
}

python3 - "$WORKFLOW" "$work" > "$work/structure" <<'PY'
import re, sys, yaml
path, out = sys.argv[1:3]
steps = {s.get("name"): s for s in yaml.safe_load(open(path, encoding="utf-8"))["jobs"]["resolve"]["steps"]}
for name, f in (("Rebase onto base and resolve additive conflicts", "sync"), ("Check and push resolution", "push")):
    body = steps[name]["run"].replace("/proc/sys/kernel/random/uuid", f"{out}/uuid")
    open(f"{out}/{f}.sh", "w", encoding="utf-8").write(body)
agent = steps["Resolve conflicts with Claude"]["run"]
tools = re.search(r'--allowedTools "([^"]*)"', agent)[1]
print("agent_can_push=%s" % ("git push" in tools or "Bash(git *)" in tools))
PY
echo '00000000-0000-4000-8000-000000000000' > "$work/uuid"
is "the agent is not granted git push" "agent_can_push=False" "$(cat "$work/structure")"

mkdir -p "$work/bin"
cat > "$work/bin/gh" <<'STUB'
#!/usr/bin/env bash
case "$1 ${2:-}" in
  "api apps/"*) echo write ;;
  "pr comment") echo "$*" >> "$STUB_COMMENTS" ;;
  *) echo "stub gh: unexpected call: $*" >&2; exit 97 ;;
esac
STUB
chmod +x "$work/bin/gh"

# main and the PR branches all start from the same base commit.
git init -q --bare "$work/origin.git"
s="$work/seed"
git clone -q "$work/origin.git" "$s" 2>/dev/null
c() { git -C "$s" add -A && git -C "$s" commit -qm "$1"; }
mkdir -p "$s/scripts"
cp "$repo_root/scripts/resolve-additive-conflicts.py" "$s/scripts/"
printf 'r1\nr2\n' > "$s/table.md"; printf 'v=1\n' > "$s/code.txt"; printf 'a\n' > "$s/a.txt"
c base; git -C "$s" branch -qM main
branch() { git -C "$s" switch -qc "$1" "${2:-main}"; }

branch additive
printf 'r1\nr2\npr row\n' > "$s/table.md"; c 'fix(a): add a row'
printf 'b\n' > "$s/b.txt"; c 'feat(b): add b'
branch semantic main
printf 'v=2\n' > "$s/code.txt"; c 'fix(a): bump v'
printf 'b\n' > "$s/b.txt"; c 'feat(b): add b'
printf 'v=3\n' > "$s/code.txt"; c 'fix(c): bump v again'
branch landed main
printf 'v=9\n' > "$s/code.txt"; c 'fix(x): same change as main'
printf 'r1\nr2\npr row\n' > "$s/table.md"; c 'fix(a): add a row'
git -C "$s" switch -q main
branch merged main
printf 'r1\nr2\npr row\n' > "$s/table.md"; c 'fix(a): add a row'
git -C "$s" switch -q main
printf 'aa\n' > "$s/a.txt"; c 'main edits a'
git -C "$s" switch -q merged; git -C "$s" merge -q --no-edit main
git -C "$s" switch -q main
printf 'r1\nr2\nmain row\n' > "$s/table.md"; printf 'v=9\n' > "$s/code.txt"; c 'main edits table and code'
git -C "$s" push -q origin main additive semantic landed merged

get() { sed -n "s/^$1=//p" "$work/out" | tail -1; }
tip() { git -C "$work/origin.git" rev-parse "$1"; }
merges() { git -C "$work/origin.git" rev-list --merges --count "main..$1"; }
subjects() { git -C "$work/origin.git" log --reverse --format=%s "main..$1" | paste -sd'|' -; }

sync() { # <branch> — clone and run the sync step; prints its outcome
  d="$work/run-$1"; rm -rf "$d"
  git clone -q -b "$1" "$work/origin.git" "$d" 2>/dev/null
  : > "$work/out"; : > "$work/comments"
  (cd "$d" && PATH="$work/bin:$PATH" STUB_COMMENTS="$work/comments" GITHUB_OUTPUT="$work/out" \
    RUNNER_TEMP="$work" PR_NUMBER=7 BASE_BRANCH=main GH_TOKEN=x APP_SLUG=app REPO=o/r GIT_EDITOR=true \
    bash -e "$work/sync.sh") > "$work/log" 2>&1 || echo "sync exited $?" >> "$work/out"
  outcome="$(get outcome)"
}
push() { # <branch> — run the push step; sets rc
  rc=0
  (cd "$work/run-$1" && PATH="$work/bin:$PATH" STUB_COMMENTS="$work/comments" PR_NUMBER=7 REPO=o/r GH_TOKEN=x \
    HEAD_BRANCH="$1" BASE_BRANCH=main OUTCOME="$(get outcome)" MODE="$(get mode)" \
    PRE_HEAD="$(get pre_head)" BASE_SHA="$(get base_sha)" bash -e "$work/push.sh") > "$work/log" 2>&1 || rc=$?
}

echo "=== additive conflict: rebased with no LLM ==="
before="$(tip additive)"
sync additive; is "outcome" clean "$outcome"; is "mode" rebase "$(get mode)"
push additive; is "push succeeds" 0 "$rc"
is "no merge commit on the branch" 0 "$(merges additive)"
is "both commits kept, in order" 'fix(a): add a row|feat(b): add b' "$(subjects additive)"
is "both rows kept" 'r1 r2 main row pr row' "$(git -C "$work/origin.git" show additive:table.md | paste -sd' ' -)"
is "one comment, naming the old head" 1 "$(grep -c "previous head was $before" "$work/comments")"
sync additive; is "a second run has nothing to do" noop "$outcome"

echo "=== semantic conflict: the agent resolves every stop ==="
sync semantic; is "outcome" llm "$outcome"; is "conflicted file reported" 1 "$(grep -c '^code.txt$' "$work/out")"
before="$(tip semantic)"
push semantic; is "an unfinished rebase is refused" 1 "$rc"; is "branch untouched" "$before" "$(tip semantic)"
(cd "$work/run-semantic" && export GIT_EDITOR=true && printf 'v=92\n' > code.txt && git add code.txt &&
  { git rebase --continue || true; } && printf 'v=93\n' > code.txt && git add code.txt && git rebase --continue) >/dev/null 2>&1
push semantic; is "the finished rebase is pushed" 0 "$rc"
is "three commits kept" 'fix(a): bump v|feat(b): add b|fix(c): bump v again' "$(subjects semantic)"
is "no merge commit" 0 "$(merges semantic)"

echo "=== a commit already on main is dropped ==="
sync landed; is "outcome" clean "$outcome"
push landed; is "only the other commit is left" 'fix(a): add a row' "$(subjects landed)"

echo "=== a branch with a merge commit keeps getting merges ==="
before="$(tip merged)"
sync merged; is "mode" merge "$(get mode)"; is "outcome" clean "$outcome"
push merged; is "push succeeds" 0 "$rc"; is "the old head is the first parent" "$before" "$(tip 'merged^1')"

echo "=== refusals ==="
git -C "$s" switch -q semantic; git -C "$s" reset -q --hard "$(git -C "$s" rev-parse origin/semantic)"
git -C "$s" push -qf origin semantic
sync semantic
(cd "$work/run-semantic" && git rebase --abort)
before="$(tip semantic)"
push semantic; is "an agent that gave up exits 0" 0 "$rc"; is "and pushes nothing" "$before" "$(tip semantic)"

resolve_all() { # <first content>
  (cd "$work/run-semantic" && export GIT_EDITOR=true && printf '%s\n' "$1" > code.txt && git add code.txt &&
    { git rebase --continue || true; } && printf '%s\n' "$1" v=93 > code.txt && git add code.txt && git rebase --continue) >/dev/null 2>&1
}
sync semantic; resolve_all '<<<<<<< HEAD'
push semantic; is "leftover markers are refused" 1 "$rc"; is "branch untouched" "$before" "$(tip semantic)"

sync semantic; resolve_all 'v=92'
git -C "$s" commit -q --allow-empty -m 'pushed meanwhile'; git -C "$s" push -q origin semantic
moved="$(tip semantic)"
push semantic; is "a commit pushed meanwhile makes the push fail" 1 "$((rc != 0))"
is "and survives" "$moved" "$(tip semantic)"
is "no comment claims success" 0 "$(wc -l < "$work/comments" | tr -d ' ')"

echo "PASSED=$pass_count"
echo "FAILED=$fail_count"
if [ "$fail_count" -gt 0 ]; then echo "STATUS=FAIL"; exit 1; fi
echo "STATUS=OK"
