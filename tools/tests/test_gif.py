import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

import gif


class ViewTest(unittest.TestCase):
    def test_the_loop_has_no_jump(self):
        views = gif.views(150)
        self.assertEqual(len(set(views)), 150)
        # From the last view back to the first it is as far as between any two others.
        for axis, turns in ((0, 1), (1, 2)):
            steps = {(b[axis] - a[axis]) % 65536 for a, b in zip(views, views[1:] + views[:1])}
            self.assertLessEqual(max(steps) - min(steps), 1)
            self.assertAlmostEqual(min(steps), turns * 65536 / 150, delta=1)

    def test_split_keeps_the_order_and_loses_nothing(self):
        parts = gif.split(list(range(150)), 8)
        self.assertEqual(sum(parts, []), list(range(150)))
        self.assertEqual({len(part) for part in parts}, {18, 19})


class TextTest(unittest.TestCase):
    def test_text_covers_the_picture_and_leaves_the_rest(self):
        frame = np.full((2, 3, 3), 7, np.uint8)
        text = np.zeros((2, 3, 3), np.uint8)
        text[0, 1] = 15, 15, 15
        result = gif.put_on_top(text, frame)
        self.assertEqual(result[0, 1].tolist(), [15, 15, 15])
        self.assertEqual((result == 7).all(axis=2).sum(), 5)
        self.assertTrue((frame == 7).all())  # the original stays


class SaveTest(unittest.TestCase):
    def test_colors_are_exact_and_it_repeats_forever(self):
        rng = np.random.default_rng(1)
        colors = np.array([[1, 1, 2], [15, 0, 0], [0, 11, 5], [15, 13, 3]], np.uint8)
        frames = [colors[rng.integers(0, 4, (24, 32))] for _ in range(5)]
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "test.gif"
            gif.save(frames, path, milliseconds=40)
            with Image.open(path) as image:
                self.assertEqual(image.n_frames, 5)
                self.assertEqual(image.info["loop"], 0)  # 0 means forever
                for number, frame in enumerate(frames):
                    image.seek(number)
                    self.assertEqual(image.info["duration"], 40)
                    shown = np.asarray(image.convert("RGB"))
                    np.testing.assert_array_equal(shown, frame.repeat(2, 0).repeat(2, 1) * 17)


if __name__ == "__main__":
    unittest.main()
