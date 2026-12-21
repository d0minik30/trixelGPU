"""Tests for reading, saving and comparing frames."""
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

import image


class ImageTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.out = Path(folder.name)

    def ppm(self, text):
        path = self.out / "in.ppm"
        path.write_text(text)
        return path

    def test_read_ppm_keeps_rows_columns_and_channels_in_order(self):
        # 2 wide, 3 high: any mix-up of the axes changes the result
        got = image.read_ppm(self.ppm("P3\n2 3\n15\n1 2 3 4 5 6\n7 8 9 10 11 12\n13 14 15 0 0 1\n"))
        want = [[[1, 2, 3], [4, 5, 6]], [[7, 8, 9], [10, 11, 12]], [[13, 14, 15], [0, 0, 1]]]
        np.testing.assert_array_equal(got, want)

    def test_read_ppm_rejects_a_half_written_file(self):
        with self.assertRaisesRegex(ValueError, "expected 18 values, found 6"):
            image.read_ppm(self.ppm("P3\n2 3\n15\n1 2 3 4 5 6\n"))

    def test_png_uses_full_brightness_and_scales_up(self):
        path = self.out / "x.png"
        image.save_png(np.array([[[0, 8, 15], [15, 0, 0]]], np.uint8), path, scale=2)
        with Image.open(path) as png:
            self.assertEqual(png.size, (4, 2))
            self.assertEqual(png.getpixel((1, 1)), (0, 136, 255))
            self.assertEqual(png.getpixel((2, 0)), (255, 0, 0))

    def test_count_different_counts_pixels_not_channels(self):
        a = np.zeros((4, 5, 3), np.uint8)
        b = a.copy()
        self.assertEqual(image.count_different(a, b), 0)
        b[2, 3] = [1, 1, 1]
        self.assertEqual(image.count_different(a, b), 1)

    def test_assert_same_accepts_equal_images(self):
        a = np.full((4, 5, 3), 7, np.uint8)
        image.assert_same(a, a.copy(), self.out)

    def test_assert_same_names_the_pixel_and_saves_a_picture_of_the_difference(self):
        a = np.zeros((4, 5, 3), np.uint8)
        b = a.copy()
        b[2, 3] = [0, 9, 0]
        with self.assertRaisesRegex(AssertionError, r"1 of 20 pixels differ, first at x=3 y=2"):
            image.assert_same(a, b, self.out)
        with Image.open(self.out / "difference.png") as png:
            self.assertEqual(png.getpixel((3, 2)), (255, 0, 0))
            self.assertEqual(png.getpixel((0, 0)), (0, 0, 0))

    def test_assert_same_rejects_different_sizes(self):
        with self.assertRaisesRegex(AssertionError, "size"):
            image.assert_same(np.zeros((4, 5, 3)), np.zeros((5, 4, 3)), self.out)


if __name__ == "__main__":
    unittest.main()
