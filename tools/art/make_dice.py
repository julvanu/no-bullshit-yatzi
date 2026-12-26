#!/usr/bin/env python3
"""Paints the dice skins: one 3x2 face atlas per skin (faces 1 2 3 / 4 5 6).

Writes assets/textures/dice/<skin>_{albedo,normal,orm}.png and, where a skin glows,
<skin>_emission.png. Patterns are evaluated in 3D on the cube's surface, so they run
around the rounded edges without a seam. The face axes match game/stage/die_mesh.gd.

Usage: tools/art/make_dice.py [skin ...]
"""

import sys
from pathlib import Path

import hippo
import numpy as np
from noise import fbm, mix, normal_map, ramp, rgb, smooth, value_noise, voronoi
from PIL import Image

OUT = Path(__file__).resolve().parents[2] / "assets/textures/dice"
CELL = 384
# value: (normal, right, up)
FACES = {
    1: ((0, 1, 0), (1, 0, 0), (0, 0, -1)),
    2: ((1, 0, 0), (0, 0, -1), (0, 1, 0)),
    3: ((0, 0, 1), (1, 0, 0), (0, 1, 0)),
    4: ((0, 0, -1), (-1, 0, 0), (0, 1, 0)),
    5: ((-1, 0, 0), (0, 0, 1), (0, 1, 0)),
    6: ((0, -1, 0), (1, 0, 0), (0, 0, 1)),
}
O = 0.5
PIPS = {
    1: [(0, 0)],
    2: [(-O, O), (O, -O)],
    3: [(-O, O), (0, 0), (O, -O)],
    4: [(-O, O), (O, O), (-O, -O), (O, -O)],
    5: [(-O, O), (O, O), (0, 0), (-O, -O), (O, -O)],
    6: [(-O, O), (-O, 0), (-O, -O), (O, O), (O, 0), (O, -O)],
}
AXIS = (np.arange(CELL) + 0.5) / CELL * 2 - 1
U, V = np.meshgrid(AXIS, -AXIS)
AA = 2.0 / CELL * 1.5


def solid(color):
    return np.broadcast_to(rgb(color), (CELL, CELL, 3)).copy()


def inside(sdf):
    return smooth(AA, -AA, sdf)


def pip_field(n, radius):
    """Distance to the edge of the nearest pip (negative inside), and its local coordinates."""
    best, bu, bv = np.full((CELL, CELL), 9.0), U, V
    for x, y in PIPS[n]:
        d = np.hypot(U - x, V - y)
        near = d < best
        best, bu, bv = np.where(near, d, best), np.where(near, U - x, bu), np.where(near, V - y, bv)
    return best - radius, bu, bv


def dimple(sdf, radius, depth=0.5):
    """Height of drilled, slightly bevelled pips."""
    t = np.clip(-sdf / radius, 0, 1)
    return -depth * np.sqrt(np.clip(1 - (1 - t) ** 2, 0, 1)) * radius


class Face:
    def __init__(self, albedo, height=None, rough=0.3, metal=0.0, glow=None):
        self.albedo = albedo
        self.height = np.zeros((CELL, CELL)) if height is None else height
        self.rough = np.broadcast_to(rough, (CELL, CELL))
        self.metal = np.broadcast_to(metal, (CELL, CELL))
        self.glow = glow


def porcelain(n, p):
    r = 0.33 if n == 1 else 0.19
    d, _, _ = pip_field(n, r)
    base = mix(rgb("#fdfcf8"), rgb("#dfe8f0"), smooth(0.0, 0.8, fbm(*[a * 1.6 for a in p], seed=3)))
    ink = solid("#d8232a" if n == 1 else "#1d2f8f")
    ink = ink * (0.85 + 0.25 * smooth(0, r, -d))[..., None]
    return Face(mix(base, ink, inside(d)), dimple(d, r), 0.12)


def terrazzo(n, p):
    d, _, _ = pip_field(n, 0.19)
    base = mix(rgb("#f1d9d2"), rgb("#ecccc6"), fbm(*[a * 9 for a in p], seed=8) * 0.5 + 0.5)
    chips = [rgb(c) for c in ("#c8442f", "#2d6a63", "#f3ead8", "#e2a03b", "#47506e", "#8c3b4a")]
    for scale, seed, size in ((2.7, 21, 0.36), (5.2, 22, 0.30)):
        q = [a * scale + 0.12 * value_noise(*[b * 7 for b in p], seed=seed) for a in p]
        f1, f2, ident = voronoi(*q, seed=seed)
        mask = smooth(0.0, 0.05, f2 - f1 - (0.12 + 0.35 * (ident * 7 % 1))) * (f1 < size * 2)
        color = np.array(chips)[(ident * 5.999).astype(int)]
        base = base + (color * (0.94 + 0.12 * ident[..., None]) - base) * mask[..., None]
    return Face(mix(base, solid("#17302f"), inside(d)), dimple(d, 0.19), 0.28)


def kintsugi(n, p):
    d, _, _ = pip_field(n, 0.18)
    tone = fbm(*[a * 2.2 for a in p], seed=31) * 0.5 + 0.5
    base = ramp(tone, ["#0c0f16", "#171c2a", "#26304a", "#121520"])
    speck = smooth(0.72, 0.85, value_noise(*[a * 26 for a in p], seed=33))
    base = mix(base, rgb("#6d7fa8"), speck * 0.5)
    q = [a * 0.72 + 0.10 * fbm(*[b * 2.5 for b in p], octaves=3, seed=35 + i) + 0.31 for i, a in enumerate(p)]
    f1, f2, _ = voronoi(*q, seed=43)
    width = 0.020 + 0.012 * value_noise(*[a * 3 for a in p], seed=39)
    # The cracks stop short of the pips, so that the value stays easy to read.
    crack = smooth(width * 0.7 + 0.012, width * 0.7, f2 - f1) * smooth(0.05, 0.08, d)
    gold = np.maximum(crack, inside(d))
    leaf = mix(rgb("#ffd272"), rgb("#d99a2b"), fbm(*[a * 8 for a in p], seed=40) * 0.5 + 0.5)
    height = dimple(d, 0.18, 0.35) + crack * 0.012
    return Face(base * (1 - gold[..., None]) + leaf * gold[..., None], height, 0.22 + 0.1 * gold, gold)


def delft(n, p):
    wash = 0.55 + 0.45 * smooth(-0.5, 0.5, fbm(*[a * 3.5 for a in p], seed=51))
    ink = np.zeros((CELL, CELL))
    edge = 1 - np.maximum(abs(U), abs(V))
    for at, w in ((0.13, 0.014), (0.18, 0.006)):
        ink = np.maximum(ink, smooth(w + AA, w, abs(edge - at)))
    # Corner scrolls: quarter fans of petals.
    cu, cv = 0.80 - abs(U), 0.80 - abs(V)
    rr, th = np.hypot(cu, cv), np.arctan2(cv, cu)
    fan = 0.15 + 0.05 * abs(np.cos(th * 3))
    if n == 1:
        scroll = np.maximum(inside(abs(rr - fan * 1.5) - 0.012), inside(rr - 0.09))
        ink = np.maximum(ink, scroll * (np.minimum(cu, cv) > 0.03))
    big = 0.42 if n == 1 else 0.235
    d, bu, bv = pip_field(n, 0.0)
    ang = np.arctan2(bv, bu)
    petals = big * (0.80 + 0.20 * np.cos(ang * 8))
    flower = inside(d - petals)
    veins = smooth(0.02, 0.0, abs(d - petals * 0.62)) * (d > big * 0.3)
    core = inside(d - big * 0.24)
    paint = np.maximum(ink, flower * (1 - 0.75 * veins) * (1 - core) + 0.0)
    base = mix(rgb("#fbfaf4"), rgb("#e9eff2"), fbm(*[a * 2 for a in p], seed=52) * 0.5 + 0.5)
    blue = mix(rgb("#3f6fc4"), rgb("#12307f"), wash)
    return Face(mix(base, blue, paint), -0.01 * paint, 0.13)


def memphis(n, p):
    ground, main, extra, extra2 = {
        1: ("#ff5d8f", "#ffe14d", "#1c1c3a", "#7be0d6"),
        2: ("#7be0d6", "#1c1c3a", "#ff5d8f", "#ffffff"),
        3: ("#ffd23f", "#e8354a", "#2b50d8", "#1c1c3a"),
        4: ("#2b50d8", "#ffffff", "#ffd23f", "#ff8fb3"),
        5: ("#ff7a3d", "#1c1c3a", "#fff1c9", "#7be0d6"),
        6: ("#c7b3ff", "#1c1c3a", "#ff5d8f", "#ffd23f"),
    }[n]
    c = solid(ground)
    # Small confetti between the pips.
    gu, gv = U * 4.5, V * 4.5
    iu, iv = np.floor(gu), np.floor(gv)
    turn = value_noise(iu * 3.7, iv * 5.1, seed=n) * 6.28
    fu, fv = gu - iu - 0.5, gv - iv - 0.5
    ru, rv = fu * np.cos(turn) - fv * np.sin(turn), fu * np.sin(turn) + fv * np.cos(turn)
    dash = inside((np.hypot(np.maximum(abs(ru) - 0.2, 0), rv + 0.08 * np.sin(ru * 16)) - 0.055) * 0.22)
    pick = (iu + iv) % 2
    free, _, _ = pip_field(n, 0.33 if n > 1 else 0.5)
    dash = dash * (free > 0)
    c = mix(c, rgb(extra), dash * (pick == 0))
    c = mix(c, rgb(extra2), dash * (pick == 1))
    r = 0.40 if n == 1 else 0.2
    d, bu, bv = pip_field(n, 0.0)
    shape = {
        1: np.minimum(abs(d - r * 0.82) - r * 0.18, d - r * 0.34),
        2: np.maximum(abs(bu) * 0.87 + bv * 0.5, -bv) - r * 0.62,
        3: d - r,
        4: np.minimum(np.maximum(abs(bu) - r, abs(bv) - r * 0.36), np.maximum(abs(bv) - r, abs(bu) - r * 0.36)),
        5: np.maximum(abs(bu), abs(bv)) - r * 0.85,
        6: np.maximum(d - r * 1.12, -bv - r * 0.35),
    }[n]
    m = inside(shape)
    return Face(mix(c, rgb(main), m), m * 0.03, 0.38)


def amber(n, p):
    d, _, _ = pip_field(n, 0.18)
    q = [a + 0.35 * fbm(*[b * 1.4 for b in p], octaves=3, seed=61 + i) for i, a in enumerate(p)]
    flow = fbm(*[a * 1.5 for a in q], seed=64) * 0.9 + 0.5
    base = ramp(flow, ["#7a2503", "#c9560a", "#f39a1c", "#ffd05a", "#f08a12"])
    f1, _, ident = voronoi(*[a * 5 for a in p], seed=66)
    bubble = smooth(0.13, 0.10, f1) * (ident > 0.72)
    ring = bubble * smooth(0.05, 0.11, f1)
    base = mix(base, rgb("#fff0b8"), bubble * 0.35 + ring * 0.4)
    fleck = smooth(0.35, 0.6, fbm(*[a * 6 for a in q], octaves=3, seed=68))
    base = mix(base, rgb("#4a1402"), fleck * 0.55)
    m = inside(d)
    c = mix(base, rgb("#fff8e6"), m)
    return Face(c, dimple(d, 0.18), 0.08, 0.0, base * 0.42 * (1 - m[..., None]))


def halftone(n, p):
    c = mix(rgb("#fff3ec"), rgb("#ffe3dc"), value_noise(U * 60, V * 60, seed=4) * 0.5 + 0.5)

    def dots(angle, pitch, tone):
        a = np.radians(angle)
        x, y = (U * np.cos(a) + V * np.sin(a)) * pitch, (-U * np.sin(a) + V * np.cos(a)) * pitch
        r = np.hypot(x - np.round(x), y - np.round(y))
        return inside((r - 0.72 * np.sqrt(np.clip(tone, 0, 1))) / pitch)

    grad = np.clip(0.5 - 0.5 * V, 0, 1)
    c = c * mix(np.ones(3), rgb("#ff5c8a"), dots(15, 10, 0.12 + 0.62 * grad))
    c = c * mix(np.ones(3), rgb("#ffd94a"), dots(75, 10, 0.75 - 0.7 * grad))
    r = 0.36 if n == 1 else 0.21
    halo, _, _ = pip_field(n, r + 0.045)
    c = mix(c, rgb("#fff3ec"), inside(halo))
    ghost = np.full((CELL, CELL), 9.0)
    for x, y in PIPS[n]:
        ghost = np.minimum(ghost, np.hypot(U - x - 0.045, V - y + 0.04) - r)
    c = c * mix(np.ones(3), rgb("#25c5c0"), inside(ghost))
    d, _, _ = pip_field(n, r)
    c = mix(c, rgb("#2a2566"), inside(d) * 0.96)
    return Face(c, None, 0.6)


def meteorite(n, p):
    q = [a + 0.02 * fbm(*[b * 4 for b in p], seed=71) for a in p]
    c = np.full((CELL, CELL), 0.40)
    height = np.zeros((CELL, CELL))
    normals = [(1, 1, 1), (1, -1, 1), (1, 1, -1), (-1, 1, 1)]
    for i, (a, b, e) in enumerate(normals):
        s = (q[0] * a + q[1] * b + q[2] * e) / 1.732
        k = np.floor(s * 7.5)
        width = value_noise(k * 1.7 + 0.5, k * 0 + i * 9.1, seed=73 + i)
        along = value_noise(*[x * 1.7 for x in p], seed=80 + i)
        f = abs(s * 7.5 - k - 0.5)
        band = smooth(0.44, 0.38, f) * smooth(0.0, 0.12, width * 0.6 + along)
        c = np.where(band > 0.5, 0.50 + 0.30 * value_noise(k * 3.1, k * 0 + i, seed=90) , c)
        line = band * smooth(0.30, 0.38, f)
        c = c - 0.14 * line
        height = height + 0.010 * band
    c = np.clip(c + 0.05 * value_noise(*[a * 40 for a in p], seed=95), 0.1, 1)
    steel = ramp(c, ["#23262e", "#5d6470", "#a7adb8", "#eceff2"])
    r = 0.30 if n == 1 else 0.18
    d, _, _ = pip_field(n, r)
    m = inside(d)
    lava = ramp(smooth(-r, 0.0, d) * 0.8 + 0.25 * fbm(*[a * 7 for a in p], seed=97), ["#fff0a0", "#ffb02e", "#ff5a14", "#8f1a06"])
    rim = inside(d - 0.035)
    alb = mix(mix(steel, rgb("#14100f"), rim), lava, m)
    return Face(alb, height + dimple(d, r), 0.30 + 0.2 * (1 - c), 0.85 * (1 - rim), lava * m[..., None])


def hippo_herd(n, p):
    """Every pip is a hippo; the one shows its whole face."""
    base = mix(rgb("#eef8ee"), rgb("#cfeee4"), fbm(*[a * 1.5 for a in p], seed=101) * 0.5 + 0.5)
    ripple = abs(np.sin(9 * p[1] + 1.2 * np.sin(3 * p[0]) + 1.2 * np.sin(3 * p[2] + 1)))
    size = 0.66 if n == 1 else 0.245
    d, bu, bv = pip_field(n, size * 1.12)
    base = mix(base, rgb("#a5ddd2"), smooth(0.12, 0.04, ripple) * smooth(0.0, 0.12, d))
    skin = "#8d7aa0" if n == 1 else "#4a3766"
    colors = {
        "skin": rgb(skin), "ear": rgb("#f0a3ae"), "muzzle": rgb("#cfa9c0" if n == 1 else "#e59fb4"),
        "blush": rgb("#f08fa0"), "tooth": rgb("#fffaf0"), "eye": rgb("#ffffff"), "glint": rgb("#ffffff"),
        "dark": rgb("#2c1f3a" if n == 1 else "#2a1c3c"),
    }
    layers = hippo.face(bu / size, bv / size + 0.04, AA / size, simple=n > 1)
    if n > 1:
        # Light eyes on the dark heads.
        eyes = layers["dark"] * (bv > 0.05 * size)
        layers["dark"], layers["eye"] = layers["dark"] - eyes, eyes
    height = 0.030 * layers["skin"] + 0.018 * layers["muzzle"]
    return Face(hippo.paint(base, layers, colors), height, 0.16)


SKINS = {f.__name__: f for f in (porcelain, terrazzo, kintsugi, delft, memphis, amber, halftone, meteorite, hippo_herd)}


def save(name, faces, pick):
    rows = [np.concatenate([pick(faces[n]) for n in row], 1) for row in ((1, 2, 3), (4, 5, 6))]
    data = (np.clip(np.concatenate(rows, 0), 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(data).save(OUT / f"{name}.png", optimize=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for skin in sys.argv[1:] or SKINS:
        faces = {}
        for n, (normal, right, up) in FACES.items():
            p = [normal[i] + right[i] * U + up[i] * V for i in range(3)]
            faces[n] = SKINS[skin](n, p)
        save(f"{skin}_albedo", faces, lambda f: f.albedo)
        save(f"{skin}_normal", faces, lambda f: normal_map(f.height, CELL / 2))
        save(f"{skin}_orm", faces, lambda f: np.stack([np.ones((CELL, CELL)), f.rough, f.metal], -1))
        if faces[1].glow is not None:
            save(f"{skin}_emission", faces, lambda f: f.glow)
        print(skin)


if __name__ == "__main__":
    main()
