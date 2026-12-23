#!/usr/bin/env python3
"""Run a command and, on a terminal, render its report so it can be read at a glance.

Usage: run-pretty.py NAME -- COMMAND [ARG...]

The repo's scripts print reports for agents and CI: `=== SECTION ===` blocks of
KEY=VALUE (.claude/rules/structured-script-output.md) or GitHub markdown. This
wrapper changes neither. When stdout is not a terminal it execs COMMAND, so a
pipe, a log or an agent gets the script's own bytes and exit code. On a
terminal it streams the same report styled:

  - KEY=VALUE rows as aligned label/value lines
  - ISSUES rows as `✗`/`!` lines led by their message
  - markdown tables of ✅/⚠️/❌ reduced to the rows that are not all ✅
  - a closing verdict: `✓ NAME ok`, `! NAME 3 warnings` or `✗ NAME failed (exit 1)`

The exit code is always COMMAND's. REPORT_VIEW=human|plain forces a view;
colour follows NO_COLOR / FORCE_COLOR (scripts/lib/termstyle.py).
"""

import os
import re
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "lib"))
from termstyle import Style, human_view, use_color

SECTION = re.compile(r"^=== (END )?(.+?) ===$")
KEY_VALUE = re.compile(r"^([A-Z][A-Z0-9_]*)=(.*)$")
ISSUE = re.compile(r"^\s*- SEVERITY=(\S+)\s*(.*)$")
LABEL = re.compile(r"^([A-Z][A-Z0-9_]*):$")
HEADING = re.compile(r"^#{1,6} (.+)$")
TABLE_RULE = re.compile(r"^\|[\s:|-]+\|$")
PLAIN_LEVEL = re.compile(r"^\s*(?:- )?(WARN(?:ING)?|ERROR|FAIL(?:ED)?)\b[:=]?\s*(.*)$")

GOOD_CELLS = {"✅", "✓", "OK", "PASS"}
WARN_CELLS = {"⚠️", "⚠", "🟡", "🟠", "WARN", "STALE"}
BAD_CELLS = {"❌", "✗", "🔴", "ERROR", "FAIL", "MISSING"}
# Columns that hold findings as text; any other value there is a finding.
FINDING_COLUMNS = {"Issues", "Missing Fields"}
NO_FINDING = GOOD_CELLS | {"", "-", "0", "none", "None"}
SEVERITY_LEVEL = {"ERROR": "error", "WARN": "warn", "WARNING": "warn"}
# Keys whose whole value is a verdict on the row's subject: PASS=./test-a.sh
ROW_KEYS = {"PASS": "ok", "SKIP": "skip", "FAIL": "error"}
STATUS_LEVEL = {
    "SKIP": "skip",
    "OK": "ok",
    "PASS": "ok",
    "WARN": "warn",
    "ERROR": "error",
    "FAIL": "error",
}
RANK = {"skip": 0, "ok": 1, "warn": 2, "error": 3}
LABEL_WIDTH = 24


def split_row(line):
    return [cell.strip() for cell in line.strip().strip("|").split("|")]


def row_findings(header, cells):
    """The text of the finding columns that say something."""
    named = zip(header, cells, strict=False)
    return [
        cell
        for name, cell in named
        if name in FINDING_COLUMNS and cell not in NO_FINDING
    ]


def row_level(header, cells):
    if any(cell in BAD_CELLS for cell in cells):
        return "error"
    if any(cell in WARN_CELLS for cell in cells) or row_findings(header, cells):
        return "warn"
    if any(cell in GOOD_CELLS for cell in cells):
        return "ok"
    return None


class Renderer:
    def __init__(self, style, write):
        self.style = style
        self.write = write
        self.table = []
        self.status = None
        self.reason = ""
        self.flagged_lines = 0
        self.flagged_rows = 0
        self.issue_count = 0

    def emit(self, text=""):
        self.write(text + "\n")

    def count(self, level):
        if level in ("warn", "error"):
            self.flagged_lines += 1

    def feed(self, line):
        line = line.rstrip("\r\n")
        if line.startswith("|"):
            self.table.append(line)
            return
        self.flush_table()

        if match := SECTION.match(line):
            if not match[1]:
                self.emit(self.style.paint(match[2], "bold"))
        elif match := KEY_VALUE.match(line):
            self.key_value(match[1], match[2])
        elif match := ISSUE.match(line):
            self.issue(match[1], match[2])
        elif match := LABEL.match(line):
            self.emit(
                "  " + self.style.paint(match[1].replace("_", " ").lower(), "bold")
            )
        elif match := HEADING.match(line):
            self.emit(self.style.paint(match[1], "bold"))
        else:
            self.text(line)

    def key_value(self, key, value):
        if key == "STATUS":
            level = STATUS_LEVEL.get(value)
            if level and (self.status is None or RANK[level] > RANK[self.status]):
                self.status = level
            elif level is None:
                self.emit(
                    f"  {self.style.paint('status'.ljust(LABEL_WIDTH), 'dim')} {value}"
                )
            return
        if key == "REASON":
            self.reason = self.reason or value
            return
        if key == "ISSUE_COUNT":
            self.issue_count += int(value) if value.isdigit() else 0
            return
        if key in ROW_KEYS:
            self.emit(f"  {self.style.mark(ROW_KEYS[key])} {value}")
            return
        label = key.replace("_", " ").lower().ljust(LABEL_WIDTH)
        self.emit(f"  {self.style.paint(label, 'dim')} {value}")

    def issue(self, severity, rest):
        level = SEVERITY_LEVEL.get(severity.upper(), "info")
        self.count(level)
        fields, separator, message = rest.partition("MSG=")
        if not separator:
            fields, message = "", rest
        context = re.sub(r"\bTYPE=", "", fields).strip()
        suffix = f" {self.style.paint(context, 'dim')}" if context else ""
        self.emit(f"  {self.style.mark(level)} {message}{suffix}")

    def text(self, line):
        for symbol, level in (("❌", "error"), ("⚠️", "warn"), ("✅", "ok")):
            bare = line.lstrip().removeprefix("- ")
            if bare.startswith(symbol):
                self.count(level)
                self.emit(f"  {self.style.mark(level)} {bare[len(symbol) :].strip()}")
                return
        if match := PLAIN_LEVEL.match(line):
            level = "warn" if match[1].startswith("WARN") else "error"
            self.count(level)
            self.emit(f"  {self.style.mark(level)} {match[2]}")
            return
        self.emit(line)

    def flush_table(self):
        lines, self.table = self.table, []
        if not lines:
            return
        if len(lines) < 2 or not TABLE_RULE.match(lines[1]):
            for line in lines:
                self.emit(line)
            return
        header = split_row(lines[0])
        rows = [split_row(line) for line in lines[2:]]
        levels = [row_level(header, row) for row in rows]
        if any(levels):
            self.status_table(header, rows, levels)
        else:
            self.plain_table(header, rows)

    def status_table(self, header, rows, levels):
        """Name each row that is not all-good and the columns that made it so."""
        # A leading status column is the marker, not the subject.
        if all(row[0] in GOOD_CELLS | WARN_CELLS | BAD_CELLS for row in rows):
            header, rows = header[1:], [row[1:] for row in rows]
        width = max(len(row[0]) for row in rows)
        for row, level in zip(rows, levels, strict=True):
            if level == "ok":
                continue
            if level is None:
                self.emit("    " + "  ".join(cell for cell in row if cell))
                continue
            self.flagged_rows += 1
            cells = row[1:]
            names = header[1:] + [""] * (len(cells) - len(header[1:]))
            flagged = [
                name
                for name, cell in zip(names, cells, strict=False)
                if cell in BAD_CELLS | WARN_CELLS and name not in ("Overall", "Status")
            ]
            flagged += row_findings(header, row)
            detail = ", ".join(flagged) or ", ".join(
                c for c in cells if c not in GOOD_CELLS
            )
            self.emit(f"  {self.style.mark(level)} {row[0].ljust(width)}  {detail}")
        good = levels.count("ok")
        if good:
            self.emit(f"  {self.style.mark('ok')} {good} of {len(rows)} rows ok")

    def plain_table(self, header, rows):
        columns = max(len(row) for row in [header, *rows])
        padded = [row + [""] * (columns - len(row)) for row in [header, *rows]]
        widths = [max(len(row[i]) for row in padded) for i in range(columns)]
        for index, row in enumerate(padded):
            text = "  ".join(
                cell.ljust(widths[i]) for i, cell in enumerate(row)
            ).rstrip()
            self.emit("  " + (self.style.paint(text, "dim") if index == 0 else text))

    def verdict(self, name, code, seconds):
        self.flush_table()
        took = self.style.paint(f"{seconds:.0f}s", "dim") if seconds >= 1 else ""
        reason = f" — {self.reason}" if self.reason else ""
        # A flagged table row is usually itemised again below the table.
        # A report may also list fewer issues than it counts.
        flagged = max(self.flagged_lines or self.flagged_rows, self.issue_count)
        if code != 0:
            level, text = "error", f"failed (exit {code}){reason}"
        elif self.status == "error":
            level, text = "error", f"reported an error{reason}"
        elif flagged:
            level, text = (
                "warn",
                f"{flagged} warning{'s' if flagged != 1 else ''}{reason}",
            )
        elif self.status == "skip":
            level, text = "skip", f"skipped{reason}"
        elif self.status == "warn":
            level, text = "warn", f"warning{reason}"
        else:
            level, text = "ok", "ok"
        bold_name = self.style.paint(name, "bold")
        self.emit(f"{self.style.mark(level)} {bold_name} {text} {took}".rstrip())


def main(argv):
    if len(argv) < 3 or argv[1] != "--":
        print("usage: run-pretty.py NAME -- COMMAND [ARG...]", file=sys.stderr)
        return 2
    name, command = argv[0], argv[2:]

    try:
        if not human_view(sys.stdout):
            os.execvp(command[0], command)
        started = time.monotonic()
        # Both streams share one pipe so they stay in order; a redirected
        # stderr (`2>err.log`) is left alone.
        merge = sys.stderr.isatty() or os.environ.get("REPORT_VIEW") == "human"
        child = subprocess.Popen(
            command,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT if merge else None,
            text=True,
            encoding="utf-8",
            errors="replace",
        )
    except OSError as exc:
        print(f"run-pretty.py: {command[0]}: {exc.strerror}", file=sys.stderr)
        return 126 if isinstance(exc, PermissionError) else 127

    def write(text):
        sys.stdout.write(text)
        sys.stdout.flush()

    renderer = Renderer(Style(use_color(sys.stdout)), write)
    try:
        for line in child.stdout:
            renderer.feed(line)
        code = child.wait()
    except KeyboardInterrupt:
        child.wait()
        return 130
    code = 128 - code if code < 0 else code
    renderer.verdict(name, code, time.monotonic() - started)
    return code


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
