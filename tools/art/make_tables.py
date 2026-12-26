#!/usr/bin/env python3
"""Paints the backgrounds (the table the board lies on), 1200x2400.

Writes assets/textures/tables/<table>.jpg. Every table has a matching UI palette in
game/look/catalog.gd.

Usage: tools/art/make_tables.py [table ...]
"""

import sys
from pathlib import Path

import hippo
import numpy as np
from noise import fbm, mix, ramp, rgb, smooth, value_noise, voronoi
from PIL import Image, ImageDraw, ImageFilter, ImageOps

OUT = Path(__file__).resolve().parents[2] / "assets/textures/tables"
W, H = 1200, 2400
X, Y = np.meshgrid((np.arange(W) + 0.5) / W * 2 - 1, (np.arange(H) + 0.5) / W * 2 - 2)
PX = 2.0 / W


def flat(color):
    return np.broadcast_to(rgb(color), (H, W, 3)).copy()


def grain(c, amount=0.03, seed=1):
    n = value_noise(X * 300, Y * 300, seed=seed) * 0.6 + fbm(X * 40, Y * 40, octaves=3, seed=seed + 1) * 0.6
    return c * (1 + amount * n)[..., None]


def cutouts():
    """Scissor-cut fronds and pebbles in painted paper, lying loosely on cobalt."""
    c = flat("#2443a8") * (1 + 0.10 * fbm(X * 1.3, Y * 5, octaves=5, seed=2))[..., None]
    rng = np.random.default_rng(14)

    def frond(cx, cy, length, angle, leaves, width, bend):
        """A stem with rounded lobes, as one polygon mask."""
        im = Image.new("L", (W * 2, H * 2))
        d = ImageDraw.Draw(im)
        prev = None
        for i in range(61):
            t = i / 60
            a = angle + bend * (t - 0.5)
            x = cx + length * (t - 0.5) * np.cos(a)
            y = cy + length * (t - 0.5) * np.sin(a)
            q = ((x + 1) * W, (y + 2) * W)
            if prev:
                d.line([prev, q], fill=255, width=int(width * W * 0.75))
            prev = q
        for i in range(leaves):
            t = (i + 0.5) / leaves
            a = angle + bend * (t - 0.5)
            bx = cx + length * (t - 0.5) * np.cos(a)
            by = cy + length * (t - 0.5) * np.sin(a)
            for side in (-1, 1):
                reach = width * (2.2 + 2.6 * np.sin(np.pi * min(t * 0.9 + 0.12, 1))) * rng.uniform(0.85, 1.15)
                la = a + side * rng.uniform(0.95, 1.2)
                for s in np.linspace(0, 1, 26):
                    curl = la - side * 0.35 * s
                    r = width * (0.42 + 0.42 * np.sin(np.pi * (0.15 + 0.75 * s)))
                    x = (bx + reach * s * np.cos(curl) + 1) * W
                    y = (by + reach * s * np.sin(curl) + 2) * W
                    d.ellipse([x - r * W, y - r * W, x + r * W, y + r * W], fill=255)
        return im.resize((W, H), Image.LANCZOS)

    def pebble(cx, cy, r, seed):
        a = np.arctan2(Y - cy, X - cx)
        edge = r * (1 + 0.20 * np.sin(2 * a + seed) + 0.10 * np.sin(3 * a + seed * 2.1))
        return Image.fromarray((smooth(PX, -PX, np.hypot(X - cx, Y - cy) - edge) * 255).astype(np.uint8))

    pieces = [
        (pebble(-0.75, -1.72, 0.52, 1.0), "#f7a8c4"),
        (pebble(0.86, -0.92, 0.46, 2.6), "#f7c948"),
        (pebble(-0.92, 0.28, 0.44, 4.2), "#e8442e"),
        (pebble(0.70, 1.30, 0.62, 0.4), "#9ed8c0"),
        (pebble(-0.70, 1.82, 0.42, 3.3), "#f7c948"),
        (frond(0.62, -1.62, 0.95, 2.1, 6, 0.060, 0.7), "#e8442e"),
        (frond(-0.76, -0.75, 0.95, 1.35, 6, 0.058, -0.6), "#9ed8c0"),
        (frond(0.80, 0.18, 1.0, 1.75, 7, 0.056, 0.8), "#fbf4e4"),
        (frond(-0.62, 1.12, 1.0, 1.0, 6, 0.062, -0.7), "#f7a8c4"),
        (frond(0.42, 1.85, 0.9, 2.7, 6, 0.055, 0.5), "#14245f"),
        (frond(-0.66, -1.70, 0.7, 0.9, 5, 0.048, 0.5), "#14245f"),
    ]
    for i, (mask, color) in enumerate(pieces):
        shadow = np.asarray(ImageOps.expand(mask, 40).filter(ImageFilter.GaussianBlur(9)).crop((40, 40, W + 40, H + 40)), float) / 255
        shadow = np.pad(shadow, ((9, 0), (6, 0)), mode="edge")[:H, :W]
        c = c * (1 - 0.35 * shadow)[..., None]
        m = np.asarray(mask, float) / 255
        paint = flat(color) * (1 + 0.07 * fbm(X * 2 + i, Y * 7, octaves=4, seed=20 + i))[..., None]
        c = c + (paint - c) * m[..., None]
    return grain(c, 0.035)


def marbled():
    """Combed bookbinder's marbling, computed backwards from the comb strokes."""
    x, y = X.copy(), Y.copy()

    def comb(pos, other, pitch, amount, sharp, phase=0.0):
        """Displacement of parallel tines `pitch` apart, drawn along `other`."""
        d = abs((pos - phase) / pitch - np.round((pos - phase) / pitch)) * pitch
        return other - amount * sharp / (d + sharp)

    # Last stroke first.
    x = x - 0.05 * np.sin(y * 5.2) - 0.02 * fbm(X * 1.2, Y * 1.2, seed=3)
    y = comb(x, y, 0.16, 0.24, 0.022)
    y = comb(x, y, 0.32, -0.42, 0.05, 0.08)
    x = comb(y, x, 0.42, 0.40, 0.06)
    y = y + 0.08 * fbm(x * 1.6, y * 1.6, octaves=3, seed=5)
    v = y * 5.6
    k = np.floor(v)
    f = v - k
    colors = [rgb(c) for c in ("#123a4d", "#f2e6cf", "#c23b2a", "#e8a33a", "#1f7a78", "#f6cfc0", "#0d2230")]
    idx = k.astype(int) % len(colors)
    c = np.array(colors)[idx]
    nxt = np.array(colors)[(idx + 1) % len(colors)]
    w = np.gradient(v)
    blur = np.clip(np.hypot(*w), 0.004, 0.9)
    c = c + (nxt - c) * smooth(1 - blur, 1.0, f)[..., None] * 0.9
    return grain(c * (0.97 + 0.05 * fbm(X * 3, Y * 3, seed=9))[..., None], 0.03)


def suminagashi():
    """Ink rings floating on water, breathed on once."""
    qx = X + 0.30 * fbm(X * 0.8, Y * 0.8, octaves=3, seed=11) + 0.05 * fbm(X * 3, Y * 3, octaves=2, seed=12)
    qy = Y + 0.34 * fbm(X * 0.8 + 5, Y * 0.8, octaves=3, seed=13) + 0.05 * fbm(X * 3, Y * 3, octaves=2, seed=14)
    d1 = np.hypot(qx + 0.42, qy + 1.05)
    d2 = np.hypot(qx - 0.55, qy - 0.35)
    d3 = np.hypot(qx + 0.65, qy - 1.45)
    k = 0.22
    field = -k * np.log(np.exp(-d1 / k) + np.exp(-d2 / k) + np.exp(-d3 / k))
    v = field * 15
    n = np.floor(v)
    f = v - n
    width = 0.20 + 0.18 * value_noise(n * 1.3 + 0.5, n * 0, seed=15) + 0.20 * fbm(X * 1.5, Y * 1.5, octaves=2, seed=16)
    aa = np.clip(np.hypot(*np.gradient(v)), 0.01, 0.5)
    line = smooth(width + aa, width - aa * 0.2, abs(f - 0.5) * 1.3)
    ink = 0.5 + 0.5 * value_noise(n * 0.9 + 0.5, n * 0 + 3, seed=17)
    c = ramp(0.5 + 0.7 * fbm(X * 0.7, Y * 0.7, octaves=3, seed=18), ["#dfe9e6", "#e9efe9", "#f2f1e8"])
    tone = ramp(ink, ["#182338", "#33527a", "#4e86a0", "#c4543f"])
    tone = np.where((ink > 0.86)[..., None], rgb("#c9472f"), tone)
    c = c + (tone - c) * (line * 0.88)[..., None]
    return grain(c, 0.03)


def evening():
    """A two-screen print of an evening by the sea."""
    c = flat("#ffb3c1")

    def dots(tone, angle, pitch):
        a = np.radians(angle)
        u, v = (X * np.cos(a) + Y * np.sin(a)) * pitch, (-X * np.sin(a) + Y * np.cos(a)) * pitch
        r = np.hypot(u - np.round(u), v - np.round(v))
        return smooth(PX * pitch, -PX * pitch, r - 0.72 * np.sqrt(np.clip(tone, 0, 1)))

    sky = np.clip((-Y + 0.1) / 1.9, 0, 1)
    c = c * mix(np.ones(3), rgb("#ff8a5c"), dots(0.95 - sky, 20, 34))
    sun = smooth(PX, -PX, np.hypot(X - 0.36, Y + 1.12) - 0.60)
    disc = mix(flat("#ffe35c"), rgb("#ff5a4e"), dots(np.clip((Y + 1.55) / 1.1, 0, 1), 45, 34))
    c = c + (disc - c) * sun[..., None]
    for i, (base, color, shade) in enumerate(
        ((-0.62, "#7a4fd0", "#4c2aa0"), (-0.18, "#3c3fb8", "#23237e"), (0.34, "#27a6a4", "#17606f"),
         (0.88, "#1f3f8f", "#141f5c"), (1.42, "#1b1b52", "#0f0f33"))
    ):
        crest = base + 0.12 * np.sin(X * (2.4 + 0.5 * i) + i * 1.9) + 0.05 * np.sin(X * 5.3 + i)
        depth = Y - crest
        layer = mix(flat(color), rgb(shade), dots(np.clip(1.0 - depth / 0.55, 0, 1) * 0.85, 20 + 30 * i, 34))
        c = c + (layer - c) * smooth(-PX, PX, depth)[..., None]
        foam = smooth(0.014, 0.010, abs(depth - 0.0)) * 1.0
        c = mix(c, rgb("#fff1dc"), foam)
    return grain(c, 0.04)


def pebbles():
    """Poured floor: mint cement with big marble chips."""
    c = ramp(0.5 + 0.6 * fbm(X * 4, Y * 4, octaves=5, seed=31), ["#a9d6c6", "#b9e0d1", "#c8e8db"])
    chips = np.array([rgb(k) for k in ("#17453f", "#f4efe2", "#e4694a", "#f0b23c", "#31597d", "#f3b7b4")])
    for scale, seed, gap, keep in ((3.1, 33, 0.16, 0.62), (7.0, 34, 0.17, 0.60), (16.0, 35, 0.2, 0.5)):
        qx = X * scale + 0.10 * value_noise(X * scale * 2.5, Y * scale * 2.5, seed=seed)
        qy = Y * scale + 0.10 * value_noise(X * scale * 2.5 + 9, Y * scale * 2.5, seed=seed)
        f1, f2, ident = voronoi(qx, qy, seed=seed)
        there = (ident * 13 % 1) < keep
        m = smooth(gap, gap + PX * scale * 2, f2 - f1) * there
        color = chips[(ident * 5.999).astype(int)]
        vein = smooth(0.05, 0.0, abs(fbm(X * 6 + ident * 30, Y * 6, octaves=4, seed=seed + 5)))
        color = color * (0.94 + 0.08 * fbm(X * 20, Y * 20, octaves=3, seed=seed + 6) + 0.10 * vein)[..., None]
        c = c + (color - c) * m[..., None]
    return grain(c, 0.02)


def linocut():
    """Carved contour lines; the knife presses harder on one side of every hill."""
    field = fbm(X * 0.85 + 3, Y * 0.85, octaves=3, seed=47) * 1.6 + 0.16 * Y
    v = field * 15
    f = abs(v - np.round(v))
    gx, gy = np.gradient(field, axis=1), np.gradient(field, axis=0)
    slope = np.hypot(gx, gy) + 1e-9
    light = (gx * -0.6 + gy * -0.8) / slope
    aa = np.clip(slope * 15, 0.004, 0.5)
    rough = 0.05 * value_noise(X * 26, Y * 26, seed=43)
    width = 0.17 + 0.15 * light + rough
    cut = smooth(width + aa, width - aa, f)
    c = flat("#0d2b2a") * (1 + 0.12 * fbm(X * 9, Y * 9, octaves=4, seed=44))[..., None]
    tint = ramp((field + 0.9) / 1.8, ["#f28f6b", "#f5cf8e", "#bfe3c0", "#7cc7b8", "#f5cf8e"])
    c = c + (tint - c) * cut[..., None]
    specks = smooth(0.80, 0.90, value_noise(X * 90, Y * 90, seed=45))
    return grain(c + (tint - c) * (specks * 0.35)[..., None], 0.04)


def hippo_river():
    """Paper hippos bathing between water lilies."""
    c = flat("#1f8f8d")
    fibre = 1 + 0.06 * fbm(X * 3, Y * 7, octaves=4, seed=60)
    # Sheets of blue-green paper, torn into waves.
    waves = ["#1a7f86", "#239a94", "#1c878c", "#2ba79b", "#1f9090", "#187a84"]
    for i in range(17):
        line = -1.95 + i * 0.25 + 0.035 * np.sin(X * 7 + i * 2.3) + 0.02 * np.sin(X * 15 + i)
        depth = Y - line
        sheet = rgb(waves[i % len(waves)]) * np.roll(fibre, i * 131, axis=0)[..., None]
        c = c * (1 - 0.22 * smooth(-0.035, 0.0, depth) * (depth < 0))[..., None]
        c = c + (sheet - c) * smooth(-PX, PX, depth)[..., None]
        c = mix(c, rgb("#8fdccb"), smooth(0.007, 0.004, abs(depth - 0.012)) * 0.7)

    def drop(mask, at, strength=0.32, blur=8, dx=5, dy=8):
        """The shadow of a loose piece of paper."""
        image = Image.fromarray((np.clip(mask, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(blur))
        soft = np.pad(np.asarray(image, float) / 255, ((dy, 0), (dx, 0)), mode="edge")[: mask.shape[0], : mask.shape[1]]
        c[at] *= (1 - strength * soft)[..., None]

    def lay(mask, color, at, turn=0):
        paper = rgb(color) * np.roll(fibre, turn * 97, axis=0)[at][..., None]
        c[at] += (paper - c[at]) * mask[..., None]

    def pad(cx, cy, r, turn, color, flower=False):
        """A lily pad: a disc with a notch, veins and perhaps a flower."""
        at = hippo.window(X[0], Y[:, 0], cx, cy, r)
        x, y = X[at] - cx, Y[at] - cy
        d, a = np.hypot(x, y), (np.arctan2(y, x) - turn + np.pi) % (2 * np.pi) - np.pi
        mask = smooth(PX, -PX, d - r) * smooth(-PX, PX, abs(a) * d - 0.24 * d)
        drop(mask, at)
        lay(mask, color, at)
        vein = smooth(2 * PX, 0, abs(np.sin(a * 4.5)) * d / 4.5 - 0.002) * smooth(r * 0.95, r * 0.8, d)
        c[at] = mix(c[at], rgb("#d6efa0"), vein * mask * 0.45)
        if flower:
            for ring, (count, size, shade) in enumerate(((9, 0.62, "#f27fa3"), (8, 0.46, "#f9b3c6"), (6, 0.30, "#fff0ee"))):
                fx, fy = x + 0.1 * r, y + 0.1 * r
                fd, fa = np.hypot(fx, fy), np.arctan2(fy, fx) + ring * 0.4
                petal = size * r * (0.45 + 0.55 * abs(np.cos(fa * count / 2)) ** 0.7)
                m = smooth(PX, -PX, fd - petal)
                drop(m, at, 0.2, 4, 2, 4)
                lay(m, shade, at, 1 + ring)
            lay(smooth(PX, -PX, np.hypot(x + 0.1 * r, y + 0.1 * r) - 0.10 * r), "#f7c948", at)

    def swim(cx, cy, size, turn, skin="#8d7aa0", back="#776489"):
        at = hippo.window(X[0], Y[:, 0], cx, cy, size * 1.35)
        x, y = (X[at] - cx) / size * turn, (cy - Y[at]) / size
        # Rings in the water around it.
        for k in (1.18, 1.42):
            ring = abs(np.hypot((x - 0.18) / 1.12, (y + 0.02) / 0.24) - k) * 0.24
            c[at] = mix(c[at], rgb("#b9ece0"), smooth(0.022, 0.012, ring) * (y < 0.06) * (0.8 if k < 1.3 else 0.45))
        layers = hippo.bather(x, y, PX / size)
        drop(np.maximum(layers["skin"], layers["far"]), at)
        colors = {"far": back, "skin": skin, "ear": "#f2a0ad", "muzzle": "#cda8c0", "eye": "#ffffff", "dark": "#2c1f3a", "glint": "#ffffff"}
        for i, (name, mask) in enumerate(layers.items()):
            lay(mask, colors[name], at, i)

    pad(-0.86, -1.86, 0.24, 0.6, "#5fae57", True)
    pad(0.93, -1.40, 0.22, 2.4, "#7cc063")
    pad(-0.95, -1.12, 0.20, -0.5, "#7cc063")
    pad(0.90, -0.42, 0.25, 2.8, "#5fae57", True)
    pad(-0.90, 0.02, 0.24, 0.3, "#5fae57", True)
    pad(0.95, 0.62, 0.20, 3.4, "#7cc063")
    pad(-0.92, 1.02, 0.19, -0.4, "#7cc063")
    pad(0.86, 1.55, 0.25, 2.5, "#5fae57", True)
    pad(-0.82, 1.90, 0.20, 0.9, "#7cc063")
    swim(0.10, -1.70, 0.30, 1)
    swim(-0.38, -1.22, 0.40, 1, "#8d7aa0")
    swim(0.42, -0.86, 0.34, -1, "#a58aa6", "#8a6f8c")
    swim(-0.42, -0.42, 0.44, 1, "#7f7298", "#695c82")
    swim(0.40, 0.20, 0.46, -1, "#8d7aa0")
    swim(-0.48, 0.66, 0.34, 1, "#a58aa6", "#8a6f8c")
    swim(0.36, 1.08, 0.40, -1, "#7f7298", "#695c82")
    swim(-0.40, 1.52, 0.42, 1)
    swim(0.28, 1.90, 0.32, -1, "#a58aa6", "#8a6f8c")
    return grain(c, 0.035)


TABLES = {f.__name__: f for f in (cutouts, marbled, suminagashi, evening, pebbles, linocut, hippo_river)}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[1:] or TABLES:
        data = (np.clip(TABLES[name](), 0, 1) * 255 + 0.5).astype(np.uint8)
        Image.fromarray(data).save(OUT / f"{name}.jpg", quality=88, subsampling=0)
        print(name)


if __name__ == "__main__":
    main()
