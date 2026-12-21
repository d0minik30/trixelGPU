import numpy as np

import image


def check(out):
    address = np.arange(320 * 240).reshape(240, 320)
    value = address * 7 % 4095 + 1
    stored = np.stack([value >> 8, value >> 4 & 15, value & 15], axis=2).astype(np.uint8)
    doubled = stored.repeat(2, axis=0).repeat(2, axis=1)
    image.assert_same(image.read_ppm(out / "screen_0.ppm"), doubled, out)
