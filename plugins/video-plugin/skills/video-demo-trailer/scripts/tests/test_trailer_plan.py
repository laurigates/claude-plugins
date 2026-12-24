"""Unit tests for trailer.py's storyboard rules: anchors, timing, reading time, text escaping.

Stdlib only; no ffmpeg, ffprobe or ImageMagick is run.
"""

import importlib.util
import json
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "trailer.py"
spec = importlib.util.spec_from_file_location("trailer", SCRIPT)
trailer = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = trailer
spec.loader.exec_module(trailer)

EVENTS = [
    (0.0, "start"),
    (4.0, "level_up"),
    (9.5, "level_up"),
    (12.0, "game_over"),
]


def shot(**kw):
    return {"recording": "run", "from": 0.0, "to": 3.0, **kw}


def card(seconds=3.0, **kw):
    return {"card": {"title": "My App", **kw}, "seconds": seconds}


def board(*parts, **kw):
    return {"fps": 30, "fade": 0.5, "parts": list(parts), **kw}


class ResolveShot(unittest.TestCase):
    def test_from_and_to_count_from_the_nth_event(self):
        got = trailer.resolve_shot(
            shot(event="level_up", nth=2, **{"from": -1.5, "to": 2.0}), EVENTS, 20.0
        )
        self.assertEqual(got, (8.0, 11.5))

    def test_nth_defaults_to_the_first(self):
        got = trailer.resolve_shot(shot(event="level_up"), EVENTS, 20.0)
        self.assertEqual(got, (4.0, 7.0))

    def test_without_an_event_the_times_are_recording_seconds(self):
        self.assertEqual(
            trailer.resolve_shot(shot(**{"from": 1, "to": 5}), [], 20.0), (1, 5)
        )

    def test_a_missing_event_names_the_ones_that_were_logged(self):
        # What a re-recording after an app change looks like: the anchor is gone.
        with self.assertRaisesRegex(trailer.Fail, r"boss #1.*level_up x2"):
            trailer.resolve_shot(shot(event="boss"), EVENTS, 20.0)
        with self.assertRaisesRegex(trailer.Fail, r"level_up #3"):
            trailer.resolve_shot(shot(event="level_up", nth=3), EVENTS, 20.0)

    def test_a_shot_outside_the_recording_fails(self):
        for part in (
            shot(event="start", **{"from": -1.0}),
            shot(event="game_over", to=9.0),
            shot(**{"from": 3.0, "to": 3.0}),
        ):
            with self.assertRaisesRegex(trailer.Fail, "outside"):
                trailer.resolve_shot(part, EVENTS, 20.0)


class Timeline(unittest.TestCase):
    def test_parts_overlap_by_the_fade(self):
        # 3 s card, 4 s shot, 3 s card, two 0.5 s crossfades: 9 s.
        starts, total = trailer.timeline([90, 120, 90], 15)
        self.assertEqual(starts, [0, 75, 180])
        self.assertEqual(total, 270)

    def test_a_part_shorter_than_its_fades_fails(self):
        with self.assertRaisesRegex(trailer.Fail, "part 2"):
            trailer.timeline([90, 30, 90], 15)


class ReadingTime(unittest.TestCase):
    def test_a_long_caption_on_a_short_shot_is_reported(self):
        text = "Forty five characters of caption to read here"
        self.assertRegex(trailer.reading_issue(text, 2.5, 2.0), r"2\.5 s.*3\.0 s")
        self.assertIsNone(trailer.reading_issue(text, 3.0, 2.0))

    def test_every_part_has_a_minimum_hold(self):
        self.assertRegex(trailer.reading_issue("", 1.0, 2.0), r"1\.0 s.*2\.0 s")
        self.assertIsNone(trailer.reading_issue("Hi", 2.0, 2.0))


class Storyboard(unittest.TestCase):
    def load(self, data):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "sb.json"
            path.write_text(json.dumps(data))
            return trailer.load_storyboard(path)

    def test_defaults_are_filled_in(self):
        sb = self.load({"parts": [card(), shot(caption="Go")]})
        self.assertEqual((sb["size"], sb["fps"], sb["fade"]), ("1920x1080", 30, 0.4))
        self.assertEqual(sb["loudness"], {"lufs": -16, "true_peak": -1.5})

    def test_project_settings_pass_through(self):
        self.load(board(card(), project={"seed": 4217, "browser": "firefox"}))

    def test_a_typo_is_an_error_not_a_missing_caption(self):
        with self.assertRaisesRegex(trailer.Fail, "captoin"):
            self.load(board(shot(captoin="Go")))
        with self.assertRaisesRegex(trailer.Fail, "target_second"):
            self.load(board(card(), target_second=[1, 2]))
        with self.assertRaisesRegex(trailer.Fail, "subtitel"):
            self.load(board(card(subtitel="x")))

    def test_required_fields(self):
        for bad in (
            board(),
            board({"recording": "run", "from": 1}),
            board({"card": {"subtitle": "no title"}, "seconds": 3}),
            board({"card": {"title": "no seconds"}}),
            board(card(), size="1921x1080"),
            board(card(), fps=29.97),
            board(card(), fps=0),
            board(card(float("inf"))),
            {"parts": 3},
            {"parts": card()},
            board(card(), size="0x1080"),
            board(card(), target_seconds=30),
            board(card(), loudness={"lufs": "-16"}),
            board(card(subtitle=3)),
            board(shot(to="3")),
            board(shot(event="start", nth=1.5)),
        ):
            with self.assertRaises(trailer.Fail):
                self.load(bad)


class Events(unittest.TestCase):
    def read(self, text):
        with tempfile.TemporaryDirectory() as d:
            path = Path(d) / "run.jsonl"
            path.write_text(text)
            return trailer.read_events(path)

    def test_lines_without_an_event_are_skipped_and_times_sorted(self):
        got = self.read(
            '{"seed": 4217}\n\n{"t": 2, "event": "b", "x": 1}\n{"t": 0.5, "event": "a"}\n'
        )
        self.assertEqual(got, [(0.5, "a"), (2.0, "b")])

    def test_a_broken_line_is_named(self):
        with self.assertRaisesRegex(trailer.Fail, "run.jsonl:2"):
            self.read('{"t": 1, "event": "a"}\n{"t": 2, "eve\n')
        with self.assertRaisesRegex(trailer.Fail, "run.jsonl:1"):
            self.read('{"event": "no time"}\n')


class MagickText(unittest.TestCase):
    def test_escapes_what_imagemagick_would_expand(self):
        self.assertEqual(trailer.magick_text("100% done"), "100%% done")
        self.assertEqual(trailer.magick_text("@home"), "\\@home")
        self.assertEqual(trailer.magick_text("C:\\new"), "C:\\\\new")


if __name__ == "__main__":
    unittest.main()
