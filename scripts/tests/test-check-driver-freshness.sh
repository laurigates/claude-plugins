#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2002   # file-level: test idioms (cmd && pass || fail; cat fixtures)
# Regression test for scripts/check-driver-freshness.sh (issue #1704).
#
# #1704: the check intermittently reported a dependency whose `modified:` date
# was EQUAL to the driver's `reviewed:` date as "newer", failing a pre-commit
# run, and "could not be reproduced afterward". ROOT CAUSE (found via the epoch
# diagnostics this test once only proved existed): BSD `date -j -f "%Y-%m-%d"`
# fills the unspecified time fields with the *current* time-of-day, so the
# driver epoch (parsed first) and a dep epoch (parsed ~1s later in the loop)
# differ by 1s whenever the two calls straddle a second boundary — making equal
# dates compare `-gt`. The fix pins parsing to `00:00:00` so the epoch is a pure
# function of the date.
#
# Asserts:
#   - dependency `modified:` == driver `reviewed:`  → exit 0, prints OK (#1704 core)
#   - dependency `modified:` >  driver `reviewed:`  → exit 1, FAIL output carries
#     the epoch integers (proves the diagnostics)
#   - parsing the same date twice across a second boundary is STABLE (the
#     determinism invariant that actually fixes #1704)
#   - #4005 content-aware cases (git-backed fixtures): a frontmatter-only change
#     since the review passes; a committed or uncommitted body change, a dep with
#     no commit before the review, a shallow clone missing that commit, and an
#     untracked dep all still report
#
# Hermetic: each case builds a throwaway "mini-repo" under a temp dir, copies the
# real check script into <fixture>/scripts/ so the script's own `cd $(dirname
# $0)/..` lands at the fixture root (it resolves dependency paths relative to
# that root), and runs it there with a far-future --max-age-days so the
# driver-age staleness branch never confounds the dependency comparison.
set -uo pipefail

src_check="$(cd "$(dirname "$0")/.." && pwd)/check-driver-freshness.sh"

pass=0
fail=0

ok() { echo "PASS: $1"; pass=$((pass + 1)); }
ko() { echo "FAIL: $1"; fail=$((fail + 1)); }

# assert_has <desc> <text> <needle>
assert_has() {
  if grep -q -- "$3" <<<"$2"; then ok "$1"; else ko "$1"; fi
}

# Cross-platform date → epoch seconds. MUST mirror the check script's helper —
# pinned to 00:00:00 — so the expected epoch integers match what the (fixed)
# script computes. If the script regresses to bare "%Y-%m-%d" (current-time)
# parsing, its reported epochs will be current-time values while this helper
# computes midnight, so TEST B's "epoch <N>" assertions fail — turning them into
# a determinism guard.
date_to_epoch_portable() {
  if date -j -f "%Y-%m-%d %H:%M:%S" "$1 00:00:00" "+%s" >/dev/null 2>&1; then
    date -j -f "%Y-%m-%d %H:%M:%S" "$1 00:00:00" "+%s"
  else
    date -d "$1 00:00:00" "+%s"
  fi
}

tmp_root="$(mktemp -d)" || { echo "mktemp failed" >&2; exit 2; }
[ -n "$tmp_root" ] && [ -d "$tmp_root" ] || { echo "bad tmp_root" >&2; exit 2; }
trap 'rm -rf "$tmp_root"' EXIT

# Dep path (repo-relative) must satisfy the discovery regex
# '[a-z][a-z0-9-]+/skills/[a-z0-9-]+/SKILL\.md'.
DEP_REL="plugins/test-plugin/skills/test-dep/SKILL.md"
DRIVER_REL="plugins/test-plugin/skills/test-driver/SKILL.md"

# build_fixture <fixture-dir> <dep-modified-date> <driver-reviewed-date>
build_fixture() {
  local root="$1" dep_date="$2" driver_date="$3"
  mkdir -p "$root/scripts" "$root/$(dirname "$DEP_REL")" "$root/$(dirname "$DRIVER_REL")"
  cp "$src_check" "$root/scripts/check-driver-freshness.sh"

  cat > "$root/$DEP_REL" <<EOF
---
name: test-dep
description: A test dependency skill. Use when testing freshness.
modified: $dep_date
reviewed: $dep_date
---

# Test Dependency
EOF

  cat > "$root/$DRIVER_REL" <<EOF
---
name: test-driver
description: A test driver skill. Use when testing freshness.
reviewed: $driver_date
---

# Test Driver

## Dependencies

| Skill | Path |
|-------|------|
| \`/test:dep\` | \`$DEP_REL\` |
EOF
}

# run_fixture <fixture-dir>  → echoes combined stdout/stderr; exit code preserved
run_fixture() {
  bash "$1/scripts/check-driver-freshness.sh" \
    --driver "$DRIVER_REL" --max-age-days 100000 2>&1
}

# --- TEST A: equal dates pass (the #1704 invariant) ---------------------------
a="$tmp_root/equal"
build_fixture "$a" "2026-01-01" "2026-01-01"
out_a="$(run_fixture "$a")"; rc_a=$?
if [ "$rc_a" -eq 0 ]; then ok "equal dep date == driver reviewed → exit 0 (#1704)"; else ko "equal dep date == driver reviewed → exit 0 (#1704) [got exit $rc_a]"; fi
assert_has "equal-date run prints OK" "$out_a" "OK: Driver is fresh"

# --- TEST B: newer dep fails AND surfaces the compared epochs -----------------
b="$tmp_root/newer"
build_fixture "$b" "2026-02-01" "2026-01-01"
out_b="$(run_fixture "$b")"; rc_b=$?
if [ "$rc_b" -eq 1 ]; then ok "newer dep date → exit 1"; else ko "newer dep date → exit 1 [got exit $rc_b]"; fi
assert_has "FAIL output reports the dependency as newer" "$out_b" "newer than driver"
# Prove the new diagnostics: the raw epoch integers compared must appear. Derive
# them from the running platform's date so the test stays portable.
dep_epoch="$(date_to_epoch_portable "2026-02-01")"
driver_epoch="$(date_to_epoch_portable "2026-01-01")"
assert_has "FAIL output surfaces the dep epoch integer" "$out_b" "epoch ${dep_epoch}"
assert_has "FAIL output surfaces the driver epoch integer" "$out_b" "epoch ${driver_epoch}"

# --- TEST C: date→epoch parsing is time-of-day independent (the #1704 fix) ----
# The bug was that BSD `date -j -f "%Y-%m-%d"` substitutes the current
# time-of-day, so the same date string parsed a second apart yields different
# epochs. Parse the same date twice across a forced second boundary and assert
# the epochs are identical — the invariant the midnight-pinned parse guarantees.
c_first="$(date_to_epoch_portable "2026-02-01")"
sleep 1
c_second="$(date_to_epoch_portable "2026-02-01")"
if [ "$c_first" = "$c_second" ]; then
  ok "same date parses to a stable epoch across a second boundary (#1704 root cause)"
else
  ko "date parse is time-of-day dependent ($c_first != $c_second) — #1704 regressed"
fi

# --- Content-aware cases (#4005) ----------------------------------------------
# A dependency whose `modified:` is newer than the driver's `reviewed:` is NOT
# stale when its body (everything after the YAML frontmatter) is unchanged since
# the reviewed date. These cases build git-backed fixtures, so the git env that
# pre-commit exports for the real repo must not leak into them.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY

# git_fixture <dir> <args...> — run git inside a fixture, refusing an empty dir
# (an empty -C would fall back to the CWD, i.e. the real repo; #1692).
git_fixture() {
  local dir="$1"; shift
  [ -n "$dir" ] && [ -d "$dir" ] || { echo "git_fixture: bad dir '$dir'" >&2; exit 2; }
  git -C "$dir" -c user.name=test -c user.email=test@example.invalid \
    -c commit.gpgsign=false "$@" >/dev/null 2>&1
}

# commit_at <dir> <YYYY-MM-DD> <msg> — commit everything at noon on a fixed date
commit_at() {
  GIT_AUTHOR_DATE="$2T12:00:00" GIT_COMMITTER_DATE="$2T12:00:00" \
    git_fixture "$1" add -A
  GIT_AUTHOR_DATE="$2T12:00:00" GIT_COMMITTER_DATE="$2T12:00:00" \
    git_fixture "$1" commit -q -m "$3"
}

# write_dep <dir> <modified-date> <body-line> [extra frontmatter line]
write_dep() {
  mkdir -p "$1/$(dirname "$DEP_REL")"
  cat > "$1/$DEP_REL" <<EOF
---
name: test-dep
description: A test dependency skill. Use when testing freshness.
modified: $2${4:+
$4}
---

# Test Dependency

$3
EOF
}

# git_case <dir> — fixture with the dep committed on 2026-01-01 and the driver
# reviewed on 2026-01-15, as a git repo.
git_case() {
  build_fixture "$1" "2026-01-01" "2026-01-15"
  write_dep "$1" "2026-01-01" "Original body."
  git_fixture "$1" init -q
  commit_at "$1" "2026-01-01" "initial"
}

# --- TEST D: frontmatter-only change after review → not stale ----------------
d="$tmp_root/fm-only"
git_case "$d"
write_dep "$d" "2026-02-01" "Original body." "effort: medium"
commit_at "$d" "2026-02-01" "frontmatter sweep"
out_d="$(run_fixture "$d")"; rc_d=$?
if [ "$rc_d" -eq 0 ]; then ok "frontmatter-only change since review → exit 0 (#4005)"; else ko "frontmatter-only change since review → exit 0 (#4005) [got exit $rc_d]"; fi
assert_has "frontmatter-only run prints OK" "$out_d" "OK: Driver is fresh"

# --- TEST E: body change after review → stale ---------------------------------
e="$tmp_root/body"
git_case "$e"
write_dep "$e" "2026-02-01" "Original body." "effort: medium"
commit_at "$e" "2026-02-01" "frontmatter sweep"
write_dep "$e" "2026-02-02" "Changed behaviour."
commit_at "$e" "2026-02-02" "behaviour change"
out_e="$(run_fixture "$e")"; rc_e=$?
if [ "$rc_e" -eq 1 ]; then ok "body change since review → exit 1"; else ko "body change since review → exit 1 [got exit $rc_e]"; fi
assert_has "body-change run reports the dependency" "$out_e" "$DEP_REL"

# --- TEST F: uncommitted body change counts too -------------------------------
f="$tmp_root/worktree-body"
git_case "$f"
write_dep "$f" "2026-02-01" "Uncommitted behaviour change."
out_f="$(run_fixture "$f")"; rc_f=$?
if [ "$rc_f" -eq 1 ]; then ok "uncommitted body change → exit 1"; else ko "uncommitted body change → exit 1 [got exit $rc_f]"; fi
assert_has "uncommitted-change run reports the dependency" "$out_f" "$DEP_REL"

# --- TEST G: dependency created after the review → stale ----------------------
g="$tmp_root/new-dep"
build_fixture "$g" "2026-01-01" "2026-01-15"
rm -f "$g/$DEP_REL"
git_fixture "$g" init -q
commit_at "$g" "2026-01-01" "initial without dep"
if [ -n "$(git -C "$g" log --format=%H -- "$DEP_REL" 2>/dev/null)" ]; then
  ko "TEST G fixture: dependency must have no commit before the review"
fi
write_dep "$g" "2026-02-01" "Original body."
commit_at "$g" "2026-02-01" "add dep after review"
out_g="$(run_fixture "$g")"; rc_g=$?
if [ "$rc_g" -eq 1 ]; then ok "dep with no commit before the review → exit 1"; else ko "dep with no commit before the review → exit 1 [got exit $rc_g]"; fi
assert_has "no-baseline run reports the dependency" "$out_g" "$DEP_REL"

# --- TEST H: history missing (shallow clone) → fall back to reporting ---------
# Clone TEST D's repo at depth 1: the frontmatter-only change is real, but the
# pre-review commit is not in the clone, so the check cannot prove it and must
# report rather than pass.
h="$tmp_root/shallow"
git clone -q --depth 1 "file://$d" "$h" >/dev/null 2>&1
out_h="$(run_fixture "$h")"; rc_h=$?
if [ "$(git -C "$h" rev-parse --is-shallow-repository 2>/dev/null)" = "true" ]; then
  if [ "$rc_h" -eq 1 ]; then ok "shallow history without a pre-review commit → exit 1 (fallback)"; else ko "shallow history without a pre-review commit → exit 1 [got exit $rc_h]"; fi
  assert_has "shallow run reports the dependency" "$out_h" "$DEP_REL"
else
  ko "shallow fixture was not created"
fi

# --- TEST I: untracked dependency → date comparison only ----------------------
i="$tmp_root/untracked"
build_fixture "$i" "2026-01-01" "2026-01-15"
git_fixture "$i" init -q
write_dep "$i" "2026-02-01" "Original body."
out_i="$(run_fixture "$i")"; rc_i=$?
if [ "$rc_i" -eq 1 ]; then ok "untracked dep newer than review → exit 1 (fallback)"; else ko "untracked dep newer than review → exit 1 [got exit $rc_i]"; fi
assert_has "untracked run reports the dependency" "$out_i" "$DEP_REL"

echo ""
echo "RESULTS: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
