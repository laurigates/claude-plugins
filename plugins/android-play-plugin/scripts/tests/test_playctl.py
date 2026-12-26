"""Unit tests for playctl.py.

Stdlib only. playctl imports google-auth lazily, inside the transport that talks
to Play, so config loading, validation, release-notes rendering, the repo/console
diff and every --dry-run plan run under a bare python3 against a FakePlay
transport. Run through test-playctl.sh.
"""

from __future__ import annotations

import contextlib
import dataclasses
import hashlib
import io
import os
import re
import struct
import sys
import tempfile
import textwrap
import unittest
import unittest.mock
import zlib
from pathlib import Path
from typing import Any

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import playctl

CHANGELOG = textwrap.dedent(
    """\
    # Changelog

    ## [0.7.0](https://github.com/o/r/compare/v0.6.1...v0.7.0) (2026-12-07)


    ### Features

    * save the current frame as a photo to the gallery ([#145](https://github.com/o/r/issues/145)) ([4d37a4c](https://github.com/o/r/commit/4d37a4c))
    * **usb:** reconnect immediately when the camera is plugged back in ([#144](https://github.com/o/r/issues/144)) ([5f04350](https://github.com/o/r/commit/5f04350))


    ### Bug Fixes

    * **build:** gate Android link libs on CARGO_CFG_TARGET_OS ([#143](https://github.com/o/r/issues/143)) ([4d2c463](https://github.com/o/r/commit/4d2c463)), closes [#132](https://github.com/o/r/issues/132)
    * **ui:** keep the preview visible after rotation ([abc1234](https://github.com/o/r/commit/abc1234))

    ## [0.6.1](https://github.com/o/r/compare/v0.6.0...v0.6.1) (2026-11-13)


    ### Bug Fixes

    * **play-store:** move the fastlane listing to en-GB ([#128](https://github.com/o/r/issues/128))
    """
)


def png(width: int, height: int) -> bytes:
    """Smallest valid PNG with the given size (one grey pixel row repeated)."""
    raw = b"".join(b"\x00" + b"\x80" * width for _ in range(height))

    def chunk(kind: bytes, data: bytes) -> bytes:
        return (
            struct.pack(">I", len(data))
            + kind
            + data
            + struct.pack(">I", zlib.crc32(kind + data))
        )

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 0, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", zlib.compress(raw))
        + chunk(b"IEND", b"")
    )


def make_repo(root: Path, *, title: str = "CleanScope", extra_toml: str = "") -> Path:
    (root / "play.toml").write_text(
        textwrap.dedent(
            f"""\
            package = "com.example.app"
            changelog = "CHANGELOG.md"

            [details]
            default_language = "en-GB"
            contact_email = "dev@example.com"
            contact_website = "https://example.com/"

            [release]
            track = "internal"
            status = "completed"
            {extra_toml}
            """
        )
    )
    lang = root / "fastlane/metadata/android/en-GB"
    (lang / "images/phoneScreenshots").mkdir(parents=True)
    (lang / "title.txt").write_text(title + "\n")
    (lang / "short_description.txt").write_text("Private USB endoscope viewer\n")
    (lang / "full_description.txt").write_text("Long text.\n")
    (lang / "images/icon.png").write_bytes(png(512, 512))
    (lang / "images/featureGraphic.png").write_bytes(png(1024, 500))
    (lang / "images/phoneScreenshots/1.png").write_bytes(png(320, 640))
    (lang / "images/phoneScreenshots/2.png").write_bytes(png(320, 640))
    (root / "CHANGELOG.md").write_text(CHANGELOG)
    return root


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


class FakePlay:
    """In-memory Android Publisher API: just the endpoints playctl calls."""

    def __init__(self, repo: Path | None = None):
        self.calls: list[tuple[str, str]] = []
        self.details = {
            "defaultLanguage": "en-GB",
            "contactEmail": "dev@example.com",
            "contactWebsite": "",
        }
        self.listings = {
            "en-GB": {
                "language": "en-GB",
                "title": "CleanScope",
                "shortDescription": "Private USB endoscope viewer",
                "fullDescription": "Long text.",
            }
        }
        self.images: dict[tuple[str, str], list[dict]] = {}
        if repo:
            img = repo / "fastlane/metadata/android/en-GB/images"
            self.images[("en-GB", "icon")] = [
                {"id": "i1", "sha256": sha256((img / "icon.png").read_bytes())}
            ]
        self.tracks = {
            "internal": {
                "track": "internal",
                "releases": [
                    {"name": "0.7.0", "versionCodes": ["7000"], "status": "completed"}
                ],
            },
            "alpha": {"track": "alpha", "releases": []},
        }
        self.testers: dict[str, list[str]] = {}
        self.committed = 0
        self.deleted_edits = 0
        self.uploaded: list[str] = []

    def request(
        self, method: str, url: str, *, json_body=None, data=None, content_type=None
    ):
        path = url.split("/applications/com.example.app", 1)[1]
        self.calls.append((method, path))
        if method == "POST" and path == "/edits":
            return {"id": "E1"}
        if method == "DELETE" and path == "/edits/E1":
            self.deleted_edits += 1
            return {}
        if method == "POST" and path == "/edits/E1:commit":
            self.committed += 1
            return {"id": "E1"}
        if path == "/edits/E1/details":
            if method in ("PUT", "PATCH"):
                self.details.update(json_body)
            return self.details
        if method == "GET" and path == "/edits/E1/listings":
            return {"listings": list(self.listings.values())}
        if path.startswith("/edits/E1/listings/"):
            parts = path.split("/")[4:]
            if len(parts) == 1:
                if method == "PATCH":
                    self.listings.setdefault(parts[0], {}).update(json_body)
                else:  # PUT replaces the whole listing
                    self.listings[parts[0]] = json_body
                return self.listings[parts[0]]
            lang, kind = parts[0], parts[1]
            if method == "GET":
                return {"images": self.images.get((lang, kind), [])}
            if method == "DELETE":
                self.images[(lang, kind)] = []
                return {}
        if path.startswith("/upload-listings/"):
            lang, kind = path.split("/")[2:4]
            self.images.setdefault((lang, kind), []).append(
                {"id": "n", "sha256": sha256(data)}
            )
            self.uploaded.append(f"{lang}/{kind}")
            return {"image": {"sha256": sha256(data)}}
        if method == "GET" and path == "/edits/E1/tracks":
            return {"tracks": list(self.tracks.values())}
        if path.startswith("/edits/E1/tracks/"):
            name = path.rsplit("/", 1)[1]
            if method == "GET":
                return self.tracks[name]
            self.tracks[name] = json_body
            return json_body
        if method == "GET" and re.fullmatch(r"/tracks/[^/]+/releases", path):
            name = path.split("/")[2]
            return {"releases": self.tracks.get(name, {}).get("releases", [])}
        if path.startswith("/edits/E1/testers/"):
            name = path.rsplit("/", 1)[1]
            if method in ("PUT", "PATCH"):
                self.testers[name] = list(json_body.get("googleGroups", []))
                return json_body
            groups = self.testers.get(name)
            return {"googleGroups": groups} if groups else {}
        if path == "/upload-bundles":
            self.uploaded.append("bundle")
            return {"versionCode": 7001, "sha256": sha256(data)}
        if path.startswith("/upload-deobfuscation/"):
            self.uploaded.append("mapping")
            return {}
        raise AssertionError(f"unexpected call {method} {path}")


class RoutingFake(FakePlay):
    """Maps playctl's real upload URLs onto FakePlay's /upload-* paths."""

    def request(self, method, url, **kw):
        url = url.replace("/upload/androidpublisher/v3/", "/androidpublisher/v3/")
        if "uploadType=media" in url:
            url = url.split("?")[0]
            head, tail = url.split("/applications/com.example.app", 1)
            if tail.endswith("/bundles"):
                tail = "/upload-bundles"
            elif m := re.fullmatch(
                r"/edits/E1/apks/(\d+)/deobfuscationFiles/proguard", tail
            ):
                tail = f"/upload-deobfuscation/{m.group(1)}"
            elif "/listings/" in tail:
                lang, kind = tail.split("/listings/")[1].split("/")[:2]
                tail = f"/upload-listings/{lang}/{kind}"
            url = head + "/applications/com.example.app" + tail
        return super().request(method, url, **kw)


def run(argv: list[str], fake: FakePlay | None = None) -> tuple[int, dict, str]:
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = playctl.main(argv, transport=fake)
    text = out.getvalue()
    fields = dict(
        line.split("=", 1)
        for line in text.splitlines()
        if "=" in line and not line.startswith((" ", "="))
    )
    return code, fields, text


class Config(unittest.TestCase):
    def test_loads_defaults_and_paths(self):
        with tempfile.TemporaryDirectory() as d:
            cfg = playctl.load_config(make_repo(Path(d)) / "play.toml")
            self.assertEqual(cfg.package, "com.example.app")
            self.assertEqual(cfg.default_language, "en-GB")
            self.assertEqual(cfg.metadata_dir, Path(d) / "fastlane/metadata/android")
            self.assertEqual(cfg.track, "internal")
            self.assertIn("build", cfg.exclude_scopes)

    def test_missing_package_is_an_error(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "play.toml"
            p.write_text("[details]\n")
            with self.assertRaises(playctl.ConfigError):
                playctl.load_config(p)

    def test_finds_config_upwards(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            sub = root / "a/b"
            sub.mkdir(parents=True)
            self.assertEqual(playctl.find_config(sub), (root / "play.toml").resolve())


class Whatsnew(unittest.TestCase):
    def test_renders_user_facing_entries_only(self):
        notes = playctl.render_whatsnew(
            CHANGELOG, "0.7.0", exclude_scopes={"build", "ci"}
        )
        self.assertEqual(
            notes,
            "New:\n"
            "• Save the current frame as a photo to the gallery\n"
            "• Reconnect immediately when the camera is plugged back in\n"
            "Fixes:\n"
            "• Keep the preview visible after rotation",
        )

    def test_latest_version_when_none_given(self):
        notes = playctl.render_whatsnew(CHANGELOG, None, exclude_scopes=set())
        self.assertIn("Gate Android link libs", notes)

    def test_fallback_when_nothing_user_facing(self):
        notes = playctl.render_whatsnew(
            CHANGELOG, "0.6.1", exclude_scopes={"play-store"}
        )
        self.assertEqual(notes, playctl.FALLBACK_NOTES)

    def test_unknown_version_raises(self):
        with self.assertRaises(KeyError):
            playctl.render_whatsnew(CHANGELOG, "9.9.9", exclude_scopes=set())

    def test_truncates_on_line_boundary_within_limit(self):
        many = "## [1.0.0](x) (2026-01-01)\n\n### Features\n\n" + "".join(
            f"* feature number {i} with a fairly long description text\n"
            for i in range(40)
        )
        notes = playctl.render_whatsnew(many, "1.0.0", exclude_scopes=set())
        self.assertLessEqual(len(notes), playctl.LIMITS["whatsnew"])
        self.assertTrue(notes.endswith(playctl.MORE_LINE))
        self.assertNotIn("feature number 39", notes)

    def test_keeps_the_word_closes_inside_an_entry(self):
        _, text = playctl._entry_text(
            "* fix crash when the dialog closes on rotate ([#9](u)) ([abc](u))"
        )
        self.assertEqual(text, "Fix crash when the dialog closes on rotate")
        _, text = playctl._entry_text(
            "* fix the box that encloses the view ([#9](u)) ([abc](u)), "
            "closes [#12](https://github.com/o/r/issues/12)"
        )
        self.assertEqual(text, "Fix the box that encloses the view")

    def test_no_truncation_when_everything_fits(self):
        limit = playctl.LIMITS["whatsnew"]
        entries = [f"feature {i:02d} " + "x" * 40 for i in range(20)]
        while True:  # longest list whose full rendering, plus a short entry, fits
            full = "New:\n" + "\n".join(f"• {e[:1].upper()}{e[1:]}" for e in entries)
            if len(full) + len("\n• Ab") <= limit:
                break
            entries.pop()
        entries.append("ab")
        full = "New:\n" + "\n".join(f"• {e[:1].upper()}{e[1:]}" for e in entries)
        self.assertGreater(len(full), limit - len(playctl.MORE_LINE))
        log = "## [1.0.0](x) (2026-01-01)\n\n### Features\n\n" + "".join(
            f"* {e}\n" for e in entries
        )
        self.assertEqual(
            playctl.render_whatsnew(log, "1.0.0", exclude_scopes=set()), full
        )

    def test_cli_writes_changelog_file(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            code, fields, _ = run(
                [
                    "--config",
                    str(root / "play.toml"),
                    "whatsnew",
                    "--version",
                    "0.7.0",
                    "--write",
                ]
            )
            self.assertEqual(code, 0)
            target = root / "fastlane/metadata/android/en-GB/changelogs/default.txt"
            self.assertEqual(fields["NOTES_FILE"], str(target))
            self.assertTrue(target.read_text().startswith("New:\n"))


class Validate(unittest.TestCase):
    def test_clean_repo_passes(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            code, fields, _ = run(["--config", str(root / "play.toml"), "validate"])
            self.assertEqual(
                (code, fields["STATUS"], fields["ISSUE_COUNT"]), (0, "OK", "0")
            )

    def test_reports_limits_and_image_sizes(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d), title="x" * 31)
            img = root / "fastlane/metadata/android/en-GB/images"
            (img / "featureGraphic.png").write_bytes(png(1000, 500))
            (img / "phoneScreenshots/2.png").unlink()
            code, fields, text = run(["--config", str(root / "play.toml"), "validate"])
            self.assertEqual(code, 1)
            self.assertEqual(fields["STATUS"], "ERROR")
            self.assertIn("TYPE=title_too_long", text)
            self.assertIn("TYPE=image_size", text)
            self.assertIn("SEVERITY=WARN TYPE=too_few_screenshots", text)

    def test_missing_screenshots_alone_is_a_warning(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            for f in (
                root / "fastlane/metadata/android/en-GB/images/phoneScreenshots"
            ).iterdir():
                f.unlink()
            code, fields, _ = run(["--config", str(root / "play.toml"), "validate"])
            self.assertEqual((code, fields["STATUS"]), (0, "WARN"))
            self.assertTrue(fields["REASON"].startswith("too_few_screenshots: "))

    def test_missing_default_language_dir(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            (root / "play.toml").write_text(
                (root / "play.toml").read_text().replace("en-GB", "fi-FI")
            )
            _, _, text = run(["--config", str(root / "play.toml"), "validate"])
            self.assertIn("TYPE=missing_default_listing", text)

    def test_png_size_reader(self):
        self.assertEqual(playctl.png_size(png(7, 3)), (7, 3))
        self.assertIsNone(playctl.png_size(b"GIF89a"))


class Diff(unittest.TestCase):
    def test_reports_details_listing_and_image_drift_and_never_commits(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            fake = RoutingFake(root)
            fake.listings["en-GB"]["shortDescription"] = "Changed in the console"
            code, fields, text = run(
                ["--config", str(root / "play.toml"), "diff", "--exit-code"], fake
            )
            self.assertEqual(code, 1)
            self.assertEqual(fields["STATUS"], "WARN")
            self.assertTrue(fields["REASON"].startswith("details: "))
            self.assertIn("TYPE=details KEY=contactWebsite", text)
            self.assertIn("TYPE=listing KEY=en-GB.shortDescription", text)
            self.assertIn("TYPE=images KEY=en-GB.featureGraphic", text)
            self.assertIn("TYPE=images KEY=en-GB.phoneScreenshots", text)
            self.assertNotIn("KEY=en-GB.icon", text)
            self.assertEqual((fake.committed, fake.deleted_edits), (0, 1))

    def test_drift_without_exit_code_flag_exits_zero(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            code, fields, _ = run(
                ["--config", str(root / "play.toml"), "diff"], RoutingFake(root)
            )
            self.assertEqual((code, fields["STATUS"]), (0, "WARN"))

    def test_in_sync(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            fake = RoutingFake(root)
            fake.details["contactWebsite"] = "https://example.com/"
            img = root / "fastlane/metadata/android/en-GB/images"
            fake.images[("en-GB", "featureGraphic")] = [
                {"sha256": sha256((img / "featureGraphic.png").read_bytes())}
            ]
            fake.images[("en-GB", "phoneScreenshots")] = [
                {"sha256": sha256((img / f"phoneScreenshots/{n}.png").read_bytes())}
                for n in (1, 2)
            ]
            code, fields, text = run(
                ["--config", str(root / "play.toml"), "diff", "--exit-code"], fake
            )
            self.assertEqual(
                (code, fields["STATUS"], fields["DRIFT_COUNT"]), (0, "OK", "0"), text
            )
            self.assertNotIn("REASON", fields)


class Push(unittest.TestCase):
    def test_dry_run_plans_but_does_not_write(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            fake = RoutingFake(root)
            code, fields, text = run(
                ["--config", str(root / "play.toml"), "push", "--dry-run"], fake
            )
            self.assertEqual(code, 0)
            self.assertEqual(fields["COMMITTED"], "false")
            self.assertIn("PLAN=images en-GB.featureGraphic", text)
            self.assertEqual(fake.uploaded, [])
            self.assertEqual((fake.committed, fake.deleted_edits), (0, 1))
            self.assertFalse(any(m in ("PUT", "PATCH") for m, _ in fake.calls))

    def test_push_updates_only_what_differs_and_commits(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            fake = RoutingFake(root)
            code, fields, _ = run(["--config", str(root / "play.toml"), "push"], fake)
            self.assertEqual(code, 0, fields)
            self.assertEqual(fields["COMMITTED"], "true")
            self.assertEqual(fake.details["contactWebsite"], "https://example.com/")
            self.assertNotIn(
                "en-GB/icon", fake.uploaded
            )  # unchanged sha256: not re-uploaded
            self.assertEqual(fake.uploaded.count("en-GB/phoneScreenshots"), 2)
            self.assertEqual(fake.committed, 1)
            # a second push finds nothing to do
            code, fields, _ = run(["--config", str(root / "play.toml"), "push"], fake)
            self.assertEqual(
                (code, fields["CHANGE_COUNT"], fields["COMMITTED"]), (0, "0", "false")
            )

    def test_push_patches_listing_text_and_keeps_unmanaged_fields(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            fake = RoutingFake(root)
            fake.listings["en-GB"]["shortDescription"] = "Changed in the console"
            fake.listings["en-GB"]["video"] = "https://youtu.be/x"
            code, fields, _ = run(["--config", str(root / "play.toml"), "push"], fake)
            self.assertEqual(code, 0, fields)
            listing = fake.listings["en-GB"]
            self.assertEqual(listing["video"], "https://youtu.be/x")
            self.assertNotEqual(listing["shortDescription"], "Changed in the console")
            self.assertIn(("PATCH", "/edits/E1/listings/en-GB"), fake.calls)
            self.assertNotIn(("PUT", "/edits/E1/listings/en-GB"), fake.calls)

    def test_invalid_repo_refuses_to_push(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d), title="x" * 31)
            fake = RoutingFake(root)
            code, fields, _ = run(["--config", str(root / "play.toml"), "push"], fake)
            self.assertEqual((code, fields["STATUS"]), (1, "ERROR"))
            self.assertEqual(fake.calls, [])


class Upload(unittest.TestCase):
    def test_upload_bundle_mapping_and_notes_to_track(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            aab = root / "app.aab"
            aab.write_bytes(b"PK fake bundle")
            mapping = root / "mapping.txt"
            mapping.write_text("a -> b\n")
            fake = RoutingFake(root)
            code, fields, _ = run(
                [
                    "--config",
                    str(root / "play.toml"),
                    "upload",
                    str(aab),
                    "--mapping",
                    str(mapping),
                    "--version",
                    "0.7.0",
                ],
                fake,
            )
            self.assertEqual(code, 0, fields)
            self.assertEqual(fields["VERSION_CODE"], "7001")
            self.assertEqual(fake.uploaded, ["bundle", "mapping"])
            release = fake.tracks["internal"]["releases"][0]
            self.assertEqual(release["versionCodes"], ["7001"])
            self.assertEqual(release["status"], "completed")
            self.assertEqual(release["releaseNotes"][0]["language"], "en-GB")
            self.assertTrue(release["releaseNotes"][0]["text"].startswith("New:"))
            self.assertEqual(fake.committed, 1)

    def test_upload_refuses_statuses_it_cannot_send(self):
        for status in ("inProgress", "halted"):
            with (
                self.assertRaises(SystemExit),
                contextlib.redirect_stderr(io.StringIO()),
            ):
                playctl.build_parser().parse_args(["upload", "--status", status])
        with tempfile.TemporaryDirectory() as d:
            cfg = playctl.load_config(make_repo(Path(d)) / "play.toml")
            cfg = dataclasses.replace(cfg, status="inProgress")
            types = {i["type"] for i in playctl.validate(cfg)}
            self.assertIn("bad_release_status", types)

    def test_dry_run_uploads_nothing(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            aab = root / "app.aab"
            aab.write_bytes(b"PK")
            fake = RoutingFake(root)
            code, fields, _ = run(
                ["--config", str(root / "play.toml"), "upload", str(aab), "--dry-run"],
                fake,
            )
            self.assertEqual((code, fields["COMMITTED"]), (0, "false"))
            self.assertEqual(fake.calls, [])


class Promote(unittest.TestCase):
    def test_promotes_latest_release_with_its_notes(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            fake = RoutingFake(root)
            fake.tracks["internal"]["releases"][0]["releaseNotes"] = [
                {"language": "en-GB", "text": "hi"}
            ]
            code, fields, _ = run(
                [
                    "--config",
                    str(root / "play.toml"),
                    "promote",
                    "--from",
                    "internal",
                    "--to",
                    "alpha",
                ],
                fake,
            )
            self.assertEqual(code, 0, fields)
            self.assertEqual(fields["VERSION_CODES"], "7000")
            alpha = fake.tracks["alpha"]["releases"][0]
            self.assertEqual(
                (alpha["versionCodes"], alpha["status"]), (["7000"], "completed")
            )
            self.assertEqual(
                alpha["releaseNotes"], [{"language": "en-GB", "text": "hi"}]
            )

    def test_staged_rollout(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            fake = RoutingFake(root)
            fake.tracks["production"] = {"track": "production", "releases": []}
            code, _, _ = run(
                [
                    "--config",
                    str(root / "play.toml"),
                    "promote",
                    "--from",
                    "internal",
                    "--to",
                    "production",
                    "--rollout",
                    "0.1",
                ],
                fake,
            )
            self.assertEqual(code, 0)
            rel = fake.tracks["production"]["releases"][0]
            self.assertEqual((rel["status"], rel["userFraction"]), ("inProgress", 0.1))

    def test_skips_releases_without_version_codes(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            fake = RoutingFake(root)
            fake.tracks["internal"]["releases"] += [
                {"name": "x", "versionCodes": [], "status": "draft"},
                {"name": "y", "status": "draft"},
            ]
            code, fields, _ = run(
                [
                    "--config",
                    str(root / "play.toml"),
                    "promote",
                    "--from",
                    "internal",
                    "--to",
                    "alpha",
                ],
                fake,
            )
            self.assertEqual((code, fields["VERSION_CODES"]), (0, "7000"))

    def test_rollout_must_be_a_fraction_and_excludes_status(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            base = [
                "--config",
                str(root / "play.toml"),
                "promote",
                "--from",
                "internal",
                "--to",
                "alpha",
            ]
            for bad in ("0", "-0.1", "1.5"):
                fake = RoutingFake(root)
                code, fields, _ = run([*base, "--rollout", bad], fake)
                self.assertEqual((code, fields["STATUS"]), (1, "ERROR"), bad)
                self.assertEqual(fake.committed, 0)
            with (
                self.assertRaises(SystemExit),
                contextlib.redirect_stderr(io.StringIO()),
            ):
                playctl.build_parser().parse_args(
                    [
                        "promote",
                        "--from",
                        "a",
                        "--to",
                        "b",
                        "--rollout",
                        "0.1",
                        "--status",
                        "draft",
                    ]
                )

    def test_empty_source_track_is_an_error(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            fake = RoutingFake(root)
            code, fields, _ = run(
                [
                    "--config",
                    str(root / "play.toml"),
                    "promote",
                    "--from",
                    "alpha",
                    "--to",
                    "beta",
                ],
                fake,
            )
            self.assertEqual((code, fields["STATUS"]), (1, "ERROR"))
            self.assertEqual(fake.committed, 0)


class Pull(unittest.TestCase):
    def test_pull_writes_listing_text_and_reports_details(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            fake = RoutingFake(root)
            fake.listings["en-GB"]["title"] = "CleanScope Pro"
            fake.listings["fi-FI"] = {
                "language": "fi-FI",
                "title": "CleanScope",
                "shortDescription": "s",
                "fullDescription": "f",
            }
            code, _fields, text = run(
                ["--config", str(root / "play.toml"), "pull"], fake
            )
            self.assertEqual(code, 0)
            md = root / "fastlane/metadata/android"
            self.assertEqual((md / "en-GB/title.txt").read_text(), "CleanScope Pro\n")
            self.assertEqual((md / "fi-FI/short_description.txt").read_text(), "s\n")
            self.assertIn("DETAIL contact_website=", text)
            self.assertEqual(fake.committed, 0)


class Deadlines(unittest.TestCase):
    PAGE = """
    <table><tr data-category="x"><td>2027-01-27</td><td><strong>Contacts permission policy</strong>
    <div>Apps using READ_CONTACTS must use the picker.</div><div>Announced 2026-07-01</div></td></tr>
    <tr data-category="y"><td>2026-08-31</td><td><strong>Target API level requirements</strong><div>API 36</div></td></tr>
    </table>"""

    def test_parse_and_flag(self):
        import datetime as dt

        rows = playctl.parse_deadlines(
            self.PAGE, dt.date(2026, 12, 8), ["READ_CONTACTS", "INTERNET"]
        )
        self.assertEqual(
            [r["policy"] for r in rows],
            ["Target API level requirements", "Contacts permission policy"],
        )
        self.assertTrue(rows[0]["account_wide"])
        self.assertEqual(rows[1]["mentions_declared_permission"], ["READ_CONTACTS"])
        self.assertEqual(rows[1]["days_left"], 50)


class Cli(unittest.TestCase):
    def test_help_needs_no_google_libraries(self):
        out = io.StringIO()
        with contextlib.redirect_stdout(out), self.assertRaises(SystemExit) as cm:
            playctl.main(["--help"])
        self.assertEqual(cm.exception.code, 0)
        self.assertNotIn("google.auth", sys.modules)

    def test_credential_failure_exits_2_with_a_status_block(self):
        class Refused:
            def request(self, *a, **kw):
                raise playctl.CredentialError("token refresh refused")

        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            code, fields, _ = run(
                ["--config", str(root / "play.toml"), "diff"], Refused()
            )
            self.assertEqual((code, fields["STATUS"]), (2, "ERROR"))
            self.assertIn("credentials", fields["REASON"])

    def test_malformed_service_account_json_exits_2(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            env = {"GOOGLE_PLAY_SERVICE_ACCOUNT_JSON": "{not json"}
            with unittest.mock.patch.dict(os.environ, env):
                code, fields, _ = run(["--config", str(root / "play.toml"), "diff"])
            self.assertEqual((code, fields["STATUS"]), (2, "ERROR"))
            self.assertIn("credentials", fields["REASON"])

    def test_status_writes_its_report_when_credentials_fail(self):
        class Refused:
            def request(self, *a, **kw):
                raise playctl.CredentialError("token refresh refused")

        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            summary = Path(d) / "summary.md"
            code, _, text = run(
                [
                    "--config",
                    str(root / "play.toml"),
                    "status",
                    "--no-deadlines",
                    "--summary",
                    str(summary),
                ],
                Refused(),
            )
            self.assertEqual(code, 2)
            self.assertIn("token refresh refused", text)
            self.assertTrue(summary.read_text())

    def test_no_config_found(self):
        with tempfile.TemporaryDirectory() as d:
            code, fields, _ = run(["--config", str(Path(d) / "nope.toml"), "validate"])
            self.assertEqual((code, fields["STATUS"]), (2, "ERROR"))


TESTING_TOML = """
[testing.internal]
groups = ["testers@googlegroups.com"]
optin_url = "https://play.google.com/apps/internaltest/4701349073540841100"
"""

ACCESS_TOML = """
[account]
developer_id = "8619808928869873960"

[[access]]
email = "deploy@p.iam.gserviceaccount.com"
permissions = ["CAN_VIEW_NON_FINANCIAL_DATA", "CAN_MANAGE_TRACK_APKS"]
"""


class ClosedTestingFinding(unittest.TestCase):
    def has_finding(self, *tracks: str) -> bool:
        play = {
            "tracks": [
                {"track": t, "releases": [{"name": "1.0.0", "state": "PUBLISHED"}]}
                for t in tracks
            ]
        }
        return any(
            "closed-testing" in f["message"] for f in playctl.status_findings(play, [])
        )

    def test_internal_testing_tracks_are_not_a_closed_test(self):
        # A release on wear:internal once hid the finding for an app with no closed test.
        for track in ("internal", "qa", "wear:internal", "wear:qa"):
            with self.subTest(track=track):
                self.assertTrue(self.has_finding(track))

    def test_closed_and_open_tracks_clear_the_finding(self):
        for track in ("alpha", "wear:beta", "production"):
            with self.subTest(track=track):
                self.assertFalse(self.has_finding("wear:internal", track))


class LifecycleValidate(unittest.TestCase):
    def issues(self, extra: str) -> dict[str, str]:
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d), extra_toml=extra)
            cfg = playctl.load_config(root / "play.toml")
            return {i["type"]: i["severity"] for i in playctl.validate(cfg)}

    def test_internal_optin_url_must_be_the_internaltest_link(self):
        # apps/testing/<package> is the closed-testing link; it was once handed
        # out for an internal track and did not work.
        bad = TESTING_TOML.replace(
            "apps/internaltest/4701349073540841100", "apps/testing/com.example.app"
        )
        self.assertEqual(self.issues(bad).get("bad_optin_url"), "ERROR")
        self.assertNotIn("bad_optin_url", self.issues(TESTING_TOML))

    def test_closed_track_optin_url_is_apps_testing_package(self):
        good = '[testing.alpha]\noptin_url = "https://play.google.com/apps/testing/com.example.app"\n'
        self.assertNotIn("bad_optin_url", self.issues(good))
        bad = '[testing.alpha]\noptin_url = "https://play.google.com/apps/testing/com.other"\n'
        self.assertEqual(self.issues(bad).get("bad_optin_url"), "ERROR")

    def test_wear_form_factor_track_follows_its_base_track(self):
        good = '[testing."wear:internal"]\noptin_url = "https://play.google.com/apps/internaltest/42"\n'
        self.assertNotIn("bad_optin_url", self.issues(good))

    def test_privacy_policy_must_be_https(self):
        bad = '[policy]\nprivacy_policy_url = "http://example.com/privacy"\n'
        self.assertEqual(self.issues(bad).get("bad_privacy_policy_url"), "ERROR")
        good = '[policy]\nprivacy_policy_url = "https://example.com/privacy"\n'
        self.assertNotIn("bad_privacy_policy_url", self.issues(good))

    def test_access_permissions_are_checked(self):
        self.assertEqual(self.issues(ACCESS_TOML), {})
        bad = ACCESS_TOML.replace("CAN_MANAGE_TRACK_APKS", "RELEASE_TO_TESTING")
        self.assertEqual(self.issues(bad).get("unknown_permission"), "ERROR")

    def test_access_needs_a_developer_id(self):
        bad = ACCESS_TOML.replace('developer_id = "8619808928869873960"', "")
        self.assertEqual(self.issues(bad).get("missing_developer_id"), "ERROR")


class Testers(unittest.TestCase):
    def test_diff_reports_tester_groups(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d), extra_toml=TESTING_TOML)
            fake = RoutingFake(root)
            _, _, text = run(["--config", str(root / "play.toml"), "diff"], fake)
            self.assertIn("TYPE=testers KEY=internal", text)

    def test_push_sets_groups_and_second_push_is_a_no_op(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d), extra_toml=TESTING_TOML)
            fake = RoutingFake(root)
            run(["--config", str(root / "play.toml"), "push"], fake)
            self.assertEqual(fake.testers["internal"], ["testers@googlegroups.com"])
            fake.calls.clear()
            _, _, text = run(["--config", str(root / "play.toml"), "diff"], fake)
            self.assertNotIn("TYPE=testers", text)

    def test_tracks_without_groups_are_not_read(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            fake = RoutingFake(root)
            run(["--config", str(root / "play.toml"), "diff"], fake)
            self.assertFalse(any("/testers/" in p for _, p in fake.calls))


class FakeDeveloper:
    """developers/{id}/users and grants: the endpoints `playctl access` calls."""

    def __init__(self, users: list[dict] | None = None):
        self.users = users if users is not None else []
        self.calls: list[tuple[str, str, Any]] = []

    def request(self, method, url, *, json_body=None, data=None, content_type=None):
        path = url.split("/androidpublisher/v3/", 1)[1]
        self.calls.append((method, path, json_body))
        base = "developers/8619808928869873960/users"
        if method == "GET" and path.startswith(base) and path.count("/") == 2:
            return {"users": self.users}
        if method == "POST" and path == base:
            self.users.append(json_body)
            return json_body
        m = re.fullmatch(base + r"/([^/]+)/grants(?:/([^/?]+))?(?:\?.*)?", path)
        if m:
            user = next(u for u in self.users if u["email"] == m.group(1))
            grants = user.setdefault("grants", [])
            if method == "POST":
                grants.append(json_body)
                return json_body
            if method == "PATCH":
                g = next(g for g in grants if g["packageName"] == m.group(2))
                g["appLevelPermissions"] = json_body["appLevelPermissions"]
                return g
        raise AssertionError(f"unexpected call {method} {path}")


def grant(perms: list[str], package: str = "com.example.app") -> dict:
    return {"packageName": package, "appLevelPermissions": perms}


class Access(unittest.TestCase):
    def access(self, fake: FakeDeveloper, *flags: str):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d), extra_toml=ACCESS_TOML)
            return run(["--config", str(root / "play.toml"), "access", *flags], fake)

    def writes(self, fake: FakeDeveloper) -> list[tuple[str, str]]:
        return [(m, p) for m, p, _ in fake.calls if m != "GET"]

    def test_plan_only_by_default(self):
        fake = FakeDeveloper()
        code, fields, text = self.access(fake)
        self.assertEqual(
            (code, fields["CHANGE_COUNT"], fields["APPLIED"]), (0, "1", "false")
        )
        self.assertIn("PLAN=invite deploy@p.iam.gserviceaccount.com", text)
        self.assertEqual(fields["STATUS"], "WARN")
        self.assertEqual(self.writes(fake), [])

    def test_apply_invites_a_missing_user_with_the_grant(self):
        fake = FakeDeveloper()
        _, fields, _ = self.access(fake, "--apply")
        self.assertEqual(fields["APPLIED"], "true")
        _, path, body = next(c for c in fake.calls if c[0] == "POST")
        self.assertEqual(path, "developers/8619808928869873960/users")
        self.assertEqual(body["email"], "deploy@p.iam.gserviceaccount.com")
        self.assertEqual(
            body["grants"],
            [grant(["CAN_MANAGE_TRACK_APKS", "CAN_VIEW_NON_FINANCIAL_DATA"])],
        )

    def test_apply_adds_a_grant_for_this_app_to_an_existing_user(self):
        # The service account already serves another app (CleanScope serving catchpad).
        user = {
            "email": "deploy@p.iam.gserviceaccount.com",
            "grants": [grant(["CAN_MANAGE_TRACK_APKS"], "com.other")],
        }
        fake = FakeDeveloper([user])
        self.access(fake, "--apply")
        self.assertEqual(
            self.writes(fake),
            [
                (
                    "POST",
                    "developers/8619808928869873960/users/deploy@p.iam.gserviceaccount.com/grants",
                )
            ],
        )
        self.assertEqual(len(user["grants"]), 2)

    def test_apply_patches_permissions_to_match_the_repo(self):
        user = {
            "email": "deploy@p.iam.gserviceaccount.com",
            "grants": [grant(["CAN_MANAGE_PUBLIC_APKS"])],
        }
        fake = FakeDeveloper([user])
        _, _, text = self.access(fake, "--apply")
        self.assertIn("PLAN=patch deploy@p.iam.gserviceaccount.com", text)
        ((method, path),) = self.writes(fake)
        self.assertEqual(method, "PATCH")
        self.assertTrue(
            path.endswith("/grants/com.example.app?updateMask=appLevelPermissions")
        )
        self.assertEqual(
            sorted(user["grants"][0]["appLevelPermissions"]),
            ["CAN_MANAGE_TRACK_APKS", "CAN_VIEW_NON_FINANCIAL_DATA"],
        )

    def test_in_sync_and_other_users_left_alone(self):
        users = [
            {
                "email": "deploy@p.iam.gserviceaccount.com",
                "grants": [
                    grant(["CAN_VIEW_NON_FINANCIAL_DATA", "CAN_MANAGE_TRACK_APKS"])
                ],
            },
            {
                "email": "owner@example.com",
                "accessState": "ACCESS_GRANTED",
                "developerAccountPermissions": ["CAN_MANAGE_PERMISSIONS_GLOBAL"],
            },
        ]
        fake = FakeDeveloper(users)
        code, fields, text = self.access(fake, "--apply")
        self.assertEqual(
            (code, fields["STATUS"], fields["CHANGE_COUNT"]), (0, "OK", "0")
        )
        self.assertIn("UNMANAGED=owner@example.com", text)
        self.assertEqual(self.writes(fake), [])

    def test_no_access_section_is_an_error(self):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d))
            code, fields, _ = run(
                ["--config", str(root / "play.toml"), "access"], FakeDeveloper()
            )
            self.assertEqual((code, fields["STATUS"]), (1, "ERROR"))


class StatusLifecycle(unittest.TestCase):
    def status(self, extra: str, http_status: int | None):
        with tempfile.TemporaryDirectory() as d:
            root = make_repo(Path(d), extra_toml=extra)
            with unittest.mock.patch.object(
                playctl, "http_status", return_value=http_status
            ):
                code, _, text = run(
                    [
                        "--config",
                        str(root / "play.toml"),
                        "status",
                        "--no-deadlines",
                        "--markdown",
                    ],
                    RoutingFake(root),
                )
            return code, text

    def test_privacy_policy_unreachable_is_an_action(self):
        extra = '[policy]\nprivacy_policy_url = "https://example.com/privacy"\n'
        _, text = self.status(extra, 404)
        self.assertIn(
            "**action** Privacy policy https://example.com/privacy returned 404", text
        )
        _, text = self.status(extra, 200)
        self.assertNotIn("Privacy policy https://example.com/privacy returned", text)

    def test_markdown_lists_tester_opt_in_links(self):
        _, text = self.status(TESTING_TOML, None)
        self.assertIn(
            "https://play.google.com/apps/internaltest/4701349073540841100", text
        )


if __name__ == "__main__":
    unittest.main()
