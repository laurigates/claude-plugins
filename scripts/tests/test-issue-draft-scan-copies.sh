#!/usr/bin/env bash
# check-issue-draft.sh ships in two plugins, because an installed plugin cannot
# reach another plugin's files (#3681). This test fails when the copies differ,
# and runs the feedback-plugin copy over the issue shape feedback-session files:
# its own template must scan clean, and each kind of private detail its Evidence
# section can quote must be flagged.
#
# Sources under test: plugins/session-plugin/scripts/check-issue-draft.sh,
# plugins/feedback-plugin/scripts/check-issue-draft.sh and
# plugins/feedback-plugin/skills/feedback-session/references/issue-format.md.
set -uo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SOURCE="$REPO_ROOT/plugins/session-plugin/scripts/check-issue-draft.sh"
COPY="$REPO_ROOT/plugins/feedback-plugin/scripts/check-issue-draft.sh"
FORMAT="$REPO_ROOT/plugins/feedback-plugin/skills/feedback-session/references/issue-format.md"
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR

pass=0
fail=0
ok() { pass=$((pass + 1)); }
notok() { fail=$((fail + 1)); echo "FAIL: $1"; }
has() { if grep -qF -e "$3" <<<"$2"; then ok; else notok "$1 (expected: $3)"; echo "$2"; fi; }

if cmp -s "$SOURCE" "$COPY"; then ok; else
  notok "the copies differ; edit the session-plugin one, then: cp ${SOURCE#"$REPO_ROOT"/} ${COPY#"$REPO_ROOT"/}"
fi

SANDBOX="$(mktemp -d)" || { echo "mktemp failed"; exit 1; }
[ -n "$SANDBOX" ] || { echo "empty sandbox path"; exit 1; }
trap 'rm -rf "$SANDBOX"' EXIT
mkdir -p "$SANDBOX/home" "$SANDBOX/widgets"
git -C "$SANDBOX/widgets" init -q
git -C "$SANDBOX/widgets" remote add origin git@github.com:acme-corp/widgets.git
export CHECK_ISSUE_DRAFT_GITLEAKS_BIN="$SANDBOX/no-such-gitleaks"

scan() { # <draft>
  bash "$COPY" --draft "$1" --audience public --project-dir "$SANDBOX/widgets" \
    --home-dir "$SANDBOX/home" --target-repo octo/plugins
}

template="$SANDBOX/template.md"
awk '/^```markdown$/ { on = 1; next } /^```$/ { on = 0 } on' "$FORMAT" > "$template"
grep -q '^## Evidence$' "$template" && ok || notok "no body template with an Evidence section found in issue-format.md"
has "the unfilled template scans clean" "$(scan "$template")" "STATUS=OK"

flagged() { # <type> <evidence line>
  local out draft="$SANDBOX/draft.md"
  sed "s|^<Specific interaction.*|$2|" "$template" > "$draft"
  out=$(scan "$draft")
  has "$1 is flagged in Evidence" "$out" "TYPE=$1 "
}
flagged home_path 'Read failed on /Users/jordan/work/app.py'
flagged calling_repo 'gh run list -R acme-corp/widgets returned nothing'
flagged session_artifact 'transcript 3f2b8c1e-7a4d-4e21-9b63-0c5d2e8f1a77'
flagged email 'committed as jordan@corp-mail.test'
flagged internal_host 'curl https://ci.build.internal/job timed out'

title="$SANDBOX/draft.title"
echo 'feedback(git-plugin): push guard fires in acme-corp/widgets' > "$title"
has "a one-line title file is scanned too" "$(scan "$title")" "TYPE=calling_repo "

echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
