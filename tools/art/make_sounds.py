#!/usr/bin/env python3
"""Synthesises the sound effects into assets/audio/sfx (44.1 kHz, 16 bit, mono)."""

import wave
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parents[2] / "assets/audio/sfx"
RATE = 44100
rng = np.random.default_rng(5)


def modes(seconds, partials, noise=0.0, noise_decay=400.0):
    t = np.arange(int(RATE * seconds)) / RATE
    out = sum(a * np.sin(2 * np.pi * f * t + rng.uniform(0, 1)) * np.exp(-t * d) for f, a, d in partials)
    out = out + noise * rng.normal(size=t.size) * np.exp(-t * noise_decay)
    return out * np.minimum(t / 0.0008, 1)


def pluck(freq, seconds=1.4):
    """A thumb piano tine."""
    return modes(seconds, [(freq, 1.0, 4.5), (freq * 2.01, 0.25, 9), (freq * 5.4, 0.22, 26), (freq * 8.9, 0.08, 50)], 0.12, 500)


def sequence(notes, step, tail=1.4):
    out = np.zeros(int(RATE * (step * len(notes) + tail + 0.1)))
    for i, chord in enumerate(notes):
        for f in chord if isinstance(chord, tuple) else (chord,):
            p = pluck(f, tail)
            at = int(RATE * step * i)
            out[at : at + p.size] += p
    return out


def pen(strokes):
    """A pen scratching over paper: one burst of filtered noise per stroke."""
    out = np.zeros(int(RATE * 0.4))
    for start, length in strokes:
        n = int(RATE * length)
        spectrum = np.fft.rfft(rng.normal(size=n))
        f = np.fft.rfftfreq(n, 1 / RATE)
        spectrum *= np.exp(-((np.log2(np.maximum(f, 1) / 3200)) ** 2) / 0.9)
        t = np.linspace(0, 1, n)
        at = int(RATE * start)
        out[at : at + n] += np.fft.irfft(spectrum, n) * np.sin(np.pi * t) ** 0.6 * (1 + 0.4 * np.sin(t * 70))
    return out


def save(name, data, peak=0.8):
    data = data / np.abs(data).max() * peak
    fade = min(400, data.size)
    data[-fade:] *= np.linspace(1, 0, fade)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setparams((1, 2, RATE, 0, "NONE", ""))
        f.writeframes((data * 32767).astype("<i2").tobytes())


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for i in range(4):
        k = rng.uniform(0.88, 1.14)
        save(f"wood_{i + 1}", modes(0.22, [(210 * k, 1.0, 38), (540 * k, 0.7, 55), (1270 * k, 0.45, 90), (2900 * k, 0.25, 160)], 0.5, 700))
    for i in range(3):
        k = rng.uniform(0.9, 1.12)
        save(f"clack_{i + 1}", modes(0.09, [(2350 * k, 0.8, 120), (3900 * k, 0.6, 170), (6100 * k, 0.35, 260)], 0.4, 1200), 0.6)
    save("place", modes(0.16, [(330, 1.0, 50), (880, 0.45, 80), (1900, 0.2, 140)], 0.25, 900), 0.6)
    c, d, e, g, a = 523.25, 587.33, 659.25, 783.99, 880.0
    save("yatzi", sequence([c, e, g, 2 * c, (g, 2 * e), (2 * c, 2 * g)], 0.095), 0.8)
    save("unlock", sequence([a, 2 * d, (2 * e, a)], 0.12), 0.6)
    save("finish", sequence([(c, g), (d, a), (e, 2 * c)], 0.17), 0.65)
    save("write", pen([(0.0, 0.10), (0.13, 0.07), (0.23, 0.12)]), 0.4)
    # New sounds go last: every one uses up random numbers.
    for i in range(3):
        k = rng.uniform(0.9, 1.12)
        save(f"cup_{i + 1}", modes(0.12, [(165 * k, 1.0, 60), (390 * k, 0.8, 75), (820 * k, 0.4, 120), (2300 * k, 0.18, 220)], 0.35, 500), 0.6)


if __name__ == "__main__":
    main()
