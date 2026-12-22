import random

import geometry


def cases():
    rng = random.Random(13)
    quarters = [(p << 14, y << 14) for p in range(4) for y in range(4)]
    return quarters + [(rng.randrange(65536), rng.randrange(65536)) for _ in range(300)]


def prepare(out):
    (out / "angles.txt").write_text("".join(f"{p} {y}\n" for p, y in cases()))


def check(out):
    lines = (out / "results.txt").read_text().splitlines()
    for (pitch, yaw), line in zip(cases(), lines, strict=True):
        got = [int(word) for word in line.split()]
        want = [n for row in geometry.matrix(pitch, yaw) for n in row]
        assert got == want, f"pitch {pitch}, yaw {yaw}: {got}, expected {want}"
