#!/usr/bin/env python3
"""Writes the sounds of the green and orange worlds into godot/audio/ (mono, 22050 Hz, 16-bit). Synthesised from noise and
tones, so they are still made sounds, but each is its own and not a borrowed bell: run from the repo root
(python3 godot/tools/make_sounds.py), then `godot --headless --import` for the .import files.

  fuse      a wick burning: a thin hiss with small pops (a front travelling; played on a lit wick end)
  whump     a brazier catching: a soft low roar that rises and settles
  snip      a wick cut: one dry fibrous snap
  crackle   an echo or ember on a foe: a cluster of pops
  kindle    a spark taking hold: a rising short tick-and-hiss (a wick end lit by the shine)
  rustle    a vine growing: dry leaves, rising and widening
  lash      a vine let go of: a whip and a flutter
  whoosh    the swing's throw: filtered air that rises and falls
  grab      taking hold of a rope: a short creaking squeak and a soft thud
"""
import os
import random
import struct
import wave
import numpy as np

RATE = 22050
rng = np.random.default_rng(7)
random.seed(7)
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "audio")


def t_(n):
    return np.arange(int(RATE * n)) / RATE


def noise(n):
    return rng.standard_normal(int(RATE * n))


def lowpass(x, k):
    """A moving average, k samples wide: cheap and good enough for sounds this small."""
    k = max(1, int(k))
    if k == 1:
        return x
    c = np.cumsum(np.insert(x, 0, 0.0))
    y = (c[k:] - c[:-k]) / k
    return np.concatenate([np.full(k - 1, y[0]), y])


def highpass(x, k):
    return x - lowpass(x, k)


def env(n, a, d):
    """Attack a seconds, then an exponential decay d seconds long."""
    t = t_(n)
    e = np.minimum(t / max(a, 1e-4), 1.0) * np.exp(-t / max(d, 1e-4))
    return e


def pops(n, count, width=0.004, lo=0.2, hi=1.0):
    x = np.zeros(int(RATE * n))
    for _ in range(count):
        at = random.randrange(0, len(x) - 300)
        w = int(RATE * width * random.uniform(0.5, 1.5))
        amp = random.uniform(lo, hi) * random.choice([-1, 1])
        x[at:at + w] += amp * np.hanning(w) * rng.standard_normal(w)
    return x


def save(name, x, peak=0.8):
    x = x / max(1e-9, np.max(np.abs(x))) * peak
    fade = int(RATE * 0.004)
    x[:fade] *= np.linspace(0, 1, fade)
    x[-fade:] *= np.linspace(1, 0, fade)
    data = (x * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())
    print("wrote", name, round(len(x) / RATE, 2), "s")


# a wick burning
n = 0.5
hiss = highpass(noise(n), 6) * 0.35 * (0.7 + 0.3 * np.sin(2 * np.pi * 23 * t_(n)))
save("fuse", hiss + pops(n, 14, 0.003, 0.3, 1.0) * 0.9 * 1.0, 0.6)

# a brazier catching
n = 0.9
t = t_(n)
roar = lowpass(noise(n), 18) * np.minimum(t / 0.12, 1.0) * np.exp(-np.maximum(t - 0.12, 0) / 0.35)
body = np.sin(2 * np.pi * 70 * t * (1.0 - 0.2 * t)) * np.exp(-t / 0.18) * 0.5
save("whump", roar * 3.0 + body + highpass(noise(n), 5) * 0.15 * np.exp(-t / 0.5), 0.85)

# a wick cut
n = 0.18
save("snip", highpass(noise(n), 4) * env(n, 0.001, 0.02) + pops(n, 3, 0.002, 0.5, 1.0) * 0.5
     + np.sin(2 * np.pi * 900 * t_(n)) * env(n, 0.001, 0.015) * 0.3, 0.8)

# crackle
n = 0.45
save("crackle", pops(n, 22, 0.0025, 0.1, 1.0) * np.exp(-t_(n) / 0.25) + highpass(noise(n), 5) * 0.08 * np.exp(-t_(n) / 0.2), 0.8)

# kindle
n = 0.35
t = t_(n)
tone = np.sin(2 * np.pi * (600 + 1800 * t) * t) * env(n, 0.002, 0.07) * 0.5
save("kindle", tone + highpass(noise(n), 5) * env(n, 0.04, 0.12) * 0.5 + pops(n, 6, 0.002) * 0.4, 0.8)

# rustle: leaves, rising
n = 0.7
t = t_(n)
leaf = highpass(noise(n), 3) * 0.5 * (0.5 + 0.5 * np.sin(2 * np.pi * 14 * t * (1 + t)) ** 2) * np.minimum(t / 0.3, 1.0) * np.exp(-np.maximum(t - 0.35, 0) / 0.18)
save("rustle", leaf + pops(n, 16, 0.003, 0.1, 0.5) * np.minimum(t / 0.4, 1.0) * 0.5, 0.7)

# lash
n = 0.3
t = t_(n)
whip = highpass(noise(n), 3) * env(n, 0.002, 0.05) * 0.7 + np.sin(2 * np.pi * (1400 - 3000 * t) * t) * env(n, 0.002, 0.06) * 0.3
save("lash", whip + pops(n, 5, 0.002) * 0.3, 0.8)

# whoosh
n = 0.5
t = t_(n)
air = lowpass(noise(n), 5) * np.sin(np.pi * np.clip(t / n, 0, 1)) ** 2
save("whoosh", air + highpass(noise(n), 10) * 0.1 * np.sin(np.pi * np.clip(t / n, 0, 1)), 0.7)

# grab
n = 0.3
t = t_(n)
squeak = np.sin(2 * np.pi * (500 + 700 * np.sin(2 * np.pi * 9 * t)) * t) * env(n, 0.005, 0.08) * 0.35
thud = np.sin(2 * np.pi * 110 * t) * env(n, 0.002, 0.04)
save("grab", squeak + thud + lowpass(noise(n), 8) * env(n, 0.002, 0.03) * 0.4, 0.8)
