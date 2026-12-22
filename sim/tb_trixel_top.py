import re
from pathlib import Path

import numpy as np

import image
import mesh
import pattern
import render
import text

ROOT = Path(__file__).resolve().parents[1]
CUBE = mesh.load_obj(ROOT / "assets/cube.obj")

# Switches: 1 = wireframe, 2 = test pattern, 4 = no lighting. LATER is how they are set
# while the first frame is being drawn, so it counts from picture 2 on.
# The arrows are not pressed equally often, so that swapped pins cannot cancel out.
RUNS = {"arrows": {"SWITCHES": 4, "LATER": 0, "PICTURES": 3, "UP": 3, "DOWN": 1, "LEFT": 1, "RIGHT": 4},
        "pause": {"SWITCHES": 1, "LATER": 1, "PICTURES": 3, "CENTER": 1},
        "pattern": {"SWITCHES": 2, "LATER": 2, "PICTURES": 2}}


def constant(name):
    """A constant as written in the VHDL: x"1800", to_signed(256, 12) or 128."""
    source = (ROOT / "rtl/anim_ctrl.vhd").read_text(encoding="utf-8")
    value = re.search(rf"constant {name}\s*: \w+ := (.*?);", source)[1]
    return int(value[2:-1], 16) if value[0] == "x" else int(re.search(r"\d+", value)[0])


def angles(run, number):
    """The angles of a picture. The buttons are pressed while the first one is drawn."""
    result = []
    for axis, more, less in (("PITCH", "DOWN", "UP"), ("YAW", "RIGHT", "LEFT")):
        speed = constant(f"FIRST_{axis}_SPEED")
        pressed = speed + constant("PRESS") * (RUNS[run].get(more, 0) - RUNS[run].get(less, 0))
        later = 0 if run == "pause" else pressed
        result.append((constant(f"FIRST_{axis}") + speed + later * (number - 1)) % 65536)
    return result


def prepare(out):
    mesh.save_mem(CUBE, out / "model")


def check(out):
    run = RUNS[out.name]
    for number in range(run["PICTURES"]):
        switches = run["SWITCHES" if number < 2 else "LATER"]
        if number == 0:  # nothing was drawn before the first picture
            expected = np.zeros((240, 320, 3), np.uint8)
        elif switches & 2:
            expected = pattern.draw(number - 1)
        else:
            expected = render.draw(CUBE, *angles(out.name, number), wireframe=bool(switches & 1),
                                   lit=not switches & 4)
        if not switches & 2:
            # A "second" is a little longer than one picture here, so it counts 1.
            expected = text.add_fps(expected, min(number, 1))
        shown = image.read_ppm(out / f"screen_{number}.ppm")
        image.save_png(shown, out / f"screen_{number}.png")
        image.assert_same(shown, expected.repeat(2, axis=0).repeat(2, axis=1), out)
