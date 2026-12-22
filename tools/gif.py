"""Makes the GIF of the spinning cube:  python tools/gif.py

The frames are drawn by the simulated hardware (sim/tb_render_core.vhd). Each one is
compared with the Python reference before the GIF is saved as docs/images/cube.gif.
"""
import shutil
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT / "tools"), str(ROOT / "model")]
sys.dont_write_bytecode = True

import image  # noqa: E402
import mesh  # noqa: E402
import render  # noqa: E402
import runner  # noqa: E402

FRAMES, MILLISECONDS = 150, 40  # 25 frames per second, 6 seconds
MODEL = "cube"
FIRST_PITCH, FIRST_YAW = 0x1000, 0x1800  # the same start as rtl/trixel_top.vhd


def views(count):
    """(pitch, yaw) for every frame: one turn up and down, two turns sideways."""
    return [((FIRST_PITCH + i * 65536 // count) % 65536,
             (FIRST_YAW + i * 2 * 65536 // count) % 65536) for i in range(count)]


def split(items, parts):
    """Cut a list into parts that are as equal as possible."""
    return [items[len(items) * i // parts:len(items) * (i + 1) // parts] for i in range(parts)]


def save(frames, path, milliseconds):
    """Save frames as an endless GIF, twice as large and with exactly their colours."""
    colors = np.unique(np.concatenate([np.unique(f.reshape(-1, 3), axis=0) for f in frames]), axis=0)
    if len(colors) > 256:
        raise ValueError(f"{len(colors)} colours, but a GIF can only have 256")
    number = np.zeros((16, 16, 16), np.uint8)
    number[tuple(colors.T)] = np.arange(len(colors))
    pictures = []
    for frame in frames:
        picture = Image.fromarray(number[tuple(np.moveaxis(frame, 2, 0))].repeat(2, 0).repeat(2, 1), "P")
        picture.putpalette((colors * 17).tobytes())
        pictures.append(picture)
    pictures[0].save(path, save_all=True, append_images=pictures[1:], duration=milliseconds,
                     loop=0, optimize=False)


def draw(project, model, part, out):
    """Let the simulated hardware draw some views, and check them."""
    shutil.rmtree(out, ignore_errors=True)
    out.mkdir(parents=True)
    mesh.save_mem(model, out / "model")
    (out / "frames.txt").write_text("".join(f"{pitch} {yaw} 0\n" for pitch, yaw in part))
    ok, log = project.run("tb_render_core", out)
    if not ok:
        raise SystemExit(log)
    frames = [image.read_ppm(out / f"frame_{i}.ppm") for i in range(len(part))]
    for frame, view in zip(frames, part):
        image.assert_same(frame, render.draw(model, *view, lit=False), out)
    return frames


def main():
    start = time.time()
    project = runner.Project(ROOT)
    compiled = project.compile()
    if not compiled.ok:
        raise SystemExit(compiled.detail)
    model = mesh.load_obj(ROOT / "assets" / f"{MODEL}.obj")
    folder = project.build / "gif"
    print(f"Drawing {FRAMES} frames in {runner.WORKERS} simulations, about a minute ...", flush=True)
    with ThreadPoolExecutor(runner.WORKERS) as pool:
        jobs = [pool.submit(draw, project, model, part, folder / str(i))
                for i, part in enumerate(split(views(FRAMES), runner.WORKERS))]
        frames = [frame for job in jobs for frame in job.result()]
    path = ROOT / "docs/images" / f"{MODEL}.gif"
    save(frames, path, MILLISECONDS)
    print(f"{path.relative_to(ROOT)}: {len(frames)} frames, all equal to the reference, "
          f"{path.stat().st_size / 1e6:.1f} MB, {time.time() - start:.0f} s")


if __name__ == "__main__":
    main()
