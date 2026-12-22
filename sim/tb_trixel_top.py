import re
from pathlib import Path

import numpy as np

import image
import mesh
import pattern
import render

ROOT = Path(__file__).resolve().parents[1]
CUBE = mesh.load_obj(ROOT / "assets/cube.obj")
RUNS = {"cube": {"SWITCHES": 0}, "wireframe": {"SWITCHES": 1}, "pattern": {"SWITCHES": 2}}


def first_angles():
    """The view the cube starts with, as written in the VHDL."""
    text = (ROOT / "rtl/trixel_top.vhd").read_text(encoding="utf-8")
    return [int(re.search(rf"constant {name}\s*: angle_t := x\"(\w+)\"", text)[1], 16)
            for name in ("FIRST_PITCH", "FIRST_YAW")]


def prepare(out):
    mesh.save_mem(CUBE, out / "model")


def check(out):
    first = image.read_ppm(out / "screen_0.ppm")
    image.assert_same(first, np.zeros_like(first), out)

    if out.name == "pattern":
        expected = pattern.draw(0)
    else:
        expected = render.draw(CUBE, *first_angles(), out.name == "wireframe", lit=False)
    shown = image.read_ppm(out / "screen_1.ppm")
    image.save_png(shown, out / "screen_1.png")
    image.assert_same(shown, expected.repeat(2, axis=0).repeat(2, axis=1), out)
