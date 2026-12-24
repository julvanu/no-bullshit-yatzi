"""Vectorised value/gradient noise helpers shared by the texture generators."""

import numpy as np


def _hash(*cells, seed=0):
    h = np.full(cells[0].shape, (seed * 374761393 + 668265263) & 0xFFFFFFFF, np.uint32)
    for i, cell in enumerate(cells):
        h ^= cell.astype(np.int64).astype(np.uint32) * np.uint32((0x9E3779B1 + 0x7F4A7C15 * i) & 0xFFFFFFFF)
        h = (h ^ (h >> np.uint32(15))) * np.uint32(0x85EBCA6B)
        h = (h ^ (h >> np.uint32(13))) * np.uint32(0xC2B2AE35)
    return (h ^ (h >> np.uint32(16))).astype(np.float64) / 0xFFFFFFFF


def value_noise(*p, seed=0):
    """Smooth noise in [-1, 1] for 2 or 3 coordinate arrays."""
    cells = [np.floor(a) for a in p]
    f = [a - c for a, c in zip(p, cells)]
    f = [t * t * t * (t * (t * 6 - 15) + 10) for t in f]
    total = 0.0
    for corner in range(2 ** len(p)):
        weight = 1.0
        at = []
        for i, (c, t) in enumerate(zip(cells, f)):
            bit = corner >> i & 1
            weight = weight * (t if bit else 1 - t)
            at.append(c + bit)
        total = total + weight * _hash(*at, seed=seed)
    return total * 2 - 1


def fbm(*p, octaves=4, seed=0):
    total, amp, norm = 0.0, 1.0, 0.0
    for o in range(octaves):
        total = total + amp * value_noise(*[a * 2**o + 17.3 * o for a in p], seed=seed + o)
        norm += amp
        amp *= 0.5
    return total / norm


def voronoi(*p, seed=0, jitter=1.0):
    """Returns (distance to nearest, distance to 2nd nearest, random id in 0..1)."""
    cells = [np.floor(a) for a in p]
    first = np.full(p[0].shape, 1e9)
    second = first.copy()
    ident = np.zeros(p[0].shape)
    for k in range(3 ** len(p)):
        at, kk = [], k
        for c in cells:
            at.append(c + kk % 3 - 1)
            kk //= 3
        d = 0.0
        for i, (a, c) in enumerate(zip(p, at)):
            d = d + (c + 0.5 + jitter * (_hash(*at, seed=seed + 7 * i + 1) - 0.5) - a) ** 2
        d = np.sqrt(d)
        nearer = d < first
        second = np.where(nearer, first, np.minimum(second, d))
        ident = np.where(nearer, _hash(*at, seed=seed + 99), ident)
        first = np.where(nearer, d, first)
    return first, second, ident


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def rgb(code):
    code = code.lstrip("#")
    return np.array([int(code[i : i + 2], 16) / 255 for i in (0, 2, 4)])


def mix(a, b, t):
    return a + (b - a) * np.asarray(t)[..., None]


def ramp(t, colors):
    """Colour gradient through evenly spaced hex codes."""
    stops = np.array([rgb(c) for c in colors])
    x = np.clip(t, 0, 1) * (len(colors) - 1)
    i = np.minimum(x.astype(int), len(colors) - 2)
    return stops[i] + (stops[i + 1] - stops[i]) * (x - i)[..., None]


def normal_map(height, strength):
    """OpenGL normal map (green up) from a height field, y growing downwards."""
    dy, dx = np.gradient(height)
    n = np.stack([-dx * strength, dy * strength, np.ones_like(height)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5
