import numpy as np

import image
import pattern


def check(out):
    first = image.read_ppm(out / "screen_0.ppm")
    image.assert_same(first, np.zeros_like(first), out)

    shown = image.read_ppm(out / "screen_1.ppm")
    image.save_png(shown, out / "screen_1.png")
    image.assert_same(shown, pattern.draw(0).repeat(2, axis=0).repeat(2, axis=1), out)
