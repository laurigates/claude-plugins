#!/usr/bin/env bash
#
# check-public-export.sh — sanitization tripwire for internal -> public exports.
#
# Scans a candidate export tree for internal IDENTIFIERS and for Markdown links
# that ESCAPE the tree, before the content lands somewhere public (a public
# repo, a blog post, a talk, a shareable). It flags the leak classes a human
# reviewer reliably misses one of, every time.
#
# This is NOT a secret scanner — run gitleaks for tokens/keys. This catches
# *context* leakage: project IDs, service-account emails, internal hostnames,
# home paths, personal emails/names, and links pointing back into private repos.
#
# Built-in patterns cover only org-neutral shapes (GCP service-account emails,
# 12-digit GCP project numbers, absolute home paths). Your organisation's own
# identifier shapes (project-id prefixes, internal domains, staff email domain)
# go in a --patterns file, so they stay out of this public script.
#
# Usage:
#   check-public-export.sh [options] <export-root>
#
# Options:
#   --patterns FILE  Extra leak classes, one "label::regex" per line (extended
#                    regex, case-sensitive; '#' comment lines and blank lines
#                    ignored). Repeatable. Example line:
#                      Internal hostname (corp.example)::\b[a-z0-9-]+\.corp\.example\b
#   --names FILE     Newline-separated personal names to flag, one literal
#                    entry per line. A line is a comment only when, after
#                    leading whitespace, it is a bare '#' or '#' followed by
#                    whitespace ("# authors from git log"). Any other '#' is
#                    part of the entry, so "#1234" flags a PR/issue number and
#                    "C#" stays "C#". A trailing "<space># ..." (whitespace,
#                    '#', then whitespace or end of line) is a trailing
#                    comment: "Alice Smith  # author" flags "Alice Smith".
#                    Names can't be regex'd reliably, so seed
#                    this per export from the source's git authors / RBAC.
#   --allow REGEX    Dismiss findings matching REGEX (repeatable). Use for
#                    known-benign hits, e.g. a diagram CSS class that shares a
#                    project-id prefix.
#   --repo-root D    Treat D (not the scanned dir) as the link boundary. Use
#                    when the export already lives inside a larger PUBLIC repo,
#                    so links to siblings (../LICENSE, ../other-doc) are not
#                    "escapes". Default: the scanned dir (strict
#                    self-containment — the right mode for a pre-export gate).
#   --no-links       Skip the Markdown link-escape structural check.
#   -q, --quiet      Print only the summary line.
#   -h, --help       This help.
#
# Exit status: 0 = clean, 1 = findings, 2 = usage error.
#
# Dot-directories (.claude/, .github/, .cursor/, ...) are scanned like any
# other path; only .git/ is skipped. Ignore files (.gitignore, .rgignore) are
# not honoured — an ignored file still ships if the tree is copied.
#
# Write patterns so they do NOT match genericized <placeholder> tokens (those
# use angle brackets, which [a-z0-9-] character classes exclude).

set -euo pipefail

# ---------------------------------------------------------------------------
# Built-in leak classes as "label::regex" (extended-regex, case-sensitive).
# Org-specific shapes belong in a --patterns file, not here.
# ---------------------------------------------------------------------------
PATTERNS=(
  "GCP service-account email::\\b[a-z0-9][a-z0-9-]*@[a-z0-9-]+\\.iam\\.gserviceaccount\\.com\\b"
  # Not '\b[0-9]{12}\b': '.' is a word boundary, so that matched the fractional
  # digits of a float (12800.711543199157, #3272). rg's engine has no
  # lookbehind, so the neighbours are consumed instead -- harmless, since rg
  # reports whole lines. A trailing '.' is allowed only when no digit follows
  # (sentence end), so 123456789012.5 (a decimal's integer part) is excluded.
  "GCP project number (12-digit)::(^|[^0-9A-Za-z_.])[0-9]{12}(\$|[^0-9A-Za-z_.]|\\.(\$|[^0-9]))"
  "Absolute home path::/(Users|home)/[a-z][a-z0-9_-]+/"
)

# ---------------------------------------------------------------------------
# Arg parsing
# ---------------------------------------------------------------------------
NAMES_FILE=""
DO_LINKS=1
QUIET=0
ROOT=""
REPO_ROOT=""
ALLOWS=()
PATTERN_FILES=()

# Print the header comment block (line 2 up to the first non-comment line).
usage() { awk 'NR == 1 { next } !/^#/ { exit } { sub(/^# ?/, ""); print }' "$0"; exit "${1:-0}"; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    --patterns) PATTERN_FILES+=("${2:-}"); shift 2 ;;
    --names)  NAMES_FILE="${2:-}"; shift 2 ;;
    --allow)  ALLOWS+=("${2:-}"); shift 2 ;;
    --repo-root) REPO_ROOT="${2:-}"; shift 2 ;;
    --no-links) DO_LINKS=0; shift ;;
    -q|--quiet) QUIET=1; shift ;;
    -h|--help) usage 0 ;;
    -*) echo "unknown option: $1" >&2; usage 2 ;;
    *)
      # One tree per run: keeping only the last path would report the others clean.
      [[ -z "$ROOT" ]] || { echo "error: one export-root per run, got '$ROOT' and '$1'" >&2; exit 2; }
      ROOT="$1"; shift ;;
  esac
done

[[ -n "$ROOT" ]] || { echo "error: export-root required" >&2; usage 2; }
[[ -d "$ROOT" ]] || { echo "error: not a directory: $ROOT" >&2; exit 2; }
command -v rg >/dev/null || { echo "error: ripgrep (rg) is required" >&2; exit 2; }
REPO_ROOT="${REPO_ROOT:-$ROOT}"
[[ -d "$REPO_ROOT" ]] || { echo "error: --repo-root not a directory: $REPO_ROOT" >&2; exit 2; }

for pf in "${PATTERN_FILES[@]:-}"; do
  [[ -n "$pf" ]] || continue
  [[ -f "$pf" ]] || { echo "error: --patterns file not found: $pf" >&2; exit 2; }
  while IFS= read -r line || [[ -n "$line" ]]; do
    [[ "$line" =~ ^[[:space:]]*(#|$) ]] && continue
    [[ "$line" == *"::"* ]] || { echo "error: pattern line lacks 'label::regex': $line" >&2; exit 2; }
    # rg exits 2 on a regex it cannot compile, which scan() would read as "no hits".
    rg_rc=0
    rg -q -e "${line#*::}" /dev/null 2>/dev/null || rg_rc=$?
    [[ "$rg_rc" -le 1 ]] || { echo "error: invalid regex in $pf: $line" >&2; exit 2; }
    PATTERNS+=("$line")
  done < "$pf"
done

FINDINGS=0
say() { [[ "$QUIET" == 1 ]] || printf '%s\n' "$*"; }
# report LABEL CONTENT — takes findings as an arg (NOT stdin) so it runs in the
# parent shell; piping into it would drop the FINDINGS counter in a subshell.
report() {
  local label="$1" out="$2"
  # Drop lines matching any --allow regex (known-benign hits).
  local a
  for a in "${ALLOWS[@]:-}"; do
    [[ -n "$a" ]] || continue
    out="$(printf '%s\n' "$out" | rg -v -e "$a" || true)"
  done
  [[ -n "$out" ]] || return 0
  local n; n=$(printf '%s\n' "$out" | grep -c '' || true)
  FINDINGS=$((FINDINGS + n))
  say ""
  say "✗ ${label}  (${n})"
  [[ "$QUIET" == 1 ]] || printf '%s\n' "$out" | sed 's/^/    /'
}
# scan LABEL REGEX — rg into a variable (command substitution keeps the parent
# shell), then report.
scan() {
  local label="$1" regex="$2" out
  out="$(rg -n --no-heading --no-ignore --hidden -g '!.git' -e "$regex" "$ROOT" 2>/dev/null || true)"
  report "$label" "$out"
}

# ---------------------------------------------------------------------------
# 1. Identifier patterns
# ---------------------------------------------------------------------------
for entry in "${PATTERNS[@]}"; do
  label="${entry%%::*}"; regex="${entry#*::}"
  scan "$label" "$regex"
done

# ---------------------------------------------------------------------------
# 2. Personal names (from --names file; literal substring match)
# ---------------------------------------------------------------------------
if [[ -n "$NAMES_FILE" ]]; then
  [[ -f "$NAMES_FILE" ]] || { echo "error: --names file not found: $NAMES_FILE" >&2; exit 2; }
  while IFS= read -r name || [[ -n "$name" ]]; do
    # Strip a trailing comment first: whitespace, '#', then whitespace or end
    # of line ("Alice Smith  # author" -> "Alice Smith"). '#1234', 'PR #1234'
    # and 'C#' have no whitespace after the '#' and are kept. Without this an
    # inline-commented entry is searched whole and silently matches nothing.
    name="$(printf '%s' "$name" | sed -E 's/[[:space:]]+#([[:space:]].*)?$//')"
    name="$(printf '%s' "$name" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    [[ -n "$name" ]] || continue
    # Comment = bare '#' or '#' + whitespace. Any other '#' belongs to the
    # entry: '#13280' is a PR number to flag, not a comment (#2820).
    [[ "$name" =~ ^#([[:space:]]|$) ]] && continue
    name_out="$(rg -n --no-heading --no-ignore --hidden -g '!.git' -F -- "$name" "$ROOT" 2>/dev/null || true)"
    report "Personal name: ${name}" "$name_out"
  done < "$NAMES_FILE"
fi

# ---------------------------------------------------------------------------
# 3. Structural: Markdown links that ESCAPE the export root
#    (relative links that resolve outside ROOT, or to a missing target).
# ---------------------------------------------------------------------------
if [[ "$DO_LINKS" == 1 ]]; then
  link_out="$(SCAN="$ROOT" BOUNDARY="$REPO_ROOT" python3 - <<'PY'
import os, re
from urllib.parse import unquote
scan = os.path.realpath(os.environ["SCAN"])
boundary = os.path.realpath(os.environ["BOUNDARY"])
hits = []
for dirpath, dirs, files in os.walk(scan):
    dirs[:] = [d for d in dirs if d != ".git"]  # only .git/ is skipped
    for fn in files:
        if not fn.endswith(".md"):
            continue
        p = os.path.join(dirpath, fn)
        try:
            text = open(p, encoding="utf-8", errors="replace").read()
        except Exception:
            continue
        for i, line in enumerate(text.splitlines(), 1):
            for m in re.finditer(r'\]\(([^)]+)\)', line):
                t = m.group(1).strip()
                if not t or t.startswith(("http://", "https://", "#", "mailto:")):
                    continue
                # <path with spaces>, else drop an optional "title"
                target = t[1:].split(">")[0] if t.startswith("<") else t.split()[0]
                path = unquote(target.split("#")[0])
                if not path:
                    continue
                full = os.path.realpath(os.path.join(dirpath, path))
                rel = os.path.relpath(p, scan)
                if not (full == boundary or full.startswith(boundary + os.sep)):
                    hits.append(f"{rel}:{i}: link escapes boundary -> {t}")
                elif not os.path.exists(full):
                    hits.append(f"{rel}:{i}: broken link -> {t}")
print("\n".join(hits))
PY
)"
  report "Markdown links escaping root / broken" "$link_out"
fi

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
say ""
if [[ "$FINDINGS" -eq 0 ]]; then
  echo "✓ clean — no internal identifiers or escaping links found in ${ROOT}"
  exit 0
else
  echo "✗ ${FINDINGS} potential leak(s) found in ${ROOT} — review each before publishing."
  echo "  (false positives: dismiss case-by-case; genericize real hits to <placeholders>.)"
  echo "  Reminder: this is not a secret scan — also run gitleaks for tokens/keys."
  exit 1
fi
