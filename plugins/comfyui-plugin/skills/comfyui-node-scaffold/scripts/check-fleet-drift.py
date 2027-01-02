#!/usr/bin/env python3
"""Report drift between the ComfyUI pack fleet and the scaffold template.

The cargo-generate template in `templates/comfyui-node-pack/` generates the pack
repos; this script reads them from the fleet root (`--fleet-root`, else `$COMFYUI_FLEET_ROOT`, else the current directory).
The files it emits drift over time and, before this checker, nothing detected
it: `tests/test_publish_hygiene.py` was supposed to stay byte-identical
fleet-wide with no gate at all, and a stale `just assets` recipe silently
distorted banner artwork in one pack for months.

This script REPORTS. It never writes to a pack, because drift is BIDIRECTIONAL
— all 13 packs were ahead of the template on `release-please.yml` (ubuntu-slim +
release-please-action@v5) until #2494 back-ported it, the template is ahead on
`RELEASE-CHECKLIST.md`, and Renovate independently pushes packs ahead on pinned
versions. An automatic template -> pack apply would be a silent-revert bug
across 13 repos. A human or agent reads the report and lands the fix on
whichever side is behind.

Per-file authority comes from `fleet-policy.toml` (managed / seed / shared /
block); see that file for the semantics and the per-entry rationale.

The comparable file set is DERIVED from the template: run `cargo generate` for
every variant and two distinct pack names, and keep the paths that render under
BOTH names with one identical body. So the script needs `cargo-generate`. Never a
hand-copied list, which would drift exactly like the thing it audits. A derived
template with no policy entry is an ERROR, so the manifest cannot silently fall
behind the scaffold.

Output follows .claude/rules/structured-script-output.md.
Exit 0 on OK/WARN, 1 on ERROR, 2 on an unknown argument.
"""

from __future__ import annotations

import argparse
import difflib
import hashlib
import itertools
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import tomllib
from collections import defaultdict
from pathlib import Path
from typing import Any

SKILL_DIR = Path(__file__).resolve().parent.parent
TEMPLATE_DIR = SKILL_DIR.parent.parent / "templates" / "comfyui-node-pack"
DEFAULT_POLICY = SKILL_DIR / "fleet-policy.toml"
# The fleet root comes from context: --fleet-root, else $COMFYUI_FLEET_ROOT,
# else the current directory (where the pack clones sit side by side).
FLEET_ROOT_ENV = "COMFYUI_FLEET_ROOT"


def default_fleet_root() -> Path:
    return Path(os.environ.get(FLEET_ROOT_ENV) or ".")


# Never treated as a pack directory. `.claude/worktrees/` holds full repo clones
# (issues #1492, #1548) and `dist/` is generated output (#2214); walking either
# double-counts the same tree under a second path.
PRUNE_NAMES = {".claude", "dist", "node_modules", ".git", ".venv", "web"}

VALID_POLICIES = {"managed", "seed", "shared", "block"}

# Probe contexts used to derive the context-invariant template set. Two pack
# names and every variant: a path whose body is identical across all renders, and
# which appears under BOTH names, carries no substituted placeholder and is
# byte-comparable against a real pack without knowing its variant or metadata.
PROBE_CONTEXTS = (
    {
        "name": "comfyui-probe-alpha",
        "display_name": "Probe Alpha",
        "description": "Alpha probe description.",
        "author_name": "Probe Author A",
        "publisher": "probe-publisher-a",
        "widgets": "seed",
    },
    {
        "name": "comfyui-zzz-beta",
        "display_name": "Zed Beta",
        "description": "Beta probe description, deliberately different.",
        "author_name": "Probe Author B",
        "publisher": "probe-publisher-b",
        "widgets": "cfg",
    },
)

# The glyph colour of each sub-family, as the template's hook sets it. Read from
# the hook so there is one definition of the colours.
ACCENT_RE = re.compile(
    r'"accent_glyph",\s*if info \{ "(#[0-9a-fA-F]{6})" \} else \{ "(#[0-9a-fA-F]{6})" \}'
)


class TemplateError(Exception):
    """The template could not be read or rendered."""


def template_variants() -> list[str]:
    config = tomllib.loads(
        (TEMPLATE_DIR / "cargo-generate.toml").read_text(encoding="utf-8")
    )
    return list(config["placeholders"]["variant"]["choices"])


# Files where a comment or a blank line changes nothing for the tool that reads
# them. Comparing those lines reports a reflowed comment as drift.
COMMENT_BLIND = {".gitattributes", ".gitignore", ".editorconfig"}

# A version pin: an action ref (`uses: owner/repo@v6`, or a commit SHA with its
# version in the comment) or the version segment of a biome schema URL.
PIN_RE = re.compile(
    r"(?P<name>\buses:\s*[\w.-]+/[\w./-]+)@(?P<ref>[\w.-]+)"
    r"(?:[ \t]+#[ \t]*(?P<note>v?\d[\w.]*))?"
    r"|(?P<schema>biomejs\.dev/schemas)/(?P<schema_ref>[\d.]+)"
)
SHA_RE = re.compile(r"[0-9a-f]{40}")


def pin_parts(match: re.Match[str]) -> tuple[str, str]:
    """The pinned thing and its readable version ("" when it has none)."""
    if match["schema"]:
        return match["schema"], match["schema_ref"]
    ref = match["ref"]
    version = (match["note"] or "") if SHA_RE.fullmatch(ref) else ref
    return " ".join(match["name"].split()), version


def version_key(version: str) -> tuple[int, ...] | None:
    """`v6.1.0` -> (6, 1, 0); None for anything but a plain version."""
    if not re.fullmatch(r"v?\d+(\.\d+)*", version):
        return None
    return tuple(int(part) for part in version.lstrip("v").split("."))


def level_newer_pins(body: str, template: str) -> tuple[str, list[str]]:
    """Rewrite each pin that is at or ahead of the template's to the template's.

    Renovate bumps pins per pack, so a pack AHEAD of the template is not drift
    to reconcile. A pin BEHIND the template, one whose version cannot be read (a
    bare SHA), or one that names the template's version at another SHA or by tag
    where the template has a SHA, is left alone and stays visible. Also returns one
    `name:pack>template` entry per pin that is really ahead.
    """
    wanted: dict[str, tuple[str, str, str]] = {}
    for match in PIN_RE.finditer(template):
        name, version = pin_parts(match)
        wanted.setdefault(name, (match[0], version, match["ref"] or ""))
    ahead: list[str] = []

    def level(match: re.Match[str]) -> str:
        name, version = pin_parts(match)
        if name not in wanted:
            return match[0]
        text, template_version, template_ref = wanted[name]
        have, want = version_key(version), version_key(template_version)
        if have is None or want is None or have < want:
            return match[0]
        ref = match["ref"] or ""
        # A tag can move, so only the template's own SHA matches a SHA pin.
        if have == want and SHA_RE.fullmatch(template_ref) and ref != template_ref:
            return match[0]
        if have > want:
            label = name.removeprefix("uses: ")
            ahead.append(f"{label}:{version}>{template_version}")
        return text

    return PIN_RE.sub(level, body), ahead


def canonical(rel: str, body: str) -> str:
    """The part of a file that carries meaning, as comparable text.

    A `.json` file is compared as data: a formatter that puts an array on one
    line or on three changes no setting, and reporting it hides the packs whose
    settings do differ. A body that does not parse is compared as text.
    """
    if rel.endswith(".json"):
        try:
            return json.dumps(json.loads(body), indent=1, sort_keys=True)
        except ValueError:
            return body
    if Path(rel).name in COMMENT_BLIND:
        lines = (line.rstrip() for line in body.splitlines())
        return "\n".join(x for x in lines if x and not x.lstrip().startswith("#"))
    return body


def compare(rel: str, body: str | None, template: str) -> tuple[str, str, list[str]]:
    """Compare a pack's file with the template's.

    Returns the pack's comparable text, a fingerprint of the difference ("" when
    there is none), and the pins on which the pack is ahead. The fingerprint
    covers only the changed lines, so an accepted difference stays accepted when
    both sides change elsewhere, and comes back when the difference itself does.
    """
    want = canonical(rel, template)
    if body is None:
        return "<<absent>>", "absent", []
    have, ahead = level_newer_pins(canonical(rel, body), want)
    if have == want:
        return have, "", ahead
    # The two file headers come first; a changed line can start with `---` too.
    diff = difflib.unified_diff(want.splitlines(), have.splitlines(), lineterm="", n=0)
    changed = [x for x in itertools.islice(diff, 2, None) if not x.startswith("@@")]
    digest = hashlib.sha256("\n".join(changed).encode()).hexdigest()
    return have, digest[:12], ahead


def render(probe: dict[str, str], variant: str) -> dict[str, str]:
    """Every file the template emits for one probe, as {relative path: body}."""
    defines = {k: v for k, v in probe.items() if k != "name"} | {"variant": variant}
    with tempfile.TemporaryDirectory(prefix="fleet-drift-") as tmp:
        command = ["cargo-generate", "generate", "--silent", "--vcs", "none"]
        command += ["--path", str(TEMPLATE_DIR), "--destination", tmp]
        command += ["--name", probe["name"]]
        for key, value in defines.items():
            command += ["--define", f"{key}={value}"]
        result = subprocess.run(
            command, capture_output=True, text=True, stdin=subprocess.DEVNULL
        )
        if result.returncode != 0:
            detail = " ".join((result.stderr or result.stdout).split())[-300:]
            raise TemplateError(f"cargo-generate failed for {variant}: {detail}")
        root = Path(tmp) / probe["name"]
        return {
            path.relative_to(root).as_posix(): path.read_text(encoding="utf-8")
            for path in root.rglob("*")
            if path.is_file()
        }


def render_all() -> list[tuple[int, dict[str, str]]]:
    """(probe index, files) for every probe and variant."""
    if shutil.which("cargo-generate") is None:
        raise TemplateError(
            "cargo-generate is not installed (cargo install cargo-generate --locked)"
        )
    return [
        (index, render(probe, variant))
        for index, probe in enumerate(PROBE_CONTEXTS)
        for variant in template_variants()
    ]


def derive_invariant_templates(
    renders: list[tuple[int, dict[str, str]]],
) -> dict[str, str]:
    """Paths rendered under both probe names with one identical body."""
    bodies: dict[str, set[str]] = defaultdict(set)
    probes_seen: dict[str, set[int]] = defaultdict(set)
    for index, files in renders:
        for path, body in files.items():
            bodies[path].add(body)
            probes_seen[path].add(index)
    return {
        path: next(iter(vals))
        for path, vals in bodies.items()
        # Both probes, not "two renders": the backend module's FILENAME carries
        # the pack name, so no real pack has that path.
        if len(vals) == 1 and len(probes_seen[path]) == len(PROBE_CONTEXTS)
    }


def load_policy(
    path: Path,
) -> tuple[
    dict[str, dict[str, Any]], list[str], dict[str, str], dict[tuple[str, str], str]
]:
    problems: list[str] = []
    try:
        data = tomllib.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        return {}, [f"policy manifest not found: {path}"], {}, {}
    except tomllib.TOMLDecodeError as exc:
        return {}, [f"policy manifest is not valid TOML: {exc}"], {}, {}

    files = data.get("files", {})
    if not isinstance(files, dict):
        return {}, ["policy manifest has no [files] table"], {}, {}

    entries: dict[str, dict[str, Any]] = {}
    for rel, entry in files.items():
        policy = entry.get("policy")
        if policy not in VALID_POLICIES:
            problems.append(f"{rel}: unknown policy {policy!r}")
            continue
        if policy == "block" and not entry.get("block"):
            problems.append(f"{rel}: policy=block requires a `block` name")
            continue
        entries[rel] = entry

    subfamily = data.get("subfamily", {})
    if not isinstance(subfamily, dict):
        problems.append("policy manifest [subfamily] is not a table")
        subfamily = {}
    valid = {"touch", "info"}
    for pack_name, value in sorted(subfamily.items()):
        if value not in valid:
            problems.append(f"subfamily.{pack_name}: unknown sub-family {value!r}")
    subfamily = {k: v for k, v in subfamily.items() if v in valid}

    accepted: dict[tuple[str, str], str] = {}
    for entry in data.get("accepted", []):
        rel, diff = entry.get("file"), entry.get("diff")
        names = entry.get("packs")
        if not (rel and diff and names and entry.get("reason")):
            problems.append(f"accepted entry needs file, packs, diff, reason: {entry}")
            continue
        if entries.get(rel, {}).get("policy") not in ("managed", "shared"):
            problems.append(f"accepted: {rel} is not a managed or shared file")
            continue
        for name in names:
            accepted[(name, rel)] = diff
    return entries, problems, subfamily, accepted


def discover_packs(root: Path, wanted: list[str]) -> list[Path]:
    if not root.is_dir():
        return []
    packs = []
    for child in sorted(root.iterdir()):
        if not child.is_dir() or child.name in PRUNE_NAMES:
            continue
        if child.name.startswith(".") or not child.name.startswith("comfyui-"):
            continue
        if not (child / "pyproject.toml").is_file():
            continue
        if wanted and child.name not in wanted:
            continue
        packs.append(child)
    return packs


def read_text(path: Path) -> str | None:
    try:
        return path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return None


def accent_primaries() -> dict[str, str]:
    """{sub-family: glyph colour}, read from the template's hook."""
    hook = (TEMPLATE_DIR / "hooks" / "derive-pack.rhai").read_text(encoding="utf-8")
    match = ACCENT_RE.search(hook)
    if match is None:
        raise TemplateError("no accent_glyph colours found in the template's hook")
    return {"info": match[1], "touch": match[2]}


def observed_subfamily(primary: dict[str, str], svg: str) -> str | None:
    """Which documented family accent does this SVG carry?

    Only the PRIMARY glyph/tagline accent decides the sub-family —
    comfy-registry-lifecycle allows secondary accents (#ffd866, #6bff8e) to
    "appear sparingly" in either family, and two packs legitimately use them, so
    matching on any blue/orange token would false-positive on real artwork.
    """
    lowered = svg.lower()
    found = {name for name, token in primary.items() if token.lower() in lowered}
    if not found:
        return None
    if len(found) > 1:
        return "ambiguous"
    return found.pop()


BLOCK_RULE = "#" * 10


def extract_block(text: str, name: str) -> str | None:
    """Return the `########## / # <name> / ##########` section of a justfile.

    The section runs to the next `##########` rule or end of file.
    """
    lines = text.splitlines()
    start = None
    for i in range(len(lines) - 2):
        if (
            lines[i].strip() == BLOCK_RULE
            and lines[i + 1].strip() == f"# {name}"
            and lines[i + 2].strip() == BLOCK_RULE
        ):
            start = i + 3
            break
    if start is None:
        return None
    end = len(lines)
    for j in range(start, len(lines)):
        if lines[j].strip() == BLOCK_RULE:
            end = j
            break
    return "\n".join(lines[start:end]).strip("\n")


def _group(rows: list[str], key_index: int = 1) -> dict[str, list[str]]:
    grouped: dict[str, list[str]] = defaultdict(list)
    for row in rows:
        parts = row.split("|")
        grouped[parts[key_index]].append(parts[0])
    return grouped


def emit_issue_body(
    *,
    packs: list[str],
    managed_drift: list[str],
    block_drift: list[str],
    shared_minority: list[str],
    backport: list[str],
    shared_split: list[str],
    unclassified: list[str],
    stale_accepted: list[str],
    issue_count: int,
) -> None:
    """Markdown for a scheduled sweep. Emits NOTHING when the fleet is clean."""
    if issue_count == 0:
        return

    print(
        f"`check-fleet-drift.py` swept {len(packs)} ComfyUI pack repos against the "
        "`comfyui-node-scaffold` template and found "
        f"{issue_count} finding(s).\n"
    )
    print(
        "**Do not bulk-apply the template.** Drift here is bidirectional — every "
        "pack is ahead of the template on `release-please.yml`, the template is "
        "ahead on `RELEASE-CHECKLIST.md`, and Renovate independently pushes packs "
        "ahead on pinned versions. Classify each row's direction before fixing. "
        "Per-file authority is declared in "
        "`plugins/comfyui-plugin/skills/comfyui-node-scaffold/fleet-policy.toml`.\n"
    )

    if unclassified:
        print("## Templates with no policy entry (ERROR)\n")
        print(
            "The scaffold emits these but `fleet-policy.toml` does not classify them.\n"
        )
        for rel in unclassified:
            print(f"- `{rel}`")
        print()

    if managed_drift or block_drift:
        print("## `managed` drift (ERROR)\n")
        print("| File | Packs |\n| --- | --- |")
        for rel, names in sorted(_group(managed_drift).items()):
            print(f"| `{rel}` | {len(names)}: {', '.join(sorted(names))} |")
        for rel, names in sorted(_group(block_drift).items()):
            print(f"| `{rel}` (block) | {len(names)}: {', '.join(sorted(names))} |")
        print()

    if backport:
        print("## `shared`: the fleet leads, the template should back-port (WARN)\n")
        for row in backport:
            rel = row.split("|")[0]
            print(f"- `{rel}` — the fleet majority differs from the template")
        print()

    if shared_split:
        print("## `shared`: no fleet majority, direction undecided (WARN)\n")
        print(
            "The largest group of identical bodies is not a strict majority of the "
            "swept packs, so it is one faction rather than a fleet consensus. "
            "Neither a back-port nor a pack sync is implied: compare the groups "
            "and decide which body is canonical.\n"
        )
        for row in shared_split:
            rel, largest, total = row.split("|")
            print(
                f"- `{rel}` — largest group {largest.split('=')[1]} of "
                f"{total.split('=')[1]} packs"
            )
        print()

    if shared_minority:
        print(
            "## `shared`: a pack differs from the fleet majority "
            "(under a split, the largest group) (WARN)\n"
        )
        print("| File | Packs |\n| --- | --- |")
        for rel, names in sorted(_group(shared_minority).items()):
            print(f"| `{rel}` | {', '.join(sorted(names))} |")
        print()

    if stale_accepted:
        print("## Accepted differences that changed or are gone (WARN)\n")
        print("Update or remove the `[[accepted]]` entry in `fleet-policy.toml`.\n")
        for row in stale_accepted:
            name, rel = row.split("|")
            print(f"- `{rel}` in {name}")
        print()

    # Not the swept root: in CI that is a throwaway clone directory, and pasting
    # it would give a reader a path that does not exist on their machine.
    print("---\n")
    print(
        "Reproduce locally from the directory holding your pack clones (or pass "
        f"`--fleet-root`, or set `{FLEET_ROOT_ENV}`):\n\n```\n"
        "python3 plugins/comfyui-plugin/skills/comfyui-node-scaffold/scripts/check-fleet-drift.py\n"
        "```\n"
    )


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        prog="check-fleet-drift.py",
        description="Report drift between the ComfyUI pack fleet and the scaffold template.",
    )
    parser.add_argument(
        "--fleet-root",
        type=Path,
        default=None,
        help=(
            f"directory holding the pack repos (default: ${FLEET_ROOT_ENV}, "
            "else the current directory)"
        ),
    )
    parser.add_argument(
        "--pack",
        action="append",
        default=[],
        metavar="NAME",
        help="restrict to this pack (repeatable)",
    )
    parser.add_argument(
        "--policy",
        type=Path,
        default=DEFAULT_POLICY,
        help="sync-policy manifest (default: the skill's fleet-policy.toml)",
    )
    parser.add_argument(
        "--issue-body",
        action="store_true",
        help=(
            "emit a markdown issue body instead of the KEY=VALUE report, and "
            "NOTHING when the fleet is clean (so a scheduled sweep files an "
            "issue only when there is drift). Always exits 0."
        ),
    )
    # argparse exits 2 with usage on an unknown argument. Never swallow one:
    # a misparsed flag is how a bounded operation silently becomes unbounded
    # (issue #2057).
    args = parser.parse_args(argv)

    fleet_root = (
        args.fleet_root.expanduser()
        if args.fleet_root
        else default_fleet_root().expanduser().resolve()
    )
    policy, policy_problems, subfamily_map, accepted = load_policy(
        args.policy.expanduser()
    )
    try:
        renders = render_all()
        primaries = accent_primaries()
    except TemplateError as exc:
        # stderr as well: a sweep that reads only the --issue-body stdout would
        # take an empty body for a clean fleet.
        print(f"error: {exc}", file=sys.stderr)
        if not args.issue_body:
            print("=== FLEET DRIFT ===")
            print("STATUS=ERROR")
            print(f"REASON={exc}")
            print("ISSUE_COUNT=1")
            print("ISSUES:")
            print(f"  - SEVERITY=ERROR TYPE=template_unrendered MSG={exc}")
            print("=== END FLEET DRIFT ===")
        return 1
    templates = derive_invariant_templates(renders)
    packs = discover_packs(fleet_root, args.pack)

    unclassified = sorted(p for p in templates if p not in policy)
    stale_entries = sorted(
        rel
        for rel, entry in policy.items()
        if entry["policy"] != "block" and rel not in templates
    )

    managed_drift: list[str] = []
    shared_minority: list[str] = []
    backport: list[str] = []
    shared_split: list[str] = []
    block_drift: list[str] = []
    accepted_drift: list[str] = []
    pack_ahead: list[str] = []
    files_compared = 0

    shared_diffs: dict[tuple[str, str], str] = {}

    # --- managed + shared, over the context-invariant templates --------------
    fleet_bodies: dict[str, dict[str, list[str]]] = defaultdict(
        lambda: defaultdict(list)
    )
    for rel in sorted(templates):
        entry = policy.get(rel)
        if entry is None or entry["policy"] == "seed":
            continue
        for pack in packs:
            body = read_text(pack / rel)
            files_compared += 1
            key, diff, ahead = compare(rel, body, templates[rel])
            pack_ahead.extend(f"{pack.name}|{rel}|{pin}" for pin in ahead)
            if diff and accepted.get((pack.name, rel)) == diff:
                accepted_drift.append(f"{pack.name}|{rel}|diff={diff}")
                key, diff = canonical(rel, templates[rel]), ""
            fleet_bodies[rel][key].append(pack.name)
            if entry["policy"] == "managed" and diff:
                reason = "absent" if body is None else "differs"
                managed_drift.append(f"{pack.name}|{rel}|{reason}|diff={diff}")
            elif diff:
                shared_diffs[(pack.name, rel)] = diff

    # An accepted entry whose difference is gone or has changed. When it has
    # changed, the new difference is reported in its own row as well.
    swept = {pack.name for pack in packs}
    used = {tuple(row.split("|")[:2]) for row in accepted_drift}
    stale_accepted = sorted(
        f"{name}|{rel}"
        for name, rel in accepted
        if name in swept and (name, rel) not in used
    )

    for rel, groups in fleet_bodies.items():
        if policy[rel]["policy"] != "shared":
            continue
        ranked = sorted(groups.items(), key=lambda kv: (-len(kv[1]), kv[0]))
        largest_body, largest_packs = ranked[0]
        # Per-pack divergence stays visible whether or not the fleet has a
        # majority: under a split, `majority=` is the size of the largest group.
        for body, names in ranked[1:]:
            for name in names:
                shared_minority.append(
                    f"{name}|{rel}|majority={len(largest_packs)}|minority={len(names)}"
                    f"|diff={shared_diffs.get((name, rel), 'none')}"
                )
        # BACKPORT tells a reader to move the template to the fleet's body, so
        # it needs a fleet CONSENSUS: a strict majority of the swept packs. The
        # largest group alone is only a plurality — 6 of 13 packs carrying a
        # pre-#1528 leftover is one faction, not the fleet (#2756) — and a
        # back-port from it would regress the template. A split fleet is still
        # reported, as SHARED_SPLIT, which prescribes no direction.
        if len(largest_packs) * 2 > len(packs):
            if largest_body != canonical(rel, templates[rel]):
                backport.append(
                    f"{rel}|fleet_majority={len(largest_packs)}|of={len(packs)}"
                )
        else:
            shared_split.append(f"{rel}|largest={len(largest_packs)}|of={len(packs)}")

    # --- block policy --------------------------------------------------------
    #
    # The compared block must carry no placeholder, so one body serves every
    # pack. `template_block_varies` means somebody put one inside it.
    for rel, entry in sorted(policy.items()):
        if entry["policy"] != "block":
            continue
        block_name = entry["block"]
        wanted = {
            extract_block(files.get(rel, ""), block_name) for _index, files in renders
        }
        for pack in packs:
            if len(wanted) > 1:
                block_drift.append(
                    f"{pack.name}|{rel}#{block_name}|template_block_varies"
                )
                continue
            want = next(iter(wanted))
            have_text = read_text(pack / rel)
            files_compared += 1
            if want is None:
                block_drift.append(
                    f"{pack.name}|{rel}#{block_name}|template_block_missing"
                )
                continue
            if have_text is None:
                block_drift.append(f"{pack.name}|{rel}#{block_name}|absent")
                continue
            have = extract_block(have_text, block_name)
            if have is None:
                block_drift.append(f"{pack.name}|{rel}#{block_name}|block_missing")
            elif have != want:
                block_drift.append(f"{pack.name}|{rel}#{block_name}|differs")

    # --- sub-family accent ----------------------------------------------------
    #
    # Artwork is pack-specific, so it is NOT in the managed set and no
    # template comparison can speak to it. But the accent is not free: it
    # encodes the sub-family (comfy-registry-lifecycle "Icon design system"),
    # and the two files that carry it must agree with each other AND with the
    # declared sub-family. Nothing checked that, which is how a restyle turned
    # four info/gallery packs' banners orange against a still-blue icon.
    subfamily_mismatch: list[str] = []
    unclassified_packs: list[str] = []
    for pack in packs:
        declared = subfamily_map.get(pack.name)
        if declared is None:
            unclassified_packs.append(pack.name)
            continue
        for rel in ("icon.svg", "banner.svg"):
            text = read_text(pack / rel)
            if text is None:
                subfamily_mismatch.append(f"{pack.name}|{rel}|absent")
                continue
            observed = observed_subfamily(primaries, text)
            if observed is None:
                subfamily_mismatch.append(
                    f"{pack.name}|{rel}|no_family_accent(want={declared})"
                )
            elif observed == "ambiguous":
                subfamily_mismatch.append(
                    f"{pack.name}|{rel}|both_accents(want={declared})"
                )
            elif observed != declared:
                subfamily_mismatch.append(
                    f"{pack.name}|{rel}|{observed}(declared={declared})"
                )

    # --- report --------------------------------------------------------------
    counts = defaultdict(int)
    for entry in policy.values():
        counts[entry["policy"]] += 1

    errors = (
        len(managed_drift)
        + len(block_drift)
        + len(unclassified)
        + len(policy_problems)
        + len(subfamily_mismatch)
        + len(unclassified_packs)
    )
    warnings = (
        len(shared_minority)
        + len(backport)
        + len(shared_split)
        + len(stale_entries)
        + len(stale_accepted)
    )
    issue_count = errors + warnings

    if not packs:
        status = "OK"
    elif errors:
        status = "ERROR"
    elif warnings:
        status = "WARN"
    else:
        status = "OK"

    if args.issue_body:
        emit_issue_body(
            packs=[p.name for p in packs],
            managed_drift=managed_drift,
            block_drift=block_drift,
            shared_minority=shared_minority,
            backport=backport,
            shared_split=shared_split,
            unclassified=unclassified,
            stale_accepted=stale_accepted,
            issue_count=issue_count,
        )
        return 0

    out = print
    out("=== FLEET DRIFT ===")
    out(f"FLEET_ROOT={fleet_root}")
    out(f"FLEET_ROOT_EXISTS={'true' if fleet_root.is_dir() else 'false'}")
    out(f"POLICY_MANIFEST={args.policy}")
    out(f"PACK_COUNT={len(packs)}")
    out(f"TEMPLATE_PATHS={len(templates)}")
    out(f"FILES_COMPARED={files_compared}")
    for name in ("managed", "shared", "seed", "block"):
        out(f"POLICY_{name.upper()}={counts[name]}")
    out(f"MANAGED_DRIFT_COUNT={len(managed_drift)}")
    out(f"BLOCK_DRIFT_COUNT={len(block_drift)}")
    out(f"SHARED_MINORITY_COUNT={len(shared_minority)}")
    out(f"BACKPORT_SIGNAL_COUNT={len(backport)}")
    out(f"SHARED_SPLIT_COUNT={len(shared_split)}")
    out(f"UNCLASSIFIED_TEMPLATE_COUNT={len(unclassified)}")
    out(f"STALE_POLICY_ENTRY_COUNT={len(stale_entries)}")
    out(f"ACCEPTED_DRIFT_COUNT={len(accepted_drift)}")
    out(f"STALE_ACCEPTED_COUNT={len(stale_accepted)}")
    out(f"PACK_AHEAD_COUNT={len(pack_ahead)}")
    out(f"SUBFAMILY_MISMATCH_COUNT={len(subfamily_mismatch)}")
    out(f"UNCLASSIFIED_PACK_COUNT={len(unclassified_packs)}")

    if packs:
        out("PACKS=" + ",".join(p.name for p in packs))

    if policy_problems:
        out("")
        out("--- policy manifest problems (ERROR) ---")
        for problem in policy_problems:
            out(f"POLICY_PROBLEM={problem}")

    if unclassified:
        out("")
        out(
            "--- templates with no policy entry (ERROR: add one to fleet-policy.toml) ---"
        )
        for rel in unclassified:
            out(f"UNCLASSIFIED_TEMPLATE={rel}")

    if managed_drift:
        out("")
        out("--- managed drift (ERROR; a human classifies the DIRECTION) ---")
        for row in managed_drift:
            out(f"MANAGED_DRIFT={row}")

    if block_drift:
        out("")
        out("--- managed block drift (ERROR) ---")
        for row in block_drift:
            out(f"BLOCK_DRIFT={row}")

    if shared_minority:
        out("")
        out(
            "--- shared: pack differs from the fleet majority "
            "(under a split, the largest group) (WARN) ---"
        )
        for row in shared_minority:
            out(f"SHARED_MINORITY={row}")

    if backport:
        out("")
        out("--- shared: fleet leads, template should back-port (WARN) ---")
        for row in backport:
            out(f"BACKPORT={row}")

    if shared_split:
        out("")
        out(
            "--- shared: no strict fleet majority; a human picks the canonical "
            "body (WARN) ---"
        )
        for row in shared_split:
            out(f"SHARED_SPLIT={row}")

    if stale_entries:
        out("")
        out("--- policy entries for templates the scaffold no longer emits (WARN) ---")
        for rel in stale_entries:
            out(f"STALE_POLICY_ENTRY={rel}")

    if stale_accepted:
        out("")
        out("--- accepted differences that changed or are gone (WARN) ---")
        for row in stale_accepted:
            out(f"STALE_ACCEPTED={row}")

    if accepted_drift:
        out("")
        out("--- accepted in fleet-policy.toml (not counted) ---")
        for row in accepted_drift:
            out(f"ACCEPTED_DRIFT={row}")

    if pack_ahead:
        out("")
        out("--- pins on which a pack is ahead of the template (not counted) ---")
        for row in pack_ahead:
            out(f"PACK_AHEAD={row}")

    if unclassified_packs:
        out("")
        out(
            "--- packs with no [subfamily] entry "
            "(ERROR: add one to fleet-policy.toml) ---"
        )
        for name in unclassified_packs:
            out(f"UNCLASSIFIED_PACK={name}")

    if subfamily_mismatch:
        out("")
        out("--- sub-family accent mismatch (ERROR; icon and banner must agree) ---")
        for row in subfamily_mismatch:
            out(f"SUBFAMILY_MISMATCH={row}")

    out("")
    out(f"ISSUE_COUNT={issue_count}")
    out(f"STATUS={status}")
    out("=== END FLEET DRIFT ===")

    return 1 if status == "ERROR" else 0


if __name__ == "__main__":
    sys.exit(main())
