import random

import geometry

ONE = 1 << 14


def cases():
    rng = random.Random(15)
    far = round(3.46 * ONE)  # the farthest a corner of any model can be out
    special = [(0, 0, 0), (ONE, 0, 0), (0, ONE, 0), (-ONE, -ONE, 0),
               (0, 0, 2 * ONE), (0, 0, 2 * ONE + 1), (0, 0, 2 * ONE - 1),  # around the limit
               (0, 0, 3 * ONE), (0, 0, far), (0, 0, -far),                 # at and behind the camera
               (far, far, 2 * ONE), (-far, -far, 2 * ONE), (far, -far, -far)]
    return (special + [tuple(rng.randint(-ONE, ONE) for _ in range(3)) for _ in range(300)]
            + [tuple(rng.randint(-far, far) for _ in range(3)) for _ in range(300)])


def prepare(out):
    (out / "points.txt").write_text("".join(f"{x} {y} {z}\n" for x, y, z in cases()))


def check(out):
    lines = (out / "results.txt").read_text().splitlines()
    for point, line in zip(cases(), lines, strict=True):
        too_close, *got = (int(word) for word in line.split())
        want = geometry.project(point)
        assert too_close == want.too_close, f"{point}: too close is {too_close}"
        if not too_close:
            assert got == [want.x, want.y, want.depth], f"{point}: {got}, expected {want}"
