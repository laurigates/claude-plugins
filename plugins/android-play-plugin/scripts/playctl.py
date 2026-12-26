#!/usr/bin/env python3
# /// script
# requires-python = ">=3.11"
# dependencies = ["google-auth>=2.30", "requests>=2.32"]
# ///
"""playctl: keep a Google Play app's store presence in its git repository.

The repository is the source of truth. `play.toml` names the package, the
contact details and the release defaults; the listing text and graphics live in
the fastlane `metadata/android/<lang>/` layout. playctl compares that against
the Play Console and pushes the difference, uploads release bundles with notes
rendered from the release-please CHANGELOG, and promotes releases between
tracks.

  validate   offline lint of play.toml, listing limits and image sizes
  whatsnew   render release notes for a version from CHANGELOG.md
  diff       repo vs Play Console (read-only; --exit-code for CI drift checks)
  push       make the Play Console match the repo (details, listings, images)
  pull       import listing text from the Play Console into the repo
  upload     upload an AAB (+ R8 mapping) to a track with release notes
  promote    copy the latest release of one track to another
  status     tracks, review state, policy deadlines, privacy policy reachability
  access     Play Console users and permissions for this app, from play.toml

Credentials, first match wins: GOOGLE_PLAY_SERVICE_ACCOUNT_JSON (key JSON in
the environment), --key-file / PLAY_KEY_FILE, then Application Default
Credentials (workload identity federation in CI, `gcloud auth
application-default login` locally). google-auth is imported only when a
command talks to Play, so validate, whatsnew and every --dry-run plan that needs
no read run under a bare python3.

Output is `=== PLAYCTL <COMMAND> ===` / KEY=VALUE / STATUS=OK|WARN|ERROR.
Exit codes: 0 ok (and WARN), 1 error, 2 configuration or credential error.
"""

from __future__ import annotations

import argparse
import dataclasses
import datetime as dt
import hashlib
import html
import json
import os
import re
import struct
import sys
import urllib.error
import urllib.parse
import urllib.request
from html.parser import HTMLParser
from pathlib import Path
from typing import Any, Protocol, Self

import tomllib

API_ROOT = "https://androidpublisher.googleapis.com/androidpublisher/v3"
API = f"{API_ROOT}/applications"
UPLOAD_API = (
    "https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications"
)
SCOPE = "https://www.googleapis.com/auth/androidpublisher"
DEADLINES_URL = (
    "https://support.google.com/googleplay/android-developer/table/12921780?hl=en-GB"
)

# Play Console limits, in characters.
LIMITS = {
    "title": 30,
    "short_description": 80,
    "full_description": 4000,
    "whatsnew": 500,
}
TEXT_FILES = {
    "title": "title",
    "short_description": "shortDescription",
    "full_description": "fullDescription",
    "video": "video",
}
DETAIL_KEYS = {
    "default_language": "defaultLanguage",
    "contact_email": "contactEmail",
    "contact_website": "contactWebsite",
    "contact_phone": "contactPhone",
}
# imageType -> (fastlane path relative to images/, is a directory, exact size or None, min, max count)
IMAGE_TYPES: dict[str, tuple[str, bool, tuple[int, int] | None, int, int]] = {
    "icon": ("icon.png", False, (512, 512), 1, 1),
    "featureGraphic": ("featureGraphic.png", False, (1024, 500), 1, 1),
    "promoGraphic": ("promoGraphic.png", False, (180, 120), 0, 1),
    "tvBanner": ("tvBanner.png", False, (1280, 720), 0, 1),
    "phoneScreenshots": ("phoneScreenshots", True, None, 2, 8),
    "sevenInchScreenshots": ("sevenInchScreenshots", True, None, 0, 8),
    "tenInchScreenshots": ("tenInchScreenshots", True, None, 0, 8),
    "tvScreenshots": ("tvScreenshots", True, None, 0, 8),
    "wearScreenshots": ("wearScreenshots", True, None, 0, 8),
}
REQUIRED_IMAGES = ("icon", "featureGraphic", "phoneScreenshots")
DEFAULT_EXCLUDE_SCOPES = (
    "build",
    "ci",
    "deps",
    "release",
    "play-store",
    "docs",
    "test",
    "chore",
)
SECTION_LABELS = {
    "Features": "New:",
    "Bug Fixes": "Fixes:",
    "Performance Improvements": "Faster:",
}
FALLBACK_NOTES = "Bug fixes and improvements."
MORE_LINE = "• …and more"
# A new release can only be sent as these; staged rollouts go through promote.
UPLOAD_STATUSES = ("completed", "draft")
CONSOLE_ONLY_CHECKS = [
    "Dashboard 'Finish setting up your app' checklist",
    "Policy status / policy issues",
    "App content declarations (Target audience, Ads, Content rating); Data safety is pushable",
    "Closed-test production-access criteria (12 opted-in testers for 14 days, personal accounts)",
    "Inbox messages and policy emails",
    "Store settings category and tags (no API)",
]
ACCOUNT_WIDE_POLICIES = ("Play Console requirements", "Target API level")
# grants.appLevelPermissions values (CAN_ACCESS_APP is deprecated by Google).
APP_PERMISSIONS = frozenset(
    {
        "CAN_VIEW_FINANCIAL_DATA",
        "CAN_MANAGE_PERMISSIONS",
        "CAN_REPLY_TO_REVIEWS",
        "CAN_MANAGE_PUBLIC_APKS",
        "CAN_MANAGE_TRACK_APKS",
        "CAN_MANAGE_TRACK_USERS",
        "CAN_MANAGE_PUBLIC_LISTING",
        "CAN_MANAGE_DRAFT_APPS",
        "CAN_MANAGE_ORDERS",
        "CAN_MANAGE_APP_CONTENT",
        "CAN_VIEW_NON_FINANCIAL_DATA",
        "CAN_VIEW_APP_QUALITY",
        "CAN_MANAGE_DEEPLINKS",
    }
)
# Tester opt-in links. Internal testing has its own per-track id that only the
# Console shows (Testers tab, Copy link); apps/testing/<package> is the link for
# closed and open tracks and does not work for internal testing.
INTERNAL_OPTIN_RE = re.compile(r"https://play\.google\.com/apps/internaltest/\d+")


class ConfigError(Exception):
    pass


class PlayError(Exception):
    pass


class CredentialError(PlayError):
    """No usable credentials, or Google refused them. Exits 2."""


# --- configuration ----------------------------------------------------------


@dataclasses.dataclass
class Config:
    root: Path
    package: str
    metadata_dir: Path
    details: dict[str, str]
    changelog: Path
    manifest: Path | None
    track: str
    status: str
    bundle: Path | None
    mapping: Path | None
    exclude_scopes: set[str]
    # [testing.<track>]: groups (Google Groups, synced by push), optin_url
    testing: dict[str, dict] = dataclasses.field(default_factory=dict)
    developer_id: str | None = None
    # [[access]]: email, permissions (synced by `access --apply`)
    access: list[dict] = dataclasses.field(default_factory=list)
    privacy_policy_url: str | None = None

    @property
    def default_language(self) -> str:
        return self.details.get("default_language", "en-US")


def find_config(start: Path) -> Path | None:
    for d in [start.resolve(), *start.resolve().parents]:
        if (d / "play.toml").is_file():
            return d / "play.toml"
    return None


def load_config(path: Path) -> Config:
    if not path.is_file():
        raise ConfigError(f"no config at {path}")
    data = tomllib.loads(path.read_text())
    root = path.parent
    package = data.get("package")
    if not package:
        raise ConfigError(f"{path}: 'package' is required")
    details = {
        k: str(v) for k, v in data.get("details", {}).items() if k in DETAIL_KEYS
    }
    unknown = set(data.get("details", {})) - set(DETAIL_KEYS)
    if unknown:
        raise ConfigError(f"{path}: unknown [details] keys {sorted(unknown)}")
    rel = data.get("release", {})
    notes = data.get("whatsnew", {})

    def opt(value: str | None) -> Path | None:
        return root / value if value else None

    return Config(
        root=root,
        package=package,
        metadata_dir=root / data.get("metadata_dir", "fastlane/metadata/android"),
        details=details,
        changelog=root / data.get("changelog", "CHANGELOG.md"),
        manifest=opt(data.get("manifest")),
        track=rel.get("track", "internal"),
        status=rel.get("status", "completed"),
        bundle=opt(rel.get("bundle")),
        mapping=opt(rel.get("mapping")),
        exclude_scopes=set(notes.get("exclude_scopes", DEFAULT_EXCLUDE_SCOPES)),
        testing={str(k): dict(v) for k, v in data.get("testing", {}).items()},
        developer_id=(
            str(data["account"]["developer_id"])
            if data.get("account", {}).get("developer_id")
            else None
        ),
        access=list(data.get("access", [])),
        privacy_policy_url=data.get("policy", {}).get("privacy_policy_url"),
    )


# --- repo state -------------------------------------------------------------


def listing_languages(cfg: Config) -> list[str]:
    if not cfg.metadata_dir.is_dir():
        return []
    return sorted(
        p.name
        for p in cfg.metadata_dir.iterdir()
        if p.is_dir() and (p / "title.txt").exists()
    )


def read_listing(cfg: Config, lang: str) -> dict[str, str]:
    out = {"language": lang}
    for fname, key in TEXT_FILES.items():
        f = cfg.metadata_dir / lang / f"{fname}.txt"
        if f.exists():
            out[key] = f.read_text().strip()
    return out


def image_files(cfg: Config, lang: str) -> dict[str, list[Path]]:
    base = cfg.metadata_dir / lang / "images"
    out: dict[str, list[Path]] = {}
    for kind, (rel, is_dir, *_rest) in IMAGE_TYPES.items():
        p = base / rel
        if is_dir and p.is_dir():
            files = sorted(
                (
                    f
                    for f in p.iterdir()
                    if f.suffix.lower() in (".png", ".jpg", ".jpeg")
                ),
                key=_natural,
            )
            if files:
                out[kind] = files
        elif not is_dir and p.is_file():
            out[kind] = [p]
    return out


def _natural(p: Path) -> list:
    return [int(t) if t.isdigit() else t for t in re.split(r"(\d+)", p.name)]


def png_size(data: bytes) -> tuple[int, int] | None:
    if data[:8] != b"\x89PNG\r\n\x1a\n" or data[12:16] != b"IHDR":
        return None
    return struct.unpack(">II", data[16:24])


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


# --- release notes ----------------------------------------------------------

_VERSION_RE = re.compile(r"^##\s+\[?v?(?P<v>\d+\.\d+\.\d+[^\]\s]*)\]?")
_LINK_RE = re.compile(r"\[([^\]]*)\]\([^)]*\)")


def changelog_sections(text: str) -> dict[str, str]:
    """Version -> body, in file order (latest first in release-please files)."""
    out: dict[str, str] = {}
    current, buf = None, []
    for line in text.splitlines():
        m = _VERSION_RE.match(line)
        if m:
            if current:
                out[current] = "\n".join(buf)
            current, buf = m.group("v"), []
        elif current:
            buf.append(line)
    if current:
        out[current] = "\n".join(buf)
    return out


def _entry_text(line: str) -> tuple[str | None, str]:
    body = re.sub(r"^\s*[*-]\s+", "", line).strip()
    scope = None
    m = re.match(r"\*\*([^*:]+):\*\*\s*(.*)", body)
    if m:
        scope, body = m.group(1).strip(), m.group(2)
    # release-please's ", closes [#N](...)" suffix; the word alone stays
    body = re.sub(r",?\s*\bcloses\s+\[#.*$", "", body, flags=re.IGNORECASE)
    body = re.sub(
        r"\s*\(\[[^\]]*\]\([^)]*\)\)", "", body
    )  # ([#145](...)) and ([4d37a4c](...))
    body = _LINK_RE.sub(r"\1", body).strip().rstrip(".")
    return scope, body[:1].upper() + body[1:]


def render_whatsnew(
    changelog: str, version: str | None, *, exclude_scopes: set[str]
) -> str:
    sections = changelog_sections(changelog)
    if not sections:
        raise KeyError("no versions in changelog")
    version = version or next(iter(sections))
    body = sections[version]  # KeyError for an unknown version
    groups: dict[str, list[str]] = {}
    heading = None
    for line in body.splitlines():
        if line.startswith("### "):
            heading = SECTION_LABELS.get(line[4:].strip())
        elif heading and re.match(r"^\s*[*-]\s", line):
            scope, text = _entry_text(line)
            if scope not in exclude_scopes and text:
                groups.setdefault(heading, []).append(f"• {text}")
    if not groups:
        return FALLBACK_NOTES
    lines: list[str] = []
    for label in SECTION_LABELS.values():
        if label in groups:
            lines += [label, *groups[label]]
    limit = LIMITS["whatsnew"]
    if len("\n".join(lines)) <= limit:
        return "\n".join(lines)
    out: list[str] = []
    for i, line in enumerate(lines):
        candidate = "\n".join([*out, line])
        rest_fits = i == len(lines) - 1 or len(candidate) + 1 + len(MORE_LINE) <= limit
        if len(candidate) <= limit and rest_fits:
            out.append(line)
        else:
            while out and len("\n".join([*out, MORE_LINE])) > limit:
                out.pop()
            if out and out[-1].endswith(":"):
                out.pop()
            out.append(MORE_LINE)
            break
    return "\n".join(out)


# --- validation -------------------------------------------------------------


def validate(cfg: Config) -> list[dict]:
    issues: list[dict] = []

    def add(kind: str, msg: str, severity: str = "ERROR") -> None:
        issues.append({"severity": severity, "type": kind, "msg": msg})

    langs = listing_languages(cfg)
    if cfg.default_language not in langs:
        add(
            "missing_default_listing",
            f"{cfg.metadata_dir.name}/{cfg.default_language}/title.txt not found",
        )
    for lang in langs:
        listing = read_listing(cfg, lang)
        for fname, key in TEXT_FILES.items():
            limit = LIMITS.get(fname)
            if limit and len(listing.get(key, "")) > limit:
                add(
                    f"{fname}_too_long",
                    f"{lang}: {len(listing[key])} > {limit} characters",
                )
            if fname in (
                "title",
                "short_description",
                "full_description",
            ) and not listing.get(key):
                add(f"{fname}_missing", f"{lang}: {fname}.txt is empty or missing")
        images = image_files(cfg, lang)
        for kind, files in images.items():
            _rel, _is_dir, size, _lo, hi = IMAGE_TYPES[kind]
            if len(files) > hi:
                add("too_many_images", f"{lang}: {kind} has {len(files)} > {hi}")
            for f in files:
                got = png_size(f.read_bytes()) if f.suffix.lower() == ".png" else None
                if size and got and got != size:
                    add(
                        "image_size",
                        f"{lang}: {f.name} is {got[0]}x{got[1]}, {kind} needs {size[0]}x{size[1]}",
                    )
        if lang == cfg.default_language:
            for kind in REQUIRED_IMAGES:
                lo = IMAGE_TYPES[kind][3]
                n = len(images.get(kind, []))
                if n < lo:
                    kind_name = (
                        "too_few_screenshots"
                        if kind.endswith("Screenshots")
                        else "missing_image"
                    )
                    add(
                        kind_name,
                        f"{lang}: {kind} has {n}, needs at least {lo} to publish",
                        "WARN",
                    )
        notes = cfg.metadata_dir / lang / "changelogs"
        for f in sorted(notes.glob("*.txt")) if notes.is_dir() else []:
            if len(f.read_text().strip()) > LIMITS["whatsnew"]:
                add(
                    "whatsnew_too_long",
                    f"{lang}: changelogs/{f.name} > {LIMITS['whatsnew']} characters",
                )
    if cfg.status not in UPLOAD_STATUSES:
        add("bad_release_status", f"[release] status = {cfg.status!r}")
    for track, spec in cfg.testing.items():
        url = spec.get("optin_url")
        if url and not optin_url_ok(cfg.package, track, url):
            add(
                "bad_optin_url",
                f"[testing.{track}] optin_url {url!r}: {optin_hint(cfg.package, track)}",
            )
    if cfg.privacy_policy_url and not cfg.privacy_policy_url.startswith("https://"):
        add("bad_privacy_policy_url", f"{cfg.privacy_policy_url!r} is not https")
    if cfg.access and not cfg.developer_id:
        add("missing_developer_id", "[[access]] needs [account] developer_id")
    for entry in cfg.access:
        if not entry.get("email"):
            add("bad_access", f"[[access]] entry without email: {entry}")
        for perm in entry.get("permissions", []):
            if perm not in APP_PERMISSIONS:
                add("unknown_permission", f"{entry.get('email')}: {perm}")
    return issues


def _base_track(track: str) -> str:
    """'wear:internal' -> 'internal'. Form-factor tracks share the base rules."""
    return track.rsplit(":", 1)[-1]


def _is_internal(track: str) -> bool:
    """Internal testing on any form factor. Google's API docs call it 'qa'."""
    return _base_track(track) in ("internal", "qa")


def optin_url_ok(package: str, track: str, url: str) -> bool:
    if _is_internal(track):
        return bool(INTERNAL_OPTIN_RE.fullmatch(url))
    return url == f"https://play.google.com/apps/testing/{package}"


def optin_hint(package: str, track: str) -> str:
    if _is_internal(track):
        return "internal testing uses https://play.google.com/apps/internaltest/<id> (Testers tab, Copy link)"
    return f"closed/open testing uses https://play.google.com/apps/testing/{package}"


# --- Play API ---------------------------------------------------------------


class Transport(Protocol):
    def request(
        self,
        method: str,
        url: str,
        *,
        json_body: Any = None,
        data: bytes | None = None,
        content_type: str | None = None,
    ) -> dict: ...


class GoogleTransport:
    """AuthorizedSession wrapper. google-auth is imported here and nowhere else."""

    def __init__(self, key_file: str | None):
        # Credentials load on the first request, so a refusal surfaces inside
        # the command (status still writes its report) as CredentialError.
        self.key_file = key_file
        self._session = None

    @staticmethod
    def _credentials(key_file: str | None):
        raw = os.environ.get("GOOGLE_PLAY_SERVICE_ACCOUNT_JSON")
        try:
            info = json.loads(raw) if raw else None
        except ValueError as exc:
            raise CredentialError(
                f"GOOGLE_PLAY_SERVICE_ACCOUNT_JSON is not JSON: {exc}"
            ) from None
        import google.auth
        import google.auth.exceptions
        from google.oauth2 import service_account

        try:
            if info is not None:
                return service_account.Credentials.from_service_account_info(
                    info, scopes=[SCOPE]
                )
            key_file = key_file or os.environ.get("PLAY_KEY_FILE")
            if key_file:
                return service_account.Credentials.from_service_account_file(
                    key_file, scopes=[SCOPE]
                )
            creds, _ = google.auth.default(scopes=[SCOPE])
            return creds
        except (google.auth.exceptions.GoogleAuthError, ValueError, OSError) as exc:
            raise CredentialError(str(exc).splitlines()[0]) from None

    def request(self, method, url, *, json_body=None, data=None, content_type=None):
        if self._session is None:
            creds = self._credentials(self.key_file)
            from google.auth.transport.requests import AuthorizedSession

            self._session = AuthorizedSession(creds)
        import google.auth.exceptions
        import requests

        headers = {"Content-Type": content_type} if content_type else None
        try:
            resp = self._session.request(
                method, url, json=json_body, data=data, headers=headers, timeout=600
            )
        except google.auth.exceptions.GoogleAuthError as exc:
            raise CredentialError(str(exc).splitlines()[0]) from None
        except requests.RequestException as exc:
            raise PlayError(
                f"{method} {url.split('/applications/')[-1]}: {exc}"
            ) from None
        if not resp.ok:
            try:
                err = resp.json()["error"]
                msg = (
                    f"HTTP {err.get('code')} {err.get('status')}: {err.get('message')}"
                )
            except (ValueError, KeyError):
                msg = f"HTTP {resp.status_code}: {resp.text[:200]}"
            raise PlayError(f"{method} {url.split('/applications/')[-1]}: {msg}")
        return resp.json() if resp.content else {}


class Edit:
    """One Play edit. Deleted on exit unless commit() ran."""

    def __init__(self, transport: Transport, package: str):
        self.t, self.base, self.upload = (
            transport,
            f"{API}/{package}",
            f"{UPLOAD_API}/{package}",
        )
        self.id: str | None = None
        self.committed = False

    def __enter__(self) -> Self:
        self.id = self.t.request("POST", f"{self.base}/edits")["id"]
        return self

    def __exit__(self, *exc) -> None:
        if self.id and not self.committed:
            self.t.request("DELETE", f"{self.base}/edits/{self.id}")

    def url(self, path: str = "") -> str:
        return f"{self.base}/edits/{self.id}{path}"

    def get(self, path: str) -> dict:
        return self.t.request("GET", self.url(path))

    def put(self, path: str, body: dict) -> dict:
        return self.t.request("PUT", self.url(path), json_body=body)

    def patch(self, path: str, body: dict) -> dict:
        return self.t.request("PATCH", self.url(path), json_body=body)

    def delete(self, path: str) -> dict:
        return self.t.request("DELETE", self.url(path))

    def upload_file(self, path: str, data: bytes, content_type: str) -> dict:
        return self.t.request(
            "POST",
            f"{self.upload}/edits/{self.id}{path}?uploadType=media",
            data=data,
            content_type=content_type,
        )

    def commit(self) -> None:
        self.t.request("POST", self.url(":commit"))
        self.committed = True


def compute_drift(cfg: Config, edit: Edit) -> list[dict]:
    """Every difference between repo and console, as push actions."""
    drift: list[dict] = []
    remote_details = edit.get("/details")
    for key, api_key in DETAIL_KEYS.items():
        if key in cfg.details and remote_details.get(api_key, "") != cfg.details[key]:
            drift.append(
                {
                    "type": "details",
                    "key": api_key,
                    "repo": cfg.details[key],
                    "console": remote_details.get(api_key, ""),
                }
            )
    remote_listings = {
        lst["language"]: lst for lst in edit.get("/listings").get("listings", [])
    }
    for lang in listing_languages(cfg):
        local = read_listing(cfg, lang)
        remote = remote_listings.get(lang, {})
        for api_key in TEXT_FILES.values():
            if api_key in local and remote.get(api_key, "").strip() != local[api_key]:
                drift.append(
                    {
                        "type": "listing",
                        "key": f"{lang}.{api_key}",
                        "lang": lang,
                        "repo": local[api_key],
                        "console": remote.get(api_key, ""),
                    }
                )
        for kind, files in image_files(cfg, lang).items():
            local_hashes = [sha256(f) for f in files]
            remote_hashes = [
                img.get("sha256")
                for img in edit.get(f"/listings/{lang}/{kind}").get("images", [])
            ]
            if local_hashes != remote_hashes:
                drift.append(
                    {
                        "type": "images",
                        "key": f"{lang}.{kind}",
                        "lang": lang,
                        "kind": kind,
                        "files": files,
                        "repo": f"{len(files)} file(s)",
                        "console": f"{len(remote_hashes)} image(s)",
                    }
                )
    for track, spec in sorted(cfg.testing.items()):
        if "groups" not in spec:
            continue
        want = sorted(spec["groups"])
        have = sorted(edit.get(f"/testers/{track}").get("googleGroups", []))
        if want != have:
            drift.append(
                {
                    "type": "testers",
                    "key": track,
                    "track": track,
                    "groups": want,
                    "repo": ",".join(want),
                    "console": ",".join(have),
                }
            )
    for lang in sorted(set(remote_listings) - set(listing_languages(cfg))):
        drift.append(
            {
                "type": "listing_only_in_console",
                "key": lang,
                "repo": "",
                "console": "listing",
                "severity": "INFO",
            }
        )
    return drift


def apply_drift(cfg: Config, edit: Edit, drift: list[dict]) -> int:
    changes = 0
    details = {d["key"]: d["repo"] for d in drift if d["type"] == "details"}
    if details:
        edit.patch("/details", details)
        changes += 1
    for lang in sorted({d["lang"] for d in drift if d["type"] == "listing"}):
        # PATCH only what drifted: a PUT replaces the listing and would clear
        # fields the repo does not manage (no video.txt means hands off video).
        body = {
            d["key"].split(".", 1)[1]: d["repo"]
            for d in drift
            if d["type"] == "listing" and d["lang"] == lang
        }
        edit.patch(f"/listings/{lang}", body)
        changes += 1
    for d in drift:
        if d["type"] != "images":
            continue
        edit.delete(f"/listings/{d['lang']}/{d['kind']}")
        for f in d["files"]:
            ctype = "image/png" if f.suffix.lower() == ".png" else "image/jpeg"
            edit.upload_file(
                f"/listings/{d['lang']}/{d['kind']}", f.read_bytes(), ctype
            )
        changes += 1
    for d in drift:
        if d["type"] == "testers":
            edit.put(f"/testers/{d['track']}", {"googleGroups": d["groups"]})
            changes += 1
    return changes


# --- policy deadlines (status) ----------------------------------------------


class DeadlineTableParser(HTMLParser):
    """Collect each <tr data-category> row of the deadlines table as cell texts."""

    def __init__(self) -> None:
        super().__init__()
        self.rows: list[dict] = []
        self._row: dict | None = None
        self._cell: list[str] | None = None
        self._in_strong = False

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag == "tr" and "data-category" in a:
            self._row = {"cells": [], "title": ""}
        elif self._row is not None and tag == "td":
            self._cell = []
        elif self._cell is not None and tag in ("div", "br", "li"):
            self._cell.append("\n")
        if tag == "strong":
            self._in_strong = True

    def handle_endtag(self, tag):
        if tag == "strong":
            self._in_strong = False
        elif tag == "td" and self._row is not None and self._cell is not None:
            self._row["cells"].append(
                re.sub(r"[ \t]+", " ", "".join(self._cell)).strip()
            )
            self._cell = None
        elif tag == "tr" and self._row is not None:
            self.rows.append(self._row)
            self._row = None

    def handle_data(self, data):
        if self._cell is not None:
            self._cell.append(data)
            if self._in_strong and self._row is not None and not self._row["title"]:
                self._row["title"] = data.strip()


def declared_permissions(manifest: Path | None) -> list[str]:
    text = manifest.read_text() if manifest and manifest.exists() else ""
    return re.findall(
        r'uses-permission\s+android:name="android\.permission\.([A-Z_]+)"', text
    )


def _permission_subject(permission: str) -> str:
    return re.sub(
        r"^((READ|WRITE|ACCESS|FINE|COARSE|POST|RECEIVE|SEND|MANAGE|BIND)_)+",
        "",
        permission,
    )


def parse_deadlines(page: str, today: dt.date, permissions: list[str]) -> list[dict]:
    parser = DeadlineTableParser()
    parser.feed(page)
    out = []
    for row in parser.rows:
        if len(row["cells"]) < 2 or not re.fullmatch(
            r"\d{4}-\d{2}-\d{2}", row["cells"][0]
        ):
            continue
        deadline = dt.date.fromisoformat(row["cells"][0])
        body = html.unescape(row["cells"][1])
        haystack = body.upper().replace(" ", "_")
        out.append(
            {
                "deadline": deadline.isoformat(),
                "days_left": (deadline - today).days,
                "policy": row["title"],
                "mentions_declared_permission": sorted(
                    p
                    for p in permissions
                    if re.search(
                        rf"(?<![A-Z]){_permission_subject(p)}(?![A-Z])", haystack
                    )
                ),
                "account_wide": any(
                    n.lower() in row["title"].lower() for n in ACCOUNT_WIDE_POLICIES
                ),
            }
        )
    return sorted(out, key=lambda d: d["deadline"])


def collect_tracks(
    edit: Edit, transport: Transport, package: str
) -> tuple[list[dict], list[str]]:
    tracks = edit.get("/tracks").get("tracks", [])
    lifecycle, warnings = {}, []
    for t in tracks:
        if not t.get("releases"):
            continue
        try:
            rels = transport.request(
                "GET", f"{API}/{package}/tracks/{t['track']}/releases"
            ).get("releases", [])
            for r in rels:
                lifecycle[(t["track"], r.get("releaseName"))] = r.get(
                    "releaseLifecycleState"
                )
        except PlayError as exc:  # tight per-app quota on releases.list
            warnings.append(f"{t['track']}: lifecycle state unavailable ({exc})")
    return [
        {
            "track": t["track"],
            "releases": [
                {
                    "name": r.get("name"),
                    "status": r.get("status"),
                    "state": lifecycle.get((t["track"], r.get("name"))),
                    "version_codes": r.get("versionCodes", []),
                    "user_fraction": r.get("userFraction"),
                }
                for r in t.get("releases", [])
            ],
        }
        for t in tracks
    ], warnings


def http_status(url: str) -> int | None:
    """HTTP status of a GET, None when the host is unreachable."""
    req = urllib.request.Request(url, headers={"User-Agent": "playctl"})
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            return resp.status
    except urllib.error.HTTPError as exc:
        return exc.code
    except OSError:
        return None


def status_findings(
    play: dict | None, deadlines: list[dict], privacy: dict | None = None
) -> list[dict]:
    found = []
    if privacy and privacy["http_status"] != 200:
        found.append(
            {
                "severity": "action",
                "message": f"Privacy policy {privacy['url']} returned {privacy['http_status'] or 'no response'}",
            }
        )
    if play:
        tracks = {t["track"]: t for t in play["tracks"]}
        if not any(not _is_internal(t) and tracks[t]["releases"] for t in tracks):
            found.append(
                {
                    "severity": "action",
                    "message": "No closed-testing release; production access needs a closed test",
                }
            )
        for t in play["tracks"]:
            for r in t["releases"]:
                if r["state"] in (
                    "RELEASE_LIFECYCLE_STATE_NOT_APPROVED",
                    "RELEASE_LIFECYCLE_STATE_NOT_SENT_FOR_REVIEW",
                ):
                    found.append(
                        {
                            "severity": "action",
                            "message": f"{t['track']}: {r['name']} is {r['state']}",
                        }
                    )
        for d in play.get("drift", []):
            found.append(
                {
                    "severity": "drift",
                    "message": f"{d['type']} {d['key']} differs from the repo",
                }
            )
    for d in deadlines:
        if d["days_left"] < 0:
            continue
        if d["mentions_declared_permission"]:
            found.append(
                {
                    "severity": "action",
                    "message": f"{d['deadline']} {d['policy']}: mentions {d['mentions_declared_permission']}",
                }
            )
        elif d["account_wide"]:
            found.append(
                {
                    "severity": "review",
                    "message": f"{d['deadline']} {d['policy']}: applies to all apps",
                }
            )
    return found


def status_markdown(report: dict) -> str:
    lines = [
        f"## Google Play status — `{report['package']}`",
        "",
        f"Generated {report['generated_at']}",
        "",
    ]
    play = report["play_api"]
    if play.get("error"):
        lines += [f"**Play API error:** {play['error']}", ""]
    else:
        lines += [
            "| Track | Release | Version codes | Status | Review state |",
            "|---|---|---|---|---|",
        ]
        for t in play["tracks"]:
            if not t["releases"]:
                lines.append(f"| {t['track']} | — | — | no releases | — |")
            for r in t["releases"]:
                codes = ", ".join(map(str, r["version_codes"]))
                lines.append(
                    f"| {t['track']} | {r['name']} | {codes} | {r['status']} | {r['state'] or '—'} |"
                )
        lines += [""] + [f"> {w}" for w in play.get("warnings", [])]
    if report.get("testing"):
        lines += ["### Tester opt-in links", ""]
        lines += [f"- {t}: {url}" for t, url in report["testing"].items()]
        lines += [""]
    lines += ["### Findings", ""]
    lines += [f"- **{f['severity']}** {f['message']}" for f in report["findings"]] or [
        "- none"
    ]
    lines += [
        "",
        "### Upcoming policy deadlines",
        "",
        "| Deadline | Days | Policy | Permissions |",
        "|---|---|---|---|",
    ]
    for d in report["policy_deadlines"]:
        if d["days_left"] >= 0:
            perms = ", ".join(d["mentions_declared_permission"]) or "—"
            lines.append(
                f"| {d['deadline']} | {d['days_left']} | {d['policy']} | {perms} |"
            )
    lines += ["", "### Not visible via API (check Play Console)", ""] + [
        f"- {c}" for c in CONSOLE_ONLY_CHECKS
    ]
    return "\n".join(lines) + "\n"


# --- output -----------------------------------------------------------------


class Out:
    def __init__(self, command: str):
        self.name = f"PLAYCTL {command.upper()}"
        self.issues: list[dict] = []
        print(f"=== {self.name} ===")

    def kv(self, key: str, value: Any) -> None:
        value = str(value).replace("\n", "\\n")
        print(f"{key}={value}")

    def issue(self, severity: str, kind: str, msg: str, **extra: str) -> None:
        self.issues.append({"severity": severity, "type": kind, "msg": msg, **extra})

    def finish(self, *, error_exit: int = 1, warn_exit: int = 0) -> int:
        sev = {i["severity"] for i in self.issues}
        state = "ERROR" if "ERROR" in sev else "WARN" if "WARN" in sev else "OK"
        print(f"STATUS={state}")
        if state != "OK":
            first = next(i for i in self.issues if i["severity"] == state)
            reason = re.sub(r"\s+", " ", f"{first['type']}: {first['msg']}")[:180]
            more = len(self.issues) - 1
            print(f"REASON={reason}{f' (+{more} more)' if more else ''}")
        print(f"ISSUE_COUNT={len(self.issues)}")
        if self.issues:
            print("ISSUES:")
            for i in self.issues:
                extra = " ".join(
                    f"{k.upper()}={v}"
                    for k, v in i.items()
                    if k not in ("severity", "type", "msg")
                )
                print(
                    f"  - SEVERITY={i['severity']} TYPE={i['type']} {extra + ' ' if extra else ''}MSG={i['msg']}"
                )
        print(f"=== END {self.name} ===")
        return error_exit if state == "ERROR" else warn_exit if state == "WARN" else 0


# --- commands ---------------------------------------------------------------


def cmd_validate(cfg: Config, args, _transport) -> int:
    out = Out("validate")
    out.kv("PACKAGE", cfg.package)
    out.kv("LANGUAGES", ",".join(listing_languages(cfg)))
    for i in validate(cfg):
        out.issue(i["severity"], i["type"], i["msg"])
    return out.finish()


def notes_for(cfg: Config, version: str | None, notes_file: str | None) -> str:
    if notes_file:
        return Path(notes_file).read_text().strip()
    if cfg.changelog.exists():
        return render_whatsnew(
            cfg.changelog.read_text(), version, exclude_scopes=cfg.exclude_scopes
        )
    return FALLBACK_NOTES


def cmd_whatsnew(cfg: Config, args, _transport) -> int:
    out = Out("whatsnew")
    try:
        notes = notes_for(cfg, args.version, None)
    except KeyError as exc:
        out.issue("ERROR", "version_not_in_changelog", str(exc))
        return out.finish()
    out.kv("CHARS", len(notes))
    if args.write:
        target = cfg.metadata_dir / cfg.default_language / "changelogs" / "default.txt"
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(notes + "\n")
        out.kv("NOTES_FILE", target)
    else:
        out.kv("NOTES", notes)
    return out.finish()


def cmd_diff(cfg: Config, args, transport) -> int:
    out = Out("diff")
    with Edit(transport, cfg.package) as edit:
        drift = compute_drift(cfg, edit)
    real = [d for d in drift if d.get("severity") != "INFO"]
    out.kv("DRIFT_COUNT", len(real))
    for d in drift:
        out.issue(
            d.get("severity", "WARN"),
            d["type"],
            f"repo={d['repo']!r} console={d['console']!r}",
            key=d["key"],
        )
    return out.finish(warn_exit=1 if args.exit_code else 0)


def cmd_push(cfg: Config, args, transport) -> int:
    out = Out("push")
    problems = [i for i in validate(cfg) if i["severity"] == "ERROR"]
    if problems:
        for i in problems:
            out.issue("ERROR", i["type"], i["msg"])
        out.kv("COMMITTED", "false")
        return out.finish()
    with Edit(transport, cfg.package) as edit:
        drift = [d for d in compute_drift(cfg, edit) if d.get("severity") != "INFO"]
        for d in drift:
            print(f"PLAN={d['type']} {d['key']}")
        out.kv("CHANGE_COUNT", len(drift))
        if drift and not args.dry_run:
            apply_drift(cfg, edit, drift)
            edit.commit()
        out.kv("COMMITTED", str(edit.committed).lower())
    return out.finish()


def cmd_pull(cfg: Config, args, transport) -> int:
    out = Out("pull")
    with Edit(transport, cfg.package) as edit:
        details = edit.get("/details")
        listings = edit.get("/listings").get("listings", [])
    for lst in listings:
        lang_dir = cfg.metadata_dir / lst["language"]
        lang_dir.mkdir(parents=True, exist_ok=True)
        for fname, key in TEXT_FILES.items():
            if lst.get(key):
                (lang_dir / f"{fname}.txt").write_text(lst[key].strip() + "\n")
        out.kv("WROTE", lang_dir.relative_to(cfg.root))
    for key, api_key in DETAIL_KEYS.items():
        print(f"DETAIL {key}={details.get(api_key, '')}")
    print("NOTE=copy the DETAIL lines into play.toml [details]; images are not pulled")
    return out.finish()


def cmd_upload(cfg: Config, args, transport) -> int:
    out = Out("upload")
    bundle = Path(args.bundle) if args.bundle else cfg.bundle
    mapping = Path(args.mapping) if args.mapping else cfg.mapping
    track, status = args.track or cfg.track, args.status or cfg.status
    if not bundle or not bundle.is_file():
        out.issue("ERROR", "bundle_missing", f"no AAB at {bundle}")
        return out.finish()
    try:
        notes = notes_for(cfg, args.version, args.notes_file)
    except KeyError as exc:
        out.issue("ERROR", "version_not_in_changelog", str(exc))
        return out.finish()
    out.kv("BUNDLE", bundle)
    out.kv("TRACK", track)
    out.kv("RELEASE_STATUS", status)
    out.kv("NOTES_CHARS", len(notes))
    if len(notes) > LIMITS["whatsnew"]:
        out.issue("ERROR", "whatsnew_too_long", f"{len(notes)} > {LIMITS['whatsnew']}")
        return out.finish()
    if args.dry_run:
        out.kv("NOTES", notes)
        out.kv("COMMITTED", "false")
        return out.finish()
    with Edit(transport, cfg.package) as edit:
        code = str(
            edit.upload_file(
                "/bundles", bundle.read_bytes(), "application/octet-stream"
            )["versionCode"]
        )
        if mapping and mapping.is_file():
            edit.upload_file(
                f"/apks/{code}/deobfuscationFiles/proguard",
                mapping.read_bytes(),
                "application/octet-stream",
            )
            out.kv("MAPPING", mapping)
        release = {
            "versionCodes": [code],
            "status": status,
            "releaseNotes": [{"language": cfg.default_language, "text": notes}],
        }
        if args.version:
            release["name"] = args.version
        edit.put(f"/tracks/{track}", {"track": track, "releases": [release]})
        edit.commit()
        out.kv("VERSION_CODE", code)
        out.kv("COMMITTED", "true")
    return out.finish()


def cmd_promote(cfg: Config, args, transport) -> int:
    out = Out("promote")
    with Edit(transport, cfg.package) as edit:
        if args.rollout is not None and not 0 < args.rollout <= 1:
            out.issue("ERROR", "bad_rollout", f"--rollout {args.rollout} not in (0, 1]")
            return out.finish()
        source = [
            r
            for r in edit.get(f"/tracks/{args.source}").get("releases", [])
            if r.get("versionCodes")
        ]
        if not source:
            out.issue("ERROR", "empty_source_track", f"{args.source} has no releases")
            return out.finish()
        latest = max(source, key=lambda r: max(int(c) for c in r["versionCodes"]))
        release = {
            k: latest[k]
            for k in ("name", "versionCodes", "releaseNotes")
            if k in latest
        }
        if args.rollout is not None and args.rollout < 1:
            release.update(status="inProgress", userFraction=args.rollout)
        else:
            release["status"] = args.status or "completed"
        out.kv("VERSION_CODES", ",".join(release["versionCodes"]))
        out.kv("TARGET", args.target)
        out.kv("RELEASE_STATUS", release["status"])
        if args.dry_run:
            out.kv("COMMITTED", "false")
            return out.finish()
        edit.put(
            f"/tracks/{args.target}", {"track": args.target, "releases": [release]}
        )
        edit.commit()
        out.kv("COMMITTED", "true")
    return out.finish()


def cmd_status(cfg: Config, args, transport) -> int:
    play, error = None, None
    try:
        with Edit(transport, cfg.package) as edit:
            tracks, warnings = collect_tracks(edit, transport, cfg.package)
            drift = [d for d in compute_drift(cfg, edit) if d.get("severity") != "INFO"]
        play = {
            "tracks": tracks,
            "warnings": warnings,
            "drift": [{"type": d["type"], "key": d["key"]} for d in drift],
        }
    except PlayError as exc:
        error = str(exc)
    deadlines: list[dict] = []
    if not args.no_deadlines:
        try:
            req = urllib.request.Request(
                DEADLINES_URL, headers={"User-Agent": "playctl"}
            )
            with urllib.request.urlopen(req, timeout=30) as resp:
                page = resp.read().decode("utf-8", "replace")
            deadlines = parse_deadlines(
                page, dt.datetime.now(dt.UTC).date(), declared_permissions(cfg.manifest)
            )
        except OSError as exc:
            print(f"warning: deadlines unavailable: {exc}", file=sys.stderr)
    privacy = None
    if cfg.privacy_policy_url:
        privacy = {
            "url": cfg.privacy_policy_url,
            "http_status": http_status(cfg.privacy_policy_url),
        }
    report = {
        "generated_at": dt.datetime.now(dt.UTC).isoformat(timespec="seconds"),
        "package": cfg.package,
        "play_api": {"error": error, **(play or {"tracks": [], "warnings": []})},
        "testing": {
            t: spec["optin_url"]
            for t, spec in sorted(cfg.testing.items())
            if spec.get("optin_url")
        },
        "privacy_policy": privacy,
        "policy_deadlines": deadlines,
        "findings": status_findings(play, deadlines, privacy),
    }
    print(status_markdown(report) if args.markdown else json.dumps(report, indent=2))
    if args.summary:
        with Path(args.summary).open("a") as fh:
            fh.write(status_markdown(report))
    return 2 if error else 0


def access_plan(cfg: Config, users: list[dict]) -> list[dict]:
    """Changes that make this app's grants match [[access]]. Other users and
    other apps' grants are never touched."""
    by_email = {u.get("email", "").lower(): u for u in users}
    plan = []
    for entry in cfg.access:
        email, want = entry["email"], sorted(set(entry.get("permissions", [])))
        user = by_email.get(email.lower())
        if user is None:
            plan.append({"action": "invite", "email": email, "permissions": want})
            continue
        current = next(
            (g for g in user.get("grants", []) if g.get("packageName") == cfg.package),
            None,
        )
        if current is None:
            plan.append({"action": "grant", "email": email, "permissions": want})
        elif sorted(set(current.get("appLevelPermissions", []))) != want:
            plan.append(
                {
                    "action": "patch",
                    "email": email,
                    "permissions": want,
                    "had": sorted(current.get("appLevelPermissions", [])),
                }
            )
    return plan


def list_users(transport: Transport, developer_id: str) -> list[dict]:
    users, token = [], None
    while True:
        query = "?pageSize=100" + (
            f"&pageToken={urllib.parse.quote(token)}" if token else ""
        )
        page = transport.request(
            "GET", f"{API_ROOT}/developers/{developer_id}/users{query}"
        )
        users += page.get("users", [])
        token = page.get("nextPageToken")
        if not token:
            return users


def cmd_access(cfg: Config, args, transport) -> int:
    out = Out("access")
    problems = [
        i
        for i in validate(cfg)
        if i["severity"] == "ERROR"
        and i["type"] in ("missing_developer_id", "unknown_permission", "bad_access")
    ]
    if not cfg.access:
        problems.append(
            {"type": "no_access", "msg": "play.toml has no [[access]] entries"}
        )
    if problems:
        for i in problems:
            out.issue("ERROR", i["type"], i["msg"])
        out.kv("APPLIED", "false")
        return out.finish()
    users = list_users(transport, cfg.developer_id)
    plan = access_plan(cfg, users)
    managed = {e["email"].lower() for e in cfg.access}
    for u in users:
        if u.get("email", "").lower() not in managed:
            out.kv("UNMANAGED", u.get("email"))
    for step in plan:
        print(f"PLAN={step['action']} {step['email']} {','.join(step['permissions'])}")
    out.kv("CHANGE_COUNT", len(plan))
    base = f"{API_ROOT}/developers/{cfg.developer_id}/users"
    if args.apply:
        for step in plan:
            g = {"packageName": cfg.package, "appLevelPermissions": step["permissions"]}
            email = urllib.parse.quote(step["email"], safe="@")
            if step["action"] == "invite":
                transport.request(
                    "POST", base, json_body={"email": step["email"], "grants": [g]}
                )
            elif step["action"] == "grant":
                transport.request("POST", f"{base}/{email}/grants", json_body=g)
            else:
                transport.request(
                    "PATCH",
                    f"{base}/{email}/grants/{cfg.package}?updateMask=appLevelPermissions",
                    json_body=g,
                )
    if not args.apply:
        for step in plan:
            out.issue(
                "WARN",
                "access_drift",
                f"{step['action']} {','.join(step['permissions'])}; playctl access --apply",
                email=step["email"],
            )
    out.kv("APPLIED", str(bool(args.apply and plan)).lower())
    return out.finish()


COMMANDS = {
    "validate": cmd_validate,
    "whatsnew": cmd_whatsnew,
    "diff": cmd_diff,
    "push": cmd_push,
    "pull": cmd_pull,
    "upload": cmd_upload,
    "promote": cmd_promote,
    "status": cmd_status,
    "access": cmd_access,
}
OFFLINE = {"validate", "whatsnew"}


def build_parser() -> argparse.ArgumentParser:
    ap = argparse.ArgumentParser(
        prog="playctl",
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    ap.add_argument(
        "--config", help="path to play.toml (default: search upwards from the cwd)"
    )
    ap.add_argument("--key-file", help="service account key JSON (else env or ADC)")
    sub = ap.add_subparsers(dest="command", required=True)
    sub.add_parser("validate", help="offline lint")
    p = sub.add_parser("whatsnew", help="render release notes from CHANGELOG.md")
    p.add_argument("--version", help="version heading (default: latest)")
    p.add_argument(
        "--write", action="store_true", help="write <lang>/changelogs/default.txt"
    )
    p = sub.add_parser("diff", help="repo vs console")
    p.add_argument(
        "--exit-code", action="store_true", help="exit 1 when there is drift"
    )
    p = sub.add_parser("push", help="make the console match the repo")
    p.add_argument("--dry-run", action="store_true")
    sub.add_parser("pull", help="import listing text from the console")
    p = sub.add_parser("upload", help="upload an AAB to a track")
    p.add_argument("bundle", nargs="?", help="AAB path (default: [release] bundle)")
    p.add_argument("--mapping", help="R8 mapping.txt (default: [release] mapping)")
    p.add_argument("--track")
    p.add_argument("--status", choices=UPLOAD_STATUSES)
    p.add_argument("--version", help="release name and CHANGELOG version for the notes")
    p.add_argument("--notes-file", help="use this text instead of the CHANGELOG")
    p.add_argument("--dry-run", action="store_true")
    p = sub.add_parser("promote", help="copy the latest release between tracks")
    p.add_argument("--from", dest="source", required=True)
    p.add_argument("--to", dest="target", required=True)
    how = p.add_mutually_exclusive_group()
    how.add_argument("--rollout", type=float, help="staged rollout fraction, e.g. 0.1")
    how.add_argument("--status", choices=["completed", "draft"])
    p.add_argument("--dry-run", action="store_true")
    p = sub.add_parser("status", help="tracks, drift, policy deadlines")
    p.add_argument("--markdown", action="store_true")
    p.add_argument("--summary", help="also append the Markdown report to this file")
    p.add_argument("--no-deadlines", action="store_true")
    p = sub.add_parser(
        "access",
        help="Play Console users and permissions for this app (needs an admin login)",
    )
    p.add_argument(
        "--apply", action="store_true", help="make the grants match play.toml"
    )
    return ap


def main(argv: list[str] | None = None, *, transport: Transport | None = None) -> int:
    args = build_parser().parse_args(argv)
    try:
        path = Path(args.config) if args.config else find_config(Path.cwd())
        if path is None:
            raise ConfigError("no play.toml in this directory or its parents")
        cfg = load_config(path)
    except (ConfigError, tomllib.TOMLDecodeError) as exc:
        out = Out(args.command)
        out.issue("ERROR", "config", str(exc))
        return out.finish(error_exit=2)
    needs_api = args.command not in OFFLINE and not (
        args.command == "upload" and args.dry_run
    )
    try:
        if needs_api and transport is None:
            transport = GoogleTransport(args.key_file)
        return COMMANDS[args.command](cfg, args, transport)
    except CredentialError as exc:
        out = Out(args.command)
        out.issue("ERROR", "credentials", str(exc))
        return out.finish(error_exit=2)
    except PlayError as exc:
        out = Out(args.command)
        out.issue("ERROR", "play_api", str(exc))
        return out.finish()
    except ImportError as exc:
        out = Out(args.command)
        out.issue(
            "ERROR",
            "missing_dependency",
            f"{exc}; run with `uv run` so google-auth is installed",
        )
        return out.finish(error_exit=2)


if __name__ == "__main__":
    sys.exit(main())
