"""Reference for lines and filled triangles, bit for bit like the VHDL.

Screen positions are integers that count 1/16 pixels (format Q12.4). x grows to
the right, y grows downwards. The centre of pixel (x, y) is at (16x + 8, 16y + 8).
"""
from dataclasses import dataclass

import numpy as np

WIDTH, HEIGHT = 320, 240
DEPTH_WRAP = 1 << 28  # depth counters have 28 bits: UQ16.12
IN_FRONT = 0xFFFF     # depth of a wireframe line: nearer than any triangle


def line_pixels(x0, y0, x1, y1):
    """Pixels of a line between two pixels (Bresenham), without off-screen ones."""
    # Always draw downwards. Then a line has the same pixels in both directions, and
    # an edge that two triangles share is drawn twice at exactly the same place.
    if (y0, x0) > (y1, x1):
        x0, y0, x1, y1 = x1, y1, x0, y0
    dx, dy = abs(x1 - x0), y1 - y0
    step_x = 1 if x0 < x1 else -1
    error = dx - dy
    pixels = []
    x, y = x0, y0
    while True:
        if 0 <= x < WIDTH and 0 <= y < HEIGHT:
            pixels.append((x, y))
        if (x, y) == (x1, y1):
            return pixels
        double = 2 * error
        if double >= -dy:
            error -= dy
            x += step_x
        if double <= dx:
            error += dx
            y += 1


@dataclass
class Setup:
    visible: bool
    x0: int = 0            # bounding box in pixels, both ends included
    x1: int = 0
    y0: int = 0
    y1: int = 0
    edges: tuple = ()      # per side: value at pixel (x0, y0), step for x + 1, for y + 1
    double_area: int = 0


def setup(v0, v1, v2):
    """Everything that is needed to fill a triangle, computed once per triangle."""
    xs, ys = zip(v0, v1, v2)
    # First and last pixel whose centre can be inside
    x0, x1 = max((min(xs) + 7) >> 4, 0), min((max(xs) - 8) >> 4, WIDTH - 1)
    y0, y1 = max((min(ys) + 7) >> 4, 0), min((max(ys) - 8) >> 4, HEIGHT - 1)
    px, py = 16 * x0 + 8, 16 * y0 + 8

    edges, double_area = [], 0
    for (ax, ay), (bx, by) in ((v0, v1), (v1, v2), (v2, v0)):
        dx, dy = bx - ax, by - ay
        value = dy * (px - ax) - dx * (py - ay)
        double_area += value  # the three values always add up to twice the area
        # A pixel centre exactly on a side belongs to the triangle only if that is
        # a left or a top side. Otherwise two neighbours would both draw it.
        left_or_top = dy > 0 or (dy == 0 and dx < 0)
        edges.append((value if left_or_top else value - 1, 16 * dy, -16 * dx))

    visible = double_area > 0 and x0 <= x1 and y0 <= y1
    return Setup(visible, x0, x1, y0, y1, tuple(edges), double_area)


def fill_pixels(v0, v1, v2):
    """Pixels of a filled triangle, row by row. Empty if it faces away."""
    s = setup(v0, v1, v2)
    if not s.visible:
        return []
    down, right = np.mgrid[0:s.y1 - s.y0 + 1, 0:s.x1 - s.x0 + 1]
    inside = np.ones(down.shape, bool)
    for value, step_x, step_y in s.edges:
        inside &= value + right * step_x + down * step_y >= 0
    rows, columns = np.nonzero(inside)
    return list(zip((columns + s.x0).tolist(), (rows + s.y0).tolist()))


def exact_slopes(v0, v1, v2, depths):
    """How much the depth grows for one pixel to the right and one down. Q.12."""
    (x0, y0), (x1, y1), (x2, y2) = v0, v1, v2
    d1, d2 = depths[1] - depths[0], depths[2] - depths[0]
    double_area = (x2 - x0) * (y1 - y0) - (x1 - x0) * (y2 - y0)

    def divide(a, b):  # rounds towards zero, like the divider
        return -(-a // b) if a < 0 else a // b

    return (divide((d2 * (y1 - y0) - d1 * (y2 - y0)) << 16, double_area),
            divide((d1 * (x2 - x0) - d2 * (x1 - x0)) << 16, double_area))


def depth_setup(v0, v1, v2, depths):
    """Depth at the first pixel of the box, step for x + 1, step for y + 1.

    The depth is a flat plane over the triangle, so it needs only additions too.
    Format UQ16.12 = 28 bits, and everything wraps around like a car's odometer. For
    steep triangles the steps are far too big for 28 bits, and the values outside the
    triangle too. That does no harm: additions that wrap around still end at the right
    number, as long as that number itself fits. Inside the triangle it always does.
    """
    s = setup(v0, v1, v2)
    step_x, step_y = exact_slopes(v0, v1, v2, depths)
    right, down = 16 * s.x0 + 8 - v0[0], 16 * s.y0 + 8 - v0[1]
    start = (depths[0] << 12) + ((step_x * right + step_y * down) >> 4)
    return start % DEPTH_WRAP, step_x % DEPTH_WRAP, step_y % DEPTH_WRAP


def fill_with_depth(v0, v1, v2, depths):
    """Like fill_pixels, but gives (x, y, depth)."""
    s = setup(v0, v1, v2)
    if not s.visible:
        return []
    start, step_x, step_y = depth_setup(v0, v1, v2, depths)
    return [(x, y, (start + (x - s.x0) * step_x + (y - s.y0) * step_y) % DEPTH_WRAP >> 12)
            for x, y in fill_pixels(v0, v1, v2)]


def wire_pixels(v0, v1, v2):
    """Pixels of the three sides, whichever way the triangle faces."""
    a, b, c = ((x >> 4, y >> 4) for x, y in (v0, v1, v2))  # the pixels the corners are in
    return line_pixels(*a, *b) + line_pixels(*b, *c) + line_pixels(*c, *a)


def pixel_lists(text):
    """Split the output of a testbench into one list of pixels per shape."""
    shapes = text.split("end\n")[:-1]
    return [[tuple(map(int, line.split())) for line in shape.splitlines()] for shape in shapes]
