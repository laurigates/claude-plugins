#!/usr/bin/env python3
"""Grade a ComfyUI pack's finishing pass: is it ready for the Comfy Registry?

    python3 verify-pack.py path/to/comfyui-<name>

A freshly generated pack is NOT ready. The template ships icon.svg and
banner.svg with a placeholder letter and cannot rasterize them, so the first run
reports errors by design, until someone draws the artwork and runs `just assets`.
Run it after generating a pack, before publishing, or against an existing pack.

ERROR means the pack would publish a user-visible defect; WARN means a piece is
pack-specific and can wait. Output follows
.claude/rules/structured-script-output.md. Exit 0 on OK/WARN, 1 on ERROR.

Stdlib only.
"""

from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

REFERENCE_SIBLINGS = (
    "comfyui-gallery-loader",
    "comfyui-sampler-info",
    "comfyui-touch-numeric",
    "comfyui-touch-resize",
)


# --- Finishing pass ----------------------------------------------------------
#
# This audit started as a print at the end of a generator run (#1877). That is
# not a gate: nothing consumed it, and it died with the generating session while
# the follow-ups are done later, in the generated repo. comfyui-touch-manager
# published with `Icon = ""` and no Banner for weeks. So it is a script with a
# verdict, and it can be re-run.

# Severity grading matters: a flat `[ ]` list made a publish-blocking gap look
# identical to a legitimately deferrable one, which is exactly how "tracked, not
# blocking" became a defensible read of a missing icon.
SEVERITY_RANK = {"OK": 0, "WARN": 1, "ERROR": 2}

# Top-level entries a fresh scaffold legitimately lacks (build/VCS artifacts).
SIBLING_GAP_IGNORE = {
    ".git",
    ".venv",
    "node_modules",
    "bun.lock",
    "uv.lock",
    "pylock.toml",
    "web",
    "CHANGELOG.md",
}


def _display_assets(target: Path) -> dict[str, str]:
    """[tool.comfy] Icon/Banner -> the repo-root filename each URL resolves to."""
    path = target / "pyproject.toml"
    if not path.exists():
        return {}
    text = path.read_text(encoding="utf-8", errors="replace")
    found: dict[str, str] = {}
    for key in ("Icon", "Banner"):
        match = re.search(rf'^{key}\s*=\s*"([^"]+)"', text, re.M)
        if match and match.group(1).strip():
            found[key] = match.group(1).rstrip("/").rsplit("/", 1)[-1]
    return found


def _uvlock_updater_finding(target: Path) -> tuple[str, str, str, str]:
    """Is release-please wired to keep uv.lock's self-version in step?

    See template-upkeep.md for why `$.version` and a bare `@.name` filter are
    both wrong; this grades the *presence and shape* of the updater, which is
    the part a pack can silently lose.
    """
    key = "RELEASE_PLEASE_UVLOCK"
    cfg = target / "release-please-config.json"
    if not cfg.exists():
        return ("WARN", key, "no-config", "release-please-config.json is absent")
    try:
        data = json.loads(cfg.read_text(encoding="utf-8"))
    except (json.JSONDecodeError, OSError) as exc:
        return ("WARN", key, "unparseable", f"release-please-config.json: {exc}")

    entries = [
        entry
        for pkg in data.get("packages", {}).values()
        if isinstance(pkg, dict)
        for entry in pkg.get("extra-files", [])
        if isinstance(entry, dict) and entry.get("path") == "uv.lock"
    ]
    if not entries:
        return (
            "WARN",
            key,
            "unwired",
            "release-please has no uv.lock extra-files updater — the lock's "
            "self-version will trail pyproject.toml on every release (#2187)",
        )
    # `$.version` is uv.lock's FORMAT revision, and a `@.name==` filter never
    # matches release-please's tagged TOML AST — both leave the lock stale while
    # *looking* configured, which is worse than an absent updater.
    if not all("package[?(" in str(entry.get("jsonpath", "")) for entry in entries):
        return (
            "WARN",
            key,
            "mistargeted",
            "the uv.lock updater's jsonpath does not select a [[package]] "
            "entry — use $.package[?(@.name==='<pack>' || @.name.value==='<pack>')]"
            ".version (#2187)",
        )
    return ("OK", key, "wired", "release-please keeps uv.lock's version in step")


def finishing_pass_findings(target: Path) -> list[tuple[str, str, str, str]]:
    """Grade a pack's registry-ready / fleet-consistent finishing pass.

    Returns (severity, KEY, value, message) tuples. ERROR means the pack would
    publish a user-visible defect to registry.comfy.org; WARN means a piece is
    pack-specific and legitimately deferrable.
    """
    findings: list[tuple[str, str, str, str]] = []

    # 1. The PNGs the registry actually serves. ERROR: pyproject already points
    #    Icon/Banner at these URLs, so a missing file publishes a 404.
    assets = _display_assets(target)
    for key, attr in (("Icon", "ICON_PNG"), ("Banner", "BANNER_PNG")):
        filename = assets.get(key)
        if filename is None:
            findings.append(
                (
                    "ERROR",
                    attr,
                    "undeclared",
                    f"[tool.comfy] {key} is unset — the registry listing renders "
                    "without artwork (this is how comfyui-touch-manager shipped)",
                )
            )
        elif (target / filename).exists():
            findings.append(("OK", attr, "present", f"{filename} committed"))
        else:
            findings.append(
                (
                    "ERROR",
                    attr,
                    "missing",
                    f"[tool.comfy] {key} points at {filename}, which does not "
                    "exist — run 'just assets' and commit icon.png + banner.png",
                )
            )

    # 2. Placeholder art. ERROR: shipping the generic letter tile is as
    #    user-visible as shipping no tile at all.
    placeholders = [
        svg
        for svg in ("icon.svg", "banner.svg")
        if (target / svg).exists()
        and "PLACEHOLDER-GLYPH"
        in (target / svg).read_text(encoding="utf-8", errors="replace")
    ]
    if placeholders:
        findings.append(
            (
                "ERROR",
                "PLACEHOLDER_GLYPH",
                "present",
                f"{', '.join(placeholders)} still carry the PLACEHOLDER-GLYPH "
                "marker — draw the bespoke pictogram (#ffb02e line-art on the "
                "dark tile), delete the marker, re-run 'just assets'",
            )
        )
    else:
        findings.append(("OK", "PLACEHOLDER_GLYPH", "absent", "artwork is bespoke"))

    # 3. Fleet consistency: renovate-not-dependabot, and the two registry
    #    workflows. WARN — invisible to users, but this is the drift that made
    #    comfyui-touch-manager the lone outlier across nine packs.
    if (target / ".github" / "dependabot.yml").exists():
        findings.append(
            (
                "WARN",
                "RENOVATE",
                "dependabot-present",
                "dependabot.yml is present — the fleet migrated to renovate",
            )
        )
    elif (target / "renovate.json").exists():
        findings.append(("OK", "RENOVATE", "ok", "renovate.json, no dependabot"))
    else:
        findings.append(("WARN", "RENOVATE", "missing", "renovate.json is absent"))

    absent_workflows = [
        wf
        for wf in ("registry-health.yml", "clear-autorelease-labels.yml")
        if not (target / ".github" / "workflows" / wf).exists()
    ]
    if absent_workflows:
        findings.append(
            (
                "WARN",
                "REGISTRY_WORKFLOWS",
                "missing:" + ",".join(absent_workflows),
                f"absent: {', '.join(absent_workflows)}",
            )
        )
    else:
        findings.append(("OK", "REGISTRY_WORKFLOWS", "ok", "both present"))

    # 3b. release-please's uv.lock updater (issue #2187). WARN, matching the
    #     fleet-consistency tier above: a stale lock does not break the publish,
    #     it just drifts from pyproject on every release until someone re-runs
    #     `uv lock` by hand. Graded here rather than left to a sweep because
    #     "sweeps miss packs" is exactly how comfyui-filename-prefix drifted
    #     twice (comfy-registry-lifecycle section 1).
    findings.append(_uvlock_updater_finding(target))

    # 4. Screenshots + README prose. WARN — genuinely pack-specific and the one
    #    thing a pack may reasonably publish without.
    readme = target / "README.md"
    readme_text = (
        readme.read_text(encoding="utf-8", errors="replace") if readme.exists() else ""
    )
    # `docs/` alone is not evidence — the template ships docs/blueprint/adrs/. Require an
    # actual captured image.
    has_shots = (target / "screenshots").is_dir() or any(
        (target / "docs").glob("*.png")
    )
    if has_shots:
        findings.append(("OK", "SCREENSHOTS", "present", "screenshot assets exist"))
    else:
        findings.append(
            (
                "WARN",
                "SCREENSHOTS",
                "deferred",
                "no screenshot assets — run the comfyui-screenshot-pipeline "
                "skill, then 'just screenshots'",
            )
        )
    if "<!-- Hero screenshot:" in readme_text:
        findings.append(
            (
                "WARN",
                "README_HERO",
                "placeholder",
                "README still carries the hero-screenshot placeholder comment",
            )
        )
    else:
        findings.append(("OK", "README_HERO", "written", "hero placeholder resolved"))
    if "Expand this section with the" in readme_text:
        findings.append(
            (
                "WARN",
                "README_INTRO",
                "placeholder",
                "README '## What it does' is still the family placeholder",
            )
        )
    else:
        findings.append(("OK", "README_INTRO", "written", "intro fleshed out"))

    return findings


def sibling_gap(target: Path, parent: Path) -> tuple[str | None, list[str]]:
    """Top-level entries a mature sibling pack has that `target` lacks.

    Informational only — the `comm -23 <(ls sibling) <(ls newpack)` check done in
    stdlib so it works anywhere.
    """
    sibling = next(
        (parent / s for s in REFERENCE_SIBLINGS if (parent / s).is_dir()),
        None,
    )
    if sibling is None or sibling.resolve() == target.resolve():
        return None, []
    missing = sorted(
        {p.name for p in sibling.iterdir()} - {p.name for p in target.iterdir()}
    )
    return sibling.name, [m for m in missing if m not in SIBLING_GAP_IGNORE]


def verify_pack(target: Path) -> int:
    """Print the audit as KEY=VALUE and return the exit code.

    Emits the structured-script-output contract so a later session, /comfy-node
    Phase 6, or a drift sweep can read a verdict instead of re-deriving one.
    Exit 0 on OK/WARN, 1 on ERROR.
    """
    print("=== SCAFFOLD FINISHING PASS ===")
    if not (target / "pyproject.toml").exists():
        print(f"PACK={target}")
        print("STATUS=ERROR")
        print("ISSUE_COUNT=1")
        print(f"ERROR_1=not a ComfyUI pack (no pyproject.toml at {target})")
        print("=== END SCAFFOLD FINISHING PASS ===")
        return 1

    findings = finishing_pass_findings(target)
    worst = max((SEVERITY_RANK[f[0]] for f in findings), default=0)
    status = {0: "OK", 1: "WARN", 2: "ERROR"}[worst]
    issues = [f for f in findings if f[0] != "OK"]

    print(f"PACK={target.name}")
    for _severity, key, value, _message in findings:
        print(f"{key}={value}")

    name, missing = sibling_gap(target, target.parent)
    if name is not None:
        print(f"SIBLING_REFERENCE={name}")
        print(f"SIBLING_GAP_COUNT={len(missing)}")
        if missing:
            print(f"SIBLING_GAP={','.join(missing)}")

    print(f"ISSUE_COUNT={len(issues)}")
    print(f"STATUS={status}")
    for i, (severity, key, _value, message) in enumerate(issues, 1):
        print(f"{severity}_{i}={key}: {message}")
    print("=== END SCAFFOLD FINISHING PASS ===")
    return 1 if status == "ERROR" else 0


def main() -> int:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("pack", type=Path, help="the pack's directory")
    return verify_pack(parser.parse_args().pack.resolve())


if __name__ == "__main__":
    raise SystemExit(main())
