"""Random pixels in a small part of the screen, so that many hit the same place."""
import random

import numpy as np

import image
import render

FRAMES = 2


def cases(frame):
    """(x, y, depth, colour, clocks to wait before it)"""
    rng = random.Random(30 + frame)
    special = [(5, 5, 100, 0xF00, 9), (5, 5, 200, 0x0F0, 9), (5, 5, 150, 0x00F, 9),   # nearer wins
               (6, 5, 300, 0x0FF, 9), (6, 5, 300, 0xFF0, 9),                          # equal: the first stays
               (7, 5, 1, 0xFFF, 9), (8, 5, 0xFFFF, 0xABC, 9), (8, 5, 0xFFFF, 0x123, 9),
               (0, 0, 9, 0x111, 9), (319, 239, 9, 0x222, 0), (0, 239, 9, 0x333, 0), (319, 0, 9, 0x444, 0)]
    pixels = []
    for _ in range(150):  # like triangles: runs of neighbouring pixels without a gap
        x, y, color, wait = rng.randrange(40, 60), rng.randrange(40, 60), rng.randrange(4096), 9
        for i in range(rng.randint(1, 15)):
            pixels.append((x + i, y, rng.randrange(1, 65536), color, wait))
            wait = 0
    return special + pixels


def prepare(out):
    for frame in range(FRAMES):
        (out / f"pixels_{frame}.txt").write_text(
            "".join(" ".join(map(str, pixel)) + "\n" for pixel in cases(frame)))


def check(out):
    for frame in range(FRAMES):
        want = np.empty((240, 320, 3), np.uint8)
        want[:] = render.BACKGROUND
        nearest = np.zeros((240, 320), int)
        for x, y, depth, color, _ in cases(frame):
            if depth > nearest[y, x]:
                nearest[y, x] = depth
                want[y, x] = color >> 8, color >> 4 & 15, color & 15
        image.assert_same(image.read_ppm(out / f"frame_{frame}.ppm"), want, out)
