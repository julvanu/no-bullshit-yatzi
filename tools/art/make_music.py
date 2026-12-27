#!/usr/bin/env python3
"""Composes and synthesises the music themes into assets/audio/music (Ogg Vorbis, stereo).

Every theme is written straight into a ring: what rings on past the end is added to the
beginning, so the loop has no seam. Needs ffmpeg for the encoding. Usage:
    make_music.py [cafe] [hippo] [night] [arcade]     (default: all)
"""

import subprocess
import sys
from pathlib import Path

import numpy as np

OUT = Path(__file__).resolve().parents[2] / "assets/audio/music"
RATE = 44100
# Quiet enough to stay behind the dice, and the same for every theme.
LOUDNESS_RMS = 0.085
NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(note):
    """Frequency of a note such as "Bb3" or "F#4"."""
    half = NAMES[note[0]] + note.count("#") - note.count("b") + 12 * (int(note[-1]) - 4)
    return 440.0 * 2 ** ((half - 9) / 12)


class Ring:
    def __init__(self, bpm, beats, seed, swing=0.0):
        self.beat = 60.0 / bpm
        self.beats = beats
        self.swing = swing
        self.n = int(round(self.beat * beats * RATE))
        self.dry = np.zeros((self.n, 2))
        self.wet = np.zeros((self.n, 2))
        self.rng = np.random.default_rng(seed)

    def add(self, at, sound, gain=1.0, pan=0.0, room=0.2):
        """Puts a sound on a beat; pan from -1 (left) to 1, room: how much of it the hall gets."""
        whole, part = divmod(at, 1.0)
        # Swing: the second eighth comes late.
        if self.swing and abs(part - 0.5) < 0.01:
            part += self.swing
        start = int((whole + part) * self.beat * RATE)
        sides = np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)])
        where = (start + np.arange(sound.size)) % self.n
        stereo = sound[:, None] * sides * gain
        np.add.at(self.dry, where, stereo)
        if room:
            np.add.at(self.wet, where, stereo * room)

    def human(self, spread=0.12):
        return 1.0 + self.rng.uniform(-spread, spread)

    def finish(self, seconds=1.4):
        """Adds the hall (a ring too) and evens the loudness."""
        t = np.arange(int(RATE * seconds)) / RATE
        out = self.dry
        for side in range(2):
            tail = self.rng.normal(size=t.size) * np.exp(-t * 5.5 / seconds) * np.minimum(t / 0.012, 1)
            f = np.fft.rfftfreq(t.size, 1 / RATE)
            tail = np.fft.irfft(np.fft.rfft(tail) / (1 + (f / 2600) ** 2), t.size)
            tail /= np.sqrt((tail**2).sum())
            out[:, side] += np.fft.irfft(np.fft.rfft(self.wet[:, side]) * np.fft.rfft(tail, self.n), self.n)
        out *= LOUDNESS_RMS / np.sqrt((out**2).mean())
        # Peaks are rounded, not cut.
        return np.tanh(out * 1.1) / 1.1


# --- instruments --------------------------------------------------------------------------------


def time(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def held(t, length, attack=0.004, release=0.08):
    """Fades in, and out from [length] on."""
    return np.minimum(t / attack, 1) * np.clip(1 - (t - length) / release, 0, 1)


def struck(freq, seconds, partials):
    t = time(seconds)
    return sum(a * np.sin(2 * np.pi * freq * m * t) * np.exp(-t * d) for m, a, d in partials) * np.minimum(t / 0.002, 1)


def electric_piano(freq, length):
    t = time(length + 0.15)
    bell = np.sin(2 * np.pi * freq * 14 * t) * np.exp(-t * 16) * min(1.0, 500 / freq) * 0.25
    tone = np.sin(2 * np.pi * freq * t + (0.9 * np.exp(-t * 3) + 0.15) * np.sin(2 * np.pi * freq * t) + bell)
    return tone * np.exp(-t * 1.3) * held(t, length, 0.005, 0.15) * (1 + 0.12 * np.sin(2 * np.pi * 4.6 * t))


def double_bass(freq, length):
    t = time(length + 0.08)
    tone = sum(np.sin(2 * np.pi * freq * m * t) * np.exp(-t * d) * a for m, a, d in [(1, 1, 2.2), (2, 0.55, 3.5), (3, 0.28, 6), (4, 0.12, 9)])
    return tone * held(t, length, 0.008, 0.08)


def vibraphone(freq, seconds=1.8):
    t = time(seconds)
    return struck(freq, seconds, [(1, 1, 2.4), (4, 0.22, 7), (10, 0.05, 30)]) * (1 + 0.18 * np.sin(2 * np.pi * 5.2 * t))


def marimba(freq, seconds=0.7):
    return struck(freq, seconds, [(1, 1, 8), (3.93, 0.32, 22), (9.8, 0.10, 60)])


def thumb_piano(freq, seconds=1.8):
    return struck(freq, seconds, [(1, 1, 3.2), (2.01, 0.2, 7), (5.4, 0.12, 24)])


def tuba(freq, length):
    t = time(length + 0.07)
    # The higher partials bloom a moment later, as in brass.
    tone = sum(np.sin(2 * np.pi * freq * m * t) * a * (1 - np.exp(-t * 60 / m)) for m, a in [(1, 1), (2, 0.7), (3, 0.42), (4, 0.22), (5, 0.12), (6, 0.06)])
    return tone * held(t, length, 0.02, 0.07) * np.exp(-t * 1.2)


def strings(freq, length):
    t = time(length + 1.2)
    tone = 0.0
    for off in (0.996, 1.0, 1.005):
        tone = tone + sum(np.sin(2 * np.pi * freq * off * m * t + m * off * 40) / m**1.9 for m in range(1, 7))
    return tone / 3 * held(t, length, 0.9, 1.2)


def pulse(freq, length, duty=0.25, decay=2.0):
    """A square wave out of its partials, so that it stays clean."""
    t = time(length + 0.02)
    tone = np.zeros(t.size)
    for m in range(1, 22):
        if freq * m < 9000:
            tone += np.sin(np.pi * m * duty) * 2 / (np.pi * m) * np.cos(2 * np.pi * freq * m * t)
    return tone * held(t, length, 0.003, 0.02) * np.exp(-t * decay)


def triangle(freq, length):
    t = time(length + 0.02)
    tone = sum((-1) ** i * np.sin(2 * np.pi * freq * (2 * i + 1) * t) / (2 * i + 1) ** 2 for i in range(6))
    return tone * held(t, length, 0.003, 0.02)


def noise(ring, seconds, low, high, decay, attack=0.001):
    t = time(seconds)
    f = np.fft.rfftfreq(t.size, 1 / RATE)
    band = 1 / (1 + (low / np.maximum(f, 1)) ** 4) / (1 + (f / high) ** 4)
    sound = np.fft.irfft(np.fft.rfft(ring.rng.normal(size=t.size)) * band, t.size)
    return sound / np.abs(sound).max() * np.exp(-t * decay) * np.minimum(t / attack, 1)


def kick(low=48, high=130, decay=11):
    t = time(0.35)
    return np.sin(2 * np.pi * np.cumsum(low + (high - low) * np.exp(-t * 38)) / RATE) * np.exp(-t * decay) * np.minimum(t / 0.002, 1)


def play(ring, start, tune, instrument, gain, pan=0.0, room=0.25, legato=0.92, shift=1.0):
    """Plays "C5:1.5 R:0.5 E5:2": note and length in beats, R rests. Returns the length."""
    at = start
    for word in tune.replace("|", " ").split():
        note, beats = word.split(":")
        beats = float(beats)
        if note != "R":
            ring.add(at, instrument(hz(note) * shift, beats * ring.beat * legato), gain * ring.human(), pan, room)
        at += beats
    return at - start


# --- the themes ---------------------------------------------------------------------------------


def cafe():
    """A small jazz trio in the corner of a coffee house: 24 bars, A A B."""
    ring = Ring(96, 96, 3, swing=0.15)
    chords = {
        "Cmaj9": ("C2 E2 G2 B2", "E3 B3 D4 G4"),
        "A7": ("A1 C#2 E2 G2", "G3 C#4 E4 B4"),
        "Dm9": ("D2 F2 A2 C3", "F3 C4 E4 A4"),
        "G13": ("G1 B1 D2 F2", "F3 B3 E4 A4"),
        "Em7": ("E2 G2 B2 D3", "G3 D4 E4 B4"),
        "Fmaj7": ("F1 A1 C2 E2", "A3 C4 E4 G4"),
        "Fm6": ("F1 Ab1 C2 D2", "Ab3 C4 D4 G4"),
    }
    part_a = ["Cmaj9", "A7", "Dm9", "G13", "Em7", "A7", "Dm9", "G13"]
    part_b = ["Fmaj7", "Fm6", "Em7", "A7", "Dm9", "Dm9", "G13", "G13"]
    order = part_a + part_a + part_b
    rhythms = [[(0, 1.4), (2.5, 0.8)], [(0.5, 0.5), (1.5, 1.6)], [(0, 0.5), (1.5, 0.5), (3, 0.7)]]
    for bar, name in enumerate(order):
        low, high = (part.split() for part in chords[name])
        root_next = hz(chords[order[(bar + 1) % len(order)]][0].split()[0])
        walk = [hz(low[0]), hz(low[[1, 2, 1, 3][bar % 4]]), hz(low[2]), root_next * 2 ** ((1 if bar % 2 else -1) / 12)]
        for beat, freq in enumerate(walk):
            ring.add(bar * 4 + beat, double_bass(freq, 0.9 * ring.beat), 0.62 * ring.human(), 0.0, 0.06)
        for at, length in rhythms[bar % 3]:
            for i, note in enumerate(high):
                ring.add(bar * 4 + at, electric_piano(hz(note), length * ring.beat), 0.13 * ring.human(), -0.35 + i * 0.05, 0.2)
        for beat in range(4):
            # Brushes: a stroke on every beat, a tap on two and four.
            ring.add(bar * 4 + beat, noise(ring, 0.42, 2500, 7500, 7, 0.09), 0.05 * ring.human(), 0.3, 0.1)
            if beat % 2:
                ring.add(bar * 4 + beat, noise(ring, 0.16, 1200, 7000, 28), 0.10 * ring.human(), 0.25, 0.2)
                ring.add(bar * 4 + beat + 0.5, noise(ring, 0.1, 5000, 11000, 40), 0.045 * ring.human(), 0.35, 0.1)
        if bar % 4 == 0:
            ring.add(bar * 4, kick(50, 90, 14), 0.3, 0, 0.1)
    tune_a = (
        "E5:1.5 G5:.5 B5:2 | A5:1.5 G5:.5 E5:2 | F5:1.5 A5:.5 C6:1 A5:1 | B5:1 A5:.5 E5:.5 F5:2 |"
        "G5:1.5 E5:.5 D5:2 | C#5:1 E5:1 G5:1 Bb5:1 | A5:1.5 F5:.5 E5:2 | D5:3 R:1"
    )
    tune_b = (
        "A5:2 C6:1 E5:1 | Ab5:2 C6:1 D5:1 | G5:1.5 B5:.5 D6:2 | C#6:1 A5:1 G5:1 E5:1 |"
        "F5:1 E5:.5 F5:.5 A5:2 | C6:1 A5:1 F5:1 D5:1 | E5:1 F5:1 A5:1 B5:1 | D5:2 R:2"
    )
    vibes = lambda freq, length: vibraphone(freq)
    play(ring, 0, tune_a, vibes, 0.24, 0.3, 0.4)
    # The piano takes the second round, an octave lower.
    play(ring, 32, tune_a, electric_piano, 0.30, -0.15, 0.3, shift=0.5)
    play(ring, 64, tune_b, vibes, 0.24, 0.3, 0.4)
    return ring.finish(1.3)


def hippo():
    """A hippo dances, quite sure of its elegance: tuba, marimba and shaker, 32 bars, A A B A."""
    ring = Ring(112, 128, 7)
    chords = {
        "F": ("F2", "C2", "A3 C4 F4"),
        "C7": ("C2", "G2", "Bb3 C4 E4"),
        "Bb": ("Bb1", "F2", "Bb3 D4 F4"),
        "G7": ("G1", "D2", "B3 D4 F4"),
    }
    part_a = "F F C7 C7 C7 C7 F F".split()
    part_b = "Bb Bb F F G7 G7 C7 C7".split()
    tune_a = (
        "F4:1 A4:.5 C5:.5 D5:1 C5:1 | A4:1 C5:1 A4:2 | G4:1 Bb4:.5 C5:.5 D5:1 C5:1 | Bb4:1 G4:1 E4:2 |"
        "C5:.5 C5:.5 D5:.5 C5:.5 Bb4:1 G4:1 | E4:1 G4:1 Bb4:2 |"
    )
    ends = ["A4:1 G4:.5 A4:.5 C5:1 A4:1 | F4:3 R:1", "C5:.5 D5:.5 C5:.5 A4:.5 G4:1 A4:1 | F4:3 R:1"]
    tune_b = (
        "D5:1.5 F5:.5 D5:1 Bb4:1 | F5:1 D5:1 Bb4:2 | C5:1.5 D5:.5 C5:1 A4:1 | F4:1 A4:1 C5:2 |"
        "B4:1.5 D5:.5 B4:1 G4:1 | D5:1 B4:1 G4:2 | E5:1 D5:1 C5:1 Bb4:1 | G4:1 E4:1 C4:2"
    )
    for bar, name in enumerate(part_a + part_a + part_b + part_a):
        low, fifth, high = chords[name]
        at = bar * 4
        for beat, note in ((0, low), (2, fifth)):
            ring.add(at + beat, tuba(hz(note), 0.62 * ring.beat), 0.50 * ring.human(), -0.1, 0.15)
        if bar % 8 == 7:
            # The feet: three heavy steps into the next part.
            for beat, note in ((2, "C2"), (2.5, "D2"), (3, "E2")):
                ring.add(at + beat, tuba(hz(note), 0.4 * ring.beat), 0.42, -0.1, 0.15)
        for beat in (1, 3):
            for i, note in enumerate(high.split()):
                ring.add(at + beat, marimba(hz(note), 0.35), 0.15 * ring.human(), -0.45 + 0.1 * i, 0.2)
            ring.add(at + beat, noise(ring, 0.09, 1500, 6000, 50), 0.07 * ring.human(), 0.1, 0.2)
        for eighth in range(8):
            ring.add(at + eighth / 2, noise(ring, 0.08, 5000, 11000, 45, 0.012), (0.05 if eighth % 2 else 0.028) * ring.human(), 0.5, 0.1)
        ring.add(at, kick(55, 110, 16), 0.32 * ring.human(), 0, 0.05)
    wood = lambda freq, length: marimba(freq, 0.8)
    tines = lambda freq, length: thumb_piano(freq, 1.2)
    for start, end in ((0, 0), (32, 1), (96, 1)):
        play(ring, start, tune_a + ends[end], wood, 0.36, 0.2, 0.25)
        if start:
            # Later rounds: the thumb piano dances along above.
            play(ring, start, tune_a + ends[end], tines, 0.10, 0.45, 0.4, shift=2.0)
    play(ring, 64, tune_b, tines, 0.30, 0.3, 0.35)
    play(ring, 64, tune_b, wood, 0.16, -0.2, 0.25, shift=0.5)
    return ring.finish(0.9)


def night():
    """Late, with the lamp on: slow chords, a soft beat and a thumb piano, 20 bars."""
    ring = Ring(72, 80, 11, swing=0.08)
    chords = [("A1", "G3 B3 C4 E4"), ("F1", "A3 C4 E4 G4"), ("C2", "G3 B3 D4 E4"), ("E1", "G3 B3 D4 E4")]
    for bar in range(20):
        low, high = chords[bar % 4]
        at = bar * 4
        for i, note in enumerate(high.split()):
            ring.add(at, strings(hz(note), 3.6 * ring.beat), 0.055, -0.6 + 0.4 * i, 0.5)
            ring.add(at + i * 0.04, electric_piano(hz(note), 1.8 * ring.beat), 0.12 * ring.human(), -0.3 + 0.1 * i, 0.35)
            ring.add(at + 2.5 + i * 0.03, electric_piano(hz(note), 1.2 * ring.beat), 0.08 * ring.human(), -0.3 + 0.1 * i, 0.35)
        ring.add(at, double_bass(hz(low), 1.6 * ring.beat), 0.55, 0, 0.05)
        ring.add(at + 2.5, double_bass(hz(low) * (1.5 if bar % 2 else 1), 0.9 * ring.beat), 0.42, 0, 0.05)
        if bar >= 2:
            for beat in (0, 2.5):
                ring.add(at + beat, kick(46, 95, 12), 0.42 * ring.human(), 0, 0.08)
            for beat in (1, 3):
                ring.add(at + beat, noise(ring, 0.2, 700, 3800, 24), 0.12 * ring.human(), 0.05, 0.3)
            for eighth in range(8):
                ring.add(at + eighth / 2, noise(ring, 0.05, 5000, 9000, 70), 0.022 * ring.human(0.35), 0.3, 0.1)
    # A little dust on the record.
    for _ in range(260):
        ring.add(ring.rng.uniform(0, 80), noise(ring, 0.012, 1500, 6000, 500), ring.rng.uniform(0.005, 0.03), ring.rng.uniform(-0.7, 0.7), 0)
    tune = (
        "R:2 E5:1 G5:1 | A5:3 R:1 | G5:1 E5:1 D5:2 | B4:3 R:1 |"
        "R:2 C5:1 D5:1 | E5:3 R:1 | D5:1 E5:1 G5:2 | E5:3 R:1"
    )
    tines = lambda freq, length: thumb_piano(freq, 2.4)
    play(ring, 16, tune, tines, 0.24, 0.25, 0.6)
    play(ring, 48, tune, tines, 0.24, 0.25, 0.6)
    play(ring, 48, tune, lambda freq, length: vibraphone(freq, 2.0), 0.08, -0.4, 0.6, shift=0.5)
    return ring.finish(2.2)


def arcade():
    """The last coin in the machine: two pulse voices, a triangle and noise, 32 bars."""
    ring = Ring(138, 128, 13)
    chords = {
        "Am": ("A2", "A4 C5 E5"),
        "F": ("F2", "A4 C5 F5"),
        "C": ("C3", "G4 C5 E5"),
        "G": ("G2", "G4 B4 D5"),
        "Em": ("E2", "G4 B4 E5"),
        "E": ("E2", "G#4 B4 E5"),
    }
    part_a = "Am F C G Am F C G".split()
    part_b = "F G Em Am F G C E".split()
    tune_a = (
        "A4:.5 C5:.5 E5:1 D5:.5 C5:.5 A4:1 | F4:.5 A4:.5 C5:1 D5:.5 C5:.5 A4:1 |"
        "G4:.5 C5:.5 E5:1 G5:1 E5:1 | D5:1.5 B4:.5 G4:1 B4:1 |"
        "A4:.5 C5:.5 E5:1 D5:.5 C5:.5 A4:1 | F4:.5 A4:.5 C5:1 D5:.5 C5:.5 A4:1 |"
        "E5:.5 D5:.5 C5:1 E5:1 G5:1 | D5:3 R:1"
    )
    tune_b = (
        "F5:1 A5:1 G5:.5 F5:.5 C5:1 | G5:1 B5:1 A5:.5 G5:.5 D5:1 | E5:1 G5:1.5 E5:.5 B4:1 | A5:2 E5:1 C5:1 |"
        "F5:1 E5:.5 F5:.5 A5:1 F5:1 | G5:1 F5:.5 G5:.5 B5:1 G5:1 | E5:1 G5:1 C6:2 | B5:1 G#5:1 E5:2"
    )
    for bar, name in enumerate(part_a + part_b + part_a + part_b):
        low, high = chords[name]
        notes = [hz(note) for note in high.split()]
        at = bar * 4
        for eighth in range(8):
            octave = 2 if eighth % 4 == 3 else 1
            ring.add(at + eighth / 2, triangle(hz(low) * octave, 0.42 * ring.beat), 0.42, 0, 0)
        for sixteenth in range(16):
            ring.add(at + sixteenth / 4, pulse(notes[sixteenth % 3], 0.2 * ring.beat, 0.125, 9), 0.10, -0.45, 0.1)
        for beat in range(4):
            if beat % 2:
                ring.add(at + beat, noise(ring, 0.12, 900, 7000, 26), 0.16, 0, 0.05)
            else:
                ring.add(at + beat, kick(55, 190, 18), 0.38, 0, 0)
            ring.add(at + beat + 0.5, noise(ring, 0.04, 6000, 12000, 80), 0.06, 0.2, 0)
    lead = lambda freq, length: pulse(freq, length, 0.25, 1.6)
    play(ring, 0, tune_a, lead, 0.26, 0.15, 0.15)
    play(ring, 32, tune_b, lead, 0.26, 0.15, 0.15)
    play(ring, 64, tune_a, lambda freq, length: pulse(freq, length, 0.5, 1.6), 0.24, 0.15, 0.15)
    play(ring, 96, tune_b, lead, 0.24, 0.15, 0.15)
    # An echo of the lead, three eighths behind.
    play(ring, 97.5, tune_b, lead, 0.07, -0.6, 0.15)
    return ring.finish(0.6)


THEMES = {"cafe": cafe, "hippo": hippo, "night": night, "arcade": arcade}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name in sys.argv[1:] or THEMES:
        sound = (np.clip(THEMES[name](), -1, 1) * 32767).astype("<i2").tobytes()
        command = ["ffmpeg", "-v", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "2", "-i", "-"]
        command += ["-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "3"]
        subprocess.run(command + [str(OUT / f"{name}.ogg")], input=sound, check=True)


if __name__ == "__main__":
    main()
