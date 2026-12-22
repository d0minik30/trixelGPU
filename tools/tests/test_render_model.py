"""Checks the Python reference renderer against a ray caster.

The ray caster works the other way round: for every pixel it follows the line of
sight into the scene and takes the nearest triangle it hits. It uses ordinary
floating-point maths and shares no code with the reference.
"""
import math
import random
import unittest
from pathlib import Path

import numpy as np

import geometry
import mesh
import raster
import render

ASSETS = Path(__file__).resolve().parents[2] / "assets"
ANGLES = [(0, 0), (0x1000, 0x1800), (0x5432, 0x2345), (0x9ABC, 0xDEF0), (0xE000, 0x7000)]


def rotation(pitch, yaw):
    """First turn around the vertical axis (yaw), then tilt towards the viewer (pitch)."""
    p, y = ((angle >> 6) * 2 * math.pi / 1024 for angle in (pitch, yaw))
    turn = np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]])
    tilt = np.array([[1, 0, 0], [0, math.cos(p), -math.sin(p)], [0, math.sin(p), math.cos(p)]])
    return tilt @ turn


def ray_cast(model, pitch, yaw):
    """For every pixel the number of the triangle that is seen there, or -1."""
    points = np.array(model.vertices) / 16384 @ rotation(pitch, yaw).T
    down, right = np.mgrid[0:240, 0:320]
    camera = np.array([0.0, 0.0, 3.0])
    rays = np.stack([(right + 0.5 - 160) / 300, (120 - down - 0.5) / 300, -np.ones(down.shape)], axis=2)
    nearest = np.full(down.shape, np.inf)
    seen = np.full(down.shape, -1)
    for number, triangle in enumerate(model.triangles):
        a, b, c = points[list(triangle.corners)]
        normal = np.cross(b - a, c - a)
        with np.errstate(divide="ignore", invalid="ignore"):
            distance = np.dot(a - camera, normal) / (rays @ normal)
        hit = camera + rays * distance[..., None]
        inside = np.dot(a - camera, normal) < 0  # it faces the camera
        for p, q in ((a, b), (b, c), (c, a)):
            inside = inside & (np.cross(q - p, hit - p) @ normal >= 0)
        closer = inside & (distance < nearest)
        nearest[closer], seen[closer] = distance[closer], number
    return seen


def away_from_edges(seen):
    """Pixels whose neighbours all show the same triangle."""
    padded = np.pad(seen, 1, mode="edge")
    calm = np.ones(seen.shape, bool)
    for dy in (0, 1, 2):
        for dx in (0, 1, 2):
            calm &= padded[dy:dy + 240, dx:dx + 320] == seen
    return calm


class RenderTest(unittest.TestCase):
    def test_agrees_with_the_ray_caster(self):
        for name in ("cube", "star"):
            model = mesh.load_obj(ASSETS / f"{name}.obj")
            palette = np.array([[t.color >> 8, t.color >> 4 & 15, t.color & 15]
                                for t in model.triangles] + [render.BACKGROUND])
            for pitch, yaw in ANGLES:
                with self.subTest(model=name, pitch=pitch, yaw=yaw):
                    seen = ray_cast(model, pitch, yaw)
                    calm = away_from_edges(seen)
                    self.assertGreater((seen[calm] >= 0).sum(), 5000)
                    frame = render.draw(model, pitch, yaw, lit=False)
                    wrong = (frame != palette[seen]).any(axis=2)
                    self.assertEqual((wrong & calm).sum(), 0)
                    # Seen straight from the front, whole edges lie almost exactly on
                    # pixel centres. Otherwise only single pixels may differ.
                    self.assertLess(wrong.sum(), 300 if (pitch, yaw) == (0, 0) else 60)

    def test_drawing_order_does_not_matter(self):
        star = mesh.load_obj(ASSETS / "star.obj")
        backwards = mesh.Mesh(star.vertices, star.triangles[::-1])
        a, b = render.draw(star, 0x1000, 0x1800), render.draw(backwards, 0x1000, 0x1800)
        self.assertLess((a != b).any(axis=2).sum(), 5)  # only where two depths are equal

    def test_triangles_too_close_to_the_camera_are_skipped(self):
        def visible_pixels(top):
            model = mesh.Mesh([(-8000, 0, 0), (8000, 0, 0), top], [mesh.Triangle((0, 1, 2), 0xF00, (0, 0, 511))])
            return (render.draw(model, 0x1000, 0) != render.BACKGROUND).any(axis=2).sum()

        self.assertGreater(visible_pixels((0, 8000, 8000)), 500)
        self.assertEqual(visible_pixels((0, 32000, 32000)), 0)  # tilted right into the camera
        self.assertFalse(geometry.project((0, 0, 32768)).too_close)
        self.assertTrue(geometry.project((0, 0, 32769)).too_close)

    def test_a_radius_of_one_always_fits_the_screen(self):
        rng = random.Random(5)
        for _ in range(3000):
            v = np.array([rng.gauss(0, 1) for _ in range(3)])
            x, y, z = (int(n) for n in np.rint(v / np.linalg.norm(v) * 16384))
            p = geometry.project((x, y, z))
            self.assertLessEqual(abs(p.x - 2560), 107 * 16)
            self.assertLessEqual(abs(p.y - 1920), 107 * 16)


class DepthTest(unittest.TestCase):
    def test_depth_is_exact_even_for_the_worst_triangles(self):
        """The counters have only 28 bits and wrap around. That must never show."""
        rng = random.Random(6)
        checked = steepest = 0
        for i in range(1200):
            corners = [tuple(rng.gauss(0, 1) for _ in range(3)) for _ in range(3)]
            if i % 2:  # almost edge-on: depth changes extremely fast from pixel to pixel
                a, b = np.array(corners[0]), np.array(corners[1])
                corners[2] = tuple(a + (b - a) * rng.random() + (np.array([0, 0, 3]) - a) * rng.uniform(-.3, .3)
                                   + np.array([rng.gauss(0, 1) for _ in range(3)]) * 10 ** rng.uniform(-5, -2))
            size = max(np.linalg.norm(c) for c in corners)
            points = [geometry.project(tuple(round(n / size * 16384) for n in c)) for c in corners]
            at, depths = [(p.x, p.y) for p in points], [p.depth for p in points]
            for x, y, depth in raster.fill_with_depth(*at, depths):
                # Exact fractions of whole numbers: weight of each corner at this pixel
                px, py = 16 * x + 8, 16 * y + 8
                weights = [(q[1] - p[1]) * (px - p[0]) - (q[0] - p[0]) * (py - p[1])
                           for p, q in ((at[1], at[2]), (at[2], at[0]), (at[0], at[1]))]
                exact = sum(w * d for w, d in zip(weights, depths)) / sum(weights)
                self.assertLess(abs(depth - exact), 1.5)
                checked += 1
            s = raster.setup(*at)
            if s.visible:
                steepest = max(steepest, *(abs(n) for n in raster.exact_slopes(*at, depths)))
        self.assertGreater(checked, 100_000)
        self.assertGreater(steepest, 2 ** 28)  # so wrapping around really happened


if __name__ == "__main__":
    unittest.main()
