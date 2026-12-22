"""3D models as the hardware stores them.

Reads .obj files, which every 3D program can write, and turns them into whole
numbers: positions in Q2.14 (1.0 is 16384), normals in Q1.9, colours in RGB 4:4:4.
"""
from dataclasses import dataclass
from pathlib import Path

import numpy as np

MAX_VERTICES, MAX_TRIANGLES = 1024, 2048
GREY = 0xCCC


@dataclass(frozen=True)
class Triangle:
    corners: tuple  # three vertex numbers, counter-clockwise seen from outside
    color: int
    normal: tuple   # direction the triangle faces


@dataclass
class Mesh:
    vertices: list
    triangles: list


def _read_colors(path):
    colors, name = {}, None
    for line in path.read_text().splitlines():
        words = line.split()
        if words[:1] == ["newmtl"]:
            name = words[1]
        elif words[:1] == ["Kd"]:
            red, green, blue = (round(float(word) * 15) for word in words[1:4])
            colors[name] = red << 8 | green << 4 | blue
    return colors


def load_obj(path):
    path = Path(path)
    points, faces, colors, color = [], [], {}, GREY
    for line in path.read_text().splitlines():
        words = line.split("#")[0].split()
        if not words:
            continue
        if words[0] == "v":
            points.append([float(word) for word in words[1:4]])
        elif words[0] == "f":
            # "7/1/3" means vertex 7, texture 1, normal 3. Negative numbers count
            # backwards from the last vertex.
            numbers = [int(word.split("/")[0]) for word in words[1:]]
            corners = [n - 1 if n > 0 else len(points) + n for n in numbers]
            faces += [((corners[0], b, c), color) for b, c in zip(corners[1:], corners[2:])]
        elif words[0] == "mtllib":
            colors.update(_read_colors(path.parent / words[1]))
        elif words[0] == "usemtl":
            color = colors.get(words[1], GREY)
    if len(points) > MAX_VERTICES or len(faces) > MAX_TRIANGLES:
        raise ValueError(f"{path.name} has {len(points)} vertices and {len(faces)} triangles, "
                         f"the memory holds {MAX_VERTICES} and {MAX_TRIANGLES}")

    # Move the middle to (0, 0, 0) and scale until the farthest vertex is 1.0 away.
    points = np.array(points)
    points -= (points.min(axis=0) + points.max(axis=0)) / 2
    points /= np.linalg.norm(points, axis=1).max()

    triangles = []
    for corners, color in faces:
        a, b, c = points[list(corners)]
        normal = np.cross(b - a, c - a)
        length = np.linalg.norm(normal)
        if length > 0:  # a triangle without area can never be seen
            normal = tuple(int(n) for n in np.rint(normal / length * 511))
            triangles.append(Triangle(corners, color, normal))
    return Mesh([tuple(int(n) for n in p) for p in np.rint(points * 16384)], triangles)


def _bits(value, count):
    return format(value & (1 << count) - 1, f"0{count}b")


def vertex_word(vertex):
    """48 bits: x, y, z."""
    return "".join(_bits(n, 16) for n in vertex)


def triangle_word(triangle):
    """72 bits: three vertex numbers, colour, normal x, y, z."""
    return ("".join(_bits(n, 10) for n in triangle.corners) + _bits(triangle.color, 12)
            + "".join(_bits(n, 10) for n in triangle.normal))


def save_mem(mesh, prefix):
    """Write <prefix>_vertices.mem and <prefix>_triangles.mem, one binary word per line."""
    for name, words in (("vertices", map(vertex_word, mesh.vertices)),
                        ("triangles", map(triangle_word, mesh.triangles))):
        Path(f"{prefix}_{name}.mem").write_text("".join(word + "\n" for word in words))
