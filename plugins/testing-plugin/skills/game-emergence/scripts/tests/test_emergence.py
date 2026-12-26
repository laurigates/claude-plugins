"""emergence.py against a made-up game whose interactions are known."""

from __future__ import annotations

import contextlib
import importlib.util
import io
import json
import sys
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("emergence", HERE.parent / "emergence.py")
emergence = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = emergence
spec.loader.exec_module(emergence)

HABITS = "control,spark,oil,water"


def call(*argv: str) -> tuple[int, str, str]:
    out, err = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        code = emergence.main(list(argv))
    return code, out.getvalue(), err.getvalue()


class Game(unittest.TestCase):
    def setUp(self) -> None:
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.dir = Path(folder.name)

    def path(self, name: str) -> str:
        return str(self.dir / name)

    def play(
        self, *extra: str, mode: str = "", seeds: str = "1-12", out: str = "runs.jsonl"
    ):
        probe = f"{sys.executable} {HERE / 'fake_probe.py'} {mode}"
        pick = extra or ("--habits", HABITS)
        return call(
            "run",
            "--probe",
            probe,
            *pick,
            "--seeds",
            seeds,
            "--jobs",
            "2",
            "--out",
            self.path(out),
        )

    def screen(self, *extra: str) -> str:
        self.assertEqual(self.play()[0], 0)
        args = ("--control", "control", "--save", self.path("c.json"), *extra)
        code, out, err = call("pairs", self.path("runs.jsonl"), *args)
        self.assertEqual((code, err), (0, ""))
        return out

    def test_finds_what_was_planted_and_nothing_else(self) -> None:
        out = self.screen()
        self.assertIn("| oil + spark | fire | unlock |", out)
        self.assertIn("| spark + water | wet | cancel |", out)
        self.assertNotIn("| score |", out)
        self.assertIn("CONTROL_HITS=0 of", out)
        self.assertIn("DISTINCT_SEEDS=12 of 12", out)
        self.assertIn("- spark: 2 of 2", out)
        self.assertIn("- oil: 1 of 2", out)

    def test_a_ceiling_counts_as_overlap(self) -> None:
        self.assertNotIn("| full |", self.screen())

    def test_an_event_that_needs_both_is_a_figure_too(self) -> None:
        self.screen()
        runs = emergence.load_runs(self.path("runs.jsonl"))
        m = emergence.measure(runs, ("oil", "spark"), "event:blaze", 0.1)
        self.assertEqual((m["kind"], m["both"], m["extra"]), ("unlock", 1.0, 1.0))

    def test_holds_on_fresh_seeds_and_refuses_the_old_ones(self) -> None:
        self.screen()
        pick = ("--candidates", self.path("c.json"))
        code, _, err = self.play(*pick, seeds="12-30", out="f.jsonl")
        self.assertEqual(code, 2)
        self.assertIn("fresh", err)
        self.assertEqual(self.play(*pick, seeds="101-120", out="f.jsonl")[0], 0)
        code, out, _ = call("confirm", self.path("f.jsonl"), *pick)
        self.assertEqual(code, 0)
        self.assertIn("| oil + spark | fire | unlock |", out)
        self.assertEqual(call("confirm", self.path("runs.jsonl"), *pick)[0], 2)

    def test_a_candidate_that_was_luck_does_not_hold(self) -> None:
        self.screen()
        saved = json.loads(Path(self.path("c.json")).read_text())
        fluke = {
            "pair": ["oil", "water"],
            "metric": "score",
            "kind": "amplify",
            "extra": 2.0,
        }
        saved["candidates"].append(fluke)
        Path(self.path("c.json")).write_text(json.dumps(saved))
        pick = ("--candidates", self.path("c.json"))
        self.play(*pick, seeds="101-120", out="f.jsonl")
        _, out, _ = call("confirm", self.path("f.jsonl"), *pick)
        self.assertIn("- oil + water, score (amplify)", out.split("Did not hold")[1])

    def test_a_probe_that_is_not_repeatable_is_refused(self) -> None:
        code, _, err = self.play(mode="random")
        self.assertEqual(code, 2)
        self.assertIn("two results", err)

    def test_seeds_that_change_nothing_are_not_evidence(self) -> None:
        self.play(mode="same")
        save = ("--save", self.path("c.json"), "--min-effect", "0.1")
        _, out, _ = call("pairs", self.path("runs.jsonl"), *save)
        self.assertIn("DISTINCT_SEEDS=1 of 12", out)
        self.play(
            "--candidates",
            self.path("c.json"),
            mode="same",
            seeds="50-60",
            out="f.jsonl",
        )
        code, _, err = call(
            "confirm", self.path("f.jsonl"), "--candidates", self.path("c.json")
        )
        self.assertEqual(code, 2)
        self.assertIn("vary the start", err)

    def test_names_a_habit_that_was_never_applied(self) -> None:
        self.play()
        _, out, _ = call("pairs", self.path("runs.jsonl"))
        self.assertIn("INERT=control", out)

    def test_room_counts_ways_that_differ(self) -> None:
        self.play()
        by = ("--score", "score", "--by", "wet", "--margin", "0.5")
        code, out, _ = call("room", self.path("runs.jsonl"), *by)
        self.assertEqual(code, 0)
        self.assertIn("DIFFERENT=1", out)
        _, out, _ = call("room", self.path("runs.jsonl"), *by[:-1], "20")
        self.assertIn("DIFFERENT=2", out)

    def test_bad_input_says_what_to_fix(self) -> None:
        for argv, words in (
            (
                ("run", "--probe", "false", "--habits", "a,b", "--out", self.path("x")),
                "exited",
            ),
            (
                ("run", "--probe", "true", "--habits", "a", "--out", self.path("x")),
                "two or more",
            ),
            (
                ("run", "--probe", "true", "--habits", "a,b", "--out", self.path("x")),
                "answered 0",
            ),
            (("pairs", self.path("missing")), "No such file"),
        ):
            with self.subTest(argv=argv):
                code, _, err = call(*argv)
                self.assertEqual(code, 2)
                self.assertIn(words, err)


class Kinds(unittest.TestCase):
    def test_each_kind(self) -> None:
        for (a, b, both), kind in {
            (0, 0, 5): "unlock",
            (5, 0, 0): "cancel",
            (3, 3, -4): "reversal",
            (3, 3, 12): "amplify",
            (6, 6, 6): "overlap",
            (6, 6, 9): "dampen",
            (6, -5, -6): "dampen",
        }.items():
            with self.subTest(a=a, b=b, both=both):
                self.assertEqual(emergence.classify(a, b, both, 1), kind)

    def test_flip_and_holm(self) -> None:
        self.assertEqual(emergence.flip_p([1.0] * 10, 1), 1 / 1024)
        self.assertEqual(emergence.flip_p([1.0] * 10, -1), 1)
        self.assertLess(emergence.flip_p([1.0] * 20, 1), 0.001)
        self.assertEqual(emergence.holm([0.01, 0.5, 0.02]), [0.03, 0.5, 0.04])


if __name__ == "__main__":
    unittest.main()
