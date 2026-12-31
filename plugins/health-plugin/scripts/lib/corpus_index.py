"""corpus_index — the embedded configuration corpus as files any language can read.

One directory per scan root, three files:

* `corpus.jsonl`: one row per document, with id, path, scope, kind, name,
  description, frontmatter, and the SHA-256 of the file's bytes.
* `vectors.f32`: little-endian float32, L2-normalised, row-aligned to
  `corpus.jsonl`.
* `meta.json`: what produced the vectors, plus a SHA-256 of each other file.

The files are the interface (#2529): `config-drift.py` writes and reads them
here, and the pi / OpenCode adapters read them in
`adapters/core/corpus-index.ts`. A change to the layout changes both readers and
`SCHEMA_VERSION`.

`meta.json` is written last and carries both hashes, so a reader that catches a
half-finished rebuild sees a mismatch instead of misaligned rows.

An index outlives the corpus it was built from, and a stale one looks exactly
like a clean sweep. `rows_for` therefore checks every document it is asked about
against the file on disk, and returns the problems instead of the vectors when
any differs. Rows for documents that no longer exist are harmless and ignored.

Stdlib only, for the reason `lib/probe.py` gives.
"""

from __future__ import annotations

import datetime as dt
import hashlib
import json
import os
import sys
from array import array
from pathlib import Path

SCHEMA_VERSION = 1
CORPUS_FILE = "corpus.jsonl"
VECTORS_FILE = "vectors.f32"
META_FILE = "meta.json"


class IndexUnusable(Exception):
    """The index is absent, unreadable, inconsistent, or for another model."""


def default_dir(root: Path) -> Path:
    """`$XDG_CACHE_HOME/claude-plugins-corpus-index/<hash of the real root path>`."""
    base = os.environ.get("XDG_CACHE_HOME") or str(Path.home() / ".cache")
    digest = hashlib.sha256(str(root.resolve()).encode()).hexdigest()[:16]
    return Path(base) / "claude-plugins-corpus-index" / digest


def file_sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def _embedded_sha256(doc: dict) -> str:
    """The hash of the bytes `doc` was read from, or "" when the file has changed.

    Embedding a corpus takes minutes, so the file on disk may already be newer
    than the text the vector was made from. "" matches no file, which leaves the
    row stale; the new file's hash would pass an old vector off as fresh.
    """
    try:
        data = Path(doc["path"]).read_bytes()
    except OSError:
        return ""
    # As read_text() decodes it: universal newlines, bad bytes replaced.
    text = data.decode("utf-8", errors="replace")
    if text.replace("\r\n", "\n").replace("\r", "\n") != doc["body"]:
        return ""
    return hashlib.sha256(data).hexdigest()


def _relative(path: str, root: Path) -> str:
    """Root-relative POSIX path; absolute for a document outside the root."""
    try:
        return Path(path).relative_to(root).as_posix()
    except ValueError:
        return path


def _doc_id(doc: dict) -> str:
    path = Path(doc["path"])
    if doc["kind"] == "skill":
        return f"{path.parent.parent.parent.name}:{doc['name']}"
    if doc["kind"] == "agent":
        return f"{path.parent.parent.name}:{doc['name']}"
    if doc["kind"] == "rule":
        return f"{doc['scope']}:{doc['name']}"
    return f"{doc['kind']}:{doc['name']}"


def _le_bytes(values: array) -> bytes:
    if sys.byteorder == "big":
        values = array("f", values)
        values.byteswap()
    return values.tobytes()


def _write_atomic(path: Path, data: bytes) -> None:
    tmp = path.with_name(f"{path.name}.{os.getpid()}.tmp")
    try:
        tmp.write_bytes(data)
        tmp.replace(path)
    finally:
        tmp.unlink(missing_ok=True)


def write(
    out: Path,
    root: Path,
    docs: list,
    vectors,
    *,
    model: str,
    prefix_scheme: str,
    embed_text: str,
) -> dict:
    """Write the index for `docs`; `vectors` holds one normalised row per doc."""
    rows = [
        {
            "id": _doc_id(d),
            "path": _relative(d["path"], root),
            "scope": d["scope"],
            "kind": d["kind"],
            "name": d["name"],
            "description": d["desc"],
            "frontmatter": d["fm"],
            "sha256": _embedded_sha256(d),
        }
        for d in docs
    ]
    flat = array("f")
    dims = 0
    for vec in vectors:
        dims = len(vec)
        flat.extend(float(x) for x in vec)
    if not rows or len(flat) != len(rows) * dims:
        raise ValueError(
            f"{len(rows)} documents but {len(flat)} values of width {dims}"
        )

    corpus = "".join(json.dumps(r, sort_keys=True) + "\n" for r in rows).encode()
    packed = _le_bytes(flat)
    meta = {
        "schema_version": SCHEMA_VERSION,
        "model": model,
        "dimensions": dims,
        "prefix_scheme": prefix_scheme,
        "embed_text": embed_text,
        "documents": len(rows),
        "root": str(root),
        "built_at": dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds"),
        "corpus_sha256": hashlib.sha256(corpus).hexdigest(),
        "vectors_sha256": hashlib.sha256(packed).hexdigest(),
    }
    out.mkdir(parents=True, exist_ok=True)
    _write_atomic(out / CORPUS_FILE, corpus)
    _write_atomic(out / VECTORS_FILE, packed)
    _write_atomic(out / META_FILE, (json.dumps(meta, indent=2) + "\n").encode())
    return meta


def load(index_dir: Path, *, model: str, embed_text: str) -> dict:
    """Read and verify an index: `{"meta", "rows": {path: (sha256, vector)}}`."""
    try:
        meta = json.loads((index_dir / META_FILE).read_text())
        corpus = (index_dir / CORPUS_FILE).read_bytes()
        packed = (index_dir / VECTORS_FILE).read_bytes()
    except (OSError, ValueError) as exc:
        raise IndexUnusable(f"cannot read {index_dir}: {exc}") from exc
    if not isinstance(meta, dict):
        raise IndexUnusable(f"{META_FILE} holds no object")
    for key, want in (
        ("schema_version", SCHEMA_VERSION),
        ("model", model),
        ("embed_text", embed_text),
        ("corpus_sha256", hashlib.sha256(corpus).hexdigest()),
        ("vectors_sha256", hashlib.sha256(packed).hexdigest()),
    ):
        if meta.get(key) != want:
            raise IndexUnusable(f"{key} is {meta.get(key)!r}, expected {want!r}")
    flat = array("f")
    flat.frombytes(packed)
    if sys.byteorder == "big":
        flat.byteswap()
    lines = corpus.decode().splitlines()
    dims = meta.get("dimensions")
    if not isinstance(dims, int):
        raise IndexUnusable(f"dimensions is {dims!r}, expected a number")
    if len(flat) != len(lines) * dims:
        raise IndexUnusable(f"{len(lines)} rows but {len(flat)} values of width {dims}")
    rows = {}
    for i, line in enumerate(lines):
        row = json.loads(line)
        rows[row["path"]] = (row["sha256"], flat[i * dims : (i + 1) * dims])
    return {"meta": meta, "rows": rows}


def rows_for(index: dict, docs: list, root: Path) -> tuple[list, list[str]]:
    """`(vectors, problems)`: one vector per doc, or every reason there is none."""
    vectors, problems = [], []
    for d in docs:
        rel = _relative(d["path"], root)
        row = index["rows"].get(rel)
        if row is None:
            problems.append(f"not in the index: {rel}")
        elif row[0] != file_sha256(Path(d["path"])):
            problems.append(f"changed since the index was built: {rel}")
        else:
            vectors.append(row[1])
    return ([] if problems else vectors), problems
