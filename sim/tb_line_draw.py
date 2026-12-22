import random

import raster

SPECIAL = [
    (5, 5, 5, 5), (0, 0, 319, 239), (319, 0, 0, 239), (0, 239, 319, 239), (319, 0, 319, 239),
    (10, 10, 20, 10), (10, 10, 20, 14), (10, 10, 20, 20), (10, 10, 14, 20),  # all 8 directions
    (10, 10, 10, 20), (20, 10, 10, 10), (20, 14, 10, 10), (20, 20, 10, 10), (14, 20, 10, 10),
    (10, 20, 10, 10), (20, 10, 10, 14), (14, 10, 10, 20), (10, 14, 20, 10), (10, 20, 14, 10),
    (-5, -5, -5, -5), (-20, 5, 10, 5), (310, 100, 330, 110), (400, 0, 500, 100),  # off-screen
    (-2048, -2048, 2047, 2047), (2047, -2048, -2048, 2047), (-2048, 100, 2047, 100),
]


def lines():
    rng = random.Random(5)
    near = [tuple(rng.randrange(-30, 350) for _ in range(4)) for _ in range(150)]
    short = [(x, y, x + rng.randint(-6, 6), y + rng.randint(-6, 6))
             for x, y in ((rng.randrange(320), rng.randrange(240)) for _ in range(150))]
    return SPECIAL + near + short


def prepare(out):
    (out / "lines.txt").write_text("".join("%d %d %d %d\n" % line for line in lines()))


def check(out):
    got = (out / "pixels.txt").read_text().splitlines()
    assert len(got) == len(lines()), f"{len(got)} lines drawn instead of {len(lines())}"
    for line, text in zip(lines(), got):
        numbers = [int(word) for word in text.split()[:-1]]
        pixels = list(zip(numbers[::2], numbers[1::2]))
        expected = raster.line_pixels(*line)
        assert pixels == expected, f"line {line}: got {pixels[:8]}..., expected {expected[:8]}..."
