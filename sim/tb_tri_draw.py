import raster
import triangles


def cases():
    """Filled and wireframe triangles in turn: (wireframe, triangle)."""
    everything = triangles.awkward()[:2] + triangles.awkward()[5:] + triangles.random_ones(11, 60, 15)
    return [(wire, t) for i, t in enumerate(everything) for wire in ((0, 1) if i % 2 else (1, 0))]


def prepare(out):
    (out / "triangles.txt").write_text("".join(
        " ".join(map(str, (wire, *(n for corner in t for n in corner)))) + "\n"
        for wire, t in cases()))


def check(out):
    got = raster.pixel_lists((out / "pixels.txt").read_text())
    assert len(got) == len(cases()), f"{len(got)} triangles drawn instead of {len(cases())}"
    for (wire, triangle), pixels in zip(cases(), got):
        expected = raster.wire_pixels(*triangle) if wire else raster.fill_pixels(*triangle)
        assert pixels == expected, (f"{'wireframe' if wire else 'filled'} {triangle}: "
                                    f"{len(pixels)} pixels instead of {len(expected)}")
