import numpy as np

import image
import pattern
import wheel

RUNS = {"wheel": {"SWITCHES": 0}, "wireframe": {"SWITCHES": 1}, "pattern": {"SWITCHES": 2}}


def check(out):
    first = image.read_ppm(out / "screen_0.ppm")
    image.assert_same(first, np.zeros_like(first), out)

    expected = {"wheel": lambda: wheel.draw(False), "wireframe": lambda: wheel.draw(True),
                "pattern": lambda: pattern.draw(0)}[out.name]()
    shown = image.read_ppm(out / "screen_1.ppm")
    image.save_png(shown, out / "screen_1.png")
    image.assert_same(shown, expected.repeat(2, axis=0).repeat(2, axis=1), out)
