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
        starts, total = trailer.timeline([90, 120, 90], [0, 15, 15])
        self.assertEqual(starts, [0, 75, 180])
        self.assertEqual(total, 270)

    def test_a_part_shorter_than_its_fades_fails(self):
        with self.assertRaisesRegex(trailer.Fail, "part 2"):
            trailer.timeline([90, 30, 90], [0, 15, 15])

    def test_hard_cuts_do_not_overlap(self):
        parts = [card(), shot(fade=0), {**card(), "fade": 1}]
        fades = trailer.fade_frames(parts, 0.5, 30)
        self.assertEqual(fades, [0, 0, 30])
        self.assertEqual(trailer.timeline([90, 2, 90], [0, 0, 0]), ([0, 90, 92], 182))
        self.assertEqual(trailer.timeline([90, 90, 90], fades), ([0, 90, 150], 240))

    def test_only_the_first_part_that_asks_for_it_fades_from_black(self):
        self.assertEqual(trailer.fade_frames([card()], 0.5, 30), [0])
        self.assertEqual(trailer.fade_frames([{**card(), "fade": 0.5}], 0.5, 30), [15])

    def test_a_fade_under_one_frame_is_an_error(self):
        with self.assertRaisesRegex(trailer.Fail, "at least one frame"):
            trailer.fade_frames([card(), {**card(), "fade": 0.01}], 0.5, 30)


class Languages(unittest.TestCase):
    BOARD = {
        "languages": ["en", "fi"],
        "parts": [
            {
                "image": "title-{lang}.png",
                "seconds": 3,
                "caption": {"en": "Hi", "fi": "Hei"},
            },
            {"recording": "run", "from": 0, "to": 3, "caption": "Oulu"},
        ],
        "project": {"caption": {"any": "thing"}},
    }

    def test_texts_and_file_names_follow_the_language(self):
        got = trailer.localised(self.BOARD, "fi")
        self.assertEqual(got["parts"][0]["image"], "title-fi.png")
        self.assertEqual([p["caption"] for p in got["parts"]], ["Hei", "Oulu"])
        self.assertEqual(got["project"], self.BOARD["project"])

    def test_a_missing_language_is_an_error(self):
        with self.assertRaisesRegex(trailer.Fail, "no 'sv' text"):
            trailer.localised(self.BOARD, "sv")
        with self.assertRaisesRegex(trailer.Fail, "'languages' is missing"):
            trailer.localised(self.BOARD, None)


class Sounds(unittest.TestCase):
    PARTS = [{"recording": "run", "id": "a"}, card(), {"recording": "run", "id": "b"}]
    SPANS = [(3.0, 5.0), (0.0, 3.0), (8.0, 11.0)]
    STARTS = [0.0, 2.0, 5.0]
    LOGS = {"run": [(4.0, "hit"), (4.2, "hit"), (6.0, "hit"), (10.0, "hit")]}

    def times(self, **cue):
        return trailer.event_times(
            {"file": "x", "event": "hit", **cue},
            "cue",
            self.PARTS,
            self.SPANS,
            self.STARTS,
            self.LOGS,
        )

    def test_events_move_with_their_shot_and_only_those_in_the_cut_count(self):
        for got, want in zip(self.times(every=True), [1.0, 1.2, 7.0], strict=True):
            self.assertAlmostEqual(got, want)
        self.assertEqual(self.times(every=True, min_gap=0.5), [1.0, 7.0])
        self.assertEqual(self.times(part="b"), [7.0])
        self.assertEqual(self.times(nth=3), [7.0])

    def test_an_event_outside_the_cut_is_an_error(self):
        with self.assertRaisesRegex(trailer.Fail, "not in the cut"):
            self.times(part="b", nth=2)

    def test_the_hit_lands_on_the_cue(self):
        span = trailer.sound_span
        self.assertEqual(
            span({"file": "x", "at": 4, "hit": 0.5}, "c", 1, 2, 20), (4.5, 0, 2)
        )
        self.assertEqual(
            span(
                {"file": "x", "at": 4, "hit": 1.5, "skip": 1, "until": 5}, "c", 1, 9, 20
            ),
            (4.5, 1, 1.5),
        )
        # The film starts inside the file.
        self.assertEqual(
            span({"file": "x", "at": 0, "hit": 0.5}, "c", 0, 2, 20), (0.0, 0.5, 1.5)
        )

    def test_a_loop_fills_its_place(self):
        cue = {"file": "x", "at": 0, "loop": True}
        self.assertEqual(trailer.sound_span(cue, "c", 0, 2, 20), (0, 0, 20))

    def test_a_sound_nobody_would_hear_is_an_error(self):
        with self.assertRaises(trailer.Fail):
            trailer.sound_span({"file": "x", "at": 0, "skip": 3}, "c", 0, 2, 20)

    def test_files_without_a_source_are_found(self):
        listed = "| `thud.wav` | CC0 |\n| `voice/en/` | recorded by us |"
        files = ["fx/thud.wav", "voice/en/where.wav", "voice/fi/where.wav", "tune.ogg"]
        self.assertEqual(trailer.unlisted(files, listed), files[2:])

    def test_a_file_is_not_listed_by_the_end_of_another_name(self):
        self.assertEqual(
            trailer.unlisted(["fx/beep.wav"], "footbeep.wav"), ["fx/beep.wav"]
        )
        self.assertEqual(trailer.unlisted(["fx/beep.wav"], "| beep.wav | me |"), [])

    def test_colours_of_a_recording_without_tags(self):
        assumed = ":in_color_matrix=bt709"
        for height, space, want in [
            (1080, None, assumed),
            (720, "unknown", assumed),
            (480, None, ""),
            (1080, "smpte170m", ""),
        ]:
            picture = {"height": height, **({"color_space": space} if space else {})}
            self.assertEqual(trailer.color_in(picture), want, picture)

    def test_a_part_of_one_frame(self):
        with self.assertRaisesRegex(trailer.Fail, "part 2 is 1 frame long"):
            trailer.timeline([30, 1, 30], [0, 0, 0])


class Overlaps(unittest.TestCase):
    def test_same_place_and_time(self):
        got = trailer.overlaps(
            [
                (2, 4, "bottom", "b"),
                (0, 2, "bottom", "a"),
                (3, 5, "bottom", "c"),
                (0, 9, "top", "t"),
            ]
        )
        self.assertEqual(got, [("b", "c")])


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
            board(
                card(), captions=[{"part": "nope", "at": 0, "until": 1, "text": "x"}]
            ),
            board(card(), captions=[{"at": 0, "until": 1}]),
            board(card(), cues=[{"file": "x.wav"}]),
            board(card(), cues=[{"file": "x.wav", "at": 1, "every": True}]),
            board(card(), cues=[{"file": "x.wav", "at": 1, "fade_in": -1}]),
            board(card(), cues=[{"file": "x.wav", "event": "a", "every": 1}]),
            board(card(), voice=[{"file": "x.wav", "at": 0, "until": 1}]),
            board(card(), captions=[{"at": 0, "until_part": "no", "text": "x"}]),
            board(
                {**card(), "id": "a"},
                captions=[{"at": 0, "until": 1, "until_part": "a", "text": "x"}],
            ),
            board(
                {**card(), "id": "a"},
                cues=[{"file": "x", "event": "e", "until_part": "a"}],
            ),
            board(card(subtitle={"en": "Hi"})),
            board(card(subtitle={"en": "Hi"}), languages=["en", "fi"]),
            board(card(), languages="en"),
            board({**card(), "id": "a"}, {**card(), "id": "a"}),
            board(card(), style={"position": "left"}),
            board(card(), style={"size": 40}),
            board(card(), style={"margin": "wide"}),
            board(card(), end_fade=-1),
        ):
            with self.assertRaises(trailer.Fail):
                self.load(bad)


class Ends(unittest.TestCase):
    def ends(self, name, **item):
        sb = {name: [item]}
        trailer.set_ends(sb, {"b": 4.0}, {"b": 6.0, "c": 9.0}, 12.0, Path("/nowhere"))
        return sb[name][0]

    def test_until_the_end_of_a_part(self):
        self.assertEqual(self.ends("cues", at=1, until_part="c")["until"], 9)
        cue = self.ends("cues", part="b", at=1, until_part="c")
        self.assertEqual(cue["until"], 5)
        self.assertNotIn("until_part", cue)

    def test_a_voice_line_ends_after_its_text_but_within_its_part(self):
        line = {"file": "x.wav", "part": "b"}
        short = self.ends("voice", **line, at=0.5, text="x" * 15)
        self.assertAlmostEqual(short["until"], 1.85)
        long = self.ends("voice", **line, at=0.5, text="x" * 60)
        self.assertEqual(long["until"], 2)

    def test_a_given_end_stays(self):
        line = self.ends("voice", file="x.wav", at=0, until=3, text="x")
        self.assertEqual(line["until"], 3)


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
