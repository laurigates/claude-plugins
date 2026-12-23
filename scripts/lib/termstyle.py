"""Colour gating, markers and palette for output a person reads in a terminal.

Two separate decisions, both per stream:

  human_view()  which layout to print. A terminal gets the styled view, a pipe
                gets plain KEY=VALUE. REPORT_VIEW=human|plain overrides it.
                FORCE_COLOR does not: tmux sets it in every pane, and an agent
                reading a pipe there must still get the plain form.
  use_color()   whether the styled view carries ANSI codes. NO_COLOR wins,
                then FORCE_COLOR / CLICOLOR_FORCE, then "is it a terminal".

scripts/lib/ui.sh is the shell twin; keep the markers and rules the same.
"""

import os

_CODES = {
    "bold": "1",
    "dim": "2",
    "red": "31",
    "green": "32",
    "yellow": "33",
    "cyan": "36",
}

# level -> (marker, colour)
MARKS = {
    "ok": ("✓", "green"),
    "fixed": ("↻", "cyan"),
    "warn": ("!", "yellow"),
    "error": ("✗", "red"),
    "skip": ("–", "dim"),
    "info": ("·", "dim"),
}


def _env_on(name):
    return os.environ.get(name, "") not in ("", "0")


def use_color(stream):
    if os.environ.get("NO_COLOR"):
        return False
    if _env_on("FORCE_COLOR") or _env_on("CLICOLOR_FORCE"):
        return True
    return stream.isatty() and os.environ.get("TERM") != "dumb"


def human_view(stream):
    view = os.environ.get("REPORT_VIEW", "")
    if view in ("human", "plain"):
        return view == "human"
    return stream.isatty()


class Style:
    """Wraps text in ANSI codes, or returns it unchanged when colour is off."""

    def __init__(self, enabled):
        self.enabled = enabled

    def paint(self, text, *names):
        if not self.enabled or not names:
            return text
        codes = ";".join(_CODES[name] for name in names)
        return f"\033[{codes}m{text}\033[0m"

    def mark(self, level):
        symbol, colour = MARKS[level]
        return self.paint(symbol, colour)
