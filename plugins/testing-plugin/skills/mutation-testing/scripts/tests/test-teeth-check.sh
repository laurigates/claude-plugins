#!/usr/bin/env bash
# Tests for plugins/testing-plugin/skills/mutation-testing/scripts/teeth-check.py,
# which replaced agent-patterns-plugin's mutation-check.sh (#3043).
#
# The load-bearing property is that every target file is byte-identical after the
# run on EVERY exit path: tests pass, fail, hang, die to a signal, or the script
# itself is terminated. The second is that only a failing test counts as a kill:
# a red baseline, a mutant that no longer builds and a timeout are never `killed`.
#
# Only stub runners and python3's own unittest are used. TEETH_CHECK_SCRIPT
# overrides the script under test, so a broken copy can prove these cases can fail.
#
# Run: bash plugins/testing-plugin/skills/mutation-testing/scripts/tests/test-teeth-check.sh

# shellcheck disable=SC2016 # stub commands are single-quoted on purpose

set -uo pipefail
# A hook or agent shell can carry these; they would point git at another repo.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_COMMON_DIR GIT_OBJECT_DIRECTORY
unset GIT_NAMESPACE GIT_PREFIX

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
script="${TEETH_CHECK_SCRIPT:-$here/../teeth-check.py}"
contract="$here/../../../../../../scripts/check-structured-output-contract.sh"
[ -f "$script" ] || { echo "FAIL: script under test not found: $script" >&2; exit 1; }

sandbox=$(mktemp -d "${TMPDIR:-/tmp}/test-teeth-check.XXXXXX") || exit 1
[ -d "$sandbox" ] || exit 1
trap 'rm -rf "$sandbox"' EXIT
# The script keeps its logs under TMPDIR; keep them inside the sandbox.
mkdir "$sandbox/tmp"
export TMPDIR="$sandbox/tmp"

pass=0
fail=0
ok() { pass=$((pass + 1)); }
bad() { printf 'FAIL %s\n' "$1"; fail=$((fail + 1)); }
eq() { if [ "$2" = "$3" ]; then ok; else bad "$1 (expected '$3', got '$2')"; fi; }
has() { if grep -qxF -- "$2" <<<"$OUT"; then ok; else bad "$1 (no line '$2' in: $OUT)"; fi; }
has_part() { if grep -qF -- "$2" <<<"$OUT"; then ok; else bad "$1 (no '$2' in: $OUT)"; fi; }
hasnt() { if grep -qF -- "$2" <<<"$OUT"; then bad "$1 (unexpected '$2')"; else ok; fi; }
valid() { if bash "$contract" --validate - <<<"$OUT" >/dev/null 2>&1; then ok; else bad "$1 output contract (in: $OUT)"; fi; }
run() { OUT=$(python3 "$script" "$@" 2>"$sandbox/stderr"); RC=$?; }
# A killed child whose parent is gone can stay a zombie, and `kill -0` succeeds on one.
alive() { kill -0 "$1" 2>/dev/null && [ "$(ps -o stat= -p "$1" 2>/dev/null | cut -c1)" != Z ]; }
wait_for() { # wait_for <command...>, bounded at 15 s
  local n=0
  until "$@" 2>/dev/null; do n=$((n + 1)); [ "$n" -lt 150 ] || return 1; sleep 0.1; done
}

repo="$sandbox/repo"
mkdir "$repo"
cd "$repo" || exit 1
git init -q .
git config user.email t@example.com
git config user.name t
git config commit.gpgsign false

# calc.py: the first commit has the bug, the second the fix.
printf 'def limit(n):\n    return n > 3\n\n\ndef label():\n    return "a"\n' >calc.py
printf 'x = 1\n' >other.py
git add calc.py other.py
git commit -qm old
printf 'def limit(n):\n    return n >= 3\n\n\ndef label():\n    return "a"\n' >calc.py
cat >test_calc.py <<'PY'
import unittest
import calc


class T(unittest.TestCase):
    def test_limit(self):
        self.assertTrue(calc.limit(3))

    def test_label_type(self):
        self.assertIsInstance(calc.label(), str)
PY
printf '#!/bin/sh\nx=1\necho "$x"\n' >run.sh
chmod 750 run.sh
git add calc.py test_calc.py run.sh
git commit -qm new
fixed=$(cat calc.py)
suite=(python3 -m unittest test_calc)

# --- A. --from-ref: the new test fails on the old source ---
run --from-ref HEAD~1 calc.py --expect test_limit -- "${suite[@]}"
eq "A1 exit" "$RC" 0
has "A2 baseline" "BASELINE=green"
has "A3 verdict" "MUTANT=killed"
has_part "A4 names the failing test" "FAILED_TEST=test_limit"
hasnt "A5 passing test not named" "test_label_type"
has "A6 status" "STATUS=OK"
has "A7 restored" "RESTORED=true"
eq "A8 content" "$(cat calc.py)" "$fixed"
eq "A9 tree clean" "$(git status --porcelain)" ""
valid A10

# A test that passes on the old source pins nothing.
run --from-ref HEAD~1 calc.py -- python3 -m unittest test_calc.T.test_label_type
eq "A11 exit" "$RC" 0
has "A12 verdict" "MUTANT=survived"
has "A13 status" "STATUS=WARN"
valid A14

# --- B. --from-ref refusals ---
run --from-ref HEAD~1 other.py -- "${suite[@]}"
eq "B1 same content at ref: exit" "$RC" 1
has_part "B2" "TYPE=no_change"
run --from-ref HEAD~1 run.sh -- "${suite[@]}"
eq "B3 absent at ref: exit" "$RC" 1
has_part "B4" "TYPE=missing_at_ref"
run --from-ref no-such-ref calc.py -- "${suite[@]}"
eq "B5 bad ref: exit" "$RC" 1
has_part "B6" "TYPE=bad_ref"
hasnt "B7 no verdict" "MUTANT="
valid B8

# --- C. a table: killed, survived, masked, broken, timeout, each reported apart ---
cat >"$sandbox/table.json" <<'JSON'
[
  {"label": "boundary", "file": "calc.py", "before": "n >= 3", "after": "n > 3", "expect": "test_limit"},
  {"label": "label text", "file": "calc.py", "before": "\"a\"", "after": "\"b\""},
  {"label": "wrong test", "file": "calc.py", "before": "\"a\"", "after": "1", "expect": ["test_limit"]},
  {"label": "syntax", "file": "calc.py", "before": "def label():", "after": "def label(:"},
  {"label": "import", "file": "calc.py", "before": "def label():", "after": "import no_such_mod_x\ndef label():"},
  {"label": "hang", "file": "calc.py", "before": "    return n >= 3\n\n", "after": "    while True:\n        pass\n\n"}
]
JSON
run --mutants "$sandbox/table.json" --timeout 5 -- "${suite[@]}"
eq "C1 exit" "$RC" 0
eq "C2 verdicts in table order" "$(grep '^MUTANT=' <<<"$OUT" | cut -d= -f2 | tr '\n' ' ')" "killed survived masked broken broken timeout "
has "C3 label" "LABEL=wrong test"
has_part "C3 names what was expected" "not every expected one: test_limit"
for want in KILLED=1 SURVIVED=1 MASKED=1 BROKEN=2 TIMEOUT=1 STATUS=WARN ISSUE_COUNT=5 RESTORED=true; do
  has "C4 $want" "$want"
done
eq "C5 content" "$(cat calc.py)" "$fixed"
valid C6
log=$(grep '^LOG=' <<<"$OUT" | head -1 | cut -d= -f2-)
if grep -q AssertionError "$log"; then ok; else bad "C7 log holds the failure message"; fi

# --- D. a pattern must match exactly once; all bad ones are listed before anything runs ---
cat >"$sandbox/bad.json" <<'JSON'
[
  {"label": "none", "file": "calc.py", "before": "absent", "after": "x"},
  {"label": "twice", "file": "calc.py", "before": "return", "after": "x"},
  {"label": "fine", "file": "calc.py", "before": "n >= 3", "after": "n > 3"}
]
JSON
run --mutants "$sandbox/bad.json" -- touch "$sandbox/gate-ran"
eq "D1 exit" "$RC" 1
has_part "D2 none" "none: pattern matched 0 times"
has_part "D3 twice" "twice: pattern matched 2 times"
has "D4 count" "ISSUE_COUNT=2"
if [ -e "$sandbox/gate-ran" ]; then bad "D5 tests ran"; else ok; fi
valid D6
# Overlapping occurrences are ambiguous too.
printf 'aaa\n' >rep.txt
git add rep.txt
run --replace rep.txt aa b -- true
has_part "D7 overlap" "pattern matched 2 times"

# --- E. red baseline stops the run ---
run --replace calc.py 'n >= 3' 'n > 3' -- sh -c 'echo "FAIL: already red"; exit 1'
eq "E1 exit" "$RC" 1
has "E2" "BASELINE=red"
has_part "E3" "FAILED_TEST=already red"
has_part "E4" "TYPE=baseline_red"
hasnt "E5 no verdict" "MUTANT="
eq "E6 content" "$(cat calc.py)" "$fixed"
valid E7
run --replace calc.py 'n >= 3' 'n > 3' -- teeth-check-no-such-command
eq "E8 unrunnable: exit" "$RC" 1
has_part "E9" "TYPE=gate_not_runnable"
run --replace calc.py 'n >= 3' 'n > 3' --timeout 1 -- sleep 30
eq "E10 baseline timeout: exit" "$RC" 1
has_part "E11" "TYPE=baseline_timeout"

# --- F. refuses when a target holds content git does not have ---
printf '# wip\n' >>calc.py
wip=$(cat calc.py)
run --from-ref HEAD~1 calc.py -- true
eq "F1 unstaged: exit" "$RC" 1
has_part "F2" "TYPE=unsaved_changes"
eq "F3 untouched" "$(cat calc.py)" "$wip"
run --from-ref HEAD~1 calc.py --allow-dirty -- true
eq "F4 --allow-dirty: exit" "$RC" 0
eq "F5 wip restored" "$(cat calc.py)" "$wip"
git add calc.py
run --from-ref HEAD~1 calc.py -- true
eq "F6 staged content is safe in git: exit" "$RC" 0
eq "F7 wip restored" "$(cat calc.py)" "$wip"
git reset -q --hard
printf 'v = 1\n' >untracked.py
run --replace untracked.py 1 2 -- true
has_part "F8 untracked" "TYPE=unsaved_changes"
(cd "$sandbox" && printf 'v = 1\n' >nogit.py)
run --replace "$sandbox/nogit.py" 1 2 -- true
has_part "F9 outside git" "TYPE=unsaved_changes"
rm untracked.py

# --- G. a signal mid-test: restored, tests and their children stopped, exit 128+N ---
cat >"$sandbox/hang.sh" <<'SH'
grep -q 'n >= 3' calc.py && exit 0
sleep 60 &
echo $! >"$1"
wait
SH
gone() { ! alive "$child"; }
# A background job starts with SIGINT ignored, and nohup ignores SIGHUP: reset them first.
reset='import os, signal, sys
for each in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
    signal.signal(each, signal.SIG_DFL)
os.execvp(sys.argv[1], sys.argv[1:])'
for spec in TERM:143 INT:130 HUP:129; do
  name=${spec%:*}
  pids="$sandbox/g-$name.pid"
  python3 -c "$reset" python3 "$script" --replace calc.py 'n >= 3' 'n > 3' -- sh "$sandbox/hang.sh" "$pids" >"$sandbox/g.out" 2>/dev/null &
  helper=$!
  wait_for test -s "$pids" || bad "G0 $name: tests started"
  child=$(cat "$pids" 2>/dev/null)
  if grep -q 'n > 3' calc.py; then ok; else bad "G1 $name precondition: mutant on disk"; fi
  kill "-$name" "$helper"
  wait "$helper"
  eq "G2 $name exit" "$?" "${spec#*:}"
  OUT=$(cat "$sandbox/g.out")
  eq "G3 $name content" "$(cat calc.py)" "$fixed"
  has "G4 $name" "RESTORED=true"
  has_part "G5 $name" "stopped by SIG$name"
  hasnt "G6 $name no verdict" "MUTANT="
  valid "G7 $name"
  if wait_for gone; then ok; else bad "G8 $name child still running"; kill -KILL "$child"; fi
  git checkout -q -- calc.py # so one failing signal does not fail the next
done

# --- H. mode and symlink survive; .sh gets a syntax check ---
ln -s run.sh link.sh
run --replace link.sh x=1 x=2 -- sh -c '[ "$(./run.sh)" = 1 ]'
has "H1" "MUTANT=killed"
has "H2 no test name parsed" "FAILED_TEST=unknown"
# shellcheck disable=SC2012 # ls -l prints modes the same on BSD and GNU
mode() { ls -l "$1" | cut -c1-10; }
eq "H3 mode" "$(mode run.sh)" "-rwxr-x---"
if [ -L link.sh ]; then ok; else bad "H4 symlink replaced"; fi
run --replace run.sh 'x=1' 'if x=1' -- sh -c './run.sh || { echo "FAIL: prints 1"; exit 1; }'
has "H5 unparseable shell mutant is broken, not killed" "MUTANT=broken"
eq "H6 tree" "$(git status --porcelain)" "?? link.sh"
rm link.sh

# --- H2. the test command deletes, locks or chmods the target: content and mode come back ---
relock() { git reset -q --hard; chmod 750 run.sh; }
for damage in 'rm run.sh' 'chmod 000 run.sh' 'chmod 444 run.sh' 'git checkout -q run.sh; chmod 644 run.sh'; do
  run --replace run.sh x=1 x=2 -- sh -c "grep -q x=1 run.sh || { $damage; exit 1; }"
  has "H7 $damage: verdict" "MUTANT=killed"
  has "H8 $damage" "RESTORED=true"
  eq "H9 $damage: mode" "$(mode run.sh)" "-rwxr-x---"
  eq "H10 $damage: tree" "$(git status --porcelain)" ""
  relock
done
# The same during the baseline: refused, with the file back and a complete report.
for damage in 'rm run.sh' 'chmod 000 run.sh' 'echo "# x" >>run.sh'; do
  [ "$damage $(id -u)" = 'chmod 000 run.sh 0' ] && continue # root can still read it
  run --replace run.sh x=1 x=2 -- sh -c "$damage"
  eq "H11 $damage: exit" "$RC" 1
  has_part "H12 $damage" "TYPE=gate_edits_target"
  has "H13 $damage" "RESTORED=true"
  eq "H14 $damage: mode" "$(mode run.sh)" "-rwxr-x---"
  eq "H15 $damage: tree" "$(git status --porcelain)" ""
  valid "H16 $damage"
  relock
done
# Any other file error ends in a report as well, not in a traceback.
run --replace calc.py 'n >= 3' 'n > 3' -- sh -c 'rm -rf "$TMPDIR"/teeth-check.*'
eq "H17 logs deleted: exit" "$RC" 1
has_part "H18" "TYPE=file_error"
has "H19" "RESTORED=true"
valid H20
chmod 444 calc.py
if [ ! -w calc.py ]; then # root can write to it anyway
  run --replace calc.py 'n >= 3' 'n > 3' -- true
  eq "H21 read-only target: exit" "$RC" 1
  has_part "H22" "TYPE=write_failed"
fi
chmod 644 calc.py

# --- H3. what tells a mutant's result from the runner's own noise ---
run --replace calc.py 'n >= 3' 'n > 3' -- sh -c 'grep -q ">= 3" calc.py || exit 127'
has "H23 a command that no longer runs is not a kill" "MUTANT=broken"
run --replace calc.py 'def label():' 'def label(:' -- grep -q 'def label():' calc.py
has "H24 unparseable Python mutant is broken, not killed" "MUTANT=broken"
run --replace calc.py 'n >= 3' 'n > 3' -- sh -c 'echo "error: could not compile"; grep -q ">= 3" calc.py'
has "H25 a build message the baseline prints too is ignored" "MUTANT=killed"
# Whole-second mtimes: every run must see a new one, or a build reuses stale output.
: >"$sandbox/mtimes"
run --replace calc.py 'n >= 3' 'n > 3' --replace calc.py '"a"' '"b"' --replace calc.py '"a"' '"c"' -- \
  python3 -c 'import os, sys; print(int(os.stat("calc.py").st_mtime), file=open(sys.argv[1], "a"))' "$sandbox/mtimes"
eq "H26 mtime moves on" "$(sort -u "$sandbox/mtimes" | wc -l | tr -d ' ')" 4

# --- H4. a target the tests delete or replace comes back with its own mode ---
mode_of() { python3 -c 'import os, sys; print(oct(os.stat(sys.argv[1]).st_mode & 0o7777))' "$1"; }
run --replace run.sh x=1 x=2 -- sh -c 'grep -q x=1 run.sh || { rm run.sh; exit 1; }'
has "H27 deleted" "MUTANT=killed"
has "H28 restored" "RESTORED=true"
eq "H29 mode after a delete" "$(mode_of run.sh)" 0o750
run --replace run.sh x=1 x=2 -- sh -c 'grep -q x=1 run.sh || { echo new >new.sh; mv new.sh run.sh; exit 1; }'
has_part "H30 replaced" "TYPE=changed_during_run"
eq "H31 mode after a replace" "$(mode_of run.sh)" 0o750
eq "H32 tree" "$(git status --porcelain)" ""

# A baseline that deletes the target, or makes it unreadable, gets a report and not a traceback.
for gate in 'rm calc.py' 'chmod 000 calc.py' 'rm calc.py; mkdir calc.py; rmdir calc.py'; do
  run --replace calc.py 'n >= 3' 'n > 3' -- sh -c "$gate"
  # root can read a mode-000 file, so that gate changes nothing root can see
  if [ "$gate $(id -u)" != 'chmod 000 calc.py 0' ]; then
    eq "H33 $gate: exit" "$RC" 1
    has_part "H34 $gate" "TYPE=gate_edits_target"
    hasnt "H35 $gate: no verdict" "MUTANT="
  fi
  has "H36 $gate" "RESTORED=true"
  valid "H37 $gate"
  eq "H38 $gate: tree" "$(git status --porcelain)" ""
done

# A baseline that only changes the mode would make every mutant run with it.
for change in 'chmod 640 run.sh' 'chmod 550 run.sh'; do
  chmod 750 run.sh
  run --replace run.sh x=1 x=2 -- sh -c "$change"
  has_part "H39 $change" "TYPE=gate_edits_target"
  hasnt "H40 $change: no verdict" "MUTANT="
  eq "H41 $change: mode" "$(mode_of run.sh)" 0o750
done

# A baseline that puts a link to an identical copy in place of the target would send
# the mutant into that copy.
for link in 'ln -s' ln; do
  cp calc.py "$sandbox/copy.py"
  run --replace calc.py 'n >= 3' 'n > 3' -- sh -c "rm calc.py; $link '$sandbox/copy.py' calc.py"
  has_part "H19 $link" "TYPE=gate_edits_target"
  hasnt "H20 $link: no verdict" "MUTANT="
  has "H21 $link" "RESTORED=true"
  eq "H22 $link: the copy" "$(cat "$sandbox/copy.py")" "$fixed"
  eq "H23 $link: tree" "$(git status --porcelain)" ""
  # The same during a mutant: the restore leaves the linked file alone.
  printf 'victim\n' >"$sandbox/copy.py"
  run --replace calc.py 'n >= 3' 'n > 3' -- \
    sh -c "grep -q '>= 3' calc.py || { rm calc.py; $link '$sandbox/copy.py' calc.py; exit 1; }"
  has_part "H24 $link" "TYPE=changed_during_run"
  eq "H25 $link: the linked file" "$(cat "$sandbox/copy.py")" victim
  eq "H26 $link: content" "$(cat calc.py)" "$fixed"
done

# --- I. a file edited by someone else during the run is kept aside ---
run --replace calc.py 'n >= 3' 'n > 3' -- sh -c 'grep -q ">= 3" calc.py || { echo "# mine" >>calc.py; exit 1; }'
eq "I1 exit" "$RC" 1
has_part "I2" "TYPE=changed_during_run"
eq "I3 content" "$(cat calc.py)" "$fixed"
kept=$(sed -n 's/.*kept at \(.*\)$/\1/p' <<<"$OUT" | tail -1)
if grep -q '# mine' "$kept"; then ok; else bad "I4 the edit is kept"; fi

# Truncating the file leaves a prefix of the mutant, which is still someone's edit.
run --replace calc.py 'n >= 3' 'n > 3' -- sh -c 'grep -q ">= 3" calc.py || { : >calc.py; exit 1; }'
eq "I6 truncated: exit" "$RC" 1
has_part "I7 truncated" "TYPE=changed_during_run"
eq "I8 content" "$(cat calc.py)" "$fixed"
kept=$(sed -n 's/.*kept at \(.*\)$/\1/p' <<<"$OUT" | tail -1)
if [ -f "$kept" ] && [ ! -s "$kept" ]; then ok; else bad "I9 the empty version is kept"; fi

# Two mutants with an edit each: the second kept copy does not replace the first.
printf '%s' '[{"label": "one", "file": "calc.py", "before": "n >= 3", "after": "n > 3"},
  {"label": "two", "file": "calc.py", "before": "n >= 3", "after": "n < 3"}]' >"$sandbox/edits.json"
run --mutants "$sandbox/edits.json" -- sh -c 'grep -q ">= 3" calc.py && exit 0
  if grep -q "n > 3" calc.py; then echo "# first" >>calc.py; else : >calc.py; fi; exit 1'
first=$(sed -n 's/^  - .*kept at \(.*\)$/\1/p' <<<"$OUT" | head -1)
if grep -q '# first' "$first"; then ok; else bad "I9c the first edit is still kept"; fi
eq "I9d content" "$(cat calc.py)" "$fixed"

# A link in place of the target is removed; the file behind it is not touched.
printf 'victim\n' >"$sandbox/victim"
chmod 600 "$sandbox/victim"
chmod 755 calc.py
# shellcheck disable=SC2016 # expanded by the test command's shell
VICTIM="$sandbox/victim" run --allow-dirty --replace calc.py 'n >= 3' 'n > 3' -- \
  sh -c 'grep -q ">= 3" calc.py || { rm calc.py; ln -s "$VICTIM" calc.py; exit 1; }'
has_part "I9e linked" "TYPE=changed_during_run"
if [ ! -L calc.py ]; then ok; else bad "I9f the link is removed"; fi
eq "I9g content" "$(cat calc.py)" "$fixed"
eq "I9h linked file" "$(cat "$sandbox/victim")" victim
eq "I9i linked mode" "$(python3 -c 'import os,sys; print(oct(os.stat(sys.argv[1]).st_mode)[-3:])' "$sandbox/victim")" 600
chmod 644 calc.py

# A directory in place of the target cannot be restored, and keeps its mode.
run --replace calc.py 'n >= 3' 'n > 3' -- \
  sh -c 'grep -q ">= 3" calc.py || { rm calc.py; mkdir -m 755 calc.py; exit 1; }'
has_part "I9j directory" "TYPE=restore_failed"
eq "I9k directory mode" "$(python3 -c 'import os; print(oct(os.stat("calc.py").st_mode)[-3:])')" 755
rmdir calc.py
printf '%s\n' "$fixed" >calc.py

# Our own write, cut short by a signal, is not an edit: neither half-written nor not started.
cut_short() {
  python3 - "$script" "$sandbox" <<'PY'
import importlib.util
import sys
import tempfile
from pathlib import Path

spec = importlib.util.spec_from_file_location("teeth_check", sys.argv[1])
teeth = importlib.util.module_from_spec(spec)
sys.modules["teeth_check"] = teeth
spec.loader.exec_module(teeth)
real_write = Path.write_bytes


def stop_after(size):
    def write(path, data):
        if size is not None:
            real_write(path, data[:size])
        raise teeth.Interrupted(15)

    return write


for step in ("apply", "restore"):
    for size in (None, 0, 2):
        work = Path(tempfile.mkdtemp(dir=sys.argv[2]))
        target = work / "a.txt"
        target.write_bytes(b"original\n")
        report = teeth.Report()
        snapshot = teeth.Snapshot([target], work, report)
        if step == "restore":
            snapshot.apply({target: b"mutant\n"})
        Path.write_bytes = stop_after(size)
        try:
            snapshot.apply({target: b"mutant\n"}) if step == "apply" else snapshot.restore()
            sys.exit("not interrupted")
        except teeth.Interrupted:
            pass
        finally:
            Path.write_bytes = real_write
        if not snapshot.restore() or target.read_bytes() != b"original\n" or report.issues:
            sys.exit(f"{step} cut at {size}: {target.read_bytes()} {report.issues}")

# With several targets, restoring the first must not forget the unfinished second.
work = Path(tempfile.mkdtemp(dir=sys.argv[2]))
pair = [work / "a.txt", work / "b.txt"]
for target in pair:
    target.write_bytes(b"original\n")
report = teeth.Report()
snapshot = teeth.Snapshot(pair, work, report)


def stop_in_second(path, data):
    if path == pair[1]:
        real_write(path, data[:2])
        raise teeth.Interrupted(15)
    return real_write(path, data)


Path.write_bytes = stop_in_second
try:
    snapshot.apply(dict.fromkeys(pair, b"mutant\n"))
    sys.exit("not interrupted")
except teeth.Interrupted:
    pass
finally:
    Path.write_bytes = real_write
if not snapshot.restore() or report.issues or any(p.read_bytes() != b"original\n" for p in pair):
    sys.exit(f"two targets: {[p.read_bytes() for p in pair]} {report.issues}")
PY
}
if cut_short; then ok; else bad "I9b a write cut short by a signal is not reported as an edit"; fi

# --- I2. a glob character in a file name is literal (Next.js `[id].ts`) ---
printf 'v = 1\n' >'[AB].py'
printf 'other\n' >A.py # sorts first, so a glob match would compare the wrong file
git add A.py '[AB].py'
run --replace '[AB].py' 1 2 -- sh -c 'grep -q "v = 1" "[AB].py"'
has "I5 glob name" "MUTANT=killed"
git rm -qf A.py ':(literal)[AB].py'

# --- I3. replacement text that starts with a dash; argparse rejected it before Python 3.12 ---
printf 'cp -f a -- b\n' >flags.txt
git add flags.txt
for py in python3 python3.9 python3.10 python3.11 /usr/bin/python3; do
  "$py" -c 'import sys; sys.exit(sys.version_info < (3, 9))' 2>/dev/null || continue
  for pair in '-f --force' '-f --expect' '-- -'; do
    OUT=$("$py" "$script" --replace flags.txt "${pair% *}" "${pair#* }" --expect=--force -- sh -c 'grep -q -- "-f a -- b" flags.txt || { echo "FAIL: --force is off"; exit 1; }' 2>&1)
    has "I14 $py: $pair" "LABEL=${pair% *} -> ${pair#* }"
    has "I15 $py: $pair" "MUTANT=killed"
  done
done
git rm -qf flags.txt

# --- I4. --replace takes any literal, leading dashes included ---
printf 'a -> b --flag -x end\n' >dash.txt
printf 'a -- b\n' >dashes.txt
git add dash.txt dashes.txt
run --replace dashes.txt -- ++ -- grep -qx 'a -- b' dashes.txt
has "I10 literal --" "MUTANT=killed"
for pair in '-> =>' '--flag --other' '-x -y' 'end --' '--flag --expect'; do
  run --replace dash.txt "${pair% *}" "${pair#* }" -- grep -qx 'a -> b --flag -x end' dash.txt
  has "I11 literal $pair" "MUTANT=killed"
  has "I12 label $pair" "LABEL=${pair% *} -> ${pair#* }"
done
run --replace dash.txt -x -y --expect one --replace dash.txt '->' '=>' -- sh -c 'grep -qx -e "a -> b --flag -x end" dash.txt || { echo "FAIL: one"; exit 1; }'
has "I13 two replacements and an option between them" "KILLED=2"
git rm -qf dash.txt dashes.txt

# --- J. usage errors exit 2 ---
for args in "--from-ref HEAD~1 calc.py" "--from-ref HEAD~1 -- true" "calc.py -- true" \
  "--mutants $sandbox/absent.json -- true" "--from-ref HEAD~1 calc.py --mutants $sandbox/table.json -- true" \
  "--replace calc.py a a -- true" "--replace calc.py a -- true" "--replace calc.py a" "--replace calc.py a b --mutants $sandbox/table.json -- true" \
  "--mutants $sandbox/table.json --expect x -- true" "--from-ref HEAD~1 calc.py --"; do
  # shellcheck disable=SC2086 # split on purpose
  run $args
  eq "J usage: $args" "$RC" 2
done
run --replace calc.py a -- true
if grep -q "took '--' as AFTER" "$sandbox/stderr"; then ok; else bad "J forgotten AFTER is named"; fi
printf '[{"label": "x", "file": "calc.py", "before": "a", "after": "b", "expected": "t"}]\n' >"$sandbox/typo.json"
run --mutants "$sandbox/typo.json" -- true
eq "J unknown table field" "$RC" 2

# --- K. runner output: failing names are parsed, build failures are not kills ---
# case_out <label> <verdict> <name or ''> <runner output>
case_out() {
  printf '%s\n' "$4" >"$sandbox/canned"
  run --replace calc.py 'n >= 3' 'n > 3' -- sh -c "grep -q '>= 3' calc.py || { cat '$sandbox/canned'; exit 1; }"
  has "K $1 verdict" "MUTANT=$2"
  [ -z "$3" ] || has "K $1 name" "FAILED_TEST=$3"
}
case_out pytest killed "tests/test_a.py::test_x[a b]" 'FAILED tests/test_a.py::test_x[a b] - SyntaxError: expected'
case_out pytest-collect broken "" 'ERROR tests/test_a.py - ImportError
!!!! Interrupted: 1 error during collection !!!!'
case_out go killed "TestA/sub" $'    --- FAIL: TestA/sub (0.00s)\nFAIL\texample.com/x\t0.1s'
case_out go-build broken "" $'./x.go:3:1: undefined: y\nFAIL\texample.com/x [build failed]'
case_out cargo killed "tests::limit" 'test tests::limit ... FAILED'
case_out cargo-build broken "" 'error: could not compile `x` (lib) due to 1 previous error'
case_out vitest killed "src/a.test.ts > suite > name" $' \033[31mFAIL\033[39m  src/a.test.ts > suite > name'
case_out vitest-project killed "src/a.test.ts > suite > name" ' FAIL  |unit| src/a.test.ts > suite > name'
case_out vitest-suite broken "" ' FAIL  src/a.test.ts [ src/a.test.ts ]
Error: Transform failed'
case_out jest killed "suite › name" 'FAIL src/a.test.js
  ● suite › name'
case_out jest-suite broken "" 'FAIL src/a.test.js
  ● Test suite failed to run'
case_out bun killed "suite > name" '(fail) suite > name [0.12ms]'
case_out tap killed "limit holds" 'not ok 2 - limit holds'
case_out node-spec killed "limit holds" '✖ limit holds (4.2ms)
✖ failing tests:
✖ limit holds (4.2ms)'
case_out node-load broken "" 'not ok 1 - tests/n.mjs
  SyntaxError: Unexpected identifier'
case_out shell killed "A1 exit code" 'FAIL A1 exit code
FAIL=1'
# A shell suite that quotes ` > ` in a message is not Vitest.
case_out shell-quote killed "A2 got a > b" 'FAIL A2 got a > b'
case_out tsc broken "" 'src/a.ts(1,2): error TS2304: Cannot find name'
# With no name to compare, the script cannot say whether the expected test failed.
run --replace calc.py 'n >= 3' 'n > 3' --expect test_v -- sh -c 'grep -q ">= 3" calc.py || { echo "assertion in test_v broke"; exit 1; }'
has "K unnamed verdict" "MUTANT=unnamed"
has "K unnamed name" "FAILED_TEST=unknown"
has "K unnamed count" "UNNAMED=1"
has "K unnamed is not masked" "MASKED=0"
has_part "K unnamed message" "no test name was recognised"
has "K unnamed status" "STATUS=WARN"
valid "K unnamed"

printf '%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
