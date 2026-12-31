"""bin/voice.py loads only the files in voices.lock. A stand-in for Piper says what it was given."""
import hashlib, json, os, shutil, subprocess, sys, tempfile, unittest

VOICE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "bin", "voice.py")
FAKES = """
import runpy, sys, types
def session(model, providers): log("session", model); return model
def log(*what): print(*what, file=sys.stderr)
class Voice:
    def __init__(self, config, session): log("config", config)
    @staticmethod
    def load(path): log("unchecked", path); return Voice(None, None)
    def synthesize(self, text, syn_config): yield types.SimpleNamespace(audio_int16_bytes=b"ab" * 50, sample_rate=22050)
sys.modules["onnxruntime"] = types.SimpleNamespace(InferenceSession=session)
sys.modules["piper_tts"] = types.SimpleNamespace(PiperVoice=Voice, SynthesisConfig=lambda **_: None,
                                                 PiperConfig=types.SimpleNamespace(from_dict=lambda d: d))
sys.argv = sys.argv[1:]
runpy.run_path(sys.argv[0], run_name="__main__")
"""


class Runtime(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        shutil.copy(VOICE, self.tmp.name)
        self.model = self.tmp.name + "/en_US-a-medium.onnx"
        self.files = {self.model: b"model", self.model + ".json": b'{"good": 1}'}
        with open(self.tmp.name + "/voices.lock", "w") as lock:
            lock.write("# comment\ncommit " + "a" * 40 + "\n")
            for path, data in self.files.items():
                self.write(path, data)
                lock.write(f"en x/{os.path.basename(path)} {hashlib.sha256(data).hexdigest()} {len(data)}\n")

    def write(self, path, data):
        with open(path, "wb") as f:
            f.write(data)

    def speak(self, model=None, first=True, own=False):
        model = model or self.model
        run = subprocess.run([sys.executable, "-I", "-c", FAKES, self.tmp.name + "/voice.py", "piper-plain", "1", model if first else "", *(["own"] if own else [])],
                             input=json.dumps({"text": "hi", "voice": model}).encode() + b"\n", capture_output=True, timeout=20)
        self.assertEqual(run.returncode, 0, run.stderr)
        return json.loads(run.stdout.splitlines()[0]), run.stderr.decode()

    def refused(self, *args):
        for first in True, False:
            head, log = self.speak(*args, first=first)
            self.assertEqual((head["bytes"], head.get("refused")), (0, True))
            self.assertIn("Run install-voice.sh again", log)
            self.assertNotIn("session", log)
            self.assertNotIn("unchecked", log)

    def test_pinned_voice_loads_from_the_checked_bytes(self):
        head, log = self.speak()
        self.assertGreater(head["bytes"], 0)
        self.assertNotIn("refused", head)
        self.assertIn("session b'model'", log)
        self.assertIn("config {'good': 1}", log)

    def test_same_size_other_content(self):
        for path, data in self.files.items():
            with self.subTest(path):
                self.write(path, data[::-1])
                self.refused()
                self.write(path, data)

    def test_other_size(self):
        for path, data in self.files.items():
            for other in data + b" ", data[:-1], b"":
                with self.subTest(path, other=other):
                    self.write(path, other)
                    self.refused()
            self.write(path, data)

    def test_missing(self):
        for path, data in self.files.items():
            with self.subTest(path):
                os.remove(path)
                self.refused()
                self.write(path, data)

    def test_name_that_is_not_pinned(self):
        other = self.tmp.name + "/en_US-b-medium.onnx"
        for end in "", ".json":
            shutil.copy(self.model + end, other + end)
        self.refused(other)

    def test_own_model(self):
        head, log = self.speak(self.tmp.name + "/mine.onnx", own=True)
        self.assertGreater(head["bytes"], 0)
        self.assertIn("unchecked", log)


if __name__ == "__main__":
    unittest.main()
