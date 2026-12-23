#!/usr/bin/env python3
"""The files a whole-tree check scans: what git tracks, plus what it would add.

A check that walks the working tree also reads gitignored scratch files. A
`pass_filenames: false` hook then fails every commit in the checkout on debris
under tmp/ that no commit can fix (#4162). Discovery asks git instead, so
.gitignore is the one ignore list.

    python3 scripts/lib/repo_files.py <root>   root-relative paths, NUL-separated

    from repo_files import repo_files          the same list, for python checks

Untracked files that are not ignored are included, so a new file is checked
before `git add`. When <root> is not the top of a work tree (a self-test's temp
directory), the tree is walked. PRUNE applies either way: it names the nested
copies and generated output that are never source.
"""

import os
import subprocess
import sys

PRUNE = {".git", ".venv", "__pycache__", "dist", "node_modules"}


def _pruned(rel):
    parts = rel.split("/")
    return not PRUNE.isdisjoint(parts[:-1]) or any(
        pair == (".claude", "worktrees") for pair in zip(parts, parts[1:])
    )


def _git(root, *args):
    # pre-commit exports GIT_DIR and GIT_INDEX_FILE for the repo being
    # committed, and both override -C (#1745).
    env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
    try:
        run = subprocess.run(
            ["git", "-C", root, *args], env=env, capture_output=True, check=False
        )
    except OSError:
        return None
    return os.fsdecode(run.stdout) if run.returncode == 0 else None


def _walk(root):
    for dirpath, dirnames, filenames in os.walk(root):
        rel_dir = os.path.relpath(dirpath, root)
        rel_dir = "" if rel_dir == "." else rel_dir + "/"
        dirnames[:] = [d for d in dirnames if not _pruned(rel_dir + d + "/x")]
        yield from (rel_dir + name for name in filenames)


def repo_files(root):
    """Sorted root-relative paths of the files under `root`."""
    top = _git(root, "rev-parse", "--show-toplevel")
    listing = None
    if top and os.path.realpath(top.rstrip("\n")) == os.path.realpath(root):
        listing = _git(root, "ls-files", "-z", "-co", "--exclude-standard")
    if listing is None:
        return sorted(_walk(root))
    # A path git tracks may be deleted on disk, and an untracked nested
    # repository is listed as `dir/`: neither is a file to read.
    return sorted(
        {
            rel
            for rel in listing.split("\0")
            if rel and not _pruned(rel) and os.path.isfile(os.path.join(root, rel))
        }
    )


if __name__ == "__main__":
    if len(sys.argv) != 2 or not os.path.isdir(sys.argv[1]):
        sys.exit("usage: repo_files.py <root>")
    sys.stdout.buffer.write(
        b"".join(os.fsencode(rel) + b"\0" for rel in repo_files(sys.argv[1]))
    )
