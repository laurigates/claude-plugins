#!/usr/bin/env bash
# check-ask-user-fallback.sh -- ratchet lint for skills that ask through Claude
# Code's `AskUserQuestion` and say nothing about harnesses without it (#4006).
#
# WHY
# pi, OpenCode and Antigravity load the same SKILL.md files but have no tool of
# that name, so "confirm with AskUserQuestion" has no path there and the model
# improvises. The convention, with the sentence to copy, is
# .claude/rules/skill-execution-structure.md § Confirmation Gates. It has to be
# in the skill itself: a plugin does not ship this repo's rules.
#
# FINDING
# A <plugin>/skills/**/SKILL.md whose BODY tells the model to use
# `AskUserQuestion` and nowhere says what to do where it "is unavailable". The
# `allowed-tools` grant is not a mention, and neither is a prohibition
# ("never `AskUserQuestion`", "without any `AskUserQuestion`"). Sidecar files
# are not scanned.
#
# BASELINE (scripts/ask-user-fallback-baseline.txt, override with --baseline)
# One skill path per line. A skill in it is WARN (exit 0); one that is not is
# ERROR new_hit; an entry with no current finding is ERROR stale_baseline,
# lowered with --update-baseline, which drops entries and never adds one. When
# the file does not exist, --update-baseline seeds it once.
#
# Usage:
#   bash scripts/check-ask-user-fallback.sh [--project-dir DIR]
#       [--baseline FILE] [--update-baseline]
#
# Exit codes:
#   0 - OK, or WARN (baseline-held skills only)
#   1 - ERROR: new_hit, stale_baseline or nothing_scanned
#   2 - usage error (unknown argument, missing value)
set -uo pipefail

usage() {
  sed -n '/^# Usage:/,/^#   2 - usage/p' "$0" | sed 's/^# \{0,1\}//'
}

proj_dir=""
baseline=""
update_baseline=0

while [ $# -gt 0 ]; do
  case "$1" in
    --project-dir|--baseline)
      if [ -z "${2:-}" ]; then
        echo "check-ask-user-fallback.sh: $1 requires a value" >&2
        exit 2
      fi
      case "$1" in
        --project-dir) proj_dir="$2" ;;
        --baseline) baseline="$2" ;;
      esac
      shift 2
      ;;
    --update-baseline) update_baseline=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *)
      echo "check-ask-user-fallback.sh: unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

script_self_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -z "$proj_dir" ]; then
  proj_dir="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
fi
if ! proj_dir="$(cd "$proj_dir" 2>/dev/null && pwd)"; then
  echo "check-ask-user-fallback.sh: --project-dir is not a directory" >&2
  exit 2
fi
[ -n "$baseline" ] || baseline="$proj_dir/scripts/ask-user-fallback-baseline.txt"
case "$baseline" in /*) ;; *) baseline="$PWD/$baseline" ;; esac

# `read -d ''` rather than a heredoc inside `$(...)`, which bash 3.2 misparses.
IFS= read -r -d '' PY_SRC <<'PY' || true
import glob
import os
import re
import sys

lib_dir, proj_dir, baseline, update = sys.argv[1:5]
sys.path.insert(0, lib_dir)
from repo_files import repo_files  # noqa: E402

TOOL = r"[`*]*AskUserQuestion[`*]*"
FALLBACK = re.compile(TOOL + r" is (?:unavailable|not available)", re.I)
PROHIBITION = re.compile(
    r"\b(?:never|not|no|without)(?: (?:use|call|an?|any|the))* " + TOOL, re.I)


def body(path):
    with open(path, encoding="utf-8") as fh:
        text = fh.read()
    match = re.match(r"---\n.*?\n---\n", text, re.S)
    # Prose wraps, so the phrases are matched over collapsed whitespace.
    return " ".join(text[match.end():].split() if match else text.split())


# Discovery runs from inside the project against relative paths (#2219).
os.chdir(proj_dir)
plugin_count = len([d for d in glob.glob("plugins/*-plugin") if os.path.isdir(d)])
skills = sorted(
    rel for rel in repo_files(".")
    if re.match(r"plugins/[^/]+-plugin/skills/.*SKILL\.md$", rel, re.I))

hits = set()
for path in skills:
    text = body(path)
    if FALLBACK.search(text):
        continue
    if "AskUserQuestion" in PROHIBITION.sub("", text):
        hits.add(path)

held = set()
exists = os.path.isfile(baseline)
if exists:
    with open(baseline, encoding="utf-8") as fh:
        held = {ln.strip() for ln in fh if ln.strip() and not ln.startswith("#")}
if update == "1" and skills:
    held = held & hits if exists else set(hits)
    with open(baseline, "w", encoding="utf-8") as fh:
        fh.write("# Skills that ask through AskUserQuestion with no fallback sentence yet --\n"
                 "# see scripts/check-ask-user-fallback.sh (#4006). Entries may only be\n"
                 "# removed; rewrite with --update-baseline, which never adds one.\n")
        fh.writelines(path + "\n" for path in sorted(held))

issues = []
if plugin_count and not skills:
    issues.append(("ERROR", "nothing_scanned", "",
                   "%d plugin dir(s) but zero SKILL.md discovered" % plugin_count))
for path in sorted(hits - held):
    issues.append(("ERROR", "new_hit", path,
                   "asks through AskUserQuestion with no fallback; add the sentence from "
                   ".claude/rules/skill-execution-structure.md, Confirmation Gates"))
for path in sorted(held - hits):
    issues.append(("ERROR", "stale_baseline", path,
                   "no longer a finding; lower the baseline with --update-baseline"))
for path in sorted(hits & held):
    issues.append(("WARN", "held", path, "no fallback sentence yet, held by the baseline"))

errors = [i for i in issues if i[0] == "ERROR"]
status = "ERROR" if errors else ("WARN" if issues else "OK")
print("=== ASK USER FALLBACK ===")
print("SKILLS_SCANNED=%d" % len(skills))
if not skills and not plugin_count:
    print("SCANNED_EMPTY=true")
print("HITS=%d" % len(hits))
print("BASELINE_ENTRIES=%d" % len(held))
print("STATUS=%s" % status)
if issues:
    more = " (+%d more)" % (len(issues) - 1) if len(issues) > 1 else ""
    print("REASON=%s: %s%s" % (issues[0][1], issues[0][2] or issues[0][3], more))
print("ISSUE_COUNT=%d" % len(issues))
if issues:
    print("ISSUES:")
    for severity, kind, path, msg in issues:
        skill = " SKILL=%s" % path if path else ""
        print("  - SEVERITY=%s TYPE=%s%s MSG=%s" % (severity, kind, skill, msg))
print("=== END ASK USER FALLBACK ===")
sys.exit(1 if errors else 0)
PY

python3 -c "$PY_SRC" "$script_self_dir/lib" "$proj_dir" "$baseline" "$update_baseline"
