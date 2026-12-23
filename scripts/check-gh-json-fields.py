#!/usr/bin/env python3
"""Fail on a `gh <command> --json a,b` example that names a field gh rejects.

gh exits 1 on an unknown field and prints nothing on stdout, so a documented
command with one wrong name never works, and a script that also discards stderr
reports "no data" instead of failing. The accepted fields per command are in
scripts/gh-json-fields.tsv.

Scope: tracked Markdown, shell, Python, JS/TS and YAML files under plugins/,
.claude/ and .github/. CHANGELOG.md is skipped, and so are Markdown blockquote
lines, so a callout may cite the wrong form. A command missing from the table is
not checked. A field list built from a variable is checked up to the variable.

Regression: seven git-plugin documents and pr-context.sh asked `gh pr checks`
for `conclusion` and `detailsUrl`; its fields are `state`, `bucket` and `link`
(2026-12-23).

Usage: check-gh-json-fields.py [--project-dir DIR] [--fields FILE]
Exit: 0 OK, 1 ERROR (an unknown field, or nothing to scan).
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path

ROOTS = ("plugins", ".claude", ".github")
SUFFIXES = {".md", ".sh", ".py", ".js", ".ts", ".yml", ".yaml"}
# Stops at a shell separator, so `gh pr view 1 && gh run list --json x` is
# attributed to the second command.
COMMAND = re.compile(
    r"\bgh (?P<command>[a-z]+ [a-z]+)\b(?P<args>(?:(?!\bgh [a-z]+ [a-z]+\b)[^|;)&`])*?)"
    r"--json[ =][\"']?(?P<fields>[A-Za-z][A-Za-z,]*)"
)


def load_fields(path: Path) -> dict[str, set[str]]:
    table: dict[str, set[str]] = {}
    for line in path.read_text(encoding="utf-8").splitlines():
        if line and not line.startswith("#"):
            command, _, fields = line.partition("\t")
            table[command] = set(fields.split(","))
    return table


def list_files(root: Path) -> list[Path]:
    """Tracked files, or every file when root is not a git work tree (fixtures)."""
    if (root / ".git").exists():
        out = subprocess.run(
            ["git", "-C", str(root), "ls-files", "-z", "--", *ROOTS],
            capture_output=True,
            text=True,
            check=True,
        ).stdout
        paths = [root / name for name in out.split("\0") if name]
    else:
        paths = [p for top in ROOTS for p in (root / top).rglob("*")]
    return sorted(
        p
        for p in paths
        if p.suffix in SUFFIXES and p.name != "CHANGELOG.md" and p.is_file()
    )


def logical_lines(text: str):
    """Yield (first line number, line) with backslash continuations joined."""
    start, buffer = 0, ""
    for number, line in enumerate(text.splitlines(), 1):
        if not buffer:
            start = number
        if line.endswith("\\"):
            buffer += line[:-1] + " "
            continue
        yield start, buffer + line
        buffer = ""
    if buffer:
        yield start, buffer


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--project-dir", type=Path, default=Path(__file__).resolve().parent.parent
    )
    parser.add_argument("--fields", type=Path)
    args = parser.parse_args()
    root = args.project_dir.resolve()
    table = load_fields(
        args.fields or Path(__file__).resolve().parent / "gh-json-fields.tsv"
    )

    files = list_files(root)
    commands = 0
    issues: list[str] = []
    for path in files:
        text = path.read_text(encoding="utf-8", errors="replace")
        if "--json" not in text:
            continue
        for number, line in logical_lines(text):
            if path.suffix == ".md" and line.lstrip().startswith(">"):
                continue
            for match in COMMAND.finditer(line):
                known = table.get(match["command"])
                if known is None:
                    continue
                commands += 1
                unknown = sorted(set(filter(None, match["fields"].split(","))) - known)
                if unknown:
                    issues.append(
                        f"SEVERITY=ERROR TYPE=unknown_gh_json_field FILE={path.relative_to(root)}"
                        f" LINE={number} MSG=gh {match['command']} --json has no"
                        f" {', '.join(unknown)}; accepted: {','.join(sorted(known))}"
                    )
    if not files:
        issues.append(
            f"SEVERITY=ERROR TYPE=nothing_scanned MSG=no files to scan under {root}"
        )

    print("=== GH JSON FIELDS ===")
    print(f"FILES_SCANNED={len(files)}")
    print(f"COMMANDS_CHECKED={commands}")
    print(f"STATUS={'ERROR' if issues else 'OK'}")
    if issues:
        more = f" (+{len(issues) - 1} more)" if len(issues) > 1 else ""
        head, message = issues[0].split(" MSG=", 1)
        kind = head.split("TYPE=", 1)[1].split()[0]
        print(f"REASON={kind}: {message[:130]}{more}")
    print(f"ISSUE_COUNT={len(issues)}")
    if issues:
        print("ISSUES:")
        for issue in issues:
            print(f"  - {issue}")
    print("=== END GH JSON FIELDS ===")
    return 1 if issues else 0


if __name__ == "__main__":
    sys.exit(main())
