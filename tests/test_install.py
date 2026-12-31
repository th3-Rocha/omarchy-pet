"""bin/install-voice.sh takes only the files in voices.lock. A fake curl stands in for the network."""
import hashlib, os, shutil, stat, subprocess, tempfile, unittest

BIN = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "bin")


class Install(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        for d in "bin", "fake", "data/omarchy-pet/voice/venv/bin":
            os.makedirs(f"{self.tmp.name}/{d}")
        self.voice = self.tmp.name + "/data/omarchy-pet/voice"
        shutil.copy(BIN + "/install-voice.sh", self.tmp.name + "/bin")
        with open(self.tmp.name + "/bin/piper.lock", "w") as lock:
            lock.write("piper-tts==1\n")
        self.lock = hashlib.sha256(b"piper-tts==1\n").hexdigest()
        self.mark = self.voice + "/venv/piper.lock.sha256"
        self.program(self.voice + "/venv/bin/python", "")  # Piper is there already
        self.put_mark(self.lock)
        # Stands in for uv: makes a venv, and fails or is killed halfway through the packages when told to.
        self.program(self.tmp.name + "/fake/uv", '''echo "$*" >>"$0.log"
if [[ $1 == venv ]]; then
  to=${@: -1}; [[ -e $to ]] && exit 9
  mkdir -p "$to/bin"; printf '#!/bin/bash\\n' >"$to/bin/python"; chmod +x "$to/bin/python"
else
  touch "$XDG_DATA_HOME/omarchy-pet/voice/venv/half"
  [[ -f ${0%/*}/broken ]] && exit 1
  [[ -f ${0%/*}/killed ]] && { kill -9 $(ps -o ppid= $PPID) $PPID; exit 1; }
  exit 0
fi
''')
        self.files = {"xx-a.onnx.json": b"{}", "xx-a.onnx": b"voice" * 1000}
        with open(self.tmp.name + "/bin/voices.lock", "w") as lock:
            lock.write("commit " + "a" * 40 + "\n")
            for name, data in self.files.items():
                lock.write(f"en x/{name} {hashlib.sha256(data).hexdigest()} {len(data)}\n")

    def put_mark(self, text):
        with open(self.mark, "w") as f:
            f.write(text + "\n")

    def uv(self):
        try:
            with open(self.tmp.name + "/fake/uv.log") as log:
                return log.read().splitlines()
        except FileNotFoundError:
            return []

    def program(self, path, body):
        with open(path, "w") as f:
            f.write("#!/bin/bash\n" + body)
        os.chmod(path, 0o755)

    def install(self, sent, *languages):
        for name, data in sent.items():
            with open(f"{self.tmp.name}/fake/{name}", "wb") as f:
                f.write(data)
        self.program(self.tmp.name + "/fake/curl", 'url=${@: -1}; echo "$*" >>"$0.log"\n'
                     '[[ -f ${0%/*}/endless && $url == *.onnx ]] && exec yes\ncat "${0%/*}/${url##*/}"\n')
        return subprocess.run([self.tmp.name + "/bin/install-voice.sh", "--yes", *languages], capture_output=True, text=True, timeout=20,
                              env={"PATH": self.tmp.name + "/fake:" + os.environ["PATH"], "HOME": self.tmp.name, "XDG_DATA_HOME": self.tmp.name + "/data"})

    def there(self):
        return sorted(f for f in os.listdir(self.voice) if f != "venv")

    def test_right_files(self):
        self.assertEqual(self.install(self.files).returncode, 0)
        self.assertEqual(self.there(), sorted(self.files))
        self.assertEqual(stat.S_IMODE(os.stat(self.voice + "/xx-a.onnx").st_mode), 0o644)
        with open(self.tmp.name + "/fake/curl.log") as log:
            for call in log.read().splitlines():
                self.assertIn("/resolve/" + "a" * 40 + "/", call)
                self.assertIn("--max-time", call)
                self.assertIn("--max-filesize", call)

    def test_changed_file_is_refused(self):
        run = self.install({**self.files, "xx-a.onnx": b"other" * 1000})
        self.assertNotEqual(run.returncode, 0)
        self.assertEqual(self.there(), ["xx-a.onnx.json"])

    def test_endless_file_is_cut(self):
        run = self.install({**self.files, "endless": b""})
        self.assertNotEqual(run.returncode, 0)
        self.assertEqual(self.there(), ["xx-a.onnx.json"])

    def test_old_file_that_does_not_match_is_replaced(self):
        with open(self.voice + "/xx-a.onnx", "wb") as f:
            f.write(b"old")
        self.assertEqual(self.install(self.files).returncode, 0)
        with open(self.voice + "/xx-a.onnx", "rb") as f:
            self.assertEqual(f.read(), self.files["xx-a.onnx"])

    def test_marked_piper_is_kept(self):
        run = self.install(self.files)
        self.assertEqual((run.returncode, self.uv()), (0, []))
        self.assertNotIn("pypi.org", run.stdout)

    def test_other_piper_is_built_again(self):
        for mark in None, "", "0" * 64:
            with self.subTest(mark):
                open(self.voice + "/venv/old", "w").close()
                os.remove(self.mark) if mark is None else self.put_mark(mark)
                before = len(self.uv())
                run = self.install(self.files)
                self.assertEqual(run.returncode, 0, run.stderr)
                self.assertIn("pypi.org", run.stdout)
                self.assertFalse(os.path.exists(self.voice + "/venv/old"))
                made, filled = self.uv()[before:]
                self.assertTrue(made.startswith("venv "))
                self.assertIn("--require-hashes", filled)
                self.assertIn("--no-cache", filled)
                with open(self.mark) as f:
                    self.assertEqual(f.read().strip(), self.lock)

    def test_piper_cut_short_has_no_mark(self):
        self.assertEqual(self.install(self.files).returncode, 0)
        for how in "broken", "killed":
            with self.subTest(how):
                self.put_mark("0" * 64)
                self.assertEqual(self.install({how: b""}).returncode, {"broken": 1, "killed": -9}[how])
                self.assertFalse(os.path.exists(self.mark))
                self.assertTrue(os.path.exists(self.voice + "/venv/half"))
                self.assertEqual(self.there(), sorted(self.files))  # the voices stay
                os.remove(f"{self.tmp.name}/fake/{how}")
                self.assertEqual(self.install(self.files).returncode, 0)  # and the next run starts over
                self.assertFalse(len(self.uv()) % 2)
                with open(self.mark) as f:
                    self.assertEqual(f.read().strip(), self.lock)

    def test_unknown_language(self):
        for language in "zz", ".*", "commit":
            self.assertEqual(self.install(self.files, language).returncode, 2, language)
        self.assertEqual(self.there(), [])


if __name__ == "__main__":
    unittest.main()
