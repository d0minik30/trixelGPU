import raster
import triangles


def cases():
    everything = (triangles.awkward() + triangles.random_ones(9, 200, 18)
                  + triangles.random_ones(10, 16, 110))
    return [t for t in everything if raster.setup(*t).visible]


def depths():
    return triangles.depths(21, len(cases()))


def prepare(out):
    with open(out / "setups.txt", "w") as file:
        for triangle, depth in zip(cases(), depths()):
            s = raster.setup(*triangle)
            words = [f"{n & (1 << bits) - 1:0{digits}X}" for edge in s.edges
                     for n, bits, digits in zip(edge, (36, 24, 24), (9, 6, 6))]
            words += [f"{n:07X}" for n in raster.depth_setup(*triangle, depth)]
            print(s.x0, s.x1, s.y0, s.y1, *words, file=file)


def check(out):
    got = raster.pixel_lists((out / "pixels.txt").read_text())
    assert len(got) == len(cases())
    for triangle, depth, pixels in zip(cases(), depths(), got):
        expected = raster.fill_with_depth(*triangle, depth)
        assert pixels == expected, (f"{triangle}: {len(pixels)} pixels instead of {len(expected)}, "
                                    f"only in one of them: {sorted(set(pixels) ^ set(expected))[:5]}")
