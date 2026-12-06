"""Generates the fence contact-shadow strips.

A radial blob tiled along a wall repeats its bright seams every texture width,
so the strip has to be a gradient that is *constant along the wall's length*:
only the cross-axis carries the falloff. Run: python3 tools/make_fence_shadow.py
"""
from pathlib import Path
import math
from PIL import Image

OUT = Path("assets/pilot/characters")


def ramp(t: float) -> float:
    """Soft edge, solid middle: 0 at both ends, 1 in the centre."""
    return max(0.0, 1.0 - abs(2.0 * t - 1.0)) ** 0.55


def strip(length: int, cross: int, across_x: bool) -> Image.Image:
    """`length` runs along the wall and must be constant; `cross` carries the ramp."""
    size = (cross, length) if across_x else (length, cross)
    im = Image.new("RGBA", size, (0, 0, 0, 0))
    px = im.load()
    for i in range(cross):
        a = int(round(255 * ramp((i + 0.5) / cross)))
        for j in range(length):
            x, y = (i, j) if across_x else (j, i)
            px[x, y] = (12, 26, 8, a)
    return im


# 8 px along the wall is enough to tile seamlessly; 32 px across holds the ramp.
strip(8, 32, False).save(OUT / "fence_shadow_h.png")
strip(8, 32, True).save(OUT / "fence_shadow_v.png")
print("wrote", OUT / "fence_shadow_h.png", OUT / "fence_shadow_v.png")
