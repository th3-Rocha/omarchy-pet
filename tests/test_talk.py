"""python3 -m unittest discover tests — a whole turn, with fakes for the microphone, the
transcriber, the assistant and the voice, so nothing is recorded, sent or played."""
import fcntl, importlib.util, json, os, pathlib, subprocess, sys, tempfile, unittest
HERE = os.path.dirname(os.path.abspath(__file__))
TALK = os.path.join(HERE, "../plugin/bin/talk.py")
spec = importlib.util.spec_from_file_location("talk", TALK)
sys.dont_write_bytecode = True
talk = importlib.util.module_from_spec(spec); spec.loader.exec_module(talk)


class Turn(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(); self.addCleanup(self.tmp.cleanup)
        self.env = dict(os.environ, PATH=HERE + "/fakes/bin:/usr/bin", XDG_DATA_HOME=HERE + "/fakes/data", HOME=self.tmp.name,
                        XDG_CONFIG_HOME=self.tmp.name, XDG_STATE_HOME=self.tmp.name, XDG_RUNTIME_DIR=self.tmp.name)

    def run_turn(self, *args, **env):
        out = subprocess.run([sys.executable, "-I", TALK, *(args or ["turn"])], env=dict(self.env, **env), stdin=subprocess.PIPE,
                             capture_output=True, text=True, timeout=30)
        self.assertEqual(out.stderr, "")
        return [json.loads(l) for l in out.stdout.splitlines()]

    def test_whole_turn(self):
        events = self.run_turn()
        order = [e["e"] for e in events if e["e"] != "level"]
        for a, b in zip(["listen", "think", "heard", "text", "speak", "quiet", "done"], ["think", "heard", "text", "speak", "quiet", "done"]):
            self.assertLess(order.index(a), order.index(b), order)
        final = [e for e in events if e["e"] == "text"][-1]["text"]
        self.assertEqual(final, "Oi! Eu sou o bicho da barra. Voo por aqui e converso com você. img src=x")
        self.assertGreater(max(e["v"] for e in events if e["e"] == "level"), 0.4)
        self.assertEqual(json.loads(pathlib.Path(self.tmp.name, "omarchy-pet/sessions.json").read_text()), {"claude": "s-1"})

    def codes(self, events):
        return [e["code"] for e in events if e["e"] == "error"]

    def test_silence(self): self.assertEqual(self.codes(self.run_turn(FAKE_ROOM="silent")), ["silence"])
    def test_login(self): self.assertEqual(self.codes(self.run_turn(FAKE_CLAUDE="login")), ["login-claude"])
    def test_no_voice(self): self.assertEqual(self.codes(self.run_turn("say", "oi", XDG_DATA_HOME="/nonexistent")), ["no-voice"])

    def test_lost_session_starts_over(self):
        self.run_turn("say", "oi")
        events = self.run_turn("say", "oi", FAKE_CLAUDE="lost")
        self.assertEqual(self.codes(events), [])

    def test_copilot_key_has_priority(self):
        os.makedirs(self.tmp.name + "/copilot-ptt")
        with open(self.tmp.name + "/copilot-ptt/lock", "w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            self.assertEqual(self.codes(self.run_turn()), ["mic-busy"])
            events = self.run_turn("say", "oi")  # and the pet hushes while it records
            self.assertLess(len([e for e in events if e["e"] == "level"]), 3)


class Text(unittest.TestCase):
    def test_speakable(self):
        self.assertEqual(talk.speakable("# Oi\n- **um** [site](https://a.b/c)\n```\nrm -rf\n``` 🙂 fim"), "Oi um site fim")
    def test_sentences(self):
        self.assertEqual([s.strip() for s in talk.sentences(["Oi. Tu", "do bem? S", "im"])], ["Oi.", "Tudo bem?", "Sim"])


if __name__ == "__main__":
    unittest.main()
