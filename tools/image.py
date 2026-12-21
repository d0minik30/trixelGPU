"""Reading, saving and comparing frames.

A frame is a numpy array [row, column, channel] with values 0..15, which is
exactly what the hardware stores (4 bits each for red, green and blue).
"""
from pathlib import Path

import numpy as np
from PIL import Image


def read_ppm(path):
    """Read a frame that a testbench saved with save_ppm (sim/image_pkg.vhd)."""
    words = Path(path).read_text().split()
    if words[0] != "P3" or words[3] != "15":
        raise ValueError(f"{path}: not a text PPM with values 0..15")
    width, height = int(words[1]), int(words[2])
    values = np.array(words[4:], dtype=np.uint8)
    if values.size != width * height * 3:
        raise ValueError(f"{path}: expected {width * height * 3} values, found {values.size}")
    return values.reshape(height, width, 3)


def save_png(image, path, scale=1):
    """Save a frame as PNG. 0..15 becomes 0..255 (times 17)."""
    big = np.repeat(np.repeat(image, scale, axis=0), scale, axis=1)
    Image.fromarray((big * 17).astype(np.uint8), "RGB").save(path)


def _differs(a, b):
    return (np.asarray(a) != np.asarray(b)).any(axis=2)


def count_different(a, b):
    """Number of pixels that are not exactly equal."""
    return int(_differs(a, b).sum())


def assert_same(actual, expected, out):
    """Fail unless both frames are identical. Saves difference.png if not."""
    if actual.shape != expected.shape:
        raise AssertionError(f"size {actual.shape} instead of {expected.shape}")
    different = _differs(actual, expected)
    if different.any():
        red = np.zeros((*different.shape, 3), np.uint8)
        red[different] = [15, 0, 0]
        save_png(red, Path(out) / "difference.png")
        y, x = np.argwhere(different)[0]
        raise AssertionError(
            f"{different.sum()} of {different.size} pixels differ, first at x={x} y={y}: "
            f"got {actual[y, x].tolist()}, expected {expected[y, x].tolist()}")
