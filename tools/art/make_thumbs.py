#!/usr/bin/env python3
"""Small previews of every skin for the collection, and the reflection panorama."""

from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ART = Path(__file__).resolve().parents[2] / "assets/textures"
OUT = ART / "thumbs"
SIZE = 288
CELL = 384
# Where the picture of a board is cut out, if not in the middle.
BOARD_CROPS = {"hippo_inlay": (240, 130, 880, 770)}


def die(path):
    """An isometric die showing 1 on top, 3 and 2 on the sides."""
    atlas = Image.open(path).convert("RGB")
    big = SIZE * 2
    out = Image.new("RGBA", (big, big))
    s = big * 0.46
    c = np.array([big / 2, big / 2])
    r, l, u = np.array([0.866, 0.5]) * s, np.array([-0.866, 0.5]) * s, np.array([0, -1.0]) * s
    # face value, origin (top left corner of the face), right edge, down edge, brightness
    for value, origin, right, down, light in (
        (1, c + l + u, -l, r, 1.06),
        (3, c + l + u, r, -u, 0.90),
        (2, c + l + r + u, -l, -u, 0.72),
    ):
        x, y = (value - 1) % 3 * CELL, (value - 1) // 3 * CELL
        cell = atlas.crop((x, y, x + CELL, y + CELL))
        m = np.array([[right[0], down[0]], [right[1], down[1]]]) / CELL
        inv = np.linalg.inv(m)
        off = -inv @ origin
        face = cell.convert("RGBA").transform((big, big), Image.AFFINE, (*inv[0], off[0], *inv[1], off[1]), Image.BICUBIC)
        rgb = face.convert("RGB").point(lambda v, k=light: min(int(v * k), 255))
        out.paste(rgb, (0, 0), face.getchannel("A"))
    mask = Image.new("L", (big, big))
    hexagon = [tuple(p) for p in (c + u, c + r + u, c + r, c + r + l, c + l, c + l + u)]
    ImageDraw.Draw(mask).polygon(hexagon, fill=255)
    soft = mask.filter(ImageFilter.GaussianBlur(14)).point(lambda v: 255 if v > 118 else 0)
    alpha = ImageChops.multiply(out.getchannel("A"), soft.filter(ImageFilter.GaussianBlur(1.5)))
    out.putalpha(alpha)
    return out.resize((SIZE, SIZE), Image.LANCZOS)


def studio():
    """Softboxes for the reflections on glazed and metal dice."""
    y, x = np.mgrid[0:256, 0:512]
    u, v = x / 512, y / 256
    base = 0.34 + 0.30 * np.clip(1 - v * 1.6, 0, 1)
    img = np.stack([base * 1.02, base, base * 1.0], -1)

    def box(cu, cv, w, h, color):
        d = np.maximum(abs((u - cu + 0.5) % 1 - 0.5) / w, abs(v - cv) / h)
        m = np.clip((1.15 - d) / 0.3, 0, 1)[..., None]
        return img * (1 - m) + np.array(color) * m

    img = box(0.18, 0.22, 0.10, 0.13, (1.0, 0.97, 0.9))
    img = box(0.62, 0.26, 0.05, 0.18, (0.86, 0.93, 1.0))
    img = box(0.86, 0.16, 0.07, 0.07, (1.0, 1.0, 1.0))
    Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(ART / "studio.png")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for path in sorted((ART / "dice").glob("*_albedo.png")):
        die(path).save(OUT / f"dice_{path.stem.removesuffix('_albedo')}.png")
    for path in sorted((ART / "boards").glob("*_albedo.jpg")):
        name = path.stem.removesuffix("_albedo")
        crop = BOARD_CROPS.get(name, (320, 420, 960, 1060))
        Image.open(path).crop(crop).resize((SIZE, SIZE), Image.LANCZOS).save(OUT / f"board_{name}.png")
    for path in sorted((ART / "tables").glob("*.jpg")):
        image = Image.open(path).crop((0, 300, 1200, 1500)).resize((SIZE, SIZE), Image.LANCZOS)
        image.save(OUT / f"table_{path.stem}.png")
    studio()


if __name__ == "__main__":
    main()
