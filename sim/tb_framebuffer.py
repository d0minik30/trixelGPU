import numpy as np

import image


def expected_picture():
    y, x = np.mgrid[0:240, 0:320]
    picture = np.stack([x // 20, y // 15, 15 - x // 20], axis=2).astype(np.uint8)
    picture[[0, -1], :] = 15
    picture[:, [0, -1]] = 15
    picture[10:30, 10:40] = 15
    return picture


def check(out):
    for name, expected in (("frame_0", expected_picture()), ("frame_1", 15 - expected_picture())):
        actual = image.read_ppm(out / f"{name}.ppm")
        image.save_png(actual, out / f"{name}.png", scale=2)
        image.assert_same(actual, expected, out)
