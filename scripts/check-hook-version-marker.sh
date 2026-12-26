#!/usr/bin/env bash
# check-hook-version-marker.sh — every blocking hook appends its plugin's
# version marker through lib/hook-block.sh, or is listed in the baseline of
# hooks not migrated yet (#3532).
#
# WHY
# Since Claude Code 2.1.317 the harness labels plugin hook output
# "[command hook N]" with no script path, so friction_parse.py cannot tell
# which plugin build produced a block, and the weekly report's build-share row
# lost its source. A blocking hook now sources hooks/lib/hook-block.sh and
# appends "[<plugin>@<version>]", read from its own plugin.json, to the block
# message. This guard keeps new blocking hooks from shipping without it.
#
# SCOPE
# A "blocking emitter" is a script that a plugin's hook JSON registers as a
# command (${CLAUDE_PLUGIN_ROOT}/<path>, in plugins/*-plugin/hooks.json,
# hooks/hooks.json or the inline hooks of .claude-plugin/plugin.json) and whose
# code contains `exit 2`, "block", "deny" or a hook_block call. Unregistered scripts (a usage
# error that exits 2) are not judged. A script "uses the helper" when a
# non-comment line sources hook-block.sh and another calls hook_block,
# hook_block_msg or hook_version_marker.
#
# ENFORCED (STATUS=ERROR, exit 1):
#   unmarked_emitter      a blocking emitter that does not use the helper and
#                         is not in the baseline
#   stale_baseline_entry  a baseline line that is not an unmarked blocking
#                         emitter (migrated, removed, or no longer blocking);
#                         delete the line, so the baseline only shrinks
#   helper_copy_drift     a plugins/*/hooks/lib/hook-block.sh that differs from
#                         the canonical plugins/hooks-plugin/hooks/lib/hook-block.sh
#                         (plugins install independently, so each ships a copy)
#   helper_missing        a hook uses the helper but its plugin has no
#                         hooks/lib/hook-block.sh
#   canonical_missing     the canonical helper is absent
#   nothing_scanned       no hook JSON under the project dir
#
# Baseline: scripts/hook-version-marker-baseline.txt, one repo-relative path per
# line, '#' comments. Seeded with every blocking emitter at landing; the
# per-plugin migration PRs remove their lines.
#
# Usage: bash scripts/check-hook-version-marker.sh [--project-dir DIR]
# Exit:  0 = OK, 1 = ERROR, 2 = usage
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

while [ $# -gt 0 ]; do
  case "$1" in
    --project-dir)
      [ $# -ge 2 ] || { echo "ERROR: --project-dir needs a value" >&2; exit 2; }
      PROJECT_DIR="$2"; shift 2 ;;
    --project-dir=*)
      PROJECT_DIR="${1#*=}"; shift ;;
    -h|--help)
      sed -n '2,41p' "$0"; exit 0 ;;
    *)
      echo "ERROR: unknown argument: $1" >&2; exit 2 ;;
  esac
done

[ -d "$PROJECT_DIR" ] || { echo "ERROR: project dir not found: $PROJECT_DIR" >&2; exit 2; }
PROJECT_DIR="$(cd "$PROJECT_DIR" && pwd)"

# Discovery runs from inside the project root against relative paths, so a root
# that is itself under a worktree or tmp directory still scans.
cd "$PROJECT_DIR" || exit 2
python3 - <<'PY'
import glob
import json
import os
import re
import sys

CANONICAL = "plugins/hooks-plugin/hooks/lib/hook-block.sh"
BASELINE = "scripts/hook-version-marker-baseline.txt"
# hook_block exits 2 itself, so a call to it blocks without a literal exit 2.
BLOCK_RE = re.compile(
    r"""\bexit\s+["']?2\b|\bexit\s*\(\s*2\s*\)|\\?"(?:block|deny)\\?"|\bhook_block\b(?!\s*\(\s*\))"""
)
HEREDOC_RE = re.compile(r"""<<(-?)[ \t]*(["']?)([A-Za-z_][A-Za-z0-9_]*)\2""")
SOURCE_RE = re.compile(r'(?:^|[;&|(]|\s)(?:\.|source)\s+[^;&|\n]*hook-block\.sh\b')
CALL_RE = re.compile(r'\bhook_(?:block|block_msg|version_marker)\b(?!\s*\(\s*\))')
ROOT_RE = re.compile(r'\$\{?CLAUDE_PLUGIN_ROOT\}?["\']?/([^\s"\']+)')

issues = []


def add(kind, msg):
    issues.append((kind, " ".join(msg.split())))


def read(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as fh:
            return fh.read()
    except OSError:
        return None


def code_only(text):
    """Script text without shell comments, so a header that mentions `exit 2`
    does not make a hook a blocking emitter.

    A comment is a `#` outside quotes that starts a word. A `#` inside "..." or
    '...' (an issue number in a message) is kept, also when the quoted text
    spans lines. A backslash escapes the next character outside quotes and
    inside "...", never inside '...'. Heredoc bodies are kept as they are: an
    apostrophe in one opens no quote."""
    out = []
    quote = None
    heredocs = []  # (delimiter, strip leading tabs) of bodies still to come
    for line in text.splitlines():
        if heredocs and quote is None:
            word, dash = heredocs[0]
            if (line.lstrip("\t") if dash else line) == word:
                heredocs.pop(0)
            out.append(line)
            continue
        escaped = False
        prev = " "
        end = len(line)
        for i, ch in enumerate(line):
            if escaped:
                escaped = False
            elif ch == "\\" and quote != "'":
                escaped = True
            elif quote:
                if ch == quote:
                    quote = None
            elif ch in "'\"":
                quote = ch
            elif ch == "#" and prev in " \t;|&(":
                end = i
                break
            elif ch == "<" and prev != "<" and line[i + 2 : i + 3] != "<":
                m = HEREDOC_RE.match(line, i)
                if m:
                    heredocs.append((m.group(3), bool(m.group(1))))
            prev = ch
        out.append(line[:end])
    return "\n".join(out)


def uses_helper(code):
    lines = code.splitlines()
    sourced = [i for i, ln in enumerate(lines) if SOURCE_RE.search(ln)]
    called = [i for i, ln in enumerate(lines) if CALL_RE.search(ln) and not SOURCE_RE.search(ln)]
    return bool(sourced) and bool(called)


# Registered command scripts, per plugin.
hook_files = sorted(
    set(glob.glob("plugins/*-plugin/hooks.json"))
    | set(glob.glob("plugins/*-plugin/hooks/hooks.json"))
    | set(glob.glob("plugins/*-plugin/.claude-plugin/plugin.json"))
)
scanned = 0
registered = set()
for path in hook_files:
    try:
        with open(path, encoding="utf-8") as fh:
            data = json.load(fh)
    except (OSError, ValueError) as exc:
        add("parse_error", f"{path}: {exc}")
        continue
    hooks = data.get("hooks") if isinstance(data, dict) else None
    if not isinstance(hooks, dict):
        continue
    scanned += 1
    plugin = path.split("/")[1]
    for blocks in hooks.values():
        for block in blocks if isinstance(blocks, list) else []:
            if not isinstance(block, dict):
                continue
            for h in block.get("hooks") or []:
                if not isinstance(h, dict):
                    continue
                text = " ".join([str(h.get("command", ""))] + [str(a) for a in h.get("args") or []])
                for m in ROOT_RE.finditer(text):
                    rel = os.path.normpath(f"plugins/{plugin}/{m.group(1)}")
                    if os.path.isfile(rel):
                        registered.add(rel)

if scanned == 0:
    add("nothing_scanned", "found no plugins/*-plugin hook JSON with a hooks object under the project dir")

canonical = read(CANONICAL)
if canonical is None:
    add("canonical_missing", f"{CANONICAL} not found; per-plugin copies have nothing to match")

# Per-plugin copies must be byte-identical to the canonical helper.
copies = sorted(p for p in glob.glob("plugins/*/hooks/lib/hook-block.sh") if p != CANONICAL)
if canonical is not None:
    for copy in copies:
        if read(copy) != canonical:
            add("helper_copy_drift", f"{copy} differs from {CANONICAL}; copy the canonical file over it")

# Blocking emitters.
emitters, marked, unmarked = [], [], set()
for rel in sorted(registered):
    text = read(rel)
    code = code_only(text) if text is not None else ""
    if not BLOCK_RE.search(code):
        continue
    emitters.append(rel)
    if uses_helper(code):
        marked.append(rel)
        plugin = rel.split("/")[1]
        if not os.path.isfile(f"plugins/{plugin}/hooks/lib/hook-block.sh"):
            add("helper_missing", f"{rel} uses hook-block.sh but plugins/{plugin}/hooks/lib/hook-block.sh does not exist")
    else:
        unmarked.add(rel)

baseline = []
text = read(BASELINE)
for line in (text or "").splitlines():
    entry = line.split("#", 1)[0].strip()
    if entry and entry not in baseline:
        baseline.append(entry)

for rel in sorted(unmarked - set(baseline)):
    add("unmarked_emitter", f"{rel} can block but does not append the version marker; source hooks/lib/hook-block.sh and route the block message through hook_block_msg")
for entry in baseline:
    if entry not in unmarked:
        add("stale_baseline_entry", f"{BASELINE} lists {entry}, which is not an unmarked blocking hook; delete the line")

print("=== HOOK VERSION MARKER ===")
print(f"HOOK_FILES_SCANNED={scanned}")
print(f"REGISTERED_SCRIPTS={len(registered)}")
print(f"BLOCKING_EMITTERS={len(emitters)}")
print(f"MARKED_EMITTERS={len(marked)}")
print(f"BASELINED_EMITTERS={len(unmarked & set(baseline))}")
print(f"HELPER_COPIES={len(copies)}")
if issues:
    print("STATUS=ERROR")
    kind, msg = issues[0]
    reason = f"{kind}: {msg}"[:180]
    if len(issues) > 1:
        reason += f" (+{len(issues) - 1} more)"
    print(f"REASON={reason}")
    print(f"ISSUE_COUNT={len(issues)}")
    print("ISSUES:")
    for kind, msg in issues:
        print(f"  - SEVERITY=ERROR TYPE={kind} MSG={msg}")
else:
    print("STATUS=OK")
    print("ISSUE_COUNT=0")
print("=== END HOOK VERSION MARKER ===")
sys.exit(1 if issues else 0)
PY
