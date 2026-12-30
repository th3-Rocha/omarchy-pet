"""The screen detector, on drawn screens."""
import importlib.util, os, sys, unittest
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location("eyes", os.path.join(os.path.dirname(os.path.abspath(__file__)), "../plugin/bin/eyes.py"))
eyes = importlib.util.module_from_spec(spec); spec.loader.exec_module(eyes)


def screen(*boxes, back=(24, 26, 32), size=(192, 108)):
    w, h = size
    rows = [bytearray(bytes(back) * w) for _ in range(h)]
    for x, y, bw, bh, color in boxes:
        for row in rows[y:y + bh]:
            row[3 * x:3 * (x + bw)] = bytes(color) * bw
    return eyes.parse_ppm(b"P6\n%d %d\n255\n" % size + b"".join(rows))


class Things(unittest.TestCase):
    def test_finds_bright_and_colored_boxes(self):
        found = eyes.things(*screen((20, 20, 16, 10, (240, 240, 240)), (140, 70, 14, 12, (220, 40, 40))))
        for x, y in ((28 / 192, 25 / 108), (147 / 192, 76 / 108)):
            self.assertTrue(any(b[0] <= x <= b[0] + b[2] and b[1] <= y <= b[1] + b[3] for b in found), found)
        self.assertLess(len(found), 5)

    def test_no_picture_when_the_pet_is_hidden(self):
        monitor = [{"name": "A", "dpmsStatus": True, "activeWorkspace": {"id": 1}}]
        self.assertTrue(eyes.pet_shows(monitor, [{"id": 1, "hasfullscreen": False}, {"id": 2, "hasfullscreen": True}], "A"))
        self.assertFalse(eyes.pet_shows(monitor, [{"id": 1, "hasfullscreen": True}], "A"))
        self.assertFalse(eyes.pet_shows([dict(monitor[0], dpmsStatus=False)], [], "A"))
        self.assertFalse(eyes.pet_shows(monitor, [], "B"))

    def test_plain_screen_has_nothing(self):
        self.assertEqual(eyes.things(*screen()), [])


if __name__ == "__main__":
    unittest.main()
