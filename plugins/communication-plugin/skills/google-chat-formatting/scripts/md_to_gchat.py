#!/usr/bin/env python3
"""Convert Markdown to Google Chat markup (MARKUP_SYNTAX_CHAT).

Usage: md_to_gchat.py [FILE]        reads stdin without FILE; writes to stdout

A chain of sed substitutions cannot do this: it rewrites "# comment" lines inside
code blocks, and once "**bold**" has become "*bold*" it can no longer tell bold
from Markdown's "*italic*".

Syntax source: https://developers.google.com/workspace/chat/format-messages
"""

from __future__ import annotations

import re
import sys

MAX_BYTES = 32_000  # Chat API limit for one message, text and cards together

FENCE = re.compile(r"^\s*(`{3,}|~{3,})")
HEADING = re.compile(r"^ {0,3}#{1,6}\s+(.*?)(?:\s+#+)?\s*$")
RULE = re.compile(r"^ {0,3}([-*_])(?:\s*\1){2,}\s*$")
ITEM = re.compile(r"^(\s*)[-*+]\s+(?:\[([ xX])\]\s+)?(.*)$")
TABLE_RULE = re.compile(r"^\s*\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)*\|?\s*$")

# Private-use characters stand in for finished markup, so that a later
# substitution cannot match it.
BOLD, ITALIC, STRIKE, HOLD = "\ue000", "\ue001", "\ue002", "\ue003"


def convert_inline(text: str, bold: bool = True) -> str:
    """Convert inline markup. bold=False drops bold markers (for headings)."""
    held: list[str] = []

    def hold(value: str) -> str:
        held.append(value)
        return f"{HOLD}{len(held) - 1}{HOLD}"

    # Nerd Font icons use the same private-use range as the stand-ins.
    text = re.sub(f"[{BOLD}{ITALIC}{STRIKE}{HOLD}]", "", text)
    text = re.sub(r"(`+)(?!`).+?(?<!`)\1(?!`)", lambda m: hold(m[0]), text)
    text = re.sub(r"\\([\\*_~#\[\]()`>-])", lambda m: hold(m[1]), text)
    text = re.sub(
        r"!?\[([^\]]*)\]\(<?((?:[^\s()<>]|\([^\s()<>]*\))+)>?(?:\s+\"[^\"]*\")?\)",
        lambda m: (
            hold(f"<{m[2]}|")
            + re.sub(r"[*_~]{1,2}(\S.*?)[*_~]{1,2}", r"\1", m[1])
            + hold(">")
            if m[1]
            else hold(m[2])
        ),
        text,
    )
    text = re.sub(
        r"https?://(?:(?!\*\*|~~)[^\s<>|])*[^\s<>|*_~]", lambda m: hold(m[0]), text
    )

    mark = BOLD if bold else ""
    text = re.sub(
        r"\*\*\*(\S(?:.*?\S)?)\*\*\*", rf"{mark}{ITALIC}\1{ITALIC}{mark}", text
    )
    text = re.sub(r"\*\*(\S(?:.*?\S)?)\*\*", rf"{mark}\1{mark}", text)
    text = re.sub(r"(?<!\w)__(\S(?:.*?\S)?)__(?!\w)", rf"{mark}\1{mark}", text)
    text = re.sub(
        r"(?<![\w*])\*(\S(?:[^*]*?\S)?)\*(?![\w*])", rf"{ITALIC}\1{ITALIC}", text
    )
    text = re.sub(r"~~(\S(?:.*?\S)?)~~", rf"{STRIKE}\1{STRIKE}", text)
    text = text.replace(BOLD, "*").replace(ITALIC, "_").replace(STRIKE, "~")

    # A held link can contain a held code span, so expand until none is left.
    while HOLD in text:
        text = re.sub(f"{HOLD}(\\d+){HOLD}", lambda m: held[int(m[1])], text)
    return text


def convert(markdown: str) -> str:
    out: list[str] = []
    lines = markdown.splitlines()
    indents: list[int] = []  # source indentation of each open list level
    i = 0
    while i < len(lines):
        line = lines[i]

        fence = FENCE.match(line)
        if fence:
            # Emit a bare fence: Chat has no language tag.
            out.append("```")
            i += 1
            close = re.compile(rf"^\s*{fence[1][0]}{{{len(fence[1])},}}\s*$")
            while i < len(lines) and not close.match(lines[i]):
                out.append(lines[i])
                i += 1
            out.append("```")
            i += 1
            continue

        # Chat markup has no tables; monospace keeps the columns readable.
        if "|" in line and i + 1 < len(lines) and TABLE_RULE.match(lines[i + 1]):
            out.append("```")
            while i < len(lines) and "|" in lines[i]:
                out.append(lines[i].strip())
                i += 1
            out.append("```")
            continue

        i += 1
        if not line.strip():
            if out and out[-1]:
                out.append("")
            continue
        if RULE.match(line):
            out.append("──────────")
            continue

        heading = HEADING.match(line)
        if heading:
            indents = []
            title = convert_inline(heading[1], bold=False)
            out.append(f"*{title}*" if title else "")
            continue

        item = ITEM.match(line)
        if item:
            width = len(item[1].expandtabs(4))
            while indents and width < indents[-1]:
                indents.pop()
            if not indents or width > indents[-1]:
                indents.append(width)
            box = {None: "", " ": "☐ "}.get(item[2], "☑ ")
            level = " " * 4 * (len(indents) - 1)
            out.append(f"{level}- {box}{convert_inline(item[3])}")
            continue

        if not line[0].isspace():
            indents = []
        out.append(convert_inline(line.rstrip()))

    return "\n".join(out).strip("\n") + "\n"


def main() -> int:
    if len(sys.argv) > 2 or sys.argv[1:] in (["-h"], ["--help"]):
        print(__doc__)
        return 0 if len(sys.argv) == 2 else 2
    if len(sys.argv) == 2:
        with open(sys.argv[1], encoding="utf-8") as handle:
            source = handle.read()
    else:
        source = sys.stdin.read()
    result = convert(source)
    sys.stdout.write(result)
    size = len(result.encode("utf-8"))
    if size > MAX_BYTES:
        print(
            f"warning: {size} bytes; Chat accepts at most {MAX_BYTES} per message",
            file=sys.stderr,
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
