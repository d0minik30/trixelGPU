import numpy as np

import image
import text


def check(out):
    # All numbers from 0 to 99, ten in a row, each in a field of 64 x 24 pixels
    field = np.zeros((24, 64, 3), np.uint8)
    rows = [np.concatenate([text.add_fps(field, tens * 10 + ones) for ones in range(10)], axis=1)
            for tens in range(10)]
    # and one whole screen, where nothing else may appear
    screen = text.add_fps(np.zeros((240, 320, 3), np.uint8), 60)
    for name, expected in (("numbers", np.concatenate(rows)), ("screen", screen)):
        actual = image.read_ppm(out / f"{name}.ppm")
        image.save_png(actual, out / f"{name}.png", scale=2)
        image.assert_same(actual, expected, out)
