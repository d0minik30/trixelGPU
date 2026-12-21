import numpy as np

import image


def check(out):
    expected = np.array([[[0, 0, 0], [15, 0, 0], [0, 15, 0]],
                         [[0, 0, 15], [1, 2, 3], [15, 14, 13]]], np.uint8)
    image.assert_same(image.read_ppm(out / "small.ppm"), expected, out)
