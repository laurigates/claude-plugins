#!/usr/bin/env python3
"""File an epic, its sub-issues and their blocked_by links from a manifest.

    file-issue-tree.py MANIFEST.json              # dry run: print the plan
    file-issue-tree.py MANIFEST.json --apply      # create and link

Manifest: a JSON array, one object per issue.

    [{"slug": "epic", "title": "Storage rework", "body_file": "epic.md",
      "labels": ["epic"]},
     {"slug": "schema", "title": "Add the schema", "body_file": "schema.md",
      "type": "Task", "parent": "epic"},
     {"slug": "api", "title": "Add the API", "body_file": "api.md",
      "parent": "epic", "blocked_by": ["schema"]}]

slug and title are required. body_file is relative to the manifest; without it
the entry must match an open issue. `{{issue:schema}}` in a body becomes the
number of that issue (`#12`), so the issue it names is created first.

An open issue with the same title (ignoring case and spacing) is reused: its
body, labels and type stay as they are, only missing links are added.

Each number is saved to the map file (default: MANIFEST.issues.json) right
after its creation. Run the same command again to resume: mapped issues are
not created again, and links that exist are not added again. A map whose slugs
or titles do not fit the manifest, or that names a closed issue, stops the run
unless --accept-map is given.

Writes are paced and retried like workflow-verify-before-filing's file-wave.sh.
A retry first checks whether the previous attempt landed after all.

Output: one KEY=VALUE section. Exit 0 on OK/WARN, 1 on ERROR, 2 on bad usage.
Needs Python 3.9+ and an authenticated gh.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
import time
from collections.abc import Callable
from pathlib import Path
from typing import Any, NoReturn

FIELDS = {"slug", "title", "body_file", "labels", "type", "parent", "blocked_by"}
SLUG = re.compile(r"[A-Za-z][A-Za-z0-9_-]*")
BODY_REF = re.compile(r"\{\{\s*issue:\s*([^{}\s]*)\s*\}\}")

Finding = tuple[str, str, str]  # severity, type, message


class GhError(Exception):
    def __init__(self, message: str, transient: bool) -> None:
        super().__init__(message)
        self.transient = transient


def one_line(text: str, limit: int = 160) -> str:
    return " ".join(text.split())[:limit]


def title_key(title: str) -> str:
    return " ".join(title.split()).casefold()


def finish(counts: dict[str, int], findings: list[Finding]) -> NoReturn:
    """Print the counts, the status block and the footer, then exit."""
    for key, value in counts.items():
        print(f"{key}={value}")
    severities = [finding[0] for finding in findings]
    status = next((s for s in ("ERROR", "WARN") if s in severities), "OK")
    print(f"STATUS={status}")
    if status != "OK":
        _, kind, message = findings[severities.index(status)]
        more = f" (+{len(findings) - 1} more)" if len(findings) > 1 else ""
        print(f"REASON={one_line(f'{kind}: {message}', 180)}{more}")
    print(f"ISSUE_COUNT={len(findings)}")
    if findings:
        print("ISSUES:")
        for severity, kind, message in findings:
            print(f"  - SEVERITY={severity} TYPE={kind} MSG={message}")
    print("=== END ISSUE TREE ===", flush=True)
    sys.exit(1 if status == "ERROR" else 0)


# --- Manifest ---------------------------------------------------------------


def field_problem(entry: Any) -> tuple[str, str] | None:
    """What is wrong with one entry on its own, as (type, message)."""
    if not isinstance(entry, dict):
        return "bad_field", "not an object"
    unknown = sorted(set(entry) - FIELDS)
    if unknown:
        return "unknown_key", f"unknown key {', '.join(unknown)}"
    for key in ("slug", "title"):
        if not isinstance(entry.get(key), str) or not entry[key].strip():
            return "bad_field", f"{key} must be a non-empty string"
    if not SLUG.fullmatch(entry["slug"]):
        return "bad_field", "slug must be letters, digits, - or _, letter first"
    for key in ("body_file", "type", "parent"):
        if key in entry and not (isinstance(entry[key], str) and entry[key].strip()):
            return "bad_field", f"{key} must be a non-empty string when given"
    for key in ("labels", "blocked_by"):
        value = entry.get(key, [])
        if not isinstance(value, list) or not all(isinstance(v, str) for v in value):
            return "bad_field", f"{key} must be a list of strings"
    return None


def load_manifest(path: Path) -> tuple[list[dict], list[Finding]]:
    """Read the manifest and its bodies (added to each entry as `body`)."""
    try:
        entries = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as err:
        return [], [("ERROR", "bad_manifest", one_line(str(err)))]
    if not isinstance(entries, list):
        return [], [("ERROR", "bad_manifest", "the manifest must be a JSON array")]

    findings: list[Finding] = []
    slugs: set[str] = set()
    titles: set[str] = set()
    for index, entry in enumerate(entries):
        problem = field_problem(entry)
        if problem:
            findings.append(("ERROR", problem[0], f"entry {index}: {problem[1]}"))
            continue
        slug = entry["slug"]
        if slug in slugs:
            findings.append(("ERROR", "duplicate_slug", slug))
        if title_key(entry["title"]) in titles:
            findings.append(("ERROR", "duplicate_title", f"{slug}: {entry['title']}"))
        slugs.add(slug)
        titles.add(title_key(entry["title"]))
        entry["title"] = " ".join(entry["title"].split())
        entry["body"] = None
        if "body_file" in entry:
            entry["body_path"] = path.parent / entry["body_file"]
            try:
                entry["body"] = entry["body_path"].read_text(encoding="utf-8")
            except (OSError, ValueError) as err:
                message = f"{slug}: {one_line(str(err))}"
                findings.append(("ERROR", "missing_body", message))
    if findings:
        return [], findings

    for entry in entries:
        for needed in needs(entry):
            if needed not in slugs:
                message = f"{entry['slug']} names {needed or '(empty)'}"
                findings.append(("ERROR", "unknown_slug", message))
    return entries, findings


def needs(entry: dict) -> list[str]:
    """Slugs that must have a number before this entry is created."""
    parent = [entry["parent"]] if "parent" in entry else []
    return parent + entry.get("blocked_by", []) + BODY_REF.findall(entry["body"] or "")


def creation_order(entries: list[dict]) -> tuple[list[dict], list[Finding]]:
    """Dependencies first, manifest order otherwise; a cycle is a finding."""
    by_slug = {entry["slug"]: entry for entry in entries}
    ordered: dict[str, dict] = {}

    def visit(slug: str, trail: list[str]) -> list[str] | None:
        if slug in ordered:
            return None
        if slug in trail:
            return [*trail[trail.index(slug) :], slug]
        for needed in needs(by_slug[slug]):
            cycle = visit(needed, [*trail, slug])
            if cycle:
                return cycle
        ordered[slug] = by_slug[slug]
        return None

    for slug in by_slug:
        cycle = visit(slug, [])
        if cycle:
            message = f"{' -> '.join(cycle)} (parent, blocked_by or a body reference)"
            return [], [("ERROR", "cycle", message)]
    return list(ordered.values()), []


# --- GitHub -----------------------------------------------------------------


def gh(*args: str, payload: dict | None = None) -> list[Any]:
    """Run gh and return the JSON documents it prints (one per page)."""
    try:
        result = subprocess.run(
            ["gh", *args],
            input=json.dumps(payload) if payload is not None else "",
            capture_output=True,
            text=True,
            check=False,
        )
    except OSError as err:
        raise GhError(one_line(str(err)), transient=False) from err
    if result.returncode != 0:
        text = f"{result.stderr} {result.stdout}"
        http = re.search(r"HTTP (\d{3})", result.stderr)
        code = int(http.group(1)) if http else 0
        transient = code in (0, 429) or code >= 500 or "rate limit" in text.lower()
        raise GhError(one_line(text), transient)
    documents, rest = [], result.stdout.strip()
    try:
        while rest:
            document, end = json.JSONDecoder().raw_decode(rest)
            documents.append(document)
            rest = rest[end:].lstrip()
    except ValueError as err:
        raise GhError("gh printed no readable JSON", transient=True) from err
    if not documents:
        raise GhError("gh printed nothing", transient=True)
    return documents


def gh_list(path: str) -> list[dict]:
    return [row for page in gh("api", "--paginate", path) for row in page]


def match_title(title: str, issues: list[dict]) -> dict | None:
    """The oldest of `issues` with this title."""
    same = [row for row in issues if title_key(row["title"]) == title_key(title)]
    return min(same, key=lambda row: row["number"]) if same else None


class Tree:
    """The repository side: numbers and ids by slug, and paced writes."""

    def __init__(
        self, repo: str, map_file: Path, slugs: list[str], opts: argparse.Namespace
    ) -> None:
        self.repo = repo
        self.map_file = map_file
        self.slugs = slugs  # identifies the manifest in the map
        self.opts = opts
        self.issues: dict[str, dict] = {}  # slug -> {"number", "id", "title"}
        self.linked: dict[str, set[int]] = {}  # endpoint -> ids already there
        self.wrote = False

    def label(self, slug: str) -> str:
        issue = self.issues.get(slug)
        return f"{slug}(#{issue['number']})" if issue else slug

    def add(self, slug: str, issue: dict) -> None:
        title = " ".join(issue["title"].split())
        self.issues[slug] = {**{k: issue[k] for k in ("number", "id")}, "title": title}

    def save_map(self) -> None:
        issues = {
            slug: {"number": issue["number"], "title": issue["title"]}
            for slug, issue in self.issues.items()
        }
        saved = {"repo": self.repo, "manifest_slugs": self.slugs, "issues": issues}
        text = json.dumps(saved, indent=2) + "\n"
        partial = self.map_file.with_name(self.map_file.name + ".partial")
        partial.write_text(text, encoding="utf-8")
        os.replace(partial, self.map_file)

    def map_severity(self) -> str:
        return "WARN" if self.opts.accept_map else "ERROR"

    def open_issues(self, recent_only: bool = False) -> list[dict]:
        path = f"repos/{self.repo}/issues?state=open&per_page=100"
        rows = gh("api", path)[0] if recent_only else gh_list(path)
        return [row for row in rows if "pull_request" not in row]

    def write(
        self, path: str, payload: dict, pace: float, landed: Callable[[], Any]
    ) -> Any:
        """POST, retrying transient failures unless the last attempt landed."""
        if self.wrote:
            time.sleep(pace)
        self.wrote = True
        attempt = 1
        while True:
            try:
                found = landed() if attempt > 1 else None
                post = ("api", path, "--method", "POST", "--input", "-")
                return found or gh(*post, payload=payload)[0]
            except GhError as err:
                if not err.transient or attempt >= self.opts.max_attempts:
                    raise
            attempt += 1
            time.sleep(self.opts.backoff_seconds)

    def create(self, entry: dict) -> dict:
        """Create one issue and save its number; returns GitHub's record."""

        def number_of(ref: re.Match[str]) -> str:
            return f"#{self.issues[ref.group(1)]['number']}"

        def landed() -> dict | None:
            return match_title(entry["title"], self.open_issues(recent_only=True))

        optional = {key: entry[key] for key in ("labels", "type") if entry.get(key)}
        body = BODY_REF.sub(number_of, entry["body"])
        payload = {"title": entry["title"], "body": body, **optional}
        path = f"repos/{self.repo}/issues"
        issue = self.write(path, payload, self.opts.pace_seconds, landed)
        self.add(entry["slug"], issue)
        self.save_map()
        return issue

    def link(self, target: str, endpoint: str, id_field: str, other: str) -> bool:
        """Put `other` on `target`'s endpoint; False when it is there already."""
        if target not in self.issues or other not in self.issues:
            return True  # dry run: one side does not exist yet
        number = self.issues[target]["number"]
        path = f"repos/{self.repo}/issues/{number}/{endpoint}"
        other_id = self.issues[other]["id"]

        def present() -> set[int]:
            return {row["id"] for row in gh_list(f"{path}?per_page=100")}

        if path not in self.linked:
            self.linked[path] = present()
        if other_id in self.linked[path]:
            return False
        if self.opts.apply:
            payload = {id_field: other_id}
            pace = self.opts.link_pace_seconds
            self.write(path, payload, pace, lambda: other_id in present())
        self.linked[path].add(other_id)
        return True


def read_map(tree: Tree) -> tuple[dict[str, dict], list[Finding]]:
    """Number and title by slug; empty when the map cannot be used at all."""
    path = tree.map_file
    if not path.exists():
        return {}, []
    try:
        saved = json.loads(path.read_text(encoding="utf-8"))
        saved_repo, saved_slugs = str(saved["repo"]), set(saved["manifest_slugs"])
        mapped = {
            slug: {"number": int(row["number"]), "title": str(row["title"])}
            for slug, row in saved["issues"].items()
        }
    except (OSError, ValueError, KeyError, TypeError, AttributeError) as err:
        message = f"{path}: {type(err).__name__} {one_line(str(err))}"
        return {}, [("ERROR", "bad_map", message)]
    if saved_repo.casefold() != tree.repo.casefold():
        message = f"{path} was written for {saved_repo}, not {tree.repo}"
        return {}, [("ERROR", "map_repo_mismatch", message)]
    other = sorted(saved_slugs ^ set(tree.slugs))
    if mapped and other:
        message = f"{path} was written for other slugs ({', '.join(other)})"
        return mapped, [(tree.map_severity(), "map_manifest_mismatch", message)]
    return mapped, []


def mapped_problems(tree: Tree, entry: dict, saved: dict, issue: dict) -> list[Finding]:
    """Where the manifest, the map and GitHub disagree about one mapped issue."""
    slug, number, title = entry["slug"], saved["number"], one_line(issue["title"])
    # A transferred issue answers from its new repository, and can have the same number there.
    home = str(issue.get("repository_url") or "").rpartition("/repos/")[2]
    if issue["number"] != number or (home and home.casefold() != tree.repo.casefold()):
        message = f"{slug}: #{number} is no longer in {tree.repo}"
        return [("ERROR", "map_issue_moved", message)]
    findings: list[Finding] = []
    titles = (entry["title"], saved["title"], issue["title"])
    if len({title_key(text) for text in titles}) > 1:
        message = (
            f"{slug}: the manifest says '{entry['title']}', but #{number} is "
            f"'{title}' on GitHub and '{saved['title']}' in the map"
        )
        findings.append((tree.map_severity(), "map_title_mismatch", message))
    if issue["state"] != "open":
        message = f"{slug}: #{number} '{title}' is {issue['state']}"
        findings.append((tree.map_severity(), "map_issue_closed", message))
    return findings


def resolve_existing(
    tree: Tree, entries: list[dict]
) -> tuple[dict[str, str], list[Finding]]:
    """Find the issues that exist already; returns slug -> resume or reuse."""
    mapped, findings = read_map(tree)
    if findings and not mapped:
        return {}, findings
    open_issues = tree.open_issues()
    by_number = {row["number"]: row for row in open_issues}
    known: dict[str, str] = {}
    slug_of: dict[int, str] = {}
    for entry in entries:
        slug = entry["slug"]
        if slug in mapped:
            number = mapped[slug]["number"]
            path = f"repos/{tree.repo}/issues/{number}"
            issue = by_number.get(number) or gh("api", path)[0]
            findings += mapped_problems(tree, entry, mapped[slug], issue)
            known[slug] = "resume"
        else:
            issue = match_title(entry["title"], open_issues)
            if not issue:
                if entry["body"] is None:
                    message = f"{slug}: no body_file, and no open issue has its title"
                    findings.append(("ERROR", "no_match", message))
                continue
            known[slug] = "reuse"
        first = slug_of.setdefault(issue["number"], slug)
        if first != slug:
            message = f"{first} and {slug} are both #{issue['number']}"
            findings.append(("ERROR", "duplicate_issue", message))
        tree.add(slug, issue)

    new = [entry for entry in entries if entry["slug"] not in known]
    wanted = {label for entry in new for label in entry.get("labels", [])}
    if wanted:
        rows = gh_list(f"repos/{tree.repo}/labels?per_page=100")
        existing = {row["name"].casefold() for row in rows}
        findings += [
            ("ERROR", "unknown_label", f"{label} is not a label of {tree.repo}")
            for label in sorted(wanted)
            if label.casefold() not in existing
        ]
    return known, findings


# --- Main -------------------------------------------------------------------


def links_of(tree: Tree, entry: dict) -> list[tuple[str, tuple[str, str, str, str]]]:
    """This entry's links, as (printed row, arguments of Tree.link)."""
    slug = entry["slug"]
    links = []
    if "parent" in entry:
        parent = entry["parent"]
        row = f"sub_issue PARENT={tree.label(parent)} CHILD={tree.label(slug)}"
        links.append((row, (parent, "sub_issues", "sub_issue_id", slug)))
    for blocker in dict.fromkeys(entry.get("blocked_by", [])):
        row = f"blocked_by ISSUE={tree.label(slug)} BLOCKER={tree.label(blocker)}"
        links.append((row, (slug, "dependencies/blocked_by", "issue_id", blocker)))
    return links


def file_tree(
    tree: Tree, entries: list[dict], known: dict[str, str], counts: dict[str, int]
) -> list[Finding]:
    """Create and link in order; a dry run only prints the steps."""
    findings: list[Finding] = []
    for done, entry in enumerate(entries):
        slug, detail = entry["slug"], ""
        title = tree.issues.get(slug, entry)["title"]
        action = known.get(slug, "create")
        if action == "create":
            wanted_type = entry.get("type", "")
            if tree.opts.apply:
                try:
                    issue = tree.create(entry)
                except GhError as err:
                    counts["PENDING_COUNT"] = len(entries) - done
                    message = f"{slug}: {err}; run again to resume"
                    return [*findings, ("ERROR", "create_failed", message)]
                except OSError as err:
                    counts["CREATE_COUNT"] += 1
                    counts["PENDING_COUNT"] = len(entries) - done - 1
                    message = (
                        f"{tree.label(slug)} was created, but the map was not saved:"
                        f" {one_line(str(err))}; run again to reuse it by title"
                    )
                    return [*findings, ("ERROR", "map_not_writable", message)]
                if wanted_type and not issue.get("type"):
                    message = f"{tree.label(slug)}: GitHub dropped type {wanted_type}"
                    findings.append(("WARN", "type_not_set", message))
            labels = ",".join(entry.get("labels", []))
            detail = f" TYPE={wanted_type} LABELS={labels} BODY={entry['body_path']}"
        counts[f"{action.upper()}_COUNT"] += 1
        step = f"ACTION={action} SLUG={tree.label(slug)}{detail}"
        print(f"  - {step} TITLE={title}", flush=True)

        for row, link in links_of(tree, entry):
            try:
                added = tree.link(*link)
            except GhError as err:
                findings.append(("ERROR", "link_failed", f"{row}: {err}"))
                continue
            counts["LINK_COUNT" if added else "EXISTING_LINK_COUNT"] += 1
            if added:
                print(f"  - ACTION={row}", flush=True)
    return findings


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    add = parser.add_argument
    add("manifest", type=Path)
    add("--apply", action="store_true", help="create and link (default: dry run)")
    add("--repo", help="owner/name (default: the current repository)")
    add("--map", type=Path, help="slug-to-number file to write and resume from")
    add("--accept-map", action="store_true", help="resume from a map that differs")
    add("--pace-seconds", type=float, default=70, help="wait between creates")
    add("--link-pace-seconds", type=float, default=2, help="wait before a link")
    add("--backoff-seconds", type=float, default=130, help="wait before a retry")
    add("--max-attempts", type=int, default=4, help="attempts per write")
    return parser.parse_args()


def main() -> NoReturn:
    opts = parse_args()
    map_file = opts.map or opts.manifest.with_suffix(".issues.json")
    print("=== ISSUE TREE ===")
    print(f"DRY_RUN={'false' if opts.apply else 'true'}")

    entries, findings = load_manifest(opts.manifest)
    if not findings:
        entries, findings = creation_order(entries)
    if findings:
        finish({}, findings)

    try:
        repo = opts.repo
        if not repo:
            repo = gh("repo", "view", "--json", "nameWithOwner")[0]["nameWithOwner"]
        print(f"REPO={repo}")
        print(f"MAP={map_file}")
        slugs = sorted(entry["slug"] for entry in entries)
        tree = Tree(repo, map_file, slugs, opts)
        known, findings = resolve_existing(tree, entries)
        stop = any(severity == "ERROR" for severity, _, _ in findings)
        if opts.apply and not stop:
            tree.save_map()  # an unwritable map fails before the first create
    except GhError as err:
        stop, findings = True, [("ERROR", "read_failed", str(err))]
    except OSError as err:
        stop, findings = True, [("ERROR", "map_not_writable", one_line(str(err)))]
    if stop:
        finish({}, findings)

    counts = {f"{action}_COUNT": 0 for action in ("CREATE", "REUSE", "RESUME")}
    counts.update(LINK_COUNT=0, EXISTING_LINK_COUNT=0)
    print("STEPS:", flush=True)
    findings += file_tree(tree, entries, known, counts)
    finish(counts, findings)


if __name__ == "__main__":
    main()
