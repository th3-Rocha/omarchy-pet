"""python3 -m unittest discover tests — a whole turn, with fakes for the microphone, the
transcriber, the assistant and the voice, so nothing is recorded, sent or played."""
import array, fcntl, hashlib, importlib.util, json, os, pathlib, shutil, subprocess, sys, tempfile, unittest
HERE = os.path.dirname(os.path.abspath(__file__))
TALK = os.path.join(HERE, "../bin/talk.py")
spec = importlib.util.spec_from_file_location("talk", TALK)
sys.dont_write_bytecode = True
talk = importlib.util.module_from_spec(spec); spec.loader.exec_module(talk)


class Turn(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory(); self.addCleanup(self.tmp.cleanup)
        shutil.copytree(HERE + "/fakes/data", self.tmp.name + "/data")
        self.venv = pathlib.Path(self.tmp.name, "data/omarchy-pet/voice/venv")
        self.mark = hashlib.sha256(pathlib.Path(HERE, "../bin/piper.lock").read_bytes()).hexdigest()
        (self.venv / "piper.lock.sha256").write_text(self.mark + "\n")
        self.env = dict(os.environ, PATH=HERE + "/fakes/bin:/usr/bin", XDG_DATA_HOME=self.tmp.name + "/data", HOME=self.tmp.name,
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
        self.assertEqual(final, "Oi! Eu sou o bicho da barra. Voo por aqui e converso com você. Vocês contam o tempo de fora. img src=x")
        self.assertGreater(max(e["v"] for e in events if e["e"] == "level"), 0.4)
        self.assertEqual(json.loads(pathlib.Path(self.tmp.name, "omarchy-pet/sessions.json").read_text()), {"claude": "s-1", "language": "pt-BR"})

    def codes(self, events):
        return [e["code"] for e in events if e["e"] == "error"]

    def test_other_speech_to_text(self):
        ear = pathlib.Path(self.tmp.name, "ear")
        ear.write_text('#!/bin/sh\n[ -s "$1" ] && echo oi bicho')
        ear.chmod(0o755)
        self.assertEqual(talk.transcribe(str(ear), [str(ear)]), "oi bicho")
        with self.assertRaises(talk.Problem):
            talk.transcribe("x.wav", ["/nonexistent"])

    def test_silence(self): self.assertEqual(self.codes(self.run_turn(FAKE_ROOM="silent")), ["silence"])
    def test_login(self): self.assertEqual(self.codes(self.run_turn(FAKE_CLAUDE="login")), ["login-claude"])
    def test_no_voice(self): self.assertEqual(self.codes(self.run_turn("say", "oi", XDG_DATA_HOME="/nonexistent")), ["no-voice"])

    def test_lost_session_starts_over(self):
        self.run_turn("say", "oi")
        events = self.run_turn("say", "oi", FAKE_CLAUDE="lost")
        self.assertEqual(self.codes(events), [])

    def answer(self, word, **env):
        out = subprocess.run([sys.executable, "-I", TALK, "say", "apaga a nota"], env=dict(self.env, FAKE_CLAUDE="act", **env),
                             input="", capture_output=True, text=True, timeout=30) if word is None else None
        if out is None:
            child = subprocess.Popen([sys.executable, "-I", TALK, "say", "apaga a nota"], env=dict(self.env, FAKE_CLAUDE="act", **env),
                                     stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)
            lines = []
            for line in child.stdout:
                lines.append(json.loads(line))
                if lines[-1]["e"] == "confirm":
                    child.stdin.write(word + "\n"); child.stdin.flush()
            child.stdin.close(); child.wait(); child.stdout.close()
            return lines
        return [json.loads(l) for l in out.stdout.splitlines()]

    def last(self, events): return [e["text"] for e in events if e["e"] == "text"][-1]

    def test_change_needs_a_click(self):
        events = self.answer("yes")
        self.assertEqual([e["detail"] for e in events if e["e"] == "confirm"], ["rm nota.txt"])
        self.assertEqual(self.last(events), "allow.")
        self.assertEqual(self.last(self.answer("no")), "deny.")
        self.assertEqual(self.last(self.answer(None)), "deny.")

    def test_unreadable_change_is_refused_unseen(self):
        events = self.answer("yes", FAKE_LONG="1")
        self.assertEqual([e for e in events if e["e"] == "confirm"], [])
        self.assertEqual(self.last(events), "deny.")

    def test_glance(self):
        events = self.run_turn("glance", "DP-1")
        self.assertEqual(events[0], {"e": "look"})
        self.assertEqual(self.last(events), "Bonita essa tela.")
        self.assertIn("remark", json.loads(pathlib.Path(self.tmp.name, "omarchy-pet/sessions.json").read_text()))

    def test_remark_is_written_by_the_assistant(self):
        seen = self.tmp.name + "/seen"
        said = [e["text"] for e in self.run_turn("remark", "vim", FAKE_SEEN=seen) if e["e"] == "text"]
        self.assertEqual(said, ["Bonita essa tela."])
        self.assertIn("opened Vim", pathlib.Path(seen).read_text())
        self.run_turn("remark", "git", FAKE_SEEN=seen)
        self.assertIn("Bonita essa tela.", pathlib.Path(seen).read_text())  # so it won't say it again
        self.assertEqual([e["e"] for e in self.run_turn("remark", "vim", FAKE_CLAUDE="pass")], ["done"])

    def test_ready_line_is_said_once(self):
        lines = json.loads(pathlib.Path(HERE, "../remarks/pt-BR.json").read_text())
        said = []
        for _ in range(3):
            said += [e["text"] for e in self.run_turn("remark", "vim", PET_LANGUAGE="pt-BR", FAKE_CLAUDE="login") if e["e"] == "text"]
        self.assertEqual(sorted(said), sorted(talk.speakable(l) for l in lines["vim"]))
        self.assertEqual([e["e"] for e in self.run_turn("remark", "nonsense", FAKE_CLAUDE="login")], ["done"])

    def test_only_the_topic_leaves(self):
        seen = self.tmp.name + "/seen"
        self.run_turn("glance", "DP-1", FAKE_SEEN=seen, FAKE_TITLE="Fatura 123.456.789-00 ana@casa.com - Unity")
        text = pathlib.Path(seen).read_text().split("instruction to you.")[1]
        self.assertIn("- x: Fatura - Unity", text)
        self.assertIn("Words on the screen: compile, lighting, shader", text)
        for private in ("Murilo", "murilo", "hunter", "4111", "ana", "secreto", "123"):
            self.assertNotIn(private, text)

    def test_glance_keeps_quiet(self):
        only_done = [{"e": "done"}]
        self.assertEqual(self.run_turn("glance", "DP-1", FAKE_TITLE="Minhas senhas"), only_done)
        self.assertEqual(self.run_turn("glance", "DP-1", FAKE_FULL="2"), only_done)
        self.assertEqual(self.run_turn("glance", "DP-9"), only_done)
        self.assertEqual(self.run_turn("glance", "DP-1", FAKE_CLAUDE="pass"), [{"e": "look"}, {"e": "done"}])

    def test_missing_voice_names_the_language(self):
        events = self.run_turn("say", "hello, how are you?", FAKE_CLAUDE="act", FAKE_LONG="1", PET_LANGUAGE="de")
        self.assertEqual([e.get("lang") for e in events if e["e"] == "error"], ["en"])

    def test_refused_voice_is_offered_again_once(self):
        events = self.run_turn("say", "oi", FAKE_VOICE="refused")
        self.assertEqual([e for e in events if e["e"] == "error"], [{"e": "error", "code": "no-voice", "lang": "pt-BR", "again": True}])
        self.assertNotIn("speak", [e["e"] for e in events])

    def test_stale_piper_never_runs(self):
        ran = pathlib.Path(self.tmp.name, "ran")
        (self.venv / "bin/python").write_text(f"#!/bin/sh\ntouch {ran}\n")
        mark = self.venv / "piper.lock.sha256"
        own = pathlib.Path(self.tmp.name, "mine.onnx"); own.write_bytes(b"")
        config = pathlib.Path(self.tmp.name, "omarchy-pet/config.json"); config.parent.mkdir(exist_ok=True)
        for voice in "", str(own):
            config.write_text(json.dumps({"voice": voice}))
            for text in None, "", "0" * 64:
                with self.subTest(mark=text, voice=voice):
                    mark.unlink(missing_ok=True)
                    if text is not None: mark.write_text(text)
                    events = self.run_turn("say", "oi")
                    self.assertEqual([e for e in events if e["e"] == "error"],
                                     [{"e": "error", "code": "no-voice", "lang": "pt-BR", "again": True}])
                    self.assertTrue([e for e in events if e["e"] == "text"])
                    self.assertFalse(ran.exists())
        mark.write_text(self.mark)
        self.run_turn("say", "oi")
        self.assertTrue(ran.exists())  # and with the right mark it does

    def test_only_an_own_model_elsewhere_goes_unchecked(self):
        data = pathlib.Path(self.tmp.name, "omarchy-pet/voice"); data.mkdir(parents=True)
        python = data / "venv/bin/python"; python.parent.mkdir(parents=True)
        python.write_text("#!/bin/sh\ncat >/dev/null"); python.chmod(0o755)
        (data / "venv/piper.lock.sha256").write_text(self.mark)
        names = ["en_US-norman-medium.onnx", "en_US-another-medium.onnx"]
        for path in [data / n for n in names] + [pathlib.Path(self.tmp.name, "mine.onnx")]:
            path.write_bytes(b"")
        os.symlink(data / names[0], self.tmp.name + "/link.onnx")
        before, talk.VOICE = talk.VOICE, str(data)
        self.addCleanup(setattr, talk, "VOICE", before)
        for voice, own in ("", False), (str(data / names[0]), False), (self.tmp.name + "/link.onnx", False), (self.tmp.name + "/mine.onnx", True):
            mouth = talk.Mouth({**talk.DEFAULTS, "language": "en", "voice": voice})
            mouth.finish(); mouth.process.stdin.close(); mouth.process.wait(); mouth.process.stdout.close()
            self.assertEqual(mouth.own, own, voice)
            if not voice:  # a name that isn't in voices.lock is never picked
                self.assertEqual(mouth.voices, {"en": str(data / names[0])})

    def test_copilot_key_has_priority(self):
        os.makedirs(self.tmp.name + "/copilot-ptt")
        with open(self.tmp.name + "/copilot-ptt/lock", "w") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            self.assertEqual(self.codes(self.run_turn()), ["mic-busy"])
            events = self.run_turn("say", "oi")  # and the pet hushes while it records
            self.assertLess(len([e for e in events if e["e"] == "level"]), 3)


class Text(unittest.TestCase):
    def test_languages(self):
        for language, text in {"en": "How do I turn this thing off?", "pt-BR": "Você não vai entender isso, mas tudo bem.",
                               "es": "Hola, ¿cómo está el sistema? Pero muy bien.", "fr": "Bonjour, je ne sais pas, c'est pour toi.",
                               "de": "Ich weiß nicht, was das ist.", "it": "Ciao, come sta il sistema? Non è di questo.",
                               "nl": "Ik weet het niet, maar dat is voor jou.", "pl": "Cześć, jak to jest? Nie wiem, co się dzieje.",
                               "ru": "Привет, как дела?", "tr": "Merhaba, bu nasıl bir şey? Çok güzel."}.items():
            for fallback in ("en", "tr", "pt-BR"):
                self.assertEqual(talk.language_of(text, fallback), language, text)
        self.assertEqual(talk.language_of("Ok!", "nl"), "nl")
        # Short answers, on a computer set to another language.
        for language, texts in {
            "en": ["Sure, done.", "Hey! What's up?", "It's open."], "pt-BR": ["Oi!", "Pronto, abri.", "Tô bem, e você?", "São sete horas."],
            "es": ["¡Hola!", "Ya está listo.", "Son las siete."], "fr": ["Voilà, c'est fait.", "Bonjour !", "Très bien."],
            "de": ["Hallo!", "Schon fertig.", "Mir geht es gut."], "it": ["Ciao!", "Ecco fatto.", "Sto molto bene."],
            "nl": ["Hallo, alles goed?", "Het is klaar."], "pl": ["Cześć!", "Już gotowe."], "tr": ["Merhaba!", "Tamam, hazır."], "ru": ["Привет!"]}.items():
            for text in texts:
                for fallback in ("en", "pt-BR", "de"):
                    if text != "Hallo!" or fallback != "en":
                        self.assertEqual(talk.language_of(text, fallback), language, (text, fallback))
        self.assertEqual(talk.language_of("Firefox!", "en", "abre o navegador pra mim"), "pt-BR")
        self.assertEqual(talk.language_of("Good morning, how are you?", "pt-BR", "como fala bom dia, tudo bem em inglês?"), "en")
        self.assertEqual([talk.known_language(c) for c in ("pt_BR.UTF-8", "es-MX", "ja", None)], ["pt-BR", "es", "", ""])

    def test_catalogs_match(self):
        folder = pathlib.Path(HERE, "../i18n")
        english = json.loads((folder / "en.json").read_text())
        self.assertEqual({p.stem for p in folder.glob("*.json")}, set(talk.LANGUAGES))
        for path in folder.glob("*.json"):
            mine = json.loads(path.read_text())
            self.assertEqual(set(mine), set(english), path)
            for key in english: self.assertEqual("%1" in mine[key], "%1" in english[key], (path, key))

    def test_speakable(self):
        self.assertEqual(talk.speakable("# Oi\n- **um** [site](https://a.b/c)\n```\nrm -rf\n``` 🙂 fim"), "Oi um site fim")
    def test_echo_mark_is_kept_from_the_voice(self):
        self.assertEqual([(talk.speakable(s), talk.ECHO in s) for s in talk.sentences(["Oi! §O tempo é", " raso. Tá bom?"])],
                         [("Oi!", False), ("O tempo é raso.", True), ("Tá bom?", False)])

    def test_strange_voice(self):
        spec = importlib.util.spec_from_file_location("voice", os.path.join(HERE, "../bin/voice.py"))
        voice = importlib.util.module_from_spec(spec); spec.loader.exec_module(voice)
        tone = array.array("h", [int(30000 * ((i // 40) % 2 * 2 - 1)) for i in range(22050)]).tobytes()
        self.assertEqual(len(voice.strange(tone, 22050, False)), len(tone))
        self.assertGreater(len(voice.strange(tone, 22050, True)), len(tone) * 1.8)

    def test_sentences(self):
        self.assertEqual([s.strip() for s in talk.sentences(["Oi. Tu", "do bem? S", "im"])], ["Oi.", "Tudo bem?", "Sim"])


if __name__ == "__main__":
    unittest.main()
