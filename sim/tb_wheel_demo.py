import image
import wheel

RUNS = {"filled": {"WIREFRAME": 0}, "wireframe": {"WIREFRAME": 1}}


def check(out):
    frame = image.read_ppm(out / "wheel.ppm")
    image.save_png(frame, out / "wheel.png", scale=2)
    image.assert_same(frame, wheel.draw(out.name == "wireframe"), out)
