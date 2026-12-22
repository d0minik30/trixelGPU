import geometry


def check(out):
    lines = (out / "results.txt").read_text().splitlines()
    assert len(lines) == 1024
    for i, line in enumerate(lines):
        got = tuple(int(word) for word in line.split())
        assert got == geometry.sincos(i << 6), f"angle {i}: {got}, expected {geometry.sincos(i << 6)}"
