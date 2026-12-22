"""Reference for rtl/test_pattern.vhd: what the test pattern must look like."""
import numpy as np

WIDTH, HEIGHT = 320, 240
BOX_SIZE, BOX_TOP = 16, 52
BARS = [(15, 15, 15), (15, 15, 0), (0, 15, 15), (0, 15, 0),
        (15, 0, 15), (15, 0, 0), (0, 0, 15), (0, 0, 0)]


def draw(box_x):
    frame = np.zeros((HEIGHT, WIDTH, 3), np.uint8)
    for i, color in enumerate(BARS):
        frame[:120, i * 40:(i + 1) * 40] = color
    ramp = np.arange(WIDTH) // 20          # 0..15 from left to right
    for i, channels in enumerate([[0], [1], [2], [0, 1, 2]]):
        for channel in channels:           # red, green, blue, grey
            frame[120 + i * 30:150 + i * 30, :, channel] = ramp
    box = frame[BOX_TOP:BOX_TOP + BOX_SIZE, box_x:box_x + BOX_SIZE]
    box[:] = 15 - box                      # inverted, so it shows on every bar
    frame[[0, -1], :] = 15
    frame[:, [0, -1]] = 15
    return frame
