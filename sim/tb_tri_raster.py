import raster
import triangles


def cases():
    everything = (triangles.awkward() + triangles.random_ones(9, 200, 18)
                  + triangles.random_ones(10, 16, 110))
    return [t for t in everything if raster.setup(*t).visible]


def prepare(out):
    with open(out / "setups.txt", "w") as file:
        for triangle in cases():
            s = raster.setup(*triangle)
            words = [f"{n & (1 << bits) - 1:0{digits}X}" for edge in s.edges
                     for n, bits, digits in zip(edge, (36, 24, 24), (9, 6, 6))]
            print(s.x0, s.x1, s.y0, s.y1, *words, file=file)


def check(out):
    got = raster.pixel_lists((out / "pixels.txt").read_text())
    assert len(got) == len(cases())
    for triangle, pixels in zip(cases(), got):
        expected = raster.fill_pixels(*triangle)
        assert pixels == expected, (f"{triangle}: {len(pixels)} pixels instead of {len(expected)}, "
                                    f"only in one of them: {sorted(set(pixels) ^ set(expected))[:5]}")
