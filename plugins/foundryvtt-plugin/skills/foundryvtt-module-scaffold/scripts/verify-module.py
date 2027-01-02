#!/usr/bin/env python3
"""Check that a FoundryVTT module's manifest matches its build and its release.

Audits an existing module directory and prints a machine verdict
(`STATUS=OK|WARN|ERROR`, exit 1 on ERROR). ERROR means Foundry could not
install, load or update the module as published: the module id disagrees between
files, `esmodules` names a file the build never emits, or an install URL points
at a release asset nobody uploads.

Stdlib only. It reads the module and changes nothing.

    python3 verify-module.py foundryvtt-initiative-tweaks
"""

from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

# Every invariant below is correct BY CONSTRUCTION on a fresh scaffold: the
# template derives all of them from one module id. They break later, in the
# generated repo, in another session: someone renames the module in one of the
# five places that carry the id, or repoints an install URL at a tagged release.
# Nothing in the generated repo's CI notices (`tsc`, `vite build`, `biome`, and
# the smoke suite all stay green), and the only symptom is a module that fails to
# load in Foundry or an install URL that 404s.
#
# So the primary gate is the EMITTED `tests/manifest.test.ts`, which the repo's
# own `test` CI job runs on every PR. This is the same comparison from outside the
# repo, for a caller that wants a verdict without installing anything.
#
# NOT checked here, deliberately: `module.json` `$.version` staying in lockstep
# with `package.json`. release-please owns that — `release-please-config.json`
# carries an `extra-files` entry (`type: json`, `path: module.json`,
# `jsonpath: $.version`), so both files are bumped by the same release PR. A
# second gate over the same fact would be double-gating a working mechanism.

SEVERITY_RANK = {"OK": 0, "WARN": 1, "ERROR": 2}

LATEST_MANIFEST_SUFFIX = "/releases/latest/download/module.json"


def _read(target: Path, rel: str) -> str:
    path = target / rel
    if not path.is_file():
        return ""
    return path.read_text(encoding="utf-8", errors="replace")


def finishing_pass_findings(target: Path) -> list[tuple[str, str, str, str]]:
    """Grade a module's manifest against the build and release it ships with.

    Returns (severity, KEY, value, message) tuples. ERROR means Foundry could not
    install, load, or update the module as published; WARN means the module still
    loads but something is unfinished.
    """
    findings: list[tuple[str, str, str, str]] = []

    raw = _read(target, "module.json")
    try:
        manifest = json.loads(raw) if raw else {}
    except json.JSONDecodeError as exc:
        return [
            (
                "ERROR",
                "MODULE_JSON",
                "unparseable",
                f"module.json is not valid JSON ({exc}) — Foundry rejects the "
                "module outright",
            )
        ]

    mid = str(manifest.get("id") or "")
    if not mid:
        return [
            (
                "ERROR",
                "MODULE_JSON",
                "no-id",
                "module.json has no `id` — it is the install folder, the zip "
                "name, and the manifest key everything else derives from",
            )
        ]

    # 1. The id must be the same string in all three places that pin it. A rename
    #    in one of them leaves settings/i18n namespaced under a different id than
    #    the manifest, or points `esmodules` at a file the build never writes.
    vite_match = re.search(
        r"const MODULE_ID = '([^']+)'", _read(target, "vite.config.ts")
    )
    const_match = re.search(
        r"export const MODULE_ID = '([^']+)'", _read(target, "src/constants.ts")
    )
    vite_id = vite_match.group(1) if vite_match else ""
    const_id = const_match.group(1) if const_match else ""
    if vite_id == mid and const_id == mid:
        findings.append(
            ("OK", "MODULE_ID_MATCH", "ok", f"id '{mid}' agrees everywhere")
        )
    else:
        findings.append(
            (
                "ERROR",
                "MODULE_ID_MATCH",
                "drift",
                f"module.json id is '{mid}' but vite.config.ts pins "
                f"'{vite_id or 'unset'}' and src/constants.ts exports "
                f"'{const_id or 'unset'}' — the id must byte-match in all three",
            )
        )

    # 2. `esmodules` is the path Foundry requests out of dist/. Vite writes
    #    exactly `<id>.mjs`; anything else is a silent load failure.
    esmodules = manifest.get("esmodules")
    if esmodules == [f"{mid}.mjs"]:
        findings.append(("OK", "ESMODULES", "ok", f"esmodules -> {mid}.mjs"))
    else:
        findings.append(
            (
                "ERROR",
                "ESMODULES",
                "mismatch",
                f"esmodules is {esmodules!r} but the Vite library build emits "
                f"dist/{mid}.mjs — Foundry loads nothing and reports no error",
            )
        )

    # 3. Install/update URLs must float to the latest release. A tag-pinned URL
    #    freezes every installed copy at that version.
    manifest_url = str(manifest.get("manifest") or "")
    if manifest_url.endswith(LATEST_MANIFEST_SUFFIX):
        findings.append(("OK", "MANIFEST_URL", "ok", "manifest URL floats to latest"))
    else:
        findings.append(
            (
                "ERROR",
                "MANIFEST_URL",
                "not-latest",
                f"manifest URL is '{manifest_url or 'unset'}' — it must end with "
                f"{LATEST_MANIFEST_SUFFIX} or installed copies never see updates",
            )
        )

    # 4. The download URL and the zip the release job actually uploads are two
    #    hand-maintained strings for one fact; a drift is a 404 on install.
    download_url = str(manifest.get("download") or "")
    zip_match = re.search(
        r"zip -r \.\./(\S+\.zip) \.",
        _read(target, ".github/workflows/release-please.yml"),
    )
    release_zip = zip_match.group(1) if zip_match else ""
    expected_zip = f"{mid}.zip"
    if download_url.endswith(f"/releases/latest/download/{expected_zip}"):
        findings.append(("OK", "DOWNLOAD_URL", "ok", f"download URL -> {expected_zip}"))
    else:
        findings.append(
            (
                "ERROR",
                "DOWNLOAD_URL",
                "mismatch",
                f"download URL is '{download_url or 'unset'}' — it must end with "
                f"/releases/latest/download/{expected_zip}",
            )
        )
    if release_zip == expected_zip:
        findings.append(("OK", "RELEASE_ZIP", "ok", f"release job zips {expected_zip}"))
    else:
        findings.append(
            (
                "ERROR",
                "RELEASE_ZIP",
                "mismatch",
                f"release-please.yml zips '{release_zip or 'nothing'}' but the "
                f"download URL resolves to {expected_zip} — installs 404",
            )
        )

    # 5. Declared styles/languages. WARN: a missing one is a 404 in the console,
    #    not a failed install — the module still loads.
    declared = [str(s) for s in manifest.get("styles") or []]
    declared += [str(lang.get("path", "")) for lang in manifest.get("languages") or []]
    absent = [rel for rel in declared if rel and not (target / rel).exists()]
    if not declared:
        findings.append(
            ("WARN", "DECLARED_ASSETS", "none", "no styles or languages declared")
        )
    elif absent:
        findings.append(
            (
                "WARN",
                "DECLARED_ASSETS",
                "missing:" + ",".join(absent),
                f"declared but absent: {', '.join(absent)} — Foundry 404s them",
            )
        )
    else:
        findings.append(
            ("OK", "DECLARED_ASSETS", "ok", f"{len(declared)} declared assets present")
        )

    # 6. The lockfile CI installs from. WARN: a fresh scaffold legitimately lacks
    #    it until `bun install` runs, which is exactly the finishing step.
    if (target / "bun.lock").exists():
        findings.append(("OK", "LOCKFILE", "present", "bun.lock committed"))
    else:
        findings.append(
            (
                "WARN",
                "LOCKFILE",
                "absent",
                "no bun.lock — CI installs with --frozen-lockfile and will fail; "
                "run 'bun install' and commit it",
            )
        )

    return findings


def verify_module(target: Path) -> int:
    """Audit an existing module and print the verdict.

    Emits the structured-script-output contract so a later session, the
    /foundryvtt-module orchestrator, or a drift sweep can read a verdict instead
    of re-deriving one. Exit 0 on OK/WARN, 1 on ERROR.
    """
    print("=== SCAFFOLD FINISHING PASS ===")
    if not (target / "module.json").is_file():
        print(f"MODULE={target}")
        print("ISSUE_COUNT=1")
        print("STATUS=ERROR")
        print(
            f"ERROR_1=MODULE_JSON: not a FoundryVTT module (no module.json at {target})"
        )
        print("=== END SCAFFOLD FINISHING PASS ===")
        return 1

    findings = finishing_pass_findings(target)
    worst = max((SEVERITY_RANK[f[0]] for f in findings), default=0)
    item_status = {0: "OK", 1: "WARN", 2: "ERROR"}[worst]
    issues = [f for f in findings if f[0] != "OK"]

    print(f"MODULE={target.name}")
    for _severity, key, value, _message in findings:
        print(f"{key}={value}")
    print(f"ISSUE_COUNT={len(issues)}")
    print(f"STATUS={item_status}")
    for i, (severity, key, _value, message) in enumerate(issues, 1):
        print(f"{severity}_{i}={key}: {message}")
    print("=== END SCAFFOLD FINISHING PASS ===")
    return 1 if item_status == "ERROR" else 0


def main() -> int:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("module_dir", type=Path, help="the module repository to check")
    args = parser.parse_args()
    return verify_module(args.module_dir.resolve())


if __name__ == "__main__":
    raise SystemExit(main())
