"""Checks the lighting of the Python reference against ordinary floating-point maths."""
import random
import unittest
from pathlib import Path

import numpy as np

import geometry
import lighting
import mesh
import render
from tests.test_render_model import ANGLES, away_from_edges, ray_cast, rotation

ASSETS = Path(__file__).resolve().parents[2] / "assets"
# From above, a little from the left, and mostly from the viewer's side
TO_LIGHT = np.array([-0.375, 0.5625, 0.734])


def exact_brightness(normal):
    """3/8 is always there. The rest depends on how directly the light hits."""
    return 0.375 + 0.625 * max(0.0, float(np.dot(normal, TO_LIGHT)) / np.linalg.norm(normal))


def turned(normal, pitch, yaw):
    return geometry.rotate(geometry.matrix(pitch, yaw), lighting.widen(normal))


class BrightnessTest(unittest.TestCase):
    def test_agrees_with_floating_point_maths(self):
        rng = random.Random(21)
        for _ in range(5000):
            n = np.array([rng.gauss(0, 1) for _ in range(3)])
            stored = tuple(int(c) for c in np.rint(n / np.linalg.norm(n) * 511))
            pitch, yaw = rng.randrange(65536), rng.randrange(65536)
            got = lighting.brightness(turned(stored, pitch, yaw)) / 256
            self.assertAlmostEqual(got, exact_brightness(rotation(pitch, yaw) @ n), delta=0.007)

    def test_special_directions(self):
        light = np.array(lighting.LIGHT)
        self.assertAlmostEqual(np.linalg.norm(light), 160, delta=1)
        towards = tuple(int(c) for c in np.rint(light / np.linalg.norm(light) * 16384))
        self.assertEqual(lighting.brightness(towards), 256)  # exactly full brightness
        self.assertEqual(lighting.brightness(tuple(-c for c in towards)), 96)
        self.assertEqual(lighting.brightness((light[1] * 100, -light[0] * 100, 0)), 96)  # from the side

    def test_wrong_normals_never_overflow(self):
        self.assertEqual(lighting.brightness((-32768, 32767, 32767)), 256)


class ColorTest(unittest.TestCase):
    def test_shade(self):
        self.assertEqual(lighting.shade(0xF84, 256), 0xF84)
        self.assertEqual(lighting.shade(0xF84, 128), 0x842)
        self.assertEqual(lighting.shade(0xF84, 64), 0x421)
        self.assertEqual(lighting.shade(0x000, 256), 0x000)

    def test_whole_frames(self):
        for name in ("cube", "star"):
            model = mesh.load_obj(ASSETS / f"{name}.obj")
            points = np.array(model.vertices) / 16384
            for pitch, yaw in ANGLES:
                with self.subTest(model=name, pitch=pitch, yaw=yaw):
                    palette = [render.BACKGROUND]
                    for t in model.triangles[::-1]:
                        a, b, c = points[list(t.corners)] @ rotation(pitch, yaw).T
                        color = np.array([t.color >> 8, t.color >> 4 & 15, t.color & 15])
                        palette.insert(0, color * exact_brightness(np.cross(b - a, c - a)))
                    seen = ray_cast(model, pitch, yaw)
                    calm = away_from_edges(seen)
                    difference = np.abs(render.draw(model, pitch, yaw) - np.array(palette)[seen])
                    # Colours have only 16 levels, so rounding alone is up to half a level.
                    self.assertLess(difference[calm].max(), 0.6)


if __name__ == "__main__":
    unittest.main()
