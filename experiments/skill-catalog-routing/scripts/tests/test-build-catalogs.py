"""Regression coverage for the catalog builder's repository layout."""

from __future__ import annotations

import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

BUILDER = Path(__file__).resolve().parents[1] / "build-catalogs.py"


class BuildCatalogsTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.builder = (
            self.root
            / "experiments"
            / "skill-catalog-routing"
            / "scripts"
            / BUILDER.name
        )
        self.builder.parent.mkdir(parents=True)
        shutil.copyfile(BUILDER, self.builder)
        self.catalogs = self.builder.parents[1] / "catalogs"

    def build(self):
        return subprocess.run(
            [sys.executable, str(self.builder), "--validate"],
            capture_output=True,
            text=True,
            check=False,
        )

    def test_discovers_plugins_and_preserves_routing_ids(self):
        skill = self.root / "plugins" / "demo-plugin" / "skills" / "demo" / "SKILL.md"
        skill.parent.mkdir(parents=True)
        skill.write_text(
            "---\ndescription: Build a demo. Use when showing demos.\n---\n"
        )
        result = self.build()
        self.assertEqual(result.returncode, 0, result.stderr)
        manifest = json.loads((self.catalogs / "catalog_manifest.json").read_text())
        self.assertEqual(manifest["skill_count"], 1)
        self.assertEqual(manifest["per_skill"][0]["id"], "demo-plugin/demo")

    def test_validation_rejects_an_empty_catalog(self):
        result = self.build()
        self.assertEqual(result.returncode, 1, result.stderr)
        self.assertIn("no skills found", result.stderr)
        self.assertFalse(self.catalogs.exists())


if __name__ == "__main__":
    unittest.main()
