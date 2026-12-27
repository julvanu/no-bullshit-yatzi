#!/usr/bin/env python3
"""Synthesises the sets of sound effects into assets/audio/sfx/<set> (44.1 kHz, 16 bit, mono).

Every set has the same files (`SoundSet.CUES` in game/audio/sound_set.gd). Usage:
    make_sounds.py [wood] [hippo] [glass] [arcade]     (default: all)
"""

import sys
import wave
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parents[2] / "assets/audio/sfx"
RATE = 44100
rng = np.random.default_rng(5)
folder = OUT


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
    with wave.open(str(folder / f"{name}.wav"), "wb") as f:
        f.setparams((1, 2, RATE, 0, "NONE", ""))
        f.writeframes((data * 32767).astype("<i2").tobytes())


def wood():
    """The click of this set is the template's own (assets/audio/ui/click.wav), copied."""
    for i in range(4):
        k = rng.uniform(0.88, 1.14)
        save(f"table_{i + 1}", modes(0.22, [(210 * k, 1.0, 38), (540 * k, 0.7, 55), (1270 * k, 0.45, 90), (2900 * k, 0.25, 160)], 0.5, 700))
    for i in range(3):
        k = rng.uniform(0.9, 1.12)
        save(f"clack_{i + 1}", modes(0.09, [(2350 * k, 0.8, 120), (3900 * k, 0.6, 170), (6100 * k, 0.35, 260)], 0.4, 1200), 0.6)
    save("place_1", modes(0.16, [(330, 1.0, 50), (880, 0.45, 80), (1900, 0.2, 140)], 0.25, 900), 0.6)
    c, d, e, g, a = 523.25, 587.33, 659.25, 783.99, 880.0
    save("yatzi_1", sequence([c, e, g, 2 * c, (g, 2 * e), (2 * c, 2 * g)], 0.095), 0.8)
    save("unlock_1", sequence([a, 2 * d, (2 * e, a)], 0.12), 0.6)
    save("finish_1", sequence([(c, g), (d, a), (e, 2 * c)], 0.17), 0.65)
    save("write_1", pen([(0.0, 0.10), (0.13, 0.07), (0.23, 0.12)]), 0.4)
    # New sounds go last: every one uses up random numbers.
    for i in range(3):
        k = rng.uniform(0.9, 1.12)
        save(f"cup_{i + 1}", modes(0.12, [(165 * k, 1.0, 60), (390 * k, 0.8, 75), (820 * k, 0.4, 120), (2300 * k, 0.18, 220)], 0.35, 500), 0.6)


def filtered(x, center, width):
    """Lets a band of frequencies through (a bell over octaves)."""
    f = np.fft.rfftfreq(x.size, 1 / RATE)
    return np.fft.irfft(np.fft.rfft(x) * np.exp(-((np.log2(np.maximum(f, 1) / center) / width) ** 2)), x.size)


def layer(seconds, *parts):
    """Puts (start, sound) pairs into one sound."""
    out = np.zeros(int(RATE * seconds))
    for start, sound in parts:
        at = int(RATE * start)
        part = sound[: out.size - at]
        out[at : at + part.size] += part
    return out


# --- hippo pond ---------------------------------------------------------------------------------


def drop(low, high, seconds, decay):
    """A bubble: the pitch rises while it closes."""
    t = np.arange(int(RATE * seconds)) / RATE
    freq = low + (high - low) * (t / seconds) ** 0.7
    return np.sin(2 * np.pi * np.cumsum(freq) / RATE) * np.exp(-t * decay) * np.minimum(t / 0.002, 1)


def splash(seconds, center=1300, decay=16):
    t = np.arange(int(RATE * seconds)) / RATE
    return 3.0 * filtered(rng.normal(size=t.size), center, 0.9) * np.exp(-t * decay) * np.minimum(t / 0.006, 1)


def grunt(start, end, seconds):
    """One "huh" of a hippo: a rough, low voice in a very large mouth."""
    n = int(RATE * seconds)
    t = np.linspace(0, 1, n)
    wobble = 1 + 0.05 * np.interp(t, np.linspace(0, 1, 14), rng.normal(size=14))
    phase = np.cumsum((start + (end - start) * t) * wobble) / RATE
    # Every second pulse is weaker: that is what makes it rough.
    voice = (2 * (phase % 1) - 1) * (0.7 + 0.3 * np.sin(np.pi * phase))
    voice = voice + 0.25 * rng.normal(size=n)
    mouth = filtered(voice, 230, 0.55) + 0.8 * filtered(voice, 520, 0.32) + 0.4 * filtered(voice, 1150, 0.3)
    return 2.2 * mouth * np.sin(np.pi * t**0.6) ** 0.8


def hippo():
    for i in range(4):
        k = rng.uniform(0.85, 1.2)
        save(f"table_{i + 1}", layer(0.26, (0, drop(190 * k, 520 * k, 0.16, 20)), (0, 0.5 * splash(0.24)), (0, 0.5 * modes(0.1, [(130 * k, 1, 45)]))), 0.75)
    for i in range(3):
        k = rng.uniform(0.85, 1.2)
        save(f"clack_{i + 1}", layer(0.12, (0, drop(620 * k, 1500 * k, 0.09, 32)), (0, 0.15 * splash(0.1, 3000, 50))), 0.55)
    for i in range(3):
        k = rng.uniform(0.85, 1.2)
        save(f"cup_{i + 1}", layer(0.18, (0, 0.8 * splash(0.18, 700 * k, 24)), (0.01, 0.7 * drop(240 * k, 460 * k, 0.12, 26))), 0.6)
    save("place_1", layer(0.2, (0, drop(420, 1050, 0.13, 22)), (0.05, 0.4 * drop(700, 1500, 0.1, 30))), 0.6)
    save("write_1", layer(0.42, (0, 0.8 * grunt(120, 95, 0.16)), (0.17, grunt(110, 78, 0.24))), 0.5)
    laugh = [(0.0, 150, 0.17), (0.19, 140, 0.16), (0.37, 128, 0.16), (0.55, 116, 0.17), (0.74, 104, 0.40)]
    save("yatzi_1", layer(1.75, *[(at, grunt(f, f * 0.74, s)) for at, f, s in laugh], (1.0, 1.1 * splash(0.75, 1100, 7)), (1.02, 0.6 * drop(140, 420, 0.3, 9))), 0.85)
    drips = [(i * 0.1, 0.8 * drop(f, f * 1.5, 0.16, 15)) for i, f in enumerate([440, 554, 659, 880, 1109])]
    save("unlock_1", layer(1.15, *drips, (0.62, 0.9 * grunt(135, 90, 0.4))), 0.65)
    save("finish_1", layer(1.3, (0, grunt(125, 100, 0.22)), (0.3, grunt(112, 66, 0.5)), (0.75, 0.6 * splash(0.5, 1000, 9))), 0.7)
    save("click_1", drop(520, 980, 0.07, 40), 0.35)


# --- glass --------------------------------------------------------------------------------------


def chime(freq, seconds=1.2, decay=4.0):
    return modes(seconds, [(freq, 1.0, decay), (freq * 2.76, 0.35, decay * 2.2), (freq * 5.40, 0.16, decay * 5), (freq * 8.93, 0.06, decay * 9)])


def chimes(notes, step, tail):
    return layer(step * len(notes) + tail, *[(i * step, chime(f, tail)) for i, f in enumerate(notes)])


def glass():
    for i in range(4):
        k = rng.uniform(0.9, 1.12)
        save(f"table_{i + 1}", modes(0.34, [(980 * k, 1.0, 20), (2440 * k, 0.6, 26), (4310 * k, 0.32, 40), (260 * k, 0.6, 70)], 0.12, 900), 0.62)
    for i in range(3):
        k = rng.uniform(0.92, 1.1)
        save(f"clack_{i + 1}", modes(0.22, [(2650 * k, 0.8, 34), (4480 * k, 0.55, 48), (7100 * k, 0.25, 80)], 0.1, 1500), 0.45)
    for i in range(3):
        k = rng.uniform(0.9, 1.12)
        save(f"cup_{i + 1}", modes(0.16, [(720 * k, 1.0, 48), (1690 * k, 0.6, 60), (3300 * k, 0.25, 90)], 0.15, 700), 0.5)
    c, d, e, g, a, b = 1046.5, 1174.7, 1318.5, 1568.0, 1760.0, 1975.5
    save("place_1", chime(e, 0.35, 14), 0.45)
    save("write_1", chimes([g, b], 0.07, 0.5), 0.35)
    save("yatzi_1", chimes([c / 2, g / 2, c, e, g, b, 2 * d], 0.085, 1.5), 0.7)
    save("unlock_1", chimes([a / 2, d, e, a], 0.13, 1.3), 0.55)
    save("finish_1", chimes([g, e, d, c], 0.17, 1.3), 0.55)
    save("click_1", modes(0.07, [(2090, 1.0, 70), (4700, 0.3, 120)]), 0.3)


# --- arcade -------------------------------------------------------------------------------------


def blip(start, end, seconds, duty=0.5, fade=1.0):
    """A square wave that glides from one pitch to another, in the coarse steps of old chips."""
    t = np.arange(int(RATE * seconds)) / RATE
    freq = start * (end / start) ** (np.floor(t * 120) / 120 / seconds)
    wave_form = np.where(np.cumsum(freq) / RATE % 1 < duty, 1.0, -1.0)
    volume = np.ceil(15 * np.clip(1 - t / seconds, 0, 1) ** fade) / 15
    return smooth(wave_form * volume)


def crackle(seconds, rate):
    """Noise that changes only [rate] times a second."""
    n = int(RATE * seconds)
    steps = rng.choice([-1.0, 1.0], size=int(seconds * rate) + 2)
    return smooth(steps[(np.arange(n) * rate / RATE).astype(int)] * np.linspace(1, 0, n) ** 1.5)


def smooth(x):
    """Takes the sharpest edge off, so that it doesn't hurt on phone speakers."""
    return np.convolve(x, np.hanning(9) / np.hanning(9).sum(), "same")


def blips(notes, step, duty=0.25):
    return np.concatenate([blip(f, f, step if i < len(notes) - 1 else step * 4, duty, 0.6) for i, f in enumerate(notes)])


def arcade():
    """Square waves sound far louder than their peaks: these are kept low."""
    for i in range(4):
        k = rng.uniform(0.88, 1.14)
        save(f"table_{i + 1}", layer(0.12, (0, blip(300 * k, 90 * k, 0.12)), (0, 0.5 * crackle(0.05, 5000))), 0.25)
    for i in range(3):
        k = rng.uniform(0.9, 1.12)
        save(f"clack_{i + 1}", blip(1250 * k, 830 * k, 0.045, 0.25), 0.18)
    for i in range(3):
        k = rng.uniform(0.9, 1.12)
        save(f"cup_{i + 1}", layer(0.06, (0, 0.6 * crackle(0.06, 3000 * k)), (0, 0.6 * blip(420 * k, 260 * k, 0.05))), 0.19)
    c, d, e, g, a = 523.25, 587.33, 659.25, 783.99, 880.0
    save("place_1", blips([e, a], 0.045), 0.18)
    save("write_1", blips([c, e, g], 0.05), 0.18)
    save("yatzi_1", blips([c, e, g, 2 * c, e, g, 2 * c, 2 * e, g, 2 * c, 2 * e, 2 * g], 0.065), 0.27)
    save("unlock_1", blips([a, a, 2 * d, a, 2 * d, 2 * e], 0.08), 0.23)
    save("finish_1", blips([g, e, c, e, g, 2 * c], 0.1), 0.23)
    save("click_1", blip(980, 980, 0.035, 0.25), 0.13)


SETS = {"wood": wood, "hippo": hippo, "glass": glass, "arcade": arcade}


def main():
    global rng, folder
    for name in sys.argv[1:] or SETS:
        rng = np.random.default_rng(5)
        folder = OUT / name
        folder.mkdir(parents=True, exist_ok=True)
        SETS[name]()


if __name__ == "__main__":
    main()
