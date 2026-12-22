import random
from pathlib import Path

import mesh

CUBE = mesh.load_obj(Path(__file__).resolve().parents[1] / "assets/cube.obj")


def biggest():
    """A model that fills the memory completely, with random contents."""
    rng = random.Random(16)
    return mesh.Mesh(
        [tuple(rng.randint(-32768, 32767) for _ in range(3)) for _ in range(mesh.MAX_VERTICES)],
        [mesh.Triangle(tuple(rng.randrange(1024) for _ in range(3)), rng.randrange(4096),
                       tuple(rng.randint(-512, 511) for _ in range(3))) for _ in range(mesh.MAX_TRIANGLES)])


def numbers(model):
    """What the testbench writes when it reads the model back."""
    return ([f"{len(model.vertices)} {len(model.triangles)}"]
            + [" ".join(map(str, v)) for v in model.vertices]
            + [" ".join(map(str, (*t.corners, t.color, *t.normal))) for t in model.triangles])


def prepare(out):
    mesh.save_mem(CUBE, out / "cube")
    mesh.save_mem(biggest(), out / "biggest")


def check(out):
    for name, model in (("cube", CUBE), ("biggest", biggest())):
        got, want = (out / f"{name}.txt").read_text().splitlines(), numbers(model)
        assert len(got) == len(want), f"{name}: {len(got)} lines instead of {len(want)}"
        for number, (g, w) in enumerate(zip(got, want)):
            assert g.split() == w.split(), f"{name}, line {number}: {g}, expected {w}"
