import random

import raster
import triangles


def cases():
    rng = random.Random(6)
    extreme = [tuple((rng.choice([-32768, 32767, rng.randint(-32768, 32767)]),
                      rng.choice([-32768, 32767, rng.randint(-32768, 32767)])) for _ in range(3))
               for _ in range(200)]
    return (triangles.awkward() + triangles.random_ones(7, 300, 40)
            + triangles.random_ones(8, 100, 400) + extreme)


def prepare(out):
    (out / "triangles.txt").write_text(
        "".join(" ".join(str(n) for corner in t for n in corner) + "\n" for t in cases()))


def check(out):
    results = (out / "results.txt").read_text().splitlines()
    assert len(results) == len(cases())
    seen_visible = 0
    for triangle, line in zip(cases(), results):
        words = line.split()
        want = raster.setup(*triangle)
        assert words[0] == str(int(want.visible)), f"{triangle}: visible is {words[0]}"
        if want.visible:
            seen_visible += 1
            box = [int(word) for word in words[1:5]]
            assert box == [want.x0, want.x1, want.y0, want.y1], f"{triangle}: box {box}, {want}"
            got = [int(word, 16) for word in words[5:]]
            expected = [n & (1 << bits) - 1 for edge in want.edges for n, bits in zip(edge, (36, 21, 21))]
            expected.append(want.double_area)
            assert got == expected, f"{triangle}: edges {got}, expected {expected}"
    assert seen_visible > 100, f"only {seen_visible} visible triangles tested"
