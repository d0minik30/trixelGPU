"""Reference for rtl/wheel_demo.vhd: a colour wheel made of 12 triangles."""
import math

import numpy as np

import raster

BACKGROUND = (1, 1, 2)
COLORS = [(15, 0, 0), (15, 8, 0), (15, 15, 0), (8, 15, 0), (0, 15, 0), (0, 15, 8),
          (0, 15, 15), (0, 8, 15), (0, 0, 15), (8, 0, 15), (15, 0, 15), (15, 0, 8)]
CENTER = (2565, 1923)  # in 1/16 pixels, on purpose not on a whole pixel
RADIUS = 105 * 16


def triangles():
    rim = [(CENTER[0] + round(RADIUS * math.cos(math.radians(30 * i))),
            CENTER[1] - round(RADIUS * math.sin(math.radians(30 * i)))) for i in range(12)]
    return [(CENTER, rim[i], rim[(i + 1) % 12]) for i in range(12)]


def draw(wireframe):
    frame = np.empty((240, 320, 3), np.uint8)
    frame[:] = BACKGROUND
    for corners, color in zip(triangles(), COLORS):
        for x, y in (raster.wire_pixels if wireframe else raster.fill_pixels)(*corners):
            frame[y, x] = color
    return frame
