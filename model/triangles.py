"""Triangles for tests: typical ones, and all the awkward kinds."""
import random


def awkward():
    return [
        ((8, 8), (8, 168), (168, 168)),              # all sides through pixel centres
        ((8, 8), (168, 168), (168, 8)),
        ((0, 0), (0, 3840), (5120, 3840)),           # half the screen
        ((0, 0), (5120, 3840), (5120, 0)),
        ((-800, -800), (-800, 9000), (12000, -800)),  # covers the whole screen
        ((100, 100), (100, 100), (100, 100)),        # a point
        ((100, 100), (900, 900), (500, 500)),        # a flat line
        ((800, 800), (1600, 1600), (800, 1600)),     # faces away
        ((1000, 1000), (1001, 1003), (1003, 1001)),  # smaller than a pixel, hits none
        ((1000, 1000), (1000, 1010), (1010, 1010)),  # smaller than a pixel, hits one
        ((-900, 100), (-900, 900), (-100, 900)),     # left of the screen
        ((5200, 100), (5200, 900), (6000, 900)),     # right of it
        ((100, -900), (100, -100), (900, -100)),     # above it
        ((100, 3900), (100, 4700), (900, 4700)),     # below it
        ((40, 40), (4000, 2005), (4000, 2000)),      # long and thin
        ((5112, 3832), (5112, 3848), (5128, 3848)),  # the last pixel only
    ]


def depths(seed, count):
    """Three depths per triangle, as they come from geometry.project."""
    rng = random.Random(seed)
    return [tuple(rng.randint(5900, 38400) for _ in range(3)) for _ in range(count)]


def random_ones(seed, count, size, margin=30):
    """'size' and 'margin' in pixels. Every fourth triangle lies on pixel centres."""
    rng = random.Random(seed)
    result = []
    for i in range(count):
        cx, cy = rng.randint(-margin, 320 + margin) * 16, rng.randint(-margin, 240 + margin) * 16
        corners = [(cx + rng.randint(-size, size) * 16 + rng.randrange(16),
                    cy + rng.randint(-size, size) * 16 + rng.randrange(16)) for _ in range(3)]
        if i % 4 == 0:
            corners = [(x // 16 * 16 + 8, y // 16 * 16 + 8) for x, y in corners]
        result.append(tuple(corners))
    return result
