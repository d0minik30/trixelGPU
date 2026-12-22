"""Checks the conversion of .obj models into the numbers the hardware stores."""
import tempfile
import unittest
from pathlib import Path

import numpy as np

import mesh

ASSETS = Path(__file__).resolve().parents[2] / "assets"


def outward(model):
    """For every triangle: does its corner order make it face away from the centre?"""
    corners = np.array(model.vertices)
    result = []
    for triangle in model.triangles:
        a, b, c = corners[list(triangle.corners)]
        result.append(np.dot(np.cross(b - a, c - a), a + b + c) > 0)
    return result


class MeshTest(unittest.TestCase):
    def load(self, text, colors=""):
        with tempfile.TemporaryDirectory() as folder:
            (Path(folder) / "m.mtl").write_text(colors)
            (Path(folder) / "m.obj").write_text(text)
            return mesh.load_obj(Path(folder) / "m.obj")

    def test_cube(self):
        cube = mesh.load_obj(ASSETS / "cube.obj")
        self.assertEqual((len(cube.vertices), len(cube.triangles)), (8, 12))
        self.assertTrue(all(outward(cube)))
        self.assertEqual(len({t.color for t in cube.triangles}), 6)

    def test_star(self):
        star = mesh.load_obj(ASSETS / "star.obj")
        self.assertEqual((len(star.vertices), len(star.triangles)), (8, 8))
        self.assertTrue(all(outward(star)))

    def test_scaled_to_radius_one_around_the_middle(self):
        model = self.load("v 10 10 10\nv 14 10 10\nv 10 13 10\nf 1 2 3\n")
        # Middle (12, 11.5, 10), farthest corner 2.5 away. 1.0 is stored as 16384.
        self.assertEqual(model.vertices, [(-13107, -9830, 0), (13107, -9830, 0), (-13107, 9830, 0)])

    def test_normals_have_length_one(self):
        for triangle in mesh.load_obj(ASSETS / "star.obj").triangles:
            self.assertAlmostEqual(np.linalg.norm(triangle.normal), 511, delta=1)
        front = mesh.load_obj(ASSETS / "cube.obj").triangles[0]
        self.assertEqual(front.normal, (0, 0, 511))

    def test_colors_are_rounded_to_four_bits(self):
        model = self.load("mtllib m.mtl\nv 0 0 0\nv 1 0 0\nv 0 1 0\nusemtl a\nf 1 2 3\n",
                          "newmtl a\nKd 1.0 0.5 0.0\n")
        self.assertEqual(model.triangles[0].color, 0xF80)

    def test_other_ways_to_write_faces(self):
        # Texture and normal numbers after a slash, and counting from the end
        model = self.load("v 0 0 0\nv 1 0 0\nv 1 1 0\nv 0 1 0\nf 1/1/1 2//2 3/3 4\nf -4 -3 -2\n")
        self.assertEqual([t.corners for t in model.triangles], [(0, 1, 2), (0, 2, 3), (0, 1, 2)])

    def test_too_big_models_are_refused(self):
        with self.assertRaisesRegex(ValueError, "1025 vertices"):
            self.load("".join(f"v {i} 0 1\n" for i in range(1025)) + "f 1 2 3\n")

    def test_memory_files(self):
        with tempfile.TemporaryDirectory() as folder:
            cube = mesh.load_obj(ASSETS / "cube.obj")
            mesh.save_mem(cube, Path(folder) / "cube")
            vertices = (Path(folder) / "cube_vertices.mem").read_text().split()
            triangles = (Path(folder) / "cube_triangles.mem").read_text().split()
        self.assertEqual([len(vertices), len(triangles)], [8, 12])
        self.assertEqual({len(word) for word in vertices}, {48})
        self.assertEqual({len(word) for word in triangles}, {72})
        # First corner: (-1, -1, 1) / sqrt(3), in the order x, y, z
        x, y, z = (int(vertices[0][i:i + 16], 2) for i in (0, 16, 32))
        self.assertEqual((x, y, z), (0x10000 - 9459, 0x10000 - 9459, 9459))
        # First triangle: corners 0, 1, 2, then colour E33, then normal (0, 0, 511)
        self.assertEqual(int(triangles[0], 2),
                         0 << 62 | 1 << 52 | 2 << 42 | 0xE33 << 30 | 0 << 20 | 0 << 10 | 511)


if __name__ == "__main__":
    unittest.main()
