#!/usr/bin/env python3
"""Pick the skill-script tests a set of changed files can affect.

`run-skill-script-tests.sh` runs every discovered test. On a pull request most
of them cannot be affected by the diff, so this prints the subset that can, for
the runner's `--only` flags. It over-selects on purpose: a test is picked when

  owner      it lives in a plugin directory the diff touches;
  reference  the diff touches a path the test names, or a path named by a
             script the test reaches (sourced or invoked, three hops deep),
             after comments are stripped; a `$DIR/test_*.py` glob and a
             Python pathlib join (`REPO_ROOT / "x" / "y"`) count as names;
  corpus     it, or a root scripts/ guard it names directly, scans the repo (globs
             over `plugins/*-plugin`, `find .`, `git ls-files`, the runner's own
             `--list`) and the diff touches any plugin;
  self       it is itself in the diff.

The scan is textual, so it can miss a dependency built from variables. A full
run on push to main and on a nightly schedule is the safety net, and these
changes force a full run here too: the runner, this selector, the workflow,
the required-test manifest, or more than MAX_CHANGED files.

Output (structured-script-output contract):
  === SELECT SKILL TESTS ===
  MODE=all|scoped|none
  REASON=<why>
  CHANGED=<n> DISCOVERED=<n> SELECTED=<n>
  TEST=<repo-relative path>      one per selected test (MODE=scoped only)
  STATUS=OK
  === END SELECT SKILL TESTS ===

Usage: select-skill-tests.py --changed <file with one path per line> [--root <dir>]
       select-skill-tests.py --changed - [--root <dir>]   (paths on stdin)
       add --why to print `WHY=<test> <rule> <path>` for each selection.
"""

from __future__ import annotations

import argparse
import fnmatch
import os
import re
import subprocess
import sys

MAX_CHANGED = 300
FORCE_ALL = {
    "scripts/run-skill-script-tests.sh",
    "scripts/select-skill-tests.py",
    "scripts/required-to-run-tests.txt",
    ".github/workflows/test-skill-scripts.yml",
}
CODE_EXT = (".sh", ".bash", ".zsh", ".py")
CORPUS_RE = re.compile(
    r"\*-plugin|\*/skills|\*/hooks|for [A-Za-z_]+ in \*/|glob\(['\"](?:plugins/)?\*"
    r"|find \. "
    r"|run-skill-script-tests\.sh[^\n]*--list|git ls-files"
)
# `$(dirname "$0")/x`, `$SCRIPT_DIR/x`, `${scripts_dir}/x`, `$HERE/x`: a path
# relative to a directory variable. Where that variable points is not parsed
# (`SCRIPT_DIR=$(cd "$(dirname "$0")/.." && pwd)` points one level up), so the
# tail is resolved against the file's directory and then each ancestor.
REL_RE = re.compile(
    r"(?:\$\(dirname[^)]*\)|\$\{?(?:[A-Za-z_]*(?:DIR|dir)[A-Za-z_]*|HERE|here)\}?)"
    r"\"?((?:/\.\.)*)/([A-Za-z0-9_.@/*-]+)"
)
# Python pathlib paths: `Path(__file__)` or a variable bound to a path, then
# `.parent` / `.parents[N]` / `.resolve()`, then `/ "literal"` joins.
PY_PATH = (
    r"(Path\(__file__\)|[A-Za-z_]\w*)"
    r"((?:\.resolve\(\)|\.parents\[\d+\]|\.parent)*)"
    r"((?:\s*/\s*[\"'][^\"'\n]+[\"'])*)"
)
PY_ASSIGN_RE = re.compile(r"^\s*([A-Za-z_]\w*)\s*=\s*" + PY_PATH + r"\s*$", re.M)
PY_JOIN_RE = re.compile(PY_PATH)


def walk(root: str) -> set[str]:
    out: set[str] = set()
    for dirpath, dirnames, filenames in os.walk(root):
        rel_dir = os.path.relpath(dirpath, root)
        dirnames[:] = [
            d
            for d in dirnames
            if d not in (".git", "node_modules")
            and not (d == "worktrees" and rel_dir.endswith(".claude"))
        ]
        for f in filenames:
            out.add(os.path.normpath(os.path.join(rel_dir, f)))
    return out


def strip_comments(text: str) -> str:
    return "\n".join(
        line for line in text.splitlines() if not line.lstrip().startswith("#")
    )


class Index:
    def __init__(self, root: str, changed: list[str] | tuple[str, ...] = ()):
        self.root = root
        # Changed paths count as existing: a PR that deletes or renames a file
        # must still select the tests that name its old path.
        self.files = walk(root) | set(changed)
        self.dirs = {os.path.dirname(f) for f in self.files}
        for d in list(self.dirs):
            while d:
                d = os.path.dirname(d)
                self.dirs.add(d)
        tops = sorted({f.split("/")[0] for f in self.files}, key=len, reverse=True)
        names = "|".join(re.escape(t) for t in tops if t)
        self.path_re = re.compile(
            r"(?<![\w.-])((?:" + names + r")(?:/[A-Za-z0-9_.@/-]*)?)"
        )
        self._refs: dict[str, set[str]] = {}
        self._text: dict[str, str] = {}

    def is_prefix(self, p: str) -> bool:
        """A bare top-level directory, or a bare plugin directory."""
        return p in self.dirs and (
            "/" not in p or (p.startswith("plugins/") and p.count("/") == 1)
        )

    def exists(self, p: str) -> bool:
        return p in self.files or p in self.dirs

    def glob(self, p: str) -> set[str]:
        """Files matching a pattern whose `*` sits in the last component."""
        if "*" not in p:
            return {p} if self.exists(p) else set()
        d, pat = os.path.split(p)
        if "*" in d:
            return set()
        return {
            f
            for f in self.files
            if os.path.dirname(f) == d and fnmatch.fnmatch(os.path.basename(f), pat)
        }

    def py_paths(self, f: str, body: str) -> set[str]:
        """Repo paths a Python file builds with pathlib joins."""
        env: dict[str, str] = {}

        def resolve(base: str, attrs: str, joins: str) -> str | None:
            if base == "Path(__file__)":
                p = f
            elif base in env:
                p = env[base]
            else:
                return None
            for m in re.finditer(r"\.parents\[(\d+)\]|\.parent", attrs):
                for _ in range(int(m.group(1)) + 1 if m.group(1) else 1):
                    if not p:
                        return None  # above the repo root
                    p = os.path.dirname(p)
            for lit in re.findall(r"[\"']([^\"'\n]+)[\"']", joins):
                p = os.path.join(p, lit)
            p = os.path.normpath(p) if p else ""
            return None if p.startswith("..") else ("" if p == "." else p)

        for name, base, attrs, joins in PY_ASSIGN_RE.findall(body):
            p = resolve(base, attrs, joins)
            if p is not None:
                env[name] = p
        out: set[str] = set()
        for base, attrs, joins in PY_JOIN_RE.findall(body):
            if not joins:
                continue
            p = resolve(base, attrs, joins)
            # A bare top-level directory is a prefix, as in refs().
            if p and not self.is_prefix(p) and self.exists(p):
                out.add(p)
        return out

    def text(self, f: str) -> str:
        if f not in self._text:
            try:
                with open(os.path.join(self.root, f), errors="ignore") as fh:
                    self._text[f] = strip_comments(fh.read())
            except OSError:
                self._text[f] = ""
        return self._text[f]

    def refs(self, f: str) -> set[str]:
        if f in self._refs:
            return self._refs[f]
        out: set[str] = set()
        body = self.text(f)
        for m in self.path_re.findall(body):
            p = os.path.normpath(m.rstrip("/."))
            # A bare top-level or plugin directory (`docs`, `scripts`,
            # `plugins/git-plugin`) is a prefix for
            # building paths, not a dependency; taken literally it would tie
            # every test that names it to every file under it.
            if self.is_prefix(p):
                continue
            if p and p != "." and self.exists(p):
                out.add(p)
        base = os.path.dirname(f)
        for ups, tail in REL_RE.findall(body):
            start = os.path.normpath(os.path.join(base, *([".."] * ups.count(".."))))
            d = "" if start == "." else start
            while True:
                p = os.path.normpath(os.path.join(d, tail))
                if p in (".", "..") or self.is_prefix(p):
                    break  # a bare top-level directory: a prefix, as above
                hits = self.glob(p)
                if hits:
                    out |= hits
                    break
                if not d:
                    break
                d = os.path.dirname(d)
        if f.endswith(".py"):
            out |= self.py_paths(f, body)
        self._refs[f] = out
        return out

    def closure(self, f: str, depth: int = 3) -> set[str]:
        seen: set[str] = set()
        frontier = [f]
        for _ in range(depth):
            nxt = []
            for x in frontier:
                for r in self.refs(x):
                    if r not in seen:
                        seen.add(r)
                        if r in self.files and r.endswith(CODE_EXT):
                            nxt.append(r)
            frontier = nxt
        return seen


def plugin_of(path: str) -> str | None:
    parts = path.split("/")
    if len(parts) < 3 or parts[0] != "plugins" or not parts[1].endswith("-plugin"):
        return None
    return parts[1]


def covers(ref: str, path: str) -> bool:
    return path == ref or path.startswith(ref + "/")


def discover(root: str) -> list[str]:
    runner = os.path.join(root, "scripts", "run-skill-script-tests.sh")
    res = subprocess.run(
        ["bash", runner, "--root", root, "--list"],
        capture_output=True,
        text=True,
        check=True,
    )
    return [p.removeprefix("./") for p in res.stdout.split()]


def select(
    root: str, changed: list[str], why: bool = False
) -> tuple[str, str, list[str], list[str]]:
    tests = discover(root)
    if not changed:
        return "none", "no changed files", [], []
    forced = sorted(FORCE_ALL.intersection(changed))
    if forced:
        return "all", "changed " + forced[0], tests, []
    if len(changed) > MAX_CHANGED:
        return "all", f"more than {MAX_CHANGED} changed files", tests, []
    idx = Index(root, changed)
    touched_plugins = {p for p in map(plugin_of, changed) if p}
    picked: list[str] = []
    reasons: list[str] = []
    for t in tests:
        hit = None
        if t in changed:
            hit = ("self", t)
        elif plugin_of(t) and plugin_of(t) in touched_plugins:
            hit = ("owner", plugin_of(t))
        else:
            refs = idx.closure(t)
            for c in changed:
                if any(covers(r, c) for r in refs):
                    hit = ("reference", c)
                    break
            if not hit and touched_plugins:
                # The test and the repo-level guards (root scripts/) it names
                # directly. Plugin scripts glob their own inputs, not the repo.
                scanned = [t] + [
                    r
                    for r in idx.refs(t)
                    if r.startswith("scripts/")
                    and r in idx.files
                    and r.endswith(CODE_EXT)
                ]
                if any(CORPUS_RE.search(idx.text(x)) for x in scanned):
                    hit = ("corpus", min(touched_plugins))
        if hit:
            picked.append(t)
            if why:
                reasons.append(f"WHY={t} {hit[0]} {hit[1]}")
    if not picked:
        return "none", "no test can be affected by the changed files", [], []
    return "scoped", "dependency scan", picked, reasons


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument(
        "--changed",
        required=True,
        help="file with one changed path per line, or - for stdin",
    )
    ap.add_argument("--root", default=".")
    ap.add_argument("--why", action="store_true")
    a = ap.parse_args()
    if a.changed == "-":
        lines = sys.stdin.read().splitlines()
    else:
        with open(a.changed) as fh:
            lines = fh.read().splitlines()
    changed = sorted(
        {line.strip().removeprefix("./") for line in lines if line.strip()}
    )
    root = os.path.abspath(a.root)
    mode, reason, picked, reasons = select(root, changed, a.why)
    print("=== SELECT SKILL TESTS ===")
    print(f"MODE={mode}")
    print(f"REASON={reason}")
    print(f"CHANGED={len(changed)}")
    print(f"DISCOVERED={len(discover(root))}")
    print(f"SELECTED={len(picked)}")
    if mode == "scoped":
        for t in picked:
            print(f"TEST={t}")
        for r in reasons:
            print(r)
    print("STATUS=OK")
    print("=== END SELECT SKILL TESTS ===")
    return 0


if __name__ == "__main__":
    sys.exit(main())
