#!/usr/bin/env python3
"""Count test files and test cases per pyramid tier and name the suite's shape.

Usage: tier_census.py [ROOT] [--json] [--list-e2e]

Classification is by convention, first match wins:
  e2e          path segment e2e/end-to-end/acceptance/journeys, *.e2e.*,
               or a browser test-runner import (@playwright/test, Cypress,
               WebdriverIO)
  contract     path segment contract(s)/pact(s), or a Pact import
  integration  path segment integration/integ/it, *.integration.* / *.int.*,
               @pytest.mark.integration, a Testcontainers import, or a
               browser library import (Python playwright, selenium)
  unit         everything else that is a test file
Rust follows Cargo's own layout: a file under tests/ links the crate from
outside and counts as integration (unless e2e or contract matched first), and
a source file with inline #[test] functions counts as unit.

Output follows the repo's structured-output contract: KEY=VALUE lines between
=== TIER CENSUS === and === END TIER CENSUS ===. --json prints one object.

Shape, by test cases (contract counts with integration):
  pyramid    unit >= integration >= e2e
  cone       e2e > unit                       (ice-cream cone)
  hourglass  integration < unit and integration < e2e
  flat       anything else
STATUS=WARN for cone, hourglass, an e2e share above 20%, or no test file
found (SHAPE=none). STATUS=OK otherwise. Exit 0 in every case: the shape is
a finding, not a failure.
"""

from __future__ import annotations

import json
import os
import re
import sys

PRUNE = {
    ".git",
    "node_modules",
    ".venv",
    "venv",
    "vendor",
    "target",
    "dist",
    "build",
    ".tox",
    ".mypy_cache",
    ".pytest_cache",
    "__pycache__",
    "coverage",
    ".next",
    ".claude",
}

TEST_FILE = re.compile(
    r"(^test_.+\.py$|.+_test\.py$|.+\.(test|spec|cy)\.[cm]?[jt]sx?$|.+_test\.go$"
    r"|.+\.bats$|^test[-_].+\.sh$|.+_spec\.rb$|.+Test\.(java|kt)$)"
)
RUST_TESTS_DIR = re.compile(r"(^|/)tests/(?:[^/]+/)*[^/]+\.rs$")
RUST_SRC_DIR = re.compile(r"(^|/)src/")
RUST_CASE = re.compile(r"#\[(?:\w+::)*(?:test|rstest|test_case)(?:\([^\]]*\))?\]")

E2E_SEG = re.compile(r"(^|/)(e2e|end-to-end|end2end|acceptance|journeys)(/|$)", re.I)
E2E_NAME = re.compile(r"\.e2e\.|[-_]e2e[-_.]", re.I)
# A browser *test runner* import marks E2E. A browser *library* import
# (Python `from playwright`, selenium) is an adapter's narrow integration test.
E2E_IMPORT = re.compile(
    r"@playwright/test|from ['\"]cypress|cy\.visit\(|webdriverio", re.I
)
CONTRACT_SEG = re.compile(r"(^|/)(contracts?|pacts?)(/|$)", re.I)
CONTRACT_IMPORT = re.compile(
    r"@pact-foundation|from pact\b|import pact\b|pact_python|au\.com\.dius\.pact", re.I
)
INTEG_SEG = re.compile(r"(^|/)(integration|integ|it)(/|$)", re.I)
INTEG_NAME = re.compile(r"\.(integration|int)\.|[-_]integration[-_.]", re.I)
INTEG_MARK = re.compile(
    r"pytest\.mark\.integration|testcontainers|@Testcontainers"
    r"|^\s*from playwright|^\s*import selenium|^\s*from selenium",
    re.I | re.M,
)

CASE_PATTERNS = [
    re.compile(r"^\s*(async\s+)?def\s+test_\w*\s*\(", re.M),  # pytest
    re.compile(
        r"^\s*(it|test)(\.(only|skip|fixme|fails|failing|concurrent|sequential))*"
        r"(\s*\(|\.(each|for)\s*[(`])",
        re.M,
    ),  # jest/vitest/mocha/playwright; an each/for table counts once
    re.compile(r"^\s*func\s+Test\w*\s*\(", re.M),  # go
    RUST_CASE,  # rust
    re.compile(r"^\s*@test\s+", re.M),  # bats
    re.compile(r"^\s*@Test\b", re.M),  # junit
]
SH_ASSERT = re.compile(r"^\s*assert\w*\s", re.M)  # shell test scripts

TIERS = ("unit", "integration", "contract", "e2e")


def is_test_file(rel: str) -> bool:
    name = os.path.basename(rel)
    if TEST_FILE.match(name):
        return True
    return rel.endswith(".rs")  # kept only when it holds a #[test]


def classify(rel: str, text: str) -> str:
    if E2E_SEG.search(rel) or E2E_NAME.search(rel) or E2E_IMPORT.search(text):
        return "e2e"
    if CONTRACT_SEG.search(rel) or CONTRACT_IMPORT.search(text):
        return "contract"
    if INTEG_SEG.search(rel) or INTEG_NAME.search(rel) or INTEG_MARK.search(text):
        return "integration"
    # A tests/ module inside src/ is part of the crate: unit tests.
    if RUST_TESTS_DIR.search(rel) and not RUST_SRC_DIR.search(rel):
        return "integration"
    return "unit"


def count_cases(rel: str, text: str) -> int:
    n = sum(len(p.findall(text)) for p in CASE_PATTERNS)
    if n == 0 and rel.endswith(".sh"):
        n = len(SH_ASSERT.findall(text))
    return max(n, 1)


def shape(c: dict[str, int]) -> str:
    unit, mid, e2e = c["unit"], c["integration"] + c["contract"], c["e2e"]
    if e2e > unit:
        return "cone"
    if unit >= mid >= e2e:
        return "pyramid"
    if mid < unit and mid < e2e:
        return "hourglass"
    return "flat"


FLAGS = ("--json", "--list-e2e")


def main(argv: list[str]) -> int:
    unknown = [a for a in argv if a.startswith("-") and a not in FLAGS]
    args = [a for a in argv if not a.startswith("-")]
    if unknown or len(args) > 1:
        bad = " ".join(unknown + args[1:])
        print(f"tier_census.py: unexpected argument: {bad}", file=sys.stderr)
        print("usage: tier_census.py [<dir>] [--json] [--list-e2e]", file=sys.stderr)
        return 2
    as_json = "--json" in argv
    list_e2e = "--list-e2e" in argv
    root = args[0] if args else "."
    if not os.path.isdir(root):
        print(f"tier_census.py: not a directory: {root}", file=sys.stderr)
        return 2

    files = {t: 0 for t in TIERS}
    cases = {t: 0 for t in TIERS}
    e2e_files: list[str] = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = sorted(d for d in dirnames if d not in PRUNE)
        for fn in sorted(filenames):
            full = os.path.join(dirpath, fn)
            rel = os.path.relpath(full, root).replace(os.sep, "/")
            if not is_test_file(rel):
                continue
            try:
                with open(full, encoding="utf-8", errors="replace") as fh:
                    text = fh.read()
            except OSError:
                continue
            # plain sources and shared helpers (tests/common.rs) hold no #[test]
            if rel.endswith(".rs") and not RUST_CASE.search(text):
                continue
            tier = classify(rel, text)
            files[tier] += 1
            cases[tier] += count_cases(rel, text)
            if tier == "e2e":
                e2e_files.append(rel)

    total = sum(cases.values())
    if total == 0:
        result = {
            "status": "WARN",
            "shape": "none",
            "files": files,
            "cases": cases,
            "e2e_share_pct": 0,
        }
    else:
        sh = shape(cases)
        e2e_pct = round(100 * cases["e2e"] / total)
        status = "WARN" if sh in ("cone", "hourglass") or e2e_pct > 20 else "OK"
        result = {
            "status": status,
            "shape": sh,
            "files": files,
            "cases": cases,
            "e2e_share_pct": e2e_pct,
        }
    if list_e2e:
        result["e2e_files"] = e2e_files

    if as_json:
        print(json.dumps(result, sort_keys=True))
        return 0

    print("=== TIER CENSUS ===")
    for t in TIERS:
        print(f"{t.upper()}_FILES={files[t]}")
        print(f"{t.upper()}_CASES={cases[t]}")
    print(f"TOTAL_CASES={total}")
    print(f"E2E_SHARE_PCT={result['e2e_share_pct']}")
    print(f"SHAPE={result['shape']}")
    print(f"STATUS={result['status']}")
    if result["status"] == "WARN":
        if result["shape"] == "none":
            reason = "no test files found"
        elif result["shape"] in ("cone", "hourglass"):
            reason = f"shape is {result['shape']}"
        else:
            reason = f"e2e is {result['e2e_share_pct']}% of cases"
        print(f"REASON={reason}")
    print(f"ISSUE_COUNT={1 if result['status'] == 'WARN' else 0}")
    if list_e2e and e2e_files:
        print("E2E_FILES:")
        for f in e2e_files:
            print(f"  - {f}")
    print("=== END TIER CENSUS ===")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
