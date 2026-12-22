import random

import lighting


def cases():
    """(normal, colour, lit)"""
    rng = random.Random(15)
    towards = tuple(round(n / 160.07 * 16384) for n in lighting.LIGHT)
    special = [towards, tuple(-n for n in towards), (90 * 100, 60 * 100, 0), (0, 0, 0),
               (131071, 131071, 131071), (-131072, 131071, 131071), (131071, -131072, -131072)]
    # Just around the two limits: where the light stops counting, and full brightness
    special += [(0, 0, z) for limit in (0, 160) for z in range(limit * 16384 // 118 - 210, limit * 16384 // 118 + 210, 30)]
    result = [(normal, color, 1) for normal in special for color in (0xFFF, 0xF84)]
    for i in range(1500):
        limit = 131071 if i % 5 == 0 else 16384
        result.append((tuple(rng.randint(-limit, limit) for _ in range(3)), rng.randrange(4096), int(i % 4 > 0)))
    return result


def prepare(out):
    (out / "vectors.txt").write_text("".join(
        f"{x} {y} {z} {color} {lit}\n" for (x, y, z), color, lit in cases()))


def check(out):
    lines = (out / "results.txt").read_text().splitlines()
    levels = set()
    for (normal, color, lit), line in zip(cases(), lines, strict=True):
        level = lighting.brightness(normal) if lit else lighting.FULL
        levels.add(level)
        assert int(line) == lighting.shade(color, level), \
            f"{normal}, colour {color:03x}, lit {lit}: {int(line):03x}, expected {lighting.shade(color, level):03x}"
    assert {96, 97, 255, 256} <= levels, "the cases miss a limit"
