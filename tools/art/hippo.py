"""Hippos for the texture generators, drawn as distance fields: a face from the front, a whole
animal from the side, and the part of one that looks out of the water.

Every function takes local coordinates (x right, y up, the hippo about 2 units wide) and `aa`, the
width of a soft edge in the same units. It returns layers: name -> mask in 0..1, to be painted in
this order with the colours of the material (see `paint`)."""

import numpy as np
from noise import smooth


def ellipse(x, y, cx, cy, rx, ry, turn=0.0):
    c, s = np.cos(turn), np.sin(turn)
    u, v = (x - cx) * c + (y - cy) * s, -(x - cx) * s + (y - cy) * c
    k = np.hypot(u / rx, v / ry)
    # Close to the real distance near the edge.
    return k * (k - 1) / np.maximum(np.hypot(u / rx**2, v / ry**2), 1e-6)


def box(x, y, cx, cy, w, h, r):
    dx, dy = abs(x - cx) - w + r, abs(y - cy) - h + r
    return np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0) - r


def blend(a, b, k):
    """Union with a soft transition."""
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def both(shape, x, *args):
    """The shape on the left and on the right side."""
    return shape(abs(x), *args)


def window(xs, ys, cx, cy, size):
    """The part of an image (its column and row coordinates) that a hippo of `size` can touch."""
    columns = np.flatnonzero(abs(xs - cx) < size * 1.45)
    rows = np.flatnonzero(abs(ys - cy) < size * 1.2)
    return np.s_[rows[0] : rows[-1] + 1, columns[0] : columns[-1] + 1]


def paint(color, layers, colors):
    for name, mask in layers.items():
        if name in colors:
            color = color + (np.asarray(colors[name]) - color) * mask[..., None]
    return color


def face(x, y, aa, simple=False):
    """From the front. `simple`: only what can be seen at the size of a pip."""

    def m(d):
        return smooth(aa, -aa, d)

    ears = both(ellipse, x, y, 0.56, 0.74, 0.20, 0.22, -0.5)
    skull = ellipse(x, y, 0, 0.30, 0.60, 0.56)
    muzzle = ellipse(x, y, 0, -0.38, 0.86, 0.52)
    brows = both(ellipse, x, y, 0.32, 0.66, 0.20, 0.20)
    head = blend(blend(skull, muzzle, 0.22), brows, 0.08)
    layers = {"skin": m(np.minimum(head, ears))}
    inside = m(head)
    if simple:
        layers["muzzle"] = m(ellipse(x, y, 0, -0.38, 0.74, 0.40)) * inside
        layers["dark"] = np.maximum(
            m(both(ellipse, x, y, 0.32, -0.28, 0.12, 0.15, -0.3)), m(both(ellipse, x, y, 0.31, 0.50, 0.11, 0.13))
        )
        return layers
    layers["ear"] = m(both(ellipse, x, y, 0.57, 0.75, 0.11, 0.13, -0.5)) * (1 - inside)
    layers["muzzle"] = m(ellipse(x, y, 0, -0.38, 0.80, 0.46))
    layers["blush"] = smooth(0.17, 0.02, np.hypot(abs(x) - 0.58, y + 0.42)) * 0.8
    # Two big teeth at the corners of a smile.
    layers["tooth"] = m(both(box, x, y, 0.27, -0.70, 0.075, 0.085, 0.04))
    smile = abs(np.hypot(x, y - 0.42) - 1.05) - 0.026
    grin = m(np.maximum(smile, np.maximum(abs(x) - 0.52, y + 0.2)))
    nostrils = m(both(ellipse, x, y, 0.30, -0.24, 0.085, 0.125, -0.35))
    layers["eye"] = m(both(ellipse, x, y, 0.31, 0.60, 0.135, 0.145))
    pupil = m(both(ellipse, x, y, 0.295, 0.585, 0.085, 0.100))
    layers["dark"] = np.maximum(np.maximum(grin, nostrils), pupil)
    layers["glint"] = m(both(ellipse, x, y, 0.265, 0.63, 0.032, 0.032))
    return layers


def side(x, y, aa):
    """A whole hippo that walks to the left."""

    def m(d):
        return smooth(aa, -aa, d)

    body = ellipse(x, y, 0.26, 0.04, 0.68, 0.40)
    rump = ellipse(x, y, 0.62, 0.02, 0.33, 0.35)
    neck = ellipse(x, y, -0.32, 0.12, 0.34, 0.33)
    skull = ellipse(x, y, -0.60, 0.18, 0.26, 0.23)
    snout = ellipse(x, y, -0.88, -0.03, 0.23, 0.20, 0.25)
    head = blend(skull, snout, 0.16)
    legs = np.minimum.reduce([box(x, y, cx, -0.40, 0.115, 0.24, 0.07) for cx in (-0.12, 0.70)])
    far_legs = np.minimum.reduce([box(x, y, cx, -0.37, 0.105, 0.24, 0.07) for cx in (0.13, 0.46)])
    trunk = blend(blend(body, rump, 0.1), neck, 0.12)
    whole = blend(blend(trunk, head, 0.08), legs, 0.09)
    ear = ellipse(x, y, -0.47, 0.42, 0.075, 0.105, -0.35)
    far_ear = ellipse(x, y, -0.62, 0.41, 0.06, 0.09, 0.2)
    tail = ellipse(x, y, 0.97, 0.10, 0.035, 0.13, 0.35)
    layers = {"far": m(np.minimum.reduce([far_legs, far_ear, tail])), "skin": m(np.minimum(whole, ear))}
    inside = m(whole)
    layers["belly"] = m(ellipse(x, y, 0.24, -0.34, 0.50, 0.17)) * inside * 0.7
    layers["muzzle"] = m(ellipse(x, y, -0.92, -0.06, 0.21, 0.165, 0.25)) * inside
    layers["ear"] = m(ellipse(x, y, -0.475, 0.42, 0.038, 0.062, -0.35))
    toes = [ellipse(x, y, cx + d, -0.615, 0.030, 0.036) for cx in (-0.12, 0.70) for d in (-0.075, 0.0, 0.075)]
    layers["tooth"] = np.maximum(m(np.minimum.reduce(toes)) * inside, m(box(x, y, -0.86, -0.195, 0.032, 0.045, 0.02)))
    grin = np.maximum(abs(np.hypot(x + 0.80, y - 0.16) - 0.325) - 0.012, np.maximum(x + 0.60, y + 0.02))
    fold = np.maximum(abs(np.hypot(x + 0.66, y - 0.14) - 0.37) - 0.010, np.maximum(-x - 0.40, abs(y - 0.06) - 0.2))
    layers["shade"] = m(fold) * 0.6
    layers["dark"] = np.maximum.reduce([m(grin), m(ellipse(x, y, -1.0, 0.08, 0.030, 0.042, 0.4)), m(ellipse(x, y, -0.66, 0.26, 0.042, 0.050))])
    layers["glint"] = m(ellipse(x, y, -0.673, 0.275, 0.015, 0.015))
    return layers


def bather(x, y, aa):
    """Only eyes, ears, nostrils and a round back look out of the water, whose line is y = 0."""

    def m(d):
        return smooth(aa, -aa, d)

    above = m(-y - 0.03 * np.sin(x * 9))
    ears = np.minimum(ellipse(x, y, -0.55, 0.50, 0.095, 0.12, 0.35), ellipse(x, y, 0.10, 0.50, 0.095, 0.12, -0.35))
    skull = ellipse(x, y, -0.22, 0.10, 0.40, 0.34)
    brows = np.minimum(ellipse(x, y, -0.42, 0.36, 0.125, 0.125), ellipse(x, y, -0.02, 0.36, 0.125, 0.125))
    muzzle = ellipse(x, y, -0.22, -0.08, 0.54, 0.26)
    head = blend(blend(skull, muzzle, 0.14), brows, 0.06)
    back = ellipse(x, y, 0.72, -0.16, 0.52, 0.40)
    layers = {"far": m(back) * above, "skin": m(np.minimum(head, ears)) * above}
    layers["ear"] = m(np.minimum(ellipse(x, y, -0.555, 0.505, 0.05, 0.07, 0.35), ellipse(x, y, 0.105, 0.505, 0.05, 0.07, -0.35)))
    layers["muzzle"] = m(ellipse(x, y, -0.22, -0.08, 0.48, 0.21)) * above
    eyes = [(-0.42, 0.34), (-0.02, 0.34)]
    layers["eye"] = m(np.minimum.reduce([ellipse(x, y, ex, ey, 0.085, 0.09) for ex, ey in eyes]))
    pupils = m(np.minimum.reduce([ellipse(x, y, ex, ey - 0.01, 0.052, 0.062) for ex, ey in eyes]))
    nostrils = m(np.minimum(ellipse(x, y, -0.38, 0.055, 0.045, 0.035), ellipse(x, y, -0.06, 0.055, 0.045, 0.035)))
    layers["dark"] = np.maximum(pupils, nostrils)
    layers["glint"] = m(np.minimum.reduce([ellipse(x, y, ex - 0.018, ey + 0.022, 0.018, 0.018) for ex, ey in eyes]))
    return layers
