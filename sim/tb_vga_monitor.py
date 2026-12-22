import numpy as np

import image


def check(out):
    y, x = np.mgrid[0:480, 0:640]
    value = (x * 5 + y * 3) % 4095 + 1
    expected = np.stack([value >> 8, value >> 4 & 15, value & 15], axis=2).astype(np.uint8)
    image.assert_same(image.read_ppm(out / "good_0.ppm"), expected, out)

    late = image.read_ppm(out / "late_0.ppm")
    assert image.count_different(late, expected) > 0, "a picture shifted by one pixel was accepted"
    image.assert_same(late[:, 1:], expected[:, :-1], out)  # and it is shifted by exactly one
