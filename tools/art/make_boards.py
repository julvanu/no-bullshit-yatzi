#!/usr/bin/env python3
"""Paints the wooden boards (top view, seamless across tray and dice rest).

Writes assets/textures/boards/<board>_{albedo,normal}.jpg. The texture covers
11 x 11 world units (see game/stage/tray_mesh.gd).

Usage: tools/art/make_boards.py [board ...]
"""

import sys
from pathlib import Path

import hippo
import numpy as np
from noise import fbm, mix, normal_map, ramp, rgb, smooth, value_noise, voronoi
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "assets/textures/boards"
SIZE = 1280
UNITS = 11.0
AXIS = (np.arange(SIZE) + 0.5) / SIZE * UNITS - UNITS / 2
X, Y = np.meshgrid(AXIS, AXIS)


def wood(x, y, colors, seed=0, ring=3.2, slope=0.12, offset=1.2, fibre=0.10, pores=0.5):
    """A flat-sawn plank with the grain along x: cuts through slightly tilted growth rings,
    which gives the typical cathedral pattern. Returns (colour, height)."""
    wx = x + 0.6 * fbm(x * 0.25, y * 0.5, octaves=3, seed=seed + 1)
    wy = y + 0.22 * fbm(x * 0.22, y * 0.7, octaves=3, seed=seed + 2)
    depth = offset + slope * wx
    radius = np.sqrt((wy * 0.95) ** 2 + depth**2)
    v = radius * ring + 0.12 * fbm(x * 0.6, y * 6, octaves=3, seed=seed + 3)
    f = v - np.floor(v)
    late = smooth(0.15, 0.93, f) * smooth(1.0, 0.95, f)
    ident = value_noise(np.floor(v) * 1.37, np.zeros_like(v) + seed, seed=seed + 4)
    fine = fbm(x * 1.6, y * 34, octaves=3, seed=seed + 5)
    streak = smooth(0.35, 0.75, value_noise(x * 3.2, y * 62, seed=seed + 6))
    cloud = fbm(x * 0.5, y * 0.9, octaves=3, seed=seed + 7)
    tone = 0.52 - 0.34 * late + 0.10 * ident + fibre * fine * 1.6 + 0.16 * cloud
    pore = streak * pores * (0.35 + 0.65 * late)
    color = ramp(tone, colors) * (1 - 0.45 * pore)[..., None]
    return color, 0.010 * (tone - pore * 1.4)


WALNUT = ["#2b160c", "#4a2816", "#6d4025", "#8f5c39", "#ab7850"]
OAK = ["#7a5227", "#a87a42", "#c99b5f", "#ddb87f", "#ecd2a3"]
BIRCH = ["#c39a63", "#dcbb8b", "#ecd5ac", "#f5e5c6", "#faf0db"]
CHERRY = ["#5f2412", "#8c3f20", "#b0603a", "#c98258", "#dca27a"]
MAPLE = ["#c98f4e", "#dfae71", "#edc994", "#f5dcb2", "#faeaca"]
EBONY = ["#0e0b0b", "#1a1514", "#28201d", "#382d28", "#4a3c34"]
PADAUK = ["#5a100b", "#8a1f12", "#b23a1c", "#cc5a30", "#dd7c4e"]


def walnut():
    return wood(X, Y + 0.7, WALNUT, seed=11, ring=2.6, offset=0.9)


def birch():
    """Birch plywood: silky, nearly white, with a chatoyant flame and three dark knots."""
    kx = ky = 0.0
    knots = np.zeros_like(X)
    for cx, cy, r in ((-3.1, -2.0, 0.17), (2.6, 1.2, 0.13), (3.9, -3.3, 0.10)):
        d = np.hypot((X - cx) * 0.55, Y - cy)
        ky = ky + np.sign(Y - cy) * 0.5 * np.exp(-((d / 0.5) ** 2))
        knots = np.maximum(knots, smooth(r, r * 0.4, d))
    color, height = wood(X + kx, Y - ky, BIRCH, seed=23, ring=1.9, offset=1.8, fibre=0.06, pores=0.25)
    flame = value_noise(X * 1.1 + 0.5 * value_noise(X, Y * 0.8, seed=3), Y * 0.35, seed=24)
    color = color * (1 + 0.05 * flame)[..., None]
    return mix(color, rgb("#6b4122"), knots * 0.75), height - 0.02 * knots


def herringbone():
    """Oak parquet laid in a herringbone; every stave is its own cut."""
    a = np.pi / 4
    w, n = 0.86, 5
    u = (X * np.cos(a) + Y * np.sin(a)) / w
    v = (-X * np.sin(a) + Y * np.cos(a)) / w
    iu, iv = np.floor(u), np.floor(v)
    k = np.mod(iu - iv, 2 * n)
    flat = k < n
    # Staves are n cells long: horizontal ones start where k == 0, upright ones where k == n.
    along = np.where(flat, u - iu + k, v - iv + (2 * n - 1 - k))
    across = np.where(flat, v - iv, u - iu)
    start = np.where(flat, iu - k, iu)
    row = np.where(flat, iv, iv - (2 * n - 1 - k))
    ident = value_noise(start * 1.9 + 0.5, row * 2.3 + flat * 40.5, seed=5)
    shift = value_noise(start * 3.1 + 0.5, row * 1.7 + flat * 11.5, seed=6)
    color, height = wood(along * w + shift * 40, (across - 0.5) * w + shift * 9, OAK, seed=31, ring=3.4, offset=1.6, pores=0.9)
    color = color * (0.88 + 0.24 * ident + 0.05 * flat)[..., None]
    gap = np.minimum(np.minimum(across, 1 - across), np.minimum(along, n - along)) * w
    groove = smooth(0.035, 0.008, gap)
    return mix(color, rgb("#2c1a0b"), groove * 0.85), height - 0.05 * groove


def yakisugi():
    """Charred cedar (shou sugi ban): alligator-skin char with a blue sheen, embers of raw wood."""
    q = [X * 1.15 + 0.25 * fbm(X, Y, seed=40), Y * 3.0 + 0.25 * fbm(X * 0.7, Y * 2, seed=41)]
    f1, f2, ident = voronoi(*q, seed=42, jitter=0.95)
    crack = smooth(0.10, 0.0, f2 - f1)
    bulge = smooth(0.0, 0.55, f2 - f1)
    fine = fbm(X * 2, Y * 40, octaves=3, seed=43)
    tone = 0.30 + 0.40 * bulge + 0.18 * ident + 0.22 * fine
    color = ramp(tone, ["#08080a", "#15161a", "#24262d", "#3a3f4b", "#5b6474"])
    raw, _ = wood(X, Y, CHERRY, seed=44)
    worn = smooth(0.30, 0.52, fbm(X * 0.35, Y * 0.9, seed=45) + 0.10 * fine) * bulge
    color = mix(color, np.zeros(3), crack * 0.8)
    color = color + (raw * 0.8 - color) * (worn * 0.75)[..., None]
    return color, 0.10 * bulge + 0.012 * fine


def cubes():
    """Tumbling-block marquetry: three woods, cut into rhombi that read as stacked cubes."""
    s = 0.92
    h = np.sqrt(3) / 2
    # Hexagon centres on a triangular lattice.
    best = np.full(X.shape, 9.0)
    px = py = ci = cj = np.zeros_like(X)
    for oy in (0, 1):
        j = np.round((Y / s / 1.5 - oy) / 2) * 2 + oy
        i = np.round(X / s / (2 * h) - 0.5 * oy)
        dx, dy = X / s - (i + 0.5 * oy) * 2 * h, Y / s - j * 1.5
        d = np.hypot(dx, dy)
        # Exact hexagon distance (pointy top).
        near = d < best
        best = np.where(near, d, best)
        px, py = np.where(near, dx, px), np.where(near, dy, py)
        ci, cj = np.where(near, i, ci), np.where(near, j, cj)
    ang = np.degrees(np.arctan2(py, px)) % 360
    side = np.where((ang >= 210) & (ang < 330), 0, np.where((ang >= 90) & (ang < 210), 1, 2))
    shift = value_noise(ci * 1.7 + 0.5, cj * 2.9 + side * 7.5, seed=7)
    out = np.zeros(X.shape + (3,))
    height = np.zeros_like(X)
    for k, (colors, turn) in enumerate(((MAPLE, 0.0), (WALNUT, 30.0), (CHERRY, -30.0))):
        t = np.radians(turn)
        gx, gy = X * np.cos(t) + Y * np.sin(t), -X * np.sin(t) + Y * np.cos(t)
        c, hh = wood(gx + shift * 30, gy * 1.0 + shift * 8, colors, seed=50 + k, ring=3.0, offset=1.9, pores=0.4)
        m = side == k
        out[m] = (c * (0.94 + 0.10 * shift)[..., None])[m]
        height[m] = hh[m]
    # Glue lines: between the rhombi and around the hexagons.
    hexed = np.maximum(abs(px), abs(px) * 0.5 + abs(py) * h)
    line = h - hexed
    for a in (90, 210, 330):
        t = np.radians(a)
        along, off = px * np.cos(t) + py * np.sin(t), abs(-px * np.sin(t) + py * np.cos(t))
        line = np.where(along > 0, np.minimum(line, off), line)
    glue = smooth(0.018, 0.004, line)
    return mix(out, rgb("#1c0f08"), glue * 0.7), height - 0.015 * glue


def sunburst():
    """Veneer rays in five woods around an inlaid ebony half sun."""
    cx, cy = 0.0, 2.9
    dx, dy = X - cx, Y - cy
    r, a = np.hypot(dx, dy), np.arctan2(dy, dx)
    rays = 26
    t = a / (2 * np.pi) * rays
    k = np.floor(t)
    order = np.array([0, 1, 2, 0, 3, 1, 0, 2, 4, 1, 0, 3, 2])[(k.astype(int) % 13)]
    ca = (k + 0.5) / rays * 2 * np.pi
    along, across = dx * np.cos(ca) + dy * np.sin(ca), -dx * np.sin(ca) + dy * np.cos(ca)
    out = np.zeros(X.shape + (3,))
    height = np.zeros_like(X)
    for i, colors in enumerate((MAPLE, CHERRY, WALNUT, PADAUK, EBONY)):
        m = order == i
        c, h = wood(along + k * 13.7, across + 0.3 * value_noise(k + 0.5, k * 0, seed=2), colors, seed=60 + i, ring=3.2, offset=1.5, pores=0.5)
        out[m], height[m] = c[m], h[m]
    line = np.minimum(t - k, 1 - t + k) * 2 * np.pi / rays * r
    glue = smooth(0.03, 0.01, line)
    out = mix(out, rgb("#1a0d06"), glue * 0.6)
    sun, hs = wood(X, Y, EBONY, seed=70)
    disc = smooth(1.52, 1.49, r)
    out = out + (sun - out) * disc[..., None]
    glue = glue * (1 - disc)
    for ring_r in (1.52, 1.80):
        brass = smooth(0.045, 0.028, abs(r - ring_r))
        out = mix(out, rgb("#e2b24f"), brass)
        glue = np.maximum(glue, brass)
    return out, height * (1 - disc) + hs * disc - 0.015 * glue


KOTO_MAUVE = ["#5d5068", "#7a6b86", "#9485a0", "#ab9db5", "#c0b4c8"]
KOTO_PALE = ["#8f8199", "#a89bb0", "#bcb0c3", "#cdc3d3", "#dcd5e0"]
KOTO_PLUM = ["#372b42", "#4a3b58", "#5c4b6b", "#6d5b7c", "#7f6c8d"]
KOTO_ROSE = ["#a5707c", "#bd8790", "#d09ea4", "#ddb2b5", "#e8c5c6"]
KOTO_TEAL = ["#123f42", "#1d5a5b", "#2b7472", "#3f8d88", "#58a39c"]


def hippo_inlay():
    """A hippo and its calf at the river, inlaid in dyed veneers; five more look out of the dice
    rest, one for each die."""
    color, height = wood(X, Y + 0.7, WALNUT, seed=11, ring=2.6, offset=0.9)
    aa = 0.016
    veneers = {
        name: wood(X * np.cos(t) + Y * np.sin(t), Y * np.cos(t) - X * np.sin(t) + 0.4 * i, colors, seed=80 + i, ring=2.4, offset=1.7, pores=0.3)
        for i, (name, colors, t) in enumerate((
            ("skin", KOTO_MAUVE, 0.10), ("far", KOTO_PLUM, -0.2), ("shade", KOTO_PLUM, 0.3), ("belly", KOTO_PALE, 0.25),
            ("muzzle", KOTO_ROSE, 0.4), ("ear", KOTO_ROSE, 1.0), ("tooth", BIRCH, 0.0), ("eye", BIRCH, 0.5),
            ("glint", BIRCH, 0.0), ("dark", EBONY, 0.0), ("sun", MAPLE, 0.6), ("water", KOTO_TEAL, 0.05), ("foam", BIRCH, 0.0),
        ))
    }

    def lay(name, mask, at=np.s_[:, :]):
        """Lets a piece of veneer into the board, with a thin dark glue line around it."""
        c, h = veneers[name]
        color[at] += (c[at] - color[at]) * mask[..., None]
        glue = np.clip(4 * mask * (1 - mask), 0, 1)
        color[at] = mix(color[at], rgb("#1c0f08"), glue * 0.55)
        height[at] += (h[at] - height[at]) * mask - 0.010 * glue

    lay("sun", smooth(aa, -aa, np.hypot(X - 2.75, Y + 3.35) - 0.62))
    for i in range(3):
        bank = Y - (-0.16 + 0.52 * i) - 0.13 * abs(np.sin(X * 1.9 + i * 1.1)) ** 0.8
        lay("foam", smooth(aa, -aa, abs(bank + 0.03) - 0.035))
        lay("water", smooth(aa, -aa, abs(bank - 0.17) - 0.165))
    animals = [(hippo.side, -0.75, -1.80, 2.45), (hippo.side, 2.75, -0.92, 1.05)]
    animals += [(hippo.face, (i - 2) * 1.78, 3.90, 0.62) for i in range(5)]
    for draw, cx, cy, size in animals:
        at = hippo.window(AXIS, AXIS, cx, cy, size)
        for name, mask in draw((X[at] - cx) / size, (cy - Y[at]) / size, aa / size).items():
            if name != "blush":
                lay(name, mask, at)
    return color, height


BOARDS = {f.__name__: f for f in (walnut, birch, herringbone, yakisugi, cubes, sunburst, hippo_inlay)}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[1:] or BOARDS:
        color, height = BOARDS[name]()
        for kind, data in (("albedo", color), ("normal", normal_map(height, SIZE / UNITS))):
            image = Image.fromarray((np.clip(data, 0, 1) * 255 + 0.5).astype(np.uint8))
            image.save(OUT / f"{name}_{kind}.jpg", quality=90, subsampling=0)
        print(name)


if __name__ == "__main__":
    main()
