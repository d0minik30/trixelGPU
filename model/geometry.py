"""Reference for the 3D part: turning a point and projecting it onto the screen.

Whole numbers only, bit for bit like the VHDL. Axes: x right, y up, z towards the
viewer. The camera is at z = 3 and looks at the middle of the model.
"""
import math
from dataclasses import dataclass

CAMERA = 3 << 14      # Q4.14
NEAREST = 1 << 14     # closest distance to the camera that can be drawn
ZOOM = 300            # a point at distance 1.0 moves 300 pixels when it moves by 1.0
MIDDLE_X, MIDDLE_Y = 160 << 4, 120 << 4  # Q12.4

SINE = [round(math.sin(2 * math.pi * i / 1024) * 16384) for i in range(1024)]  # Q2.14


def rounded(value, bits):
    """Drop fraction bits, rounding to the nearest."""
    return (value + (1 << bits - 1)) >> bits


def sincos(angle):
    """65536 is a full turn. Only the top 10 bits are used."""
    index = angle >> 6 & 1023
    return SINE[index], SINE[(index + 256) & 1023]


def matrix(pitch, yaw):
    """Turn around the vertical axis by 'yaw', then tilt by 'pitch'. Q2.14."""
    sin_p, cos_p = sincos(pitch)
    sin_y, cos_y = sincos(yaw)

    def times(a, b):
        return rounded(a * b, 14)

    return ((cos_y, 0, sin_y),
            (times(sin_p, sin_y), cos_p, -times(sin_p, cos_y)),
            (-times(cos_p, sin_y), sin_p, times(cos_p, cos_y)))


def rotate(m, vector):
    """Q2.14 matrix times Q2.14 vector gives Q4.14."""
    return tuple(rounded(sum(a * b for a, b in zip(row, vector)), 14) for row in m)


@dataclass(frozen=True)
class Projected:
    x: int = 0       # Q12.4
    y: int = 0
    depth: int = 0   # larger is nearer
    too_close: bool = False


def project(vector):
    """Where a point appears on the screen. Everything shrinks with 1 / distance."""
    x, y, z = vector
    distance = CAMERA - z
    if distance < NEAREST:
        return Projected(too_close=True)
    scale = (ZOOM << 23) // distance  # UQ9.9
    return Projected(MIDDLE_X + rounded(x * scale, 19), MIDDLE_Y - rounded(y * scale, 19), scale >> 2)
