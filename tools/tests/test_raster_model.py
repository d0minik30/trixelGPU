"""Checks the Python reference for lines and triangles against independent maths.

The VHDL is compared with this reference bit by bit, so the reference itself
must be right.
"""
import random
import unittest
from collections import Counter

import raster

ONE = 16  # screen coordinates count 1/16 pixels


def exact_side(a, b, x, y):
    """> 0 if the centre of pixel (x, y) lies on the inner side of a -> b.

    Uses ordinary numbers in pixels instead of the reference's integer steps. The
    result is still exact: every value is a multiple of 1/256 and far below 2**40.
    """
    px, py = x + 0.5, y + 0.5
    ax, ay, bx, by = a[0] / ONE, a[1] / ONE, b[0] / ONE, b[1] / ONE
    return (by - ay) * (px - ax) - (bx - ax) * (py - ay)


class LineTest(unittest.TestCase):
    def test_simple_lines(self):
        self.assertEqual(raster.line_pixels(2, 1, 5, 1), [(2, 1), (3, 1), (4, 1), (5, 1)])
        self.assertEqual(raster.line_pixels(7, 3, 7, 5), [(7, 3), (7, 4), (7, 5)])
        self.assertEqual(raster.line_pixels(0, 0, 3, 3), [(0, 0), (1, 1), (2, 2), (3, 3)])
        self.assertEqual(raster.line_pixels(9, 9, 9, 9), [(9, 9)])

    def test_stays_within_half_a_pixel_of_the_true_line(self):
        rng = random.Random(1)
        for _ in range(300):
            x0, x1 = rng.randrange(320), rng.randrange(320)
            y0, y1 = rng.randrange(240), rng.randrange(240)
            pixels = raster.line_pixels(x0, y0, x1, y1)
            long_side = max(abs(x1 - x0), abs(y1 - y0))
            self.assertEqual(len(pixels), long_side + 1)
            for x, y in pixels:
                distance = abs((x1 - x0) * (y - y0) - (y1 - y0) * (x - x0))
                self.assertLessEqual(2 * distance, long_side)

    def test_same_pixels_in_both_directions(self):
        rng = random.Random(2)
        for _ in range(300):
            a = rng.randrange(-50, 370), rng.randrange(-50, 290)
            b = rng.randrange(-50, 370), rng.randrange(-50, 290)
            self.assertEqual(sorted(raster.line_pixels(*a, *b)), sorted(raster.line_pixels(*b, *a)))

    def test_off_screen_pixels_are_left_out(self):
        self.assertEqual(raster.line_pixels(-3, 0, 1, 0), [(0, 0), (1, 0)])
        self.assertEqual(raster.line_pixels(318, 239, 325, 239), [(318, 239), (319, 239)])
        self.assertEqual(raster.line_pixels(0, -5, 300, -5), [])


class TriangleTest(unittest.TestCase):
    def random_triangle(self, rng, size):
        cx, cy = rng.randrange(-20 * ONE, 340 * ONE), rng.randrange(-20 * ONE, 260 * ONE)
        return [(cx + rng.randint(-size, size), cy + rng.randint(-size, size)) for _ in range(3)]

    def test_agrees_with_exact_maths_away_from_the_edges(self):
        rng = random.Random(3)
        filled = 0
        for _ in range(250):
            a, b, c = self.random_triangle(rng, 14 * ONE)
            got = set(raster.fill_pixels(a, b, c))
            xs, ys = [p[0] // ONE for p in (a, b, c)], [p[1] // ONE for p in (a, b, c)]
            for y in range(max(0, min(ys) - 2), min(240, max(ys) + 3)):
                for x in range(max(0, min(xs) - 2), min(320, max(xs) + 3)):
                    sides = [exact_side(p, q, x, y) for p, q in ((a, b), (b, c), (c, a))]
                    if all(side > 0 for side in sides):
                        self.assertIn((x, y), got)
                        filled += 1
                    elif any(side < 0 for side in sides):
                        self.assertNotIn((x, y), got)
        self.assertGreater(filled, 5000)

    def test_mesh_covers_every_pixel_exactly_once(self):
        # A grid of 6x5 squares with shaken corners, two triangles per square. Many
        # corners lie exactly on pixel centres, the hard case for shared edges.
        rng = random.Random(4)
        for coarse in (1, 8):
            corner = {}
            for i in range(7):
                for j in range(6):
                    x, y = 320 * ONE * i // 6, 240 * ONE * j // 5
                    if 0 < i < 6:
                        x += rng.randint(-200, 200) // coarse * coarse
                    if 0 < j < 5:
                        y += rng.randint(-200, 200) // coarse * coarse
                    corner[i, j] = (x, y)
            count = Counter()
            for i in range(6):
                for j in range(5):
                    a, b = corner[i, j], corner[i, j + 1]
                    c, d = corner[i + 1, j + 1], corner[i + 1, j]
                    count.update(raster.fill_pixels(a, b, c))
                    count.update(raster.fill_pixels(a, c, d))
            self.assertEqual(len(count), 320 * 240)
            self.assertEqual(set(count.values()), {1})

    def test_shared_edges_exactly_through_pixel_centres(self):
        # A square whose sides and diagonal all pass through pixel centres
        a, b, c, d = (8, 8), (8, 168), (168, 168), (168, 8)
        both = raster.fill_pixels(a, b, c) + raster.fill_pixels(a, c, d)
        self.assertEqual(sorted(both), sorted((x, y) for x in range(10) for y in range(10)))

    def test_only_counter_clockwise_triangles_are_visible(self):
        a, b, c = (0, 0), (0, 160), (160, 160)  # down, then right: counter-clockwise
        self.assertGreater(len(raster.fill_pixels(a, b, c)), 0)
        self.assertEqual(raster.fill_pixels(a, c, b), [])

    def test_flat_triangles_and_points_are_invisible(self):
        self.assertEqual(raster.fill_pixels((0, 0), (80, 80), (160, 160)), [])
        self.assertEqual(raster.fill_pixels((40, 40), (40, 40), (40, 40)), [])


if __name__ == "__main__":
    unittest.main()
