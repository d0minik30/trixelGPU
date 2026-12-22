from pathlib import Path

import image
import mesh
import render

ASSETS = Path(__file__).resolve().parents[1] / "assets"
CUBE, STAR = (mesh.load_obj(ASSETS / f"{name}.obj") for name in ("cube", "star"))
# The cube again, but with all 1,024 places for vertices in use. Its triangles use the
# first and the last ones.
FULL = mesh.Mesh(CUBE.vertices * 128, [
    mesh.Triangle(tuple(n + 1016 * (i % 2) for n in t.corners), t.color, t.normal)
    for i, t in enumerate(CUBE.triangles)])
MODELS = {"cube": CUBE, "star": STAR, "full": FULL, "loaded": CUBE}  # at power-up

# Every run draws several frames, one per (pitch, yaw, wireframe, lit).
RUNS = {"cube": {}, "star": {}, "full": {}, "loaded": {"LOAD_OTHER": 1}}
VIEWS = {"cube": [(0x1000, 0x1800, 0, 1), (0x1000, 0x1800, 1, 1), (0, 0, 0, 0), (0x5432, 0x2345, 0, 1)],
         "star": [(0x1000, 0x1800, 0, 1), (0x9ABC, 0xDEF0, 0, 0), (0x5432, 0x2345, 1, 0)],
         "full": [(0x1000, 0x1800, 0, 1)],
         "loaded": [(0xE000, 0x7000, 0, 1), (0x2000, 0x0800, 0, 1)]}


def prepare(out):
    mesh.save_mem(MODELS[out.name], out / "model")
    mesh.save_mem(STAR, out / "other")
    (out / "frames.txt").write_text("".join(
        " ".join(str(n) for n in view) + "\n" for view in VIEWS[out.name]))


def check(out):
    model = STAR if out.name == "loaded" else MODELS[out.name]
    assert len(list(out.glob("frame_*.ppm"))) == len(VIEWS[out.name])
    for number, view in enumerate(VIEWS[out.name]):
        frame = image.read_ppm(out / f"frame_{number}.ppm")
        image.save_png(frame, out / f"frame_{number}.png", scale=2)
        image.assert_same(frame, render.draw(model, *view), out)
