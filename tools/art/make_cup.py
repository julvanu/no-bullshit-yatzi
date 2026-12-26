#!/usr/bin/env python3
"""Paints the leather of the dice cup: once around it, from the rim (top) to the bottom.

Writes assets/textures/cup/leather_{albedo,normal}.jpg (see game/stage/cup_mesh.gd).
"""

from pathlib import Path

import numpy as np
from noise import fbm, mix, normal_map, ramp, rgb, smooth, value_noise, voronoi
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "assets/textures/cup"
W, H = 1536, 512
AROUND = 12.6  # world units around the cup
UNIT = W / AROUND
X, Y = np.meshgrid((np.arange(W) + 0.5) / UNIT, (np.arange(H) + 0.5) / H * 4.4)


def leather():
    # Noise on a cylinder, so that it closes without a seam.
    a = X / AROUND * 2 * np.pi
    p = [np.cos(a) * 2, np.sin(a) * 2, Y]
    f1, f2, ident = voronoi(*[q * 7 for q in p], seed=3)
    crease = smooth(0.16, 0.0, f2 - f1)
    cloud = fbm(*[q * 0.9 for q in p], seed=5)
    worn = smooth(0.1, 0.6, fbm(*[q * 1.7 for q in p], seed=8))
    tone = 0.45 + 0.35 * cloud + 0.08 * ident + 0.05 * value_noise(*[q * 30 for q in p], seed=9)
    color = ramp(tone, ["#4a2110", "#74371a", "#9a5026", "#b96c37"])
    color = mix(color, rgb("#cf8a52"), worn * 0.35) * (1 - 0.28 * crease)[..., None]
    height = -0.018 * crease

    def pressed(d, width):
        """A line pressed into the leather."""
        nonlocal color, height
        m = smooth(width, width * 0.4, abs(d))
        color = mix(color, rgb("#2c1208"), m * 0.7)
        height = height - 0.03 * m

    def stitches(along, across):
        nonlocal color, height
        pitch = 0.21
        s = (along / pitch) % 1 - 0.5
        d = np.hypot(np.maximum(abs(s) * pitch - 0.05, 0), across)
        m = smooth(0.034, 0.022, d)
        hole = smooth(0.060, 0.030, d) * (1 - m)
        color = mix(mix(color, rgb("#2c1208"), hole * 0.6), rgb("#f0d9a8"), m)
        height = height + 0.03 * m

    pitches = round(AROUND / 0.21)
    for y in (0.62, 3.86):
        pressed(Y - y + 0.13, 0.03)
        pressed(Y - y - 0.13, 0.03)
        stitches(X / AROUND * pitches * 0.21, Y - y)
    # The seam where the leather meets.
    seam = X - AROUND * 0.32
    middle = (Y > 0.80) & (Y < 3.68)
    pressed(np.where(middle, seam, 9.0), 0.03)
    for side in (-0.13, 0.13):
        stitches(Y, np.where(middle, seam - side, 9.0))
    return color, height


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    color, height = leather()
    for kind, data in (("albedo", color), ("normal", normal_map(height, UNIT))):
        image = Image.fromarray((np.clip(data, 0, 1) * 255 + 0.5).astype(np.uint8))
        image.save(OUT / f"leather_{kind}.jpg", quality=90, subsampling=0)


if __name__ == "__main__":
    main()
