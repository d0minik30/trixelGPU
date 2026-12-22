import random

import raster
import triangles


def cases():
    """Visible triangles with depths, among them very thin ones with extreme steps."""
    rng = random.Random(17)
    thin = []
    for _ in range(150):
        x, y, dx, dy = rng.randint(0, 5000), rng.randint(0, 3800), rng.randint(-900, 900), rng.randint(-900, 900)
        thin.append(((x, y), (x + dx, y + dy), (x + dx // 2 + rng.randint(-2, 2), y + dy // 2 + rng.randint(-2, 2))))
    shapes = (triangles.awkward() + triangles.random_ones(18, 200, 40)
              + triangles.random_ones(19, 80, 900) + thin)
    return [(t, d) for t, d in zip(shapes, triangles.depths(20, len(shapes))) if raster.setup(*t).visible]


def prepare(out):
    with open(out / "triangles.txt", "w") as file:
        for t, d in cases():
            s = raster.setup(*t)
            print(*(n for corner in t for n in corner), *d, s.x0, s.y0, f"{s.double_area:09X}", file=file)


def check(out):
    lines = (out / "results.txt").read_text().splitlines()
    steepest = 0
    for (t, d), line in zip(cases(), lines, strict=True):
        got, want = tuple(int(word, 16) for word in line.split()), raster.depth_setup(*t, d)
        assert got == want, f"{t}, depths {d}: {got}, expected {want}"
        steepest = max(steepest, *(abs(n) for n in raster.exact_slopes(*t, d)))
    assert steepest > raster.DEPTH_WRAP, "no step was big enough to wrap around"
