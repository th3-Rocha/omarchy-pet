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
        self.program(self.voice + "/venv/bin/piper", "")  # Piper is there already
        self.files = {"xx-a.onnx.json": b"{}", "xx-a.onnx": b"voice" * 1000}
        with open(self.tmp.name + "/bin/voices.lock", "w") as lock:
            lock.write("commit " + "a" * 40 + "\n")
            for name, data in self.files.items():
                lock.write(f"en x/{name} {hashlib.sha256(data).hexdigest()} {len(data)}\n")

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

    def test_unknown_language(self):
        for language in "zz", ".*", "commit":
            self.assertEqual(self.install(self.files, language).returncode, 2, language)
        self.assertEqual(self.there(), [])


if __name__ == "__main__":
    unittest.main()
