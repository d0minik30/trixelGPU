"""Reference for the lighting. Whole numbers only, bit for bit like the VHDL.

Every triangle has one brightness. The light is infinitely far away, like the sun, so
only the direction that the triangle faces matters.
"""

FULL = 256     # brightness 1.0
AMBIENT = 96   # light from everywhere, so that sides in the shade are not black
# Direction towards the light. Its length, 160, is the brightness it adds to a triangle
# that faces it directly. Together with AMBIENT that makes FULL.
LIGHT = (-60, 90, 118)


def widen(normal):
    """Q1.9, as stored with the model, to Q2.14, which can be rotated like a vertex."""
    return tuple(n << 5 for n in normal)


def brightness(normal):
    """UQ1.8 for a rotated normal in Q4.14."""
    direct = (sum(n * towards for n, towards in zip(normal, LIGHT)) + (1 << 13)) >> 14
    return min(AMBIENT + max(direct, 0), FULL)


def shade(color, level):
    """A 12-bit colour, darkened."""
    red, green, blue = ((channel * level + 128) >> 8 for channel in (color >> 8, color >> 4 & 15, color & 15))
    return red << 8 | green << 4 | blue
