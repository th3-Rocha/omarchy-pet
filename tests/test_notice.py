"""What the pet notices, from the events Hyprland sends."""
import importlib.util, json, os, pathlib, re, sys, unittest
sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("notice", os.path.join(HERE, "../bin/notice.py"))
notice = importlib.util.module_from_spec(spec); spec.loader.exec_module(notice)


class Events(unittest.TestCase):
    def feed(self, *lines, step=0.1):
        n = notice.Notice()
        n.windows = {"f": "x"}
        return [w for i, line in enumerate(lines) if (w := n.hyprland(line, i * step))]

    def test_windows_and_layers(self):
        self.assertEqual(self.feed("openwindow>>a,1,com.mitchellh.ghostty,secret title", "openlayer>>omarchy-menu", "openwindow>>b,1,steam_app_42,x",
                                   "fullscreen>>1", "fullscreen>>0", "screencast>>1,0"), ["terminal", "menu", "game", "unfullscreen", "cast"])

    def test_screensaver_on_two_monitors_wakes_once(self):
        self.assertEqual(self.feed("openwindow>>a,1,org.omarchy.screensaver,", "openwindow>>b,2,org.omarchy.screensaver,", "closewindow>>a", "closewindow>>b"), ["wake"])
        self.assertEqual(self.feed("openlayer>>omarchy-screensaver", "closelayer>>omarchy-screensaver"), ["wake"])

    def test_bursts(self):
        flips = [f"workspacev2>>{i % 3},x" for i in range(7)]
        self.assertEqual(self.feed(*flips), ["flip"])
        self.assertEqual(self.feed(*flips, step=5), [])

    def test_themes(self):
        n = notice.Notice()
        self.assertEqual([n.theme(i * 60) for i in range(4)], ["theme"] * 3 + ["themes"])


class Lines(unittest.TestCase):
    def test_every_language_has_every_remark(self):
        source = pathlib.Path(HERE, "../bin/notice.py").read_text()
        ids = set(json.loads(pathlib.Path(HERE, "../remarks/en.json").read_text()))
        self.assertEqual(len(ids - {"silence"}), 50)
        self.assertEqual(set(json.loads(pathlib.Path(HERE, "../bin/deeds.json").read_text())), ids)
        for what in ids - {"silence", "throw", "unlock"}:
            self.assertRegex(source, f'["\\\']{what}["\\\']')
        files = list(pathlib.Path(HERE, "../remarks").glob("*.json"))
        self.assertEqual(len(files), 10)
        for file in files:
            lines = json.loads(file.read_text())
            self.assertEqual(set(lines), ids, file.name)
            for line in sum(lines.values(), []):
                self.assertTrue(line.strip() and line.count("§") <= 1 and len(line) < 160, line)


if __name__ == "__main__":
    unittest.main()
