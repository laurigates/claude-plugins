#!/usr/bin/env python3
"""Find unreachable git objects whose content matches a string.

    lost_blobs.py [--repo PATH] [-E|--regex] [--max N] [--] PATTERN

The recovery step for work that left the index without leaving a commit: a
discarded `git add`, a `git reset --hard` over staged work, a wiped dirty
checkout. Git keeps those objects until a gc prunes them, so the content is
still in `.git/objects` -- reachable only by hash, which nobody remembers. This
searches them by what they CONTAIN, which is the part the user does remember
("the paragraph I wrote", a function name, a config key).

Read-only: `git fsck` and `git cat-file` only; it never writes, stages, stashes
or moves a ref. Restoring is a separate step, by explicit hash.

Only unreachable objects are searched. A blob still reachable from a commit,
the index or a stash entry is not lost -- `git log -S`, `git show` or the stash
stack find those -- and mixing them in would bury the real hit.

Output is one structured block (`.claude/rules/structured-script-output.md`).
Exit 1 only when the search could not run; a scan that finds nothing is OK.

Bounded on purpose: `git fsck` and one `cat-file --batch` pass are cheap, but a
huge repository still streams every candidate blob, so --max stops the scan and
reports TRUNCATED=true rather than running unbounded. Raise it when the default
did not reach the object you expect.
"""

from __future__ import annotations

import argparse
import re
import subprocess
import sys
import tempfile

PREVIEW_LINES = 3
PREVIEW_WIDTH = 160
DEFAULT_MAX = 5000


def git(repo: str, *args: str) -> str:
    """Run a read-only git command and return its stdout."""
    result = subprocess.run(
        ["git", "-C", repo, *args],
        capture_output=True,
        text=True,
        check=False,
    )
    return result.stdout


def is_repo(repo: str) -> bool:
    result = subprocess.run(
        ["git", "-C", repo, "rev-parse", "--git-dir"],
        capture_output=True,
        check=False,
    )
    return result.returncode == 0


def repo_root(repo: str) -> str:
    out = git(repo, "rev-parse", "--show-toplevel").strip()
    return out or repo


def unreachable_blobs(repo: str) -> list[str]:
    """Every unreachable object of type blob, as reported by `git fsck`.

    The line shape is `<reason> blob <sha>` -- "unreachable blob …" here, and
    "dangling blob …" for the same objects without `--unreachable`. The type is
    therefore field 2 and the hash field 3, not the reverse.
    """
    shas = []
    for line in git(repo, "fsck", "--unreachable", "--no-reflogs").splitlines():
        fields = line.split()
        if len(fields) == 3 and fields[1] == "blob":
            shas.append(fields[2])
    return shas


def preview_lines(data: bytes, pattern: re.Pattern[bytes]) -> list[str]:
    """Up to PREVIEW_LINES matching source lines, numbered and width-capped."""
    hits = []
    for number, line in enumerate(data.decode("utf-8", "replace").splitlines(), 1):
        if pattern.search(line.encode("utf-8", "replace")):
            hits.append(f"{number}:{line[:PREVIEW_WIDTH]}")
            if len(hits) >= PREVIEW_LINES:
                break
    return hits


def scan(
    root: str, shas: list[str], pattern: re.Pattern[bytes], max_blobs: int
) -> tuple[int, list[tuple[str, int, int, list[str]]], bool]:
    """Stream every candidate blob through one `cat-file --batch` process."""
    matches: list[tuple[str, int, int, list[str]]] = []
    truncated = False
    scanned = 0
    if not shas:
        return scanned, matches, truncated

    # The sha list goes in through a file, not a pipe: a pipe this side writes
    # in full while the child streams megabytes back deadlocks on the two
    # bounded buffers once the candidate set is large.
    with tempfile.TemporaryFile() as shas_in:
        shas_in.write("\n".join(shas).encode() + b"\n")
        shas_in.seek(0)
        proc = subprocess.Popen(
            ["git", "-C", root, "cat-file", "--batch"],
            stdin=shas_in,
            stdout=subprocess.PIPE,
        )
        assert proc.stdout is not None
        scanned, matches, truncated = _drain(proc, len(shas), pattern, max_blobs)
        if truncated:
            proc.kill()  # do not wait on a writer blocked by an unread buffer
        proc.stdout.close()
        proc.wait()
    return scanned, matches, truncated


def _drain(
    proc: subprocess.Popen,
    count: int,
    pattern: re.Pattern[bytes],
    max_blobs: int,
) -> tuple[int, list[tuple[str, int, int, list[str]]], bool]:
    """Read `count` batch records from the child, collecting matches."""
    matches: list[tuple[str, int, int, list[str]]] = []
    truncated = False
    scanned = 0
    assert proc.stdout is not None
    for _ in range(count):
        header = proc.stdout.readline()
        if not header:
            break
        fields = header.split()
        if len(fields) < 3 or not fields[2].isdigit():  # "<sha> missing" and friends
            continue
        sha, otype, size = fields[0].decode(), fields[1], int(fields[2])
        data = proc.stdout.read(size)
        proc.stdout.read(1)  # the newline cat-file writes after the content
        if otype != b"blob":
            continue
        if scanned >= max_blobs:
            truncated = True
            break
        scanned += 1
        if pattern.search(data):
            matches.append(
                (sha, len(data), data.count(b"\n"), preview_lines(data, pattern))
            )
    return scanned, matches, truncated


def emit_error(repo: str, pattern: str, kind: str, message: str) -> None:
    print("=== LOST BLOB SEARCH ===")
    print(f"REPO={repo}")
    print(f"PATTERN={pattern}")
    print("STATUS=ERROR")
    print("ISSUE_COUNT=1")
    print(f"REASON={kind}: {message}")
    print("ISSUES:")
    print(f"  - SEVERITY=ERROR TYPE={kind} MSG={message}")
    print("=== END LOST BLOB SEARCH ===")


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(
        prog="lost_blobs.py",
        description="Find unreachable git objects whose content matches PATTERN.",
    )
    parser.add_argument("pattern", nargs="?", help="content to look for")
    parser.add_argument(
        "--repo", default=".", help="repository to search (default: cwd)"
    )
    parser.add_argument(
        "-E",
        "--regex",
        action="store_true",
        help="treat PATTERN as an extended regex (default: fixed string)",
    )
    parser.add_argument(
        "--max",
        type=int,
        default=DEFAULT_MAX,
        help=f"stop after N blobs (default: {DEFAULT_MAX})",
    )
    args = parser.parse_args(argv)
    if not args.pattern:
        parser.error("PATTERN is required")
    if args.max < 1:
        parser.error("--max expects a positive integer")

    if not is_repo(args.repo):
        emit_error(
            args.repo,
            args.pattern,
            "not_a_git_repo",
            f"{args.repo} is not inside a git working tree",
        )
        return 1

    root = repo_root(args.repo)
    raw = args.pattern.encode()
    try:
        pattern = re.compile(raw if args.regex else re.escape(raw))
    except re.error as exc:
        # A typo in --regex is a usage error, not a crash: emit the same one
        # block the non-repo path does so a caller still parses it.
        emit_error(root, args.pattern, "invalid_pattern", f"not a valid regex: {exc}")
        return 1
    shas = unreachable_blobs(root)
    scanned, matches, truncated = scan(root, shas, pattern, args.max)

    print("=== LOST BLOB SEARCH ===")
    print(f"REPO={root}")
    print(f"PATTERN={args.pattern}")
    print(f"MODE={'regex' if args.regex else 'literal'}")
    print(f"BLOBS_UNREACHABLE={len(shas)}")
    print(f"BLOBS_SCANNED={scanned}")
    print(f"MAX={args.max}")
    print(f"TRUNCATED={'true' if truncated else 'false'}")
    print(f"MATCH_COUNT={len(matches)}")
    for sha, size, lines, previews in matches:
        print(f"MATCH blob={sha} size={size} lines={lines}")
        for line in previews:
            print(f"  {line}")
    print("STATUS=OK")
    print("ISSUE_COUNT=0")
    print("=== END LOST BLOB SEARCH ===")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
