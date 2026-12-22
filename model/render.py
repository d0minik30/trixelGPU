"""Reference for whole frames: draws a model exactly like the hardware does."""
import numpy as np

import geometry
import lighting
import raster

BACKGROUND = (1, 1, 2)


def draw(mesh, pitch, yaw, wireframe=False, lit=True):
    """Return the frame as an array [row, column, channel] with values 0..15.

    Wireframe is never lit: a line has no side that light could fall on.
    """
    frame = np.empty((raster.HEIGHT, raster.WIDTH, 3), np.uint8)
    frame[:] = BACKGROUND
    nearest = np.zeros((raster.HEIGHT, raster.WIDTH), np.int64)  # 0: nothing drawn yet

    m = geometry.matrix(pitch, yaw)
    points = [geometry.project(geometry.rotate(m, v)) for v in mesh.vertices]
    for triangle in mesh.triangles:
        corners = [points[i] for i in triangle.corners]
        if any(p.too_close for p in corners):
            continue
        at = [(p.x, p.y) for p in corners]
        if wireframe:
            pixels = [(x, y, raster.IN_FRONT) for x, y in raster.wire_pixels(*at)]
        else:
            pixels = raster.fill_with_depth(*at, [p.depth for p in corners])
        color = triangle.color
        if lit and not wireframe:
            normal = geometry.rotate(m, lighting.widen(triangle.normal))
            color = lighting.shade(color, lighting.brightness(normal))
        color = color >> 8, color >> 4 & 15, color & 15
        for x, y, depth in pixels:
            if depth > nearest[y, x]:
                nearest[y, x] = depth
                frame[y, x] = color
    return frame
