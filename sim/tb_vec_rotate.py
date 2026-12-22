import random

import geometry


def cases():
    rng = random.Random(14)
    result = []
    for i in range(400):
        limit = 32767 if i % 3 == 0 else 16384
        vector = [rng.choice([-limit, 0, limit, rng.randint(-limit, limit)]) for _ in range(3)]
        result.append((geometry.matrix(rng.randrange(65536), rng.randrange(65536)), vector))
    straight = geometry.matrix(0, 0)
    return [(straight, [-32768, 32767, 1])] + result


def prepare(out):
    (out / "vectors.txt").write_text("".join(
        " ".join(str(n) for row in (*m, v) for n in row) + "\n" for m, v in cases()))


def check(out):
    lines = (out / "results.txt").read_text().splitlines()
    for (m, v), line in zip(cases(), lines, strict=True):
        got, want = tuple(int(word) for word in line.split()), geometry.rotate(m, v)
        assert got == want, f"{m} * {v}: {got}, expected {want}"
