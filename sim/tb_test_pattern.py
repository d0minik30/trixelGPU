import image
import pattern


def check(out):
    for name, box_x in (("box_0", 0), ("box_1", 1), ("jump_0", 0), ("jump_304", 304),
                        ("jump_back", 0)):
        actual = image.read_ppm(out / f"{name}.ppm")
        image.save_png(actual, out / f"{name}.png", scale=2)
        try:
            image.assert_same(actual, pattern.draw(box_x), out)
        except AssertionError as error:
            raise AssertionError(f"{name}: {error}") from None
