"""Run by test-voice-cues.sh."""

import importlib.util
import json
import math
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
import wave

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "voice_cues.py")
spec = importlib.util.spec_from_file_location("voice_cues", SCRIPT)
voice_cues = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = voice_cues
spec.loader.exec_module(voice_cues)

STUB = """#!{python}
import json, sys
open({log!r}, "w").write(json.dumps(sys.argv[1:]))
print(json.dumps({{"metadata": {{"duration": 2.0}}, "mouthCues": [{{"start": 0.0, "end": 2.0, "value": "A"}}]}}))
"""


def beeps(times, seconds=2.0, loud=12000):
    """A quiet tone with a louder 120 ms burst at each time."""
    rate = voice_cues.RATE
    return [
        int(
            (loud if any(abs(i / rate - t) < 0.06 for t in times) else 300)
            * math.sin(i * 0.2)
        )
        for i in range(int(rate * seconds))
    ]


class VoiceCues(unittest.TestCase):
    def test_stress_lands_on_the_loud_syllables(self):
        found = [
            s["time"]
            for s in voice_cues.stresses(voice_cues.loudness(beeps([0.5, 1.4])))
        ]
        self.assertEqual(len(found), 2)
        for got, want in zip(found, (0.5, 1.4)):
            self.assertAlmostEqual(got, want, delta=0.05)

    def test_close_syllables_count_once(self):
        self.assertEqual(
            len(voice_cues.stresses(voice_cues.loudness(beeps([0.5, 0.75])))), 1
        )

    def test_silence_has_no_stress(self):
        self.assertEqual(voice_cues.stresses(voice_cues.loudness([0] * 16000)), [])

    @unittest.skipUnless(shutil.which("ffmpeg"), "ffmpeg not found")
    def test_command(self):
        for language, text, recognizer in (
            ("en", "hello", "pocketSphinx"),
            ("fi", "hei", "phonetic"),
        ):
            with self.subTest(language), tempfile.TemporaryDirectory() as folder:
                audio, stub, log, out = (
                    os.path.join(folder, n)
                    for n in ("v.wav", "rhubarb", "log", "out.json")
                )
                samples = beeps([0.5, 1.4])
                with wave.open(audio, "wb") as file:
                    file.setparams((1, 2, voice_cues.RATE, 0, "NONE", ""))
                    file.writeframes(struct.pack(f"<{len(samples)}h", *samples))
                with open(stub, "w", encoding="utf-8") as file:
                    file.write(STUB.format(python=sys.executable, log=log))
                os.chmod(stub, 0o755)
                command = [
                    sys.executable,
                    SCRIPT,
                    audio,
                    out,
                    "--text",
                    text,
                    "--language",
                    language,
                    "--rhubarb",
                    stub,
                ]
                subprocess.run(command, check=True, capture_output=True)
                with open(out, encoding="utf-8") as file:
                    cues = json.load(file)
                with open(log, encoding="utf-8") as file:
                    sent = json.load(file)
                self.assertEqual(
                    cues["mouth"], [{"start": 0.0, "end": 2.0, "shape": "A"}]
                )
                self.assertEqual(len(cues["stress"]), 2)
                self.assertEqual(sent[sent.index("-r") + 1], recognizer)
                self.assertEqual("-d" in sent, language == "en")


if __name__ == "__main__":
    unittest.main()
