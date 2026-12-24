#!/usr/bin/env python3
"""Prove that tests can fail: run them against old or mutated source, then restore it.

Usage:
  teeth-check.py --from-ref REF FILE... [options] -- TEST COMMAND...
  teeth-check.py --mutants TABLE.json   [options] -- TEST COMMAND...
  teeth-check.py --replace FILE BEFORE AFTER [--replace ...] [options] -- TEST COMMAND...

  --from-ref REF   put the named files back to their content at REF, all together,
                   and run the current tests against them
  --mutants TABLE  apply each entry of a JSON array on its own:
                     {"label": "boundary", "file": "src/a.py",
                      "before": "n >= 3", "after": "n > 3",
                      "expect": "test_limit"}
                   "expect" (a string or a list) is optional
  --replace        one literal mutant given on the command line
  --expect NAME    with --from-ref or --replace: text that a failing test's name
                   must contain (repeatable; --expect=NAME if it starts with a dash)
  --timeout SECS   limit for each run (default: 600 for the baseline, then five
                   times the baseline's own time, at least 30)
  --allow-dirty    run although a file has changes git does not hold; the snapshot
                   is then their only copy until the file is restored

"before" is literal text and must match exactly once. Files are relative to the
current directory, where the test command also runs.

Order: check every file and pattern, run the unmodified baseline (stop if it is
red), then one run per mutant. Files are restored from a snapshot on every exit
path including SIGINT, SIGTERM and SIGHUP. SIGKILL cannot be caught: copy the
file back from the printed SNAPSHOT_DIR.

Output is KEY=VALUE on stdout. Each mutant prints LABEL, MUTANT, one FAILED_TEST
per failing test name found in the output, TEST_EXIT and LOG. MUTANT is one of:
  killed    a test failed
  survived  the tests passed: they do not pin this behaviour
  masked    tests failed, but not every expected one
  unnamed   tests failed, but the output names none, so the expected one is unconfirmed
  broken    the source no longer parses or builds, so no test judged it
  timeout   the run hit the limit
broken is recognised by a syntax check (.py, .sh, .bash) and by the messages of
common runners; read LOG when the runner is an unusual one.

STATUS is OK when every mutant is killed, WARN for any other verdict, ERROR when
there is no verdict. Exit 0 for OK and WARN, 1 for ERROR, 2 for a usage error,
128+N after signal N. Needs python3 3.9 or later; git for --from-ref and for the
unsaved-changes check.
"""

from __future__ import annotations

import argparse
import atexit
import json
import os
import re
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from typing import NamedTuple

BASELINE_TIMEOUT = 600.0
MAX_NAMES = 20
FIELDS = {"label", "file", "before", "after", "expect"}

# Failing-test names, one capture group each. The last-resort pattern is used
# only when no runner-specific one matched, because Go and Jest print `FAIL` in
# front of a package or a file.
NAME_PATTERNS = [
    re.compile(p, re.M)
    for p in (
        r"^(?:FAILED|ERROR) (\S+?::.+?)(?: - .*)?$",  # pytest
        r"^(?:FAIL|ERROR): (\S+) \(\S+\)",  # unittest
        r"^\s*--- FAIL: (\S+)",  # go test
        r"^test (.+?) \.\.\. FAILED$",  # cargo test
        r"^\s*FAIL \[\s*[\d.]+s\]\s+(.+)$",  # cargo nextest
        r"^\s*FAIL\s+(?:\|?[\w@/.-]+\|?\s+)?(\S+\.\w+ > .+)$",  # vitest, with or without a project
        r"^\s*● (?!Test suite failed to run|Console)(.+)$",  # jest
        r"^\(fail\) (.+?)(?: \[[\d.]+ ?m?s\])?$",  # bun test
        r"^\s*not ok \d+ (?:- )?(.+)$",  # TAP: node --test, bats
        r"^\s*✖ (.+) \([\d.]+ms\)$",  # node --test, spec reporter
        r"^\s*\d+\) (.+ › .+?)(?: ─+)?$",  # playwright
        r"^[^\s:]+:\d+:(\w+):FAIL\b",  # unity (C)
    )
]
FALLBACK_NAME = re.compile(
    r"^\s*(?:\[FAIL\]|FAIL(?:ED)?:?|[✗✘✖]) +(?!\d+\s*$|\()(\S.*)$", re.M
)
# node --test and Jest also report a file that failed to load, or holds a failure.
FILE_NAME = re.compile(r"\S+\.[cm]?[jt]sx?")
# Messages that mean the code did not load, whatever else is in the output.
BUILD_PATTERNS = [
    re.compile(p, re.M)
    for p in (
        r"errors? during collection",  # pytest
        r"unittest\.loader\._FailedTest",
        r"\[(?:build|setup) failed\]",  # go
        r"^error: could not compile",  # cargo
        r"^\s*FAIL\s+\S+ \[ .+ \]$",  # vitest: the file failed to load
        r"Test suite failed to run",  # jest
        r"Unhandled error between tests",  # bun
        r"COMPILATION ERROR|^ninja: build stopped",
    )
]
# A failing test can print these too, so they count only when no name was found.
WEAK_BUILD_PATTERNS = [
    re.compile(p, re.M)
    for p in (
        r"\b(?:Syntax|Indentation|Tab|Import|ModuleNotFound)Error\b",
        r"syntax error",
        r"error TS\d+:|error\[E\d+\]|: error: |undefined reference to",
        r"Cannot find (?:module|package)",
    )
]
ANSI = re.compile(r"\x1b\[[0-9;]*[A-Za-z]")


class Mutant(NamedTuple):
    label: str
    content: dict[Path, bytes]
    expect: list[str]


class Abort(Exception):
    """No verdict can be given; the reason is already in the report."""


class Interrupted(BaseException):
    def __init__(self, signum: int) -> None:
        self.signum = signum


def one_line(text: str) -> str:
    return " ".join(text.split())


def emit(key: str, value: object) -> None:
    print(f"{key}={one_line(str(value))}", flush=True)


class Report:
    def __init__(self) -> None:
        self.issues: list[tuple[str, str, str]] = []

    def add(self, severity: str, kind: str, message: str) -> None:
        self.issues.append((severity, kind, one_line(message)))

    def abort(self, kind: str, message: str) -> Abort:
        self.add("ERROR", kind, message)
        return Abort()

    def close(self) -> str:
        severities = {severity for severity, _, _ in self.issues}
        status = next((s for s in ("ERROR", "WARN") if s in severities), "OK")
        emit("STATUS", status)
        if status != "OK":
            _, kind, message = next(i for i in self.issues if i[0] == status)
            more = len(self.issues) - 1
            tail = f" (+{more} more)" if more else ""
            emit("REASON", f"{kind}: {message}"[:180] + tail)
        emit("ISSUE_COUNT", len(self.issues))
        if self.issues:
            print("ISSUES:")
            for severity, kind, message in self.issues:
                print(f"  - SEVERITY={severity} TYPE={kind} MSG={message}")
        print("=== END TEETH CHECK ===", flush=True)
        return status


def mode_of(path: Path) -> int:
    return stat.S_IMODE(path.stat().st_mode)


def holds(path: Path, data: bytes) -> bool:
    """False as well when the file is gone or unreadable."""
    try:
        return path.read_bytes() == data
    except OSError:
        return False


class Snapshot:
    """The original bytes and mode of every target, in memory and on disk."""

    def __init__(self, targets: list[Path], work: Path, report: Report) -> None:
        self.dir = work / "snapshot"
        self.dir.mkdir()
        self.report = report
        self.original = {path: path.read_bytes() for path in targets}
        self.mode = {path: mode_of(path) for path in targets}
        self.expected = dict(self.original)
        self.inode = {path: path.stat().st_ino for path in targets}
        # Writes of ours that are unfinished, and the content each one replaces.
        self.writing: dict[Path, bytes] = {}
        self.kept = 0  # edits by others saved so far
        for number, path in enumerate(targets, 1):
            shutil.copy2(path, self.dir / f"{number}-{path.name}")

    def _write(self, path: Path, data: bytes) -> None:
        # Build tools and Python's bytecode cache compare whole-second mtimes, so
        # every write moves the mtime on; otherwise a fast run reuses stale output.
        mtime = max(time.time(), path.stat().st_mtime + 1)
        self.writing[path] = self.expected[path]
        self.expected[path] = data
        path.write_bytes(data)
        os.utime(path, (mtime, mtime))
        del self.writing[path]

    def is_shared(self, path: Path) -> bool:
        """True when path was replaced by a link, so a write reaches another file."""
        info = path.lstat()
        return stat.S_ISLNK(info.st_mode) or (
            stat.S_ISREG(info.st_mode)
            and info.st_nlink > 1
            and info.st_ino != self.inode[path]
        )

    def _is_ours(self, path: Path, current: bytes) -> bool:
        """True when nobody else changed the file since our last write to it."""
        if current == self.expected[path]:
            return True
        # A signal can stop our write before it starts or partway through.
        return path in self.writing and (
            current == self.writing[path] or self.expected[path].startswith(current)
        )

    def apply(self, content: dict[Path, bytes]) -> None:
        for path, data in content.items():
            try:
                self._write(path, data)
            except OSError as exc:
                raise self.report.abort("write_failed", f"{path}: {exc}") from exc

    def _keep(self, path: Path, edit: bytes) -> Path:
        """Save someone's edit under a name that no earlier edit has."""
        self.kept += 1
        kept = self.dir.parent / f"changed-{self.kept}-{path.name}"
        kept.write_bytes(edit)
        return kept

    def restore(self) -> bool:
        """Put every file back. Safe to call again after an interrupted call."""
        restored = True
        for path, original in self.original.items():
            mode = self.mode[path]
            try:
                current = None
                if os.path.lexists(path) and self.is_shared(path):
                    path.unlink()
                    self.report.add(
                        "ERROR",
                        "changed_during_run",
                        f"{path} was replaced by a link to another file; the link is removed",
                    )
                if path.exists():
                    # The tests may have made the file unreadable or read-only.
                    if path.is_file() and mode_of(path) != mode:
                        path.chmod(mode | 0o600)
                    current = path.read_bytes()
                if current is not None and not (
                    current == original or self._is_ours(path, current)
                ):
                    kept = self._keep(path, current)
                    self.report.add(
                        "ERROR",
                        "changed_during_run",
                        f"{path} was edited while the tests ran; the edit is kept at {kept}",
                    )
                if current is None:
                    self.expected[path] = b""
                    path.touch(mode=0o600)
                    self.inode[path] = path.stat().st_ino
                if current == original:
                    self.expected[path] = original
                else:
                    self._write(path, original)
                if mode_of(path) != mode:
                    path.chmod(mode)
                same = path.read_bytes() == original and mode_of(path) == mode
                restored = same and restored
            except OSError as exc:
                restored = False
                self.report.add("ERROR", "restore_failed", f"{path}: {exc}")
        return restored


class Run(NamedTuple):
    code: int | None  # None: timed out
    output: str
    log: Path
    seconds: float


def kill_group(proc: subprocess.Popen, signum: int) -> None:
    try:
        os.killpg(proc.pid, signum)
    except OSError:
        pass


def run_tests(command: list[str], log: Path, timeout: float) -> Run:
    """Run the command in its own process group, so its children stop with it."""
    env = dict(os.environ, PYTHONDONTWRITEBYTECODE="1")
    start = time.monotonic()
    code: int | None = None
    with log.open("wb") as sink:
        try:
            proc = subprocess.Popen(
                command,
                stdin=subprocess.DEVNULL,
                stdout=sink,
                stderr=subprocess.STDOUT,
                env=env,
                start_new_session=True,
            )
        except OSError as exc:
            sink.write(f"{exc}\n".encode())
            return Run(127, str(exc), log, 0.0)
        try:
            code = proc.wait(timeout)
        except subprocess.TimeoutExpired:
            kill_group(proc, signal.SIGTERM)
            try:
                proc.wait(3)
            except subprocess.TimeoutExpired:
                pass
        finally:
            kill_group(proc, signal.SIGKILL)
            proc.wait()
    output = ANSI.sub("", log.read_bytes().decode("utf-8", "replace"))
    return Run(code, output, log, time.monotonic() - start)


def failing_tests(output: str) -> list[str]:
    names = [n for p in NAME_PATTERNS for n in p.findall(output)]
    unique = dict.fromkeys(map(one_line, names or FALLBACK_NAME.findall(output)))
    return [name for name in unique if not FILE_NAME.fullmatch(name)]


def parses(path: Path, data: bytes) -> bool:
    """False only for a Python or shell file with a syntax error."""
    if path.suffix == ".py":
        try:
            compile(data, str(path), "exec", dont_inherit=True)
        except (SyntaxError, ValueError):
            return False
    if path.suffix in (".sh", ".bash") and shutil.which("bash"):
        check = subprocess.run(["bash", "-n"], input=data, capture_output=True)
        return check.returncode == 0
    return True


def verdict(mutant: Mutant, run: Run, baseline: Run) -> tuple[str, list[str]]:
    names = failing_tests(run.output)
    if run.code is None:
        return "timeout", names
    if run.code == 0:
        return "survived", []
    patterns = BUILD_PATTERNS + ([] if names else WEAK_BUILD_PATTERNS)
    # A message the green baseline prints as well says nothing about the mutant.
    if run.code in (126, 127) or any(
        p.search(run.output) and not p.search(baseline.output) for p in patterns
    ):
        return "broken", names
    if mutant.expect and not names:
        return "unnamed", names
    if any(not any(want in name for name in names) for want in mutant.expect):
        return "masked", names
    return "killed", names


def git(cwd: Path, *args: str) -> subprocess.CompletedProcess:
    try:
        return subprocess.run(
            ["git", "-C", str(cwd), "--literal-pathspecs", *args], capture_output=True
        )
    except OSError as exc:
        return subprocess.CompletedProcess(args, 127, b"", str(exc).encode())


def saved_in_git(path: Path) -> bool:
    """True when the index holds exactly the file's current content."""
    staged = git(path.parent, "ls-files", "-s", "--", path.name)
    hashed = git(path.parent, "hash-object", "--", path.name)
    entry = staged.stdout.split()
    return (
        staged.returncode == hashed.returncode == 0
        and len(entry) >= 3
        and entry[1:3] == [hashed.stdout.strip(), b"0"]
    )


def count_matches(text: bytes, pattern: bytes) -> int:
    """Occurrences of pattern, overlapping ones included."""
    count, at = 0, text.find(pattern)
    while at != -1:
        count, at = count + 1, text.find(pattern, at + 1)
    return count


def load_table(path: str) -> list[dict]:
    """Read and check the mutant table; raises ValueError on a bad one."""
    try:
        table = json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        raise ValueError(f"cannot read {path}: {exc}") from exc
    if not isinstance(table, list) or not table:
        raise ValueError(f"{path}: expected a non-empty JSON array of mutants")
    for number, row in enumerate(table, 1):
        where = f"{path}: mutant {number}"
        if not isinstance(row, dict):
            raise ValueError(f"{where} is not an object")
        if unknown := set(row) - FIELDS:
            raise ValueError(
                f"{where} has unknown fields: {', '.join(sorted(unknown))}"
            )
        for key in ("label", "file", "before", "after"):
            if not isinstance(row.get(key), str) or (key != "after" and not row[key]):
                raise ValueError(f"{where} needs a string {key!r}")
        if row["before"] == row["after"]:
            raise ValueError(f"{where}: 'before' and 'after' are the same")
        expect = row.get("expect", [])
        row["expect"] = [expect] if isinstance(expect, str) else expect
        if not isinstance(row["expect"], list) or not all(
            isinstance(want, str) and want for want in row["expect"]
        ):
            raise ValueError(f"{where}: 'expect' must be a string or a list of strings")
    return table


def take_replacements(argv: list[str]) -> tuple[list[str], list[list[str]]]:
    """Take the --replace triples out before argparse and the '--' split see them.

    BEFORE and AFTER are literal source text and may start with '-' or be '--',
    which argparse would read as options. Placeholders keep its usage checks.
    """
    rest: list[str] = []
    triples: list[list[str]] = []
    at = 0
    while at < len(argv) and argv[at] != "--":
        rest.append(argv[at])
        at += 1
        if rest[-1] == "--replace" and len(argv) - at >= 3:
            triples.append(argv[at : at + 3])
            rest += ["FILE", "BEFORE", "AFTER"]
            at += 3
    return rest + argv[at:], triples


def parse_args(argv: list[str]) -> tuple[argparse.Namespace, list[str], list[dict]]:
    parser = argparse.ArgumentParser(
        prog="teeth-check.py",
        description=__doc__,
        usage="teeth-check.py (--from-ref REF FILE... | --mutants TABLE.json"
        " | --replace FILE BEFORE AFTER) [options] -- TEST COMMAND...",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        allow_abbrev=False,
    )
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--from-ref", metavar="REF")
    mode.add_argument("--mutants", metavar="TABLE")
    mode.add_argument("--replace", nargs=3, action="append", metavar=("F", "B", "A"))
    parser.add_argument("files", nargs="*", metavar="FILE")
    parser.add_argument("--expect", action="append", default=[], metavar="NAME")
    parser.add_argument("--timeout", type=float, metavar="SECS")
    parser.add_argument("--allow-dirty", action="store_true")
    argv, replacements = take_replacements(argv)
    split = argv.index("--") if "--" in argv else len(argv)
    args = parser.parse_args(argv[:split])
    command = argv[split + 1 :]
    if not command:
        if any(after == "--" for _, _, after in replacements):
            parser.error("--replace took '--' as AFTER; give FILE BEFORE AFTER first")
        parser.error("put the test command after '--'")
    if bool(args.from_ref) != bool(args.files):
        parser.error("name the files to restore with --from-ref, and only then")
    if args.mutants and args.expect:
        parser.error("with --mutants, put 'expect' in the table")
    if args.timeout is not None and args.timeout <= 0:
        parser.error("--timeout must be above 0")
    rows: list[dict] = []
    if args.mutants:
        try:
            rows = load_table(args.mutants)
        except ValueError as exc:
            parser.error(str(exc))
    for file, before, after in replacements:
        if not before or before == after:
            parser.error("--replace needs a non-empty BEFORE that differs from AFTER")
        label = f"{before} -> {after}"
        row = {"label": label, "file": file, "before": before, "after": after}
        rows.append({**row, "expect": args.expect})
    return args, command, rows


def check_targets(files: list[str], allow_dirty: bool, report: Report) -> list[Path]:
    """Resolve the target files, refusing any whose content could be lost."""
    targets = []
    for file in dict.fromkeys(files):
        path = Path(file).resolve()
        if not path.is_file():
            report.add("ERROR", "missing_file", f"{file} is not an existing file")
        elif not allow_dirty and not saved_in_git(path):
            report.add(
                "ERROR",
                "unsaved_changes",
                f"{file} has content git does not hold; git add it, or pass --allow-dirty",
            )
        elif path not in targets:
            targets.append(path)
    if report.issues:
        raise Abort
    return targets


def from_ref(
    ref: str, files: list[str], expect: list[str], report: Report
) -> list[Mutant]:
    content: dict[Path, bytes] = {}
    for file in files:
        path = Path(file).resolve()
        commit = git(
            path.parent,
            "rev-parse",
            "--verify",
            "-q",
            "--end-of-options",
            f"{ref}^{{commit}}",
        )
        if commit.returncode != 0:
            raise report.abort(
                "bad_ref", f"{ref} is not a commit in the repository of {file}"
            )
        spec = f"{commit.stdout.decode().strip()}:./{path.name}"
        old = git(path.parent, "cat-file", "--filters", spec)
        if old.returncode != 0:
            report.add("ERROR", "missing_at_ref", f"{file} does not exist at {ref}")
        elif old.stdout == path.read_bytes():
            report.add("ERROR", "no_change", f"{file} is the same at {ref}")
        content[path] = old.stdout
    if report.issues:
        raise Abort
    return [Mutant(f"{' '.join(files)} at {ref}", content, expect)]


def from_rows(rows: list[dict], report: Report) -> list[Mutant]:
    mutants = []
    for row in rows:
        path = Path(row["file"]).resolve()
        text, before = path.read_bytes(), row["before"].encode()
        if (count := count_matches(text, before)) != 1:
            report.add(
                "ERROR",
                "pattern_not_unique",
                f"{row['label']}: pattern matched {count} times in {row['file']}, need exactly 1",
            )
        content = {path: text.replace(before, row["after"].encode())}
        mutants.append(Mutant(row["label"], content, row["expect"]))
    if report.issues:
        raise Abort
    return mutants


def emit_names(names: list[str]) -> None:
    for name in names[:MAX_NAMES]:
        emit("FAILED_TEST", name)
    if len(names) > MAX_NAMES:
        emit("FAILED_TESTS_OMITTED", len(names) - MAX_NAMES)
    if not names:
        emit("FAILED_TEST", "unknown")


def run_baseline(command: list[str], work: Path, limit: float, report: Report) -> Run:
    baseline = run_tests(command, work / "baseline.log", limit)
    emit("BASELINE", "green" if baseline.code == 0 else "red")
    emit("BASELINE_SECONDS", f"{baseline.seconds:.1f}")
    if baseline.code == 0:
        return baseline
    emit("LOG", baseline.log)
    if baseline.code is None:
        raise report.abort(
            "baseline_timeout", f"the unmodified run took over {limit:g} s"
        )
    if baseline.code in (126, 127):
        raise report.abort(
            "gate_not_runnable", f"exit {baseline.code}: {baseline.output}"
        )
    emit_names(failing_tests(baseline.output))
    raise report.abort(
        "baseline_red", f"the tests fail (exit {baseline.code}) before any change"
    )


MESSAGES = {
    "survived": "the tests pass with this change, so they do not pin it",
    "masked": "tests failed, but not every expected one",
    "unnamed": "tests failed, but no test name was recognised; look in LOG for",
    "broken": "the source no longer parses or builds, so no test judged it",
    "timeout": "the run hit the time limit",
}


def run_mutants(
    mutants: list[Mutant],
    command: list[str],
    work: Path,
    snapshot: Snapshot,
    timeout: float | None,
    report: Report,
) -> None:
    baseline = run_baseline(command, work, timeout or BASELINE_TIMEOUT, report)
    for path, original in snapshot.original.items():
        if (
            not holds(path, original)
            or mode_of(path) != snapshot.mode[path]
            or snapshot.is_shared(path)
        ):
            raise report.abort(
                "gate_edits_target",
                f"the test command itself changes or removes {path}, or its mode",
            )
    limit = timeout or max(30.0, 5 * baseline.seconds)
    totals = dict.fromkeys(("killed", *MESSAGES), 0)
    for number, mutant in enumerate(mutants, 1):
        run = None
        if all(
            parses(p, d) or not parses(p, snapshot.original[p])
            for p, d in mutant.content.items()
        ):
            snapshot.apply(mutant.content)
            run = run_tests(command, work / f"mutant-{number}.log", limit)
            if not snapshot.restore():
                raise Abort
            result, names = verdict(mutant, run, baseline)
        else:
            result, names = "broken", []
        totals[result] += 1
        emit("LABEL", mutant.label)
        emit("MUTANT", result)
        if result in ("killed", "masked", "unnamed"):
            emit_names(names)
        if run:
            emit("TEST_EXIT", "timeout" if run.code is None else run.code)
            emit("LOG", run.log)
        if result in MESSAGES:
            why = MESSAGES[result]
            if result in ("masked", "unnamed"):
                why += f": {', '.join(mutant.expect)}"
            report.add("WARN", f"mutant_{result}", f"{mutant.label}: {why}")
    for result, count in totals.items():
        emit(result.upper(), count)


SIGNALS = (signal.SIGINT, signal.SIGTERM, signal.SIGHUP)


def ignore_signals() -> None:
    for each in SIGNALS:
        signal.signal(each, signal.SIG_IGN)


def on_signal(signum: int, _frame: object) -> None:
    ignore_signals()
    raise Interrupted(signum)


def main(argv: list[str]) -> int:
    args, command, rows = parse_args(argv)
    for each in SIGNALS:
        if signal.getsignal(each) != signal.SIG_IGN:
            signal.signal(each, on_signal)
    report = Report()
    snapshot = None
    signum = 0
    print("=== TEETH CHECK ===")
    try:
        try:
            files = args.files or [row["file"] for row in rows]
            targets = check_targets(files, args.allow_dirty, report)
            if args.from_ref:
                mutants = from_ref(args.from_ref, files, args.expect, report)
            else:
                mutants = from_rows(rows, report)
            work = Path(tempfile.mkdtemp(prefix="teeth-check."))
            snapshot = Snapshot(targets, work, report)
            atexit.register(snapshot.restore)
            emit("SNAPSHOT_DIR", snapshot.dir)
            run_mutants(mutants, command, work, snapshot, args.timeout, report)
        finally:
            ignore_signals()
            restored = snapshot.restore() if snapshot else None
    except Abort:
        pass
    except OSError as exc:
        report.add("ERROR", "file_error", str(exc))
    except Interrupted as stop:
        signum = stop.signum
        report.add("ERROR", "interrupted", f"stopped by {signal.Signals(signum).name}")
    if snapshot:
        emit("RESTORED", str(restored).lower())
        if restored:
            shutil.rmtree(snapshot.dir, ignore_errors=True)
    status = report.close()
    return 128 + signum if signum else int(status == "ERROR")


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
